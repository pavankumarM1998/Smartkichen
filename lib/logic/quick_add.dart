import '../data/ingredients.dart';

class Parsed {
  final String? ingId;
  final String name, unit;
  final double qty;
  const Parsed(this.ingId, this.name, this.qty, this.unit);
  Ing? get ing => ingId == null ? null : ingredients[ingId];
}

final Map<String, String> _names = () {
  final m = <String, String>{};
  for (final i in ingredients.values) {
    for (final a in [i.id.replaceAll('_', ' '), ...i.allNames]) {
      m.putIfAbsent(_norm(a), () => i.id);
    }
  }
  return m;
}();

/// Hindi is written with and without the dot below (प्याज़, प्याज), and the
/// dotted letters exist in two encodings. Without the dot they are all equal.
String withoutDots(String s) => s.replaceAllMapped(
  RegExp('[\u0958-\u095F\u093C]'),
  (m) => const {
    '\u0958': 'क', '\u0959': 'ख', '\u095A': 'ग', '\u095B': 'ज', '\u095C': 'ड', '\u095D': 'ढ', '\u095E': 'फ', '\u095F': 'य', //
  }[m[0]] ?? '',
);

/// Small letters, no signs, single spaces: for comparing what people type.
String plainText(String s) => _norm(s);

String _norm(String s) => withoutDots(s)
    .toLowerCase()
    .replaceAll(RegExp(r'\(.*?\)'), ' ')
    .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}\s\u200c]', unicode: true), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Finds the catalogue ingredient for a name in English, Telugu or romanised
/// Telugu/Hindi. Returns null rather than guessing wildly.
String? findIngredient(String text) {
  final n = _norm(text);
  if (n.isEmpty) return null;
  final exact = _names[n] ?? (n.endsWith('s') ? _names[n.substring(0, n.length - 1)] : null);
  if (exact != null) return exact;
  // "Oat milk" is not milk and "butter beans" are not butter.
  if (_different.any(n.contains)) return null;
  // Longest known name that appears as whole words: "fresh red tomatoes".
  String? best;
  var found = '', len = 0;
  final padded = ' $n ';
  for (final e in _names.entries) {
    if (e.key.length > len && e.key.length > 2 && padded.contains(' ${e.key} ')) {
      best = e.value;
      found = e.key;
      len = e.key.length;
    }
  }
  // A banana leaf is not a banana, and fish sauce is not fish.
  final known = found.split(' ');
  for (final w in n.split(' ')) {
    if (known.contains(w)) continue;
    if (_leaf.contains(w) ? !_leafy.contains(best) : _otherPart.contains(w) && !_seedy.contains(best)) return null;
  }
  return best;
}

const _leaf = {'leaf', 'leaves', 'ఆకు', 'ఆకులు', 'पत्ता', 'पत्ते', 'पत्तियां', 'இலை', 'இலைகள்', 'ಎಲೆ', 'ಎಲೆಗಳು'};
const _otherPart = {
  'flower', 'flowers', 'blossom', 'blossoms', 'stem', 'stems', 'seed', 'seeds', 'shell', 'chips', 'noodles', 'paper', //
  'starch', 'wine', 'sauce', 'ketchup', 'water', 'పువ్వు', 'పూలు', 'గింజలు', 'फूल', 'बीज', 'பூ', 'விதை', 'ಹೂವು', 'ಬೀಜ',
};

/// Here the leaves, or the seeds, are what people buy.
const _leafy = {
  'spinach', 'cabbage', 'coriander', 'mint', 'methi', 'gongura', 'curry_leaf', 'bay_leaf', 'kasuri_methi', 'tea', //
  'taro_leaf', 'amaranth', 'mustard_greens', 'dill', 'lettuce', 'spring_onion',
};
const _seedy = {'cardamom', 'black_cardamom', 'pomegranate', 'cumin', 'mustard', 'fennel', 'sesame', 'nigella', 'ajwain', 'poppy'};

const _different = [
  'corn flakes',
  'oat milk',
  'rice milk',
  'almond milk',
  'cashew milk',
  'almond butter',
  'cashew butter',
  'cashew cream',
  'coconut cream',
  'cocoa butter',
  'egg noodle',
  'rice vermicelli',
  'cream of tartar',
  'butter bean',
  'butter fruit',
  'water chestnut',
  'egg free',
  'eggless',
];

