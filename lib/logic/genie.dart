import 'dart:math';

import '../core/l10n.dart';
import '../core/units.dart';
import '../data/genie_words.dart';
import '../data/ingredients.dart';
import '../data/recipes.dart';
import '../data/substitutes.dart';
import '../models.dart';
import '../state.dart';
import 'calendar.dart';
import 'kitchen.dart';
import 'quick_add.dart';

/// Genie without any AI: answers from the recipe book, the kitchen and a few
/// rules, on the phone, for free. Returns null when it doesn't know, so that
/// the AI can be asked if there is one.
ChatMsg? genieAnswer(String question, AppState app) => _Genie(question, app).answer();

/// What to say when neither the book nor an AI can answer.
ChatMsg genieCannot(AppState app) => ChatMsg(
  false,
  app.tr(
    'I don\'t know that one without the AI. Ask me about dishes, what is in your kitchen, what to use first, how long food keeps, swaps, or a dish that went wrong.',
    'AI లేకుండా అది నాకు తెలియదు. వంటలు, మీ వంటింట్లో ఉన్నవి, ముందు వాడాల్సినవి, ఏది ఎన్ని రోజులు నిల్వ ఉంటుంది, దేనికి బదులు ఏది, వంట పాడైతే ఏం చేయాలి అని అడగండి.',
  ),
  free: true,
);

final _alone = {for (final w in newAlone) _plain(w)};

/// Whether someone wants to see dishes that are not in the book.
bool wantsNew(String question) {
  final q = _plain(question);
  return _has(q, newWords) || q.split(' ').any(_alone.contains);
}

/// Names of dishes the app already has that go with a question, so that the AI
/// suggests others.
List<String> knownDishes(String question, AppState app) => _Genie(question, app).known();

/// Words in a name that don't make it another dish.
final _little = {
  for (final w in regionWords.values.join('|').split('|')) ..._plain(w).split(' ').map(_sound),
  ...'hyderabad lucknowi marwari kutch kutchi kachchi kathiawadi kodagu kolhapuri coastal konkani malvani assam manipuri naga sikkim sikkimese malnad mewari rayalaseema khandeshi vidarbha kathiawari saurashtra himachali kumaoni garhwali bhojpuri mithila bundelkhandi ladakhi khasi mizo tripuri thanjavur madurai kongu indian style traditional authentic special classic homemade village rustic spicy ka ki ke da di de the a'.split(' ').map(_sound),
};

/// Other words for the same food, in the spelling of [_sound].
final _same = {
  for (final all in 'mutton mamsam mamsa maans mangsho gosht ghosht|chicken kodi koli kozhi murgh murg|fish chepala chepa meen meenu macher machli machhi maach|prawn prawns shrimp royyala royya jhinga chingri chemmeen eral|egg eggs guddu anda muttai motte|curry koora kura sabzi sabji subzi'.split('|'))
    for (final w in all.split(' ')) _sound(w): _sound(all.split(' ').first),
};

/// A name for comparing: without brackets, regions and "with …", and the same
/// for the many ways to spell an Indian word in English letters (roti, rotti).
Set<String> _nameKey(String s) {
  final all = plainText(s.replaceAll(RegExp(r'\([^)]*\)'), ' ')).split(' ').where((w) => w.isNotEmpty).toList();
  final end = all.indexWhere((w) => w == 'with' || w == 'served');
  final words = (end > 0 ? all.sublist(0, end) : all).map(_sound).toSet();
  final main = words.difference(_little);
  return (main.isEmpty ? words : main).map((w) => _same[w] ?? w).toSet();
}

String _sound(String w) => w
    .replaceAll(RegExp('t?ch+'), 'c')
    .replaceAll('ph', 'f')
    .replaceAllMapped(RegExp('([bcdgjkpst])h+'), (m) => m[1]!)
    .replaceAll(RegExp(r'ee|ie$|y$'), 'i')
    .replaceAll(RegExp('oo|ou'), 'u')
    .replaceAll('w', 'v')
    .replaceAll('z', 'j')
    .replaceAllMapped(RegExp(r'([a-z])\1+'), (m) => m[1]!);

/// The same word, or a long one with one letter more, less or different:
/// bobbatlu and bobbattu.
bool _near(String a, String b) {
  if (a == b) return true;
  if (min(a.length, b.length) < 6 || (a.length - b.length).abs() > 1 || !_latin.hasMatch(a)) return false;
  var i = 0;
  while (i < a.length && i < b.length && a[i] == b[i]) {
    i++;
  }
  return a.substring(i + (a.length >= b.length ? 1 : 0)) == b.substring(i + (b.length >= a.length ? 1 : 0));
}

/// Whether the app has this dish: "Goan Ambot Tik" is "Ambot tik (sour and hot
/// fish)", "Thukpa" is "Vegetable thukpa", and "Ulavacharu" is "Ulava charu". The
/// server checks in the same way.
bool inTheBook(String name, AppState app) {
  String joined(Set<String> words) => words.join().replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);
  final k = _nameKey(name), one = joined(k);
  if (one.isEmpty) return false;
  return app.recipes.any(
    (r) => r.titles.values.any((t) {
      final b = _nameKey(t);
      return k.every((w) => b.any((x) => _near(w, x))) || _near(one, joined(b));
    }),
  );
}

