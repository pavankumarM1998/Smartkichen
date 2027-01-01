// Everything that is asked of the AI. To change the AI, change this file only: the app does not know which one it is.
import { LANGS, Stop, list, text } from './kit.js';
import { BOOK } from './book.js';
import { among, dishSchema, fromAi, obj, plain, portion } from './dish.js';

const TEXT = '@cf/google/gemma-4-26b-a4b-it';
const PICTURE = '@cf/black-forest-labs/flux-2-klein-4b';

// Units ("neurons") from developers.cloudflare.com/workers-ai/platform/pricing, per token or picture.
const COST = { textIn: 9091e-6, textOut: 27273e-6, picture: 104.2 };

const LANGUAGE = { en: 'English', te: 'Telugu', hi: 'Hindi', ta: 'Tamil', kn: 'Kannada' };
const SPOKEN = Object.fromEntries(
  Object.entries(LANGUAGE).map(([l, name]) => [l, l === 'en' ? 'Write in simple, clear English.' : `Write in simple, everyday ${name} in its own script, as spoken in a home kitchen. No words in any other script.`]),
);

/** The words that the recipes in the app use. */
const KITCHEN = {
  te: 'low flame సన్నని మంట, medium flame మధ్యస్థ మంట, high flame పెద్ద మంట, tawa పెనం, kadai కడాయి, ladle or spatula గరిటె, tempering తాలింపు, cook a roti or dosa కాల్చండి, whistle విజిల్',
  hi: 'low flame धीमी आँच, medium flame मध्यम आँच, high flame तेज़ आँच, tawa तवा, kadai कड़ाही, ladle or spatula कलछी, tempering तड़का, cook a roti सेंकें, whistle सीटी',
  ta: 'low flame சிறு தீ, medium flame மிதமான தீ, high flame அதிக தீ, tawa தோசைக்கல், kadai வாணலி, ladle or spatula கரண்டி, tempering தாளிப்பு, sauté வதக்கவும், whistle விசில்',
  kn: 'low flame ಸಣ್ಣ ಉರಿ, medium flame ಮಧ್ಯಮ ಉರಿ, high flame ದೊಡ್ಡ ಉರಿ, tawa ಕಾವಲಿ, kadai ಬಾಣಲೆ, ladle or spatula ಸೌಟು, tempering ಒಗ್ಗರಣೆ, whistle ಸೀಟಿ',
};

// ── Letters ────────────────────────────────────────────────────────────────
// The model sometimes slips a word of another script into a sentence. That can be seen without knowing the language.

const LETTERS = { en: /\p{Script=Latin}/gu, te: /\p{Script=Telugu}/gu, hi: /\p{Script=Devanagari}/gu, ta: /\p{Script=Tamil}/gu, kn: /\p{Script=Kannada}/gu };

/** Whether [s] has letters that do not belong in [lang]. */
export const strange = (s, lang) => /\p{L}/u.test(s.replace(LETTERS[lang], ''));

/** Everyday digits, and no Hindi full stop in the other languages. */
const even = (s, lang) => {
  const t = s.replace(/[०-९౦-౯௦-௯೦-೯]/g, (c) => String((c.charCodeAt(0) & 0x7f) - 0x66));
  return lang === 'hi' ? t : t.replace(/।/g, '.');
};

/** Without stray letters of a third script. English words are left: they can be read. */
function without(s, lang) {
  const all = s.match(/\p{L}\p{M}*/gu) ?? [], odd = all.filter((c) => strange(c, lang) && strange(c, 'en'));
  // More than a few: then it is meant, such as an answer in the language of the question.
  if (lang === 'en' || odd.length * 5 > all.length) return s;
  return s.replace(/\p{L}\p{M}*/gu, (c) => (odd.includes(c) ? '' : c)).replace(/ {2,}/g, ' ').trim();
}

/** Runs a model; [bill] adds up what it used. */
async function run(env, model, input) {
  try {
    return await env.AI.run(model, input);
  } catch (e) {
    const m = String(e?.message ?? e);
    console.error(model, m);
    throw /4006|daily free allocation|neurons/i.test(m) ? new Stop('limit', 429) : new Stop('busy', 503);
  }
}

