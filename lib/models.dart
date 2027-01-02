import 'dart:math';

import 'core/units.dart';
import 'data/ingredients.dart';
import 'logic/calendar.dart';

final _rnd = Random();
var _lastId = 0;

/// Never the same twice: the clock can stand still while many items are made, so each id is later than the last one.
/// The random end keeps ids from two phones apart.
String newId() {
  final now = DateTime.now().microsecondsSinceEpoch;
  _lastId = now > _lastId ? now : _lastId + 1;
  return '${_lastId.toRadixString(36)}${_rnd.nextInt(1 << 20).toRadixString(36).padLeft(4, '0')}';
}

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// Whole days between two calendar dates. Goes through UTC so that daylight
/// saving changes can never add or drop a day.
int daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

String dateKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class PantryItem {
  final String id;
  final String? ingId;
  final String name, unit;
  final double qty;
  final DateTime added;
  final DateTime? expiry;

  /// Set for leftovers: the recipe they came from ('' for plain rice or roti).
  final String? dish;

  PantryItem({
    String? id,
    this.ingId,
    required this.name,
    required this.qty,
    required this.unit,
    DateTime? added,
    this.expiry,
    this.dish,
  }) : id = id ?? newId(),
       added = added ?? DateTime.now();

  Ing? get ing => ingId == null ? null : ingredients[ingId];
  FoodCat get cat => ing?.cat ?? FoodCat.other;
  double get grams => toGrams(qty, unit, ing);
  double get value => ing == null ? 0 : grams / 1000 * ing!.price;
  int? daysLeft([DateTime? now]) => expiry == null ? null : daysBetween(now ?? DateTime.now(), expiry!);
  bool get expired => (daysLeft() ?? 1) < 0;
  bool get leftover => dish != null;
  String label(String lang) => (dish?.isNotEmpty ?? false) ? name : ing?.name(lang) ?? name;

  PantryItem copyWith({double? qty, String? unit, DateTime? expiry, bool clearExpiry = false}) => PantryItem(
    id: id,
    ingId: ingId,
    name: name,
    qty: qty ?? this.qty,
    unit: unit ?? this.unit,
    added: added,
    expiry: clearExpiry ? null : expiry ?? this.expiry,
    dish: dish,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'ing': ingId,
    'name': name,
    'qty': qty,
    'unit': unit,
    'added': added.toIso8601String(),
    'expiry': expiry?.toIso8601String(),
    if (dish != null) 'dish': dish,
  };

  factory PantryItem.fromJson(Map<String, dynamic> j) => PantryItem(
    id: j['id'],
    ingId: ingredients.containsKey(j['ing']) ? j['ing'] : null,
    name: j['name'],
    qty: (j['qty'] as num).toDouble(),
    unit: j['unit'],
    added: DateTime.parse(j['added']),
    expiry: j['expiry'] == null ? null : DateTime.parse(j['expiry']),
    dish: j['dish'],
  );
}

class ShopItem {
  final String id;
  final String? ingId;
  final String name, unit;
  final double qty;
  final bool done;

  /// Put on the list by the app because it ran low.
  final bool low;

  ShopItem({
    String? id,
    this.ingId,
    required this.name,
    required this.qty,
    required this.unit,
    this.done = false,
    this.low = false,
  }) : id = id ?? newId();

  Ing? get ing => ingId == null ? null : ingredients[ingId];
  FoodCat get cat => ing?.cat ?? FoodCat.other;
  double get cost => ing == null ? 0 : toGrams(qty, unit, ing) / 1000 * ing!.price;
  String label(String lang) => ing?.name(lang) ?? name;

  ShopItem copyWith({double? qty, String? unit, bool? done}) => ShopItem(
    id: id,
    ingId: ingId,
    name: name,
    qty: qty ?? this.qty,
    unit: unit ?? this.unit,
    done: done ?? this.done,
    low: low,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'ing': ingId,
    'name': name,
    'qty': qty,
    'unit': unit,
    'done': done,
    if (low) 'low': true,
  };

