import 'dart:convert';
import 'dart:io';

import 'package:cookgenie/core/l10n.dart';
import 'package:cookgenie/data/festivals.dart';
import 'package:cookgenie/data/recipes.dart';
import 'package:cookgenie/logic/kitchen.dart';
import 'package:cookgenie/main.dart';
import 'package:cookgenie/models.dart';
import 'package:cookgenie/services/photos.dart';
import 'package:cookgenie/state.dart';
import 'package:cookgenie/ui/barcode_screen.dart';
import 'package:cookgenie/ui/budget_screen.dart';
import 'package:cookgenie/ui/common.dart';
import 'package:cookgenie/ui/cook_screen.dart';
import 'package:cookgenie/ui/cook_sheet_screen.dart';
import 'package:cookgenie/ui/diary_screen.dart';
import 'package:cookgenie/ui/explore.dart';
import 'package:cookgenie/ui/family_screen.dart';
import 'package:cookgenie/ui/festivals_screen.dart';
import 'package:cookgenie/ui/frame.dart';
import 'package:cookgenie/ui/gas_screen.dart';
import 'package:cookgenie/ui/genie_screen.dart';
import 'package:cookgenie/ui/impact_screen.dart';
import 'package:cookgenie/ui/keeps_screen.dart';
import 'package:cookgenie/ui/mic.dart';
import 'package:cookgenie/ui/own_recipe_screen.dart';
import 'package:cookgenie/ui/pantry_screen.dart';
import 'package:cookgenie/ui/profile_tab.dart';
import 'package:cookgenie/ui/recipe_screen.dart';
import 'package:cookgenie/ui/settings_screen.dart';
import 'package:cookgenie/ui/sign_in.dart';
import 'package:cookgenie/ui/wheel.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

PantryItem item(String id, String name, double qty, String unit, int days) =>
    PantryItem(ingId: id, name: name, qty: qty, unit: unit, expiry: addDays(dayOf(DateTime.now()), days));

List<PantryItem> get pantry => [
  item('spinach', 'Spinach', 400, 'g', 1),
  item('toor', 'Toor dal', 1, 'kg', 200),
  item('onion', 'Onion', 1, 'kg', 20),
  item('tomato', 'Tomato', 1, 'kg', 3),
  item('green_chilli', 'Green chilli', 100, 'g', 8),
  item('garlic', 'Garlic', 100, 'g', 30),
  item('egg', 'Egg', 8, 'pc', 12),
  item('paneer', 'Paneer', 200, 'g', -1),
];

Future<AppState> start(
  WidgetTester t, {
  Profile profile = const Profile(onboarded: true, people: 4),
  List<PantryItem> pantry = const [],
  Size size = const Size(412, 915),
  double text = 1,
  Widget? screen,
}) async {
  SharedPreferences.setMockInitialValues({
    'profile': jsonEncode(profile.toJson()),
    'pantry': jsonEncode([for (final p in pantry) p.toJson()]),
  });
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  final app = AppState(await SharedPreferences.getInstance());
  await t.pumpWidget(CookGenie(app));
  await t.pump(const Duration(milliseconds: 400));
  if (screen != null) {
    t.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute(builder: (_) => screen));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
  }
  return app;
}

/// A household that uses everything, so that every card and line shows up.
Profile busy(String lang, {String theme = 'light'}) => Profile(
  onboarded: true,
  people: 4,
  lang: lang,
  theme: theme,
  budget: 9000,
  kcalGoal: 1900,
  proteinGoal: 60,
  boxes: 2,
  planMeals: Meal.values.toSet(),
  fastDays: const {'ekadashi', 'shivaratri', 'ramadan', '6'},
  family: [
    Person(name: 'Venkata Subrahmanyam', health: HealthMode.diabetic, allergies: const {'nuts', 'peanut'}),
    Person(name: 'Chinni', child: true, avoid: const {'onion', 'garlic', 'brinjal'}),
  ],
);

