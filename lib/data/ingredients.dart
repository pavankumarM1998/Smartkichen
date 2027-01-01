/// The ingredient catalogue: everything the app knows without the internet.
///
/// One line per ingredient:
/// id | English | Telugu | category | unit | shelf days | ₹ per kg/litre |
/// kcal | protein | carbs | fat (per 100 g) | grams per piece | density |
/// tags | other names
///
/// Prices are typical Indian retail prices and are only used for estimates.
/// Tags: root (avoided in Jain cooking), meat, fish, shellfish, egg, dairy,
/// gluten, nuts, peanut, soy, sesame, mustard, honey, sweet,
/// cooked (leftovers, never bought),
/// fast (usually allowed on fasting days), staple (assumed to be at home),
/// sA-B (in season from month A to month B).
library;

import 'names.dart';

enum FoodCat { veg, fruit, dairy, grain, pulse, spice, other }

class Ing {
  final String id, en, te, unit;
  final FoodCat cat;
  final int shelfDays;
  final double price, kcal, protein, carbs, fat, gramsPerPiece, density;
  final Set<String> tags;
  final List<String> aliases;
  final int? seasonFrom, seasonTo;

  const Ing._(
    this.id,
    this.en,
    this.te,
    this.cat,
    this.unit,
    this.shelfDays,
    this.price,
    this.kcal,
    this.protein,
    this.carbs,
    this.fat,
    this.gramsPerPiece,
    this.density,
    this.tags,
    this.aliases,
    this.seasonFrom,
    this.seasonTo,
  );

  factory Ing.parse(String line) {
    final p = line.split('|').map((e) => e.trim()).toList();
    if (p.length != 15) throw FormatException('Bad ingredient line: $line');
    double n(int i, [double d = 0]) => p[i].isEmpty ? d : double.parse(p[i]);
    final tags = p[13].split(' ').where((e) => e.isNotEmpty).toSet();
    int? from, to;
    for (final t in tags) {
      final m = RegExp(r'^s(\d+)-(\d+)$').firstMatch(t);
      if (m != null) {
        from = int.parse(m[1]!);
        to = int.parse(m[2]!);
      }
    }
    return Ing._(
      p[0],
      p[1],
      p[2],
      FoodCat.values.byName(p[3]),
      p[4],
      int.parse(p[5]), //
      n(6),
      n(7),
      n(8),
      n(9),
      n(10),
      n(11, 100),
      n(12, 1),
      tags,
      p[14].split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
      from,
      to,
    );
  }

  bool get staple => tags.contains('staple');

  bool inSeason(int month) {
    final a = seasonFrom, b = seasonTo;
    if (a == null || b == null) return false;
    return a <= b ? month >= a && month <= b : month >= a || month <= b;
  }

  String name(String lang) => switch (lang) {
    'en' => en,
    'te' => te,
    _ => _otherNames[id]?[lang]?.first ?? en,
  };

  /// Every way to say it, in all languages.
  Iterable<String> get allNames => [
    en, te, ...aliases, //
    for (final l in (_otherNames[id] ?? const <String, List<String>>{}).values) ...l,
  ];
}

final Map<String, Ing> ingredients = {
  for (final l in _raw.trim().split('\n'))
    if (l.trim().isNotEmpty) l.split('|').first.trim(): Ing.parse(l),
};

final Map<String, Map<String, List<String>>> _otherNames = {
  for (final l in ingredientNames.trim().split('\n'))
    if (l.split('|') case [final id, final hi, final ta, final kn])
      id: {'hi': hi.split(','), 'ta': ta.split(','), 'kn': kn.split(',')},
};