  factory ShopItem.fromJson(Map<String, dynamic> j) => ShopItem(
    id: j['id'],
    ingId: ingredients.containsKey(j['ing']) ? j['ing'] : null,
    name: j['name'],
    qty: (j['qty'] as num).toDouble(),
    unit: j['unit'],
    done: j['done'] ?? false,
    low: j['low'] ?? false,
  );
}

class RecipeIng {
  final String? ingId;
  final String name, unit;
  final double qty;
  final bool optional;

  /// What people call a food that the app does not know, by language.
  final Map<String, String> names;
  const RecipeIng(this.ingId, this.name, this.qty, this.unit, {this.optional = false, this.names = const {}});

  static final _water = RegExp(r'^((warm|hot|boiling|cold|drinking) )?water$', caseSensitive: false);

  Ing? get ing => ingId == null ? null : ingredients[ingId];
  bool get staple => ing?.staple ?? _water.hasMatch(name);
  String label(String lang) => ing?.name(lang) ?? names[lang] ?? (name.isEmpty ? name : name[0].toUpperCase() + name.substring(1));

  Map<String, dynamic> toJson() => {'ing': ingId, 'name': name, 'qty': qty, 'unit': unit, 'opt': optional, if (names.isNotEmpty) 'names': names};
  factory RecipeIng.fromJson(Map<String, dynamic> j) => RecipeIng(
    ingredients.containsKey(j['ing']) ? j['ing'] : null,
    j['name'],
    (j['qty'] as num).toDouble(),
    j['unit'],
    optional: j['opt'] ?? false,
    names: {for (final e in (j['names'] as Map? ?? const {}).entries) '${e.key}': '${e.value}'},
  );
}

enum Heat { low, medium, high }

class RecipeStep {
  final String text;
  final int? minutes;
  final Heat? heat;

  /// How to tell that the step went right: what to see, smell or hear.
  final String sign;
  const RecipeStep(this.text, [this.minutes, this.heat, this.sign = '']);

  /// Built-in recipes write a step as "12l|Simmer until soft": the minutes, if
  /// a timer helps, and l, m or h for the flame, if there is one.
  factory RecipeStep.parse(String s) {
    final m = RegExp(r'^(\d*)([lmh]?)\|').firstMatch(s);
    if (m == null) return RecipeStep(s);
    final heat = switch (m[2]) { 'l' => Heat.low, 'm' => Heat.medium, 'h' => Heat.high, _ => null };
    return RecipeStep(s.substring(m.end), int.tryParse(m[1]!), heat);
  }

  RecipeStep signed(String s) => RecipeStep(text, minutes, heat, s);

  /// Everything there is to say, for reading aloud and for sharing.
  String get full => sign.isEmpty ? text : '$text $sign';
}

/// Tiffin is the box packed in the morning and eaten around noon.
enum Meal { breakfast, tiffin, lunch, snack, dinner }

/// How the dish is drawn: there are no stock photos in the app.
enum DishForm { curry, dry, rice, flat, soup, glass, bowl }

class Nutrition {
  final double kcal, protein, carbs, fat;
  const Nutrition(this.kcal, this.protein, this.carbs, this.fat);
  Nutrition plus(Nutrition o) => Nutrition(kcal + o.kcal, protein + o.protein, carbs + o.carbs, fat + o.fat);
  Nutrition times(double k) => Nutrition(kcal * k, protein * k, carbs * k, fat * k);
}

class Recipe {
  final String id, cuisine, note;

  /// Language → title, and language → steps. English is always there for
  /// built-in recipes; a person's own recipe has one text for all languages.
  final Map<String, String> titles;
  final Map<String, List<RecipeStep>> stepsIn;

  /// Language → what is good to know: rescuing, keeping, serving.
  final Map<String, List<String>> tipsIn;
  final Set<Meal> meals;
  final int level, prep, cook, serves, color;
  final DishForm form;
  final List<RecipeIng> ings;
  final bool fromAi;

  /// Written by the person using the app.
  final bool mine;

  /// Name of the saved photo, for own recipes.
  final String? photo;

