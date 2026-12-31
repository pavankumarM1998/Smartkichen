import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../data/ingredients.dart';
import '../logic/quick_add.dart';
import '../models.dart';

enum AiError { noKey, badKey, credit, busy, offline, refused, failed }

class AiException implements Exception {
  final AiError kind;
  final String detail;
  const AiException(this.kind, [this.detail = '']);
  @override
  String toString() => 'AiException($kind, $detail)';
}

class ScannedItem {
  final Parsed item;
  final bool sure;
  const ScannedItem(this.item, this.sure);
}

const aiModels = {
  'claude-opus-5-6': 'Claude Opus 5.6',
  'claude-sonnet-5-6': 'Claude Sonnet 5.6',
  'claude-haiku-5-5': 'Claude Haiku 5.5',
};

/// Talks to the Claude API over plain HTTPS (there is no official Dart SDK).
///
/// For personal use the person's own key is stored on their phone. For a
/// public release, build with --dart-define=AI_BASE_URL=https://your-server
/// and let that server add the key, so no key ever ships inside the app.
class AiService {
  static const baseUrl = String.fromEnvironment('AI_BASE_URL', defaultValue: 'https://api.anthropic.com');
  static const usesOwnServer = baseUrl != 'https://api.anthropic.com';

  final http.Client client;
  String? apiKey;
  AiService({http.Client? client, this.apiKey}) : client = client ?? http.Client();

  bool get ready => usesOwnServer || (apiKey?.isNotEmpty ?? false);

  Map<String, String> _headers(String model) => {
    'content-type': 'application/json',
    'anthropic-version': '2026-10-21',
    if (!usesOwnServer) 'x-api-key': apiKey ?? '',
    // Lets another model answer if a safety filter wrongly blocks a recipe.
    if (_hasFallback(model)) 'anthropic-beta': 'server-side-fallback-2026-07-01',
    if (kIsWeb && !usesOwnServer) 'anthropic-dangerous-direct-browser-access': 'true',
  };

  static bool _hasFallback(String model) => !model.contains('haiku');

  Future<http.Response> _send(Future<http.Response> Function() f) async {
    if (!ready) throw const AiException(AiError.noKey);
    try {
      return await f().timeout(const Duration(minutes: 3));
    } on TimeoutException {
      throw const AiException(AiError.busy, 'timeout');
    } on http.ClientException catch (e) {
      throw AiException(AiError.offline, e.message);
    } catch (e) {
      // dart:io socket errors have no common type that also exists on the web.
      throw AiException(AiError.offline, '$e');
    }
  }

  Never _fail(http.Response r) {
    var msg = '';
    try {
      msg = (jsonDecode(utf8.decode(r.bodyBytes))['error']?['message'] ?? '').toString();
    } catch (_) {}
    throw AiException(switch (r.statusCode) {
      401 || 403 => AiError.badKey,
      402 => AiError.credit,
      400 when msg.contains('credit') => AiError.credit,
      429 || 500 || 503 || 504 || 529 => AiError.busy,
      _ => AiError.failed,
    }, '${r.statusCode} $msg');
  }

  /// Checks a key without spending anything.
  Future<void> checkKey(String model) async {
    final r = await _send(() => client.get(Uri.parse('$baseUrl/v1/models/$model'), headers: _headers(model)));
    if (r.statusCode != 200) _fail(r);
  }