/**
 * The same question takes three seconds on one of Cloudflare's computers and twenty-five on another. When there is
 * no answer after [late] seconds, it is asked again, and the first answer counts. Both are paid for.
 */
async function soonest(start, late, again) {
  const first = start();
  let timer;
  const waited = new Promise((done) => (timer = setTimeout(done, late * 1000, 'late')));
  try {
    const r = await Promise.race([first, waited]);
    if (r !== 'late') return r;
  } finally {
    clearTimeout(timer);
  }
  again();
  return Promise.any([first, start()]).catch((e) => {
    throw e.errors[0];
  });
}

async function ask(env, bill, { system, messages, schema, most, heat, late = 20 }) {
  for (let go = 0; go < 2; go++) {
    let times = 1;
    const input = {
      messages: [{ role: 'system', content: `${system}\n\nAnswer with compact JSON on a single line, without line breaks or spaces between its parts.` }, ...messages],
      // Now and then the model writes empty lines without end. This stops it at the first ones, so that the second try comes soon.
      stop: ['\n\n', '\n \n', '\n  \n', '\n    \n'],
      response_format: { type: 'json_schema', json_schema: { name: 'answer', schema, strict: true } },
      chat_template_kwargs: { enable_thinking: false },
      max_completion_tokens: most,
      temperature: heat,
    };
    const r = await soonest(() => run(env, TEXT, input), env.LATE ?? late, () => times++);
    bill.units += times * ((r?.usage?.prompt_tokens ?? 1500) * COST.textIn + (r?.usage?.completion_tokens ?? most) * COST.textOut);
    const said = r?.choices?.[0]?.message?.content ?? r?.response;
    try {
      const j = typeof said === 'string' ? JSON.parse(said.replace(/^[^{]*|[^}]*$/g, '')) : said;
      if (j && typeof j === 'object') return j;
    } catch {
      // Once more, then give up. Only the size and the last letters are written down, for finding the fault.
      console.error('broken answer', r?.choices?.[0]?.finish_reason, r?.usage?.completion_tokens, JSON.stringify(String(said).slice(-80)));
    }
  }
  throw new Stop('busy', 503);
}

/** Adds a language to a dish: its name, what it is, its foods and every step. */
export async function addLanguage(env, bill, dish, lang) {
  if (dish.steps[lang] && dish.why[lang]) return dish;
  const name = LANGUAGE[lang], en = dish.steps.en.map((s) => s.text);
  const from = [dish.titles.en, dish.why.en ?? dish.titles.en, ...en];
  const best = from.map(() => '');
  let foods = [];
  for (let go = 0; go < 2 && (go === 0 || best.some((s) => s === '' || strange(s, lang))); go++) {
    const j = await ask(env, bill, {
      system: `You translate recipes into ${name} for a kitchen app. Write the way a good ${name} cookbook or a grandmother would say it: simple, natural and polite, in short sentences that sound right when read aloud. Say what the English means, not word for word. Use standard ${name} spelling, not dialect or slang, and real ${name} words for foods and kitchen work. Write English words only when people have no other word for it, and then in ${name} script. Only ${name} letters, and no brackets.

Use these words: ${KITCHEN[lang]}.

Keep every amount, time and flame level. Give exactly one step for each step, in the same order. "title" is the name of the dish the way ${name} people say it; keep the sound of a dish name that has no ${name} name. "foods" are the names of the foods, one for each, in the same order.`,
      schema: obj({ title: { type: 'string' }, about: { type: 'string' }, foods: { type: 'array', items: { type: 'string' } }, steps: { type: 'array', items: { type: 'string' } } }),
      most: 3500,
      late: 12,
      heat: 0.2 + go * 0.2,
      messages: [{ role: 'user', content: JSON.stringify({ title: from[0], about: from[1], foods: dish.ingredients.map((i) => i.name), steps: en }) }],
    });
    const said = list(j.foods, 40).map((s) => even(text(s, 60), lang));
    // Only a help: without them the app shows the English names of the foods that it does not know.
    if (said.length === dish.ingredients.length) foods = said.map((s) => (strange(s, lang) ? '' : s));
    const steps = list(j.steps, 40);
    // A step too many or too few would put the timers in the wrong place.
    if (steps.length !== en.length) continue;
    [j.title, j.about, ...steps].forEach((s, i) => {
      const t = even(text(s, 900), lang);
      if (t !== '' && (best[i] === '' || (strange(best[i], lang) && !strange(t, lang)))) best[i] = t;
    });
  }
  const [title, why, ...steps] = best.map((s) => without(s, lang));
  if (why === '' || steps.some((s) => s === '')) throw new Stop('busy', 503);
  return {
    ...dish,
    titles: { ...dish.titles, [lang]: dish.titles[lang] || title || dish.titles.en },
    why: { ...dish.why, [lang]: why },
    ingredients: dish.ingredients.map((i, n) => (foods[n] ? { ...i, names: { ...i.names, [lang]: foods[n] } } : i)),
    steps: { ...dish.steps, [lang]: steps.map((s, i) => ({ text: s, minutes: dish.steps.en[i].minutes })) },
  };
}

