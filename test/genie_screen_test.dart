import 'dart:convert';

import 'package:cookgenie/core/l10n.dart';
import 'package:cookgenie/main.dart';
import 'package:cookgenie/models.dart';
import 'package:cookgenie/services/ai_service.dart';
import 'package:cookgenie/state.dart';
import 'package:cookgenie/ui/common.dart';
import 'package:cookgenie/ui/genie_screen.dart';
import 'package:cookgenie/ui/recipe_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> open(
  WidgetTester t, {
  String lang = 'en',
  String theme = 'light',
  Size size = const Size(412, 915),
  double text = 1,
  AiService? ai,
}) async {
  final now = dayOf(DateTime.now());
  SharedPreferences.setMockInitialValues({
    'profile': jsonEncode(Profile(onboarded: true, people: 4, lang: lang, theme: theme).toJson()),
    'pantry': jsonEncode([
      for (final (id, name, qty, unit, days) in const [
        ('spinach', 'Spinach', 400.0, 'g', 1),
        ('toor', 'Toor dal', 1.0, 'kg', 200),
        ('onion', 'Onion', 1.0, 'kg', 20),
        ('tomato', 'Tomato', 1.0, 'kg', 3),
        ('green_chilli', 'Green chilli', 100.0, 'g', 8),
        ('egg', 'Egg', 8.0, 'pc', 12),
        ('rice', 'Rice', 5.0, 'kg', 200),
      ])
        PantryItem(ingId: id, name: name, qty: qty, unit: unit, expiry: addDays(now, days)).toJson(),
    ]),
  });
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  final app = AppState(await SharedPreferences.getInstance(), ai: ai);
  await t.pumpWidget(CookGenie(app));
  await t.pump(const Duration(milliseconds: 400));
  t.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute(builder: (_) => const GenieScreen()));
  await t.pump();
  await t.pump(const Duration(milliseconds: 500));
  return app;
}

Future<void> wait(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 150));
  }
}

Future<void> say(WidgetTester t, String s) async {
  await t.enterText(find.byType(TextField), s);
  await t.pump();
  await t.tap(find.byIcon(Icons.send));
  await wait(t);
}

Future<void> finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 10));
}

void main() {
  testWidgets('answers without a key, with dishes to open', (t) async {
    final app = await open(t);
    expect(find.text('Genie answers for free'), findsOneWidget);
    await t.dragUntilVisible(
      find.text('What can I cook now?').hitTestable(),
      find.byType(CustomScrollView).hitTestable().first,
      const Offset(0, -120),
    );
    await t.tap(find.text('What can I cook now?'));
    await wait(t);
    expect(app.chat, hasLength(2));
    expect(app.chat.last.free, isTrue);
    expect(app.chat.last.dishes, isNotEmpty);
    expect(find.byType(RecipeRow), findsWidgets);
    expect(find.text('Ask the AI too'), findsNothing);
    await t.tap(find.descendant(of: find.byType(RecipeRow).first, matching: find.byType(Text)).first);
    await wait(t);
    expect(find.byType(RecipeScreen), findsOneWidget);
    await finish(t);
  });

  testWidgets('says so when the book has no answer', (t) async {
    final app = await open(t);
    await say(t, 'Who won the match yesterday?');
    expect(app.chat, hasLength(2));
    expect(app.chat.last.text, startsWith('I don\'t know that one without the AI.'));
    expect(t.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    // The talk is still there after a restart.
    final again = AppState(await SharedPreferences.getInstance());
    expect(again.chat.last.text, app.chat.last.text);
    expect(again.chat.last.free, isTrue);
    await t.tap(find.byIcon(Icons.delete_outline));
    await wait(t);
    expect(app.chat, isEmpty);
    await finish(t);
  });

  testWidgets('with a key: free answer first, the AI when asked', (t) async {
    var calls = 0;
    var works = false;
    final app = await open(
      t,
      ai: AiService(
        client: MockClient((_) async {
          calls++;
          return works
              ? http.Response(
                  jsonEncode({
                    'stop_reason': 'end_turn',
                    'content': [
                      {'type': 'text', 'text': jsonEncode({'reply': 'Add a boiled potato.', 'shopping_items': [], 'dish': ''})},
                    ],
                  }),
                  200,
                  headers: {'content-type': 'application/json'},
                )
              : http.Response('{}', 401);
        }),
      ),
    );
    app.ai.apiKey = 'k';
    await say(t, 'My curry is too salty');
    expect(calls, 0);
    final free = app.chat.last.text;
    expect(app.chat.last.free, isTrue);
    // No luck with the AI: the free answer comes back.
    await t.tap(find.text('Ask the AI too'));
    await wait(t);
    expect(calls, 1);
    expect(app.chat, hasLength(2));
    expect(app.chat.last.text, free);
    await t.pump(const Duration(seconds: 6));
    works = true;
    await t.tap(find.text('Ask the AI too'));
    await wait(t);
    expect(calls, 2);
    expect(app.chat, hasLength(2));
    expect(app.chat.last.text, 'Add a boiled potato.');
    expect(app.chat.last.free, isFalse);
    expect(find.text('Ask the AI too'), findsNothing);
    await finish(t);
  });

  for (final lang in languages.keys) {
    for (final (name, size, text) in [
      ('small phone, large text', const Size(340, 640), 1.4),
      ('phone', const Size(412, 915), 1.0),
      ('tablet', const Size(1000, 760), 1.0),
      ('computer', const Size(1440, 900), 1.0),
    ]) {
      testWidgets('talk fits: $lang, $name', (t) async {
        final app = await open(t, lang: lang, size: size, text: text, theme: name == 'phone' ? 'dark' : 'light');
        for (final q in ['What can I cook now?', 'What should I use first?', 'My curry is too salty', 'instead of curd', 'hello there you']) {
          await say(t, q);
          // However long the answer, its question is on the page.
          final box = t.getRect(find.text(q));
          expect(box.top, greaterThan(60), reason: q);
          expect(box.top, lessThan(size.height * .75), reason: q);
        }
        expect(app.chat, hasLength(10));
        for (var i = 0; i < 10; i++) {
          await t.drag(find.byType(CustomScrollView).hitTestable().first, const Offset(0, 400), warnIfMissed: false);
          await t.pump(const Duration(milliseconds: 200));
        }
        await finish(t);
      });
    }
  }
}