  Future<Map<String, dynamic>> _ask({
    required String model,
    required String system,
    required List<Map<String, dynamic>> messages,
    required Map<String, dynamic> schema,
    required String effort,
    bool retry = true,
  }) async {
    final body = jsonEncode({
      'model': model,
      'max_tokens': 16000,
      'system': system,
      'messages': messages,
      if (_hasFallback(model)) 'fallbacks': 'default',
      'output_config': {
        'effort': effort,
        'format': {'type': 'json_schema', 'schema': schema},
      },
    });
    final r = await _send(
      () => client.post(Uri.parse('$baseUrl/v1/messages'), headers: _headers(model), body: body),
    );
    if (r.statusCode != 200) _fail(r);
    final Map<String, dynamic> j = jsonDecode(utf8.decode(r.bodyBytes));
    final stop = j['stop_reason'];
    if (stop == 'refusal') throw const AiException(AiError.refused);
    if (stop == 'end_turn') {
      final texts = [
        for (final b in j['content'] as List)
          if (b['type'] == 'text') b['text'] as String,
      ];
      try {
        return jsonDecode(texts.last) as Map<String, dynamic>;
      } catch (_) {
        // Falls through to the single retry below.
      }
    }
    if (retry) {
      return _ask(
        model: model,
        system: system,
        messages: messages,
        schema: schema,
        effort: effort,
        retry: false,
      );
    }
    throw AiException(AiError.failed, 'stop_reason: $stop');
  }

  // ── Prompts ─────────────────────────────────────────────────────────────

  static String _household(Profile p) => [
    'Cooking for ${p.people}.',
    'What the household eats: ${_diet(p.diet)}.',
    if (p.everyAllergy.isNotEmpty)
      'ALLERGIES: ${p.everyAllergy.join(', ')}. Never use these or anything that contains them, not even as an option.',
    if (p.avoid.isNotEmpty) 'They never eat ${_avoid(p.avoid)}.',
    if (p.fasting)
      'Today is a fasting day: no grains, pulses, onion or garlic. Sabudana, potato, sweet potato, '
          'fruit, milk, curd, nuts and rock salt are fine.',
    if (p.health != HealthMode.none) 'The household ${_health(p.health)}.',
    'Spice level: ${['mild', 'medium', 'hot'][p.spice]}.',
    if (p.family.isNotEmpty) ...[
      'Everyone eats from the same pot, so the dish has to suit these people too. Say in a step what to take out or '
          'serve differently for one of them, where that helps:',
      for (final (i, f) in p.family.indexed) _person(i + 1, f),
    ],
  ].join('\n');

  /// Each language the way it is spoken at home, not the way it is translated.
  static String _lang(Profile p) => switch (p.lang) {
    'te' => 'Write all text the cook reads in simple, everyday Telugu (Telugu script).',
    'hi' => 'Write all text the cook reads in simple, everyday Hindi (Devanagari script), as spoken in a home kitchen.',
    'ta' => 'Write all text the cook reads in simple, everyday Tamil (Tamil script), as spoken in a home kitchen.',
    'kn' => 'Write all text the cook reads in simple, everyday Kannada (Kannada script), as spoken in a home kitchen.',
    _ => 'Write in simple, clear English.',
  };

  static String _diet(Diet d) => switch (d) {
    Diet.everything => 'eats everything, meat included',
    Diet.eggetarian => 'vegetarian, but eggs are fine',
    Diet.vegetarian => 'vegetarian: no meat, fish or egg; dairy is fine',
    Diet.vegan => 'vegan: no meat, fish, egg, dairy or honey',
    Diet.jain =>
      'Jain: no meat, fish, egg, honey, and nothing that grows underground '
          '(onion, garlic, potato, carrot, ginger, beetroot, radish)',
  };

  static String _health(HealthMode h) => switch (h) {
    HealthMode.none => '',
    HealthMode.highProtein => 'wants high-protein meals',
    HealthMode.lowCarb => 'wants low-carb meals',
    HealthMode.diabetic => 'needs diabetic-friendly meals: low sugar, low glycaemic load',
    HealthMode.light => 'wants light meals under about 350 kcal a serving',
  };

  static String _avoid(Set<String> ids) => ids.map((id) => ingredients[id]?.en.toLowerCase() ?? id).join(', ');