  /// For a dish from the free AI: [note] in every language it came in, and how
  /// the finished dish looks. Both go along when the dish is offered to everyone.
  final Map<String, String> notesIn;
  final String looks;

  /// The server's mark on a dish it wrote; it makes a photo only of those.
  final String stamp;

  /// Only set for AI recipes with ingredients the catalogue doesn't know.
  final Nutrition? aiNutrition;
  final double? aiCost;

  const Recipe({
    required this.id,
    required this.titles,
    required this.cuisine,
    this.note = '',
    required this.meals,
    required this.level,
    required this.prep,
    required this.cook,
    required this.serves,
    required this.form,
    required this.color,
    required this.ings,
    required this.stepsIn,
    this.tipsIn = const {},
    this.fromAi = false,
    this.mine = false,
    this.photo,
    this.notesIn = const {},
    this.looks = '',
    this.stamp = '',
    this.aiNutrition,
    this.aiCost,
  });

  int get minutes => prep + cook;
  String get en => title('en');
  String title(String lang) => titles[lang] ?? titles['en'] ?? titles.values.first;
  List<RecipeStep> steps(String lang) => stepsIn[lang] ?? stepsIn['en'] ?? stepsIn.values.first;

  List<String> tips(String lang) => tipsIn[lang] ?? tipsIn['en'] ?? const [];

  /// Not one of the built-in dishes, so it can be edited away or deleted.
  bool get own => fromAi || mine;

  /// From the shared book of new dishes, which came after this version of the app.
  bool get online => id.startsWith('net_');

  Map<String, dynamic> toJson() => {
    'id': id,
    'titles': titles,
    'cuisine': cuisine,
    'note': note,
    'meals': [for (final m in meals) m.name],
    'level': level,
    'prep': prep,
    'cook': cook,
    'serves': serves,
    'form': form.name,
    'color': color,
    'ings': [for (final i in ings) i.toJson()],
    'steps': _stepsToJson(steps('en')),
    // Dishes from the free AI come in English and in the language of the person.
    if (own && stepsIn.length > 1)
      'stepsIn': {
        for (final e in stepsIn.entries)
          if (e.key != 'en') e.key: _stepsToJson(e.value),
      },
    if (notesIn.isNotEmpty) 'notesIn': notesIn,
    if (looks.isNotEmpty) 'looks': looks,
    if (stamp.isNotEmpty) 'stamp': stamp,
    if (mine) 'mine': true,
    if (photo != null) 'photo': photo,
    if (aiNutrition != null)
      'nutrition': [aiNutrition!.kcal, aiNutrition!.protein, aiNutrition!.carbs, aiNutrition!.fat],
    if (aiCost != null) 'cost': aiCost,
  };

  Recipe withPhoto(String name) => Recipe.fromJson({...toJson(), 'photo': name});

  static List<Map<String, dynamic>> _stepsToJson(List<RecipeStep> l) => [
    for (final s in l) {'t': s.full, 'm': s.minutes},
  ];
  static List<RecipeStep> _stepsFrom(dynamic l) => [
    for (final s in l as List) RecipeStep(s['t'], (s['m'] as num?)?.toInt()),
  ];

  factory Recipe.fromJson(Map<String, dynamic> j) {
    final n = (j['nutrition'] as List?)?.map((e) => (e as num).toDouble()).toList();
    return Recipe(
      id: j['id'],
      // Version 1 kept English and Telugu titles in two fields.
      titles: j['titles'] == null
          ? {'en': j['en'], 'te': j['te']}
          : (j['titles'] as Map<String, dynamic>).cast<String, String>(),
      cuisine: j['cuisine'],
      note: j['note'] ?? '',
      meals: {for (final m in j['meals'] as List) Meal.values.byName(m)},
      level: j['level'],
      prep: j['prep'],
      cook: j['cook'],
      serves: j['serves'],
      form: DishForm.values.byName(j['form']),
      color: j['color'],
      ings: [for (final i in j['ings'] as List) RecipeIng.fromJson(i)],
      stepsIn: {
        'en': _stepsFrom(j['steps']),
        for (final e in (j['stepsIn'] as Map<String, dynamic>? ?? const {}).entries) e.key: _stepsFrom(e.value),
      },
      fromAi: j['mine'] != true,
      mine: j['mine'] == true,
      photo: j['photo'],
      notesIn: {...(j['notesIn'] as Map<String, dynamic>? ?? const {}).cast<String, String>()},
      looks: j['looks'] ?? '',
      stamp: j['stamp'] ?? '',
      aiNutrition: n == null ? null : Nutrition(n[0], n[1], n[2], n[3]),
      aiCost: (j['cost'] as num?)?.toDouble(),
    );
  }
}