void fill(AppState app) {
  final now = DateTime.now();
  app.fillPlan(dayOf(now), 7, Meal.values.toSet());
  app.shopForPlan();
  app.setKeep(const Keep('rice', 5, 'kg'));
  app.setKeep(const Keep('oil', 1, 'l'));
  for (var m = 0; m < 6; m++) {
    app.addSpend(Spend(DateTime(now.year, now.month - m), 4200.0 + m * 1300, 'Vegetable market'));
  }
  for (var d = 0; d < 7; d++) {
    app.addEaten(Eaten(addDays(now, -d), 'Tomato pappu', Nutrition(1500.0 + d * 120, 40.0 + d * 5, 200, 50)));
  }
  app.newCylinder(addDays(dayOf(now), -82));
  app.newCylinder(addDays(dayOf(now), -40));
  app.addLeftovers([app.leftover(app.recipe('tomato_pappu'), 'dish', 2), app.leftover(null, 'rice', 2)]);
}

Future<void> tap(WidgetTester t, Finder f) async {
  // Lists build only what is near the screen, so go down until it is there.
  for (var i = 0; i < 30 && f.evaluate().isEmpty; i++) {
    final s = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).hitTestable();
    if (s.evaluate().isEmpty) break;
    await t.drag(s.first, const Offset(0, -250), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 100));
  }
  // To the middle: at the very top it would be under the green bar.
  await Scrollable.ensureVisible(t.element(f.first), alignment: .5);
  await t.pump(const Duration(milliseconds: 100));
  await t.tap(f.first);
  await t.pump();
  await t.pump(const Duration(milliseconds: 600));
}

/// By the bottom bar, or by the side menu of a wide window.
Future<void> openTab(WidgetTester t, int i) async {
  final side = find.descendant(of: find.byType(SideMenu), matching: find.byType(InkWell));
  await tap(t, (side.evaluate().isEmpty ? find.byType(NavigationDestination) : side).at(i));
}

/// Lets toasts and reminder timers run out so no timer outlives the test.
Future<void> finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 10));
}

