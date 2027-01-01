import 'dart:math';

import '../core/units.dart';
import '../data/ingredients.dart';
import '../models.dart';
import 'calendar.dart';

/// A key that works for both catalogue ingredients and things people type in.
String ingKey(String? ingId, String name) => ingId ?? 'x:${name.trim().toLowerCase()}';

// ── Diet and allergy rules ───────────────────────────────────────────────

/// Allergies are strict: a recipe with the allergen is never suggested, even
/// when the ingredient is optional, because the steps may still mention it.
bool allergic(Ing? ing, Profile p) =>
    ing != null &&
    (ing.tags.any(p.allergies.contains) || p.family.any((f) => ing.tags.any(f.allergies.contains)));

/// Words that give away what is in a food, for names that are not exactly in
/// the catalogue: an AI writes "cashew paste" and "egg noodles". The second
/// pattern is taken out of the name first: coconut is no nut.
final _words = <String, (RegExp, RegExp?)>{
  'dairy': (
    RegExp('milk|curd|dahi|yog|cheese|paneer|chenna|cream|malai|butter|ghee|khoya|khoa|mawa|mava|whey|rabri|rabdi|lassi|casein|mozzarella|parmesan|cheddar|ricotta|feta|mascarpone'),
    RegExp('(coconut|almond|cashew|oat|rice|soya?|(pea)?nut|vegan|plant) (milk|cream|butter|curd|yogh?urt|cheese|paneer)|bean curd|butter ?(beans?|fruit|nut)|cocoa butter|cream of tartar|creamy'),
  ),
  'gluten': (
    RegExp(r'wheat|flour|bread|noodle|pasta|barley|\bbuns?\b|\bpav\b|tortilla|seitan|couscous|maida|\batta|sooji|suji|rava|semolina|vermicelli|semiya|seviyan|sevai|dalia|macaroni|spaghetti|biscuit|rusk|cracker|\broti|chapati|paratha|\bnaan|pastry|\bfilo|\bmalt|\brye\b|soya? sauce'),
    RegExp('(rice|jowar|sorghum|ragi|bajra|millet|corn|maize|besan|gram|chickpea|chana|amaranth|rajgira|chestnut|singhara|coconut|almond|tapioca|sago|potato|arrowroot|moong|urad|dal|lentil|soya?|banana|jackfruit|quinoa|sama|varai|kuttu|buckwheat) ?(flour|noodles?|rava|sooji|suji|vermicelli|atta|bread|pasta|sevai|roti|semolina)|buckwheat|gluten.?free [a-z]+'),
  ),
  'nuts': (
    RegExp(r'nuts?\b|almond|cashew|pista|pecan|praline|badam|kaju|akhrot|walnut|hazelnut|chironji|charoli|macadamia|marzipan|dry ?fruit|dried fruit|nutella'),
    RegExp('coconuts?|butternut|water chestnuts?|peanuts?|groundnuts?|dou?gh?nuts?'),
  ),
  'peanut': (RegExp('peanut|groundnut|moongphali|mungfali|singdana|shengdana'), null),
  'egg': (RegExp(r'\beggs?\b|mayo|meringue|\banda\b'), RegExp('egg.?free|egg replacer')),
  'soy': (RegExp(r'\bsoy|tofu|\bmiso|tempeh|edamame|tamari|meal maker|nutrela'), null),
  'fish': (
    RegExp(r'fish|salmon|tuna|sardine|anchov|worcester|hilsa|ilish|pomfret|\brohu|\bkatla|\bcatla|mackerel|surmai|bombil|bombay duck|\bbasa\b|tilapia|trout|\bcod\b|\bseer\b|bhetki|barramundi|\beel\b|\bhaddock|\broe\b'),
    null,
  ),
  'shellfish': (
    RegExp(r'shrimp|prawn|\bcrabs?\b|lobster|\bclams?\b|mussel|oyster|squid|calamari|scallop|cuttlefish|crayfish|octopus|shellfish'),
    RegExp('crab ?apple|oyster mushroom'),
  ),
  'sesame': (RegExp(r'sesame|tahini|gingelly|\btil\b|\bellu\b|nuvvulu'), null),
  'mustard': (RegExp(r'mustard|\brai\b|kasundi|\bsarson\b'), null),
  'meat': (
    RegExp(r'chicken|mutton|\blamb|\bgoat|beef|pork|bacon|\bham\b|\blard\b|\bduck|quail|turkey|rabbit|venison|sausage|salami|pepperoni|keema|\bmince\b|\bliver|\bbones?\b|gelatin|\bveal|\bmeats?\b|snail|tripe|trotter|poultry'),
    RegExp('(soya?|veg|veggie|vegetable|mushroom|paneer|plant) (keema|mince|sausages?|meat|chicken)|coconut meat|goat.?s? (milk|cheese)|meat masala|chicken masala powder'),
  ),
  'honey': (RegExp(r'\bhoney\b'), null),
  'root': (
    RegExp(r'onion|garlic|shallot|\bleeks?\b|chives?\b|scallion|potato|carrot|radish|\bmooli|\bbeets?\b|beetroot|ginger|turnip|\byams?\b|\bsuran|colocasia|\barbi|\btaro|cassava|\bkappa\b|\broots?\b|galangal|fresh turmeric|mushroom'),
    RegExp('dry ginger|dried ginger|arrowroot'),
  ),
  'pork': (RegExp(r'pork|bacon|\bham\b|\blard\b|pepperoni'), null),
  'beef': (RegExp(r'beef|\bveal'), null),
  'onion': (RegExp('onion|shallot|scallion'), null),
  'garlic': (RegExp('garlic'), null),
};

