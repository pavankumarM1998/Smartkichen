// What a dish is made of, and how a dish from the AI or from a phone is made safe to keep.
import { LANGS, Stop, list, number, text } from './kit.js';

const MEALS = ['breakfast', 'tiffin', 'lunch', 'snack', 'dinner'];
const LOOKS = ['curry', 'dry', 'rice', 'flat', 'soup', 'glass', 'bowl'];
const UNITS = ['g', 'ml', 'pc', 'tsp', 'tbsp'];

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
    items: obj({ name: { ...str, description: 'Plain English name of one food, such as "jowar flour", "toor dal" or "curry leaves"' }, quantity: num, unit: { type: 'string', enum: UNITS }, optional: { type: 'boolean' } }),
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
    ingredients: list(j.ingredients, 40).map((i) => ({ name: i?.name, qty: i?.quantity, unit: i?.unit, optional: i?.optional })),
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

/** Two dishes with the same key are the same dish. */
export const key = (title) =>
  title
    .toLowerCase()
    .normalize('NFKD')
    .replace(/\([^)]*\)/g, ' ')
    .replace(/[^a-z0-9 ]/g, '')
    .split(/\s+/)
    .filter(Boolean)
    .sort()
    .join(' ');
