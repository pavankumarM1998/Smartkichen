import 'dart:io';

import 'package:cookgenie/core/units.dart';
import 'package:cookgenie/data/festivals.dart';
import 'package:cookgenie/data/ingredients.dart';
import 'package:cookgenie/data/recipes.dart';
import 'package:cookgenie/data/regions.dart';
import 'package:cookgenie/logic/kitchen.dart';
import 'package:cookgenie/models.dart';
import 'package:flutter_test/flutter_test.dart';

const languages = ['en', 'te', 'hi', 'ta', 'kn'];

/// Letters each language may use. Anything else is a typing slip.
final script = {
  'en': RegExp(r'[^\x20-\x7Eé½¼¾]'),
  'te': RegExp(r'[^\x20-\x40\u0C00-\u0C7F\u200C½¼¾]'),
  'hi': RegExp(r'[^\x20-\x40\u0900-\u097F\u200C\u200D½¼¾]'),
  'ta': RegExp(r'[^\x20-\x40\u0B80-\u0BFF\u200C½¼¾]'),
  'kn': RegExp(r'[^\x20-\x40\u0C80-\u0CFF\u200C\u200D½¼¾]'),
};

void main() {
  final ids = {for (final r in builtInRecipes) r.id};

  test('the book has more than 550 dishes, each only once', () {
    expect(builtInRecipes.length, greaterThan(550));
    expect(ids.length, builtInRecipes.length);
  });

  test('every dish is complete in all five languages', () {
    final bad = <String>[];
    for (final r in builtInRecipes) {
      for (final l in languages) {
        final steps = r.stepsIn[l];
        if ((r.titles[l] ?? '').isEmpty || steps == null) {
          bad.add('${r.id}: no $l');
        } else if (steps.length != r.stepsIn['en']!.length) {
          bad.add('${r.id}: $l has ${steps.length} steps, en ${r.stepsIn['en']!.length}');
        } else {
          final signs = [for (final s in steps) s.sign.isNotEmpty], en = [for (final s in r.stepsIn['en']!) s.sign.isNotEmpty];
          if ('$signs' != '$en') bad.add('${r.id}: $l has its signs at other steps');
          if (r.tips(l).length != r.tips('en').length) bad.add('${r.id}: $l has ${r.tips(l).length} tips');
        }
      }
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
  });

  test('each language is written in its own script', () {
    final bad = <String>[];
    for (final r in builtInRecipes) {
      for (final l in languages) {
        for (final t in [r.titles[l] ?? '', ...?r.stepsIn[l]?.map((s) => s.full), ...r.tips(l)]) {
          final m = script[l]!.firstMatch(t.replaceAll('°C', ''));
          if (m != null) bad.add('${r.id} $l: "${m[0]}" U+${m[0]!.runes.first.toRadixString(16)} in ${t.substring(0, t.length.clamp(0, 40))}');
        }
      }
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
  });

  test('while cooking, each step lists what goes in', () {
    var named = 0, all = 0;
    final missed = <String>[];
    for (final r in builtInRecipes) {
      final uses = stepIngs(r, r.ings).expand((s) => s).map((u) => u.$1).toSet();
      for (final i in r.ings.where((i) => !i.optional)) {
        all++;
        uses.contains(i) ? named++ : missed.add('${r.id}: ${i.ingId}');
      }
    }
    printOnFailure(missed.join(', '));
    expect(named / all, greaterThan(.87), reason: '$named of $all');
    // Dishes with full instructions must name everything that goes in.
    final full = {for (final r in builtInRecipes) if (r.tips('en').isNotEmpty) r.id};
    expect(full.length, greaterThanOrEqualTo(6));
    expect(missed.where((m) => full.contains(m.split(':').first)), isEmpty);
    final idli = builtInRecipes.firstWhere((r) => r.id == 'idli');
    expect(stepIngs(idli, idli.ings).first.map((u) => u.$1.ingId), containsAll(['rice', 'urad']));
  });

  test('numbers are sensible', () {
    final bad = <String>[];
    for (final r in builtInRecipes) {
      final n = perServing(r);
      if (n.kcal < 15 || n.kcal > 1100) bad.add('${r.id}: ${n.kcal.round()} kcal');
      if (costPerServing(r) > 200) bad.add('${r.id}: ₹${costPerServing(r).round()}');
      if (r.ings.length < 2) bad.add('${r.id}: ${r.ings.length} ingredient');
      if (r.meals.isEmpty) bad.add('${r.id}: no meal');
      final timers = r.stepsIn['en']!.fold(0, (s, e) => s + (e.minutes ?? 0));
      if (timers > r.prep + r.cook + 35) bad.add('${r.id}: timers $timers, time ${r.prep + r.cook}');
      for (final i in r.ings) {
        if (i.unit == 'pc' && i.ing!.unit != 'pc' && i.ing!.gramsPerPiece == 0) bad.add('${r.id}: ${i.ingId} in pc');
        if (toGrams(i.qty, i.unit, i.ing!) <= 0) bad.add('${r.id}: ${i.ingId} weighs nothing');
      }
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
  });

  test('festivals and dish rules only name dishes that exist', () {
    expect(sideDishes.difference(ids), isEmpty);
    final src = File('lib/data/festivals.dart').readAsStringSync();
    final named = festivals.expand((f) => f.dishes).toSet();
    expect(named.difference(ids), isEmpty);
    expect(src, isNotEmpty);
  });

  test('every ingredient has a name in five languages', () {
    for (final i in ingredients.values) {
      for (final l in languages) {
        expect(i.name(l), isNotEmpty, reason: '${i.id} $l');
      }
    }
  });

  test('leftover dishes ask for something a cooked dish can become', () {
    // Plain rice is its own choice when leftovers are logged.
    final made = {'cooked_rice', for (final r in builtInRecipes) leftoverOf(r).ing};
    for (final r in builtInRecipes.where(needsLeftovers)) {
      final wants = r.ings.where((i) => !i.optional && (i.ingId == 'chapati' || (i.ing?.tags.contains('cooked') ?? false)));
      for (final w in wants) {
        expect(made, contains(w.ingId), reason: '${r.id} needs ${w.ingId}');
      }
    }
  });

  test('there is something for every meal and region', () {
    for (final m in Meal.values) {
      expect(builtInRecipes.where((r) => r.meals.contains(m)).length, greaterThan(15), reason: '$m');
    }
    final by = <String, int>{};
    for (final r in builtInRecipes) {
      by[r.cuisine] = (by[r.cuisine] ?? 0) + 1;
    }
    printOnFailure('$by');
    // Every dish belongs to a region that has its own page.
    expect(by.keys.toSet(), {for (final r in regions) r.id});
    for (final r in regions) {
      expect(by[r.id], greaterThanOrEqualTo(south.contains(r.id) ? 50 : 20), reason: r.id);
      expect(builtInRecipes.singleWhere((x) => x.id == r.dish).cuisine, r.id, reason: r.dish);
    }
  });
}