final _given = <String, Set<String>>{};

/// What is in a food: the tags of the catalogue, and for a name that somebody
/// or an AI made up also what its words say. Errs on the side of warning.
Set<String> tagsOf(RecipeIng i) {
  final ing = i.ing;
  // Only its own name is trusted: "groundnut oil" is found as oil.
  if (ing != null && (i.name.isEmpty || i.name.toLowerCase() == ing.en.toLowerCase())) return ing.tags;
  return _given.putIfAbsent('${i.ingId}|${i.name}', () {
    final n = i.name.toLowerCase();
    return {
      ...?ing?.tags,
      for (final e in _words.entries)
        if (e.value.$1.hasMatch(e.value.$2 == null ? n : n.replaceAll(e.value.$2!, ' '))) e.key,
    };
  });
}

bool allergicIng(RecipeIng i, Profile p) => tagsOf(i).any(p.everyAllergy.contains);

bool _dietForbids(Set<String> t, Diet d) {
  final flesh = t.contains('meat') || t.contains('fish') || t.contains('shellfish');
  return switch (d) {
    Diet.everything => false,
    Diet.eggetarian => flesh,
    Diet.vegetarian => flesh || t.contains('egg'),
    Diet.vegan => flesh || t.contains('egg') || t.contains('dairy') || t.contains('honey'),
    Diet.jain => flesh || t.contains('egg') || t.contains('honey') || t.contains('root'),
  };
}

/// Food that someone at the table doesn't eat. One pot has to suit everybody,
/// so a single "no" is enough.
bool dietBlocks(Ing? ing, Profile p) => ing != null && _blocks(ing.id, ing.tags, p);

/// The same for an ingredient of a recipe, whatever it is called there.
bool dietForbids(RecipeIng i, Profile p) => _blocks(i.ingId, tagsOf(i), p);

bool _blocks(String? id, Set<String> tags, Profile p) {
  if (p.fasting && id != null && !tags.contains('fast')) return true;
  bool never(Set<String> avoid) => avoid.contains(id) || tags.any(avoid.contains);
  if (_dietForbids(tags, p.diet) || never(p.avoid)) return true;
  for (final f in p.family) {
    final d = f.diet;
    if (never(f.avoid) || (d != null && _dietForbids(tags, d))) return true;
  }
  return false;
}

bool suitable(Recipe r, Profile p) {
  for (final i in r.ings) {
    if (allergicIng(i, p)) return false;
    if (!i.optional && dietForbids(i, p)) return false;
  }
  return true;
}

/// Optional ingredients that don't fit the diet: shown as "leave out".
List<RecipeIng> leaveOut(Recipe r, Profile p) => [
  for (final i in r.ings)
    if (i.optional && dietForbids(i, p)) i,
];

List<RecipeIng> usableIngs(Recipe r, Profile p) => [
  for (final i in r.ings)
    if (!(i.optional && dietForbids(i, p))) i,
];

/// Words in a step that stand for several ingredients at once.
final _together = <(RegExp, bool Function(RecipeIng))>[
  (RegExp('whole spices'), _oneOf({'cinnamon', 'clove', 'cardamom', 'bay_leaf', 'fennel', 'pepper'})),
  (RegExp('ground spices|dry spices|powders|spices'), _oneOf({'chilli_powder', 'coriander_powder', 'turmeric', 'garam_masala', 'cumin', 'ajwain'})),
  (RegExp('ginger-garlic|ginger-chilli'), _oneOf({'ginger', 'garlic'})),
  (RegExp(r'\bchill(i|ies)\b(?! powder)'), _oneOf({'green_chilli', 'red_chilli'})),
  (RegExp(r'\bfenugreek'), _oneOf({'methi_seed'})),
  (RegExp(r'\bdals?\b'), (i) => i.ing?.cat == FoodCat.pulse),
  (RegExp(r'\bflours\b'), _oneOf({'maida', 'besan', 'atta', 'rice_flour'})),
  (RegExp(r'\bvegetables'), (i) => i.ing?.cat == FoodCat.veg),
  (RegExp(r'\b(greens|leaves)\b'), _oneOf({'spinach', 'gongura', 'methi'})),
  (RegExp(r'\bfruit\b'), (i) => i.ing?.cat == FoodCat.fruit),
  (RegExp(r'\bnuts\b'), _oneOf({'cashew', 'almond', 'peanut'})),
  (RegExp(r'\bmango\b'), _oneOf({'raw_mango'})),
  (RegExp(r'\brice\b'), _oneOf({'cooked_rice'})),
  (RegExp(r'\bchicken\b'), _oneOf({'cooked_chicken'})),
  (RegExp(r'\bcurry\b(?! lea)'), _oneOf({'cooked_curry'})),
  (RegExp(r'\bidlis?\b'), _oneOf({'cooked_idli'})),
  (RegExp(r'\bchana\b(?! dal)'), _oneOf({'black_chana'})),
  (RegExp(r'\b(saaru|charu|rasam) powder'), _oneOf({'rasam_powder'})),
  (RegExp(r'\b(shallow-fry|fry|temper|splutter|pop)\b'), _oneOf({'oil', 'ghee'})),
];

bool Function(RecipeIng) _oneOf(Set<String> ids) =>
    (i) => ids.contains(i.ingId);

