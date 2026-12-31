import 'dart:math';

import '../data/ingredients.dart';

const buyUnits = ['g', 'kg', 'ml', 'l', 'pc'];

/// Everything is compared in grams (1 ml counts as 1 g, which is close enough
/// for a kitchen). An unknown ingredient counts as 100 g per piece.
double toGrams(double qty, String unit, Ing? ing) {
  final den = ing?.density ?? 1;
  return switch (unit) {
    'g' || 'ml' => qty,
    'kg' || 'l' => qty * 1000,
    'pc' => qty * (ing?.gramsPerPiece ?? 100),
    'tsp' => qty * 5 * den,
    'tbsp' => qty * 15 * den,
    'cup' => qty * 240 * den,
    _ => qty,
  };
}

double fromGrams(double grams, String unit, Ing? ing) {
  final one = toGrams(1, unit, ing);
  return one == 0 ? 0 : grams / one;
}

String _num(double v) {
  final whole = v.floor();
  final frac = switch (v - whole) { 0.25 => '¼', 0.5 => '½', 0.75 => '¾', _ => null };
  if (frac != null) return whole == 0 ? frac : '$whole$frac';
  return plainQty(v);
}

double _to(double v, int parts) => max(1, (v * parts).round()) / parts;

/// The nearest amount a kitchen can measure. Scaling a recipe from four people
/// to three gives 187.5 g, 2.4 cloves and 1.2 tbsp; nobody cooks like that.
double _kitchen(double v, String unit) => switch (unit) {
  'g' || 'ml' => v >= 20 ? _to(v / 5, 1) * 5 : _to(v, v >= 2 ? 1 : 2),
  'kg' || 'l' => _to(v, 20),
  'pc' => _to(v, v >= 3 ? 1 : v >= 1 ? 2 : 4),
  _ => _to(v, v >= 3 ? 2 : 4),
};

const _pinch = {'te': 'చిటికెడు', 'hi': 'चुटकी भर', 'ta': 'ஒரு சிட்டிகை', 'kn': 'ಒಂದು ಚಿಟಿಕೆ'};

const _unitNames = {
  'te': {'g': 'గ్రా', 'kg': 'కిలో', 'ml': 'మి.లీ', 'l': 'లీ', 'tsp': 'టీస్పూన్', 'tbsp': 'టేబుల్ స్పూన్', 'cup': 'కప్పు'},
  'hi': {'g': 'ग्राम', 'kg': 'किलो', 'ml': 'मिली', 'l': 'लीटर', 'tsp': 'छोटा चम्मच', 'tbsp': 'बड़ा चम्मच', 'cup': 'कप'},
  'ta': {'g': 'கிராம்', 'kg': 'கிலோ', 'ml': 'மில்லி', 'l': 'லிட்டர்', 'tsp': 'டீஸ்பூன்', 'tbsp': 'டேபிள்ஸ்பூன்', 'cup': 'கப்'},
  'kn': {'g': 'ಗ್ರಾಂ', 'kg': 'ಕೆಜಿ', 'ml': 'ಮಿಲಿ', 'l': 'ಲೀಟರ್', 'tsp': 'ಟೀಚಮಚ', 'tbsp': 'ಟೇಬಲ್ ಚಮಚ', 'cup': 'ಕಪ್'},
};

String fmtQty(double qty, String unit, String lang) {
  if (qty <= 0) return '0';
  if (unit == 'tsp' && qty < .19) return _pinch[lang] ?? 'a pinch';
  if (qty < 1 && (unit == 'kg' || unit == 'l')) (qty, unit) = (qty * 1000, unit == 'kg' ? 'g' : 'ml');
  qty = _kitchen(qty, unit);
  if (qty >= 1000 && (unit == 'g' || unit == 'ml')) {
    unit = unit == 'g' ? 'kg' : 'l';
    qty = _kitchen(qty / 1000, unit);
  }
  final u = unit == 'pc' ? '' : _unitNames[lang]?[unit] ?? (unit == 'l' ? 'L' : unit);
  return u.isEmpty ? _num(qty) : '${_num(qty)} $u';
}

/// Rupees with Indian digit grouping: ₹1,25,000.
String rupees(double v) {
  final s = '${v.round()}';
  if (s.length <= 3) return '₹$s';
  final head = s.substring(0, s.length - 3).replaceAllMapped(RegExp(r'\B(?=(\d\d)+$)'), (_) => ',');
  return '₹$head,${s.substring(s.length - 3)}';
}

/// The unit on its own, for pickers.
String unitName(String unit, String lang) => unit == 'pc'
    ? const {'te': 'ముక్కలు', 'hi': 'नग', 'ta': 'எண்ணிக்கை', 'kn': 'ತುಂಡು'}[lang] ?? 'pieces'
    : _unitNames[lang]?[unit] ?? (unit == 'l' ? 'L' : unit);

/// A number for a text box: 1.50 becomes 1.5.
String plainQty(double v) => v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
