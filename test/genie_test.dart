import 'dart:convert';

import 'package:cookgenie/core/l10n.dart';
import 'package:cookgenie/data/recipes.dart';
import 'package:cookgenie/logic/genie.dart';
import 'package:cookgenie/models.dart';
import 'package:cookgenie/state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

PantryItem item(String id, String name, double qty, String unit, int days) =>
    PantryItem(ingId: id, name: name, qty: qty, unit: unit, expiry: addDays(dayOf(DateTime.now()), days));

Future<AppState> kitchen(String lang, {bool empty = false, Profile? profile}) async {
  final p = profile ?? Profile(onboarded: true, people: 4, lang: lang, budget: 9000);
  SharedPreferences.setMockInitialValues({
    'profile': jsonEncode(p.toJson()),
    if (!empty)
      'pantry': jsonEncode([
        for (final i in [
          item('spinach', 'Spinach', 400, 'g', 1),
          item('toor', 'Toor dal', 1, 'kg', 200),
          item('rice', 'Rice', 5, 'kg', 200),
          item('onion', 'Onion', 1, 'kg', 20),
          item('tomato', 'Tomato', 1, 'kg', 3),
          item('potato', 'Potato', 1, 'kg', 20),
          item('green_chilli', 'Green chilli', 100, 'g', 8),
          item('garlic', 'Garlic', 100, 'g', 30),
          item('egg', 'Egg', 8, 'pc', 12),
          item('milk', 'Milk', 1, 'l', 2),
          item('paneer', 'Paneer', 200, 'g', -1),
        ])
          i.toJson(),
      ]),
  });
  return AppState(await SharedPreferences.getInstance());
}

Recipe rec(String id) => builtInRecipes.firstWhere((r) => r.id == id);