/// The ingredients each step names, found by reading the steps. A vegetable or
/// grain is listed where it goes in first. Salt, oil and spices are listed
/// wherever they are used; true means the amount is shared between steps.
List<List<(RecipeIng, bool)>> stepIngs(Recipe r, List<RecipeIng> ings) {
  final steps = r.steps('en');
  final names = <(String, RecipeIng)>[
    for (final i in ings)
      for (final n in {
        i.name.toLowerCase(),
        ?i.ingId?.replaceAll('_', ' '),
        if (i.ing case final g?) ...[g.en.toLowerCase(), g.en.toLowerCase().split(' (').first, ...g.aliases],
      })
        if (n.length > 2) (n, i),
  ]..sort((a, b) => b.$1.length.compareTo(a.$1.length));
  // "The dal" is clear when the dish has only one dal.
  for (final w in const ['dal', 'chilli', 'flour', 'millet', 'gourd', 'beans']) {
    final own = [for (final i in ings) if (i.name.toLowerCase().split(' ').contains(w)) i];
    if (own.length == 1) names.add((w, own.single));
  }
  final found = <List<RecipeIng>>[];
  for (final s in steps) {
    var text = s.text.toLowerCase();
    final here = <(int, RecipeIng)>[];
    for (final (n, i) in names) {
      final m = RegExp('(?<![\\w-])${RegExp.escape(n)}(s|es)?(?!\\w)(?! (chutney|milk|water|oil|rice|smell))').firstMatch(text);
      if (m == null) continue;
      text = text.replaceRange(m.start, m.end, ' ' * (m.end - m.start));
      if (!here.any((h) => h.$2 == i)) here.add((m.start, i));
    }
    here.sort((a, b) => a.$1.compareTo(b.$1));
    found.add([for (final h in here) h.$2]);
  }
  // What no step calls by its name goes to the first step that means it:
  // "tamarind water", "the whole spices", "all the vegetables", "both dals".
  for (final i in ings) {
    if (found.any((f) => f.contains(i))) continue;
    final words = [
      for (final (n, x) in names)
        if (x == i) RegExp('\\b${RegExp.escape(n)}'),
      for (final (w, fits) in _together)
        if (fits(i)) w,
    ];
    for (final w in words) {
      final at = steps.indexWhere((s) => w.hasMatch(s.text.toLowerCase()));
      if (at < 0) continue;
      found[at].add(i);
      break;
    }
  }
  bool splits(RecipeIng i) => i.ing?.cat == FoodCat.spice || i.ing?.cat == FoodCat.other;
  return [
    for (final (n, here) in found.indexed)
      [
        for (final i in here)
          if (splits(i))
            (i, found.where((f) => f.contains(i)).length > 1)
          else if (!found.take(n).any((f) => f.contains(i)))
            (i, false),
      ],
  ];
}

/// Hard conflicts in a recipe that came from the AI.
List<RecipeIng> conflicts(Recipe r, Profile p) => [
  for (final i in r.ings)
    if (allergicIng(i, p) || (!i.optional && dietForbids(i, p))) i,
  if (r.fromAi) ..._onlyInSteps(r, p),
];

/// Allergens that a step uses though the list of ingredients forgot them.
/// Not milk and wheat: "the milk" in a step can be coconut milk.
Iterable<RecipeIng> _onlyInSteps(Recipe r, Profile p) sync* {
  final steps = r.steps('en').map((s) => s.full).join(' ').toLowerCase();
  for (final a in const ['nuts', 'peanut', 'egg', 'soy', 'fish', 'shellfish', 'sesame', 'mustard']) {
    if (!p.everyAllergy.contains(a) || r.ings.any((i) => tagsOf(i).contains(a))) continue;
    final (words, innocent) = _words[a]!;
    final m = words.firstMatch(innocent == null ? steps : steps.replaceAll(innocent, ' '));
    if (m != null) yield RecipeIng(null, m[0]!, 0, 'g');
  }
}

/// How hot a dish is as written: 0 mild, 1 medium, 2 hot.
int heat(Recipe r) {
  var h = 0.0;
  double spoons(RecipeIng i) => switch (i.unit) {
    'tsp' => i.qty,
    'tbsp' => i.qty * 3,
    _ => toGrams(i.qty, i.unit, i.ing) / 2.5,
  };
  for (final i in r.ings) {
    h += switch (i.ingId) {
      'green_chilli' => i.unit == 'pc' ? i.qty * .5 : i.qty / 8,
      'red_chilli' => i.unit == 'pc' ? i.qty * .35 : i.qty / 3,
      'chilli_powder' => spoons(i) * 1.2,
      'pepper' => spoons(i) * .8,
      _ => 0,
    };
  }
  final each = h / r.serves;
  return each < .28
      ? 0
      : each < .75
      ? 1
      : 2;
}

enum Fit { ok, never, leaveOut, mild, smallPortion, notSweet, extraProtein }

/// How one dish suits one person, with the ingredients behind it.
class PersonFit {
  final Person who;
  final Fit fit;
  final List<RecipeIng> because;
  const PersonFit(this.who, this.fit, [this.because = const []]);
}

