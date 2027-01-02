import { after, beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import { DatabaseSync } from 'node:sqlite';
import server, { forget } from '../src/index.js';
import { among, fromAi, key, near, portion, tidy } from '../src/dish.js';
import { BOOK } from '../src/book.js';

// ── A Cloudflare of our own ────────────────────────────────────────────────

function database() {
  const db = new DatabaseSync(':memory:');
  const run = (sql, args) => {
    const s = db.prepare(sql);
    if (/^\s*select/i.test(sql)) return { results: s.all(...args).map((r) => ({ ...r })), meta: {} };
    return { results: [], meta: { changes: Number(s.run(...args).changes) } };
  };
  const prepare = (sql, args = []) => {
    // D1 and SQLite both take ?1 ?2; SQLite wants each number once.
    const numbers = [...new Set([...sql.matchAll(/\?(\d+)/g)].map((m) => Number(m[1])))].sort((a, b) => a - b);
    const use = () => run(sql, numbers.map((n) => args[n - 1]));
    return { bind: (...a) => prepare(sql, a), all: async () => use(), run: async () => use(), first: async () => use().results[0] ?? null, use };
  };
  return { prepare, batch: async (all) => all.map((s) => s.use()), db };
}

const made = {
  title: 'Jowar Paneer Tikki (crisp)',
  cuisine: 'Telangana',
  why: 'Crisp outside and soft inside. It is filling.',
  meals: ['snack', 'brunch'],
  level: 1,
  prep_minutes: 15,
  cook_minutes: 15,
  looks_like: 'dry',
  color: 'golden',
  photo: 'small round golden brown patties on a white plate',
  ingredients: [
    { name: 'jowar flour', quantity: 150, unit: 'g', optional: false },
    { name: 'paneer', quantity: 200, unit: 'g', optional: false },
    { name: 'nothing', quantity: 0, unit: 'g', optional: false },
  ],
  steps: [
    { text: 'Mix the flour, paneer and salt. Shape small patties.', timer_minutes: 0 },
    { text: 'Fry on medium flame until golden. Turn once.', timer_minutes: 6 },
  ],
  kcal: 310, protein_g: 14, carbs_g: 30, fat_g: 15, cost_inr: 38.4, not_used: ['banana'],
};

/** What the pretend AI writes in each language: a word and the number of the step. */
const WORD = { Telugu: 'తెలుగు', Hindi: 'हिन्दी', Tamil: 'தமிழ்', Kannada: 'ಕನ್ನಡ' };
const inOwnWords = (input) => {
  const word = WORD[/into (\w+)/.exec(input.messages[0].content)[1]], { steps, foods } = JSON.parse(input.messages[1].content), n = steps.length;
  return { title: word, about: `${word} 0`, foods: foods.map((_, i) => `${word} ${i}`), steps: Array.from({ length: n }, (_, i) => `${word} ${i + 1}`) };
};

let env, asked, late, answers;
beforeEach(() => {
  forget();
  asked = [];
  late = [];
  answers = { json: [made] };
  env = {
    DB: database(),
    OWNER_KEY: 'a long owner key',
    AI: {
      async run(model, input) {
        asked.push({ model, input });
        if (answers.fails) throw new Error(answers.fails);
        if (model.includes('flux')) {
          const form = await new Response(input.multipart.body, { headers: { 'content-type': input.multipart.contentType } }).formData();
          asked.at(-1).prompt = form.get('prompt');
          return { image: 'iVBORw0KGgo=' };
        }
        const { about: local, names } = input.response_format.json_schema.schema.properties;
        const j = names ? { names: answers.names?.shift() ?? ['Kangshoi', 'Panchkuta', 'Chakhwi', 'Rugda Bhaji'] } : local ? (answers.local?.shift() ?? inOwnWords(input)) : answers.json.length > 1 ? answers.json.shift() : answers.json[0];
        return { choices: [{ message: { content: typeof j === 'string' ? j : JSON.stringify(j) } }], usage: { prompt_tokens: 1500, completion_tokens: 1200 } };
      },
    },
  };
});
const ctx = { waitUntil: (p) => late.push(p) };
const errors = console.error;
console.error = () => {};
after(() => (console.error = errors));

async function call(path, body, { phone = 'p1', ip = '1.1.1.1', owner, method } = {}) {
  const headers = { 'cf-connecting-ip': ip, 'content-type': 'application/json' };
  if (phone) headers['x-phone'] = phone;
  if (owner) headers.authorization = `Bearer ${owner}`;
  const r = await server.fetch(
    new Request(`https://x.dev${path}`, { method: method ?? (body === undefined ? 'GET' : 'POST'), headers, body: body === undefined ? undefined : typeof body === 'string' ? body : JSON.stringify(body) }),
    env,
    ctx,
  );
  await Promise.all(late.splice(0));
  return { status: r.status, headers: r.headers, body: r.headers.get('content-type')?.includes('json') ? await r.json() : Buffer.from(await r.arrayBuffer()) };
}
const owner = (act, q = {}) => call(`/owner/${act}`, q, { owner: 'a long owner key' });

// ── Dishes ─────────────────────────────────────────────────────────────────

test('makes a dish in English and the language of the person', async () => {
  const r = await call('/genie', { kind: 'dish', lang: 'te', people: 3, home: 'ALLERGIES: nuts.', have: ['Jowar', 'Paneer'], useFirst: ['Paneer'], known: ['Upma'], text: 'a new snack' });
  assert.equal(r.status, 200);
  const d = r.body.dish;
  assert.equal(d.serves, 3);
  assert.deepEqual(d.titles, { en: 'Jowar Paneer Tikki', te: 'తెలుగు' });
  assert.equal(d.color, 'C99A3A');
  assert.deepEqual(d.meals, ['snack']);
  assert.equal(d.ingredients.length, 2);
  assert.deepEqual(d.steps.en[1], { text: 'Fry on medium flame until golden. Turn once.', minutes: 6 });
  // The timer stays on its step.
  assert.deepEqual(d.steps.te[1], { text: 'తెలుగు 2', minutes: 6 });
  assert.equal(d.why.te, 'తెలుగు 0');
  assert.deepEqual(d.ingredients.map((i) => i.names), [{ te: 'తెలుగు 0' }, { te: 'తెలుగు 1' }]);
  assert.equal(d.steps.hi, undefined);
  const said = JSON.stringify(asked[0].input.messages);
  for (const w of ['ALLERGIES: nuts.', 'Jowar, Paneer', 'Upma', 'a new snack', '3 servings']) assert.ok(said.includes(w), w);
  assert.equal(asked[0].input.chat_template_kwargs.enable_thinking, false);
});

test('English needs no translation, and a failed translation still gives the dish', async () => {
  assert.deepEqual(Object.keys((await call('/genie', { kind: 'dish', lang: 'en' })).body.dish.steps), ['en']);
  assert.equal(asked.length, 1);
  const short = { title: 'தமிழ்', about: 'தமிழ்', steps: ['தமிழ்'] };
  answers.local = [short, short];
  const r = await call('/genie', { kind: 'dish', lang: 'ta' });
  assert.equal(r.status, 200);
  assert.deepEqual(Object.keys(r.body.dish.steps), ['en']);
  assert.equal(asked.length, 1 + 1 + 2);
});

test('a stray word of another script is put right', async () => {
  const say = (...steps) => ({ title: 'పేరు', about: 'మంచి వంట', steps });
  const ask = async (...local) => {
    answers.local = local;
    asked.length = 0;
    return (await call('/genie', { kind: 'dish', lang: 'te' })).body.dish.steps.te.map((s) => s.text);
  };
  // Asked again, and the good steps of both answers are kept.
  assert.deepEqual(await ask(say('బాగా बारीक కలపండి', '६ నిమిషాలు వేయించండి।'), say('బాగా కలపండి', 'వేయించండి பின்')), ['బాగా కలపండి', '6 నిమిషాలు వేయించండి.']);
  assert.equal(asked.length, 3);
  // Wrong both times: the word goes. An English word can stay.
  assert.deepEqual(await ask(...[1, 2].map(() => say('పిండిని బాగా மெது కలిపి ఐదు నిమిషాలు పక్కన పెట్టండి', 'paneer వేయండి'))), ['పిండిని బాగా కలిపి ఐదు నిమిషాలు పక్కన పెట్టండి', 'paneer వేయండి']);
  assert.deepEqual(await ask(say('కలపండి', 'వేయించండి')), ['కలపండి', 'వేయించండి']);
  assert.equal(asked.length, 2);
});

test('cups become grams, and a meal too small is asked for again', async () => {
  const some = (name, quantity, unit) => ({ name, quantity, unit, optional: false });
  const d = fromAi({ ...made, ingredients: [some('rice', 2, 'cup'), some('rice flour', 1, 'cup'), some('coconut milk', 0.5, 'cup'), some('peanuts', 1, 'cup'), some('turmeric', 1, 'tsp')] }, 4);
  assert.deepEqual(d.ingredients.map((i) => [i.qty, i.unit]), [[380, 'g'], [125, 'g'], [120, 'ml'], [140, 'g'], [1, 'tsp']]);
  const little = { ...made, meals: ['breakfast'], ingredients: [some('rice', 2, 'tbsp'), some('urad dal', 0.5, 'tbsp'), some('water', 250, 'ml')] };
  assert.ok(portion(fromAi(little, 4)) < 10);
  answers.json = [little, made];
  const r = await call('/genie', { kind: 'dish', lang: 'en', people: 4, text: 'amboli' });
  assert.equal(r.body.dish.ingredients[0].name, 'jowar flour');
  assert.equal(asked.length, 2);
  assert.match(asked[1].input.messages[1].content, /too little food for 4/);
  // Twice too little: the larger one is given, and it is not asked for ever.
  asked.length = 0;
  answers.json = [little];
  await call('/genie', { kind: 'dish', lang: 'en', people: 4, text: 'amboli' });
  assert.equal(asked.length, 2);
});

test('ideas look in different places and not into the cupboard', async () => {
  const idea = (title, title_local, about) => ({ title, title_local, about });
  answers.json = [{ ideas: [idea('A (new)', 'అ (కొత్త)', 'ఒక వంట.'), idea('B', 'బి', 'ఇది बारीक వంట.'), idea('C', 'సి', 'మూడు.'), idea('D', 'డి', 'నాలుగు.')] }];
  const q = { kind: 'ideas', lang: 'te', have: ['Jowar flour'], useFirst: ['Spinach'], known: ['Upma'] };
  assert.deepEqual((await call('/genie', q)).body.ideas.map((i) => [i.title, i.local]), [['A', 'అ'], ['C', 'సి'], ['D', 'డి']]);
  await call('/genie', q);
  const [a, , b] = asked.map((x) => x.input.messages[1].content);
  assert.ok(!a.includes('Jowar flour') && a.includes('Spinach') && a.includes('Upma'));
  assert.notEqual(a, b);
});

test('ideas are not in the app yet, and it looks again when few are left', async () => {
  const about = (title) => ({ title, about: 'A dish.' });
  answers.names = [
    ['Goan Ambot Tik', 'Malabar Meen Moilee', 'Sarson da Saag with Makki di Roti', 'Kutchhi Dabeli', 'Thukpa', 'Mother\'s Pickle', 'Kangshoi', 'Panchkuta'],
    ['Kangshoi', 'Chakhwi', 'Rugda Bhaji'],
  ];
  answers.json = [{ ideas: ['Kangshoi', 'Panchkuta', 'Chakhwi', 'Akki Roti'].map(about) }];
  const r = await call('/genie', { kind: 'ideas', lang: 'en', known: ['Mothers pickle'] });
  assert.deepEqual(r.body.ideas.map((i) => i.title), ['Kangshoi', 'Panchkuta', 'Chakhwi']);
  assert.equal(asked.length, 3);
  assert.match(asked[1].input.messages[1].content, /Not these.*Goan Ambot Tik.*Thukpa/);
  assert.match(asked[2].input.messages[1].content, /The names: Kangshoi, Panchkuta, Chakhwi, Rugda Bhaji\./);
});

test('one letter of a long word may differ', () => {
  for (const [a, b] of [['bobatlu', 'bobatu'], ['bobatu', 'bobatlu'], ['kujambu', 'kulambu'], ['pulusu', 'pulusu'], ['kadala', 'kadalai']]) assert.ok(near(a, b), a);
  for (const [a, b] of [['dosa', 'vosa'], ['bobatlu', 'obatu'], ['kujambu', 'kutambi'], ['', 'a']]) assert.ok(!near(a, b), a);
});

test('a late answer is asked for again, and the first one counts', async () => {
  const run = env.AI.run;
  let n = 0;
  env.LATE = 0.02;
  // The first never comes.
  env.AI.run = (...a) => (n++ === 0 ? new Promise(() => {}) : run(...a));
  const r = await call('/genie', { kind: 'dish', lang: 'en' });
  assert.equal(r.body.dish.titles.en, 'Jowar Paneer Tikki');
  assert.equal(n, 2);
  // When both fail, people are told why.
  n = 0;
  env.AI.run = async () => {
    n++;
    await new Promise((done) => setTimeout(done, 50));
    throw new Error('4006: you have used up your daily free allocation of 10,000 neurons');
  };
  assert.equal((await call('/genie', { kind: 'dish', lang: 'en' })).status, 429);
  assert.equal(n, 2);
});

test('asks once more when the answer is broken, then says it is busy', async () => {
  answers.json = ['{"title": "Ji', made];
  assert.equal((await call('/genie', { kind: 'dish', lang: 'en' })).status, 200);
  answers.json = ['not json'];
  const r = await call('/genie', { kind: 'dish', lang: 'en' });
  assert.deepEqual([r.status, r.body.error], [503, 'busy']);
});

test('ideas, chat, rework and scan', async () => {
  answers.json = [{ ideas: [{ title: 'Panchkuta', title_local: 'పంచ్‌కుటా', about: 'ఎడారి కూర.' }, { title: '', title_local: '', about: '' }] }];
  assert.deepEqual((await call('/genie', { kind: 'ideas', lang: 'te' })).body.ideas, [{ title: 'Panchkuta', local: 'పంచ్‌కుటా', about: 'ఎడారి కూర.' }]);
  answers.json = [{ reply: 'Yes.', shopping_items: ['tomato 500 g'], dish: '' }];
  const c = await call('/genie', { kind: 'chat', lang: 'hi', messages: [{ mine: false, text: 'old' }, { mine: true, text: 'Can I freeze dal?' }] });
  assert.deepEqual(c.body, { reply: 'Yes.', shopping: ['tomato 500 g'], dish: '' });
  assert.equal(asked.at(-1).input.messages.length, 2);
  assert.equal((await call('/genie', { kind: 'chat', lang: 'hi', messages: [] })).status, 400);
  // Asked in Telugu while the app is in Hindi: the answer is not emptied.
  answers.json = [{ reply: 'అవును, పెట్టవచ్చు.', shopping_items: [], dish: '' }];
  assert.equal((await call('/genie', { kind: 'chat', lang: 'hi', messages: [{ mine: true, text: 'పప్పు?' }] })).body.reply, 'అవును, పెట్టవచ్చు.');
  answers.json = [made];
  assert.equal((await call('/genie', { kind: 'rework', lang: 'en', text: 'mild', dish: { title: 'Upma' } })).body.dish.titles.en, 'Jowar Paneer Tikki');
  answers.json = [{ items: [{ name: 'Tomato', quantity: 500, unit: 'g', sure: true }, { name: 'Air', quantity: 0, unit: 'g', sure: true }] }];
  const s = await call('/genie', { kind: 'scan', image: 'data:image/jpeg;base64,/9j/4AAQ', bill: true });
  assert.deepEqual(s.body.items, [{ name: 'Tomato', quantity: 500, unit: 'g', sure: true }]);
  assert.equal((await call('/genie', { kind: 'scan', image: 'https://evil.example/x.jpg' })).status, 400);
});

// ── Fair use ───────────────────────────────────────────────────────────────

test('a phone, a network and the whole day each have an end', async () => {
  const dish = { kind: 'dish', lang: 'en' };
  await call('/genie', dish);
  const one = env.DB.db.prepare("SELECT units FROM used WHERE who = 'all'").get().units;
  assert.ok(one > 40 && one < 60, `one dish uses ${one}`);
  env.UNITS_A_PHONE = String(one * 1.5);
  assert.equal((await call('/genie', dish)).status, 200);
  const r = await call('/genie', dish);
  assert.deepEqual([r.status, r.body.error], [429, 'yours']);
  assert.equal((await call('/genie', dish, { phone: 'p2' })).status, 200);
  env.UNITS_A_NETWORK = String(one * 2);
  assert.equal((await call('/genie', dish, { phone: 'p3' })).body.error, 'yours');
  assert.equal((await call('/genie', dish, { phone: 'p3', ip: '2.2.2.2' })).status, 200);
  env.UNITS_A_DAY = String(one * 4);
  assert.equal((await call('/genie', dish, { phone: 'p4', ip: '3.3.3.3' })).body.error, 'limit');
  // Nothing was asked of the AI for the ones that were turned away.
  assert.equal(asked.length, 4);
});

test('says so when Cloudflare has nothing left for today', async () => {
  answers.fails = '4006: you have used up your daily free allocation of 10,000 neurons';
  assert.equal((await call('/genie', { kind: 'dish', lang: 'en' })).body.error, 'limit');
  answers.fails = '3040: Capacity temporarily exceeded';
  assert.equal((await call('/genie', { kind: 'dish', lang: 'en' })).body.error, 'busy');
});

test('keeps no internet address, and yesterday is thrown away', async () => {
  await call('/genie', { kind: 'dish', lang: 'en' });
  env.DB.db.exec("UPDATE used SET day = '2020-01-01'");
  await call('/genie', { kind: 'dish', lang: 'en' });
  const rows = env.DB.db.prepare('SELECT * FROM used').all();
  assert.ok(rows.every((r) => r.day !== '2020-01-01'));
  assert.ok(!JSON.stringify(rows).includes('1.1.1.1'));
});

test('turns away what it does not understand', async () => {
  for (const [body, opt, status] of [
    ['{', {}, 400], ['[]', {}, 400], [{ kind: 'poem' }, {}, 400], [{ kind: 'toString' }, {}, 400], [{ kind: 'dish' }, { phone: '' }, 400],
    [{ kind: 'dish', home: 'x'.repeat(70000) }, {}, 413], ['x'.repeat(3_000_001), {}, 413],
  ]) assert.equal((await call('/genie', body, opt)).status, status);
  assert.equal((await call('/nowhere')).status, 404);
  assert.equal((await call('/genie', undefined, { method: 'OPTIONS' })).status, 204);
  assert.equal(asked.length, 0);
});

// ── The shared book ────────────────────────────────────────────────────────

const shared = () => tidy({ titles: { en: 'Jowar Paneer Tikki', te: 'జొన్న పనీర్ టిక్కీ' }, why: { en: 'Good.' }, ingredients: [{ name: 'jowar', qty: 1, unit: 'g' }, { name: 'paneer', qty: 2, unit: 'g' }], steps: { en: [{ text: 'Mix.' }, { text: 'Fry.', minutes: 5 }] }, extra: 'x' });

test('a shared dish waits for the owner, then reaches every phone in five languages', async () => {
  assert.equal((await call('/share', { dish: shared() })).status, 200);
  assert.equal((await call('/share', { dish: { ...shared(), titles: { en: 'Paneer Jowar tikki!' } } }, { phone: 'p2' })).status, 200);
  assert.deepEqual((await call('/dishes')).body.dishes, []);
  const { body } = await owner('list', { state: 'new' });
  assert.equal(body.dishes.length, 1);
  assert.equal(body.dishes[0].asked, 2);
  const id = body.dishes[0].id;
  assert.equal((await call(`/dishes/${id}.jpg`)).status, 404);

  const pic = await owner('picture', { id, looks: 'golden patties' });
  assert.equal(pic.body.image, 'iVBORw0KGgo=');
  assert.match(asked.at(-1).prompt, /Jowar Paneer Tikki, golden patties\. 45 degree/);
  assert.equal((await owner('save', { id, photo: pic.body.image, state: 'ok' })).status, 400, 'only a small JPEG');
  assert.equal((await owner('save', { id, photo: '/9j/4AAQ', state: 'ok' })).status, 200);

  const b = (await call('/dishes')).body;
  assert.equal(b.dishes.length, 1);
  assert.equal(b.dishes[0].photo, true);
  assert.deepEqual(Object.keys(b.dishes[0].steps).sort(), ['en', 'hi', 'kn', 'ta', 'te']);
  assert.equal(b.dishes[0].titles.te, 'జొన్న పనీర్ టిక్కీ');
  assert.deepEqual(b.dishes[0].steps.kn[1], { text: 'ಕನ್ನಡ 2', minutes: 5 });
  assert.equal(b.dishes[0].extra, undefined);
  const p = await call(`/dishes/${id}.jpg`);
  assert.deepEqual([p.headers.get('content-type'), p.body.toString('base64')], ['image/jpeg', '/9j/4AAQ']);
  assert.deepEqual((await call(`/dishes?since=${b.upTo}`)).body.dishes, []);

  await owner('save', { id, state: 'out' });
  const g = (await call(`/dishes?since=${b.upTo}`)).body;
  assert.deepEqual([g.dishes, g.gone], [[], [id]]);
  assert.equal((await call(`/dishes/${id}.jpg`)).status, 404);
});

test('a long book comes in parts and nothing is missed', async () => {
  for (let i = 0; i < 30; i++) {
    await call('/share', { dish: { ...shared(), titles: { en: `Dish number ${String.fromCharCode(97 + i % 26)}${i}` } } }, { phone: `p${i}`, ip: `9.9.9.${i}` });
  }
  for (const d of (await owner('list')).body.dishes) await owner('save', { id: d.id, state: 'ok' });
  const a = (await call('/dishes')).body, b = (await call(`/dishes?since=${a.upTo}`)).body;
  assert.deepEqual([a.dishes.length, a.more, b.dishes.length, b.more], [25, true, 5, false]);
  assert.equal(new Set([...a.dishes, ...b.dishes].map((d) => d.id)).size, 30);
});

test('the owner makes a dish, and can delete it', async () => {
  const r = await owner('make', { text: 'a monsoon snack' });
  assert.equal(r.status, 200);
  assert.equal((await owner('list')).body.dishes.length, 1);
  await owner('remove', { id: r.body.id });
  assert.equal((await owner('list')).body.dishes.length, 0);
});

test('only the owner gets in, and guessing has an end', async () => {
  assert.equal((await call('/owner/list', {})).status, 401);
  assert.equal((await call('/owner/constructor', {}, { owner: 'a long owner key' })).status, 404);
  for (let i = 0; i < 19; i++) await call('/owner/list', {}, { owner: 'guess' });
  assert.equal((await call('/owner/list', {}, { owner: 'a long owner key' })).status, 429);
  assert.equal((await call('/owner/list', {}, { owner: 'a long owner key', ip: '5.5.5.5' })).status, 200);
  env.OWNER_KEY = undefined;
  assert.equal((await call('/owner/list', {}, { owner: 'undefined', ip: '6.6.6.6' })).status, 503);
  const page = await call('/owner');
  assert.match(page.headers.get('content-security-policy'), /default-src 'none'; script-src 'nonce-/);
});

test('sharing has an end, and rubbish is not kept', async () => {
  for (const dish of [undefined, null, 'x', {}, { titles: { en: 'A' } }, { ...shared(), steps: { te: [{ text: 'a' }, { text: 'b' }] } }]) {
    assert.equal((await call('/share', { dish })).status, 400);
  }
  for (let i = 0; i < 10; i++) assert.equal((await call('/share', { dish: shared() })).status, 200);
  assert.equal((await call('/share', { dish: shared() })).status, 429);
});

test('sizes and keys', () => {
  const d = tidy({ ...shared(), titles: { en: 'x'.repeat(500) }, kcal: 1e9, level: 9, steps: { en: [{ text: 'a' }, { text: 'b' }], te: [{ text: 'only one' }] } });
  assert.deepEqual([d.titles.en.length, d.kcal, d.level, d.steps.te], [80, 3000, 3, undefined]);
  assert.equal(key('Jowar & Paneer Tikki (crisp)'), key('paneer jowar tikki'));
});

test('only food they have or asked for is named as left out', async () => {
  answers.json = [{ ...made, not_used: ['pork', 'bananas', 'Rum'] }];
  const r = await call('/genie', { kind: 'dish', lang: 'en', people: 4, have: ['Banana', 'Paneer'], text: 'a snack with rum' });
  assert.deepEqual(r.body.dish.notUsed, ['bananas', 'Rum']);
});

test('other spellings are the same dish', () => {
  assert.equal(key('Akki Roti'), key('Akki rotti (rice flatbread)'));
  assert.equal(key('Kutchhi Dabeli'), key('Kutchi dabeli'));
  assert.notEqual(key('Phapri Thukpa'), key('Vegetable thukpa'));
});

test('knows a dish of the app under a longer, shorter or other name', () => {
  for (const n of ['Goan Ambot Tik', 'Thukpa', 'Kutchhi Dabeli', 'Kachchhi Dabeli', 'Akki Roti', 'Natu Kodi Pulusu with Ragi Sangati', 'Sarson ka Saag', 'Malnad Akki Rotti', 'Mewari Ker Sangri', 'Rayalaseema Ragi Sangati', 'Ulavacharu', 'Gongura Mutton', 'Gongura Chicken', 'Chepala Pulusu', 'Bobbattu', 'Ulava Chaaru']) assert.ok(among(n, BOOK), n);
  for (const n of ['Kangshoi', 'Chakhwi', 'Rugda Bhaji', 'Panchkuta', 'Bamboo Shoot Pulusu']) assert.ok(!among(n, BOOK), n);
});

test('a region the app has no name for becomes Indian', () => {
  assert.equal(tidy({ ...shared(), cuisine: 'Rajasthani' }).cuisine, 'Rajasthani');
  assert.equal(tidy({ ...shared(), cuisine: 'Mewar' }).cuisine, 'Indian');
});

test('a photo only of a dish this server wrote', async () => {
  const { dish } = (await call('/genie', { kind: 'dish', lang: 'en' })).body;
  const ask = { kind: 'photo', title: dish.titles.en, looks: dish.photo, stamp: dish.stamp };
  const before = asked.length;
  assert.equal((await call('/genie', { ...ask, looks: 'something else' })).status, 400);
  assert.equal((await call('/genie', { ...ask, title: 'Something else' })).status, 400);
  assert.equal((await call('/genie', { ...ask, stamp: '' })).status, 400);
  assert.equal(asked.length, before);
  const r = await call('/genie', ask);
  assert.deepEqual(r.body, { image: 'iVBORw0KGgo=' });
  assert.match(asked.at(-1).prompt, /Jowar Paneer Tikki, small round golden brown patties/);
  // Without the owner's key anybody could make the mark.
  delete env.OWNER_KEY;
  const plain = (await call('/genie', { kind: 'dish', lang: 'en' })).body.dish;
  assert.equal(plain.stamp, '');
  assert.equal((await call('/genie', { ...ask, stamp: '' })).status, 400);
});