List<Ing> searchIngredients(String q) {
  final n = _norm(q);
  if (n.isEmpty) return const [];
  final hits = <String, int>{};
  for (final e in _names.entries) {
    final rank = e.key == n
        ? 0
        : e.key.startsWith(n)
        ? 1
        : e.key.contains(' $n')
        ? 2
        : e.key.contains(n)
        ? 3
        : 9;
    if (rank < 9 && rank < (hits[e.value] ?? 9)) hits[e.value] = rank;
  }
  final ids = hits.keys.toList()..sort((a, b) => hits[a]!.compareTo(hits[b]!));
  return [for (final id in ids) ingredients[id]!];
}

const _unitWords = {
  'kg': ['kg', 'kgs', 'kilo', 'kilos', 'kilogram', 'kilograms', //
    'కిలో', 'కిలోలు', 'కిలోల', 'కేజీ', 'కేజీలు', 'किलो', 'किलोग्राम', 'केजी', 'கிலோ', 'கிலோகிராம்', 'கேஜி', //
    'ಕೆಜಿ', 'ಕಿಲೋ', 'ಕಿಲೊ', 'ಕೇಜಿ'],
  'g': ['g', 'gm', 'gms', 'gram', 'grams', 'గ్రాములు', 'గ్రాముల', 'గ్రా', 'గ్రాము', 'ग्राम', 'கிராம்', 'ಗ್ರಾಂ', 'ಗ್ರಾಮ್'],
  'l': ['l', 'lt', 'ltr', 'litre', 'litres', 'liter', 'liters', 'లీటర్', 'లీటరు', 'లీటర్లు', 'లీటర్ల', 'లీ', //
    'लीटर', 'லிட்டர்', 'ಲೀಟರ್'],
  'ml': ['ml', 'millilitre', 'millilitres', 'మిల్లీలీటర్', 'మిల్లీలీటర్లు', 'మిలీ', 'मिलीलीटर', 'मिली', 'மில்லி', 'ಮಿಲಿ'],
  'tsp': ['tsp', 'teaspoon', 'teaspoons', 'టీస్పూన్', 'స్పూన్', 'చెంచా', 'चम्मच', 'டீஸ்பூன்', 'ஸ்பூன்', 'ಟೀಚಮಚ', 'ಚಮಚ'],
  'tbsp': ['tbsp', 'tablespoon', 'tablespoons'],
  'cup': ['cup', 'cups', 'కప్పు', 'కప్పులు', 'కప్పుల', 'कप', 'கப்', 'ಕಪ್'],
  'pc': ['pc', 'pcs', 'piece', 'pieces', 'nos', 'packet', 'packets', 'pack', 'ప్యాకెట్', 'पैकेट', 'பாக்கெட்', 'ಪ್ಯಾಕೆಟ್', //
    'ముక్కలు', 'नग', 'எண்ணிக்கை', 'ತುಂಡು'],
  'dozen': ['dozen', 'dozens', 'డజను', 'డజన్', 'दर्जन', 'டஜன்', 'ಡಜನ್'],
  'bunch': ['bunch', 'bunches', 'కట్ట', 'కట్టలు', 'गड्डी', 'गुच्छा', 'கட்டு', 'ಕಟ್ಟು'],
};
final _units = {
  for (final e in _unitWords.entries)
    for (final w in e.value) withoutDots(w): e.key,
};

