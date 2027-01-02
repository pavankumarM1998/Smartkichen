import '../models.dart';
import 'book/andhra.dart';
import 'book/andhra_more.dart';
import 'book/bengal.dart';
import 'book/bihar.dart';
import 'book/classics.dart';
import 'book/classics_more.dart';
import 'book/everyday.dart';
import 'book/goa.dart';
import 'book/gujarat.dart';
import 'book/karnataka.dart';
import 'book/karnataka_more.dart';
import 'book/kashmir.dart';
import 'book/kerala.dart';
import 'book/madhya.dart';
import 'book/maharashtra.dart';
import 'book/north.dart';
import 'book/north_more.dart';
import 'book/northeast.dart';
import 'book/odisha.dart';
import 'book/rajasthan.dart';
import 'book/tamil.dart';
import 'book/tamil_more.dart';
import 'book/telangana.dart';
import 'ingredients.dart';

/// The recipe book is plain text, so a dish can be added without touching code:
///
///     # id | cuisine | meals | level prep cook serves | form | colour
///     = toor 150 g; tomato 3 pc; coriander 10 g ?
///     en: Title
///     12l|A step with a 12 minute timer, on a low flame (l, m or h).
///     + How to tell it went right.
///     A step without a timer or a flame.
///     * Good to know about the whole dish.
///     te: Title in Telugu
///     Steps, signs and tips in Telugu, the same number and order.
///
/// Meals: b breakfast, t tiffin (keeps well until noon), l lunch, s snack,
/// d dinner. A trailing ? marks an optional ingredient. Timers and flames are
/// written once, in English. A block with only "# id" adds languages to a dish that
/// was described earlier.
List<Recipe> parseBook(Iterable<String> books) {
  final all = <String, _Draft>{};
  _Draft? d;
  for (final book in books) {
    var lang = '';
    for (final raw in book.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      if (line.startsWith('# ')) {
        final p = line.substring(2).split('|').map((e) => e.trim()).toList();
        d = p.length == 1 ? all[p[0]] : all[p[0]] = _Draft(p);
        if (d == null) throw FormatException('Unknown recipe ${p[0]}');
      } else if (line.startsWith('= ')) {
        d!.ings = parseIngs(line.substring(2));
      } else if (_title.hasMatch(line)) {
        lang = line.substring(0, 2);
        d!.titles[lang] = line.substring(4).trim();
        d.steps[lang] = [];
        d.signs[lang] = {};
        d.tips[lang] = [];
      } else if (line.startsWith('+ ')) {
        d!.signs[lang]![d.steps[lang]!.length - 1] = line.substring(2);
      } else if (line.startsWith('* ')) {
        d!.tips[lang]!.add(line.substring(2));
      } else {
        d!.steps[lang]!.add(line);
      }
    }
  }
  return [for (final x in all.values) x.build()];
}

final _title = RegExp(r'^(en|te|hi|ta|kn): ');

class _Draft {
  final List<String> head;
  List<RecipeIng> ings = [];
  final titles = <String, String>{};
  final steps = <String, List<String>>{};
  final signs = <String, Map<int, String>>{};
  final tips = <String, List<String>>{};
  _Draft(this.head);

  Recipe build() {
    final n = head[3].split(' ').map(int.parse).toList();
    final timed = steps['en']!.map(RecipeStep.parse).toList();
    return Recipe(
      id: head[0],
      cuisine: head[1],
      meals: {for (final c in head[2].split('')) _mealCodes[c]!},
      level: n[0],
      prep: n[1],
      cook: n[2],
      serves: n[3],
      form: DishForm.values.byName(head[4]),
      color: 0xFF000000 | int.parse(head[5], radix: 16),
      ings: ings,
      titles: titles,
      stepsIn: {
        for (final e in steps.entries)
          e.key: [
            for (final (i, s) in e.value.indexed)
              RecipeStep(
                e.key == 'en' ? timed[i].text : s,
                timed.elementAtOrNull(i)?.minutes,
                timed.elementAtOrNull(i)?.heat,
                signs[e.key]![i] ?? '',
              ),
          ],
      },
      tipsIn: {
        for (final e in tips.entries)
          if (e.value.isNotEmpty) e.key: e.value,
      },
    );
  }
}

/// "toor 150 g; tomato 3 pc; coriander 10 g ?" — a trailing ? means optional.
List<RecipeIng> parseIngs(String s) => [
  for (final part in s.split(';'))
    if (part.trim().isNotEmpty) _ing(part.trim().split(RegExp(r'\s+'))),
];

RecipeIng _ing(List<String> p) {
  final ing = ingredients[p[0]];
  if (ing == null) throw FormatException('Unknown ingredient ${p[0]}');
  return RecipeIng(p[0], ing.en, double.parse(p[1]), p[2], optional: p.length > 3);
}

const _mealCodes = {
  'b': Meal.breakfast, 't': Meal.tiffin, 'l': Meal.lunch, 's': Meal.snack, 'd': Meal.dinner, //
};

final List<Recipe> builtInRecipes = parseBook(const [
  classics, classicsMore, andhra, andhraMore, telangana, tamil, tamilMore, karnataka, //
  karnatakaMore, kerala, north, northMore, rajasthan, gujarat, maharashtra, goa, //
  bengal, odisha, bihar, kashmir, madhya, northeast, everyday, //
]);