  /// People are described by what they need. Their names stay on the phone.
  static String _person(int n, Person f) => [
    'Person $n${f.child ? ' (a child)' : ''}',
    [
      if (f.diet != null) _diet(f.diet!),
      if (f.health != HealthMode.none) _health(f.health),
      if (f.allergies.isNotEmpty) 'ALLERGIC to ${f.allergies.join(', ')}',
      if (f.avoid.isNotEmpty) 'never eats ${_avoid(f.avoid)}',
      if (f.child) 'needs it mild',
    ].join('; '),
  ].where((e) => e.isNotEmpty).join(': ');

  static String _cookSystem(Profile p) =>
      '''
You are the cook inside CookGenie, a kitchen app used mostly by Indian families. You write recipes people can follow at the stove, often while the app reads each step aloud.

The household:
${_household(p)}

${_lang(p)} title_en is in English, title_local is the dish's own name in the language you write in, and ingredient names are in English.

A good recipe here:
- is cooked the way it is cooked in the region it comes from: Tamil dishes the Tamil way, Karnataka dishes the Karnataka way, and so on.
- is a dish that makes sense. If the ingredients don't all belong together, use the ones that do and list the others in not_used.
- uses mostly what they have. Salt, oil, turmeric, chilli powder, cumin, mustard seeds and pepper are always at home. Mark anything else they would need to buy as an ordinary ingredient so the app can add it to the shopping list.
- has steps of one to three short sentences with the flame level and what to look, smell or listen for. Mention a mistake to avoid where it matters. Give minutes only when a timer would help.
- is safe: chicken, egg, fish, rajma and similar foods are fully cooked, and it says how to tell.
Quantities are for ${p.people} servings. Nutrition and cost are per serving, with cost in Indian rupees at normal shop prices.''';

  // ── Recipes ─────────────────────────────────────────────────────────────

  static const _num = {'type': 'number'};
  static const _str = {'type': 'string'};
  static const _int = {'type': 'integer'};

  static Map<String, dynamic> _obj(Map<String, dynamic> props) => {
    'type': 'object',
    'properties': props,
    'required': props.keys.toList(),
    'additionalProperties': false,
  };

  static final recipeSchema = _obj({
    'title_en': _str,
    'title_local': _str,
    'cuisine': _str,
    'why_it_works': {'type': 'string', 'description': 'One or two sentences about the dish.'},
    'meals': {
      'type': 'array',
      'description': 'tiffin only when it still tastes good four hours after packing.',
      'items': {
        'type': 'string',
        'enum': ['breakfast', 'tiffin', 'lunch', 'snack', 'dinner'],
      },
    },
    'level': {
      'type': 'integer',
      'enum': [1, 2, 3],
      'description': '1 easy, 2 medium, 3 needs practice',
    },
    'prep_minutes': _int,
    'cook_minutes': _int,
    'looks_like': {
      'type': 'string',
      'enum': ['curry', 'dry', 'rice', 'flat', 'soup', 'glass', 'bowl'],
      'description': 'How it is served, for the drawing in the app. flat = dosa, roti, omelette.',
    },
    'color': {'type': 'string', 'description': 'Colour of the finished dish as RRGGBB hex.'},
    'ingredients': {
      'type': 'array',
      'items': _obj({
        'name': _str,
        'quantity': _num,
        'unit': {
          'type': 'string',
          'enum': ['g', 'ml', 'pc', 'tsp', 'tbsp'],
        },
        'optional': {'type': 'boolean'},
      }),
    },
    'steps': {
      'type': 'array',
      'items': _obj({
        'text': _str,
        'timer_minutes': {
          'type': ['integer', 'null'],
        },
      }),
    },
    'kcal': _num,
    'protein_g': _num,
    'carbs_g': _num,
    'fat_g': _num,
    'cost_inr': _num,
    'not_used': {'type': 'array', 'items': _str},
  });