const COOK = (people) => `You are the cook inside CookGenie, a kitchen app used mostly by Indian families. You write recipes people can follow at the stove, often while the app reads each step aloud.

They may ask in any language. Write everything in simple, clear English.

A good recipe here:
- is a real regional dish, or a new one that an experienced cook would call sensible. Never force foods together that do not belong together: leave them out and list them in not_used.
- is cooked the way it is cooked in the region it comes from, with what an Indian kitchen has: a kadai, a tawa, a pressure cooker, a mixer, a damp cloth. No oven, parchment or food processor unless the dish needs it.
- uses mostly what they have. Salt, oil, turmeric, chilli powder, cumin, mustard seeds and pepper are always at home.
- lists every food that the steps use, salt, oil and water included, each once, by its plain English name: "jowar flour", never "jonna pindi". Flour, dal, rice, nuts, vegetables and meat in g, liquids in ml, and only things that are counted, such as eggs or green chillies, in pc. tsp and tbsp are only for spices, salt, oil and other small amounts.
- has 5 to 9 steps of one to three short sentences, with the flame level and what to look, smell or listen for. A step has timer_minutes only when a timer helps, otherwise 0.
- is safe: chicken, egg, fish, rajma and similar foods are fully cooked, and a step says how to tell.
- never has a food that someone at home is allergic to or does not eat, not even as optional.
Quantities are for ${people} servings. One person eats about 60 to 80 g of dry rice, flour or millet, 30 to 40 g of dry dal, and 100 to 150 g of vegetables, paneer or meat; multiply by ${people} and check that nobody stays hungry. Nutrition and cost are per serving, with cost in Indian rupees at normal shop prices. meals has tiffin only when it still tastes good four hours after packing.

"title" is the name of the dish alone, without brackets. "why" says in one or two sentences what it is and why it is good.
"cuisine" is the region: a state when it belongs to one (a dish of Telugu homes is Andhra or Telangana); South Indian, North Indian or Indian only when it belongs to none; Global for other countries.
"looks_like" is curry for gravies and dals, dry for dry vegetables and fried snacks, rice for rice dishes, flat for dosa, roti and omelette, soup for rasam and soups, glass only for drinks, bowl for the rest.
"photo" describes the finished dish for a photographer who has never seen it, in 20 to 35 words: the shape and size of the pieces, colours, texture, what lies on top, and the plate or bowl it is served in.`;

const home = (q) =>
  [
    `The household:\n${text(q.home, 2500) || `Cooking for ${q.people}.`}`,
    q.have.length ? `In the kitchen: ${q.have.join(', ')}.` : '',
    q.useFirst.length ? `Going bad soon, so use these if they fit: ${q.useFirst.join(', ')}.` : '',
  ]
    .filter(Boolean)
    .join('\n');

const notThese = (q) => (q.known.length ? `They already have recipes for these, so choose something else: ${q.known.join(', ')}.` : '');