// ── Reading the question ─────────────────────────────────────────────────

String _plain(String s) => plainText(s).replaceAll('\u200c', '');
final _latin = RegExp('[a-z]');

final _matchers = <String, bool Function(String)>{};

/// Whether [q] has one of [words], written as in genie_words.dart.
bool _has(String q, String words) => (_matchers[words] ??= _matcher(words))(q);

bool Function(String) _matcher(String words) {
  final whole = <String>[], parts = <String>[];
  for (final w in words.split('|')) {
    final p = _plain(w);
    if (p.isEmpty) continue;
    _latin.hasMatch(p) ? whole.add(w.endsWith('*') ? '$p\\S*' : p) : parts.add(p);
  }
  final re = RegExp('(?:^| )(?:${whole.join('|')})(?= |\$)');
  return (q) => (whole.isNotEmpty && re.hasMatch(q)) || parts.any(q.contains);
}

/// Names end differently inside a sentence: పాలు → పాలతో, பால் → பாலில்.
String _stem(String name) {
  const loose = {'\u0C41', '\u0C02', '\u0BCD', '\u0CC1', '\u093E'};
  if (_latin.hasMatch(name)) return name;
  final s = name.endsWith('\u0BAE\u0BCD') ? name.substring(0, name.length - 2) : name;
  return s.length > 3 && loose.contains(s[s.length - 1]) ? s.substring(0, s.length - 1) : s;
}

/// Every food name the app knows, the longest first.
final List<(String, String)> _foods = () {
  final m = <String, String>{};
  for (final i in ingredients.values) {
    for (final n in [i.id.replaceAll('_', ' '), ...i.allNames]) {
      final s = _stem(_plain(n));
      if (s.length > 2) m.putIfAbsent(s, () => i.id);
    }
  }
  return [for (final e in m.entries) (e.key, e.value)]..sort((a, b) => b.$1.length.compareTo(a.$1.length));
}();

typedef _Food = ({int at, int end, String id});

/// The foods named in [q], in order, and [q] without them.
(List<_Food>, String) _foodsIn(String q) {
  final found = <_Food>[];
  var s = ' $q ';
  for (final (name, id) in _foods) {
    for (var from = 0; ;) {
      final at = s.indexOf(' $name', from);
      if (at < 0) break;
      var end = at + 1 + name.length;
      if (_latin.hasMatch(name)) {
        for (final more in const ['es', 's']) {
          if (s.startsWith('$more ', end)) end += more.length;
        }
        if (s[end] != ' ') {
          from = end;
          continue;
        }
      } else {
        end = s.indexOf(' ', end);
      }
      found.add((at: at, end: end, id: id));
      s = s.replaceRange(at + 1, end, '_' * (end - at - 1));
      from = end;
    }
  }
  return (found..sort((a, b) => a.at.compareTo(b.at)), s.replaceAll(RegExp('_+'), ' ').trim());
}

final Map<String, List<String>> _titles = {for (final r in builtInRecipes) r.id: _titlesOf(r)};
List<String> _titlesOf(Recipe r) => [for (final t in r.titles.values) _stem(_plain(t))];

class _Genie {
  final AppState app;
  final String q;
  final Profile home;

  /// Foods in the question, and what is left of it without them.
  late final List<_Food> foods;
  late final String rest;

  _Genie(String question, this.app) : q = _plain(question), home = app.today {
    final (f, r) = _foodsIn(q);
    foods = f;
    rest = r;
  }

  String get lang => app.lang;
  String tr(String en, String te, [List<Object?> args = const []]) => trIn(lang, en, te, args);
  bool has(String words) => _has(q, words);

  ChatMsg say(String text, {Iterable<Recipe> dishes = const [], List<String> shopping = const []}) =>
      ChatMsg(false, text, dishes: [for (final r in dishes) r.id], shopping: shopping, free: true);

  String name(Ing i) => i.name(lang).toLowerCase();
  String list(Iterable<String> all, [int most = 8]) {
    final l = all.toList();
    final more = l.length - most;
    return [l.take(most).join(', '), if (more > 0) tr('and {0} more', 'ఇంకా {0}', [more])].join(' ');
  }

  List<String> known() {
    final region = regionWords.entries.where((e) => _has(rest, e.value)).map((e) => e.key).firstOrNull;
    final ids = {for (final f in foods) f.id};
    final close = [
      for (final m in app.ranked)
        if (region == null || m.recipe.cuisine == region)
          if (ids.isEmpty || m.recipe.ings.any((i) => ids.contains(i.ingId) && !i.optional)) m.recipe.en,
    ];
    final own = [
      for (final r in app.recipes)
        if (r.own || r.online) r.en,
    ];
    return {...own.take(20), ...close.take(50)}.toList();
  }

  ChatMsg? answer() {
    if (q.length < 2) return null;
    final words = q.split(' ').length;
    return _rescue() ??
        (has(notForBook) ? null : _known(words)) ??
        (words <= 4 && has(helloWords) ? _hello() : null);
  }

  ChatMsg? _known(int words) {
    final dish = _dishNamed() ?? _dishAlmost();
    return _keeps(dish) ??
        _useFirst(dish) ??
        _swap() ??
        _gas() ??
        _money() ??
        _festival() ??
        _numbers(dish) ??
        _stockList() ??
        _missing(dish) ??
        _shopping(dish) ??
        _plan(dish) ??
        (dish != null ? _dish(dish) : null) ??
        _stock() ??
        _cook(words);
  }