final _numberWords = {
  .25: ['quarter', '¼', 'పావు', 'पाव भर', 'கால்', 'ಕಾಲು'],
  .5: ['half', '½', 'అర', 'అర్ధ', 'आधा', 'आधी', 'आधे', 'அரை', 'ಅರ್ಧ'],
  .75: ['¾', 'ముప్పావు', 'पौन', 'पौना', 'முக்கால்', 'ಮುಕ್ಕಾಲು'],
  1.0: ['one', 'a', 'an', 'ఒక', 'ఒకటి', 'एक', 'ஒரு', 'ஒன்று', 'ಒಂದು'],
  1.5: ['ఒకటిన్నర', 'డెడ్', 'डेढ़', 'डेढ', 'ஒன்றரை', 'ಒಂದೂವರೆ'],
  2.0: ['two', 'రెండు', 'दो', 'இரண்டு', 'ரெண்டு', 'ಎರಡು'],
  2.5: ['రెండున్నర', 'ढाई', 'இரண்டரை', 'ಎರಡೂವರೆ'],
  3.0: ['three', 'మూడు', 'तीन', 'மூன்று', 'மூணு', 'ಮೂರು'],
  4.0: ['four', 'నాలుగు', 'चार', 'நான்கு', 'நாலு', 'ನಾಲ್ಕು'],
  5.0: ['five', 'ఐదు', 'అయిదు', 'पांच', 'पाँच', 'ஐந்து', 'அஞ்சு', 'ಐದು'],
  6.0: ['six', 'ఆరు', 'छह', 'छः', 'छे', 'ஆறு', 'ಆರು'],
  7.0: ['seven', 'ఏడు', 'सात', 'ஏழு', 'ಏಳು'],
  8.0: ['eight', 'ఎనిమిది', 'आठ', 'எட்டு', 'ಎಂಟು'],
  9.0: ['nine', 'తొమ్మిది', 'नौ', 'ஒன்பது', 'ಒಂಬತ್ತು'],
  10.0: ['ten', 'పది', 'दस', 'பத்து', 'ಹತ್ತು'],
  12.0: ['twelve', 'పన్నెండు', 'बारह', 'பன்னிரண்டு', 'ಹನ್ನೆರಡು'],
  20.0: ['twenty', 'ఇరవై', 'बीस', 'இருபது', 'ಇಪ್ಪತ್ತು'],
  50.0: ['fifty', 'యాభై', 'पचास', 'ஐம்பது', 'ಐವತ್ತು'],
  100.0: ['hundred', 'వంద', 'सौ', 'நூறு', 'ನೂರು'],
  200.0: ['two hundred', 'రెండువందలు', 'இருநூறு', 'ಇನ್ನೂರು'],
  250.0: ['రెండువందలయాభై', 'ಇನ್ನೂರೈವತ್ತು'],
  500.0: ['ఐదువందలు', 'ஐநூறு', 'ಐನೂರು'],
};
final _numbers = {
  for (final e in _numberWords.entries)
    for (final w in e.value) withoutDots(w): e.key,
};

/// Words between things in a spoken list, and small words that carry nothing.
final _between = RegExp(
  r'[,;\n]|\band\b(?!\s+a\s+(half|quarter))|&|(?<=\s)(మరియు|ఇంకా|और|तथा|மற்றும்|ಮತ್ತು)(?=\s)',
);
const _filler = {'of', 'the', 'some', 'please', 'and', 'की', 'का', 'के'};

/// Turns "2 kg onions, milk 1L, half kg tomato, 6 eggs" into items. Speech has
/// no commas, so "2 kilos onions 1 litre milk" is taken apart as well.
List<Parsed> parseQuickAdd(String input) => [
  for (final part in input.split(_between))
    for (final one in _apart(_clean(part))) ?_parseOne(one),
];

/// Spoons that are two words. The first group is a tablespoon.
final _spoons = RegExp(
  r'(table\s?spoons?|టేబుల్\s?స్పూన్(?:లు|ల)?|बड(?:ा|े)\s+चम्मच|டேபிள்\s?ஸ்பூன்|ಟೇಬಲ್\s?(?:ಚಮಚ|ಸ್ಪೂನ್))'
  r'|(?:tea\s?spoons?|టీ\s?స్పూన్(?:లు|ల)?|छोट(?:ा|े)\s+चम्मच|டீ\s?ஸ்பூன்|ಟೀ\s?(?:ಚಮಚ|ಸ್ಪೂನ್))',
);

/// "1.5kg" → "1.5 kg", "1½" → "1 ½", "1/2" → "0.5"
String _clean(String raw) => withoutDots(raw)
    .trim()
    .toLowerCase()
    .replaceAllMapped(_spoons, (m) => m[1] == null ? ' tsp ' : ' tbsp ')
    .replaceAllMapped(RegExp(r'(\d+)\s*/\s*(\d+)'), (m) {
      final d = int.parse(m[2]!);
      return d == 0 ? m[1]! : '${int.parse(m[1]!) / d}';
    })
    .replaceAllMapped(RegExp('[½¼¾]'), (m) => ' ${m[0]} ')
    .replaceAllMapped(RegExp(r'(\d+(?:\.\d+)?)(?=[^\d.\s])'), (m) => '${m[1]} ');

double? _number(String w) => double.tryParse(w) ?? _numbers[w];
String? _unit(String w) => _units[w.replaceAll('.', '')];