/// What the answer must contain. "@" stands for dishes, "-" for no answer.
const questions = <String, List<(String, String)>>{
  'en': [
    ('Can I freeze cooked rajma?', '-'),
    ('What can I cook now?', '@You have everything'),
    ('what can I make with tomato and potato', '@'),
    ('What can I do with spinach?', '@'),
    ('quick breakfast', '@'),
    ('What can I make for a school lunchbox?', '@'),
    ('Dinner without onion and garlic', '@'),
    ('biryani recipes', '@'),
    ('Kerala dishes', '@'),
    ('breakfast from Karnataka', '@'),
    ('chicken curry', '@'),
    ('something sweet', '@'),
    ('high protein dinner under 30 minutes', '@'),
    ('My curry is too salty. What now?', 'without salt'),
    ('the sambar is too spicy', 'jaggery'),
    ('my rice became sticky', 'wide plate'),
    ('dal burnt at the bottom', "don't stir"),
    ('Idli batter did not ferment', 'warm place'),
    ('milk curdled', 'paneer'),
    ('gravy is watery', 'without a lid'),
    ('How long does cooked dal keep in the fridge?', '2 days'),
    ('how long does sambar last', '2 days'),
    ('how long do tomatoes keep', '7 days'),
    ('how many days can I store rice', '9 months'),
    ('What should I use first?', 'spinach (tomorrow)'),
    ('what is expiring', 'paneer'),
    ('What can I use instead of curd?', 'lemon'),
    ('I have no tamarind', 'Lemon juice'),
    ('How do I make masala dosa?', '@minutes'),
    ('What do I need for paneer butter masala?', '@still need'),
    ('Do I have eggs?', 'you have 8'),
    ('how much rice is left', '5 kg'),
    ('do I have coconut', 'There is no coconut'),
    ('what is on my shopping list', 'empty'),
    ('What is planned for tomorrow?', '@tomorrow'),
    ('how much did I spend this month', '₹0'),
    ('when will my gas cylinder finish', 'connected'),
    ('next festival', '@'),
    ('what do we make for Ugadi', '@Ugadi'),
    ('calories in idli', '@kcal'),
    ('protein in egg', 'g protein'),
    ('hello', 'Ask me'),
    ('Is tomato good for pregnancy?', '-'),
    ('What is the weather today?', '-'),
    ('Who invented the samosa', '-'),
    ('why does my paneer crumble', '-'),
    ('tell me a joke', '-'),
  ],
  'te': [
    ('వండిన పప్పు ఫ్రీజర్లో పెట్టవచ్చా?', '-'),
    ('ఇప్పుడు ఏం వండాలి?', '@అన్నీ ఉన్నాయి'),
    ('టమాటాతో ఏం చేయవచ్చు?', '@'),
    ('పాలకూర తో ఏం చేయవచ్చు?', '@'),
    ('రేపు ఉదయం టిఫిన్ ఏం చేయాలి', '@'),
    ('స్కూల్ లంచ్ బాక్స్‌కు ఏం చేయవచ్చు?', '@'),
    ('ఉల్లిపాయ లేకుండా వంట', '@'),
    ('కూరలో ఉప్పు ఎక్కువైంది. ఏం చేయాలి?', 'ఉప్పు లేకుండా'),
    ('కూర మాడిపోయింది', 'మంట ఆపండి'),
    ('ముందు ఏవి వాడాలి?', '@పాలకూర'),
    ('వండిన పప్పు ఫ్రిజ్‌లో ఎన్ని రోజులు ఉంటుంది?', '2 రోజులు'),
    ('పాలు ఎన్ని రోజులు నిల్వ ఉంటాయి', '3 రోజులు'),
    ('ముందు వాడాల్సినవి ఏవి', 'పాలకూర'),
    ('పెరుగు బదులు ఏం వాడాలి', 'నిమ్మరసం'),
    ('గుత్తి వంకాయ ఎలా చేయాలి', '@నిమిషాలు'),
    ('గుడ్లు ఉన్నాయా', '8'),
    ('ఏం కొనాలి', 'ఖాళీ'),
    ('ఈ నెల ఎంత ఖర్చు అయింది', '₹0'),
    ('తదుపరి పండుగ ఏది', '@'),
    ('em vandali ippudu', '@'),
  ],
  'hi': [
    ('पकी दाल फ्रीजर में रख सकते हैं?', '-'),
    ('अभी क्या बनाऊँ?', '@'),
    ('टमाटर और आलू से क्या बना सकते हैं', '@'),
    ('नाश्ते में क्या बनाएँ', '@'),
    ('बिना प्याज़ के सब्ज़ी', '@'),
    ('सब्ज़ी में नमक ज़्यादा हो गया', 'बिना'),
    ('दूध फट गया', 'पनीर'),
    ('पकी दाल फ्रिज में कितने दिन रहती है', '2'),
    ('क्या जल्दी खराब होने वाला है', 'पालक'),
    ('दही की जगह क्या डालूँ', 'नींबू'),
    ('छोले भटूरे कैसे बनाते हैं', '@'),
    ('अंडे हैं क्या', '8'),
    ('अगला त्योहार कौन सा है', '@'),
  ],
  'ta': [
    ('சமைத்த பருப்பை ஃப்ரீசரில் வைக்கலாமா?', '-'),
    ('இப்போ என்ன சமைக்கலாம்?', '@'),
    ('தக்காளியில் என்ன செய்யலாம்', '@'),
    ('காலை உணவுக்கு என்ன செய்யலாம்', '@'),
    ('வெங்காயம் இல்லாமல் சமையல்', '@'),
    ('குழம்பில் உப்பு அதிகமாகிவிட்டது', 'உப்பு'),
    ('பால் எத்தனை நாள் கெடாமல் இருக்கும்', '3'),
    ('முதலில் பயன்படுத்த வேண்டியது என்ன', 'கீரை'),
    ('தயிருக்கு பதிலாக என்ன சேர்க்கலாம்', 'எலுமிச்சை'),
    ('மசாலா தோசை எப்படி செய்வது', '@'),
    ('முட்டை இருக்கா', '8'),
  ],
  'kn': [
    ('ಬೇಯಿಸಿದ ಬೇಳೆ ಫ್ರೀಜರ್ನಲ್ಲಿ ಇಡಬಹುದೇ?', '-'),
    ('ಈಗ ಏನು ಮಾಡಲಿ?', '@'),
    ('ಟೊಮೆಟೊದಿಂದ ಏನು ಮಾಡಬಹುದು', '@'),
    ('ಬೆಳಗ್ಗೆ ತಿಂಡಿಗೆ ಏನು ಮಾಡಲಿ', '@'),
    ('ಈರುಳ್ಳಿ ಇಲ್ಲದೆ ಅಡುಗೆ', '@'),
    ('ಸಾರಿನಲ್ಲಿ ಉಪ್ಪು ಹೆಚ್ಚಾಗಿದೆ', 'ಉಪ್ಪು'),
    ('ಹಾಲು ಎಷ್ಟು ದಿನ ಇರುತ್ತದೆ', '3'),
    ('ಮೊದಲು ಬಳಸಬೇಕಾದದ್ದು ಯಾವುದು', 'ಪಾಲಕ್'),
    ('ಮೊಸರಿನ ಬದಲು ಏನು ಹಾಕಲಿ', 'ನಿಂಬೆ'),
    ('ಮಸಾಲೆ ದೋಸೆ ಮಾಡುವುದು ಹೇಗೆ', '@'),
    ('ಮೊಟ್ಟೆ ಇದೆಯಾ', '8'),
  ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final MapEntry(key: lang, value: list) in questions.entries) {
    test('answers without AI: $lang', () async {
      final app = await kitchen(lang), wrong = <String>[];
      for (final (q, want) in list) {
        final a = genieAnswer(q, app);
        final got = a == null ? 'nothing' : '${a.text.replaceAll('\n', ' / ')} ${a.dishes}';
        if (const bool.fromEnvironment('SHOW')) debugPrint('$q\n    $got');
        final ok = want == '-'
            ? a == null
            : a != null && a.free && (!want.startsWith('@') || a.dishes.isNotEmpty) && a.text.contains(want.replaceFirst('@', ''));
        if (!ok) wrong.add('$q\n    wanted "$want", got $got');
      }
      expect(wrong, isEmpty, reason: wrong.join('\n'));
    });

    test('the questions offered on the page have answers: $lang', () async {
      final app = await kitchen(lang);
      final spinach = app.pantry.first.label(lang).toLowerCase();
      String ask(String en, [List<Object> args = const []]) => trIn(lang, en, telugu[en]!, args);
      ChatMsg? get(String en, [List<Object> args = const []]) => genieAnswer(ask(en, args), app);
      expect(get('What can I cook now?')!.dishes, isNotEmpty);
      final with_ = get('What can I do with {0}?', [spinach])!;
      expect(with_.dishes, isNotEmpty);
      for (final id in with_.dishes) {
        expect(rec(id).ings.any((i) => i.ingId == 'spinach'), isTrue, reason: id);
      }
      final first = get('What should I use first?')!;
      expect(first.text.toLowerCase(), contains(spinach));
      expect(first.dishes, isNotEmpty);
      expect(get('How long does cooked dal keep in the fridge?')!.text, contains('2'));
      expect(get('My curry is too salty. What now?')!.text, isNotEmpty);
      expect(get('What can I make for a school lunchbox?')!.dishes, isNotEmpty);
    });
  }
}

/// The questions on the Genie page, in Telugu.
const telugu = {
  'What can I cook now?': 'ఇప్పుడు ఏం వండవచ్చు?',
  'What can I do with {0}?': '{0} తో ఏం చేయవచ్చు?',
  'What should I use first?': 'ముందు ఏవి వాడాలి?',
  'How long does cooked dal keep in the fridge?': 'వండిన పప్పు ఫ్రిజ్‌లో ఎన్ని రోజులు ఉంటుంది?',
  'My curry is too salty. What now?': 'కూరలో ఉప్పు ఎక్కువైంది. ఏం చేయాలి?',
  'What can I make for a school lunchbox?': 'స్కూల్ లంచ్ బాక్స్‌కు ఏం చేయవచ్చు?',
};
