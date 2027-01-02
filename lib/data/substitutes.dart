/// Swaps that work in Indian kitchens, available without the internet.
/// id → [(English, Telugu, catalogue id of the swap or null)]
const Map<String, List<(String, String, String?)>> substitutes = {
  'tomato': [
    ('Tamarind water, 1 tbsp for each tomato', 'ఒక టమాటాకు ఒక టేబుల్ స్పూన్ చింతపండు రసం', 'tamarind'),
    (
      'Curd, 2 tbsp for each tomato, stirred in on a low flame',
      'ఒక టమాటాకు రెండు చెంచాల పెరుగు, సన్నని మంటపై కలపండి',
      'curd',
    ),
  ],
  'onion': [
    ('Grated cabbage, cooked until golden', 'క్యాబేజీ తురుము, బంగారు రంగు వచ్చే వరకు వేయించండి', 'cabbage'),
    ('A pinch of asafoetida for the aroma', 'వాసన కోసం చిటికెడు ఇంగువ', 'hing'),
  ],
  'garlic': [('A pinch of asafoetida', 'చిటికెడు ఇంగువ', 'hing')],
  'ginger': [('Dry ginger powder, ¼ tsp for 1 inch', 'ఒక అంగుళం అల్లానికి పావు టీస్పూన్ శొంఠి పొడి', null)],
  'tamarind': [
    ('Lemon juice, added off the heat', 'నిమ్మరసం, మంట ఆపాక వేయండి', 'lemon'),
    ('Raw mango, cooked with the dish', 'పచ్చి మామిడికాయ, కూరతో ఉడికించండి', 'raw_mango'),
    ('Extra tomato', 'ఎక్కువ టమాటా', 'tomato'),
  ],
  'lemon': [
    ('Tamarind water, 1 tsp for half a lemon', 'సగం నిమ్మకాయకు ఒక టీస్పూన్ చింతపండు రసం', 'tamarind'),
    ('Sour curd', 'పుల్లటి పెరుగు', 'curd'),
  ],
  'curd': [
    (
      'Milk with a teaspoon of lemon, rested ten minutes',
      'పాలలో ఒక టీస్పూన్ నిమ్మరసం వేసి పది నిమిషాలు ఉంచండి',
      'milk',
    ),
    (
      'Blended soaked cashews with lemon (no dairy)',
      'నానబెట్టిన జీడిపప్పు ముద్ద, నిమ్మరసం (పాలు లేకుండా)',
      'cashew',
    ),
  ],
  'milk': [
    ('Thin coconut milk', 'పలుచటి కొబ్బరి పాలు', 'coconut'),
    ('Soaked oats or almonds, blended and strained', 'నానబెట్టిన ఓట్స్ లేదా బాదం రుబ్బి వడకట్టండి', 'oats'),
  ],
  'cream': [
    ('Milk with a spoon of cashew paste', 'పాలలో ఒక చెంచా జీడిపప్పు ముద్ద', 'cashew'),
    ('Whisked thick curd, added off the heat', 'చిక్కటి పెరుగు, మంట ఆపాక కలపండి', 'curd'),
  ],
  'butter': [
    ('Ghee, a little less than the butter', 'నెయ్యి, వెన్న కంటే కొంచెం తక్కువ', 'ghee'),
    ('Cooking oil', 'నూనె', 'oil'),
  ],
  'ghee': [('Butter', 'వెన్న', 'butter'), ('Cooking oil', 'నూనె', 'oil')],
  'paneer': [
    ('Tofu, pressed dry', 'నీరు పిండిన టోఫు', 'tofu'),
    ('Boiled potato cubes', 'ఉడికించిన బంగాళాదుంప ముక్కలు', 'potato'),
    ('Soya chunks, soaked and squeezed', 'నానబెట్టి పిండిన మీల్ మేకర్', 'soya'),
  ],
  'tofu': [('Paneer', 'పనీర్', 'paneer'), ('Soya chunks', 'మీల్ మేకర్', 'soya')],
  'egg': [
    (
      'For batter: 3 tbsp besan mixed with water for each egg',
      'ఒక గుడ్డుకు మూడు చెంచాల శనగపిండి నీటిలో కలపండి',
      'besan',
    ),
    ('For scrambles: crumbled paneer or tofu', 'పొరటుకు పనీర్ లేదా టోఫు తురుము', 'paneer'),
  ],
  'toor': [
    (
      'Moong dal; it cooks faster, so use less water',
      'పెసరపప్పు, త్వరగా ఉడుకుతుంది కాబట్టి తక్కువ నీళ్ళు',
      'moong',
    ),
    ('Masoor dal', 'ఎర్ర పప్పు', 'masoor'),
  ],
  'moong': [
    ('Masoor dal', 'ఎర్ర పప్పు', 'masoor'),
    ('Toor dal, cooked longer', 'కందిపప్పు, ఎక్కువసేపు ఉడికించండి', 'toor'),
  ],
  'chickpea': [('Black chana', 'నల్ల శనగలు', 'black_chana'), ('Rajma', 'రాజ్మా', 'rajma')],
  'rajma': [('Chickpeas or black chana', 'శనగలు', 'chickpea')],
  'rice': [
    ('Foxtail millet, same amount', 'కొర్రలు, అంతే కొలత', 'foxtail'),
    ('Broken wheat or rava', 'గోధుమ రవ్వ', 'rava'),
  ],
  'rava': [('Vermicelli', 'సేమియా', 'semiya'), ('Oats, roasted first', 'వేయించిన ఓట్స్', 'oats')],
  'atta': [
    (
      'Half ragi flour, half rice flour (no gluten)',
      'సగం రాగి పిండి, సగం బియ్యప్పిండి (గ్లూటెన్ లేకుండా)',
      'ragi',
    ),
  ],
  'coconut': [
    ('Ground peanuts', 'వేరుశనగ పొడి', 'peanut'),
    ('Roasted sesame', 'వేయించిన నువ్వులు', 'sesame'),
  ],
  'peanut': [('Roasted chana dal', 'వేయించిన శనగపప్పు', 'chana_dal'), ('Cashews', 'జీడిపప్పు', 'cashew')],
  'cashew': [
    ('Soaked almonds, peeled', 'నానబెట్టి తొక్క తీసిన బాదం', 'almond'),
    ('Peanuts', 'వేరుశనగ', 'peanut'),
  ],
  'sugar': [
    ('Jaggery, same amount', 'బెల్లం, అంతే కొలత', 'jaggery'),
    ('Blended dates', 'ఖర్జూరం ముద్ద', 'dates'),
  ],
  'jaggery': [('Sugar, a little less', 'పంచదార, కొంచెం తక్కువ', 'sugar')],
  'green_chilli': [
    ('Chilli powder, ¼ tsp for each chilli', 'ఒక మిర్చికి పావు టీస్పూన్ కారం', 'chilli_powder'),
    ('Crushed black pepper', 'మిరియాల పొడి', 'pepper'),
  ],
  'coriander': [
    ('Mint, half the amount', 'పుదీనా, సగం కొలత', 'mint'),
    ('Curry leaves', 'కరివేపాకు', 'curry_leaf'),
  ],
  'curry_leaf': [('Coriander leaves at the end', 'చివర్లో కొత్తిమీర', 'coriander')],
  'garam_masala': [('Crushed clove, cinnamon and cardamom', 'దంచిన లవంగం, దాల్చినచెక్క, యాలకులు', 'clove')],
  'sambar_powder': [
    (
      'Coriander powder, chilli powder and a pinch of fenugreek',
      'ధనియాల పొడి, కారం, చిటికెడు మెంతి పొడి',
      'coriander_powder',
    ),
  ],
  'rasam_powder': [
    ('Crushed pepper, cumin and coriander powder', 'దంచిన మిరియాలు, జీలకర్ర, ధనియాల పొడి', 'pepper'),
  ],
  'spinach': [
    ('Fenugreek leaves, use half', 'మెంతికూర, సగం కొలత', 'methi'),
    ('Gongura, and leave out the tamarind', 'గోంగూర, చింతపండు వేయకండి', 'gongura'),
  ],
  'soy_sauce': [('Salt with a little tamarind and jaggery', 'ఉప్పు, కొద్దిగా చింతపండు, బెల్లం', 'salt')],
  'chicken': [
    ('Soya chunks', 'మీల్ మేకర్', 'soya'),
    ('Paneer or mushroom', 'పనీర్ లేదా పుట్టగొడుగులు', 'paneer'),
  ],
  'fish': [
    ('Boiled eggs', 'ఉడికించిన గుడ్లు', 'egg'),
    ('Raw banana or brinjal', 'అరటికాయ లేదా వంకాయ', 'brinjal'),
  ],
  'capsicum': [('French beans', 'బీన్స్', 'beans')],
  'brinjal': [('Ivy gourd', 'దొండకాయ', 'ivy_gourd'), ('Okra', 'బెండకాయ', 'okra')],
};
