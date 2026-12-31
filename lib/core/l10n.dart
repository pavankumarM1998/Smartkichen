import '../data/strings.dart';

/// The app's languages, each named in its own script.
const languages = {'en': 'English', 'te': 'తెలుగు', 'hi': 'हिन्दी', 'ta': 'தமிழ்', 'kn': 'ಕನ್ನಡ'};

/// English and Telugu are written where they are used; the other languages are
/// looked up in [strings] by the English text. "{0}" is replaced by the first
/// of [args], so every language can put values where its grammar wants them.
String trIn(String lang, String en, String te, [List<Object?> args = const []]) {
  final s = switch (lang) {
    'en' => en,
    'te' => te,
    'hi' => strings[en]?.$1 ?? en,
    'ta' => strings[en]?.$2 ?? en,
    'kn' => strings[en]?.$3 ?? en,
    _ => en,
  };
  if (args.isEmpty) return s;
  final out = s.replaceAllMapped(RegExp(r'\{(\d)\}'), (m) => '${args[int.parse(m[1]!)]}');
  return lang == 'en' ? out.replaceAllMapped(_one, (m) => '1 ${_single[m[1]]}') : out;
}

/// "1 days" and the like, but not the end of "21 days" or "₹1".
final _one = RegExp('(?<![0-9.,₹])1 (${_single.keys.join('|')})\\b');
const _single = {
  'days': 'day',
  'dishes': 'dish',
  'items': 'item',
  'meals': 'meal',
  'minutes': 'minute',
  'people': 'person',
  'plates': 'plate',
};
