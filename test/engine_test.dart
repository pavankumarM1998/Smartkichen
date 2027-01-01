import 'package:cookgenie/core/units.dart';
import 'package:cookgenie/data/ingredients.dart';
import 'package:cookgenie/data/recipes.dart';
import 'package:cookgenie/data/substitutes.dart';
import 'package:cookgenie/logic/kitchen.dart';
import 'package:cookgenie/logic/quick_add.dart';
import 'package:cookgenie/models.dart';
import 'package:cookgenie/services/device.dart';
import 'package:flutter_test/flutter_test.dart';

final now = DateTime.now();

PantryItem have(String id, double qty, String unit, [int? days]) => PantryItem(
  ingId: id,
  name: ingredients[id]!.en,
  qty: qty,
  unit: unit,
  expiry: days == null ? null : addDays(dayOf(now), days),
);

Recipe rec(String id) => builtInRecipes.firstWhere((r) => r.id == id);

void main() {
  test('ids are never the same', () {
    final ids = [for (var i = 0; i < 50000; i++) newId()];
    expect(ids.toSet(), hasLength(ids.length));
  });

  group('built-in data', () {
    test('substitutes point at real ingredients', () {
      for (final e in substitutes.entries) {
        expect(ingredients.containsKey(e.key), true, reason: e.key);
        for (final s in e.value) {
          expect(s.$3 == null || ingredients.containsKey(s.$3), true, reason: '${e.key} ${s.$3}');
        }
      }
    });

    test('no two ingredients share a name', () {
      final seen = <String, String>{};
      for (final i in ingredients.values) {
        for (final n in {i.en.toLowerCase(), for (final l in ['te', 'hi', 'ta', 'kn']) i.name(l)}) {
          expect(seen[n], null, reason: '$n: ${seen[n]} and ${i.id}');
          seen[n] = i.id;
        }
      }
    });
  });

  group('quick add', () {
    void check(String text, String? id, double qty, String unit) {
      final p = parseQuickAdd(text);
      expect(p.length, 1, reason: text);
      expect((p[0].ingId, p[0].qty, p[0].unit), (id, qty, unit), reason: text);
    }

    test('understands how people write lists', () {
      check('2 kg onions', 'onion', 2, 'kg');
      check('milk 1L', 'milk', 1, 'l');
      check('milk 2', 'milk', 2, 'l');
      check('half kg tomato', 'tomato', .5, 'kg');
      check('1/2 kg aloo', 'potato', .5, 'kg');
      check('1½ kg rice', 'rice', 1.5, 'kg');
      check('1.5kg toor dal', 'toor', 1.5, 'kg');
      check('rice 5', 'rice', 5, 'kg');
      check('6 eggs', 'egg', 6, 'pc');
      check('1 dozen bananas', 'banana', 12, 'pc');
      check('3 onions', 'onion', 3, 'pc');
      check('paneer 200', 'paneer', 200, 'g');
      check('2 bunches palak', 'spinach', 400, 'g');
      check('3 pcs cheese', 'cheese', 3, 'pc');
      check('red chilli powder 100g', 'chilli_powder', 100, 'g');
      check('ఉల్లిపాయలు 2 కిలోలు', 'onion', 2, 'kg');
      check('అర కిలో టమాటా', 'tomato', .5, 'kg');
      check('dragon fruit 2', null, 2, 'pc');
    });

    test('splits a whole list and skips empties', () {
      final p = parseQuickAdd('2 kg onions, milk 1L and 6 eggs\n\n, curd');
      expect(p.map((e) => e.ingId), ['onion', 'milk', 'egg', 'curd']);
    });

    test('similar names stay apart', () {
      // Another part of the plant is another food.
      for (final n in ['banana leaves', 'turmeric leaf', 'pumpkin flowers', 'pumpkin seeds', 'mango leaves', 'coconut water', 'fish sauce', 'rice noodles', 'potato chips', 'पसंद का फूल', 'corn flakes']) {
        expect(findIngredient(n), isNull, reason: n);
      }
      for (final (n, id) in [('spinach leaves', 'spinach'), ('fresh mint leaves', 'mint'), ('cabbage leaves', 'cabbage'), ('pomegranate seeds', 'pomegranate'), ('cardamom seeds', 'cardamom'), ('mango powder', 'amchur'), ('rice bran oil', 'oil'), ('fresh curry leaves', 'curry_leaf'), ('roasted cumin seeds', 'cumin'), ('black sesame seeds', 'sesame'), ('small cauliflower', 'cauliflower'), ('banana flower', 'banana_flower')]) {
        expect(findIngredient(n), id, reason: n);
      }
      expect(findIngredient('sweet potato'), 'sweet_potato');
      expect(findIngredient('coriander powder'), 'coriander_powder');
      expect(findIngredient('dry red chilli'), 'red_chilli');
      expect(findIngredient('raw mango'), 'raw_mango');
      expect(findIngredient('coconut'), 'coconut');
      expect(findIngredient('fresh cream'), 'cream');
      expect(findIngredient('rice flour'), 'rice_flour');
      expect(findIngredient('Basmati Rice'), 'rice');
      expect(findIngredient('black pepper'), 'pepper');
      // These decide allergy warnings.
      expect(findIngredient('peanut butter'), 'peanut');
      expect(findIngredient('almond milk'), 'almond');
      expect(findIngredient('soy milk'), 'tofu');
      expect(findIngredient('oat milk'), null);
      expect(findIngredient('coconut milk'), 'coconut_milk');
    });
  });

  group('diet and allergies', () {
    test('no unsuitable recipe is ever suggested', () {
      const bad = {
        Diet.vegetarian: ['meat', 'fish', 'shellfish', 'egg'],
        Diet.eggetarian: ['meat', 'fish', 'shellfish'],
        Diet.vegan: ['meat', 'fish', 'shellfish', 'egg', 'dairy', 'honey'],
        Diet.jain: ['meat', 'fish', 'shellfish', 'egg', 'root', 'honey'],
      };
      for (final e in bad.entries) {
        final p = Profile(diet: e.key);
        final ok = builtInRecipes.where((r) => suitable(r, p)).toList();
        expect(ok.length, greaterThan(5), reason: '${e.key}');
        for (final r in ok) {
          for (final i in usableIngs(r, p)) {
            expect(i.ing!.tags.intersection(e.value.toSet()), isEmpty, reason: '${e.key} ${r.id} ${i.name}');
          }
        }
      }
    });

    test('an allergy rules a recipe out even when the ingredient is optional', () {
      for (final a in allergens) {
        final p = Profile(allergies: {a});
        for (final r in builtInRecipes.where((r) => suitable(r, p))) {
          expect(r.ings.any((i) => i.ing!.tags.contains(a)), false, reason: '$a ${r.id}');
        }
      }
      expect(suitable(rec('upma'), const Profile(allergies: {'nuts'})), false);
    });

    test('unknown ingredients are checked by name', () {
      const p = Profile(allergies: {'nuts', 'gluten', 'egg'});
      for (final n in ['Walnuts', 'Pav buns', 'Mayonnaise']) {
        expect(allergicIng(RecipeIng(null, n, 1, 'pc'), p), true, reason: n);
      }
      expect(allergicIng(const RecipeIng(null, 'Zucchini', 1, 'pc'), p), false);
      expect(allergicIng(const RecipeIng('coconut', 'Coconut', 1, 'pc'), p), false);
    });

    test('fasting leaves only fasting food', () {
      const p = Profile(fasting: true);
      final ok = builtInRecipes.where((r) => suitable(r, p)).map((r) => r.id).toSet();
      expect(ok, containsAll(['sabudana', 'sweet_potato_chaat', 'fruit_bowl']));
      expect(ok, isNot(contains('upma')));
      expect(ok, isNot(contains('tomato_pappu')));
    });

    test('health modes each leave a real choice', () {
      for (final m in HealthMode.values) {
        final n = builtInRecipes.where((r) => fitsHealth(r, m)).length;
        expect(n, greaterThan(7), reason: '$m $n');
      }
    });
  });

  group('matching and pantry', () {
    const p = Profile(people: 4);

    test('counts what is missing, scaled to the household', () {
      final pantry = [have('toor', 1, 'kg'), have('tomato', 500, 'g')];
      final m = matchRecipe(rec('tomato_pappu'), pantry, p);
      expect(m.missing.map((i) => i.ingId), isNot(contains('toor')));
      expect(m.missing.map((i) => i.ingId), isNot(contains('tomato')));
      expect(m.missing.map((i) => i.ingId), contains('garlic'));
      expect(m.ready, false);
      // Ten people need far more tomato than that.
      final big = matchRecipe(rec('tomato_pappu'), pantry, const Profile(people: 10));
      expect(big.missing.map((i) => i.ingId), contains('tomato'));
    });

    test('expired food does not count', () {
      final m = matchRecipe(rec('curd_rice'), [have('curd', 1, 'kg', -1)], p);
      expect(m.missing.map((i) => i.ingId), contains('curd'));
    });

    test('food about to expire moves a dish up', () {
      final r = rec('palakura_pappu');
      final soon = matchRecipe(r, [have('spinach', 500, 'g', 1)], p);
      final later = matchRecipe(r, [have('spinach', 500, 'g', 9)], p);
      expect(soon.score, greaterThan(later.score));
      expect(soon.rescues.length, 1);
    });

    test('cooking uses the oldest packet first and logs the rescue', () {
      final old = have('milk', 200, 'ml', 1), fresh = have('milk', 1, 'l', 3);
      final d = deduct(rec('banana_shake'), 2, [fresh, old], p, now); // 350 ml
      expect(d.pantry.any((e) => e.id == old.id), false);
      expect(d.pantry.single.qty, closeTo(.85, .001));
      expect(d.rescued.single.grams, 200);
    });

    test('pieces and grams mix', () {
      final d = deduct(rec('omelette'), 2, [have('egg', 6, 'pc', 10)], p, now);
      expect(d.pantry.single.qty, closeTo(2, .001));
    });
  });

  group('shopping', () {
    const p = Profile(people: 4);
    test('buys only what is missing, in shop amounts', () {
      final list = shoppingFor([(rec('tomato_pappu'), 4)], [have('toor', 1, 'kg')], p, sides: false);
      final ids = list.map((s) => s.ingId).toList();
      expect(ids, isNot(contains('toor')));
      expect(ids, isNot(contains('salt')));
      final t = list.firstWhere((s) => s.ingId == 'tomato');
      expect((t.qty, t.unit), (400, 'g'));
    });

    test('same item twice becomes one line', () {
      final a = ShopItem(ingId: 'tomato', name: 'Tomato', qty: 500, unit: 'g');
      final b = ShopItem(ingId: 'tomato', name: 'Tomato', qty: 1, unit: 'kg');
      final m = mergeShopping([a], [b]);
      expect(m.single.qty, 1500);
      expect(mergeShopping([a.copyWith(done: true)], [b]).length, 2);
    });

    test('making the list twice does not double it', () {
      final need = shoppingFor([(rec('tomato_pappu'), 4)], const [], p, sides: false);
      final once = mergeShopping(const [], need, atLeast: true);
      final twice = mergeShopping(once, need, atLeast: true);
      expect([for (final s in twice) (s.ingId, s.qty)], [for (final s in once) (s.ingId, s.qty)]);
    });

    test('buys rice, not cooked rice, and uses leftovers first', () {
      final r = builtInRecipes.firstWhere((r) => r.ings.any((i) => i.ingId == 'cooked_rice'));
      final ids = shoppingFor([(r, 4)], const [], p).map((s) => s.ingId);
      expect(ids, contains('rice'));
      expect(ids, isNot(contains('cooked_rice')));
      expect(
        shoppingFor([(r, 4)], [have('cooked_rice', 1000, 'g', 1)], p).map((s) => s.ingId),
        isNot(contains('rice')),
      );
      expect(matchRecipe(r, [have('rice', 1, 'kg')], p).missing.any((i) => i.ingId == 'cooked_rice'), false);
      final after = deduct(r, 4, [have('rice', 1, 'kg')], p, now).pantry.single;
      expect(after.grams, lessThan(900));
      expect(after.grams, greaterThan(600));
    });

    test('the same food bought twice is one row, an older packet stays apart', () {
      PantryItem got(double q, String u, int day) => newPantryItem('onion', 'Onion', q, u, addDays(dayOf(now), day));
      final all = putAway([got(1, 'kg', -5), got(500, 'g', 0)], [got(2, 'kg', 0), got(3, 'pc', 0)]);
      expect([for (final p in all) (p.qty, p.unit)], [(1.0, 'kg'), (2.5, 'kg'), (3.0, 'pc')]);
    });

    test('oil left in the kadai is not eaten or used up', () {
      final poori = rec('poori');
      expect(perServing(poori).kcal, inInclusiveRange(350, 520));
      final oil = deduct(poori, 4, [have('oil', 1, 'l')], const Profile(), now).pantry.single;
      expect(oil.grams, inInclusiveRange(900, 950));
    });

    test('money uses Indian grouping', () {
      expect(rupees(999), '₹999');
      expect(rupees(1601.4), '₹1,601');
      expect(rupees(125000), '₹1,25,000');
      expect(rupees(12345678), '₹1,23,45,678');
    });

    test('amounts read naturally', () {
      expect(fmtQty(1500, 'g', 'en'), '1½ kg');
      expect(fmtQty(.5, 'kg', 'en'), '500 g');
      expect(fmtQty(187.5, 'g', 'en'), '190 g');
      expect(fmtQty(3, 'pc', 'en'), '3');
      expect(fmtQty(.75, 'tsp', 'en'), '¾ tsp');
      expect(fmtQty(1, 'l', 'te'), '1 లీ');
      expect(fmtQty(1, 'l', 'en'), '1 L');
      expect(fmtQty(0, 'g', 'en'), '0');
    });

    test('scaled amounts can be measured in a kitchen', () {
      expect(fmtQty(6.4, 'pc', 'en'), '6');
      expect(fmtQty(2.4, 'pc', 'en'), '2½');
      expect(fmtQty(.8, 'pc', 'en'), '¾');
      expect(fmtQty(.1, 'pc', 'en'), '¼');
      expect(fmtQty(1.2, 'tbsp', 'en'), '1¼ tbsp');
      expect(fmtQty(3.7, 'tbsp', 'en'), '3½ tbsp');
      expect(fmtQty(.1, 'tsp', 'en'), 'a pinch');
      expect(fmtQty(.1, 'tsp', 'te'), 'చిటికెడు');
      expect(fmtQty(1.234, 'kg', 'en'), '1¼ kg');
      expect(fmtQty(999, 'g', 'en'), '1 kg');
      // Every dish, for one to ten people: no stray decimals, and close to the recipe.
      final odd = RegExp(r'\d\.\d');
      for (final r in builtInRecipes) {
        for (final i in r.ings) {
          for (var n = 1; n <= 10; n++) {
            final q = i.qty * n / r.serves, s = fmtQty(q, i.unit, 'en');
            if (odd.hasMatch(s)) expect(s, matches(r'(g|L)$'), reason: '${r.id} ${i.ingId} $n');
            expect(s, isNot(startsWith('0')), reason: '${r.id} ${i.ingId} $n');
          }
        }
      }
    });
  });

  group('planner', () {
    test('fills a week without repeats and follows the diet', () {
      for (final p in const [
        Profile(),
        Profile(diet: Diet.vegetarian),
        Profile(diet: Diet.jain),
        Profile(diet: Diet.vegan, allergies: {'peanut'}),
      ]) {
        final plan = makePlan(
          start: now,
          days: 7,
          meals: {Meal.breakfast, Meal.lunch, Meal.dinner},
          recipes: builtInRecipes,
          pantry: const [],
          profile: p,
          seed: 7,
        );
        expect(plan.length, 7);
        final ids = [for (final d in plan.values) ...d.values];
        expect(ids.length, 21, reason: '${p.diet}');
        for (final id in ids) {
          expect(suitable(rec(id), p), true);
        }
        if (p.diet == Diet.everything) expect(ids.toSet().length, 21);
      }
    });

    test('puts food that is expiring at the start', () {
      final plan = makePlan(
        start: now,
        days: 7,
        meals: {Meal.lunch, Meal.dinner},
        recipes: builtInRecipes,
        pantry: [have('spinach', 1, 'kg', 1), have('toor', 1, 'kg', 100), have('paneer', 300, 'g', 2)],
        profile: const Profile(diet: Diet.vegetarian),
        seed: 3,
      );
      final early = [for (final d in plan.values.take(2)) ...d.values];
      expect(early.any((id) => id == 'palakura_pappu' || id == 'palak_paneer'), true, reason: '$early');
    });

    test('leftover dishes are planned only when there are leftovers', () {
      for (var seed = 0; seed < 25; seed++) {
        final plan = makePlan(
          start: now,
          days: 7,
          meals: {Meal.breakfast, Meal.snack},
          recipes: builtInRecipes,
          pantry: [have('atta', 5, 'kg', 60)],
          profile: const Profile(),
          seed: seed,
        );
        expect([for (final d in plan.values) ...d.values], isNot(contains('chapati_upma')));
      }
    });

    test('keeps meals already chosen', () {
      final key = dateKey(now);
      final plan = makePlan(
        start: now,
        days: 2,
        meals: {Meal.lunch, Meal.dinner},
        recipes: builtInRecipes,
        pantry: const [],
        profile: const Profile(),
        keep: {
          key: {Meal.lunch: 'rajma'},
        },
      );
      expect(plan[key]![Meal.lunch], 'rajma');
      expect(plan[key]!.length, 2);
    });
  });

  test('reminders fall on the right mornings', () {
    final at = DateTime(2027, 1, 10, 12);
    final milk = PantryItem(ingId: 'milk', name: 'Milk', qty: 1, unit: 'l', expiry: DateTime(2027, 1, 12));
    final r = planReminders([milk], const Profile(), at);
    final half = planReminders([milk], const Profile(reminderHour: 7, reminderMinute: 45), at);
    expect([half.first.at.hour, half.first.at.minute], [7, 45]);
    expect(Profile.fromJson(const Profile(reminderMinute: 45).toJson()).reminderMinute, 45);
    expect(r.map((e) => e.at), [DateTime(2027, 1, 11, 9), DateTime(2027, 1, 12, 9)]);
    expect(planReminders([milk], const Profile(lang: 'te'), at).first.body, contains('పాలు'));
  });
}