  ChatMsg _hello() => say(
    tr(
      'Hello! Ask me what to cook, what to use first, how long something keeps, what to use instead, or how to save a dish that went wrong.',
      'నమస్తే! ఏం వండాలి, ముందు ఏవి వాడాలి, ఏది ఎన్ని రోజులు నిల్వ ఉంటుంది, దేనికి బదులు ఏది వాడాలి, పాడైన వంటను ఎలా సరిచేయాలి అని అడగండి.',
    ),
  );

  // ── A dish went wrong ──────────────────────────────────────────────────

  ChatMsg? _rescue() {
    bool both(String a, String b) => has(a) && has(b);
    final much = has(tooMuch);
    final text = has(burnt)
        ? tr(
            'Turn off the flame and don\'t stir. Pour the top part into a clean pan and leave the stuck layer behind. If a light smell stays, add a little lemon and fresh coriander. If it tastes burnt, don\'t use it.',
            'మంట ఆపండి, కలపకండి. పైభాగం మాత్రమే వేరే గిన్నెలోకి వంచి, అడుగున అంటుకున్నది వదిలేయండి. కొద్దిగా వాసన ఉంటే నిమ్మరసం, కొత్తిమీర వేయండి. మాడిన రుచి వస్తుంటే వాడకండి.',
          )
        : has(salty) || (much && has(salt))
        ? tr(
            'Add more of everything else without salt: hot water, boiled dal, potato or other vegetables. A spoon of curd, coconut milk or lemon juice also softens the taste. Then simmer for five minutes.',
            'ఉప్పు లేకుండా మిగతావి ఇంకొంచెం కలపండి: వేడి నీళ్లు, ఉడికిన పప్పు, బంగాళాదుంప లేదా వేరే కూరగాయలు. ఒక చెంచా పెరుగు, కొబ్బరి పాలు లేదా నిమ్మరసం కూడా ఉప్పదనం తగ్గిస్తాయి. తర్వాత ఐదు నిమిషాలు ఉడికించండి.',
          )
        : much && (has(spicy) || has(chilli))
        ? tr(
            'Stir in curd, coconut milk, cream or a spoon of ghee. A small piece of jaggery also calms the heat. Serve it with plain rice or curd.',
            'పెరుగు, కొబ్బరి పాలు, మీగడ లేదా ఒక చెంచా నెయ్యి కలపండి. చిన్న బెల్లం ముక్క కూడా కారం తగ్గిస్తుంది. అన్నం లేదా పెరుగుతో వడ్డించండి.',
          )
        : much && has(sourWords)
        ? tr(
            'Add a small piece of jaggery or a pinch of sugar and simmer for two minutes. Coconut or a boiled potato also helps.',
            'చిన్న బెల్లం ముక్క లేదా చిటికెడు చక్కెర వేసి రెండు నిమిషాలు ఉడికించండి. కొబ్బరి లేదా ఉడికిన బంగాళాదుంప కూడా పనిచేస్తుంది.',
          )
        : much && has(sweetWords)
        ? tr(
            'Add a pinch of salt and a little lemon juice, or more of the main ingredient without sugar. In a kheer, add more milk.',
            'చిటికెడు ఉప్పు, కొద్దిగా నిమ్మరసం వేయండి. లేదా చక్కెర లేకుండా అసలు పదార్థం ఇంకొంచెం కలపండి. పాయసంలో అయితే పాలు కలపండి.',
          )
        : has(bitterWords) && !foods.any((f) => f.id == 'bitter_gourd')
        ? tr(
            'Add a little jaggery with tamarind or lemon. If burnt spices made it bitter, pick out what you can and add fresh onion and tomato.',
            'కొద్దిగా బెల్లం, చింతపండు లేదా నిమ్మరసం వేయండి. మాడిన పోపు వల్ల చేదైతే, తీయగలిగినవి తీసేసి కొత్తగా ఉల్లి, టమాటా వేయండి.',
          )
        : both(milkWords, split)
        ? tr(
            'If it smells fresh and only split while boiling, add a little lemon, strain it, and you have paneer. Use the water for chapati dough. If it smells sour or bad, throw it away.',
            'వాసన బాగుండి, కాచేటప్పుడు మాత్రమే విరిగితే, కొద్దిగా నిమ్మరసం వేసి వడకట్టండి, పనీర్ వస్తుంది. ఆ నీళ్లు చపాతీ పిండికి వాడండి. పుల్లటి లేదా చెడు వాసన వస్తే పారేయండి.',
          )
        : both(batter, notRising)
        ? tr(
            'Keep it in a warm place for a few more hours, such as an oven with only the light on. In cold weather it can take 12 to 16 hours. Mix it with your hand and fill the pot only halfway. To cook it today, add a pinch of baking soda at the last minute.',
            'ఇంకొన్ని గంటలు వెచ్చని చోట ఉంచండి, లైట్ మాత్రమే వేసిన ఒవెన్ లాంటిది. చలికాలంలో 12 నుంచి 16 గంటలు పట్టవచ్చు. చేత్తో కలిపి, గిన్నెను సగం వరకే నింపండి. ఈరోజే వండాలంటే చివరి నిమిషంలో చిటికెడు వంట సోడా వేయండి.',
          )
        : both(rice, mushy)
        ? tr(
            'Spread it on a wide plate and let it cool, so that the steam leaves. It is still good for curd rice, pongal or cutlets. Next time use a little less water.',
            'వెడల్పాటి పళ్లెంలో పరిచి ఆరనివ్వండి, ఆవిరి పోతుంది. పెరుగన్నం, పొంగలి లేదా కట్లెట్‌కు బాగుంటుంది. ఈసారి నీళ్లు కొంచెం తగ్గించండి.',
          )
        : both(pulses, stillHard)
        ? tr(
            'Add hot water, never cold, and cook for two more whistles. Add salt, tomato and tamarind only after it is soft, because they keep it hard. Old dal needs an hour of soaking first.',
            'చల్లటి నీళ్లు కాదు, వేడి నీళ్లు పోసి ఇంకో రెండు విజిల్స్ రానివ్వండి. ఉప్పు, టమాటా, చింతపండు ఉడికాకే వేయండి, ముందే వేస్తే ఉడకదు. పాత పప్పును ఒక గంట నానబెట్టాలి.',
          )
        : both(dough, clings)
        ? tr(
            'Dust in dry flour, one spoon at a time, and knead with a few drops of oil. Then cover it and let it rest for fifteen minutes.',
            'ఒక్కో చెంచా పొడి పిండి చల్లుతూ, కొన్ని చుక్కల నూనెతో కలపండి. తర్వాత మూతపెట్టి పదిహేను నిమిషాలు ఉంచండి.',
          )
        : has(oily) || (much && has(oil))
        ? tr(
            'Let it stand for five minutes and take the oil off the top with a spoon. In the fridge the fat sets and lifts off even more easily.',
            'ఐదు నిమిషాలు కదపకుండా ఉంచి, పైన తేలిన నూనెను చెంచాతో తీసేయండి. ఫ్రిజ్‌లో పెడితే నూనె గడ్డకట్టి ఇంకా తేలిగ్గా వస్తుంది.',
          )
        : has(watery)
        ? tr(
            'Boil it without a lid for a few minutes. Or mash some of the potato or dal into it. You can also mix a teaspoon of rice flour in cold water, stir it in and boil for two minutes.',
            'మూత లేకుండా కొన్ని నిమిషాలు మరిగించండి. లేదా అందులోని బంగాళాదుంప, పప్పు కొద్దిగా మెదపండి. ఒక టీస్పూన్ బియ్యప్పిండిని చల్లటి నీళ్లలో కలిపి పోసి, రెండు నిమిషాలు మరిగించవచ్చు.',
          )
        : null;
    return text == null ? null : say(text);
  }