/** One new dish, in English and in [q.lang]. */
export async function makeDish(env, bill, q) {
  const wish = text(q.text, 600);
  let best;
  for (let go = 0; go < 2; go++) {
    const j = await ask(env, bill, {
      system: COOK(q.people),
      schema: dishSchema,
      most: 3500,
      heat: 0.6,
      messages: [
        {
          role: 'user',
          content: [
            home(q),
            notThese(q),
            wish ? `What they asked for: ${wish}` : 'Surprise them with one dish they will not know yet.',
            go > 0 ? `Your last recipe had far too little food for ${q.people} people. Give every amount in the right unit.` : '',
            'Create the recipe.',
          ]
            .filter(Boolean)
            .join('\n\n'),
        },
      ],
    });
    const dish = fromAi(j, q.people);
    if (!best || portion(dish) > portion(best)) best = dish;
    // A chutney or a sweet can be small, a meal can't. Drinks are mostly water.
    if (best.looks === 'glass' || portion(best) >= (best.meals.every((m) => m === 'snack') ? 25 : 50)) break;
  }
  // Only food they have or asked for is worth a word. What nobody here eats is not "left out".
  const theirs = `${q.have.join(' ')} ${q.useFirst.join(' ')} ${wish}`.toLowerCase();
  best.notUsed = best.notUsed.filter((n) => theirs.includes(n.toLowerCase().replace(/s$/, '')));
  return spoken(env, bill, best, q.lang);
}

/** The same dish, changed in a way the person chose. */
export async function rework(env, bill, q) {
  const j = await ask(env, bill, {
    system: COOK(q.people),
    schema: dishSchema,
    most: 3500,
    heat: 0.4,
    messages: [
      {
        role: 'user',
        content: `${home(q)}\n\nRework this dish: ${text(q.text, 300)}\nKeep what makes it recognisable, and say in "why" what the main changes are.\n\n${text(JSON.stringify(q.dish ?? {}, (k, v) => (k === 'names' ? undefined : v)), 7000)}`,
      },
    ],
  });
  return spoken(env, bill, fromAi(j, q.people), q.lang);
}

async function spoken(env, bill, dish, lang) {
  if (lang === 'en') return dish;
  try {
    return await addLanguage(env, bill, dish, lang);
  } catch {
    // Better a dish in English than none.
    return dish;
  }
}

/** Where to look when they did not say. Different ones each time, so that the answers differ too. */
const CORNERS = [
  'Kodagu', 'Malnad', 'Udupi', 'North Karnataka', 'Malabar', 'Kuttanad', 'Kanyakumari', 'Kongu Nadu', 'Thanjavur', 'Rayalaseema', 'Konaseema', 'Srikakulam',
  'the villages of Telangana', 'Vidarbha', 'Konkan', 'Khandesh', 'Goa', 'Kutch', 'Kathiawar', 'Surat', 'Marwar', 'Mewar', 'Bundelkhand', 'Malwa', 'Awadh', 'Kumaon',
  'Garhwal', 'Himachal', 'Ladakh', 'Kashmir', 'the villages of Punjab', 'Mithila', 'Jharkhand', 'Chhattisgarh', 'Koraput', 'Sambalpur', 'the villages of Bengal', 'Assam',
  'Meghalaya', 'Manipur', 'Nagaland', 'Mizoram', 'Tripura', 'Sikkim', 'the Parsis', 'the Bohras', 'the Sindhis',
];
const some = (l, n) => l.map((v) => [Math.random(), v]).sort((a, b) => a[0] - b[0]).slice(0, n).map(([, v]) => v);

