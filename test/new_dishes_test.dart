import 'dart:convert';
import 'dart:io';

import 'package:cookgenie/core/l10n.dart';
import 'package:cookgenie/data/ingredients.dart';
import 'package:cookgenie/data/recipes.dart';
import 'package:cookgenie/data/regions.dart';
import 'package:cookgenie/data/strings.dart';
import 'package:cookgenie/logic/genie.dart';
import 'package:cookgenie/logic/kitchen.dart';
import 'package:cookgenie/main.dart';
import 'package:cookgenie/models.dart';
import 'package:cookgenie/services/ai_service.dart';
import 'package:cookgenie/services/new_dishes.dart';
import 'package:cookgenie/state.dart';
import 'package:cookgenie/ui/art.dart';
import 'package:cookgenie/ui/explore.dart';
import 'package:cookgenie/ui/genie_screen.dart';
import 'package:cookgenie/ui/recipe_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const server = 'https://genie.test';

/// A dish the way the server sends it, in every language.
Map<String, dynamic> dish({String title = 'Jowar Paneer Tikki', List<String> langs = const ['en', 'te', 'hi', 'ta', 'kn']}) => {
  'titles': {'en': title, for (final l in langs.skip(1)) l: '$l $title'},
  'cuisine': 'Telangana',
  'why': {for (final l in langs) l: '$l: Crisp outside and soft inside.'},
  'meals': ['snack'],
  'level': 1,
  'prep': 15,
  'cook': 12,
  'looks': 'dry',
  'color': 'C9822B',
  'photo': 'small round golden patties',
  'stamp': 'mark',
  'serves': 4,
  'ingredients': [
    {'name': 'jowar flour', 'qty': 150, 'unit': 'g', 'optional': false},
    {'name': 'paneer', 'qty': 200, 'unit': 'g', 'optional': false},
    {'name': 'dried mahua flowers', 'qty': 10, 'unit': 'g', 'optional': true},
  ],
  'steps': {
    for (final l in langs)
      l: [
        {'text': '$l: Mix the flour and the paneer and shape small patties.', 'minutes': 0},
        {'text': '$l: Fry on medium flame until golden on both sides.', 'minutes': 6},
      ],
  },
  'kcal': 310,
  'protein': 14,
  'carbs': 30,
  'fat': 15,
  'cost': 38,
  'notUsed': ['banana'],
};

Map<String, dynamic> online(String id, int changed, {String? title, bool photo = false}) => {
  ...dish(title: title ?? 'Dish $id'),
  'id': id,
  'changed': changed,
  'photo': photo,
};

http.Response json(Object j, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(j)), status, headers: {'content-type': 'application/json'});