  // ── How long it keeps, what to use first ───────────────────────────────

  String _span(int d) => d < 14
      ? tr('{0} days', '{0} రోజులు', [d])
      : d < 60
      ? tr('{0} weeks', '{0} వారాలు', [d ~/ 7])
      : tr('{0} months', '{0} నెలలు', [d ~/ 30]);

  ChatMsg? _keeps(Recipe? dish) {
    if (!has(howLong)) return null;
    final raw = foods.map((f) => ingredients[f.id]!).firstOrNull;
    Ing? ing = raw ?? (dish == null && has(pulses) ? ingredients['cooked_dal'] : null);
    if (ing == null) dish ??= _shortest(_wordInTitles());
    var cooked = ing?.tags.contains('cooked') ?? false;
    if (!cooked && (dish != null || has(cookedWords))) {
      cooked = true;
      ing = ingredients[dish != null
          ? leftoverOf(dish).ing
          : raw == null
          ? 'cooked_dish'
          : raw.id == 'rice'
          ? 'cooked_rice'
          : raw.cat == FoodCat.pulse
          ? 'cooked_dal'
          : raw.id == 'chicken'
          ? 'cooked_chicken'
          : 'cooked_dish'];
    }
    if (ing == null) return null;
    final what = dish?.title(lang) ?? (cooked && raw != null ? name(raw) : name(ing));
    if (cooked) {
      return say(
        tr(
          'Cooked food: {0} keeps for {1} in the fridge, in a closed box. Put it in within two hours of cooking and heat it until it steams. If it smells or looks different, throw it away.',
          'వండినది: {0} ఫ్రిజ్‌లో మూతపెట్టిన డబ్బాలో {1} ఉంటుంది. వండిన రెండు గంటల్లోపు ఫ్రిజ్‌లో పెట్టి, తినే ముందు ఆవిరి వచ్చే వరకు వేడి చేయండి. వాసన లేదా రంగు మారితే పారేయండి.',
          [what, _span(ing.shelfDays)],
        ),
      );
    }
    final mine = [
      for (final p in app.pantry)
        if (p.ingId == ing.id && !p.expired && p.expiry != null) p.daysLeft()!,
    ]..sort();
    return say(
      [
        tr('Stored well, {0} keeps for about {1}.', 'సరిగ్గా నిల్వ చేస్తే {0} దాదాపు {1} ఉంటుంది.', [what, _span(ing.shelfDays)]),
        if (mine.isNotEmpty)
          mine.first == 0
              ? tr('Use yours today.', 'మీ దగ్గర ఉన్నది ఈరోజే వాడండి.')
              : tr('Yours is good for {0} days.', 'మీ దగ్గర ఉన్నది ఇంకా {0} రోజులు బాగుంటుంది.', [mine.first]),
      ].join(' '),
    );
  }

