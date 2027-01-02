import 'dart:io';

import 'package:cookgenie/core/l10n.dart';
import 'package:cookgenie/data/recipes.dart';
import 'package:cookgenie/data/strings.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every English text that sits next to its Telugu in the source.
Map<String, String> textsInSource() {
  const one = r"""(?:'(?:[^'\\]|\\.)*'|"(?:[^"\\]|\\.)*")""";
  final pair = RegExp('($one(?:\\s+$one)*)\\s*[,:]\\s*($one)');
  final telugu = RegExp('[\u0C00-\u0C7F]');
  final found = <String, String>{};
  for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
    final path = f.path.replaceAll('\\', '/');
    if (!path.endsWith('.dart') || path.contains('/data/') && !path.endsWith('substitutes.dart')) continue;
    if (path.endsWith('quick_add.dart') || path.endsWith('voice_commands.dart') || path.endsWith('units.dart')) continue;
    final src = f.readAsLinesSync().where((l) => !l.trimLeft().startsWith('//')).join('\n');
    for (final m in pair.allMatches(src)) {
      if (!telugu.hasMatch(m[2]!) || telugu.hasMatch(m[1]!)) continue;
      final text = RegExp(one)
          .allMatches(m[1]!)
          .map((s) => s[0]!.substring(1, s[0]!.length - 1))
          .join()
          .replaceAll(r"\'", "'")
          .replaceAll(r'\n', '\n');
      if (text != 'te' && text != 'en') found[text] = path;
    }
  }
  return found;
}

void main() {
  test('one of something in English', () {
    String days(Object n) => trIn('en', 'About {0} days left', 'x', [n]);
    expect(days(1), 'About 1 day left');
    expect([days(0), days(2), days(21), days('1½')], [
      'About 0 days left',
      'About 2 days left',
      'About 21 days left',
      'About 1½ days left',
    ]);
    expect(trIn('en', '{0} for {1} people', 'x', ['₹1', 1]), '₹1 for 1 person');
    expect(trIn('te', 'About {0} days left', '{0} days', [1]), '1 days');
  });

  test('every text on screen has Hindi, Tamil and Kannada', () {
    final texts = textsInSource();
    expect(texts.length, greaterThan(500));
    final missing = [for (final e in texts.entries) if (!strings.containsKey(e.key)) '${e.value}: ${e.key}'];
    expect(missing, isEmpty, reason: missing.join('\n'));
    for (final c in builtInRecipes.map((r) => r.cuisine).toSet()) {
      expect(strings, contains(c));
    }
  });

  test('values keep their place and scripts do not mix', () {
    final slot = RegExp(r'\{\d\}');
    List<String> slots(String s) => slot.allMatches(s).map((m) => m[0]!).toList()..sort();
    final blocks = {
      'hi': RegExp('[\u0C00-\u0D7F\u0B80-\u0BFF]'),
      'ta': RegExp('[\u0900-\u0963\u0C00-\u0D7F]'),
      'kn': RegExp('[\u0900-\u0963\u0B80-\u0BFF\u0C00-\u0C7F]'),
    };
    for (final e in strings.entries) {
      for (final (lang, text) in [('hi', e.value.$1), ('ta', e.value.$2), ('kn', e.value.$3)]) {
        expect(text.trim(), isNotEmpty, reason: '${e.key} $lang');
        expect(slots(text), slots(e.key), reason: '${e.key} $lang');
        expect(blocks[lang]!.hasMatch(text), isFalse, reason: '${e.key} $lang: $text');
      }
    }
  });

  test('trIn puts values into the right sentence', () {
    expect(trIn('en', '{0} min', '{0} నిమిషాలు', [5]), '5 min');
    expect(trIn('te', '{0} min', '{0} నిమిషాలు', [5]), '5 నిమిషాలు');
    expect(trIn('ta', '{0} min', '{0} నిమిషాలు', [5]), '5 நிமிடம்');
    expect(trIn('hi', '{0} left of {1}. About {2} a day until the month ends.', '', ['₹10', '₹20', '₹1']), contains('₹20 में से ₹10'));
  });
}