PersonFit fitFor(Recipe r, Person who, Profile p) {
  final one = p.only(who);
  final never = conflicts(r, one);
  if (never.isNotEmpty) return PersonFit(who, Fit.never, never);
  final skip = leaveOut(r, one);
  if (skip.isNotEmpty) return PersonFit(who, Fit.leaveOut, skip);
  final n = perServing(r);
  if (who.health == HealthMode.diabetic) {
    if (isSweet(r)) return PersonFit(who, Fit.notSweet);
    final side = sideFor(r)?.ing;
    if (n.carbs > 45 || side != null) return PersonFit(who, Fit.smallPortion);
  }
  if ((who.health == HealthMode.lowCarb || who.health == HealthMode.light) && !fitsHealth(r, who.health)) {
    return PersonFit(who, Fit.smallPortion);
  }
  if (who.child && heat(r) > 0) return PersonFit(who, Fit.mild);
  if (who.health == HealthMode.highProtein && !fitsHealth(r, who.health)) {
    return PersonFit(who, Fit.extraProtein);
  }
  return PersonFit(who, Fit.ok);
}

// ── Nutrition and cost ───────────────────────────────────────────────────

/// Grams that are really used up. Deep frying needs a full kadai, but about a
/// quarter of the oil goes into the food; the rest is kept for next time.
double usedGrams(RecipeIng i) {
  final g = toGrams(i.qty, i.unit, i.ing);
  return i.ingId == 'oil' && g >= 150 ? g / 4 : g;
}

Nutrition perServing(Recipe r) {
  final ai = r.aiNutrition;
  if (ai != null) return ai;
  var k = 0.0, p = 0.0, c = 0.0, f = 0.0;
  for (final i in r.ings) {
    final ing = i.ing;
    if (ing == null) continue;
    final g = usedGrams(i) / 100 / r.serves;
    k += ing.kcal * g;
    p += ing.protein * g;
    c += ing.carbs * g;
    f += ing.fat * g;
  }
  return Nutrition(k, p, c, f);
}

double costPerServing(Recipe r) {
  if (r.aiCost != null) return r.aiCost!;
  var t = 0.0;
  for (final i in r.ings) {
    if (i.ing != null) t += usedGrams(i) / 1000 * i.ing!.price;
  }
  return t / r.serves;
}

bool isSweet(Recipe r) =>
    r.ings.any((i) => !i.optional && (i.ing?.tags.contains('sweet') ?? false) && toGrams(i.qty, i.unit, i.ing) / r.serves >= 8);

/// Share of the family's health goals this dish meets, 0 to 1.
double goalFit(Recipe r, Set<HealthMode> goals) =>
    goals.isEmpty ? 1 : goals.where((g) => fitsHealth(r, g)).length / goals.length;

/// The rice or roti that goes with a dish, for one person.
Nutrition sideNutrition(Recipe r) {
  final s = sideFor(r), ing = s?.ing;
  if (s == null || ing == null) return const Nutrition(0, 0, 0, 0);
  final g = toGrams(s.qty, s.unit, ing) / 100;
  return Nutrition(ing.kcal * g, ing.protein * g, ing.carbs * g, ing.fat * g);
}

bool fitsHealth(Recipe r, HealthMode m) {
  final n = perServing(r);
  return switch (m) {
    HealthMode.none => true,
    HealthMode.highProtein => n.protein >= 15 && n.protein * 4 >= n.kcal * 0.15,
    HealthMode.lowCarb => n.carbs <= 20,
    HealthMode.diabetic => n.carbs <= 45 && !isSweet(r),
    HealthMode.light => n.kcal <= 350,
  };
}

/// Puts dishes whose name answers the search first: "idli" is Idli before
/// Instant rava idli. Otherwise the order stays as it was.
List<T> byName<T>(List<T> list, String query, Recipe Function(T) dish) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return list;
  int rank(Recipe r) => [
    for (final n in r.titles.values.map((n) => n.toLowerCase()))
      n == q
          ? 0
          : n.startsWith(q)
          ? 1
          : n.contains(q)
          ? 2
          : 3,
  ].reduce(min);
  final ranked = [for (final (i, x) in list.indexed) (rank(dish(x)), i, x)]
    ..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
  return [for (final e in ranked) e.$3];
}

// ── What can I cook? ─────────────────────────────────────────────────────

class Match {
  final Recipe recipe;
  final int have, total;
  final List<RecipeIng> missing;

  /// Pantry items this dish would use that expire within three days.
  final List<PantryItem> rescues;
  final double score;
  const Match(this.recipe, this.have, this.total, this.missing, this.rescues, this.score);

  bool get ready => missing.isEmpty;
  double get pct => total == 0 ? 1 : have / total;
}

Map<String, double> stock(List<PantryItem> pantry) {
  final m = <String, double>{};
  for (final p in pantry) {
    if (p.expired) continue;
    m.update(ingKey(p.ingId, p.name), (v) => v + p.grams, ifAbsent: () => p.grams);
  }
  return m;
}

/// Cooked food can be made from the raw thing: id → (raw id, raw grams per
/// cooked gram). Nobody shops for cooked rice.
const cookedFrom = {'cooked_rice': ('rice', .36), 'chapati': ('atta', .62)};

/// Dishes that only make sense when the leftovers are already there.
bool needsLeftovers(Recipe r) =>
    const {'chapati_upma', 'chapati_roll', 'kothu_chapati'}.contains(r.id) ||
    r.ings.any(
      (i) => !i.optional && (i.ing?.tags.contains('cooked') ?? false) && !cookedFrom.containsKey(i.ingId),
    );

(String, double)? _raw(Recipe r, RecipeIng i) => needsLeftovers(r) ? null : cookedFrom[i.ingId];