enum Diet { everything, eggetarian, vegetarian, vegan, jain }

enum HealthMode { none, highProtein, lowCarb, diabetic, light }

const allergens = [
  'dairy', 'gluten', 'nuts', 'peanut', 'egg', 'soy', 'fish', 'shellfish', 'sesame', 'mustard', //
];

/// Someone at home who needs something different from the household rules.
class Person {
  final String id, name;
  final bool child;

  /// null: eats what the household eats.
  final Diet? diet;
  final HealthMode health;
  final Set<String> allergies;

  /// Catalogue ids they never eat, such as onion and garlic.
  final Set<String> avoid;

  Person({
    String? id,
    required this.name,
    this.child = false,
    this.diet,
    this.health = HealthMode.none,
    this.allergies = const {},
    this.avoid = const {},
  }) : id = id ?? newId();

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'child': child,
    'diet': diet?.name,
    'health': health.name,
    'allergies': allergies.toList(),
    'avoid': avoid.toList(),
  };
  factory Person.fromJson(Map<String, dynamic> j) => Person(
    id: j['id'],
    name: j['name'],
    child: j['child'] ?? false,
    diet: Diet.values.asNameMap()[j['diet']],
    health: HealthMode.values.asNameMap()[j['health']] ?? HealthMode.none,
    allergies: {...?(j['allergies'] as List?)?.cast<String>()},
    avoid: {...?(j['avoid'] as List?)?.cast<String>()},
  );
}

class Profile {
  final String name, lang;
  final int people;
  final Diet diet;
  final HealthMode health;
  final Set<String> allergies, avoid;
  final List<Person> family;
  final int spice; // 0 mild, 1 medium, 2 hot

  /// Fasting food only. Never saved: [on] works it out for each day.
  final bool fasting;

  /// The day someone switched fasting on by hand, as a dateKey.
  final String fastOn;

  /// 'ekadashi', 'shivaratri', 'ramadan' and weekdays '1' (Monday) to '7'.
  final Set<String> fastDays;

  /// Festivals to leave out: 'hindu', 'muslim', 'christian'.
  final Set<String> hideFestivals;
  final bool reminders, onboarded, voice, handsFree;

  /// The home screen has already offered reminders.
  final bool offered;
  final int reminderHour, reminderMinute;
  final String theme; // system, light, dark
  final String model;

  /// Meals the weekly plan fills.
  final Set<Meal> planMeals;

  /// The person's own picture, kept on this phone.
  final String? photo;

  /// Boxes to pack, and on which weekdays.
  final int boxes;
  final Set<int> boxDays;

  /// Language of the sheet for the cook, and the one people speak to the app.
  /// Empty means the app language.
  final String cookLang, speakLang;

  /// Rupees a month for groceries; 0 means no budget.
  final double budget;

  /// Daily goals for the diary; 0 means none.
  final int kcalGoal, proteinGoal;

  const Profile({
    this.name = '',
    this.lang = 'en',
    this.people = 3,
    this.diet = Diet.everything,
    this.health = HealthMode.none,
    this.allergies = const {},
    // Few homes here cook pork, so its dishes show only once it is unticked.
    this.avoid = const {'pork'},
    this.family = const [],
    this.spice = 1,
    this.fasting = false,
    this.fastOn = '',
    this.fastDays = const {},
    this.hideFestivals = const {},
    this.reminders = false,
    this.offered = false,
    this.onboarded = false,
    this.voice = true,
    this.handsFree = false,
    this.reminderHour = 9,
    this.reminderMinute = 0,
    this.theme = 'system',
    this.model = 'claude-opus-5-6',
    this.photo,
    this.planMeals = const {Meal.breakfast, Meal.lunch, Meal.dinner},
    this.boxes = 1,
    this.boxDays = const {1, 2, 3, 4, 5},
    this.cookLang = '',
    this.speakLang = '',
    this.budget = 0,
    this.kcalGoal = 0,
    this.proteinGoal = 0,
  });

