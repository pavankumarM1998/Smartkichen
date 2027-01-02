// The CookGenie server: free AI for everyone who uses the app, and the shared book of new dishes.
// It runs on Cloudflare's free plan. README.md says how to put it online.
import { Buffer } from 'node:buffer';
import { LANGS, Stop, hash, list, number, sign, text, today } from './kit.js';
import { key, tidy } from './dish.js';
import * as ai from './ai.js';
import { page } from './owner.js';

const json = (v, status = 200, more = {}) =>
  new Response(JSON.stringify(v), { status, headers: { 'content-type': 'application/json', 'cache-control': 'no-store', ...more } });

// The web version of the app lives on another address. Nothing here depends on cookies.
const OPEN = { 'access-control-allow-origin': '*' };

// ── Database ───────────────────────────────────────────────────────────────

let made;
/** The tables make themselves, so that putting the server online is one step. */
function tables(env) {
  made ??= env.DB.batch([
    env.DB.prepare(
      "CREATE TABLE IF NOT EXISTS dishes (id TEXT PRIMARY KEY, key TEXT NOT NULL UNIQUE, state TEXT NOT NULL DEFAULT 'new', dish TEXT NOT NULL, photo TEXT, asked INTEGER NOT NULL DEFAULT 1, changed INTEGER NOT NULL)",
    ),
    env.DB.prepare('CREATE INDEX IF NOT EXISTS dishes_changed ON dishes (state, changed)'),
    env.DB.prepare('CREATE TABLE IF NOT EXISTS used (day TEXT NOT NULL, who TEXT NOT NULL, units REAL NOT NULL, PRIMARY KEY (day, who))'),
  ]).catch((e) => {
    made = undefined;
    throw e;
  });
  return made;
}

/** For tests: a new database needs its tables again. */
export const forget = () => (made = undefined);

// ── Fair use ───────────────────────────────────────────────────────────────

/** Who is asking. The internet address is only kept as a code that changes every day. */
async function asker(req, env) {
  const phone = text(req.headers.get('x-phone'), 40).replace(/[^\w-]/g, '');
  const net = await hash(`${today()} ${env.OWNER_KEY ?? ''} ${req.headers.get('cf-connecting-ip') ?? ''}`);
  return { phone: phone ? `phone ${phone}` : '', net: `net ${net.slice(0, 24)}` };
}

const limit = (env, name, otherwise) => number(env[name], 0, 1e9, otherwise);

/** Runs [work] when there is something left for today, and writes down what it used. */
async function paid(req, env, ctx, work, owner = false) {
  const who = await asker(req, env), day = today();
  const { results } = await env.DB.prepare('SELECT who, units FROM used WHERE day = ?1 AND who IN (?2, ?3, ?4)').bind(day, 'all', who.phone, who.net).all();
  const used = Object.fromEntries(results.map((r) => [r.who, r.units]));
  if ((used.all ?? 0) >= limit(env, 'UNITS_A_DAY', 9000)) throw new Stop('limit', 429);
  if (!owner) {
    if (!who.phone) throw new Stop('bad');
    if ((used[who.phone] ?? 0) >= limit(env, 'UNITS_A_PHONE', 900)) throw new Stop('yours', 429);
    if ((used[who.net] ?? 0) >= limit(env, 'UNITS_A_NETWORK', 3000)) throw new Stop('yours', 429);
  }
  const bill = { units: 0 };
  try {
    return await work(bill);
  } finally {
    const add = (w) =>
      env.DB.prepare('INSERT INTO used (day, who, units) VALUES (?1, ?2, ?3) ON CONFLICT (day, who) DO UPDATE SET units = units + ?3').bind(day, w, bill.units);
    const write = [add('all'), ...(owner ? [] : [add(who.phone), add(who.net)])];
    if (used.all === undefined) write.push(env.DB.prepare('DELETE FROM used WHERE day < ?1').bind(day));
    if (bill.units > 0) ctx.waitUntil(env.DB.batch(write).catch((e) => console.error('used', e)));
  }
}

// ── Requests ───────────────────────────────────────────────────────────────