void main() {
  setUpAll(() async {
    // The real font, so text takes the room it takes on a phone.
    for (final (family, file) in [
      ('Anek', 'AnekTelugu'), ('AnekDevanagari', 'AnekDevanagari'), ('AnekTamil', 'AnekTamil'), ('AnekKannada', 'AnekKannada'), //
    ]) {
      final font = FontLoader(family);
      for (final w in [400, 500, 600, 700, 800]) {
        final f = File('assets/fonts/$file-$w.ttf');
        if (f.existsSync()) font.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      }
      await font.load();
    }
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final c in ['flutter_tts', 'plugins.it_nomads.com/flutter_secure_storage']) {
      m.setMockMethodCallHandler(MethodChannel(c), (_) async => null);
    }
    // A phone where the microphone is not allowed.
    m.setMockMethodCallHandler(const MethodChannel('plugin.csdcorp.com/speech_to_text'), (_) async => false);
  });

  testWidgets('first run ends in a kitchen with the picked items', (t) async {
    final app = await start(t, profile: const Profile());
    await tap(t, find.text('Continue'));
    await tap(t, find.text('Vegetarian'));
    await tap(t, find.text('Continue'));
    expect(find.widgetWithText(FilterChip, 'Egg'), findsNothing);
    await tap(t, find.widgetWithText(FilterChip, 'Onion'));
    await tap(t, find.widgetWithText(FilterChip, 'Tomato'));
    await tap(t, find.text('Start with 2 items'));
    expect(app.profile.onboarded, true);
    expect(app.pantry.map((p) => p.ingId).toSet(), {'onion', 'tomato'});
    expect(find.byType(NavigationBar), findsOneWidget);
    await finish(t);
  });

  testWidgets('typing a list fills the pantry', (t) async {
    final app = await start(t);
    await tap(t, find.text('Add items'));
    // No microphone here: the sheet has to say so itself.
    await tap(t, find.byTooltip('Speak'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.descendant(of: find.byType(MicBar), matching: find.textContaining('Allow the microphone')), findsOneWidget);
    await t.enterText(find.byType(TextField), '2 kg onions, milk 1L, 6 eggs');
    await t.pump(const Duration(milliseconds: 300));
    await tap(t, find.text('Add 3'));
    expect([for (final p in app.pantry) (p.ingId, p.qty, p.unit)]..sort((a, b) => a.$1!.compareTo(b.$1!)), [
      ('egg', 6.0, 'pc'),
      ('milk', 1.0, 'l'),
      ('onion', 2.0, 'kg'),
    ]);
    await finish(t);
  });

  testWidgets('plan, shopping list, bought, pantry', (t) async {
    final app = await start(t, pantry: pantry);
    await tap(t, find.text('Plan'));
    await tap(t, find.text('Plan my week'));
    expect(app.plan.values.fold<int>(0, (a, d) => a + d.length), 21);
    await tap(t, find.text('Make shopping list'));
    final n = app.shopping.length;
    expect(n, greaterThan(5));
    await tap(t, find.text('Shop'));
    await tap(t, find.byType(Checkbox));
    expect(app.shopping.where((s) => s.done).length, 1);
    final bought = app.shopping.firstWhere((s) => s.done).ingId;
    await tap(t, find.text('Put 1 in the pantry'));
    expect(app.shopping.length, n - 1);
    expect(app.pantry.any((p) => p.ingId == bought), true);
    await finish(t);
  });

  testWidgets('items on the shopping list can be removed one by one or all at once, with undo', (t) async {
    final app = await start(t);
    for (final (id, name) in [('milk', 'Milk'), ('onion', 'Onion'), ('rice', 'Rice')]) {
      app.addToShopping([ShopItem(ingId: id, name: name, qty: 1, unit: 'kg')]);
    }
    await tap(t, find.byType(NavigationDestination).at(3));
    await tap(t, find.byTooltip('Remove Onion'));
    expect(app.shopping.map((s) => s.ingId), ['milk', 'rice']);
    await tap(t, find.text('Undo'));
    expect(app.shopping.length, 3);
    // The first message has to leave before the next one can be touched.
    await t.pump(const Duration(seconds: 7));
    await tap(t, find.text('Clear list'));
    expect(app.shopping, isEmpty);
    await tap(t, find.text('Undo'));
    expect(app.shopping.map((s) => s.ingId).toSet(), {'milk', 'onion', 'rice'});
    await finish(t);
  });

  testWidgets('no amounts of money while choosing and cooking', (t) async {
    await start(t, pantry: pantry);
    await tap(t, find.byType(NavigationDestination).at(1));
    for (var i = 0; i < 6; i++) {
      expect(find.textContaining('₹'), findsNothing);
      await t.drag(find.byType(CustomScrollView).hitTestable().first, const Offset(0, -500));
      await t.pump(const Duration(milliseconds: 300));
    }
    t.state<NavigatorState>(find.byType(Navigator).first)
        .push(MaterialPageRoute<void>(builder: (_) => RecipeScreen(builtInRecipes.firstWhere((r) => r.id == 'dosa'))));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    for (var i = 0; i < 6; i++) {
      expect(find.textContaining('₹'), findsNothing);
      await t.drag(find.byType(Scrollable).hitTestable().first, const Offset(0, -500), warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 300));
    }
    await finish(t);
  });

  testWidgets('the wheel stops at a dish that suits the kitchen', (t) async {
    await start(t, profile: const Profile(onboarded: true, people: 4, diet: Diet.vegetarian), pantry: pantry);
    expect(find.text('Cook this'), findsNothing);
    await t.tap(find.bySemanticsLabel('Spin the thali').first);
    await t.pump();
    await t.pump(const Duration(seconds: 5));
    await t.pump(const Duration(milliseconds: 600));
    final wheel = find.byType(GenieWheel);
    await tap(t, find.descendant(of: wheel, matching: find.text('Cook this')));
    final r = t.widget<RecipeScreen>(find.byType(RecipeScreen)).recipe;
    expect(r.ings.every((i) => i.optional || !(i.ing?.tags.contains('meat') ?? false)), true);
    await finish(t);
  });

  testWidgets('a region shows its own dishes, and pork only for those who want it', (t) async {
    final app = await start(t, screen: const TilesScreen());
    await tap(t, find.text('Karnataka'));
    final all = builtInRecipes.where((r) => r.cuisine == 'Karnataka').length;
    expect(find.text('${all - 1} dishes'), findsWidgets);
    expect(find.text('Some dishes are not shown because of your food rules.', skipOffstage: false).evaluate().length, lessThan(2));
    app.setProfile(app.profile.copyWith(avoid: const {}));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('$all dishes'), findsWidgets);
    // A dish to cook comes first, not a chutney or a drink.
    expect(sideDishes, isNot(contains(t.widget<RecipeRow>(find.byType(RecipeRow).first).match.recipe.id)));
    await tap(t, find.text('Breakfast'));
    for (final row in t.widgetList<RecipeRow>(find.byType(RecipeRow))) {
      expect(row.match.recipe.cuisine, 'Karnataka');
      expect(row.match.recipe.meals, contains(Meal.breakfast));
    }
    await finish(t);
  });

  testWidgets('cooking takes food out of the pantry and counts what was saved', (t) async {
    final app = await start(t, pantry: pantry);
    await tap(t, find.text('Cook'));
    await t.enterText(find.byType(TextField).first, 'palakura');
    await t.pump(const Duration(milliseconds: 400));
    await tap(t, find.text('Palakura pappu'));
    await tap(t, find.text('Start cooking'));
    final steps = app.recipe('palakura_pappu')!.steps('en').length;
    for (var i = 1; i < steps; i++) {
      await tap(t, find.text('Next'));
    }
    await tap(t, find.text('Finish'));
    expect(find.text('Well cooked!'), findsOneWidget);
    await tap(t, find.text('Done'));
    double grams(String id) => app.pantry.where((p) => p.ingId == id).fold(0, (a, p) => a + p.grams);
    expect(grams('toor'), lessThan(1000));
    expect(grams('spinach'), lessThan(400));
    expect(app.log.any((l) => l.kind == LogKind.used), true);
    await finish(t);
  });

  testWidgets('the plan shows a day at a time and each meal can be bought for, removed and put back', (t) async {
    final app = await start(t, pantry: pantry);
    final today = dayOf(DateTime.now()), next = addDays(today, 1);
    app.setMeal(today, Meal.lunch, app.recipe('sambar'));
    app.setMeal(next, Meal.dinner, app.recipe('payasam'));
    await tap(t, find.text('Plan'));
    Finder card(String title) => find.ancestor(of: find.text(title), matching: find.byType(DishCard));
    expect(card(app.recipe('sambar')!.title('en')), findsOneWidget);
    expect(card(app.recipe('payasam')!.title('en')), findsNothing);
    // Another day of the strip.
    await tap(t, find.bySemanticsLabel(RegExp('^.{3} ${next.day}, ')));
    final sweet = card(app.recipe('payasam')!.title('en'));
    expect(sweet, findsOneWidget);
    expect(app.shopping, isEmpty);
    await tap(t, find.descendant(of: sweet, matching: find.text('Add to shopping list')));
    expect(app.shopping.map((s) => s.ingId), contains('milk'));
    await tap(t, find.descendant(of: sweet, matching: find.byTooltip('Remove from plan')));
    expect(app.planFor(next)[Meal.dinner], isNull);
    expect(app.planFor(today)[Meal.lunch]?.id, 'sambar');
    // The message before this one has to leave first.
    await t.pump(const Duration(milliseconds: 600));
    await t.tap(find.text('Undo'));
    await t.pump();
    expect(app.planFor(next)[Meal.dinner]?.id, 'payasam');
    await tap(t, find.descendant(of: sweet, matching: find.text('Swap meal')));
    // Another dish from the list takes its place, and the plan is back in view.
    final other = t.widget<RecipeRow>(find.byType(RecipeRow).first).match.recipe.id;
    await tap(t, find.byType(RecipeRow));
    expect(app.planFor(next)[Meal.dinner]?.id, other);
    expect(find.byType(DishCard).hitTestable(), findsWidgets);
    await finish(t);
  });

  testWidgets('clear plan empties the week, keeps other days, and can be undone', (t) async {
    final app = await start(t, pantry: pantry);
    final today = dayOf(DateTime.now()), later = addDays(today, 20), past = addDays(today, -1);
    await tap(t, find.text('Plan'));
    expect(find.text('Clear plan'), findsNothing);
    app.setMeal(later, Meal.lunch, app.recipe('payasam'));
    app.setMeal(past, Meal.lunch, app.recipe('sambar'));
    app.fillPlan(today, 7, {Meal.lunch, Meal.dinner});
    await t.pump();
    final before = app.plannedRecipes(today, 7).length;
    expect(before, greaterThan(7));
    await tap(t, find.text('Clear plan'));
    expect(app.plannedRecipes(today, 7), isEmpty);
    expect(app.planFor(later)[Meal.lunch]?.id, 'payasam');
    expect(app.planFor(past)[Meal.lunch]?.id, 'sambar');
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Clear plan'), findsNothing);
    await t.tap(find.text('Undo'));
    await t.pump();
    expect(app.plannedRecipes(today, 7).length, before);
    await finish(t);
  });

  testWidgets('steps show the flame, the sign to look for and what goes in', (t) async {
    final r = builtInRecipes.firstWhere((r) => r.id == 'tomato_pappu');
    final app = await start(t, pantry: pantry, screen: CookScreen(recipe: r, servings: r.serves * 2));
    expect(find.text('Toor dal: 400 g'), findsOneWidget);
    expect(find.text('Medium flame'), findsNothing);
    await tap(t, find.text('Next'));
    await tap(t, find.text('Next'));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Medium flame'), findsOneWidget);
    expect(find.text(r.steps('en')[2].sign), findsOneWidget);
    // The dal went in at the first step, so it is not listed twice.
    expect(find.text('Toor dal: 400 g'), findsNothing);

    t.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute(builder: (_) => RecipeScreen(r)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.scrollUntilVisible(find.text('Good to know'), 300, scrollable: find.byType(Scrollable).hitTestable().first);
    expect(find.text(r.tips('en').first), findsOneWidget);
    // A copy in the person's own words keeps the signs.
    expect(Recipe.fromJson(r.toJson()).steps('en')[2].text, contains(r.steps('en')[2].sign));
    app.voice.stop();
    await finish(t);
  });

  testWidgets('a backup restores everything and a bad one changes nothing', (t) async {
    final app = await start(t, pantry: pantry);
    app.fillPlan(dayOf(DateTime.now()), 7, {Meal.lunch});
    app.shopForPlan();
    app.setProfile(app.profile.copyWith(people: 6));
    final text = app.exportBackup();
    SharedPreferences.setMockInitialValues({});
    final other = AppState(await SharedPreferences.getInstance());
    expect(() => other.importBackup('{"app":"cookgenie","profile":{}}'), throwsFormatException);
    expect(() => other.importBackup('hello'), throwsFormatException);
    expect(other.pantry, isEmpty);
    other.importBackup(text);
    expect(other.exportBackup(), text);
    expect(text.contains('ai_key'), false);
    other.dispose();
    await finish(t);
  });

  testWidgets('a person, a leftover and an own recipe through the screens', (t) async {
    final app = await start(t, pantry: pantry, screen: const PersonScreen());
    await t.enterText(find.byType(TextField).first, 'Amma');
    await t.pump();
    await tap(t, find.text('Save'));
    expect(app.profile.family.single.name, 'Amma');

    t.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute(builder: (_) => const OwnRecipeScreen()));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), 'Mango dal');
    await t.ensureVisible(find.widgetWithText(TextField, '1 cup rice, 2 onions, 1 tsp salt').first);
    await t.enterText(find.widgetWithText(TextField, '1 cup rice, 2 onions, 1 tsp salt').first, '100 g toor dal, 1 raw mango');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Add Toor dal'), findsOneWidget);
    // Going back asks first, and staying keeps what was written.
    await t.binding.handlePopRoute();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Leave without saving?'), findsOneWidget);
    await tap(t, find.text('Stay'));
    // Saving takes the typed ingredients along, without "Add" being pressed.
    await t.enterText(find.byType(TextField).last, 'Cook the dal with the mango until soft.');
    await t.pump();
    await tap(t, find.text('Save recipe'));
    expect(app.myRecipes.single.en, 'Mango dal');
    expect(app.myRecipes.single.ings.map((i) => i.ingId), ['toor', 'raw_mango']);
    await finish(t);
  });

  testWidgets('a dish with its own photo is a normal card in every list', (t) async {
    final app = await start(t, pantry: pantry);
    photoCache['p.jpg'] = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
    );
    addTearDown(photoCache.clear);
    final base = builtInRecipes.firstWhere((r) => r.id == 'tomato_pappu').toJson();
    for (final (id, name) in [('own1', 'Zebra dal'), ('own2', 'Zebra soup')]) {
      app.saveOwn(Recipe.fromJson({...base, 'id': id, 'titles': {'en': name}, 'mine': true, 'photo': 'p.jpg'}));
    }
    await tap(t, find.text('Cook').last);
    await t.enterText(find.byType(TextField).first, 'zebra');
    await t.pump(const Duration(milliseconds: 400));
    // The first one is large, the next ones are rows.
    final cards = find.byType(RecipeRow);
    expect(cards, findsNWidgets(2));
    for (final (card, most) in [(cards.first, 460), (cards.last, 180)]) {
      expect(find.descendant(of: card, matching: find.byType(Image)), findsOneWidget);
      expect(t.getSize(card).height, lessThan(most));
      expect(t.getSize(find.descendant(of: card, matching: find.byType(Image))).height, greaterThan(90));
    }
    await finish(t);
  });

  testWidgets('opening the keyboard keeps the place on the page', (t) async {
    await start(t, pantry: pantry, screen: const SettingsScreen());
    // Like a phone with three buttons at the bottom.
    t.view.padding = t.view.viewPadding = const FakeViewPadding(bottom: 48);
    await t.pump();
    final page = find.descendant(of: find.byType(SettingsScreen), matching: find.byType(Scrollable)).first;
    await t.drag(page, const Offset(0, -400));
    await t.pump(const Duration(milliseconds: 500));
    double at() => t.state<ScrollableState>(page).position.pixels;
    final before = at();
    expect(before, greaterThan(100));
    t.view.viewInsets = const FakeViewPadding(bottom: 300);
    t.view.padding = FakeViewPadding.zero;
    await t.pump(const Duration(milliseconds: 100));
    expect(at(), before);
    t.view.viewInsets = FakeViewPadding.zero;
    t.view.padding = const FakeViewPadding(bottom: 48);
    await t.pump(const Duration(milliseconds: 100));
    expect(at(), before);
    await finish(t);
  });

  testWidgets('search says which dish the food rules leave out', (t) async {
    final p = Profile(onboarded: true, people: 4, family: [Person(name: 'Amma', avoid: const {'onion'})]);
    await start(t, pantry: pantry, profile: p);
    await tap(t, find.text('Cook').last);
    await t.enterText(find.byType(TextField).first, 'rajma masala');
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('No dishes match'), findsNothing);
    expect(find.text('Left out by your food rules'), findsOneWidget);
    expect(find.text('Onion'), findsOneWidget);
    await tap(t, find.text('Rajma masala'));
    expect(find.textContaining('does not fit your allergies or diet'), findsOneWidget);
    await finish(t);
  });

  testWidgets('voice commands move through the steps', (t) async {
    final r = builtInRecipes.firstWhere((r) => r.id == 'tomato_pappu');
    await start(t, pantry: pantry, screen: CookScreen(recipe: r, servings: 4));
    expect(find.text(r.steps('en')[0].text), findsOneWidget);
    await tap(t, find.text('Next'));
    expect(find.text(r.steps('en')[1].text), findsOneWidget);
    await finish(t);
  });

  for (final theme in ['light', 'dark']) {
    testWidgets('everything in the top bars can be read: $theme', (t) async {
      final p = busy('en', theme: theme);
      final app = await start(t, profile: p, pantry: pantry);
      fill(app);
      final r = builtInRecipes.firstWhere((r) => r.id == 'palakura_pappu');
      final nav = t.state<NavigatorState>(find.byType(Navigator).first);
      for (final screen in <Widget>[
        CookScreen(recipe: r, servings: 4),
        const BudgetScreen(),
        const OwnRecipeScreen(),
        OwnRecipeScreen(from: r),
        const CookSheetScreen(),
        PersonScreen(person: p.family.first),
        const SettingsScreen(),
        const PantryScreen(),
      ]) {
        nav.push(MaterialPageRoute(builder: (_) => screen));
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
        final bar = find.descendant(of: find.byWidget(screen), matching: find.byType(AppBar));
        final back = t.widget<Material>(find.descendant(of: bar, matching: find.byType(Material)).first).color!;
        // Icons are text too.
        final texts = t.widgetList<RichText>(find.descendant(of: bar, matching: find.byType(RichText)));
        expect(texts.length, greaterThan(1), reason: '$screen');
        for (final x in texts) {
          final a = Color.alphaBlend(x.text.style!.color!, back).computeLuminance() + .05;
          final b = back.computeLuminance() + .05;
          expect(a > b ? a / b : b / a, greaterThan(3), reason: '$screen: "${x.text.toPlainText()}"');
        }
        nav.pop();
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
      }
      await finish(t);
    });
  }

  // Any overflow or build error fails these.
  // LANGS picks some languages, so the suite can run in parts side by side.
  const only = String.fromEnvironment('LANGS');
  for (final lang in only.isEmpty ? languages.keys : only.split(',')) {
    for (final (name, size, text) in [
      ('small phone, large text', const Size(340, 640), 1.4),
      ('phone', const Size(412, 915), 1.0),
      ('tablet', const Size(1000, 760), 1.0),
      ('computer', const Size(1440, 900), 1.0),
    ]) {
      final p = busy(lang, theme: name == 'phone' ? 'dark' : 'light');
      Future<void> scrollThrough(WidgetTester t) async {
        for (var i = 0; i < 8; i++) {
          final s = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
          if (s.evaluate().isEmpty) return;
          await t.drag(s.hitTestable().first, const Offset(0, -500), warnIfMissed: false);
          await t.pump(const Duration(milliseconds: 300));
        }
      }

      testWidgets('tabs fit: $lang, $name', (t) async {
        final app = await start(t, profile: p, pantry: pantry, size: size, text: text);
        fill(app);
        await t.pump();
        for (var i = 0; i < 5; i++) {
          await openTab(t, i);
          await scrollThrough(t);
        }
        await finish(t);
      });

      testWidgets('first run fits: $lang, $name', (t) async {
        await start(
          t,
          profile: Profile(lang: lang),
          size: size,
          text: text,
        );
        for (var i = 0; i < 2; i++) {
          await scrollThrough(t);
          await tap(t, find.text(trIn(lang, 'Continue', 'కొనసాగించు')));
        }
        await scrollThrough(t);
        await finish(t);
      });

      final r = builtInRecipes.firstWhere((r) => r.id == 'palakura_pappu');
      for (final (what, screen) in <(String, Widget)>[
        ('pantry', const PantryScreen()),
        ('add items', const Scaffold(body: AddItemsSheet())),
        ('item', Scaffold(body: ItemSheet(pantry.first))),
        ('recipe', RecipeScreen(r)),
        ('longest recipe', RecipeScreen(builtInRecipes.firstWhere((r) => r.id == 'bisi_bele_bath'))),
        ('cook', CookScreen(recipe: r, servings: 4)),
        ('settings', const SettingsScreen()),
        ('impact', const ImpactScreen()),
        ('genie', const GenieScreen()),
        ('budget', const BudgetScreen()),
        ('diary', const DiaryScreen()),
        ('gas', const GasScreen()),
        ('festivals', const FestivalsScreen()),
        ('cook sheet', const CookSheetScreen()),
        ('barcode', const BarcodeScreen()),
        ('product', const Scaffold(body: ProductSheet(product: Product('toor', 'Tata Sampann Unpolished Toor Dal', 1, 'kg')))),
        ('own recipe', OwnRecipeScreen(from: r)),
        ('family', const FamilyScreen()),
        ('person', PersonScreen(person: p.family.first)),
        ('always at home', const KeepsScreen()),
        ('regions', const TilesScreen()),
        ('festival tiles', const TilesScreen(festival: true)),
        ('region', const RegionScreen('Kerala')),
        ('festival', FestivalScreen(festivals.firstWhere((f) => f.id == 'onam'))),
        ('sign in', const SignInScreen()),
        ('new account', const SignInScreen(fresh: true)),
        ('household', const HouseholdScreen()),
        ('saved dishes', const MyDishesScreen(own: false)),
        ('own dishes', const MyDishesScreen(own: true)),
      ]) {
        testWidgets('$what fits: $lang, $name', (t) async {
          final app = await start(t, profile: p, pantry: pantry, size: size, text: text, screen: screen);
          fill(app);
          await t.pump(const Duration(milliseconds: 300));
          await scrollThrough(t);
          await finish(t);
        });
      }

      testWidgets('finishing a dish fits: $lang, $name', (t) async {
        await start(t, profile: p, pantry: pantry, size: size, text: text, screen: CookScreen(recipe: r, servings: 4));
        for (var i = 1; i < r.steps(lang).length; i++) {
          await tap(t, find.text(trIn(lang, 'Next', 'తర్వాత')));
        }
        await tap(t, find.text(trIn(lang, 'Finish', 'పూర్తయింది')));
        await tap(t, find.text(trIn(lang, 'Some is left over', 'కొంచెం మిగిలింది')));
        await scrollThrough(t);
        await finish(t);
      });
    }
  }
}