  Set<String> get everyAllergy => {...allergies, for (final f in family) ...f.allergies};
  Set<String> get everyAvoid => {...avoid, for (final f in family) ...f.avoid};
  Set<Diet> get everyDiet => {diet, for (final f in family) ?f.diet};
  Set<HealthMode> get goals =>
      {health, for (final f in family) f.health}.where((h) => h != HealthMode.none).toSet();

  /// The rules for one person only, on top of the household's.
  Profile only(Person who) => copyWith(family: [who]);

  /// The same household on a given day: fasting days change what is allowed.
  Profile on(DateTime day) => copyWith(fasting: fastingOn(this, day));

  Profile copyWith({
    String? name,
    String? lang,
    int? people,
    Diet? diet,
    HealthMode? health,
    Set<String>? allergies,
    Set<String>? avoid,
    List<Person>? family,
    int? spice,
    bool? fasting,
    String? fastOn,
    Set<String>? fastDays,
    Set<String>? hideFestivals,
    bool? reminders,
    bool? offered,
    bool? onboarded,
    bool? voice,
    bool? handsFree,
    int? reminderHour,
    int? reminderMinute,
    String? theme,
    String? model,
    String? photo,
    Set<Meal>? planMeals,
    int? boxes,
    Set<int>? boxDays,
    String? cookLang,
    String? speakLang,
    double? budget,
    int? kcalGoal,
    int? proteinGoal,
  }) => Profile(
    name: name ?? this.name,
    lang: lang ?? this.lang,
    people: people ?? this.people,
    diet: diet ?? this.diet,
    health: health ?? this.health,
    allergies: allergies ?? this.allergies,
    avoid: avoid ?? this.avoid,
    family: family ?? this.family,
    spice: spice ?? this.spice,
    fasting: fasting ?? this.fasting,
    fastOn: fastOn ?? this.fastOn,
    fastDays: fastDays ?? this.fastDays,
    hideFestivals: hideFestivals ?? this.hideFestivals,
    reminders: reminders ?? this.reminders,
    offered: offered ?? this.offered,
    onboarded: onboarded ?? this.onboarded,
    voice: voice ?? this.voice,
    handsFree: handsFree ?? this.handsFree,
    reminderHour: reminderHour ?? this.reminderHour,
    reminderMinute: reminderMinute ?? this.reminderMinute,
    theme: theme ?? this.theme,
    model: model ?? this.model,
    photo: photo == '' ? null : photo ?? this.photo,
    planMeals: planMeals ?? this.planMeals,
    boxes: boxes ?? this.boxes,
    boxDays: boxDays ?? this.boxDays,
    cookLang: cookLang ?? this.cookLang,
    speakLang: speakLang ?? this.speakLang,
    budget: budget ?? this.budget,
    kcalGoal: kcalGoal ?? this.kcalGoal,
    proteinGoal: proteinGoal ?? this.proteinGoal,
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'lang': lang,
    'people': people,
    'diet': diet.name,
    'health': health.name,
    'allergies': allergies.toList(),
    'avoid': avoid.toList(),
    'since': 13,
    'family': [for (final f in family) f.toJson()],
    'spice': spice,
    'fastOn': fastOn,
    'fastDays': fastDays.toList(),
    'hideFestivals': hideFestivals.toList(),
    'reminders': reminders,
    'offered': offered,
    'onboarded': onboarded,
    'voice': voice,
    'handsFree': handsFree,
    'reminderHour': reminderHour,
    'reminderMinute': reminderMinute,
    'theme': theme,
    'model': model,
    if (photo != null) 'photo': photo,
    'planMeals': [for (final m in planMeals) m.name],
    'boxes': boxes,
    'boxDays': boxDays.toList(),
    'cookLang': cookLang,
    'speakLang': speakLang,
    'budget': budget,
    'kcalGoal': kcalGoal,
    'proteinGoal': proteinGoal,
  };