async function body(req, most) {
  if (number(req.headers.get('content-length'), 0, 1e12, 0) > most) throw new Stop('big', 413);
  const raw = await req.text();
  if (raw.length > most) throw new Stop('big', 413);
  try {
    const j = JSON.parse(raw);
    if (j && typeof j === 'object' && !Array.isArray(j)) return j;
  } catch {
    // Falls through.
  }
  throw new Stop('bad');
}

const question = (q) => ({
  ...q,
  lang: LANGS.includes(q.lang) ? q.lang : 'en',
  people: Math.round(number(q.people, 1, 20, 4)),
  have: list(q.have, 80).map((s) => text(s, 60)).filter(Boolean),
  useFirst: list(q.useFirst, 20).map((s) => text(s, 60)).filter(Boolean),
  known: list(q.known, 80).map((s) => text(s, 60)).filter(Boolean),
});

/**
 * Photos are only made of dishes that this server wrote, so that nobody can use it to make other pictures.
 * The mark goes to the phone with the dish and comes back with the wish for a photo.
 */
const mark = async (env, title, looks) => (env.OWNER_KEY && looks ? sign(env.OWNER_KEY, `${title}\n${looks}`) : '');
const marked = async (env, dish) => ({ dish: { ...dish, stamp: await mark(env, dish.titles.en, dish.photo) } });

async function photoFor(env, bill, q) {
  const title = text(q.title, 80), looks = text(q.looks, 300), stamp = await mark(env, title, looks);
  if (!stamp || q.stamp !== stamp) throw new Stop('bad');
  return { image: await ai.picture(env, bill, { titles: { en: title }, photo: looks }, Math.floor(Math.random() * 1e6)) };
}

const KINDS = {
  dish: async (env, bill, q) => marked(env, await ai.makeDish(env, bill, q)),
  rework: async (env, bill, q) => marked(env, await ai.rework(env, bill, q)),
  photo: photoFor,
  ideas: async (env, bill, q) => ({ ideas: await ai.ideas(env, bill, q) }),
  chat: async (env, bill, q) => ai.chat(env, bill, q),
  scan: async (env, bill, q) => ({ items: await ai.scan(env, bill, q) }),
};

async function genie(req, env, ctx) {
  const q = question(await body(req, 3_000_000));
  if (!Object.hasOwn(KINDS, q.kind)) throw new Stop('bad');
  if (q.kind !== 'scan' && JSON.stringify(q).length > 60_000) throw new Stop('big', 413);
  return json(await paid(req, env, ctx, (bill) => KINDS[q.kind](env, bill, q)), 200, OPEN);
}

// ── The shared book ────────────────────────────────────────────────────────

/** Approved dishes that changed after [since], oldest first, and the ones that were taken out. */
async function book(url, env) {
  const since = number(url.searchParams.get('since'), 0, 1e15, 0), page = 25;
  const { results } = await env.DB.prepare(
    "SELECT id, state, changed, photo IS NOT NULL AS photo, CASE state WHEN 'ok' THEN dish END AS dish FROM dishes WHERE state IN ('ok', 'out') AND changed > ?1 ORDER BY changed LIMIT ?2",
  )
    .bind(since, page)
    .all();
  return json(
    {
      upTo: results.at(-1)?.changed ?? since,
      more: results.length === page,
      dishes: results.filter((r) => r.state === 'ok').map((r) => ({ ...JSON.parse(r.dish), id: r.id, photo: !!r.photo, changed: r.changed })),
      gone: results.filter((r) => r.state === 'out').map((r) => r.id),
    },
    200,
    OPEN,
  );
}

const jpeg = (photo, more) => new Response(Buffer.from(photo, 'base64'), { headers: { 'content-type': 'image/jpeg', 'x-content-type-options': 'nosniff', ...more } });

async function photo(id, env) {
  const r = await env.DB.prepare("SELECT photo FROM dishes WHERE id = ?1 AND state = 'ok'").bind(id).first();
  if (!r?.photo) throw new Stop('none', 404);
  return jpeg(r.photo, { 'cache-control': 'public, max-age=86400', ...OPEN });
}