  /// The model's JSON turned into an app recipe. Public so tests can check it.
  static Recipe recipeFrom(Map<String, dynamic> j, int people, [String lang = 'en']) {
    final ings = <RecipeIng>[
      for (final i in j['ingredients'] as List)
        if ((i['quantity'] as num) > 0)
          RecipeIng(
            findIngredient(i['name']),
            i['name'],
            (i['quantity'] as num).toDouble(),
            i['unit'],
            optional: i['optional'] == true,
          ),
    ];
    final steps = [
      for (final s in j['steps'] as List) RecipeStep(s['text'], (s['timer_minutes'] as num?)?.toInt()),
    ];
    if (ings.isEmpty || steps.isEmpty) {
      throw const AiException(AiError.failed, 'empty recipe');
    }
    final hex = RegExp(r'[0-9a-fA-F]{6}').firstMatch('${j['color']}')?[0] ?? 'C97A2B';
    final notUsed = (j['not_used'] as List).cast<String>();
    final meals = {for (final m in j['meals'] as List) ?Meal.values.asNameMap()[m]};
    double d(String k) => (j[k] as num).toDouble();
    return Recipe(
      id: 'ai_${newId()}',
      titles: {'en': j['title_en'], if (lang != 'en') lang: j['title_local']},
      cuisine: j['cuisine'],
      note: [j['why_it_works'], if (notUsed.isNotEmpty) '✕ ${notUsed.join(', ')}'].join('\n'),
      meals: meals.isEmpty ? {Meal.lunch, Meal.dinner} : meals,
      level: (j['level'] as num).toInt().clamp(1, 3),
      prep: (j['prep_minutes'] as num).toInt(),
      cook: (j['cook_minutes'] as num).toInt(),
      serves: people,
      form: DishForm.values.asNameMap()[j['looks_like']] ?? DishForm.bowl,
      color: 0xFF000000 | int.parse(hex, radix: 16),
      ings: ings,
      stepsIn: {'en': steps},
      fromAi: true,
      aiNutrition: Nutrition(d('kcal'), d('protein_g'), d('carbs_g'), d('fat_g')),
      aiCost: d('cost_inr'),
    );
  }

  Future<Recipe> inventRecipe({
    required Profile profile,
    required List<String> have,
    required List<String> useFirst,
    String wish = '',
  }) async {
    final j = await _ask(
      model: profile.model,
      system: _cookSystem(profile),
      schema: recipeSchema,
      effort: 'medium',
      messages: [
        {
          'role': 'user',
          'content': [
            'Create one recipe.',
            if (have.isNotEmpty) 'In the kitchen: ${have.join(', ')}.',
            if (useFirst.isNotEmpty) 'Going bad soon, so use these if they fit: ${useFirst.join(', ')}.',
            if (wish.trim().isNotEmpty) 'What they asked for: ${wish.trim()}',
          ].join('\n'),
        },
      ],
    );
    return recipeFrom(j, profile.people, profile.lang);
  }