  factory Profile.fromJson(Map<String, dynamic> j) {
    const d = Profile();
    Set<String> texts(String k) => {...?(j[k] as List?)?.cast<String>()};
    return Profile(
      name: j['name'] ?? d.name,
      lang: j['lang'] ?? d.lang,
      people: j['people'] ?? d.people,
      diet: Diet.values.asNameMap()[j['diet']] ?? d.diet,
      health: HealthMode.values.asNameMap()[j['health']] ?? d.health,
      allergies: texts('allergies'),
      // Profiles from before 1.3 were saved when no dish had pork.
      avoid: {...texts('avoid'), if (j['since'] == null) 'pork'},
      family: [for (final f in (j['family'] as List?) ?? const []) Person.fromJson(f)],
      spice: j['spice'] ?? d.spice,
      fastOn: j['fastOn'] ?? d.fastOn,
      fastDays: texts('fastDays'),
      hideFestivals: texts('hideFestivals'),
      reminders: j['reminders'] ?? d.reminders,
      offered: j['offered'] ?? d.offered,
      onboarded: j['onboarded'] ?? d.onboarded,
      voice: j['voice'] ?? d.voice,
      handsFree: j['handsFree'] ?? d.handsFree,
      reminderHour: j['reminderHour'] ?? d.reminderHour,
      reminderMinute: j['reminderMinute'] ?? d.reminderMinute,
      theme: j['theme'] ?? d.theme,
      model: j['model'] ?? d.model,
      photo: j['photo'],
      planMeals: j['planMeals'] == null
          ? d.planMeals
          : {for (final m in j['planMeals'] as List) ?Meal.values.asNameMap()[m]},
      boxes: j['boxes'] ?? d.boxes,
      boxDays: j['boxDays'] == null ? d.boxDays : {...(j['boxDays'] as List).cast<int>()},
      cookLang: j['cookLang'] ?? d.cookLang,
      speakLang: j['speakLang'] ?? d.speakLang,
      budget: (j['budget'] as num?)?.toDouble() ?? d.budget,
      kcalGoal: j['kcalGoal'] ?? d.kcalGoal,
      proteinGoal: j['proteinGoal'] ?? d.proteinGoal,
    );
  }
}

/// Something that should always be at home, like 2 kg of rice.
class Keep {
  final String ingId, unit;
  final double qty;
  const Keep(this.ingId, this.qty, this.unit);
  double get grams => toGrams(qty, unit, ingredients[ingId]);

  Map<String, dynamic> toJson() => {'ing': ingId, 'qty': qty, 'unit': unit};
  factory Keep.fromJson(Map<String, dynamic> j) => Keep(j['ing'], (j['qty'] as num).toDouble(), j['unit']);
}

/// Money spent on groceries.
class Spend {
  final String id, label;
  final DateTime at;
  final double rupees;
  Spend(this.at, this.rupees, this.label, {String? id}) : id = id ?? newId();

  Map<String, dynamic> toJson() => {'id': id, 'at': at.toIso8601String(), 'rs': rupees, 'label': label};
  factory Spend.fromJson(Map<String, dynamic> j) =>
      Spend(DateTime.parse(j['at']), (j['rs'] as num).toDouble(), j['label'], id: j['id']);
}

/// One thing eaten, for the nutrition diary. Values are for the whole entry.
class Eaten {
  final String id, label;
  final DateTime at;
  final Nutrition n;
  Eaten(this.at, this.label, this.n, {String? id}) : id = id ?? newId();

  Map<String, dynamic> toJson() => {
    'id': id,
    'at': at.toIso8601String(),
    'label': label,
    'n': [n.kcal, n.protein, n.carbs, n.fat],
  };
  factory Eaten.fromJson(Map<String, dynamic> j) {
    final n = [for (final e in j['n'] as List) (e as num).toDouble()];
    return Eaten(DateTime.parse(j['at']), j['label'], Nutrition(n[0], n[1], n[2], n[3]), id: j['id']);
  }
}