/** A new dish waiting for the owner. Sent again, it counts as one more person who likes it. */
async function add(env, dish) {
  const k = key(dish.titles.en) || crypto.randomUUID();
  const id = crypto.randomUUID().slice(0, 8);
  await env.DB.prepare('INSERT INTO dishes (id, key, dish, changed) VALUES (?1, ?2, ?3, ?4) ON CONFLICT (key) DO UPDATE SET asked = asked + 1')
    .bind(id, k, JSON.stringify(dish), Date.now())
    .run();
  return env.DB.prepare('SELECT id, state FROM dishes WHERE key = ?1').bind(k).first();
}

/** Someone wants everybody to have a dish. Only the owner sees it until it is approved. */
async function share(req, env) {
  const dish = tidy((await body(req, 60_000)).dish);
  const who = await asker(req, env), day = today();
  if (!who.phone) throw new Stop('bad');
  const { results } = await env.DB.prepare('SELECT who, units FROM used WHERE day = ?1 AND who IN (?2, ?3)').bind(day, `share ${who.phone}`, `share ${who.net}`).all();
  if (results.some((r) => r.units >= (r.who.includes('phone') ? 10 : 40))) throw new Stop('yours', 429);
  const waiting = await env.DB.prepare("SELECT COUNT(*) AS n FROM dishes WHERE state = 'new'").first();
  if (waiting.n >= 500) throw new Stop('limit', 429);
  const count = (w) =>
    env.DB.prepare('INSERT INTO used (day, who, units) VALUES (?1, ?2, 1) ON CONFLICT (day, who) DO UPDATE SET units = units + 1').bind(day, `share ${w}`);
  await env.DB.batch([count(who.phone), count(who.net)]);
  await add(env, dish);
  return json({ ok: true }, 200, OPEN);
}

// ── The owner's page ───────────────────────────────────────────────────────

async function isOwner(req, env) {
  if (!env.OWNER_KEY || env.OWNER_KEY.length < 12) throw new Stop('no owner key is set', 503);
  const net = `key ${(await asker(req, env)).net}`, day = today();
  const tries = await env.DB.prepare('SELECT units FROM used WHERE day = ?1 AND who = ?2').bind(day, net).first();
  if ((tries?.units ?? 0) >= 20) throw new Stop('too many tries today', 429);
  // Comparing codes of equal length tells nothing about how much of a wrong key was right.
  const [a, b] = await Promise.all([hash((req.headers.get('authorization') ?? '').replace(/^Bearer /, '')), hash(env.OWNER_KEY)]);
  let differs = 0;
  for (let i = 0; i < a.length; i++) differs |= a.charCodeAt(i) ^ b.charCodeAt(i);
  if (differs !== 0) {
    await env.DB.prepare('INSERT INTO used (day, who, units) VALUES (?1, ?2, 1) ON CONFLICT (day, who) DO UPDATE SET units = units + 1').bind(day, net).run();
    throw new Stop('wrong key', 401);
  }
}

const one = async (env, id) => {
  const r = await env.DB.prepare('SELECT dish FROM dishes WHERE id = ?1').bind(text(id, 20)).first();
  if (!r) throw new Stop('none', 404);
  return JSON.parse(r.dish);
};

/** Always later than any change before it, so that no phone misses one. */
const now = async (env) => Math.max(Date.now(), ((await env.DB.prepare('SELECT MAX(changed) AS t FROM dishes').first())?.t ?? 0) + 1);