/// What a cooked dish becomes in the fridge: the catalogue id that recipes for
/// leftovers ask for, and how much one portion is.
({String ing, double qty, String unit}) leftoverOf(Recipe r) {
  bool has(String tag) => r.ings.any((i) => !i.optional && (i.ing?.tags.contains(tag) ?? false));
  if (r.id == 'idli' || r.id == 'rava_idli') return (ing: 'cooked_idli', qty: 3, unit: 'pc');
  if (r.id == 'chapati' || r.id == 'jolada_rotti') return (ing: 'chapati', qty: 2, unit: 'pc');
  if (r.ings.any((i) => i.ingId == 'chicken' && !i.optional) && r.form != DishForm.rice) {
    return (ing: 'cooked_chicken', qty: 150, unit: 'g');
  }
  final flesh = has('meat') || has('fish') || has('shellfish') || has('egg');
  if (!flesh && {DishForm.curry, DishForm.soup, DishForm.dry}.contains(r.form)) {
    final dal = r.ings
        .where((i) => i.ing?.cat == FoodCat.pulse)
        .fold<double>(0, (a, i) => a + toGrams(i.qty, i.unit, i.ing));
    if (r.form != DishForm.dry && dal / r.serves >= 25) return (ing: 'cooked_dal', qty: 180, unit: 'g');
    if (!isSweet(r)) return (ing: 'cooked_curry', qty: 130, unit: 'g');
  }
  return (ing: 'cooked_dish', qty: 180, unit: 'g');
}

/// Dishes that use up what is left from an earlier meal.
List<Match> leftoverIdeas(List<Match> ranked, List<PantryItem> pantry) {
  final left = {
    for (final p in pantry)
      if (!p.expired && (p.ing?.tags.contains('cooked') ?? false)) p.ingId,
  };
  return [
    for (final m in ranked)
      if (m.recipe.ings.any((i) => !i.optional && left.contains(i.ingId))) m,
  ];
}

/// Close enough to cook with: 60% of the written amount.
const enough = 0.6;

Match matchRecipe(Recipe r, List<PantryItem> pantry, Profile p, {Map<String, double>? have}) {
  final st = have ?? stock(pantry);
  final scale = p.people / r.serves;
  final missing = <RecipeIng>[];
  var got = 0, total = 0;
  for (final i in usableIngs(r, p)) {
    final key = ingKey(i.ingId, i.name);
    if (i.staple || i.optional) continue;
    total++;
    final need = toGrams(i.qty, i.unit, i.ing) * scale;
    final raw = _raw(r, i);
    final has = (st[key] ?? 0) + (raw == null ? 0 : (st[raw.$1] ?? 0) / raw.$2);
    if (has >= need * enough) {
      got++;
    } else {
      missing.add(i);
    }
  }
  // Only counts food the dish really needs; the most urgent comes first.
  final needs = {
    for (final i in usableIngs(r, p))
      if (!i.optional) ingKey(i.ingId, i.name),
  };
  final rescues = [
    for (final it in pantry)
      if (!it.expired && (it.daysLeft() ?? 99) <= 3 && needs.contains(ingKey(it.ingId, it.name))) it,
  ]..sort((a, b) => a.expiry!.compareTo(b.expiry!));
  final urgency = rescues.fold<double>(0, (a, it) => a + const [5.0, 4.0, 2.0, 1.0][it.daysLeft()!]);
  final pct = total == 0 ? 1.0 : got / total;
  final score = pct * 10 + (missing.isEmpty ? 3 : 0) + min(urgency, 8) - r.minutes / 60;
  return Match(r, got, total, missing, rescues, score);
}

List<Match> rankRecipes(Iterable<Recipe> all, List<PantryItem> pantry, Profile p) {
  final st = stock(pantry);
  return [
    for (final r in all)
      if (suitable(r, p)) matchRecipe(r, pantry, p, have: st),
  ]..sort((a, b) => b.score.compareTo(a.score));
}

// ── Pantry changes ───────────────────────────────────────────────────────

class Deduction {
  final List<PantryItem> pantry;
  final List<LogEntry> rescued;
  const Deduction(this.pantry, this.rescued);
}

/// Takes what was cooked out of the pantry, oldest expiry first. With [side]
/// the rice or flour eaten along with the dish goes too.
Deduction deduct(Recipe r, double servings, List<PantryItem> pantry, Profile p, DateTime now, {bool side = false}) {
  final left = [...pantry];
  final rescued = <LogEntry>[];
  double take(String key, double need) {
    final mine = left.where((e) => ingKey(e.ingId, e.name) == key && !e.expired).toList()
      ..sort((a, b) => (a.expiry ?? DateTime(9999)).compareTo(b.expiry ?? DateTime(9999)));
    for (final it in mine) {
      if (need <= 0.01) break;
      final used = min(need, it.grams);
      need -= used;
      final rest = it.grams - used;
      final at = left.indexOf(it);
      // A last spoonful isn't worth tracking.
      if (rest <= it.grams * 0.04) {
        left.removeAt(at);
      } else {
        left[at] = it.copyWith(qty: fromGrams(rest, it.unit, it.ing));
      }
      if ((it.daysLeft(now) ?? 99) <= 2) {
        rescued.add(
          LogEntry(LogKind.used, now, it.name, grams: used, rupees: (it.ing?.price ?? 0) * used / 1000),
        );
      }
    }
    return need;
  }

  for (final i in usableIngs(r, p)) {
    final short = take(ingKey(i.ingId, i.name), usedGrams(i) * servings / r.serves);
    final raw = _raw(r, i);
    if (raw != null && short > 0.01) take(raw.$1, short * raw.$2);
  }
  final s = side ? sideFor(r) : null;
  if (s != null) take(s.ingId!, s.qty * servings);
  return Deduction(left, rescued);
}

