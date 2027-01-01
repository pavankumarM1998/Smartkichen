// What a dish is made of, and how a dish from the AI or from a phone is made safe to keep.
import { LANGS, Stop, list, number, text } from './kit.js';

const MEALS = ['breakfast', 'tiffin', 'lunch', 'snack', 'dinner'];
const LOOKS = ['curry', 'dry', 'rice', 'flat', 'soup', 'glass', 'bowl'];
const UNITS = ['g', 'ml', 'pc', 'tsp', 'tbsp'];

/** What one cup holds. The AI likes cups, and without them in the list it called two cups of rice "2 tbsp". */
const CUP = [
  [/water|milk|stock|broth|juice|\boil\b/, 240, 'ml'],
  [/curd|yogh?urt|cream|batter|puree|paste/, 240, 'g'],
  [/flour|besan|maida|\batta\b/, 125, 'g'],
  [/poha|puffed|flakes|murmura|grated|shredded|coconut|cabbage/, 85, 'g'],
  [/nut|cashew|almond|seed/, 140, 'g'],
  [/leaves|spinach|methi|coriander|mint|greens/, 40, 'g'],
  [/rice|dal|lentil|millet|semolina|rava|gram|bean|pea|chana|rajma|wheat|sugar|jaggery|sabudana/, 190, 'g'],
  [/./, 130, 'g'],
];
const cups = (i) => {
  if (i?.unit !== 'cup') return i;
  const [, one, unit] = CUP.find(([re]) => re.test(String(i.name ?? '').toLowerCase())) ?? CUP.at(-1);
  return { ...i, quantity: Number(i.quantity) * one, unit };
};

/** Roughly how much food there is for one person, in grams, without water. */
export const portion = (d) =>
  d.ingredients.reduce((sum, { name, qty, unit }) => {
    const n = name.toLowerCase();
    if (/\bwater\b|\bsalt\b/.test(n)) return sum;
    const small = /garlic|clove|chill|lea(f|ves)|cardamom|cinnamon|anise|pepper|ginger|saffron|nutmeg|mace/.test(n);
    return sum + qty * { g: 1, ml: 1, tsp: 4, tbsp: 12, pc: small ? 3 : 60 }[unit];
  }, 0) / d.serves;

/** The regions the app knows, and has names for in every language. */
const REGIONS = [
  'Indian', 'Andhra', 'Telangana', 'Tamil', 'Karnataka', 'Kerala', 'Punjabi', 'Uttar Pradesh',
  'Rajasthani', 'Gujarati', 'Maharashtrian', 'Goan', 'Bengali', 'Odia', 'Bihari', 'Kashmiri',
  'Madhya Pradesh', 'North East', 'Everyday', 'South Indian', 'North Indian', 'Indo-Chinese', 'Italian', 'Mediterranean',
  'Asian', 'Global',
];

/** For the drawing that stands in until there is a photo. */
const COLORS = {
  'dark brown': '6B3E1E', 'red brown': 'A3472A', brown: '96602F', golden: 'C99A3A', yellow: 'D9B23C', orange: 'D9772B', red: 'B23A2A', green: '7C9440', 'dark green': '4F6B34',
  cream: 'E6D3A8', white: 'EFE9DC', pink: 'D98C95', purple: '7B4A72', black: '3A2C26',
};

/** A name without what stands in brackets. */
export const plain = (s) => s.replace(/\s*[([][^)\]]*[)\]]/g, '').trim() || s;

const str = { type: 'string' };
const num = { type: 'number' };
const int = { type: 'integer' };
export const obj = (properties) => ({
  type: 'object',
  properties,
  required: Object.keys(properties),
  additionalProperties: false,
});