const OWNER = {
  async list(req, env, ctx, q) {
    const [dishes, used] = await env.DB.batch([
      env.DB.prepare(
        "SELECT id, state, asked, photo IS NOT NULL AS photo, dish FROM dishes WHERE state = ?1 ORDER BY CASE state WHEN 'new' THEN asked END DESC, changed DESC LIMIT 100",
      ).bind(['new', 'ok', 'out'].includes(q.state) ? q.state : 'new'),
      env.DB.prepare("SELECT units FROM used WHERE day = ?1 AND who = 'all'").bind(today()),
    ]);
    return {
      used: Math.round(used.results[0]?.units ?? 0),
      most: limit(env, 'UNITS_A_DAY', 9000),
      dishes: dishes.results.map((r) => ({ ...r, photo: !!r.photo, dish: JSON.parse(r.dish) })),
    };
  },
  async make(req, env, ctx, q) {
    const { results } = await env.DB.prepare('SELECT key FROM dishes ORDER BY changed DESC LIMIT 60').all();
    const ask = question({ text: q.text, lang: 'en', people: 4, home: 'Cooking for 4 who eat everything.', known: results.map((r) => r.key) });
    return add(env, await paid(req, env, ctx, (bill) => ai.makeDish(env, bill, ask), true));
  },
  /** A try at a photo. The page makes it small and sends it back with "save". */
  async picture(req, env, ctx, q) {
    const dish = await one(env, q.id);
    const looks = text(q.looks, 300);
    return { image: await paid(req, env, ctx, (bill) => ai.picture(env, bill, looks ? { ...dish, photo: looks } : dish, Math.floor(Math.random() * 1e6)), true) };
  },
  async photo(req, env, ctx, q) {
    const r = await env.DB.prepare('SELECT photo FROM dishes WHERE id = ?1').bind(text(q.id, 20)).first();
    if (!r?.photo) throw new Stop('none', 404);
    return { image: r.photo };
  },
  async save(req, env, ctx, q) {
    const id = text(q.id, 20);
    let dish = q.dish ? tidy(q.dish) : await one(env, id);
    const set = { dish };
    if (q.photo !== undefined) {
      if (typeof q.photo !== 'string' || !/^\/9j\/[A-Za-z0-9+/=]+$/.test(q.photo) || q.photo.length > 600_000) throw new Stop('the photo must be a small JPEG');
      set.photo = q.photo;
    }
    if (['ok', 'out', 'new'].includes(q.state)) set.state = q.state;
    // Everyone gets it in their own language.
    if (set.state === 'ok') dish = set.dish = await paid(req, env, ctx, (bill) => ai.allLanguages(env, bill, dish), true);
    const r = await env.DB.prepare('UPDATE dishes SET dish = ?2, photo = COALESCE(?3, photo), state = COALESCE(?4, state), changed = ?5 WHERE id = ?1')
      .bind(id, JSON.stringify(set.dish), set.photo ?? null, set.state ?? null, await now(env))
      .run();
    if (!r.meta?.changes) throw new Stop('none', 404);
    return { ok: true, dish: set.dish };
  },
  /** For good. Only for dishes that no phone has: the others are taken out instead. */
  async remove(req, env, ctx, q) {
    await env.DB.prepare("DELETE FROM dishes WHERE id = ?1 AND state = 'new'").bind(text(q.id, 20)).run();
    return { ok: true };
  },
};

// ── Ways in ────────────────────────────────────────────────────────────────

async function route(req, env, ctx) {
  const url = new URL(req.url), at = url.pathname;
  if (req.method === 'OPTIONS') {
    return new Response(null, {
      status: 204,
      headers: { ...OPEN, 'access-control-allow-methods': 'GET, POST', 'access-control-allow-headers': 'content-type, x-phone', 'access-control-max-age': '86400' },
    });
  }
  if (at === '/' && req.method === 'GET') return new Response('CookGenie');
  if (at === '/owner' && req.method === 'GET') return page();
  await tables(env);
  if (req.method === 'GET') {
    if (at === '/dishes') return book(url, env);
    const m = /^\/dishes\/([\w-]{1,20})\.jpg$/.exec(at);
    if (m) return photo(m[1], env);
  }
  if (req.method === 'POST') {
    if (at === '/genie') return genie(req, env, ctx);
    if (at === '/share') return share(req, env);
    const act = /^\/owner\/(\w+)$/.exec(at)?.[1];
    if (act && Object.hasOwn(OWNER, act)) {
      await isOwner(req, env);
      return json(await OWNER[act](req, env, ctx, await body(req, 900_000)));
    }
  }
  throw new Stop('none', 404);
}

export default {
  async fetch(req, env, ctx) {
    try {
      return await route(req, env, ctx);
    } catch (e) {
      if (!(e instanceof Stop)) console.error(e);
      return e instanceof Stop ? json({ error: e.code }, e.status, OPEN) : json({ error: 'failed' }, 500, OPEN);
    }
  },
};