const _raw = '''
onion|Onion|ఉల్లిపాయ|veg|g|30|35|40|1.1|9.3|0.1|100||root|onions,pyaz,ulli,ullipaya,ఉల్లి,ఉల్లిపాయలు,ఉల్లిగడ్డ
tomato|Tomato|టమాటా|veg|g|7|35|18|0.9|3.9|0.2|90||fast|tomatoes,tamatar,tamata,టమాటాలు,టమాట
potato|Potato|బంగాళాదుంప|veg|g|25|30|77|2|17|0.1|120||root fast|potatoes,aloo,alu,bangaladumpa,ఆలూ,ఆలుగడ్డ,బంగాళాదుంపలు
brinjal|Brinjal|వంకాయ|veg|g|5|45|25|1|6|0.2|60||s10-3|eggplant,aubergine,baingan,vankaya,వంకాయలు,brinjals
okra|Okra|బెండకాయ|veg|g|4|50|33|1.9|7.5|0.2|12||s3-9|ladies finger,lady finger,ladyfinger,bhindi,bendakaya,బెండకాయలు
spinach|Spinach|పాలకూర|veg|g|3|60|23|2.9|3.6|0.4|200||s10-3|palak,palakura,palakoora
carrot|Carrot|క్యారెట్|veg|g|14|50|41|0.9|9.6|0.2|70||root s11-3|carrots,gajar,క్యారెట్లు
beans|French beans|బీన్స్|veg|g|5|80|31|1.8|7|0.2|6||s10-3|bean,green beans,french bean
cabbage|Cabbage|క్యాబేజీ|veg|g|14|30|25|1.3|5.8|0.1|700||s11-3|patta gobi,క్యాబేజి
cauliflower|Cauliflower|కాలీఫ్లవర్|veg|g|5|45|25|1.9|5|0.3|600||s11-2|gobi,gobhi,phool gobi
bottle_gourd|Bottle gourd|సొరకాయ|veg|g|10|30|15|0.6|3.4|0.1|800||fast s3-9|lauki,dudhi,sorakaya,anapakaya,ఆనపకాయ
ridge_gourd|Ridge gourd|బీరకాయ|veg|g|5|50|20|1.2|4.4|0.2|200||s4-10|turai,beerakaya,beera
bitter_gourd|Bitter gourd|కాకరకాయ|veg|g|6|50|17|1|3.7|0.2|80||s4-9|karela,kakarakaya
ivy_gourd|Ivy gourd|దొండకాయ|veg|g|6|50|18|1.2|3.1|0.1|12||s4-10|tindora,dondakaya,dondakayalu,దొండకాయలు
drumstick|Drumstick|మునగకాయ|veg|pc|7|100|37|2.1|8.5|0.2|50||s3-8|drumsticks,munagakaya,mulakkada,ములక్కాడ,moringa
capsicum|Capsicum|క్యాప్సికం|veg|g|7|80|26|1|6|0.3|100|||bell pepper,shimla mirch,capsicums
peas|Green peas|పచ్చి బఠానీ|veg|g|5|90|81|5.4|14|0.4|1||s12-3|matar,batani,pea,బఠానీ
cucumber|Cucumber|కీరదోస|veg|g|7|40|15|0.7|3.6|0.1|200||fast s3-8|cucumbers,kheera,keera,దోసకాయ
beetroot|Beetroot|బీట్‌రూట్|veg|g|14|45|43|1.6|9.6|0.2|100||root s11-3|beet,beets,బీట్రూట్
pumpkin|Pumpkin|గుమ్మడికాయ|veg|g|20|35|26|1|6.5|0.1|1500||fast|kaddu,gummadikaya
sweet_potato|Sweet potato|చిలగడదుంప|veg|g|14|50|86|1.6|20|0.1|130||root fast s11-3|sweet potatoes,shakarkand,chilagadadumpa
radish|Radish|ముల్లంగి|veg|g|7|40|16|0.7|3.4|0.1|150||root s11-2|mooli,mullangi
mushroom|Mushroom|పుట్టగొడుగులు|veg|g|4|250|22|3.1|3.3|0.3|15||root|mushrooms,puttagodugulu
corn|Sweet corn|మొక్కజొన్న|veg|g|4|60|86|3.3|19|1.4|150||s7-10|maize,mokkajonna,corn cob,స్వీట్ కార్న్
green_chilli|Green chilli|పచ్చిమిర్చి|veg|g|10|80|40|2|9|0.2|4||fast|green chillies,green chili,chillies,hari mirch,pachimirchi,మిర్చి
ginger|Ginger|అల్లం|veg|g|21|160|80|1.8|18|0.8|30||root fast|adrak,allam
garlic|Garlic|వెల్లుల్లి|veg|g|40|200|149|6.4|33|0.5|4||root|lehsun,vellulli,garlic cloves
curry_leaf|Curry leaves|కరివేపాకు|veg|g|7|120|108|6|19|1|0.3||fast|curry leaf,kadi patta,karivepaku
coriander|Coriander leaves|కొత్తిమీర|veg|g|4|120|23|2.1|3.7|0.5|50||fast|cilantro,dhania leaves,kothimeera,kothmir,coriander
mint|Mint|పుదీనా|veg|g|4|150|44|3.3|8.4|0.7|50|||pudina,mint leaves
methi|Fenugreek leaves|మెంతికూర|veg|g|3|80|49|4.4|6|0.9|150||s10-3|methi leaves,menthikura
gongura|Gongura|గోంగూర|veg|g|3|60|49|1|11|0.6|150||s6-12|sorrel leaves,sorrel
banana|Banana|అరటిపండు|fruit|pc|5|55|89|1.1|23|0.3|110||fast|bananas,kela,arati pandu,aratipandu,అరటిపండ్లు
apple|Apple|యాపిల్|fruit|pc|21|180|52|0.3|14|0.2|170||fast s8-1|apples,seb,ఆపిల్
mango|Mango|మామిడిపండు|fruit|pc|5|110|60|0.8|15|0.4|250||fast s4-7|mangoes,mangos,aam,mamidi pandu,మామిడి
raw_mango|Raw mango|మామిడికాయ|fruit|pc|10|70|44|0.7|10|0.1|200||s3-6|green mango,mamidikaya,kairi
lemon|Lemon|నిమ్మకాయ|fruit|pc|21|110|29|1.1|9|0.3|40||fast|lemons,lime,limes,nimbu,nimmakaya,నిమ్మకాయలు
orange|Orange|నారింజ|fruit|pc|14|90|47|0.9|12|0.1|150||fast s11-3|oranges,santra,narinja,kamala,కమలా
papaya|Papaya|బొప్పాయి|fruit|g|5|45|43|0.5|11|0.3|900||fast|boppayi
guava|Guava|జామపండు|fruit|pc|5|70|68|2.6|14|1|120||fast s9-1|guavas,jama,jamakaya,జామకాయ,amrud
pomegranate|Pomegranate|దానిమ్మ|fruit|pc|18|180|83|1.7|19|1.2|220||fast s9-2|anar,danimma
watermelon|Watermelon|పుచ్చకాయ|fruit|g|8|25|30|0.6|8|0.2|3000||fast s2-6|tarbuj,puchakaya
grapes|Grapes|ద్రాక్ష|fruit|g|6|110|69|0.7|18|0.2|5||fast s1-4|grape,draksha,angoor
coconut|Coconut|కొబ్బరి|fruit|pc|14|80|354|3.3|15|33|250|0.35|fast|kobbari,nariyal,grated coconut,కొబ్బరికాయ
milk|Milk|పాలు|dairy|ml|3|62|62|3.2|4.8|3.3|||dairy fast|paalu,doodh,palu
curd|Curd|పెరుగు|dairy|g|5|75|61|3.5|4.7|3.3|||dairy fast|yogurt,yoghurt,dahi,perugu
paneer|Paneer|పనీర్|dairy|g|7|420|296|19|4|23|||dairy fast|cottage cheese
butter|Butter|వెన్న|dairy|g|60|600|717|0.9|0.1|81|||dairy fast|makhan,venna
ghee|Ghee|నెయ్యి|dairy|g|270|650|880|0|0|99||0.92|dairy fast|neyyi
cheese|Cheese|చీజ్|dairy|g|45|550|350|22|2|28|20||dairy|cheese slices,cheddar,mozzarella
cream|Fresh cream|క్రీమ్|dairy|ml|10|280|215|2.5|4|21|||dairy fast|malai,meegada,మీగడ
egg|Egg|గుడ్డు|dairy|pc|21|130|143|12.6|0.7|9.5|50||egg|eggs,anda,guddu,gudlu,గుడ్లు,కోడిగుడ్లు
rice|Rice|బియ్యం|grain|g|270|60|360|7|79|0.6||0.85||biyyam,chawal,basmati,sona masoori,basmati rice,రైస్
rava|Rava (sooji)|బొంబాయి రవ్వ|grain|g|90|50|360|12|73|1||0.7|gluten|sooji,suji,semolina,upma rava,రవ్వ
broken_wheat|Broken wheat|గోధుమ రవ్వ|grain|g|120|70|342|12|76|1.5||0.75|gluten|dalia,daliya,bulgur,lapsi,godhuma rava
poha|Poha|అటుకులు|grain|g|120|60|350|6.6|77|1.2||0.35||flattened rice,atukulu,aval,beaten rice
atta|Wheat flour|గోధుమ పిండి|grain|g|90|45|340|12|72|1.7||0.5|gluten|wheat flour,godhuma pindi,whole wheat flour,గోధుమపిండి
maida|Maida|మైదా|grain|g|120|45|364|10|76|1||0.5|gluten|all purpose flour,plain flour
besan|Besan|శనగపిండి|grain|g|120|100|387|22|58|6.7||0.45||gram flour,chickpea flour,senagapindi
rice_flour|Rice flour|బియ్యప్పిండి|grain|g|120|55|366|6|80|1.4||0.6||biyyam pindi,biyyapindi
oats|Oats|ఓట్స్|grain|g|150|180|380|13|67|6.5||0.4||rolled oats,oatmeal
ragi|Ragi flour|రాగి పిండి|grain|g|90|70|336|7.3|72|1.3||0.5||finger millet,ragulu,రాగులు,ragi
jowar|Jowar flour|జొన్న పిండి|grain|g|90|60|349|10|73|1.9||0.5||jowar,sorghum flour,sorghum,jonna pindi,jonnalu,జొన్నలు
foxtail|Foxtail millet|కొర్రలు|grain|g|180|110|351|11|63|4||0.85||korralu,millet,kangni
semiya|Vermicelli|సేమియా|grain|g|180|90|350|11|72|1||0.45|gluten|semiya,sevai,vermicelli noodles
bread|Bread|బ్రెడ్|grain|pc|5|110|265|9|49|3.2|28||gluten|bread slices,brown bread
pav|Pav buns|పావ్|grain|pc|3|90|275|9|52|3.6|40||gluten|pav,pav bhaji buns,bun,buns
sabudana|Sago (sabudana)|సగ్గుబియ్యం|grain|g|240|90|350|0.2|87|0.1||0.75|fast|sabudana,sago,saggubiyyam,tapioca pearls
pasta|Pasta|పాస్తా|grain|g|365|160|355|12|73|1.5||0.4|gluten|macaroni,penne,spaghetti
chapati|Cooked chapati|చపాతీ|grain|pc|2|180|300|9|50|7|40||gluten cooked|roti,rotis,chapatis,leftover roti,చపాతీలు
cooked_rice|Cooked rice|అన్నం|grain|g|1|25|130|2.7|28|0.3||0.7|cooked|leftover rice,annam
cooked_dal|Leftover dal|మిగిలిన పప్పు|other|g|2|40|85|5|12|2||1|cooked|cooked dal
cooked_curry|Leftover vegetable curry|మిగిలిన కూర|other|g|2|60|90|2.5|10|5||1|cooked|leftover curry,leftover sabzi
cooked_chicken|Leftover chicken|మిగిలిన చికెన్|other|g|2|300|170|18|3|10||1|cooked meat|cooked chicken
cooked_idli|Leftover idlis|మిగిలిన ఇడ్లీలు|other|pc|2|120|130|4.2|27|0.4|45||cooked|leftover idli
cooked_dish|Leftovers|మిగిలిన వంట|other|g|2|60|130|3.5|18|5||1|cooked|leftover
toor|Toor dal|కందిపప్పు|pulse|g|240|160|343|22|63|1.5||0.85||tur dal,arhar,kandipappu,kandi pappu,pigeon pea
moong|Moong dal|పెసరపప్పు|pulse|g|240|130|347|24|59|1.2||0.85||pesara pappu,pesarapappu,yellow moong
green_moong|Green gram|పెసలు|pulse|g|270|120|347|24|63|1.2||0.85||pesalu,whole moong,green moong
chana_dal|Chana dal|శనగపప్పు|pulse|g|240|100|360|21|60|5||0.85||senagapappu,sanaga pappu,bengal gram
urad|Urad dal|మినపప్పు|pulse|g|240|140|341|25|59|1.6||0.85||minapappu,black gram
black_urad|Whole black urad|మినుములు|pulse|g|270|140|341|25|59|1.6||0.85||sabut urad,kali dal,whole urad,minumulu
roasted_chana|Roasted chana dal|పుట్నాల పప్పు|pulse|g|150|140|370|22|58|6||0.7||putnalu,putnala pappu,fried gram,bhuna chana,dalia
masoor|Masoor dal|ఎర్ర పప్పు|pulse|g|240|110|352|25|60|1.1||0.85||red lentils,red lentil
chickpea|Chickpeas|కాబూలీ శనగలు|pulse|g|300|130|364|19|61|6||0.8||kabuli chana,chole,chhole,senagalu,chickpea,శనగలు
black_chana|Black chana|నల్ల శనగలు|pulse|g|300|95|364|20|60|5||0.8||kala chana,nalla senagalu
horse_gram|Horse gram|ఉలవలు|pulse|g|240|110|321|22|57|0.5||0.85||ulavalu,kulthi,kollu,hurali
rajma|Rajma|రాజ్మా|pulse|g|300|160|333|24|60|0.8||0.8||kidney beans,kidney bean
soya|Soya chunks|సోయా చంక్స్|pulse|g|300|170|345|52|33|0.5||0.25|soy|meal maker,soya chunk,మీల్ మేకర్
oil|Cooking oil|నూనె|spice|ml|240|150|884|0|0|100||0.92|staple fast|sunflower oil,groundnut oil,rice bran oil,nune
salt|Salt|ఉప్పు|spice|g|1000|25|0|0|0|0||1.2|staple fast|uppu,rock salt,namak
turmeric|Turmeric|పసుపు|spice|g|365|260|312|10|67|3||0.6|staple|haldi,pasupu
chilli_powder|Chilli powder|కారం|spice|g|300|380|282|13|50|14||0.5|staple|red chilli powder,karam,mirchi powder
coriander_powder|Coriander powder|ధనియాల పొడి|spice|g|240|280|298|12|55|18||0.45|staple|dhania powder,dhaniyala podi
cumin|Cumin|జీలకర్ర|spice|g|365|420|375|18|44|22||0.5|staple fast|jeera,jeelakarra,cumin seeds
mustard|Mustard seeds|ఆవాలు|spice|g|365|160|508|26|28|36||0.7|staple mustard|avalu,rai,sarson
pepper|Black pepper|మిరియాలు|spice|g|365|900|251|10|64|3.3||0.5|staple fast|miriyalu,kali mirch,peppercorns
hing|Asafoetida|ఇంగువ|spice|g|365|2500|297|4|68|1||0.5|staple|hing,inguva
ajwain|Ajwain|వాము|spice|g|365|500|305|16|43|25||0.5||vamu,carom seeds,carom
fennel|Fennel seeds|సోంపు|spice|g|365|300|345|16|52|15||0.5||saunf,sompu
bay_leaf|Bay leaf|బిర్యానీ ఆకు|spice|pc|365|600|313|8|75|8|0.3|||bay leaves,tej patta
kasuri_methi|Dried fenugreek leaves|కసూరి మేథీ|spice|g|300|900|300|23|50|6||0.12||kasuri methi,kasoori methi
red_chilli|Dry red chilli|ఎండుమిర్చి|spice|g|270|320|324|11|57|17|1||fast|dry chilli,dried red chilli,endu mirchi
garam_masala|Garam masala|గరం మసాలా|spice|g|240|700|379|15|45|15||0.45||masala powder
sambar_powder|Sambar powder|సాంబార్ పొడి|spice|g|240|450|320|12|50|9||0.45||sambar masala
rasam_powder|Rasam powder|రసం పొడి|spice|g|240|450|320|12|50|9||0.45||charu podi
tamarind|Tamarind|చింతపండు|spice|g|300|200|239|2.8|63|0.6||||chintapandu,imli
cardamom|Cardamom|యాలకులు|spice|g|365|3200|311|11|68|7|0.2|0.4|fast|elaichi,yalakulu
cinnamon|Cinnamon|దాల్చినచెక్క|spice|g|365|700|247|4|81|1.2|2|0.5||dalchini
clove|Cloves|లవంగాలు|spice|g|365|1200|274|6|66|13|0.1|0.4||laung,lavangalu
methi_seed|Fenugreek seeds|మెంతులు|spice|g|365|160|323|23|58|6||0.7||methi seeds,menthulu
sesame|Sesame seeds|నువ్వులు|spice|g|240|240|573|18|23|50||0.6|sesame|til,nuvvulu
poppy|Poppy seeds|గసగసాలు|spice|g|240|1600|525|18|28|42||0.6||gasagasalu,khus khus
baking_soda|Baking soda|వంట సోడా|spice|g|365|150|0|0|0|0||0.9||cooking soda,vanta soda,soda,eno
soy_sauce|Soy sauce|సోయా సాస్|spice|ml|300|250|53|8|5|0.6|||soy gluten|soya sauce
chicken|Chicken|చికెన్|other|g|2|240|190|20|0|12|||meat|kodi,murgh,chicken breast,కోడిమాంసం
mutton|Mutton|మటన్|other|g|2|800|230|19|0|17|||meat|lamb,goat meat
fish|Fish|చేప|other|g|1|300|110|20|0|3|||fish|chepa,rohu,machli,fish pieces,చేపలు
prawns|Prawns|రొయ్యలు|other|g|1|500|99|22|0.2|1|||shellfish|shrimp,royyalu,prawn
tofu|Tofu|టోఫు|other|g|7|300|110|12|3|6|||soy|bean curd,soy milk,soya milk
peanut|Peanuts|వేరుశనగ|other|g|120|140|567|26|16|49||0.6|peanut fast|peanut butter,groundnut,groundnuts,palli,pallilu,పల్లీలు,moongphali
cashew|Cashews|జీడిపప్పు|other|g|150|950|553|18|30|44|1.5|0.55|nuts fast|kaju,jeedipappu,cashew nuts,cashew butter
almond|Almonds|బాదం|other|g|180|850|579|21|22|50|1.2|0.6|nuts fast|badam,almond butter,almond milk
raisin|Raisins|కిస్మిస్|other|g|180|350|299|3|79|0.5||0.6|fast sweet|kismis,kishmish,endu draksha
makhana|Makhana|మఖానా|other|g|120|1100|347|9.7|77|0.1||0.07|fast|fox nuts,phool makhana,lotus seeds
dates|Dates|ఖర్జూరం|other|g|180|300|277|1.8|75|0.2|8||fast sweet|khajur,kharjuram
jaggery|Jaggery|బెల్లం|other|g|240|70|383|0.4|98|0.1||0.8|fast sweet|bellam,gur
sugar|Sugar|పంచదార|other|g|700|46|387|0|100|0||0.85|fast sweet|chakkera,cheeni,చక్కెర
honey|Honey|తేనె|other|g|700|400|304|0.3|82|0||1.4|fast honey sweet|thene,shahad
tea|Tea powder|టీ పొడి|other|g|300|450|0|0|0|0||0.4||chai,tea,tea leaves
coffee|Coffee powder|కాఫీ పొడి|other|g|240|700|0|0|0|0||0.4||coffee
raw_banana|Raw banana|అరటికాయ|veg|pc|6|60|122|1.3|32|0.4|150|||plantain,green banana,aratikaya,vazhakkai,kaccha kela
ash_gourd|Ash gourd|బూడిద గుమ్మడి|veg|g|15|35|13|0.4|3|0.2|2000|||winter melon,white pumpkin,petha,budida gummadi
yam|Yam|కంద|veg|g|20|60|118|1.5|28|0.2|800||root|elephant yam,suran,jimikand,kanda gadda
taro|Taro root|చేమదుంప|veg|g|15|60|112|1.5|26|0.2|40||root|colocasia,arbi,arvi,chamadumpa
taro_leaf|Taro leaves|చేమ ఆకులు|veg|g|3|80|42|5|6.7|0.7|15|||colocasia leaves,patra,arbi leaves
jackfruit|Raw jackfruit|పనసకాయ|veg|g|5|70|50|2|11|0.3|2000||s3-7|kathal,panasakaya,jackfruit
tapioca|Tapioca root|కర్ర పెండలం|veg|g|6|50|160|1.4|38|0.3|400||root|cassava,kappa,maravalli
amaranth|Amaranth leaves|తోటకూర|veg|g|3|60|23|2.5|4|0.3|200|||thotakura,chaulai,lal saag,red spinach
mustard_greens|Mustard greens|ఆవ ఆకు|veg|g|3|50|27|2.9|4.7|0.4|250||s11-3|sarson,sarson ka saag,rai leaves
collard|Haak greens|హాక్ ఆకుకూర|veg|g|3|80|32|3|5.4|0.6|250|||haakh,collard greens,kale
dill|Dill leaves|సోయకూర|veg|g|3|80|43|3.5|7|1.1|50|||soa,suva,sabsige,shepu
spring_onion|Spring onion|ఉల్లికాడలు|veg|g|5|100|32|1.8|7.3|0.2|15||root|green onion,scallion,ulli kadalu
shallot|Small onions|చిన్న ఉల్లిపాయలు|veg|g|25|80|72|2.5|17|0.1|10||root|sambar onions,chinna vengayam,shallots,small onion
banana_flower|Banana flower|అరటి పువ్వు|veg|pc|3|40|51|1.6|10|0.6|300|||mocha,vazhaipoo,arati puvvu,plantain flower
snake_gourd|Snake gourd|పొట్లకాయ|veg|g|6|45|18|0.5|3.3|0.3|400|||potlakaya,chichinda,padavalanga
pointed_gourd|Pointed gourd|పర్వల్|veg|g|6|70|20|2|2.2|0.3|40||s3-9|parwal,potol,patal
cluster_beans|Cluster beans|గోరు చిక్కుడు|veg|g|4|70|35|3.2|7|0.4|3|||gavar,guar,goru chikkudu,kothavarangai
field_beans|Fresh field beans|అనపకాయ గింజలు|veg|g|3|160|116|8|20|0.4|||s11-2|avarekalu,hyacinth beans,anapa ginjalu,papdi lilva
lotus_stem|Lotus stem|తామర తూడు|veg|g|5|160|74|2.6|17|0.1|100||root|nadru,kamal kakdi,lotus root
turnip|Turnip|టర్నిప్|veg|g|12|50|28|0.9|6.4|0.1|120||root s11-3|shalgam,gogji
kohlrabi|Kohlrabi|నూల్‌కోల్|veg|g|10|60|27|1.7|6.2|0.1|150||s10-3|knol khol,navilu kosu,ganth gobi,monji
bamboo_shoot|Bamboo shoots|వెదురు చిగుళ్ళు|veg|g|10|300|27|2.6|5.2|0.3||||khorisa,bamboo shoot,mesu
pineapple|Pineapple|అనాస|fruit|pc|5|60|50|0.5|13|0.1|900|||ananas
coconut_milk|Coconut milk|కొబ్బరి పాలు|other|ml|3|250|180|1.8|4|18||1||thengai paal,nariyal doodh
coconut_oil|Coconut oil|కొబ్బరి నూనె|other|ml|365|260|884|0|0|100||0.92||velichenna,nariyal tel
mustard_oil|Mustard oil|ఆవ నూనె|other|ml|365|190|884|0|0|100||0.92|mustard|sarson ka tel,shorsher tel
sesame_oil|Sesame oil|నువ్వుల నూనె|other|ml|365|380|884|0|0|100||0.92|sesame|gingelly oil,nallennai,til ka tel
kokum|Kokum|కోకం|spice|g|365|500|60|1|13|0.5|3|0.5||amsul,aamsol,kodampuli,kudampuli,malabar tamarind
bajra|Bajra flour|సజ్జ పిండి|grain|g|60|55|361|11.6|67|5||0.5||pearl millet,sajja pindi,kambu
maize_flour|Maize flour|మొక్కజొన్న పిండి|grain|g|60|55|365|9|74|3.9||0.55||makki ka atta,corn flour,cornmeal
sattu|Sattu|సత్తు పిండి|pulse|g|90|140|400|21|62|6||0.5||roasted gram flour,chana sattu
black_rice|Black rice|నల్ల బియ్యం|grain|g|180|250|350|9|76|3||0.85||chak hao,forbidden rice,kavuni
puffed_rice|Puffed rice|మరమరాలు|grain|g|60|90|402|6.3|90|0.5||0.08||murmura,muri,maramaralu,borugulu,pori,mandakki
yeast|Dry yeast|ఈస్ట్|other|g|365|700|325|40|41|7.6||0.6||active yeast
moth_bean|Moth beans|మటకీ గింజలు|pulse|g|300|130|343|23|62|1.6||0.85||matki,moth,mataki
cowpea|Black-eyed beans|అలసందలు|pulse|g|300|130|336|24|60|1.3||0.85||lobia,alasandalu,bobbarlu,chawli,karamani,van payar,cowpeas
white_peas|Dried white peas|తెల్ల బఠాణీలు|pulse|g|300|90|341|25|60|1.2||0.85||vatana,matar dry,dried peas,ghugni peas
soybean|Soybeans|సోయాబీన్|pulse|g|300|110|446|36|30|20||0.8|soy|soya beans,bhatmas
chhena|Fresh chhena|ఛెనా|dairy|g|2|360|250|18|4|18|||dairy|chenna,fresh cottage cheese
khoya|Khoya|కోవా|dairy|g|5|420|421|20|25|26||0.6|dairy|mawa,mava,kova
ice_cream|Ice cream|ఐస్‌క్రీమ్|dairy|g|60|300|207|3.5|24|11||0.6|dairy|vanilla
crab|Crab|పీతలు|other|g|1|450|85|18|0|1|200||shellfish|peethalu,nandu,kekda
squid|Squid|స్క్విడ్|other|g|1|450|92|15.6|3|1.4|||shellfish|koonthal,calamari,kanava
clams|Clams|ఆలుచిప్పలు|other|g|1|250|74|13|2.6|1|||shellfish|mussels,tisryo,kallummakkaya,shellfish
dry_fish|Dry fish|ఎండు చేపలు|other|g|120|600|290|60|0|5|||fish|endu chepalu,karuvadu,sukha machli
pork|Pork|పంది మాంసం|other|g|1|450|242|27|0|14|||meat|pandi
coriander_seed|Coriander seeds|ధనియాలు|spice|g|365|220|298|12|55|18||0.35||dhania seeds,dhaniyalu,malli
nigella|Nigella seeds|కలోంజీ|spice|g|365|500|345|16|52|15||0.5||kalonji,kalo jeera,onion seeds
panch_phoron|Panch phoron|పాంచ్ ఫొరన్|spice|g|365|350|340|16|50|14||0.5|mustard|five spice bengal,panch phutana
dry_ginger|Dry ginger powder|శొంఠి పొడి|spice|g|365|600|335|9|72|4||0.4||sonth,sonti,sukku,saunth
amchur|Dry mango powder|ఆమ్‌చూర్|spice|g|365|500|320|2|78|1||0.5||amchoor,mango powder,amchur powder
saffron|Saffron|కుంకుమ పువ్వు|spice|g|700|250000|310|11|65|6||0.3||kesar,kumkuma puvvu
nutmeg|Nutmeg|జాజికాయ|spice|g|700|900|525|6|49|36|5|0.5||jaiphal,jajikaya
star_anise|Star anise|అనాస పువ్వు|spice|g|365|900|337|18|50|16|1|||anasa puvvu,chakra phool,black stone flower
vinegar|Vinegar|వెనిగర్|other|ml|700|80|18|0|0.4|0||1||sirka,toddy vinegar
ker_sangri|Ker sangri|కేర్ సాంగ్రీ|other|g|365|900|300|15|60|3||||ker,sangri,desert beans
papad|Papad|అప్పడాలు|other|pc|180|300|325|25|52|3|10|||appadam,papadum,pappadam
sev|Sev|సేవ్|other|g|60|240|560|13|45|36||0.25||bhujia,karasev,omapodi
boondi|Boondi|బూందీ|other|g|45|260|550|13|48|34||0.3||khara boondi
''';