  String _when(int days) => days <= 0
      ? tr('today', 'ఈరోజు')
      : days == 1
      ? tr('tomorrow', 'రేపు')
      : tr('in {0} days', '{0} రోజుల్లో', [days]);

  ChatMsg? _useFirst(Recipe? dish) {
    if (dish != null || !has(goingBad) && !(has(firstOfAll) && has(toUse))) return null;
    final soon = app.useSoon.where((p) => !p.expired).toList(), old = app.useSoon.where((p) => p.expired);
    final lines = [
      if (soon.isEmpty)
        tr('Nothing has to be used in the next three days.', 'వచ్చే మూడు రోజుల్లో తప్పక వాడాల్సినవి ఏమీ లేవు.')
      else
        tr('Use these first: {0}.', 'ముందు ఇవి వాడండి: {0}.', [
          list([for (final p in soon) '${p.label(lang).toLowerCase()} (${_when(p.daysLeft()!)})']),
        ]),
      if (old.isNotEmpty)
        tr('Past the date, so check before using: {0}.', 'గడువు దాటినవి, చూసి వాడండి: {0}.', [
          list([for (final p in old) p.label(lang).toLowerCase()]),
        ]),
    ];
    final good = [
      for (final m in app.ranked)
        if (m.rescues.isNotEmpty) m,
    ];
    return say(lines.join('\n'), dishes: [for (final m in good.take(3)) m.recipe]);
  }

  // ── Swaps ──────────────────────────────────────────────────────────────

  ChatMsg? _swap() {
    final instead = has(insteadOf);
    if (!instead && (!has(ranOut) || has(cookWords))) return null;
    for (final f in foods) {
      final ing = ingredients[f.id]!;
      final swaps = [
        for (final s in substitutes[f.id] ?? const <(String, String, String?)>[])
          if (s.$3 == null || !(allergic(ingredients[s.$3], home) || dietBlocks(ingredients[s.$3], home))) s,
      ];
      if (swaps.isEmpty) continue;
      return say(
        [
          tr('Instead of {0}:', '{0} బదులు:', [name(ing)]),
          for (final s in swaps) '• ${tr(s.$1, s.$2)}',
        ].join('\n'),
      );
    }
    if (!instead || foods.isEmpty) return null;
    return say(
      tr('I have no good swap for {0}. Dishes without it:', '{0} బదులు మంచి ప్రత్యామ్నాయం నా దగ్గర లేదు. అది లేని వంటలు:', [
        name(ingredients[foods.first.id]!),
      ]),
      dishes: [
        for (final m in app.ranked.where((m) => !m.recipe.ings.any((i) => i.ingId == foods.first.id)).take(3)) m.recipe,
      ],
    );
  }

  // ── Gas, money, festivals ──────────────────────────────────────────────

  ChatMsg? _gas() {
    if (!has(cylinder) && !(has(gasWords) && has(gasAsk))) return null;
    final ends = gasEnds(app.gas, home.people);
    if (ends == null) {
      return say(
        tr(
          'I don\'t know when your cylinder was connected. Set the date on the Gas cylinder page and I will count the days.',
          'మీ సిలిండర్ ఎప్పుడు పెట్టారో నాకు తెలియదు. గ్యాస్ సిలిండర్ పేజీలో తేదీ పెడితే నేను రోజులు లెక్కిస్తాను.',
        ),
      );
    }
    final left = daysBetween(DateTime.now(), ends);
    return say(
      left <= 0
          ? tr('By my count the cylinder should be empty by now. Book one today.', 'నా లెక్క ప్రకారం సిలిండర్ ఈపాటికి అయిపోయి ఉండాలి. ఈరోజే బుక్ చేయండి.')
          : left <= gasBookAhead
          ? tr('The gas should last about {0} days more. Book a cylinder now.', 'గ్యాస్ ఇంకా దాదాపు {0} రోజులు వస్తుంది. ఇప్పుడే సిలిండర్ బుక్ చేయండి.', [left])
          : tr('The gas should last about {0} days more.', 'గ్యాస్ ఇంకా దాదాపు {0} రోజులు వస్తుంది.', [left]),
    );
  }

  ChatMsg? _money() {
    if (!has(moneyWords)) return null;
    final now = DateTime.now(), spent = app.spentIn(now.year, now.month), b = app.profile.budget;
    return say(
      [
        tr('You have spent {0} on groceries this month.', 'ఈ నెల సరుకులకు {0} ఖర్చు చేశారు.', [rupees(spent)]),
        if (b > 0)
          spent <= b
              ? tr('{0} of your budget is left.', 'బడ్జెట్‌లో ఇంకా {0} ఉంది.', [rupees(b - spent)])
              : tr('That is {0} over your budget.', 'బడ్జెట్ కంటే {0} ఎక్కువ.', [rupees(spent - b)]),
      ].join(' '),
    );
  }