/** What the AI fills in. Always English, so that it can be translated into any language. */
export const dishSchema = obj({
  title: { ...str, description: 'Name of the dish in English letters, without brackets' },
  cuisine: { ...str, enum: REGIONS, description: 'The region it comes from. South Indian, North Indian and Indian only when it belongs to no single state. Global for other countries, Everyday for simple home food from anywhere' },
  why: { ...str, description: 'One or two sentences: what it is and why it is good' },
  meals: { type: 'array', items: { type: 'string', enum: MEALS } },
  level: { type: 'integer', enum: [1, 2, 3], description: '1 easy, 2 medium, 3 needs practice' },
  prep_minutes: int,
  cook_minutes: int,
  looks_like: { type: 'string', enum: LOOKS, description: 'How it is served. flat = dosa, roti, omelette; glass = a drink' },
  color: { ...str, enum: Object.keys(COLORS), description: 'Main colour of the finished food' },
  photo: { ...str, description: 'How the finished dish looks to someone who does not know it: shape, size, colours, texture, garnish, plate or bowl. Under 35 words' },
  ingredients: {
    type: 'array',
    items: obj({ name: { ...str, description: 'Plain English name of one food, such as "jowar flour", "toor dal" or "curry leaves"' }, quantity: num, unit: { type: 'string', enum: [...UNITS, 'cup'] }, optional: { type: 'boolean' } }),
  },
  steps: { type: 'array', items: obj({ text: str, timer_minutes: { ...int, description: '0 when no timer helps' } }) },
  kcal: num,
  protein_g: num,
  carbs_g: num,
  fat_g: num,
  cost_inr: num,
  not_used: { type: 'array', items: str },
});

/** The AI's answer in the shape that is kept and sent to phones. */
export const fromAi = (j, serves) =>
  tidy({
    titles: { en: plain(text(j.title, 120)) },
    cuisine: j.cuisine,
    why: { en: j.why },
    meals: j.meals,
    level: j.level,
    prep: j.prep_minutes,
    cook: j.cook_minutes,
    looks: j.looks_like,
    color: COLORS[j.color],
    photo: j.photo,
    serves,
    ingredients: list(j.ingredients, 40).map(cups).map((i) => ({ name: i?.name, qty: i?.quantity, unit: i?.unit, optional: i?.optional })),
    steps: { en: list(j.steps, 30).map((s) => ({ text: s?.text, minutes: s?.timer_minutes })) },
    kcal: j.kcal,
    protein: j.protein_g,
    carbs: j.carbs_g,
    fat: j.fat_g,
    cost: j.cost_inr,
    notUsed: j.not_used,
  });

/** Keeps only what belongs in a dish, within sensible sizes. Throws when it is not one. */
export function tidy(d) {
  if (typeof d !== 'object' || d === null) throw new Stop('bad');
  const words = (v, most) =>
    Object.fromEntries(LANGS.map((l) => [l, text(v?.[l], most)]).filter(([, s]) => s !== ''));
  const ingredients = list(d.ingredients, 40)
    .map((i) => ({
      name: text(i?.name, 60),
      qty: Math.round(number(i?.qty, 0, 5000, 0) * 100) / 100,
      unit: UNITS.includes(i?.unit) ? i.unit : 'g',
      optional: i?.optional === true,
      // What the food is called in other languages, for the app to show when it does not know it.
      names: words(i?.names, 60),
    }))
    .filter((i) => i.name !== '' && i.qty > 0);
  const steps = {};
  for (const l of LANGS) {
    const s = list(d.steps?.[l], 30)
      .map((s) => ({ text: text(s?.text, 900), minutes: Math.round(number(s?.minutes, 0, 1440, 0)) }))
      .filter((s) => s.text !== '');
    if (s.length > 0) steps[l] = s;
  }
  const out = {
    titles: words(d.titles, 80),
    cuisine: REGIONS.includes(d.cuisine) ? d.cuisine : 'Indian',
    why: words(d.why, 500),
    meals: list(d.meals, 5).filter((m) => MEALS.includes(m)),
    level: Math.round(number(d.level, 1, 3, 2)),
    prep: Math.round(number(d.prep, 0, 1440, 10)),
    cook: Math.round(number(d.cook, 0, 1440, 20)),
    looks: LOOKS.includes(d.looks) ? d.looks : 'bowl',
    color: /^#?[0-9a-f]{6}$/i.test(d.color ?? '') ? d.color.replace('#', '').toUpperCase() : 'C97A2B',
    photo: text(d.photo, 300),
    serves: Math.round(number(d.serves, 1, 20, 4)),
    ingredients,
    steps,
    kcal: Math.round(number(d.kcal, 0, 3000, 0)),
    protein: Math.round(number(d.protein, 0, 300, 0)),
    carbs: Math.round(number(d.carbs, 0, 500, 0)),
    fat: Math.round(number(d.fat, 0, 300, 0)),
    cost: Math.round(number(d.cost, 0, 5000, 0)),
    notUsed: list(d.notUsed, 20).map((s) => text(s, 60)).filter((s) => s !== ''),
  };
  if (!out.titles.en || ingredients.length < 2 || !(steps.en?.length >= 2)) throw new Stop('bad');
  if (out.meals.length === 0) out.meals = ['lunch', 'dinner'];
  // Steps in another language must match the English ones, or the timers would be on the wrong step.
  for (const l of LANGS) if (steps[l] && steps[l].length !== steps.en.length) delete steps[l];
  return out;
}