/** New dishes to choose from. First only names, which is quick, without those the app has; then a line about each. */
export async function ideas(env, bill, q) {
  const local = q.lang !== 'en', name = LANGUAGE[q.lang], wish = text(q.text, 400);
  const fresh = [], no = [...q.known];
  for (let go = 0; go < 2 && fresh.length < 4; go++) {
    const j = await ask(env, bill, {
      system: `You know the food of every corner of India. CookGenie, a kitchen app, already has more than 550 recipes, among them the well known dishes of every state. Name sixteen dishes that are not among them: real village, community, temple, tribal, coastal or seasonal dishes that even a good home cook from another state has probably never heard of. Nothing that restaurants or cookbooks usually have. Only names that people really use for a dish, never a description such as "spiced millet porridge", and only when you are sure what the dish is. They must suit everyone in the household.
"names" are full names in English letters, without brackets, explanations or words such as tribal, temple and village. Each has two to four words that tell one dish from all others, the way "Natu kodi pulusu" and "Kutchi dabeli" do.`,
      schema: obj({ names: { type: 'array', items: { type: 'string' } } }),
      most: 500,
      late: 7,
      heat: 0.9,
      messages: [
        {
          role: 'user',
          // What is in the kitchen is left out: with it, every idea is made of the same few foods.
          content: [
            home({ ...q, have: [] }),
            no.length ? `Not these, nor anything like them: ${no.slice(-90).join(', ')}.` : '',
            wish ? `They asked for this, and every name must fit it: ${wish}` : `Look this time in ${some(CORNERS, 6).join(', ')}.`,
          ]
            .filter(Boolean)
            .join('\n\n'),
        },
      ],
    });
    for (const n of list(j.names, 20).map((s) => plain(text(s, 80))).filter(Boolean)) {
      if (among(n, BOOK) || among(n, q.known) || among(n, fresh)) no.push(n);
      else fresh.push(n);
    }
  }
  if (fresh.length === 0) throw new Stop('busy', 503);
  const j = await ask(env, bill, {
    system: `You suggest dishes in CookGenie, a kitchen app used mostly by Indian families. You get names of dishes. Choose the six best for this household and for what they asked, and leave out any that doesn't fit what they asked for, that you can't describe with certainty, that doesn't suit someone at home, or that is only another name for an everyday dish.
"title" is the name as given. ${local ? `"title_local" is the same name the way people say it in ${name}, in its own script. ` : ''}"about" is one short sentence in simple, natural ${name}: the main foods in it, how it is made and where it is from. ${local ? `Only ${name} letters in "title_local" and "about".` : ''}`,
    schema: obj({
      ideas: {
        type: 'array',
        items: obj({ title: { type: 'string' }, ...(local ? { title_local: { type: 'string' } } : {}), about: { type: 'string' } }),
      },
    }),
    most: 1400,
    late: 8,
    heat: 0.4,
    messages: [{ role: 'user', content: [home({ ...q, have: [] }), wish ? `What they asked for: ${wish}` : '', `The names: ${fresh.slice(0, 12).join(', ')}.`].filter(Boolean).join('\n\n') }],
  });
  const found = list(j.ideas, 8)
    .map((i) => ({ title: plain(text(i?.title, 80)), local: plain(even(text(i?.title_local, 80), q.lang)), about: even(text(i?.about, 300), q.lang) }))
    .filter((i) => i.title !== '' && i.about !== '' && !among(i.title, BOOK))
    .map((i) => ({ ...i, local: i.local || i.title, odd: local && (strange(i.about, q.lang) || strange(i.local, q.lang)) }));
  if (found.length === 0) throw new Stop('busy', 503);
  // Ideas with a stray word in them only when there is nothing better.
  const clean = found.filter((i) => !i.odd);
  return (clean.length >= 3 ? clean : found).map(({ title, local, about }) => ({ title, local: without(local, q.lang), about: without(about, q.lang) }));
}