  Future<Recipe> convertRecipe({
    required Profile profile,
    required Recipe recipe,
    required String style,
  }) async {
    final j = await _ask(
      model: profile.model,
      system: _cookSystem(profile),
      schema: recipeSchema,
      effort: 'medium',
      messages: [
        {
          'role': 'user',
          'content':
              'Rework this dish: $style\n'
              'Keep what makes it recognisable and explain the main changes in why_it_works.\n\n'
              '${jsonEncode({
                'title': recipe.en,
                'serves': recipe.serves,
                'ingredients': [for (final i in recipe.ings) '${i.qty} ${i.unit} ${i.name}'],
                'steps': [for (final s in recipe.steps('en')) s.full],
              })}',
        },
      ],
    );
    return recipeFrom(j, profile.people, profile.lang);
  }

  // ── Photos ──────────────────────────────────────────────────────────────

  static final _scanSchema = _obj({
    'items': {
      'type': 'array',
      'items': _obj({
        'name': {'type': 'string', 'description': 'Plain English name, no brand.'},
        'quantity': _num,
        'unit': {
          'type': 'string',
          'enum': ['g', 'kg', 'ml', 'l', 'pc'],
        },
        'sure': {'type': 'boolean', 'description': 'false when it is partly hidden or a guess'},
      }),
    },
  });

  static String mediaType(Uint8List b) {
    if (b.length > 3 && b[0] == 0x89 && b[1] == 0x50) return 'image/png';
    if (b.length > 11 && b[0] == 0x52 && b[8] == 0x57) return 'image/webp';
    if (b.length > 3 && b[0] == 0x47 && b[1] == 0x49) return 'image/gif';
    return 'image/jpeg';
  }

  Future<List<ScannedItem>> scanPhoto({
    required Profile profile,
    required Uint8List bytes,
    required bool bill,
  }) async {
    final j = await _ask(
      model: profile.model,
      system:
          'You read photos for a kitchen app used in India and list the food in them. '
          'List only food and drink. Never invent an item: leave out anything you cannot make out, '
          'and set sure to false when you are guessing.',
      schema: _scanSchema,
      effort: 'medium',
      messages: [
        {
          'role': 'user',
          'content': [
            {
              'type': 'image',
              'source': {'type': 'base64', 'media_type': mediaType(bytes), 'data': base64Encode(bytes)},
            },
            {
              'type': 'text',
              'text': bill
                  ? 'This is a grocery bill. List each food item with the amount bought. '
                        'Bills use short names (e.g. "TOOR DAL 1KG", "SM RICE 5K"); write the plain name.'
                  : 'This is a fridge, shelf or shopping bag. List the ingredients you can see with '
                        'an estimate of how much there is.',
            },
          ],
        },
      ],
    );
    return [
      for (final i in j['items'] as List)
        if ((i['quantity'] as num) > 0 && '${i['name']}'.trim().isNotEmpty)
          ScannedItem(
            Parsed(findIngredient(i['name']), i['name'], (i['quantity'] as num).toDouble(), i['unit']),
            i['sure'] == true,
          ),
    ];
  }

  // ── Chat ────────────────────────────────────────────────────────────────

  static final _chatSchema = _obj({
    'reply': _str,
    'shopping_items': {
      'type': 'array',
      'items': _str,
      'description':
          'Things worth buying for what you suggested, with amounts, like "tomato 500 g". Usually empty.',
    },
    'dish': {
      'type': 'string',
      'description': 'Name of the one dish you suggest cooking, or an empty string.',
    },
  });

  Future<ChatMsg> chat({
    required Profile profile,
    required List<ChatMsg> history,
    required List<String> have,
    required List<String> useFirst,
  }) async {
    var recent = history.length > 16 ? history.sublist(history.length - 16) : history;
    recent = recent.skipWhile((m) => !m.mine).toList();
    final j = await _ask(
      model: profile.model,
      system:
          '''
You are the Genie in CookGenie, a kitchen app used mostly by Indian families. You answer questions about cooking, ingredients, storage, leftovers and meal ideas, like a friend who cooks very well.

The household:
${_household(profile)}

In their kitchen now: ${have.isEmpty ? 'nothing added yet' : have.join(', ')}.
Use soon: ${useFirst.isEmpty ? 'nothing' : useFirst.join(', ')}.

${_lang(profile)} Keep replies short enough to read while cooking: usually two to five sentences, plain text with no markdown. If food may be unsafe to eat, say so clearly. For medical questions, suggest asking a doctor. If they ask about something unrelated to food or the kitchen, say briefly that you can only help in the kitchen.''',
      schema: _chatSchema,
      effort: 'low',
      messages: [
        for (final m in recent) {'role': m.mine ? 'user' : 'assistant', 'content': m.text},
      ],
    );
    return ChatMsg(
      false,
      j['reply'],
      shopping: (j['shopping_items'] as List).cast<String>(),
      dish: j['dish'],
    );
  }
}