  ChatMsg? _festival() {
    final next = upcomingFestivals(DateTime.now(), app.profile);
    final named = [
      for (final u in next)
        if (u.festival.names.any((n) => n.split(RegExp('[/,&(]')).any((p) => _called(_stem(_plain(p)))))) u,
    ].firstOrNull;
    final u = named ?? (has(festivalWords) ? next.firstOrNull : null);
    if (u == null) return null;
    final f = u.festival, days = daysBetween(DateTime.now(), u.day);
    return say(
      '${tr('{0} is {1}.', '{0} {1}.', [f.name(lang), _when(days)])} ${f.note(lang)}',
      dishes: [for (final id in f.dishes) ?app.recipe(id)].where((r) => suitable(r, app.profile)).take(4),
    );
  }

  // ── Numbers ────────────────────────────────────────────────────────────

  ChatMsg? _numbers(Recipe? dish) {
    if (!has(nutritionWords)) return null;
    String facts(Nutrition n) => tr(
      '{0} kcal, {1} g protein, {2} g carbs, {3} g fat',
      '{0} కిలో క్యాలరీలు, {1} గ్రా ప్రోటీన్, {2} గ్రా కార్బ్స్, {3} గ్రా కొవ్వు',
      [for (final v in [n.kcal, n.protein, n.carbs, n.fat]) v.round()],
    );
    if (dish != null) {
      return say(
        tr('One serving of {0} has about {1}.', 'ఒకరికి {0} లో దాదాపు {1}.', [dish.title(lang), facts(perServing(dish))]),
        dishes: [dish],
      );
    }
    final i = ingredients[foods.firstOrNull?.id];
    if (i == null) return null;
    return say(
      tr('100 g of {0} has about {1}.', '100 గ్రాముల {0} లో దాదాపు {1}.', [
        name(i),
        facts(Nutrition(i.kcal, i.protein, i.carbs, i.fat)),
      ]),
    );
  }

  // ── What there is and what to buy ──────────────────────────────────────

  List<PantryItem> get _fresh => [
    for (final p in app.pantry)
      if (!p.expired) p,
  ];

  String get _noStock => tr(
    'Your kitchen list is empty. Add what you have on the Kitchen page and I can tell you much more.',
    'మీ వంటింటి జాబితా ఖాళీగా ఉంది. వంటిల్లు పేజీలో ఉన్నవి చేర్చండి, అప్పుడు ఇంకా బాగా చెప్పగలను.',
  );

  ChatMsg? _stockList() {
    if (!has(kitchenList)) return null;
    if (_fresh.isEmpty) return say(_noStock);
    return say(tr('In your kitchen: {0}.', 'మీ వంటింట్లో: {0}.', [list({for (final p in _fresh) p.label(lang).toLowerCase()}, 20)]));
  }

  ChatMsg? _stock() {
    if (foods.isEmpty || !has(haveIt) || has(cookWords)) return null;
    final lines = <String>[], buy = <String>[];
    for (final id in {for (final f in foods) f.id}.take(4)) {
      final ing = ingredients[id]!, mine = _fresh.where((p) => p.ingId == id).toList();
      if (mine.isEmpty) {
        lines.add(tr('There is no {0} in your kitchen list.', 'మీ వంటింటి జాబితాలో {0} లేదు.', [name(ing)]));
        buy.add('${ing.en} ${plainQty(usualQty(ing))} ${ing.unit}');
      } else {
        final grams = mine.fold<double>(0, (a, p) => a + p.grams), unit = mine.first.unit;
        lines.add(tr('{0}: you have {1}.', '{0}: మీ దగ్గర {1} ఉంది.', [ing.name(lang), fmtQty(fromGrams(grams, unit, ing), unit, lang)]));
      }
    }
    return say(lines.join('\n'), shopping: buy);
  }

  ChatMsg? _missing(Recipe? dish) {
    if (dish == null || !has(missing)) return null;
    final m = matchRecipe(dish, app.pantry, home);
    if (m.missing.isEmpty) {
      return say(tr('You have everything for {0}.', '{0}: కావాల్సినవన్నీ ఉన్నాయి.', [dish.title(lang)]), dishes: [dish]);
    }
    final items = shoppingFor([(dish, home.people)], app.pantry, home, sides: false);
    return say(
      tr('For {0} you still need: {1}.', '{0}: ఇంకా కావాల్సినవి {1}.', [
        dish.title(lang),
        list([for (final i in m.missing) i.label(lang).toLowerCase()], 12),
      ]),
      dishes: [dish],
      shopping: [for (final i in items) '${i.name} ${plainQty(i.qty)} ${i.unit}'],
    );
  }

  ChatMsg? _shopping(Recipe? dish) {
    if (dish != null || !has(shopWords)) return null;
    final open = app.shopping.where((s) => !s.done).toList();
    return say(
      open.isEmpty
          ? tr('Your shopping list is empty.', 'మీ షాపింగ్ జాబితా ఖాళీగా ఉంది.')
          : tr('On your shopping list: {0}.', 'మీ షాపింగ్ జాబితాలో: {0}.', [
              list([for (final s in open) '${s.label(lang).toLowerCase()} ${fmtQty(s.qty, s.unit, lang)}'], 15),
            ]),
    );
  }