/// Finds where one thing ends and the next begins. People either say the
/// amount first ("2 kilos onions 1 litre milk") or the name first ("ఉల్లిపాయలు
/// రెండు కిలోలు పాలు ఒక లీటర్"), and keep to it within one breath.
List<String> _apart(String s) {
  final words = s.split(RegExp(r'\s+')).where((w) => w.isNotEmpty && !_filler.contains(w)).toList();
  if (words.length < 2) return [words.join(' ')];
  bool amount(String w) => _number(w) != null || _unit(w) != null;
  if (!words.any(amount)) return _knownNames(words);
  final amountFirst = amount(words.first);
  final out = <List<String>>[[]];
  var named = false, counted = false;
  for (final w in words) {
    final a = amount(w);
    if (amountFirst ? a && named : !a && counted) {
      out.add([]);
      named = counted = false;
    }
    a ? counted = true : named = true;
    out.last.add(w);
  }
  // "2 kg onion tomato": the words after the first known name are new things.
  return [
    for (final o in out)
      if (o.any(amount) && o.where((w) => !amount(w)).length > 1 && amountFirst)
        ...() {
          final names = _knownNames([...o.where((w) => !amount(w))]);
          final head = o.where(amount).join(' ');
          return names.length < 2 ? [o.join(' ')] : ['$head ${names.first}', ...names.skip(1)];
        }()
      else
        o.join(' '),
  ];
}

/// Splits a run of words into known ingredient names, or leaves it whole when
/// any word is unknown ("fresh red tomatoes").
List<String> _knownNames(List<String> words) {
  final whole = words.join(' ');
  String? id(String t) => _names[_norm(t)] ?? (t.endsWith('s') ? _names[_norm(t.substring(0, t.length - 1))] : null);
  if (id(whole) != null) return [whole];
  final out = <String>[];
  for (var i = 0; i < words.length;) {
    var n = 0;
    for (var k = 1; k <= 3 && i + k <= words.length; k++) {
      if (id(words.sublist(i, i + k).join(' ')) != null) n = k;
    }
    if (n == 0) return [whole];
    out.add(words.sublist(i, i + n).join(' '));
    i += n;
  }
  return out;
}

Parsed? _parseOne(String s) {
  if (s.isEmpty) return null;
  double? qty;
  String? unit;
  final words = <String>[];
  for (final w in s.split(RegExp(r'\s+'))) {
    if (w.isEmpty || _filler.contains(w)) continue;
    final n = _number(w), u = _unit(w);
    if (n != null) {
      // "1 ½" and "one and a half" add up, "two hundred" multiplies, and in
      // "half kg" the half stands alone.
      qty = qty == null
          ? n
          : n == 100 && qty < 10
          ? qty * 100
          : n < 1
          ? qty + n
          : (qty == 1 || (qty >= 100 && n < 100))
          ? (qty >= 100 ? qty + n : n)
          : qty;
    } else if (u != null && unit == null) {
      unit = u;
    } else {
      words.add(w);
    }
  }
  final name = words.join(' ').trim();
  if (name.isEmpty) return null;
  final id = findIngredient(name);
  final ing = id == null ? null : ingredients[id];

  if (unit == 'dozen') {
    qty = (qty ?? 1) * 12;
    unit = 'pc';
  } else if (unit == 'bunch') {
    if (ing == null) {
      unit = 'pc';
    } else {
      qty = (qty ?? 1) * ing.gramsPerPiece;
      unit = 'g';
    }
  }
  final said = unit != null;
  // Loose vegetables with a bare number ("3 onions") are pieces.
  unit ??= qty != null ? (qty >= 20 && ing != null && ing.unit != 'pc' ? ing.unit : 'pc') : ing?.unit ?? 'pc';
  if (!said && unit == 'pc' && qty != null && ing != null && ing.id != 'cheese') {
    // "rice 2" or "milk 1" can only mean kilos and litres.
    const loose = {FoodCat.grain, FoodCat.pulse, FoodCat.dairy};
    const flesh = {'chicken', 'mutton', 'fish', 'prawns'};
    if (ing.unit == 'ml') {
      unit = 'l';
    } else if (ing.unit == 'g' && (loose.contains(ing.cat) || flesh.contains(ing.id))) {
      unit = 'kg';
    }
  }
  qty ??= switch (unit) {
    'g' || 'ml' => ing == null ? 250.0 : _usual(ing),
    _ => 1.0,
  };
  if (qty <= 0) return null;
  final label = words.join(' ');
  return Parsed(id, ing?.en ?? label[0].toUpperCase() + label.substring(1), qty, unit);
}

double _usual(Ing i) => switch (i.cat) {
  FoodCat.veg => i.shelfDays <= 5 && i.price >= 100 || i.id == 'curry_leaf' ? 100.0 : 500.0,
  FoodCat.grain || FoodCat.pulse => 1000,
  FoodCat.spice => i.unit == 'ml' ? 1000 : 100,
  FoodCat.dairy => i.unit == 'ml' ? 500 : 200,
  FoodCat.fruit => 500,
  FoodCat.other => 250,
};

double usualQty(Ing i) => i.unit == 'pc' ? (i.id == 'egg' || i.id == 'banana' ? 6 : 1) : _usual(i);
