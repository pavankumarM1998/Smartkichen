import 'dart:convert';
import 'dart:typed_data';

import 'package:cookgenie/logic/kitchen.dart';
import 'package:cookgenie/models.dart';
import 'package:cookgenie/services/ai_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> recipeJson({List? ings}) => {
  'title_en': 'Spinach corn curry',
  'title_te': 'పాలకూర మొక్కజొన్న కూర',
  'cuisine': 'North Indian',
  'why_it_works': 'Sweet corn balances the spinach.',
  'meals': ['lunch', 'dinner'],
  'level': 1,
  'prep_minutes': 10,
  'cook_minutes': 15,
  'looks_like': 'curry',
  'color': '#4F7A33',
  'ingredients':
      ings ??
      [
        {'name': 'Spinach', 'quantity': 300, 'unit': 'g', 'optional': false},
        {'name': 'Zucchini', 'quantity': 1, 'unit': 'pc', 'optional': false},
        {'name': 'Salt', 'quantity': 0, 'unit': 'tsp', 'optional': false},
      ],
  'steps': [
    {'text': 'Blanch the spinach.', 'timer_minutes': 2},
    {'text': 'Serve.', 'timer_minutes': null},
  ],
  'kcal': 180,
  'protein_g': 7,
  'carbs_g': 20,
  'fat_g': 8,
  'cost_inr': 32.5,
  'not_used': ['Banana'],
};

http.Response reply(Object json, {String stop = 'end_turn'}) => http.Response.bytes(
  utf8.encode(
    jsonEncode({
      'stop_reason': stop,
      'content': [
        {'type': 'thinking', 'thinking': '', 'signature': 'x'},
        {'type': 'text', 'text': json is String ? json : jsonEncode(json)},
      ],
    }),
  ),
  200,
);