  ChatMsg? _plan(Recipe? dish) {
    if (dish != null || foods.isNotEmpty || !has(planWords)) return null;
    final next = has(tomorrow), day = addDays(dayOf(DateTime.now()), next ? 1 : 0), slots = app.planFor(day);
    if (slots.isEmpty) {
      return say(
        next
            ? tr('Nothing is planned for tomorrow. These would suit you:', 'రేపటికి ఏమీ ప్లాన్ చేయలేదు. ఇవి మీకు సరిపోతాయి:')
            : tr('Nothing is planned for today. These would suit you:', 'ఈరోజుకు ఏమీ ప్లాన్ చేయలేదు. ఇవి మీకు సరిపోతాయి:'),
        dishes: [for (final m in app.rankedOn(day).take(3)) m.recipe],
      );
    }
    return say(
      [
        next ? tr('Planned for tomorrow:', 'రేపటి ప్లాన్:') : tr('Planned for today:', 'ఈరోజు ప్లాన్:'),
        for (final m in Meal.values)
          if (slots[m] case final r?) '• ${_meal(m)}: ${r.title(lang)}',
      ].join('\n'),
      dishes: {for (final r in slots.values) r}.take(5),
    );
  }

  String _meal(Meal m) => switch (m) {
    Meal.breakfast => tr('Breakfast', 'అల్పాహారం'),
    Meal.tiffin => tr('Tiffin box', 'టిఫిన్ బాక్స్'),
    Meal.lunch => tr('Lunch', 'మధ్యాహ్నం'),
    Meal.snack => tr('Snack', 'చిరుతిండి'),
    Meal.dinner => tr('Dinner', 'రాత్రి'),
  };

  // ── Dishes ─────────────────────────────────────────────────────────────

  /// A dish called by its full name; the longest name wins.
  Recipe? _dishNamed() {
    Recipe? best;
    var len = 2;
    final s = ' $q ';
    for (final r in app.recipes) {
      for (final t in _titles[r.id] ?? _titlesOf(r)) {
        if (t.length <= len) continue;
        final at = s.indexOf(' $t');
        if (at < 0) continue;
        final end = at + 1 + t.length;
        if (_latin.hasMatch(t) && !s.startsWith(' ', end) && !s.startsWith('s ', end)) continue;
        (best, len) = (r, t.length);
      }
    }
    return best;
  }

  bool _called(String name) => name.length > 2 && ' $q'.contains(' $name');

  Recipe? _shortest(bool Function(Recipe)? named) {
    if (named == null) return null;
    final l = app.recipes.where(named).toList()..sort((a, b) => a.title(lang).length.compareTo(b.title(lang).length));
    return l.firstOrNull;
  }

  /// "Gutti vankaya" for Gutti vankaya kura: two words of a name in a row.
  Recipe? _dishAlmost() {
    final w = q.split(' ');
    bool plain(String x) => x.length < 3 || _common.contains(x) || _has(x, cookWords) || _filters.any((f) => _has(x, f));
    for (var i = 0; i + 1 < w.length; i++) {
      if (plain(w[i]) || plain(w[i + 1])) continue;
      final two = ' ${w[i]} ${_stem(w[i + 1])}';
      final r = _shortest((r) => (_titles[r.id] ?? _titlesOf(r)).any((t) => ' $t'.contains(two)));
      if (r != null) return r;
    }
    return null;
  }

  /// Words that already say what kind of dish is wanted.
  static final _filters = [
    boxWords, breakfastWords, lunchWords, snackWords, dinnerWords, quickWords, fastingWords, proteinWords, carbWords, //
    diabeticWords, lightWords, kidWords, dessertWords, meatWords, vegWords, tomorrow, ...regionWords.values,
  ];

  ChatMsg _dish(Recipe r) {
    final m = matchRecipe(r, app.pantry, home);
    return say(
      [
        tr('{0} takes about {1} minutes. Tap it for every step.', '{0}: దాదాపు {1} నిమిషాలు పడుతుంది. ప్రతి స్టెప్ చూడటానికి నొక్కండి.', [
          r.title(lang),
          r.minutes,
        ]),
        if (!suitable(r, home))
          tr('Careful: it doesn\'t suit the food rules in your profile.', 'గమనించండి: ఇది మీ ప్రొఫైల్‌లోని ఆహార నియమాలకు సరిపోదు.')
        else if (app.pantry.isNotEmpty)
          m.ready
              ? tr('You have everything for it.', 'దీనికి కావాల్సినవన్నీ ఉన్నాయి.')
              : tr('Still to buy: {0}.', 'ఇంకా కొనాల్సినవి: {0}.', [list([for (final i in m.missing) i.label(lang).toLowerCase()], 5)]),
      ].join(' '),
      dishes: [r],
    );
  }

  /// Foods they want, and foods they want left out.
  (Set<String>, Set<String>) _withAndWithout() {
    final want = <String>{}, not = <String>{}, s = ' $q ';
    final before = RegExp('(?:^| )(?:${withoutBefore.split('|').map(_plain).join('|')})(?= )').firstMatch(s);
    final afters = [
      for (final w in withoutAfter.split('|').map(_plain))
        _latin.hasMatch(w) ? s.indexOf(RegExp(' $w(?= )')) : s.indexOf(w),
    ].where((i) => i >= 0);
    final after = afters.isEmpty ? -1 : afters.reduce(max);
    for (final f in foods) {
      final out = (before != null && f.at >= before.end - 1) || (after >= 0 && f.at < after);
      (out ? not : want).add(f.id);
    }
    return (want, not);
  }