/** The same for the many ways to spell an Indian word in English letters: roti and rotti, kutchi and kutchhi. */
const sound = (w) =>
  w
    .replace(/t?ch+/g, 'c')
    .replace(/ph/g, 'f')
    .replace(/([bcdgjkpst])h+/g, '$1')
    .replace(/ee|ie$|y$/g, 'i')
    .replace(/oo|ou/g, 'u')
    .replace(/w/g, 'v')
    .replace(/z/g, 'j')
    .replace(/(.)\1+/g, '$1');

/** Words in a name that don't make it another dish. */
const LITTLE = new Set(
  'andhra telangana hyderabad hyderabadi tamil tamilnadu chettinad karnataka kannada mangalore udupi kodagu kerala malabar punjab punjabi lucknow lucknowi awadhi rajasthan rajasthani marwari gujarat gujarati kutch kutchi kachchi kathiawadi maharashtra maharashtrian marathi kolhapuri malvani konkani goa goan bengal bengali odia odisha orissa bihar bihari kashmir kashmiri bhopali indori assam assamese manipur manipuri naga sikkim sikkimese malnad mewari rayalaseema khandeshi vidarbha kathiawari saurashtra himachali kumaoni garhwali bhojpuri mithila bundelkhandi ladakhi khasi mizo tripuri thanjavur madurai kongu indian coastal style traditional authentic special classic homemade village rustic spicy ka ki ke da di de the a'.split(' ').map(sound),
);
/** Other words for the same food, in the spelling of [sound]. */
const SAME = new Map(
  'mutton mamsam mamsa maans mangsho gosht ghosht|chicken kodi koli kozhi murgh murg|fish chepala chepa meen meenu macher machli machhi maach|prawn prawns shrimp royyala royya jhinga chingri chemmeen eral|egg eggs guddu anda muttai motte|curry koora kura sabzi sabji subzi'
    .split('|').flatMap((all) => all.split(' ').map((w, _, [first]) => [sound(w), sound(first)])),
);
const core = (title) => {
  const all = plain(title).toLowerCase().normalize('NFKD').replace(/[^a-z0-9 ]/g, '').split(/\s+/).filter(Boolean);
  const end = all.findIndex((w) => w === 'with' || w === 'served');
  const words = (end > 0 ? all.slice(0, end) : all).map(sound), main = words.filter((w) => !LITTLE.has(w));
  return (main.length ? main : words).map((w) => SAME.get(w) ?? w);
};

const joined = (words) => words.join('').replace(/(.)\1+/g, '$1');

/** The same word, or a long one with one letter more, less or different: bobbatlu and bobbattu. */
export function near(a, b) {
  if (a === b) return true;
  if (Math.min(a.length, b.length) < 6 || Math.abs(a.length - b.length) > 1) return false;
  let i = 0;
  while (a[i] === b[i]) i++;
  return a.slice(i + (a.length >= b.length ? 1 : 0)) === b.slice(i + (b.length >= a.length ? 1 : 0));
}

/**
 * Whether one of [names] is this dish: "Goan Ambot Tik" is "Ambot tik (sour fish)", "Thukpa" is "Vegetable thukpa",
 * and "Ulavacharu" is "Ulava charu".
 */
export function among(title, names) {
  const a = core(title);
  return names.some((n) => {
    const b = core(n);
    return a.every((w) => b.some((x) => near(w, x))) || near(joined(a), joined(b));
  });
}

/** Two dishes with the same key are the same dish. */
export const key = (title) =>
  title
    .toLowerCase()
    .normalize('NFKD')
    .replace(/\([^)]*\)/g, ' ')
    .replace(/[^a-z0-9 ]/g, '')
    .split(/\s+/)
    .filter(Boolean)
    .map(sound)
    .sort()
    .join(' ');