PantryItem newPantryItem(String? ingId, String name, double qty, String unit, DateTime now) {
  final ing = ingId == null ? null : ingredients[ingId];
  return PantryItem(
    ingId: ingId,
    name: ing?.en ?? name,
    qty: qty,
    unit: unit,
    added: now,
    expiry: ing == null ? null : addDays(dayOf(now), ing.shelfDays),
  );
}

/// Adds food to the pantry. The same food with the same use-by day becomes one
/// row; an older packet stays on its own so it is used first.
List<PantryItem> putAway(List<PantryItem> pantry, Iterable<PantryItem> bought) {
  final all = [...pantry];
  for (final b in bought) {
    final at = all.indexWhere(
      (p) =>
          p.dish == null &&
          ingKey(p.ingId, p.name) == ingKey(b.ingId, b.name) &&
          (p.unit == 'pc') == (b.unit == 'pc') &&
          p.expiry == b.expiry,
    );
    if (at < 0) {
      all.add(b);
    } else {
      final p = all[at], unit = b.grams > p.grams ? b.unit : p.unit;
      all[at] = p.copyWith(qty: fromGrams(p.grams + b.grams, unit, p.ing), unit: unit);
    }
  }
  return all;
}

// ── Shopping ─────────────────────────────────────────────────────────────

/// Rounds up to an amount a shop would actually sell.
double buyable(double qty, String unit) {
  if (unit == 'pc') return max(1, (qty - 0.05).ceilToDouble());
  final step = qty <= 100
      ? 50
      : qty <= 500
      ? 100
      : 250;
  return max(50, ((qty - 1) / step).ceil() * step).toDouble();
}

ShopItem shopItemFor(RecipeIng i, double grams) {
  final unit = i.ing?.unit ?? i.unit;
  return ShopItem(
    ingId: i.ingId,
    name: i.name,
    qty: buyable(i.ing == null ? grams : fromGrams(grams, unit, i.ing), unit),
    unit: unit,
  );
}

/// Curry-like dishes that already bring their own bread or are a meal alone.
const _needsNoSide = {
  'pav_bhaji', 'kothu_chapati', 'corn_soup', 'dal_dhokli', 'dal_baati', 'dal_bafla', 'dal_pitha', 'litti_chokha', //
  'momos', 'thukpa', 'kombdi_vade', 'varan_bhaat', 'kappa_meen', 'chakka_puzhukku', 'ragi_sangati', 'handvo', //
  'misal_pav', 'pundi_gatti', 'gakkar_bharta', //
};

/// Where the everyday bread is roti; elsewhere the plate starts with rice.
const _rotiStates = {'Punjabi', 'Uttar Pradesh', 'Rajasthani', 'Gujarati', 'Maharashtrian', 'Madhya Pradesh'};

/// Curries and fries are eaten with rice or roti, so the plan buys that too.
RecipeIng? sideFor(Recipe r) {
  if (!{DishForm.curry, DishForm.dry, DishForm.soup}.contains(r.form)) return null;
  if (!r.meals.contains(Meal.lunch) && !r.meals.contains(Meal.dinner)) return null;
  if (_needsNoSide.contains(r.id)) return null;
  return _rotiStates.contains(r.cuisine)
      ? const RecipeIng('atta', 'Wheat flour', 70, 'g')
      : const RecipeIng('rice', 'Rice', 75, 'g');
}

/// Adds up a list of recipes, takes away what is at home, returns the rest.
/// Each entry is a dish and how many people it is for.
List<ShopItem> shoppingFor(List<(Recipe, int)> cooking, List<PantryItem> pantry, Profile p, {bool sides = true}) {
  final need = <String, double>{};
  final ref = <String, RecipeIng>{};
  void add(RecipeIng i, double grams) {
    final k = ingKey(i.ingId, i.name);
    need.update(k, (v) => v + grams, ifAbsent: () => grams);
    ref.putIfAbsent(k, () => i);
  }

  for (final (r, people) in cooking) {
    for (final i in usableIngs(r, p)) {
      if (i.staple || i.optional) continue;
      add(i, toGrams(i.qty, i.unit, i.ing) * people / r.serves);
    }
    final side = sides && !p.fasting ? sideFor(r) : null;
    if (side != null && !allergic(side.ing, p) && !dietBlocks(side.ing, p)) add(side, side.qty * people);
  }
  final st = stock(pantry);
  for (final e in cookedFrom.entries) {
    final short = (need.remove(e.key) ?? 0) - (st[e.key] ?? 0);
    if (short <= 0) continue;
    final raw = ingredients[e.value.$1]!;
    add(RecipeIng(raw.id, raw.en, 1, raw.unit), short * e.value.$2);
  }
  // Leftovers are used, never bought.
  need.removeWhere((k, _) => ingredients[k]?.tags.contains('cooked') ?? false);
  return [
    for (final e in need.entries)
      if ((st[e.key] ?? 0) < e.value * enough) shopItemFor(ref[e.key]!, e.value - (st[e.key] ?? 0)),
  ];
}