  ChatMsg? _cook(int words) {
    final (want, not) = _withAndWithout();
    bool on(String w) => _has(rest, w);
    final box = on(boxWords) && !(lang == 'te' && !_has(rest, 'బాక్స్|డబ్బా|box|lunchbox|dabba'));
    final meal = box
        ? Meal.tiffin
        : on(breakfastWords)
        ? Meal.breakfast
        : on(lunchWords)
        ? Meal.lunch
        : on(snackWords)
        ? Meal.snack
        : on(dinnerWords)
        ? Meal.dinner
        : null;
    final said = RegExp(r'(\d{1,3}) ?(?:min|mins|minutes?|నిమి|मिनट|நிமி|ನಿಮಿ)').firstMatch(q)?[1];
    final limit = said != null ? int.parse(said) : (on(quickWords) ? 25 : null);
    final region = regionWords.entries.where((e) => on(e.value)).map((e) => e.key).firstOrNull;
    final fasting = on(fastingWords), meat = on(meatWords);
    final tests = <bool Function(Recipe)>[
      if (want.isNotEmpty) (r) => want.every((id) => r.ings.any((i) => i.ingId == id && !i.optional)),
      if (not.isNotEmpty) (r) => !r.ings.any((i) => not.contains(i.ingId) && !i.optional),
      if (meal != null) (r) => r.meals.contains(meal),
      if (limit != null) (r) => r.minutes <= limit,
      if (region != null) (r) => r.cuisine == region,
      if (meat) (r) => r.ings.any((i) => !i.optional && (i.ing?.tags.any(const {'meat', 'fish', 'shellfish'}.contains) ?? false)),
      if (!meat && on(vegWords))
        (r) => !r.ings.any((i) => i.ing?.tags.any(const {'meat', 'fish', 'shellfish', 'egg'}.contains) ?? false),
      if (on(dessertWords)) isSweet,
      if (on(proteinWords)) (r) => fitsHealth(r, HealthMode.highProtein),
      if (on(carbWords)) (r) => fitsHealth(r, HealthMode.lowCarb),
      if (on(diabeticWords)) (r) => fitsHealth(r, HealthMode.diabetic),
      if (on(lightWords)) (r) => fitsHealth(r, HealthMode.light),
      if (on(kidWords)) (r) => heat(r) == 0,
    ];
    final cook = has(cookWords);
    final named = want.isEmpty && (cook || words <= 3) ? _wordInTitles() : null;
    if (named != null) tests.add(named);
    // A food alone is a wish for dishes; inside a longer question it isn't.
    if (!cook && !fasting && (tests.isEmpty || words > 4 && meal == null && region == null)) return null;
    final pool = fasting && !home.fasting
        ? rankRecipes(app.recipes, app.pantry, app.profile.copyWith(fasting: true))
        : app.ranked;
    final good = [
      for (final m in pool)
        if (tests.every((t) => t(m.recipe))) m,
    ];
    if (good.isEmpty) {
      return say(
        tr(
          'I found no dish like that in the book that suits your home. Try asking for less at once.',
          'మీ ఇంటికి సరిపోయే అలాంటి వంట పుస్తకంలో దొరకలేదు. ఒకేసారి తక్కువ షరతులతో అడిగి చూడండి.',
        ),
      );
    }
    final now = good.where((m) => m.ready).toList(), some = want.map((id) => name(ingredients[id]!)).join(', ');
    final text = app.pantry.isEmpty || (now.isEmpty && !_has(q, ready))
        ? want.isNotEmpty
              ? tr('With {0} you can make:', '{0} తో ఇవి చేయవచ్చు:', [some])
              : tr('These would suit you:', 'ఇవి మీకు సరిపోతాయి:')
        : now.length == 1 && good.length > 1
        ? tr('You have everything for the first one. The others come close:', 'మొదటి దానికి అన్నీ ఉన్నాయి. మిగతావి దాదాపు సరిపోతాయి:')
        : now.isNotEmpty
        ? tr('You have everything for {0} dishes like this:', 'ఇలాంటి {0} వంటలకు అన్నీ ఉన్నాయి:', [now.length])
        : tr('You don\'t have everything for these yet, but they come closest:', 'వీటికి అన్నీ లేవు, కానీ దాదాపు సరిపోతాయి:');
    return say(
      [text, if (app.pantry.isEmpty && has(ready)) _noStock].join('\n'),
      dishes: {for (final m in now.length > 1 ? now : [...now, ...good]) m.recipe}.take(4),
    );
  }

  /// "Biryani recipes": a word that is part of several dish names.
  bool Function(Recipe)? _wordInTitles() {
    for (final w in rest.split(' ')) {
      if (w.length < 4 || _common.contains(w) || _has(w, cookWords) || _has(w, ready) || _filters.any((f) => _has(w, f))) continue;
      final s = _stem(w);
      bool named(Recipe r) => (_titles[r.id] ?? _titlesOf(r)).any((t) => ' $t'.contains(' $s'));
      if (app.recipes.any(named)) return named;
    }
    return null;
  }

  static const _common = {
    'with', 'and', 'the', 'for', 'what', 'something', 'anything', 'some', 'good', 'nice', 'tasty', 'best', 'today', 'this', 'that', 'style', 'mixed', 'south', 'north', 'indian', //
  };
}