/// The cooking gas cylinder in use, and how long earlier ones lasted.
class Gas {
  final DateTime? since;
  final List<int> lasted;

  /// The new cylinder is already booked, so stop reminding.
  final bool booked;
  const Gas({this.since, this.lasted = const [], this.booked = false});

  Map<String, dynamic> toJson() => {'since': since?.toIso8601String(), 'lasted': lasted, 'booked': booked};
  factory Gas.fromJson(Map<String, dynamic> j) => Gas(
    since: j['since'] == null ? null : DateTime.parse(j['since']),
    lasted: [...(j['lasted'] as List).cast<int>()],
    booked: j['booked'] ?? false,
  );
}

/// What a scanned packet turned out to be, so the next scan needs no typing.
class Product {
  final String? ingId;
  final String name, unit;
  final double qty;
  const Product(this.ingId, this.name, this.qty, this.unit);

  Map<String, dynamic> toJson() => {'ing': ingId, 'name': name, 'qty': qty, 'unit': unit};
  factory Product.fromJson(Map<String, dynamic> j) => Product(
    ingredients.containsKey(j['ing']) ? j['ing'] : null,
    j['name'],
    (j['qty'] as num).toDouble(),
    j['unit'],
  );
}

enum LogKind { cooked, used, wasted }

class LogEntry {
  final LogKind kind;
  final DateTime at;
  final String label;
  final double rupees, grams;
  final int stars;
  const LogEntry(this.kind, this.at, this.label, {this.rupees = 0, this.grams = 0, this.stars = 0});

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'at': at.toIso8601String(),
    'label': label,
    'rs': rupees,
    'g': grams,
    'stars': stars,
  };
  factory LogEntry.fromJson(Map<String, dynamic> j) => LogEntry(
    LogKind.values.byName(j['kind']),
    DateTime.parse(j['at']),
    j['label'],
    rupees: (j['rs'] as num).toDouble(),
    grams: (j['g'] as num).toDouble(),
    stars: j['stars'] ?? 0,
  );
}

/// A dish Genie suggests that is not in the book. The recipe comes when asked for.
class Idea {
  /// The name in English letters and in the language of the person.
  final String title, local, about;

  /// Id of the recipe, once it has been written.
  final String made;
  const Idea(this.title, this.local, this.about, [this.made = '']);

  Map<String, dynamic> toJson() => {'title': title, 'local': local, 'about': about, if (made.isNotEmpty) 'made': made};
  factory Idea.fromJson(Map<String, dynamic> j) => Idea(j['title'], j['local'], j['about'], j['made'] ?? '');
}

class ChatMsg {
  final bool mine;
  final String text;
  final List<String> shopping;
  final String dish;

  /// Ids of dishes in the book that go with the answer.
  final List<String> dishes;

  /// Answered from the book and the kitchen, without any AI.
  final bool free;

  /// New dishes to choose from.
  final List<Idea> ideas;
  const ChatMsg(
    this.mine,
    this.text, {
    this.shopping = const [],
    this.dish = '',
    this.dishes = const [],
    this.free = false,
    this.ideas = const [],
  });

  Map<String, dynamic> toJson() => {
    'mine': mine,
    'text': text,
    'shop': shopping,
    'dish': dish,
    if (dishes.isNotEmpty) 'dishes': dishes,
    if (free) 'free': true,
    if (ideas.isNotEmpty) 'ideas': [for (final i in ideas) i.toJson()],
  };
  factory ChatMsg.fromJson(Map<String, dynamic> j) => ChatMsg(
    j['mine'],
    j['text'],
    shopping: [...?(j['shop'] as List?)?.cast<String>()],
    dish: j['dish'] ?? '',
    dishes: [...?(j['dishes'] as List?)?.cast<String>()],
    free: j['free'] ?? false,
    ideas: [for (final i in (j['ideas'] ?? const []) as List) Idea.fromJson(i)],
  );
}