/// Adds items to a list, topping up a line that is already there. With
/// [atLeast] a line is only raised to the amount asked for, so making the list
/// from the same plan twice does not double it.
List<ShopItem> mergeShopping(List<ShopItem> list, List<ShopItem> extra, {bool atLeast = false}) {
  final out = [...list];
  for (final x in extra) {
    final at = out.indexWhere((e) => !e.done && ingKey(e.ingId, e.name) == ingKey(x.ingId, x.name));
    if (at < 0) {
      out.add(x);
    } else {
      final old = out[at];
      final had = toGrams(old.qty, old.unit, old.ing), more = toGrams(x.qty, x.unit, x.ing);
      if (atLeast && had >= more) continue;
      final g = atLeast ? more : had + more;
      out[at] = old.copyWith(qty: buyable(fromGrams(g, old.unit, old.ing), old.unit));
    }
  }
  return out;
}

// ── Weekly planner ───────────────────────────────────────────────────────

/// dateKey → meal → recipe id
typedef Plan = Map<String, Map<Meal, String>>;

/// Sides that are not a meal on their own.
const sideDishes = {
  'chapati', 'poori', 'jolada_rotti', 'ragi_mudde', 'jeera_rice', //
  'tomato_pachadi', 'gongura_pachadi', 'palli_chutney', 'thengai_chutney', 'manga_pachadi', 'ugadi_pachadi',
  'rasam', 'milagu_rasam', 'huli_saaru', 'onion_raita', 'buttermilk', 'panakam', 'vadapappu', 'thandai',
  'makki_roti', 'bajra_roti', 'khoba_roti', 'sajja_rotte', 'luchi', 'bhatura', 'nei_pathiri', 'pathiri', 'malabar_parotta', 'sannas', 'ragi_sangati', 'bagara_annam',
  'khejur_chutney', 'lehsun_chutney', 'shenga_chutney', 'nuvvula_pachadi', 'palli_podi', 'beerakaya_thokku_pachadi', 'til_ka_khatta', 'muj_chetin', 'khajuri_khata', 'paruppu_thogayal',
  'menthya_tambuli', 'inji_curry', 'beetroot_pachadi', 'vendakka_kichadi', 'potlakaya_perugu', 'dahi_baigana', 'pachi_pulusu', 'uppu_saaru', 'katachi_amti', 'pandhra_rassa', 'begun_bhaja', 'tarua',
  'sol_kadhi', 'lassi', 'sattu_sharbat', 'kahwa', 'noon_chai', 'irani_chai', 'sukku_coffee', 'indori_shikanji', 'jigarthanda',
};

/// Meals planned on that day. Tiffin only on packing days; in Ramadan only
/// suhoor and iftar.
Set<Meal> mealsOn(DateTime day, Set<Meal> wanted, Profile p) {
  if (ramadanOn(p, day)) return wanted.intersection(const {Meal.breakfast, Meal.dinner});
  return {
    for (final m in wanted)
      if (m != Meal.tiffin || (p.boxes > 0 && p.boxDays.contains(day.weekday))) m,
  };
}

/// How many people a planned meal is cooked for.
int servingsFor(Meal m, Profile p) => m == Meal.tiffin ? p.boxes : p.people;

/// Fills [days] days from [start]. It spends the pantry as it goes, puts food
/// that is about to expire early in the week and avoids repeating dishes.
/// Slots already present in [keep] are left alone.
Plan makePlan({
  required DateTime start,
  required int days,
  required Set<Meal> meals,
  required List<Recipe> recipes,
  required List<PantryItem> pantry,
  required Profile profile,
  Set<String> favourites = const {},
  Plan keep = const {},
  int? seed,
}) {
  final rnd = Random(seed);
  final pools = <bool, List<Recipe>>{};
  List<Recipe> poolFor(Profile p) => pools[p.fasting] ??= [
    for (final r in recipes)
      if (!sideDishes.contains(r.id) && suitable(r, p)) r,
  ];
  final goals = profile.goals;
  final child = profile.family.any((f) => f.child);
  // About 2.3 cooked meals a day is what a month of groceries has to cover.
  final target = profile.budget <= 0 ? 0.0 : profile.budget / 30 / profile.people / 2.3;
  final left = stock(pantry);
  final today = dayOf(DateTime.now());
  final expiry = <String, int>{};
  for (final it in pantry) {
    final d = it.daysLeft(today);
    if (d == null || d < 0) continue;
    final k = ingKey(it.ingId, it.name);
    expiry[k] = min(expiry[k] ?? 999, d);
  }
  void spend(Recipe r, int people) {
    for (final i in usableIngs(r, profile)) {
      final k = ingKey(i.ingId, i.name);
      if (!left.containsKey(k)) continue;
      left[k] = max(0, left[k]! - usedGrams(i) * people / r.serves);
    }
  }

  final used = <String, int>{};
  for (final d in keep.values) {
    for (final MapEntry(key: meal, value: id) in d.entries) {
      used.update(id, (v) => v + 1, ifAbsent: () => 1);
      final r = recipes.where((e) => e.id == id).firstOrNull;
      if (r != null) spend(r, servingsFor(meal, profile));
    }
  }

  final plan = <String, Map<Meal, String>>{
    for (final e in keep.entries) e.key: {...e.value},
  };
  Recipe? previous;
  for (var d = 0; d < days; d++) {
    final date = addDays(dayOf(start), d);
    final offset = daysBetween(today, date);
    final slots = plan.putIfAbsent(dateKey(date), () => {});
    final p = profile.on(date), pool = poolFor(p), wanted = mealsOn(date, meals, p);
    for (final meal in Meal.values) {
      if (!wanted.contains(meal) || slots.containsKey(meal)) continue;
      // Few dishes are made for a fasting lunch. Rather fruit or sweet potato,
      // as people do have then, than the same dish twice in a day.
      final light = p.fasting && (meal == Meal.lunch || meal == Meal.dinner);
      Recipe? best;
      var bestScore = double.negativeInfinity;
      for (final r in pool) {
        final usual = r.meals.contains(meal);
        if (!usual && !(light && r.meals.contains(Meal.breakfast))) continue;
        final m = matchRecipe(r, const [], p, have: left);
        if (needsLeftovers(r) && (!m.ready || offset > 1)) continue;
        var s = m.pct * 3 + rnd.nextDouble() * 1.5;
        if (!usual) s -= 2;
        for (final i in r.ings) {
          final k = ingKey(i.ingId, i.name);
          final e = expiry[k];
          if (e != null && e - offset >= 0 && e - offset <= 3 && (left[k] ?? 0) > 0) s += 1.2;
        }
        s -= (used[r.id] ?? 0) * 6;
        if (previous != null && previous.form == r.form) s -= 0.8;
        if (favourites.contains(r.id)) s += 0.8;
        if (goals.isNotEmpty) s += goalFit(r, goals) * 5 - 2.5;
        if (child && heat(r) == 2) s -= 1.5;
        if (target > 0) s -= max(0, costPerServing(r) - target) / 12;
        if (isSweet(r) && meal != Meal.snack) s -= 2;
        if (meal == Meal.breakfast && r.minutes > 35) s -= 1;
        if (s > bestScore) {
          bestScore = s;
          best = r;
        }
      }
      if (best == null) continue;
      slots[meal] = best.id;
      used.update(best.id, (v) => v + 1, ifAbsent: () => 1);
      spend(best, servingsFor(meal, profile));
      previous = best;
    }
  }
  return plan;
}

