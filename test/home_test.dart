import 'dart:convert';

import 'package:cookgenie/core/units.dart';
import 'package:cookgenie/data/ingredients.dart';
import 'package:cookgenie/data/recipes.dart';
import 'package:cookgenie/data/strings.dart';
import 'package:cookgenie/logic/calendar.dart';
import 'package:cookgenie/logic/kitchen.dart';
import 'package:cookgenie/logic/quick_add.dart';
import 'package:cookgenie/logic/voice_commands.dart';
import 'package:cookgenie/models.dart';
import 'package:cookgenie/services/device.dart';
import 'package:cookgenie/services/home_screen.dart';
import 'package:cookgenie/services/products.dart';
import 'package:cookgenie/state.dart';
import 'package:cookgenie/ui/common.dart';
import 'package:cookgenie/ui/cook_sheet_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

final now = DateTime.now();
final today = dayOf(now);

PantryItem have(String id, double qty, String unit, [int? days]) => PantryItem(
  ingId: id,
  name: ingredients[id]!.en,
  qty: qty,
  unit: unit,
  expiry: days == null ? null : addDays(today, days),
);

Recipe rec(String id) => builtInRecipes.firstWhere((r) => r.id == id);

Future<AppState> state([Map<String, Object> saved = const {}]) async {
  SharedPreferences.setMockInitialValues(saved);
  return AppState(await SharedPreferences.getInstance());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final c in ['flutter_tts', 'plugins.it_nomads.com/flutter_secure_storage']) {
      m.setMockMethodCallHandler(MethodChannel(c), (_) async => null);
    }
  });

  group('speaking to the app', () {
    List<(String?, double, String)> heard(String s) => [for (final p in parseQuickAdd(s)) (p.ingId, p.qty, p.unit)];
    const both = [('onion', 2.0, 'kg'), ('milk', 1.0, 'l')];

    test('a spoken list has no commas', () {
      expect(heard('2 kilos of onions 1 litre of milk'), both);
      expect(heard('two kilos onions and one litre milk'), both);
      expect(heard('రెండు కిలోల ఉల్లిపాయలు ఒక లీటర్ పాలు'), both);
      expect(heard('ఉల్లిపాయలు రెండు కిలోలు పాలు ఒక లీటర్'), both);
      expect(heard('दो किलो प्याज़ और एक लीटर दूध'), both);
      expect(heard('இரண்டு கிலோ வெங்காயம் ஒரு லிட்டர் பால்'), both);
      expect(heard('ಎರಡು ಕಿಲೋ ಈರುಳ್ಳಿ ಒಂದು ಲೀಟರ್ ಹಾಲು'), both);
      expect(heard('half kilo tomato 6 eggs'), [('tomato', .5, 'kg'), ('egg', 6.0, 'pc')]);
      expect(heard('two hundred grams paneer'), [('paneer', 200.0, 'g')]);
    });

    test('the examples on screen are understood in every language', () {
      for (final key in ['2 kg onions, milk 1L, 6 eggs', '“2 kilos of onions, 1 litre milk”', '1 cup rice, 2 onions, 1 tsp salt']) {
        final want = heard(key);
        final s = strings[key]!;
        for (final t in [s.$1, s.$2, s.$3]) {
          expect(heard(t), want, reason: t);
        }
      }
    });

    test('the words on screen are the words that work', () {
      const asked = [Say.next, Say.repeat, Say.timer, Say.ingredients];
      const key = 'Say “next”, “repeat”, “timer” or “ingredients”';
      final s = strings[key]!;
      for (final t in [key, s.$1, s.$2, s.$3, '“తర్వాత”, “మళ్ళీ”, “టైమర్” లేదా “కావలసినవి” అని చెప్పండి']) {
        final words = [for (final m in RegExp('“(.*?)”').allMatches(t)) m[1]!];
        expect(words.map(commandIn), asked, reason: t);
      }
    });

    test('every unit the app shows can be typed back', () {
      for (final l in ['en', 'te', 'hi', 'ta', 'kn']) {
        for (final u in ['g', 'kg', 'ml', 'l', 'tsp', 'tbsp', 'cup']) {
          final t = '${fmtQty(2, u, l)} ${ingredients['sugar']!.name(l)}';
          expect(heard(t), [('sugar', 2.0, u)], reason: t);
        }
      }
      expect(heard('प्याज 2 किलो'), heard('प्याज़ 2 किलो'));
      expect(commandIn('ख़त्म'), commandIn('खत्म'));
    });

    test('talk in the kitchen is not a command', () {
      expect(commandIn('ok next'), Say.next);
      expect(commandIn('the next time you go out bring some milk'), null);
      expect(commandIn('nextdoor'), null);
      // Still talking: "next week we go" must not turn the page half way.
      expect(commandIn('next', last: false), Say.next);
      expect(commandIn('call me next', last: false), null);
      expect(commandIn(''), null);
    });
  });

  group('barcodes', () {
    dynamic pack(String name, {String brand = '', String quantity = ''}) => {
      'product': {'product_name': name, 'brands': brand, 'quantity': quantity},
    };

    test('a plain food becomes the ingredient with its size', () {
      final p = productFrom(pack('Toor Dal', brand: 'Tata Sampann', quantity: '1 kg'))!;
      expect((p.ingId, p.qty, p.unit), ('toor', 1.0, 'kg'));
      expect(p.name, 'Tata Sampann Toor Dal');
      expect(productFrom(pack('Milk chocolate biscuits', quantity: '100 g'))!.ingId, null);
      expect(productFrom(pack('')), null);
      expect(productFrom('odd'), null);
    });

    test('pack sizes', () {
      expect(packSize('500 g'), (500.0, 'g'));
      expect(packSize('1L'), (1.0, 'l'));
      expect(packSize('2 x 250 g'), (500.0, 'g'));
      expect(packSize('6 pcs'), (6.0, 'pc'));
      expect(packSize('family pack'), null);
    });

    test('only the number is sent, and nothing about the person', () async {
      late http.Request sent;
      final p = await lookUpBarcode(
        '8901058000290',
        client: MockClient((r) async {
          sent = r;
          return http.Response(jsonEncode(pack('Basmati Rice', quantity: '5 kg')), 200);
        }),
      );
      expect(p!.ingId, 'rice');
      expect(sent.url.host, 'world.openfoodfacts.org');
      expect(sent.url.path, contains('8901058000290'));
      expect(sent.body, isEmpty);
      expect(sent.headers.toString(), isNot(contains('@')));
    });

    test('not listed is null, a broken service is an error', () async {
      expect(await lookUpBarcode('8901058000290', client: MockClient((_) async => http.Response('', 404))), null);
      expect(
        () => lookUpBarcode('8901058000290', client: MockClient((_) async => http.Response('', 503))),
        throwsA(isA<http.ClientException>()),
      );
      expect(await lookUpBarcode('hello', client: MockClient((_) async => throw 'must not be called')), null);
    });
  });

  group('each person', () {
    final ravi = Person(name: 'Ravi', avoid: const {'onion', 'garlic'});
    final amma = Person(name: 'Amma', health: HealthMode.diabetic);
    final chinni = Person(name: 'Chinni', child: true, allergies: const {'peanut'});

    test('a plan made earlier is put right when the rules change', () async {
      final app = await state();
      app.fillPlan(today, 7, {Meal.lunch, Meal.dinner});
      expect(app.misfits(today, 7), isEmpty);
      app.setMeal(addDays(today, 1), Meal.lunch, null);
      final before = app.plan;
      app.setProfile(app.profile.copyWith(fastOn: dateKey(today)));
      expect(app.misfits(today, 7), {today: {Meal.lunch, Meal.dinner}});
      final undo = app.changeMisfits(today, 7);
      expect(app.misfits(today, 7), isEmpty);
      expect(app.planFor(today).length, 2);
      expect(app.planFor(addDays(today, 1))[Meal.lunch], isNull, reason: 'an empty meal stays empty');
      for (var d = 1; d < 7; d++) {
        expect(app.plan[dateKey(addDays(today, d))], before[dateKey(addDays(today, d))]);
      }
      undo();
      expect(app.plan, before);
    });

    test('one pot has to suit everybody', () {
      final p = Profile(diet: Diet.everything, family: [Person(name: 'A', diet: Diet.vegetarian), ravi, chinni]);
      final ok = builtInRecipes.where((r) => suitable(r, p)).toList();
      expect(ok.length, greaterThan(15));
      for (final r in ok) {
        final used = usableIngs(r, p);
        expect(used.any((i) => {'onion', 'garlic', 'chicken', 'egg'}.contains(i.ingId)), false, reason: r.id);
        expect(r.ings.any((i) => i.ing!.tags.contains('peanut')), false, reason: r.id);
      }
      final plan = makePlan(start: now, days: 7, meals: {Meal.lunch, Meal.dinner}, recipes: builtInRecipes, pantry: const [], profile: p, seed: 1);
      for (final id in [for (final d in plan.values) ...d.values]) {
        expect(suitable(rec(id), p), true, reason: id);
      }
    });

    test('says what to change for whom', () {
      final p = Profile(family: [ravi, amma, chinni]);
      Fit fit(String dish, Person who) => fitFor(rec(dish), who, p).fit;
      expect(fit('chicken_curry', ravi), Fit.never);
      expect(fit('payasam', amma), Fit.notSweet);
      expect(fit('tomato_pappu', amma), Fit.smallPortion);
      expect(fit('pepper_chicken', chinni), Fit.mild);
      for (final f in Fit.values.where((f) => f != Fit.ok)) {
        for (final l in ['en', 'te', 'hi', 'ta', 'kn']) {
          expect(fitText(PersonFit(ravi, f, [rec('upma').ings.first]), l), isNotEmpty);
        }
      }
      expect(fitText(PersonFit(ravi, Fit.ok), 'en'), null);
    });

    test('looking for one person ignores the others', () async {
      final app = await state();
      app.setProfile(Profile(family: [ravi, amma]));
      expect(app.rankedFor(amma).length, greaterThan(app.ranked.length));
      app.dispose();
    });
  });

  group('festivals and fasting', () {
    test('fasting days change what is allowed on that day only', () {
      const p = Profile(fastDays: {'ekadashi'});
      final fast = DateTime(2027, 1, 19);
      expect(isEkadashi(fast), true);
      expect(p.on(fast).fasting, true);
      expect(p.on(addDays(fast, 1)).fasting, false);
      expect(suitable(rec('sabudana'), p.on(fast)), true);
      expect(suitable(rec('tomato_pappu'), p.on(fast)), false);
      expect(suitable(rec('tomato_pappu'), p.on(addDays(fast, 1))), true);
    });

    test('the plan keeps the fast', () {
      final p = Profile(fastDays: {'${now.weekday}'});
      final plan = makePlan(start: now, days: 7, meals: {Meal.breakfast, Meal.lunch, Meal.dinner}, recipes: builtInRecipes, pantry: const [], profile: p, seed: 2);
      final day = plan[dateKey(now)]!;
      expect(day.length, 3);
      for (final id in day.values) {
        expect(suitable(rec(id), p.copyWith(fasting: true)), true, reason: id);
      }
    });

    test('in Ramadan there is suhoor and iftar, with any food', () {
      const p = Profile(fastDays: {'ramadan'});
      final d = DateTime(2027, 2, 15);
      expect(mealsOn(d, Meal.values.toSet(), p), {Meal.breakfast, Meal.dinner});
      expect(p.on(d).fasting, false);
      expect(mealIn('en', Meal.dinner, ramadan: true), 'Iftar');
      expect(mealsOn(DateTime(2027, 5, 3), {Meal.lunch}, p), {Meal.lunch});
    });

    test('festivals come in order and can be hidden', () {
      final all = upcomingFestivals(DateTime(2027, 1, 1), const Profile());
      expect(all.length, greaterThan(10));
      expect(all.first.day, DateTime(2027, 1, 13));
      for (var i = 1; i < all.length; i++) {
        expect(all[i].day.isBefore(all[i - 1].day), false);
      }
      final none = upcomingFestivals(DateTime(2027, 1, 1), const Profile(hideFestivals: {'hindu', 'muslim', 'christian'}));
      expect(none, isEmpty);
      for (final u in all) {
        for (final l in festivalLangs) {
          expect(u.festival.name(l), isNotEmpty);
          expect(u.festival.note(l), isNotEmpty);
        }
      }
    });
  });

  group('tiffin', () {
    test('only on packing days, for as many boxes', () {
      const p = Profile(boxes: 2, boxDays: {1, 2, 3, 4, 5}, planMeals: {Meal.tiffin, Meal.dinner});
      final monday = DateTime(2027, 1, 4);
      expect(mealsOn(monday, p.planMeals, p), {Meal.tiffin, Meal.dinner});
      expect(mealsOn(addDays(monday, 6), p.planMeals, p), {Meal.dinner});
      expect(servingsFor(Meal.tiffin, p), 2);
      final plan = makePlan(start: monday, days: 7, meals: p.planMeals, recipes: builtInRecipes, pantry: const [], profile: p, seed: 4);
      final boxes = [for (final d in plan.values) ?d[Meal.tiffin]];
      expect(boxes.length, 5);
      expect(boxes.toSet().length, 5);
      for (final id in boxes) {
        expect(rec(id).meals, contains(Meal.tiffin));
      }
    });
  });

  group('running low', () {
    test('goes on the list once, and again only after it was refilled', () async {
      final app = await state();
      app.setKeep(const Keep('rice', 2, 'kg'));
      expect(app.shopping.single.ingId, 'rice');
      expect(app.shopping.single.low, true);
      // Taken off the list by hand: it must not come straight back.
      app.removeFromShopping(app.shopping.single);
      app.addToPantry(parseQuickAdd('1 kg sugar'));
      expect(app.shopping, isEmpty);
      app.addToPantry(parseQuickAdd('5 kg rice'));
      expect(app.shopping, isEmpty);
      app.removeFromPantry(app.pantry.firstWhere((p) => p.ingId == 'rice'));
      expect(app.shopping.single.ingId, 'rice');
      app.dispose();
    });

    test('rice eaten with a curry leaves the pantry too', () async {
      final app = await state();
      app.addToPantry(parseQuickAdd('5 kg rice, 1 kg toor dal'));
      double rice() => stock(app.pantry)['rice']!;
      app.finishCooking(rec('tomato_pappu'), 4, takeFromPantry: true, side: true, stars: 0);
      expect(rice(), closeTo(4700, 1));
      app.finishCooking(rec('tomato_pappu'), 4, takeFromPantry: true, stars: 0);
      expect(rice(), closeTo(4700, 1));
      app.dispose();
    });

    test('the side fits the region', () {
      expect(sideFor(rec('tomato_pappu'))!.ingId, 'rice');
      expect(sideFor(rec('dal_makhani'))!.ingId, 'atta');
      for (final id in ['pav_bhaji', 'kothu_chapati', 'corn_soup', 'upma', 'chapati']) {
        expect(sideFor(rec(id)), null, reason: id);
      }
    });
  });

  test('the dish that was typed comes first', () {
    List<String> find(String q) => [
      for (final r in byName(builtInRecipes, q, (r) => r).take(3)) r.id,
    ];
    expect(find('idli').first, 'idli');
    expect(find(' Poori ').first, 'poori');
    expect(find('ఇడ్లీ').first, 'idli');
    expect(byName([1, 2, 3], '', (_) => rec('idli')), [1, 2, 3]);
    expect(byName([3, 1, 2], 'zzz', (_) => rec('idli')), [3, 1, 2]);
  });

  group('money', () {
    test('swaps are cheaper, suitable and still filling', () {
      const p = Profile(diet: Diet.vegetarian, people: 4);
      final planned = {today: {Meal.dinner: rec('paneer_butter')}, addDays(today, 1): {Meal.lunch: rec('palak_paneer')}};
      final s = cheaperSwaps(planned, builtInRecipes, p);
      expect(s, isNotEmpty);
      for (final x in s) {
        expect(costPerServing(x.to), lessThan(costPerServing(x.from) * .65));
        expect(perServing(x.to).protein, greaterThanOrEqualTo(perServing(x.from).protein * .66));
        expect(suitable(x.to, p), true);
        expect(x.to.meals, contains(x.meal));
      }
      expect(s.map((x) => x.to.id).toSet().length, s.length);
    });

    test('a cheaper dish never fits the health goals worse', () {
      final p = Profile(diet: Diet.vegetarian, family: [Person(id: 'a', name: 'Amma', health: HealthMode.diabetic)]);
      final snacks = [for (final r in builtInRecipes) if (r.meals.contains(Meal.snack) && fitsHealth(r, HealthMode.diabetic)) r];
      expect(snacks, isNotEmpty);
      for (final r in snacks) {
        for (final x in cheaperSwaps({today: {Meal.snack: r}}, builtInRecipes, p)) {
          expect(fitsHealth(x.to, HealthMode.diabetic), true, reason: '${r.id} -> ${x.to.id}');
        }
      }
    });

    test('shopping counts as spending, at the price paid', () async {
      final app = await state();
      app.addParsedToShopping(parseQuickAdd('2 kg onions, 1 litre milk'));
      for (final i in [...app.shopping]) {
        app.updateShopping(i.copyWith(done: true));
      }
      app.putAwayShopping(paid: 150);
      expect(app.spentIn(now.year, now.month), 150);
      expect(app.pantry.length, 2);
      final undo = app.removeSpend(app.spends.single);
      expect(app.spentIn(now.year, now.month), 0);
      undo();
      expect(app.spentIn(now.year, now.month), 150);
      app.dispose();
    });

    test('a budget makes the plan cheaper', () {
      double week(double budget) {
        var t = 0.0;
        for (var seed = 0; seed < 5; seed++) {
          final plan = makePlan(start: now, days: 7, meals: {Meal.breakfast, Meal.lunch, Meal.dinner}, recipes: builtInRecipes, pantry: const [], profile: Profile(budget: budget, people: 4), seed: seed);
          t += [for (final d in plan.values) ...d.values].fold<double>(0, (a, id) => a + costPerServing(rec(id)));
        }
        return t;
      }

      expect(week(4000), lessThan(week(0) * .9));
    });
  });

  group('gas', () {
    test('learns from the cylinders before', () {
      final since = DateTime(2027, 1, 1);
      expect(gasEnds(Gas(since: since), 4), addDays(since, 42));
      expect(gasEnds(Gas(since: since, lasted: const [30, 34, 32]), 4), addDays(since, 32));
      expect(gasBookBy(Gas(since: since), 4), addDays(since, 35));
      expect(gasEnds(const Gas(), 4), null);
    });

    test('a new cylinder remembers how long the last one was', () async {
      final app = await state();
      app.newCylinder(addDays(today, -40));
      app.newCylinder(today);
      expect(app.gas.lasted, [40]);
      expect(app.gas.since, today);
      app.newCylinder(addDays(today, 1)); // a slip of the finger is not a cylinder
      expect(app.gas.lasted, [40]);
      app.dispose();
    });

    test('reminds a week before, and before a moving fast', () {
      final at = DateTime(2027, 1, 10, 12);
      final gas = Gas(since: DateTime(2026, 12, 20)); // ends 31 January for four
      final r = otherReminders(gas, const Profile(people: 4, fastDays: {'ekadashi'}), at);
      expect(r.map((e) => e.at), [DateTime(2027, 1, 24, 9), DateTime(2027, 1, 18, 18)]);
      final booked = otherReminders(Gas(since: gas.since, booked: true), const Profile(people: 4), at);
      expect(booked, isEmpty);
    });
  });

  group('leftovers and diary', () {
    test('a leftover keeps its name, spoils fast and brings ideas', () async {
      final app = await state();
      app.addLeftovers([app.leftover(rec('tomato_pappu'), 'dish', 2), app.leftover(null, 'roti', 6), app.leftover(null, 'rice', 2)]);
      expect(app.leftovers.length, 3);
      final dal = app.leftovers.first;
      expect((dal.ingId, dal.label('en')), ('cooked_dal', rec('tomato_pappu').en));
      expect(dal.daysLeft(), lessThanOrEqualTo(2));
      final ideas = leftoverIdeas(app.ranked, app.pantry).map((m) => m.recipe.id);
      expect(ideas, containsAll(['chapati_upma', 'dal_paratha', 'fried_rice']));
      app.dispose();
    });

    test('what was eaten adds up by day', () async {
      final app = await state();
      app.addEaten(Eaten(now, 'Idli', const Nutrition(200, 8, 40, 1)));
      app.addEaten(Eaten(now, 'Dal', const Nutrition(300, 12, 40, 9)));
      app.addEaten(Eaten(addDays(now, -1), 'Dosa', const Nutrition(400, 9, 60, 12)));
      final n = addUp(app.eatenOn(now).map((e) => e.n));
      expect((n.kcal, n.protein), (500, 20));
      app.removeEaten(app.diary.first)();
      expect(app.diary.length, 3);
      app.dispose();
    });
  });

  test('the message for the cook has dishes, amounts and notes', () async {
    final app = await state();
    app.setProfile(Profile(people: 4, boxes: 2, family: [Person(name: 'Amma', health: HealthMode.diabetic)]));
    app.setMeal(now, Meal.lunch, rec('tomato_pappu'));
    app.setMeal(now, Meal.tiffin, rec('lemon_rice'));
    final te = cookMessage(app, now, 'te', withSteps: true);
    expect(te, contains(rec('tomato_pappu').title('te')));
    expect(te, contains('Amma: '));
    expect(te, contains('2 మందికి'));
    expect(te, contains('1. '));
    expect(RegExp('[A-Za-z]{2,}').allMatches(te.replaceAll('Amma', '')), isEmpty, reason: te);
    app.dispose();
  });

  test('a fasting day has no dish twice', () {
    final sat = addDays(now, (6 - now.weekday) % 7);
    for (var seed = 0; seed < 30; seed++) {
      final p = Profile(diet: Diet.vegetarian, fastDays: const {'6'}, planMeals: Meal.values.toSet());
      final day = makePlan(
        start: sat,
        days: 1,
        meals: Meal.values.toSet(),
        recipes: builtInRecipes,
        pantry: const [],
        profile: p,
        seed: seed,
      )[dateKey(sat)]!;
      expect(day.keys, containsAll([Meal.breakfast, Meal.lunch, Meal.snack, Meal.dinner]));
      expect(day.values.toSet().length, day.length, reason: '$seed: $day');
      for (final id in day.values) {
        expect(suitable(rec(id), p.on(sat)), isTrue);
      }
    }
  });

  test('the widget has a week of texts', () async {
    final app = await state();
    app.addToPantry(parseQuickAdd('spinach 400 g'));
    app.setMeal(addDays(now, 1), Meal.dinner, rec('sambar'));
    final w = widgetText(app, now);
    expect(w['meals_${dateKey(now)}'], '');
    expect(w['meals_${dateKey(addDays(now, 1))}'], 'Dinner: ${rec('sambar').en}');
    // The explanation in brackets would take a second line of the widget.
    final long = builtInRecipes.firstWhere((r) => r.en.endsWith(')'));
    app.setMeal(addDays(now, 2), Meal.snack, long);
    expect(widgetText(app, now)['meals_${dateKey(addDays(now, 2))}'], 'Snack: ${long.en.split(' (').first}');
    expect(w.keys.where((k) => k.startsWith('meals_')).length, 7);
    app.dispose();
  });

  test('your own recipe takes part in matching and planning', () async {
    final app = await state();
    final mine = Recipe(
      id: newId(),
      titles: const {'en': 'Grandmother dal'},
      cuisine: 'Home',
      meals: const {Meal.lunch},
      level: 1,
      prep: 5,
      cook: 20,
      serves: 2,
      form: DishForm.curry,
      color: 0xFF888800,
      ings: const [RecipeIng('toor', 'Toor dal', 100, 'g')],
      stepsIn: const {'en': [RecipeStep('Cook it.', 20)]},
      mine: true,
    );
    app.saveOwn(mine);
    app.addToPantry(parseQuickAdd('1 kg toor dal'));
    expect(app.ranked.firstWhere((m) => m.recipe.id == mine.id).ready, true);
    final again = Recipe.fromJson(jsonDecode(jsonEncode(mine.toJson())));
    expect((again.mine, again.fromAi, again.title('te'), again.steps('ta').single.minutes), (true, false, 'Grandmother dal', 20));
    app.setMeal(now, Meal.lunch, mine);
    app.deleteRecipe(mine);
    expect(app.planFor(now), isEmpty);
    app.dispose();
  });

  test('data and backups from version 1.0 still open', () async {
    final old = {
      'app': 'cookgenie',
      'version': 1,
      'profile': {'name': '', 'lang': 'te', 'people': 4, 'diet': 'vegetarian', 'health': 'none', 'allergies': ['peanut'], 'avoid': [], 'spice': 1, 'fasting': true, 'reminders': true, 'onboarded': true, 'voice': true, 'reminderHour': 8, 'theme': 'dark', 'model': 'claude-opus-5-6'},
      'pantry': [
        {'id': 'a', 'ing': 'rice', 'name': 'Rice', 'qty': 5, 'unit': 'kg', 'added': '2026-12-20T10:00:00.000', 'expiry': null},
      ],
      'shopping': [
        {'id': 'b', 'ing': 'milk', 'name': 'Milk', 'qty': 1, 'unit': 'l', 'done': false},
      ],
      'plan': {
        '2027-01-02': {'lunch': 'sambar'},
      },
      'recipes': [
        {
          'id': 'ai1', 'en': 'Spinach rice', 'te': 'పాలకూర అన్నం', 'cuisine': 'Andhra', 'note': '', 'meals': ['lunch'], 'level': 1, 'prep': 5, 'cook': 15, 'serves': 2, 'form': 'rice', 'color': 4283398707, //
          'ings': [{'ing': 'rice', 'name': 'Rice', 'qty': 200, 'unit': 'g', 'opt': false}],
          'steps': [{'t': 'Cook.', 'm': 10}],
        },
      ],
      'favourites': ['ai1'],
      'log': [{'kind': 'cooked', 'at': '2026-12-25T10:00:00.000', 'label': 'sambar', 'rs': 0, 'g': 0, 'stars': 4}],
      'chat': [],
    };
    final app = await state();
    app.importBackup(jsonEncode(old));
    expect((app.profile.lang, app.profile.people, app.profile.theme), ('te', 4, 'dark'));
    expect(app.recipe('ai1')!.title('te'), 'పాలకూర అన్నం');
    expect(app.pantry.single.grams, 5000);
    expect(app.planFor(DateTime(2027, 1, 2))[Meal.lunch]!.id, 'sambar');
    app.dispose();
    // The same data already on the phone, opened by the new version.
    final updated = await state({for (final e in old.entries) if (e.key != 'app' && e.key != 'version') e.key: jsonEncode(e.value)});
    expect((updated.pantry.length, updated.myRecipes.length, updated.favourites.length), (1, 1, 1));
    updated.dispose();
  });
}