Future<AppState> state({
  String lang = 'en',
  String theme = 'light',
  AiService? ai,
  NewDishes? book,
  List<Person> family = const [],
  Map<String, Object> more = const {},
}) async {
  SharedPreferences.setMockInitialValues({
    'profile': jsonEncode(Profile(onboarded: true, people: 4, lang: lang, theme: theme, name: 'Secret Name', family: family).toJson()),
    ...more,
  });
  return AppState(await SharedPreferences.getInstance(), ai: ai, newDishes: book);
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late Directory files;
  setUp(() {
    files = Directory.systemTemp.createTempSync('cookgenie');
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => files.path,
    );
  });
  tearDown(() => files.deleteSync(recursive: true));

  test('a dish from the server becomes a recipe, in every language', () {
    final r = AiService.recipeFromServer(dish(), 'te');
    expect(r.fromAi, isTrue);
    expect(r.title('te'), 'te Jowar Paneer Tikki');
    expect(r.note, 'te: Crisp outside and soft inside.\n✕ banana');
    expect(r.steps('kn')[1].text, startsWith('kn: Fry'));
    expect(r.steps('kn').map((s) => s.minutes), [null, 6]);
    expect(r.ings.map((i) => i.ingId), ['jowar', 'paneer', null]);
    // Nothing is lost when it is saved, or sent back to be shared.
    final again = Recipe.fromJson(jsonDecode(jsonEncode(r.toJson())));
    for (final x in [again, AiService.recipeFromServer(jsonDecode(jsonEncode(AiService.toServer(r))), 'te')]) {
      for (final l in languages.keys) {
        expect(x.title(l), r.title(l));
        expect(x.steps(l).map((s) => (s.text, s.minutes)), r.steps(l).map((s) => (s.text, s.minutes)), reason: l);
      }
      expect(x.notesIn, r.notesIn);
      expect(x.looks, 'small round golden patties');
      if (x == again) expect(x.stamp, 'mark');
      expect(x.ings.map((i) => (i.ingId, i.qty, i.unit, i.optional)), r.ings.map((i) => (i.ingId, i.qty, i.unit, i.optional)));
      expect(x.aiNutrition!.kcal, 310);
    }
    expect(() => AiService.recipeFromServer({...dish(), 'steps': {'te': []}}, 'te'), throwsA(isA<AiException>()));
  });

  test('recipes and talks saved by older versions are still there', () async {
    final old = AiService.recipeFromServer(dish(langs: const ['en']), 'en').toJson()
      ..remove('notesIn')
      ..remove('looks');
    final app = await state(
      more: {
        'recipes': jsonEncode([old]),
        'chat': jsonEncode([
          {'mine': true, 'text': 'Dal?', 'shop': [], 'dish': ''},
        ]),
      },
    );
    expect(app.myRecipes.single.steps('te'), hasLength(2));
    expect(app.chat.single.ideas, isEmpty);
  });

  test('the AI can only choose regions that have a name in every language', () {
    for (final c in cuisines) {
      expect(strings, contains(c));
    }
    final js = File('server/src/dish.js').readAsStringSync();
    final list = js.substring(js.indexOf('const REGIONS = ['), js.indexOf('];', js.indexOf('const REGIONS = [')));
    expect([for (final m in RegExp("'([^']+)'").allMatches(list)) m[1]], cuisines);
  });

  // After a change in the book: flutter test --dart-define=WRITE=true --name "server knows" test/new_dishes_test.dart
  test('the server knows the name of every dish in the book', () {
    final names = [for (final r in builtInRecipes) r.en.replaceAll(RegExp(r'\s*\([^)]*\)'), '').trim()]..sort();
    final js =
        '// The names of the dishes in the app, so that Genie does not offer them as new ones.\n'
        '// Written by test/new_dishes_test.dart, which says how.\n'
        'export const BOOK = `\n${names.join('\n')}\n`.trim().split(\'\\n\');\n';
    final file = File('server/src/book.js');
    if (const bool.fromEnvironment('WRITE')) file.writeAsStringSync(js);
    expect(file.readAsStringSync().replaceAll('\r\n', '\n'), js);
  });

  test('foods the app does not know have a name in every language, and water is never bought', () async {
    final sent = dish()
      ..['ingredients'] = [
        ...(dish()['ingredients'] as List).take(2),
        {'name': 'mahua flowers', 'qty': 100, 'unit': 'g', 'optional': false, 'names': {'te': 'ఇప్ప పూలు'}},
        {'name': 'warm water', 'qty': 300, 'unit': 'ml', 'optional': false, 'names': {'te': 'వేడి నీళ్ళు'}},
      ];
    final made = AiService.recipeFromServer(sent, 'te');
    // Also after it was kept on the phone, and after it was sent to the server.
    for (final r in [
      made,
      Recipe.fromJson(jsonDecode(jsonEncode(made.toJson()))),
      AiService.recipeFromServer(jsonDecode(jsonEncode({...AiService.toServer(made), 'stamp': ''})), 'te'),
    ]) {
      final [jowar, _, mahua, water] = r.ings;
      expect(jowar.label('te'), ingredients[jowar.ingId]!.te);
      expect((mahua.label('te'), mahua.label('en'), mahua.staple), ('ఇప్ప పూలు', 'Mahua flowers', false));
      expect((water.label('te'), water.staple), ('వేడి నీళ్ళు', true));
    }
    expect(const RecipeIng(null, 'coconut water', 200, 'ml').staple, isFalse);
  });

  test('allergies still count for a dish from the AI', () {
    final r = AiService.recipeFromServer(dish(), 'en');
    expect(suitable(r, const Profile(allergies: {'dairy'})), isFalse);
    expect(suitable(r, const Profile(allergies: {'egg'})), isTrue);
  });

  test('a dish against the food rules is asked for once more', () async {
    final asked = <String>[];
    Map<String, dynamic> spoilt() => dish()
      ..['ingredients'] = [
        {'name': 'ginger', 'qty': 10, 'unit': 'g', 'optional': false},
        ...(dish()['ingredients'] as List),
      ];
    var bad = 1;
    final ai = AiService(
      server: server,
      client: MockClient((r) async {
        asked.add(jsonDecode(r.body)['text']);
        return json({'dish': asked.length <= bad ? spoilt() : dish()});
      }),
    );
    const jain = Profile(diet: Diet.jain);
    expect(conflicts(await ai.inventRecipe(profile: jain, have: [], useFirst: [], wish: 'a snack'), jain), isEmpty);
    expect(asked, ['a snack', 'a snack\nNever use Ginger: they must not eat it.']);
    asked.clear();
    bad = 9;
    expect(conflicts(await ai.inventRecipe(profile: jain, have: [], useFirst: [], wish: 'a snack'), jain), isNotEmpty);
    expect(asked, hasLength(2));
  });

  test('the server hears what it needs, and no names', () async {
    final sent = <Map<String, dynamic>>[];
    final ai = AiService(
      server: server,
      client: MockClient((r) async {
        expect(r.url.toString(), '$server/genie');
        expect(r.headers['x-phone'], 'abc');
        expect(r.headers.keys.map((k) => k.toLowerCase()), isNot(contains('x-api-key')));
        final j = jsonDecode(r.body) as Map<String, dynamic>;
        sent.add(j);
        return json(switch (j['kind']) {
          'dish' || 'rework' => {'dish': dish(langs: const ['en', 'hi'])},
          'ideas' => {
            'ideas': [
              {'title': 'Panchkuta', 'local': 'पंचकुटा', 'about': 'Dry desert curry.'},
            ],
          },
          'scan' => {
            'items': [
              {'name': 'Tomato', 'quantity': 500, 'unit': 'g', 'sure': true},
            ],
          },
          _ => {'reply': 'Yes.', 'shopping': ['tomato 500 g'], 'dish': ''},
        });
      }),
    )..phone = 'abc';
    expect(ai.ready, isTrue);
    final p = Profile(
      name: 'Secret Name',
      lang: 'hi',
      people: 3,
      family: [Person(name: 'Secret Child', child: true, allergies: const {'nuts'})],
    );
    final r = await ai.inventRecipe(profile: p, have: ['Jowar'], useFirst: ['Paneer'], wish: 'a snack', known: ['Upma']);
    expect(r.title('hi'), 'hi Jowar Paneer Tikki');
    await ai.convertRecipe(profile: p, recipe: r, style: 'mild');
    expect((await ai.ideas(profile: p, have: [], useFirst: [], known: [])).single.local, 'पंचकुटा');
    expect((await ai.chat(profile: p, history: [const ChatMsg(true, 'Dal?')], have: [], useFirst: [])).shopping, ['tomato 500 g']);
    expect((await ai.scanPhoto(profile: p, bytes: Uint8List.fromList([0xFF, 0xD8, 1]), bill: true)).single.item.ingId, 'tomato');
    expect(sent.map((j) => j['kind']), ['dish', 'rework', 'ideas', 'chat', 'scan']);
    expect(sent.first, containsPair('known', ['Upma']));
    expect(sent.first['home'], contains('nuts'));
    expect(sent.every((j) => j['lang'] == 'hi' && j['people'] == 3), isTrue);
    expect(jsonEncode(sent), isNot(contains('Secret')));
    expect(sent.last['image'], startsWith('data:image/jpeg;base64,'));
  });

  test('a person\'s own key goes before the free AI', () async {
    final asked = <String>[];
    final ai = AiService(
      server: server,
      apiKey: 'k',
      client: MockClient((r) async {
        asked.add(r.url.host);
        return json({}, 401);
      }),
    );
    await expectLater(
      ai.ideas(profile: const Profile(), have: [], useFirst: [], known: []),
      throwsA(isA<AiException>().having((e) => e.kind, 'kind', AiError.badKey)),
    );
    expect(asked, ['api.anthropic.com']);
  });

  test('each trouble has its own words', () async {
    for (final (status, code, kind) in [
      (429, 'limit', AiError.limit),
      (429, 'yours', AiError.yours),
      (503, 'busy', AiError.busy),
      (500, 'failed', AiError.busy),
      (400, 'bad', AiError.failed),
    ]) {
      final ai = AiService(server: server, client: MockClient((_) async => json({'error': code}, status)));
      await expectLater(
        ai.inventRecipe(profile: const Profile(), have: [], useFirst: []),
        throwsA(isA<AiException>().having((e) => e.kind, code, kind)),
      );
    }
    final cut = AiService(server: server, client: MockClient((_) async => http.Response('<html>', 502)));
    await expectLater(
      cut.inventRecipe(profile: const Profile(), have: [], useFirst: []),
      throwsA(isA<AiException>().having((e) => e.kind, 'kind', AiError.busy)),
    );
  });

  // ── The shared book ─────────────────────────────────────────────────────

  test('new dishes arrive in parts, change, go, and stay on the phone', () async {
    final since = <String>[];
    var pages = [
      {'upTo': 20, 'more': true, 'gone': [], 'dishes': [online('a', 10), online('b', 20), online('../x', 20)]},
      {'upTo': 30, 'more': false, 'gone': [], 'dishes': [online('c', 30, photo: true)]},
    ];
    NewDishes book() => NewDishes(
      server: server,
      client: MockClient((r) async {
        since.add(r.url.query);
        return pages.isEmpty ? json({}, 500) : json(pages.removeAt(0));
      }),
    );
    final one = book();
    expect(one.recipes('en'), isEmpty);
    expect(await one.look(), isTrue);
    expect(since, ['since=0', 'since=20']);
    expect(one.recipes('en').map((r) => r.id), ['net_c', 'net_b', 'net_a']);
    expect(one.recipes('ta').first.title('ta'), 'ta Dish c');
    expect(one.recipes('ta').first.note, startsWith('ta: '));
    expect(one.recipes('en').first.photo, 'net_c_30');
    expect(one.recipes('en').every((r) => r.online && !r.own), isTrue);

    final two = book();
    await two.load();
    expect(two.recipes('en').map((r) => r.id), ['net_c', 'net_b', 'net_a']);
    expect(await two.look(), isNull, reason: 'the server is down');
    pages = [
      {'upTo': 40, 'more': false, 'gone': ['a', 'nobody'], 'dishes': [online('b', 40, title: 'Better b')]},
    ];
    expect(await two.look(), isTrue);
    expect(since.last, 'since=30');
    expect(two.recipes('en').map((r) => r.en), ['Better b', 'Dish c']);
    pages = [
      {'upTo': 40, 'more': false, 'gone': [], 'dishes': []},
    ];
    expect(await two.look(), isFalse);
  });

  test('without a server nothing is asked', () async {
    final none = NewDishes(server: '', client: MockClient((_) => throw StateError('asked')));
    await none.load();
    expect(await none.look(), isFalse);
  });

  test('new dishes take part in everything, and the phone looks again after an hour', () async {
    var looks = 0;
    final book = NewDishes(
      server: server,
      client: MockClient((_) async {
        looks++;
        return json({'upTo': 10, 'more': false, 'gone': [], 'dishes': looks == 1 ? [online('a', 10)] : []});
      }),
    );
    final app = await state(ai: AiService(server: server), book: book);
    await app.loadNewDishes();
    expect(app.ai.phone, isNotEmpty);
    expect(app.recipe('net_a')!.en, 'Dish a');
    expect(app.ranked.any((m) => m.recipe.id == 'net_a'), isTrue);
    expect(inTheBook('a dish', app), isTrue);
    expect(app.exportBackup(), isNot(contains('net_a')));
    await app.loadNewDishes();
    expect(looks, 1);
    app.prefs.setString('looked', DateTime.now().subtract(const Duration(minutes: 61)).toIso8601String());
    final phone = app.ai.phone;
    await app.loadNewDishes();
    expect(looks, 2);
    expect(app.ai.phone, phone);
  });

  test('a wish for something new is understood in every language', () {
    for (final q in [
      'Show me new dishes', 'something new with spinach', 'surprise me', 'kotha vanta cheppu', 'कोई नई डिश बताओ',
      'कुछ नया बनाना है', 'కొత్త వంట ఏదైనా చెప్పు', 'పాలకూరతో కొత్తగా ఏం చేయవచ్చు', 'புதிய உணவு சொல்லு', 'ஏதாவது புதுசா சமைக்கணும்',
      'ಹೊಸ ಅಡುಗೆ ಹೇಳಿ', for (final l in languages.keys) trIn(l, 'Show me new dishes', 'కొత్త వంటలు చూపించు'),
    ]) {
      expect(wantsNew(q), isTrue, reason: q);
    }
    for (final q in [
      'What can I cook now?', 'chutney with fresh coriander', 'కొత్తిమీర పచ్చడి', 'కొత్తిమీరతో ఏం చేయవచ్చు', 'புதினா சட்னி', 'नमक ज़्यादा हो गया',
      'my new cooker', 'ಹೊಸರುಚಿ', 'नयन',
    ]) {
      expect(wantsNew(q), isFalse, reason: q);
    }
  });

  test('the AI hears which dishes are known already', () async {
    final app = await state();
    final kerala = knownDishes('new dishes from Kerala', app);
    expect(kerala.length, inInclusiveRange(20, 50));
    expect(kerala.every((n) => app.recipes.any((r) => r.en == n && r.cuisine == 'Kerala')), isTrue);
    final spinach = knownDishes('something new with spinach', app);
    expect(spinach, contains('Palak paneer'));
    expect(knownDishes('surprise me', app).length, 50);
    expect(inTheBook('PALAK PANEER!', app), isTrue);
    expect(inTheBook('Panchkuta', app), isFalse);
    expect(inTheBook('', app), isFalse);
    // Other spellings, brackets and side dishes don't make a dish new.
    for (final n in [
      'Kutchhi Dabeli', 'Akki Roti with Coconut Ghee', 'Vegetable Thukpa', 'Palakh Panir', 'Goan Ambot Tik', //
      'Malabar Meen Moilee', 'Telangana Natu Kodi Pulusu', 'Sarson da Saag with Makki di Roti', 'Thukpa', 'Kutch Dabeli', 'Malnad Akki Rotti', 'Mewari Ker Sangri', //
      'Rayalaseema Ragi Sangati', 'Ulavacharu', 'Gongura Mutton', 'Bobbattu', 'గోంగూర పచ్చడి', //
    ]) {
      expect(inTheBook(n, app), isTrue, reason: n);
    }
    for (final n in ['Phapri Thukpa', 'Ragi Beetroot Dosa', 'Kori Rotti', 'Manipuri Kangshoi']) {
      expect(inTheBook(n, app), isFalse, reason: n);
    }
  });

  // ── On the screen ───────────────────────────────────────────────────────

  Future<void> wait(WidgetTester t) async {
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
  }

  Future<void> show(WidgetTester t, AppState app, {Widget? screen, Size size = const Size(412, 915), double text = 1}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(CookGenie(app));
    await t.pump(const Duration(milliseconds: 400));
    if (screen == null) return;
    t.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute(builder: (_) => screen));
    await wait(t);
  }

  Future<void> tap(WidgetTester t, String text) async {
    final f = find.text(text);
    if (f.evaluate().isEmpty) {
      await t.scrollUntilVisible(f, 200, scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last);
    }
    await Scrollable.ensureVisible(t.element(f.last), alignment: .5);
    await t.pump();
    await t.tap(f.last);
    await wait(t);
  }

  Future<void> finish(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  }

  testWidgets('from a wish to a new dish on the stove, and to everyone', (t) async {
    final asked = <Map<String, dynamic>>[], shared = <Map<String, dynamic>>[];
    String? trouble;
    Future<http.Response> answer(http.Request r) async {
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      if (r.url.path == '/share') {
        shared.add(j['dish']);
        return json({'ok': true});
      }
      asked.add(j);
      if (trouble != null) return json({'error': trouble}, 429);
      if (j['kind'] == 'dish') return json({'dish': dish(langs: const ['en'])});
      if (j['kind'] == 'photo') return json({'image': base64Encode(File('assets/dishes/pesarattu.webp').readAsBytesSync())});
      final n = asked.length;
      return json({
        'ideas': [
          {'title': 'Palak Paneer', 'local': 'Palak Paneer', 'about': 'Everyone knows it.'},
          {'title': 'Jowar Paneer Tikki', 'local': 'Jowar Paneer Tikki', 'about': 'Crisp patties from Telangana.'},
          {'title': 'Idea $n', 'local': 'Idea $n', 'about': 'Another one.'},
        ],
      });
    }

    final client = MockClient(answer);
    final app = await state(
      ai: AiService(server: server, client: client),
      book: NewDishes(server: server, client: client),
    );
    await show(t, app, screen: const GenieScreen());
    expect(find.text('Genie answers for free'), findsNothing);
    await tap(t, 'Show me new dishes');
    // One of the three is in the book, so Genie looks once more and says which one not to bring again.
    expect(asked.map((j) => j['kind']), ['ideas', 'ideas']);
    expect(asked.last['known'], contains('Palak Paneer'));
    expect(app.chat.last.ideas.map((i) => i.title), ['Jowar Paneer Tikki', 'Idea 1', 'Idea 2'], reason: 'not the one in the book');

    await tap(t, 'Write the recipe');
    expect(app.chat.last.ideas.last.made, isNotEmpty);
    expect(asked.last['text'], 'Idea 2. Another one.');
    expect(find.byType(RecipeScreen), findsOneWidget);
    expect(app.myRecipes.single.en, 'Jowar Paneer Tikki');
    expect(find.textContaining('Made by Genie.'), findsOneWidget);

    await t.runAsync(() async {
      await t.tap(find.text('Make a photo'));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await wait(t);
    expect(asked.last, allOf(containsPair('title', 'Jowar Paneer Tikki'), containsPair('stamp', 'mark')));
    expect(DishArt.hasPhoto(app.myRecipes.single), isTrue);
    expect(find.text('Make a photo'), findsNothing);

    await tap(t, 'Share with everyone');
    expect(shared, isEmpty);
    await t.tap(find.text('Share'));
    await wait(t);
    expect(shared.single['titles'], {'en': 'Jowar Paneer Tikki'});
    expect(app.offered, {app.myRecipes.single.id});
    expect(find.text('Sent, thank you'), findsOneWidget);

    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await wait(t);
    final n = asked.length;
    await tap(t, 'Open the recipe');
    expect(find.byType(RecipeScreen), findsOneWidget);
    expect(asked, hasLength(n), reason: 'it is written only once');
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await wait(t);

    await tap(t, 'Show me others');
    expect(asked.last['text'], 'Show me new dishes');
    expect(asked.last['known'], containsAll(['Idea 1', 'Jowar Paneer Tikki']));
    expect(app.chat.last.ideas.map((i) => i.title), ['Idea ${asked.length - 1}', 'Idea ${asked.length}']);

    trouble = 'yours';
    final talk = app.chat.length;
    await tap(t, 'Show me others');
    expect(app.chat, hasLength(talk), reason: 'the talk is as it was');
    expect(find.textContaining('today\'s share of the free AI'), findsOneWidget);
    // The talk is there again after a restart, and the book still answers.
    final again = AppState(await SharedPreferences.getInstance());
    expect(again.chat.last.ideas, hasLength(2));
    await finish(t);
  });

  testWidgets('new dishes have their own row on the Cook page', (t) async {
    final book = NewDishes(
      server: server,
      client: MockClient((_) async => json({'upTo': 9, 'more': false, 'gone': [], 'dishes': [online('a', 9, title: 'Panchkuta', photo: true)]})),
    );
    final app = await state(ai: AiService(server: server), book: book);
    await t.runAsync(app.loadNewDishes);
    await show(t, app);
    await t.tap(find.byType(NavigationDestination).at(1));
    await wait(t);
    expect(find.text('New dishes'), findsOneWidget);
    final tile = find.widgetWithText(PhotoTile, 'Panchkuta');
    expect(find.descendant(of: tile, matching: find.byType(DishArt)), findsOneWidget);
    await t.tap(tile);
    await wait(t);
    expect(find.byType(RecipeScreen), findsOneWidget);
    expect(find.text('Share with everyone'), findsNothing);
    expect(find.byIcon(Icons.delete_outline), findsNothing);
    await finish(t);
  });

  for (final lang in languages.keys) {
    for (final (name, size, text) in [
      ('small phone, large text', const Size(340, 640), 1.4),
      ('phone', const Size(412, 915), 1.0),
      ('tablet', const Size(1000, 760), 1.0),
      ('computer', const Size(1440, 900), 1.0),
    ]) {
      testWidgets('new dishes fit: $lang, $name', (t) async {
        final app = await state(
          lang: lang,
          theme: name == 'phone' ? 'dark' : 'light',
          ai: AiService(server: server, client: MockClient((_) async => json({}, 500))),
          book: NewDishes(
            server: server,
            client: MockClient((_) async => json({'upTo': 9, 'more': false, 'gone': [], 'dishes': [online('a', 8, photo: true), online('b', 9)]})),
          ),
        );
        await t.runAsync(app.loadNewDishes);
        final made = AiService.recipeFromServer(dish(), lang);
        app.keepRecipe(made);
        app.addChat(const ChatMsg(true, 'x'));
        app.addChat(
          ChatMsg(
            false,
            trIn(lang, 'These are not in the app yet. Choose one and I will write the recipe.', 'ఇవి యాప్‌లో ఇంకా లేవు. ఒకటి ఎంచుకోండి, వంట రాసి ఇస్తాను.'),
            ideas: [
              Idea('a', made.note, made.note),
              Idea('b', made.title(lang), made.note, 'net_a'),
            ],
          ),
        );
        Future<void> down() async {
          for (var i = 0; i < 6; i++) {
            final s = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).hitTestable();
            await t.drag(s.first, const Offset(0, -400), warnIfMissed: false);
            await t.pump(const Duration(milliseconds: 200));
          }
        }

        await show(t, app, screen: const GenieScreen(), size: size, text: text);
        await down();
        final nav = t.state<NavigatorState>(find.byType(Navigator).first)..pop();
        await wait(t);
        nav.push(MaterialPageRoute<void>(builder: (_) => RecipeScreen(made)));
        await wait(t);
        expect(find.text(trIn(lang, 'Make a photo', 'ఫోటో తయారుచేయి')).hitTestable(), findsOneWidget);
        await down();
        await tap(t, trIn(lang, 'Share with everyone', 'అందరితో పంచుకో'));
        expect(find.byType(AlertDialog), findsOneWidget);
        nav.pop();
        await wait(t);
        nav.pop();
        await wait(t);
        app.tab.value = 1;
        await wait(t);
        await finish(t);
      });
    }
  }
}
