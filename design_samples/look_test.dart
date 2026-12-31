// Pictures of the app's real pages, for checking the look:
//   flutter test design_samples/look_test.dart --dart-define=LANG=en --dart-define=THEME=light
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cookgenie/main.dart';
import 'package:cookgenie/models.dart';
import 'package:cookgenie/state.dart';
import 'package:cookgenie/ui/credits_screen.dart';
import 'package:cookgenie/ui/recipe_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const lang = String.fromEnvironment('LANG', defaultValue: 'en');
const theme = String.fromEnvironment('THEME', defaultValue: 'light');
final shot = GlobalKey();

Future<void> save(WidgetTester t, String name) async {
  // Photos are read from disk, which only moves on outside the fake clock.
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await t.pump(const Duration(milliseconds: 250));
  }
  await t.runAsync(() async {
    final b = shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 1.5);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    File('design_samples/out/${name}_${lang}_$theme.png').writeAsBytesSync(d!.buffer.asUint8List());
  });
}

Future<AppState> start(WidgetTester t, {required bool full, bool onboarded = true}) async {
  await t.runAsync(() async {
    final m = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final f in m) {
      final l = FontLoader(f['family'] as String);
      for (final a in f['fonts'] as List) {
        l.addFont(rootBundle.load(a['asset'] as String));
      }
      await l.load();
    }
  });
  final now = dayOf(DateTime.now());
  PantryItem item(String id, String name, double q, String u, int d) =>
      PantryItem(ingId: id, name: name, qty: q, unit: u, expiry: addDays(now, d));
  SharedPreferences.setMockInitialValues({
    'profile': jsonEncode(Profile(onboarded: onboarded, people: 4, lang: lang, theme: theme, planMeals: const {Meal.breakfast, Meal.lunch, Meal.dinner}).toJson()),
    'pantry': jsonEncode([
      if (full)
        for (final p in [
          item('spinach', 'Spinach', 400, 'g', 1), item('toor', 'Toor dal', 1, 'kg', 200), item('onion', 'Onion', 1, 'kg', 20),
          item('tomato', 'Tomato', 1, 'kg', 3), item('green_chilli', 'Green chilli', 100, 'g', 8), item('garlic', 'Garlic', 100, 'g', 30),
          item('egg', 'Egg', 8, 'pc', 12), item('paneer', 'Paneer', 200, 'g', 2), item('rice', 'Rice', 5, 'kg', 200), //
        ])
          p.toJson(),
    ]),
  });
  t.view.physicalSize = const Size(412, 915);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 32, bottom: 20);
  final app = AppState(await SharedPreferences.getInstance());
  await t.pumpWidget(RepaintBoundary(key: shot, child: CookGenie(app)));
  await t.pump(const Duration(milliseconds: 500));
  return app;
}

void main() {
  testWidgets('pages', (t) async {
    final app = await start(t, full: true);
    app.fillPlan(dayOf(DateTime.now()), 7, {Meal.breakfast, Meal.lunch, Meal.dinner});
    await save(t, 'kitchen');
    await t.drag(find.byType(CustomScrollView).hitTestable().first, const Offset(0, -760));
    await save(t, 'kitchen2');
    for (final (i, n) in ['cook', 'plan', 'shop', 'genie'].indexed) {
      await t.tap(find.byType(NavigationDestination).at(i + 1));
      await save(t, n);
      if (n == 'plan') {
        await t.drag(find.byType(CustomScrollView).hitTestable().first, const Offset(0, -700));
        await save(t, 'plan2');
      }
    }
    t.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute(builder: (_) => RecipeScreen(app.recipe('idli')!)));
    await save(t, 'recipe');
    t.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute(builder: (_) => const CreditsScreen()));
    await save(t, 'credits');
  });
  testWidgets('empty pages', (t) async {
    await start(t, full: false);
    for (final (i, n) in ['cook0', 'plan0', 'shop0'].indexed) {
      await t.tap(find.byType(NavigationDestination).at(i + 1));
      if (n != 'cook0') await save(t, n);
    }
  });
  testWidgets('welcome', (t) async {
    await start(t, full: false, onboarded: false);
    await save(t, 'welcome');
  });
}