void main() {
  const p = Profile(people: 4, allergies: {'peanut'}, diet: Diet.vegetarian);

  test('sends a valid request and reads the recipe', () async {
    late Map<String, dynamic> body;
    late http.Request req;
    final ai = AiService(
      apiKey: 'k',
      client: MockClient((r) async {
        req = r;
        body = jsonDecode(r.body);
        return reply(recipeJson());
      }),
    );
    final r = await ai.inventRecipe(profile: p, have: ['Spinach'], useFirst: ['Spinach'], wish: 'quick');
    expect(req.url.toString(), 'https://api.anthropic.com/v1/messages');
    expect(req.headers['x-api-key'], 'k');
    expect(req.headers['anthropic-version'], '2026-10-21');
    expect(body['model'], 'claude-opus-5-6');
    expect(body['fallbacks'], 'default');
    expect(body['output_config']['format']['type'], 'json_schema');
    // These settings are rejected by current models.
    expect(body.keys, isNot(anyOf(contains('temperature'), contains('thinking'))));
    expect(body['system'], contains('ALLERGIES: peanut'));

    expect(r.serves, 4);
    expect(r.ings.map((i) => i.ingId), ['spinach', null]); // zero amounts are dropped
    expect(r.color, 0xFF4F7A33);
    expect(r.steps('en').first.minutes, 2);
    expect(r.note, contains('Banana'));
    expect(perServing(r).kcal, 180);
    // Survives being saved.
    final again = Recipe.fromJson(jsonDecode(jsonEncode(r.toJson())));
    expect(again.titles, r.titles);
    expect(costPerServing(again), 32.5);
  });

  test('the schema marks every object closed and every field required', () {
    void walk(dynamic s) {
      if (s is List) s.forEach(walk);
      if (s is! Map) return;
      if (s['type'] == 'object') {
        expect(s['additionalProperties'], false);
        expect(s['required'], (s['properties'] as Map).keys.toList());
      }
      s.values.forEach(walk);
    }

    walk(AiService.recipeSchema);
  });

  test('an allergen in an AI recipe is caught', () {
    final r = AiService.recipeFrom(
      recipeJson(
        ings: [
          {'name': 'Peanut butter', 'quantity': 30, 'unit': 'g', 'optional': true},
        ],
      ),
      4,
    );
    expect(conflicts(r, p), hasLength(1));
  });

  test('retries once when the answer does not match the schema', () async {
    var calls = 0;
    final ai = AiService(
      apiKey: 'k',
      client: MockClient((r) async {
        calls++;
        return calls == 1
            ? reply('{"title_en": "cut', stop: 'schema_enforcement_failed')
            : reply(recipeJson());
      }),
    );
    expect((await ai.inventRecipe(profile: p, have: [], useFirst: [])).en, 'Spinach corn curry');
    expect(calls, 2);

    calls = 0;
    final bad = AiService(
      apiKey: 'k',
      client: MockClient((r) async {
        calls++;
        return reply('', stop: 'max_tokens');
      }),
    );
    await expectLater(
      bad.inventRecipe(profile: p, have: [], useFirst: []),
      throwsA(isA<AiException>().having((e) => e.kind, 'kind', AiError.failed)),
    );
    expect(calls, 2);
  });

  test('problems are told apart', () async {
    Future<void> check(http.Response res, AiError kind) => expectLater(
      AiService(apiKey: 'k', client: MockClient((_) async => res)).checkKey('claude-opus-5-6'),
      throwsA(isA<AiException>().having((e) => e.kind, 'kind', kind)),
    );
    http.Response err(int code, String m) => http.Response(
      jsonEncode({
        'error': {'message': m},
      }),
      code,
    );
    await check(err(401, 'invalid x-api-key'), AiError.badKey);
    await check(err(400, 'Your credit balance is too low'), AiError.credit);
    await check(err(429, 'rate limit'), AiError.busy);
    await check(err(529, 'overloaded'), AiError.busy);
    await check(http.Response('<html>', 502), AiError.failed);
    await expectLater(
      AiService(client: MockClient((_) async => http.Response('', 200))).checkKey('m'),
      throwsA(isA<AiException>().having((e) => e.kind, 'kind', AiError.noKey)),
    );
    await expectLater(
      AiService(
        apiKey: 'k',
        client: MockClient((_) async => throw http.ClientException('no route')),
      ).checkKey('m'),
      throwsA(isA<AiException>().having((e) => e.kind, 'kind', AiError.offline)),
    );
  });

  test('photos are sent as images and unclear items are marked', () async {
    late Map<String, dynamic> body;
    final ai = AiService(
      apiKey: 'k',
      client: MockClient((r) async {
        body = jsonDecode(r.body);
        return reply({
          'items': [
            {'name': 'Tomatoes', 'quantity': 500, 'unit': 'g', 'sure': true},
            {'name': 'Kimchi', 'quantity': 1, 'unit': 'pc', 'sure': false},
          ],
        });
      }),
    );
    final items = await ai.scanPhoto(
      profile: p.copyWith(model: 'claude-haiku-5-5'),
      bytes: Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]),
      bill: false,
    );
    expect(items.map((i) => (i.item.ingId, i.sure)), [('tomato', true), (null, false)]);
    expect(body['messages'][0]['content'][0]['source']['media_type'], 'image/png');
    expect(body.containsKey('fallbacks'), false); // not offered for Haiku
  });

  test('chat history starts with the person and stays short', () async {
    late Map<String, dynamic> body;
    final ai = AiService(
      apiKey: 'k',
      client: MockClient((r) async {
        body = jsonDecode(r.body);
        return reply({
          'reply': 'Try upma.',
          'shopping_items': ['rava 200 g'],
          'dish': 'Upma',
        });
      }),
    );
    final m = await ai.chat(
      profile: p,
      history: [for (var i = 0; i < 31; i++) ChatMsg(i.isEven, 'm$i')],
      have: ['Rice'],
      useFirst: [],
    );
    expect(m.shopping, ['rava 200 g']);
    final sent = body['messages'] as List;
    expect(sent.first['role'], 'user');
    expect(sent.last['content'], 'm30');
    expect(sent.length, lessThanOrEqualTo(16));
  });
}