// ── Always at home ───────────────────────────────────────────────────────

/// Things that fell under the amount that should always be at home.
List<Keep> runningLow(List<Keep> keeps, List<PantryItem> pantry) {
  final st = stock(pantry);
  return [
    for (final k in keeps)
      if ((st[k.ingId] ?? 0) < k.grams) k,
  ];
}

/// Enough to be back at twice the minimum.
ShopItem refill(Keep k, List<PantryItem> pantry) {
  final ing = ingredients[k.ingId]!;
  final short = k.grams * 2 - (stock(pantry)[k.ingId] ?? 0);
  return ShopItem(
    ingId: k.ingId,
    name: ing.en,
    qty: buyable(fromGrams(short, ing.unit, ing), ing.unit),
    unit: ing.unit,
    low: true,
  );
}

// ── Budget ───────────────────────────────────────────────────────────────

class CheaperSwap {
  final DateTime day;
  final Meal meal;
  final Recipe from, to;

  /// Rupees saved for everyone who eats it.
  final double saves;
  const CheaperSwap(this.day, this.meal, this.from, this.to, this.saves);
}

/// Planned dishes that a similar, clearly cheaper dish could replace. The
/// biggest saving comes first, and no dish is offered twice.
List<CheaperSwap> cheaperSwaps(Map<DateTime, Map<Meal, Recipe>> planned, Iterable<Recipe> all, Profile p) {
  final out = <CheaperSwap>[];
  final taken = {
    for (final d in planned.values)
      for (final r in d.values) r.id,
  };
  for (final MapEntry(key: day, value: slots) in planned.entries) {
    final rules = p.on(day);
    for (final MapEntry(key: meal, value: r) in slots.entries) {
      final cost = costPerServing(r), protein = perServing(r).protein, fit = goalFit(r, p.goals);
      Recipe? best;
      var least = cost * .65;
      for (final x in all) {
        if (taken.contains(x.id) || !x.meals.contains(meal) || sideDishes.contains(x.id)) continue;
        // Nor a sweet in place of fruit for someone with diabetes.
        if (needsLeftovers(x) || !suitable(x, rules) || goalFit(x, p.goals) < fit) continue;
        final c = costPerServing(x);
        // Cheap but empty is no bargain: keep at least two thirds of the protein.
        if (c < least && perServing(x).protein >= protein * .66) {
          least = c;
          best = x;
        }
      }
      final saves = (cost - least) * servingsFor(meal, p);
      if (best == null || saves < 15) continue;
      taken.add(best.id);
      out.add(CheaperSwap(day, meal, r, best, saves));
    }
  }
  return out..sort((a, b) => b.saves.compareTo(a.saves));
}

// ── Cooking gas ──────────────────────────────────────────────────────────

/// Days a 14.2 kg cylinder should last: the average of the last three, or a
/// typical figure for the size of the family.
int gasDays(Gas g, int people) {
  if (g.lasted.isNotEmpty) {
    final last = g.lasted.length > 3 ? g.lasted.sublist(g.lasted.length - 3) : g.lasted;
    return (last.reduce((a, b) => a + b) / last.length).round();
  }
  return const [80, 80, 62, 50, 42, 36, 31][min(people, 6)];
}

DateTime? gasEnds(Gas g, int people) => g.since == null ? null : addDays(dayOf(g.since!), gasDays(g, people));

/// Delivery takes a few days, so book a week ahead.
const gasBookAhead = 7;
DateTime? gasBookBy(Gas g, int people) {
  final e = gasEnds(g, people);
  return e == null ? null : addDays(e, -gasBookAhead);
}

// ── Diary ────────────────────────────────────────────────────────────────

Nutrition addUp(Iterable<Nutrition> all) =>
    all.fold(const Nutrition(0, 0, 0, 0), (a, n) => a.plus(n));