export async function chat(env, bill, q) {
  const messages = list(q.messages, 16)
    .map((m) => ({ role: m?.mine === true ? 'user' : 'assistant', content: text(m?.text, 1500) }))
    .filter((m) => m.content !== '')
    .slice(-12);
  while (messages.length > 0 && messages[0].role !== 'user') messages.shift();
  if (messages.at(-1)?.role !== 'user') throw new Stop('bad');
  const j = await ask(env, bill, {
    system: `You are the Genie in CookGenie, a kitchen app used mostly by Indian families. You answer questions about cooking, ingredients, storage, leftovers and meal ideas, like a friend who cooks very well.

${home(q)}

${SPOKEN[q.lang]} Keep replies short enough to read while cooking: two to five sentences, plain text with no markdown. If food may be unsafe to eat, say so clearly. For medical questions, suggest asking a doctor. Food customs, history and where a dish comes from are kitchen questions too. If they ask about something unrelated to food or the kitchen, say briefly that you can only help in the kitchen.
"shopping_items" are things worth buying for what you suggested, in English with amounts, like "tomato 500 g"; usually empty. "dish" is the name in English letters of the one dish you suggest cooking, or an empty string.`,
    schema: obj({ reply: { type: 'string' }, shopping_items: { type: 'array', items: { type: 'string' } }, dish: { type: 'string' } }),
    most: 900,
    heat: 0.3,
    messages,
  });
  const reply = without(even(text(j.reply, 3000), q.lang), q.lang);
  if (!reply) throw new Stop('busy', 503);
  return { reply, shopping: list(j.shopping_items, 20).map((s) => text(s, 60)).filter(Boolean), dish: text(j.dish, 80) };
}

/** What is on a photo of a fridge, a shelf or a bill. */
export async function scan(env, bill, q) {
  if (typeof q.image !== 'string' || !/^data:image\/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+$/.test(q.image)) throw new Stop('bad');
  const j = await ask(env, bill, {
    system:
      'You read photos for a kitchen app used in India, so expect Indian groceries, loose vegetables in bags and steel or plastic boxes. List only food and drink. Never invent an item: leave out anything you cannot make out, and set sure to false when you are guessing.',
    schema: obj({
      items: {
        type: 'array',
        items: obj({
          name: { type: 'string', description: 'Plain English name, no brand' },
          quantity: { type: 'number' },
          unit: { type: 'string', enum: ['g', 'kg', 'ml', 'l', 'pc'] },
          sure: { type: 'boolean' },
        }),
      },
    }),
    most: 1800,
    heat: 0,
    messages: [
      {
        role: 'user',
        content: [
          { type: 'image_url', image_url: { url: q.image } },
          {
            type: 'text',
            text: q.bill
              ? 'This is a grocery bill. List each food item with the amount bought. Bills use short names (e.g. "TOOR DAL 1KG", "SM RICE 5K"); write the plain name.'
              : 'This is a fridge, shelf or shopping bag. List the ingredients you can see with an estimate of how much there is.',
          },
        ],
      },
    ],
  });
  return list(j.items, 60)
    .map((i) => ({ name: text(i?.name, 60), quantity: Number(i?.quantity) || 0, unit: ['g', 'kg', 'ml', 'l', 'pc'].includes(i?.unit) ? i.unit : 'pc', sure: i?.sure === true }))
    .filter((i) => i.name !== '' && i.quantity > 0);
}

/** A photo in the style of all the other dishes (tool/photos/style.json). Base64. */
export async function picture(env, bill, dish, seed) {
  const form = new FormData();
  form.append(
    'prompt',
    `Professional food photograph of ${dish.titles.en}, ${dish.photo || dish.why?.en || ''}. 45 degree angle, soft warm natural window light from the left, dark wooden table, shallow depth of field, clean uncluttered background, appetising natural colours, realistic texture, no people, no text.`,
  );
  form.append('width', '1024');
  form.append('height', '768');
  form.append('seed', String(seed));
  const body = new Response(form);
  const r = await run(env, PICTURE, { multipart: { body: body.body, contentType: body.headers.get('content-type') } });
  bill.units += COST.picture;
  if (typeof r?.image !== 'string') throw new Stop('busy', 503);
  return r.image;
}

export const allLanguages = async (env, bill, dish) => {
  const rest = LANGS.filter((l) => l !== 'en' && !(dish.steps[l] && dish.why[l]));
  for (const d of await Promise.all(rest.map((l) => addLanguage(env, bill, dish, l)))) {
    dish = { ...dish, titles: { ...d.titles, ...dish.titles }, why: { ...d.why, ...dish.why }, steps: { ...d.steps, ...dish.steps } };
  }
  return dish;
};
