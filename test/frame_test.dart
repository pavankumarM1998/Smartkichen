import 'dart:convert';

import 'package:cookgenie/main.dart';
import 'package:cookgenie/models.dart';
import 'package:cookgenie/state.dart';
import 'package:cookgenie/ui/cook_screen.dart';
import 'package:cookgenie/ui/explore.dart';
import 'package:cookgenie/ui/frame.dart';
import 'package:cookgenie/ui/genie_screen.dart';
import 'package:cookgenie/ui/recipe_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The wide window of the web version, and links to a dish.
void main() {
  Future<AppState> open(WidgetTester t, {Size size = const Size(1440, 900), String? link, bool onboarded = true}) async {
    SharedPreferences.setMockInitialValues({'profile': jsonEncode(Profile(onboarded: onboarded, people: 3).toJson())});
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    if (link != null) t.platformDispatcher.defaultRouteNameTestValue = link;
    addTearDown(t.platformDispatcher.clearDefaultRouteNameTestValue);
    final app = AppState(await SharedPreferences.getInstance());
    await t.pumpWidget(CookGenie(app));
    await t.pump(const Duration(milliseconds: 500));
    return app;
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.tap(f);
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
  }

  Finder inMenu(String s) => find.descendant(of: find.byType(SideMenu), matching: find.text(s));

  testWidgets('a wide window has the side menu, a phone the bar below', (t) async {
    await open(t);
    expect(find.byType(SideMenu), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);
    t.view.physicalSize = const Size(412, 915);
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(SideMenu), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('a phone on its side keeps the phone layout', (t) async {
    await open(t, size: const Size(915, 412));
    expect(find.byType(SideMenu), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('the side menu leads back from a page to a tab', (t) async {
    final app = await open(t);
    await tap(t, inMenu('Ask Genie'));
    expect(find.byType(GenieScreen), findsOneWidget);
    await tap(t, inMenu('Plan'));
    expect(find.byType(GenieScreen), findsNothing);
    expect(app.tab.value, 2);
  });

  testWidgets('a link opens its dish, and back leads to the kitchen', (t) async {
    await open(t, link: '/dish/idli');
    expect(find.byType(RecipeScreen), findsOneWidget);
    expect(find.text('Idli'), findsWidgets);
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(RecipeScreen), findsNothing);
    expect(find.byType(Shell), findsOneWidget);
  });

  testWidgets('a link works before the first questions are answered', (t) async {
    await open(t, link: '/dish/idli', onboarded: false);
    expect(find.byType(RecipeScreen), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a link to a dish that is not there says so', (t) async {
    await open(t, link: '/dish/no_such_dish');
    expect(find.byType(DishLink), findsOneWidget);
    expect(find.byType(RecipeScreen), findsNothing);
    expect(find.text('This dish is not here'), findsOneWidget);
  });

  testWidgets('cooking fills the window, the arrow keys turn the steps and Esc leaves', (t) async {
    await open(t, link: '/dish/palakura_pappu');
    await tap(t, find.text('Start cooking'));
    expect(find.byType(CookScreen), findsOneWidget);
    expect(find.byType(SideMenu), findsNothing);
    expect(find.text('Step 1 of 4'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await t.pumpAndSettle();
    expect(find.text('Step 2 of 4'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await t.pumpAndSettle();
    expect(find.text('Step 1 of 4'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(find.byType(CookScreen), findsNothing);
    expect(find.byType(SideMenu), findsOneWidget);
  });

  testWidgets('the buttons of narrow plan cards are below each other', (t) async {
    for (final (width, below) in [(1440.0, false), (820.0, true)]) {
      final app = await open(t, size: Size(width, 1180));
      app.fillPlan(DateUtils.dateOnly(DateTime.now()), 1, {Meal.breakfast, Meal.lunch, Meal.dinner});
      app.tab.value = 2;
      await t.pump(const Duration(milliseconds: 600));
      final swap = t.getRect(find.text('Swap meal').first), buy = t.getRect(find.text('Add to shopping list').first);
      expect(buy.top > swap.bottom, below, reason: '$width');
      await t.pump(const Duration(seconds: 2));
    }
  });
}
