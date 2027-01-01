import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _family = {'hi': 'AnekDevanagari', 'ta': 'AnekTamil', 'kn': 'AnekKannada'};
final _loaded = <String>{};

/// Phones have all letters from the start. A browser would have to download
/// them before the first picture, so the web version starts with Latin and
/// Telugu (see tool/web/pack.dart) and gets the letters of a language here.
Future<void> loadLetters(String lang) async {
  final family = _family[lang];
  if (!kIsWeb || family == null || !_loaded.add(family)) return;
  try {
    final font = FontLoader(family);
    for (final w in const [400, 600, 800]) {
      font.addFont(rootBundle.load('assets/fonts/$family-$w.ttf'));
    }
    await font.load();
  } catch (e) {
    _loaded.remove(family);
    debugPrint('Letters: $e');
  }
}

Future<void> loadAllLetters() async {
  for (final lang in _family.keys) {
    await loadLetters(lang);
  }
}
