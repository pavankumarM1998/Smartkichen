/// Festival and fasting dates for India, 2027 to 2030. Worked out from the sun
/// and moon for Hyderabad and checked against published calendars. Families
/// and regions differ by a day at times, and the app says so.
library;

class Festival {
  final String id;

  /// 'hindu', 'muslim' or 'christian'.
  final String group;

  /// First day of each year's festival, yymmdd.
  final String dates;

  /// en, te, hi, ta, kn.
  final List<String> names, notes;

  /// Recipe ids, the most typical first.
  final List<String> dishes;
  const Festival(this.id, this.group, this.dates, this.names, this.notes, this.dishes);
}

const ekadashi =
    '270103 270119 270202 270217 270303 270318 270402 270417 270502 270516 270601 270614 270630 270714 270730 '
    '270812 270828 270911 270926 271011 271025 271110 271124 271209 271223 '
    '280108 280122 280207 280220 280307 280321 280406 280420 280505 280520 280603 280618 280702 280718 280801 '
    '280816 280830 280915 280929 281014 281028 281113 281127 281212 281227 '
    '290110 290126 290209 290225 290310 290326 290409 290425 290509 290524 290607 290622 290707 290721 290806 '
    '290820 290904 290918 291004 291017 291102 291116 291202 291216 291231 '
    '300115 300129 300214 300228 300315 300329 300414 300428 300514 300527 300612 300626 300711 300726 300809 '
    '300824 300908 300923 301007 301023 301105 301121 301205 301221';

const shivaratri = '270306 280223 290211 300302';

/// First and last fasting day.
const ramadan = [('270209', '270309'), ('280129', '280226'), ('290117', '290214'), ('300107', '300204')];

const festivals = [
  Festival(
    'lohri',
    'hindu',
    '270113 280113 290113 300113',
    ['Lohri', 'లోహ్రి', 'लोहड़ी', 'லோஹ்ரி', 'ಲೋಹ್ರಿ'],
    [
      'A bonfire, sesame sweets, and makki roti with sarson ka saag.',
      'భోగి మంట, నువ్వుల మిఠాయిలు, మొక్కజొన్న రొట్టె, ఆవాకు కూర.',
      'अलाव, तिल की मिठाई, मक्की की रोटी और सरसों का साग।',
      'தீ மூட்டி எள் இனிப்பு, மக்காச்சோள ரொட்டி, கடுகுக் கீரை.',
      'ಬೆಂಕಿ ಹಚ್ಚಿ ಎಳ್ಳಿನ ಸಿಹಿ, ಜೋಳದ ರೊಟ್ಟಿ, ಸಾಸಿವೆ ಸೊಪ್ಪು.',
    ],
    ['sarson_saag', 'makki_roti', 'tilkut', 'lassi', 'carrot_halwa'],
  ),
  Festival(
    'sankranti',
    'hindu',
    '270115 280115 290114 300114',
    ['Sankranti, Pongal', 'సంక్రాంతి', 'मकर संक्रांति', 'பொங்கல்', 'ಸಂಕ್ರಾಂತಿ'],
    [
      'New rice, jaggery and sesame. Pongal is cooked until it boils over.',
      'కొత్త బియ్యం, బెల్లం, నువ్వులతో పండుగ వంటలు. పొంగలి పొంగనివ్వండి.',
      'नए चावल, गुड़ और तिल का त्योहार। खिचड़ी और तिल के लड्डू ज़रूर बनाएँ।',
      'புது அரிசி, வெல்லம், பால். பொங்கல் பொங்கி வழிய வேண்டும்.',
      'ಎಳ್ಳು ಬೆಲ್ಲ ಹಂಚಿ, ಹೊಸ ಅಕ್ಕಿಯ ಸಿಹಿ ಪೊಂಗಲ್ ಮಾಡಿ.',
    ],
    ['sakkarai_pongal', 'ven_pongal', 'nuvvula_laddu', 'chinta_pulihora', 'garelu', 'khichdi', 'ariselu', 'sakinalu', 'nuvvula_saddi', 'tilkut', 'dahi_chura', 'til_pitha', 'undhiyu'],
  ),
  Festival(
    'shivaratri',
    'hindu',
    shivaratri,
    ['Maha Shivaratri', 'మహా శివరాత్రి', 'महाशिवरात्रि', 'மகா சிவராத்திரி', 'ಮಹಾ ಶಿವರಾತ್ರಿ'],
    [
      'A day and night of fasting. Fruit, milk, sabudana and sweet potato.',
      'పగలు రాత్రి ఉపవాసం. పండ్లు, పాలు, సగ్గుబియ్యం, చిలగడదుంప.',
      'दिन-रात का व्रत। फल, दूध, साबूदाना और शकरकंद।',
      'பகல் இரவு விரதம். பழம், பால், ஜவ்வரிசி, சர்க்கரைவள்ளிக் கிழங்கு.',
      'ಹಗಲು ರಾತ್ರಿ ಉಪವಾಸ. ಹಣ್ಣು, ಹಾಲು, ಸಬ್ಬಕ್ಕಿ, ಸಿಹಿ ಗೆಣಸು.',
    ],
    ['sabudana', 'sweet_potato_chaat', 'makhana_kheer', 'thandai', 'fruit_bowl', 'indori_sabudana'],
  ),
  Festival(
    'holi',
    'hindu',
    '270322 280311 290301 300320',
    ['Holi', 'హోలీ', 'होली', 'ஹோலி', 'ಹೋಳಿ'],
    [
      'Colours first, then cold thandai and sweets.',
      'రంగుల తర్వాత చల్లని తాండాయి, మిఠాయిలు.',
      'रंग खेलने के बाद ठंडी ठंडाई, पूरी-आलू और मिठाई।',
      'வண்ணங்களுக்குப் பிறகு குளிர்ந்த தண்டாய், இனிப்பு.',
      'ಬಣ್ಣದ ನಂತರ ತಣ್ಣನೆ ಥಂಡಾಯಿ, ಹೋಳಿಗೆ.',
    ],
    ['thandai', 'bobbatlu', 'poori', 'aloo_sabzi', 'sooji_halwa', 'gujiya', 'malpua', 'puran_poli'],
  ),
  Festival(
    'easter',
    'christian',
    '270328 280416 290401 300421',
    ['Easter', 'ఈస్టర్', 'ईस्टर', 'ஈஸ்டர்', 'ಈಸ್ಟರ್'],
    [
      'Appam with stew in the morning, a festive roast at noon.',
      'ఉదయం అప్పం, స్ట్యూ; మధ్యాహ్నం విందు భోజనం.',
      'सुबह अप्पम और स्टू, दोपहर में दावत।',
      'காலையில் ஆப்பம், ஸ்டூ; மதியம் விருந்து.',
      'ಬೆಳಗ್ಗೆ ಅಪ್ಪಂ, ಸ್ಟೂ; ಮಧ್ಯಾಹ್ನ ಹಬ್ಬದೂಟ.',
    ],
    ['appam', 'chicken_stew', 'kerala_stew', 'chicken_xacuti', 'sannas', 'thalassery_biryani', 'bebinca'],
  ),
  Festival(
    'ugadi',
    'hindu',
    '270407 280327 290414 300403',
    ['Ugadi, Gudi Padwa', 'ఉగాది', 'गुड़ी पड़वा, उगादी', 'யுகாதி', 'ಯುಗಾದಿ'],
    [
      'The year begins with six tastes in one bowl.',
      'ఆరు రుచుల ఉగాది పచ్చడితో కొత్త సంవత్సరం మొదలు.',
      'नया साल छह स्वादों वाली पचड़ी और पूरन पोली से।',
      'ஆறு சுவைகள் கொண்ட பச்சடியுடன் புத்தாண்டு.',
      'ಬೇವು ಬೆಲ್ಲ ಸವಿದು ಹೊಸ ವರ್ಷ ಆರಂಭಿಸಿ. ಒಬ್ಬಟ್ಟು ಇರಲೇಬೇಕು.',
    ],
    ['ugadi_pachadi', 'bobbatlu', 'mamidi_pulihora', 'chinta_pulihora', 'garelu', 'paramannam', 'puran_poli', 'shrikhand'],
  ),
  Festival(
    'bihu',
    'hindu',
    '270414 280414 290414 300414',
    ['Bohag Bihu', 'బొహాగ్ బిహు', 'बोहाग बिहू', 'போஹாக் பிஹு', 'ಬೊಹಾಗ್ ಬಿಹು'],
    [
      'The Assamese new year: pitha, fish and a light tangy curry.',
      'అస్సాం కొత్త సంవత్సరం: పిఠా, చేపల పులుసు.',
      'असम का नया साल: पीठा, मछली और हल्की खट्टी तरी।',
      'அசாமின் புத்தாண்டு: பிட்டா, புளிப்பான மீன் குழம்பு.',
      'ಅಸ್ಸಾಮಿನ ಹೊಸ ವರ್ಷ: ಪೀಠಾ, ಹುಳಿ ಮೀನಿನ ಸಾರು.',
    ],
    ['til_pitha', 'masor_tenga', 'aloo_pitika', 'papaya_khar', 'patot_maas'],
  ),
  Festival(
    'puthandu',
    'hindu',
    '270414 280414 290414 300414',
    ['Tamil New Year', 'తమిళ ఉగాది', 'तमिल नव वर्ष', 'தமிழ்ப் புத்தாண்டு', 'ತಮಿಳು ಹೊಸ ವರ್ಷ'],
    [
      'Mango pachadi with sweet, sour and bitter together.',
      'తీపి, పులుపు, చేదు కలిసిన మామిడి పచ్చడి.',
      'मीठी, खट्टी और कड़वी आम की पचड़ी।',
      'இனிப்பு, புளிப்பு, கசப்பு சேர்ந்த மாங்காய் பச்சடி.',
      'ಸಿಹಿ, ಹುಳಿ, ಕಹಿ ಸೇರಿದ ಮಾವಿನಕಾಯಿ ಪಚಡಿ.',
    ],
    ['manga_pachadi', 'masala_vadai', 'payasam', 'murungakkai_sambar', 'avial'],
  ),
  Festival(
    'ramanavami',
    'hindu',
    '270415 280403 290423 300412',
    ['Sri Rama Navami', 'శ్రీరామనవమి', 'राम नवमी', 'ஸ்ரீராம நவமி', 'ಶ್ರೀರಾಮ ನವಮಿ'],
    [
      'Cooling panakam and soaked dal for a hot day.',
      'ఎండలో చల్లబరిచే పానకం, వడపప్పు.',
      'गर्मी में ठंडक देने वाला पानकम और भीगी दाल।',
      'வெயிலுக்குக் குளிர்ச்சியான பானகம், வடைப்பருப்பு.',
      'ಬಿಸಿಲಿಗೆ ತಂಪಾದ ಪಾನಕ, ಕೋಸಂಬರಿ, ಮಜ್ಜಿಗೆ.',
    ],
    ['panakam', 'vadapappu', 'kosambari', 'buttermilk', 'chinta_pulihora'],
  ),
  Festival(
    'raja',
    'hindu',
    '270614 280614 290614 300614',
    ['Raja Parba', 'రజ పర్బ', 'रज पर्व', 'ரஜ பர்பா', 'ರಜ ಪರ್ಬ'],
    [
      'Three days of rest and swings in Odisha, with poda pitha.',
      'ఒడిశాలో మూడు రోజుల విశ్రాంతి, ఊయలలు, పోడ పిఠా.',
      'ओडिशा में तीन दिन का आराम, झूले और पोड़ा पीठा।',
      'ஒடிசாவில் மூன்று நாள் ஓய்வு, ஊஞ்சல், போடா பிட்டா.',
      'ಒಡಿಶಾದಲ್ಲಿ ಮೂರು ದಿನ ವಿಶ್ರಾಂತಿ, ಉಯ್ಯಾಲೆ, ಪೋಡ ಪೀಠಾ.',
    ],
    ['poda_pitha', 'kakara_pitha', 'manda_pitha', 'enduri_pitha', 'chhena_poda', 'odia_mansa'],
  ),
  Festival(
    'varalakshmi',
    'hindu',
    '270813 280804 290824 300809',
    ['Varalakshmi Vratam', 'వరలక్ష్మీ వ్రతం', 'वरलक्ष्मी व्रत', 'வரலட்சுமி விரதம்', 'ವರಮಹಾಲಕ್ಷ್ಮಿ ವ್ರತ'],
    [
      'Offerings first: pulihora, garelu, sundal and a sweet.',
      'నైవేద్యానికి పులిహోర, గారెలు, శనగలు, ఒక తీపి.',
      'भोग के लिए पुलिहोरा, वड़ा, चना और मीठा।',
      'நைவேத்தியத்துக்குப் புளியோதரை, வடை, சுண்டல், பாயசம்.',
      'ನೈವೇದ್ಯಕ್ಕೆ ಪುಳಿಯೋಗರೆ, ವಡೆ, ಉಸಲಿ, ಒಬ್ಬಟ್ಟು.',
    ],
    ['chinta_pulihora', 'garelu', 'sundal', 'bobbatlu', 'paramannam', 'kesari', 'boorelu', 'hayagreeva'],
  ),
  Festival(
    'rakhi',
    'hindu',
    '270817 280805 290823 300813',
    ['Raksha Bandhan', 'రాఖీ పండుగ', 'रक्षाबंधन', 'ரக்ஷா பந்தன்', 'ರಕ್ಷಾ ಬಂಧನ'],
    [
      'A sweet for brothers and sisters, made at home.',
      'అన్నాచెల్లెళ్ళకు ఇంట్లో చేసిన మిఠాయి.',
      'भाई-बहन के लिए घर की बनी मिठाई।',
      'அண்ணன் தங்கைக்கு வீட்டில் செய்த இனிப்பு.',
      'ಅಣ್ಣ ತಂಗಿಯರಿಗೆ ಮನೆಯಲ್ಲೇ ಮಾಡಿದ ಸಿಹಿ.',
    ],
    ['kheer', 'besan_ladoo', 'ghevar', 'gujiya', 'sandesh', 'rosogolla', 'doodhpak'],
  ),
  Festival(
    'janmashtami',
    'hindu',
    '270825 280813 290831 300821',
    ['Krishna Janmashtami', 'కృష్ణాష్టమి', 'कृष्ण जन्माष्टमी', 'கிருஷ்ண ஜெயந்தி', 'ಕೃಷ್ಣ ಜನ್ಮಾಷ್ಟಮಿ'],
    [
      'Everything with milk, butter, poha and jaggery.',
      'వెన్న, పాలు, అటుకులు, బెల్లం కన్నయ్యకు ఇష్టం.',
      'माखन, दूध और पोहे का भोग। दिन में व्रत, रात को प्रसाद।',
      'வெண்ணெய், பால், அவல், வெல்லம் கண்ணனுக்குப் பிடித்தவை.',
      'ಬೆಣ್ಣೆ, ಹಾಲು, ಅವಲಕ್ಕಿ, ಬೆಲ್ಲ ಕೃಷ್ಣನಿಗೆ ಇಷ್ಟ.',
    ],
    ['makhana_kheer', 'kheer', 'curd_rice', 'sabudana', 'poha', 'neyyappam'],
  ),
  Festival(
    'vinayaka',
    'hindu',
    '270904 280823 290911 300901',
    ['Vinayaka Chavithi', 'వినాయక చవితి', 'गणेश चतुर्थी', 'விநாயகர் சதுர்த்தி', 'ಗಣೇಶ ಚತುರ್ಥಿ'],
    [
      'Steamed rice dumplings for Ganesha, savoury and sweet.',
      'గణపయ్యకు ఉండ్రాళ్ళు, పాయసం, పులిహోర.',
      'बप्पा के लिए भाप में पके मोदक और उंड्राल्लु।',
      'பிள்ளையாருக்குக் கொழுக்கட்டை, சுண்டல்.',
      'ಗಣಪನಿಗೆ ಕಡುಬು, ಉಸಲಿ, ಪಾಯಸ.',
    ],
    ['modakam', 'undrallu', 'sundal', 'chinta_pulihora', 'payasam', 'garelu', 'ukadiche_modak', 'khatkhate', 'patoleo', 'puran_poli'],
  ),
  Festival(
    'onam',
    'hindu',
    '270912 280901 290822 300909',
    ['Onam', 'ఓణం', 'ओणम', 'ஓணம்', 'ಓಣಂ'],
    [
      'The sadya: rice, sambar and many small dishes on a banana leaf.',
      'అరిటాకుపై ఓణం సద్య: అన్నం, సాంబార్, ఎన్నో కూరలు, పాయసం.',
      'केले के पत्ते पर सद्या: चावल, सांभर और कई छोटे व्यंजन।',
      'வாழை இலையில் ஓணம் சத்யா: சோறு, சாம்பார், பல கறிகள், பிரதமன்.',
      'ಬಾಳೆ ಎಲೆಯ ಮೇಲೆ ಓಣಂ ಸದ್ಯ: ಅನ್ನ, ಸಾಂಬಾರ್, ಹಲವು ಪಲ್ಯ, ಪಾಯಸ.',
    ],
    ['avial', 'olan', 'kalan', 'erissery', 'kerala_sambar', 'parippu_curry', 'cabbage_thoran', 'koottu_curry', 'inji_curry', 'beetroot_pachadi', 'vendakka_kichadi', 'ada_pradhaman', 'palada_payasam'],
  ),
  Festival(
    'bathukamma',
    'hindu',
    '271007 280926 291014 301004',
    ['Bathukamma', 'బతుకమ్మ', 'बतुकम्मा', 'பதுகம்மா', 'ಬತುಕಮ್ಮ'],
    [
      'On the big day of the flower festival, malida and sesame rice.',
      'సద్దుల బతుకమ్మకు మలీద ముద్దలు, నువ్వుల సద్ది.',
      'फूलों के त्योहार के बड़े दिन मलीदा और तिल के चावल।',
      'பூக்களின் திருவிழாவுக்கு மலீதா, எள் சாதம்.',
      'ಹೂವಿನ ಹಬ್ಬದ ದೊಡ್ಡ ದಿನಕ್ಕೆ ಮಲೀದ, ಎಳ್ಳಿನ ಅನ್ನ.',
    ],
    ['malida_laddu', 'nuvvula_saddi', 'chinta_pulihora', 'sakinalu', 'garijelu', 'curd_rice', 'garelu'],
  ),
  Festival(
    'dasara',
    'hindu',
    '271009 280927 291016 301006',
    ['Dasara', 'దసరా', 'दशहरा', 'தசரா, சரஸ்வதி பூஜை', 'ದಸರಾ'],
    [
      'Nine days of offerings end with a big lunch.',
      'తొమ్మిది రోజుల నైవేద్యాల తర్వాత పెద్ద పండుగ భోజనం.',
      'नवरात्रि के बाद पूरी, चना और हलवा।',
      'ஒன்பது நாள் கொலு, தினம் ஒரு சுண்டல்.',
      'ಒಂಬತ್ತು ದಿನದ ನವರಾತ್ರಿ, ಕೊನೆಗೆ ಹಬ್ಬದೂಟ.',
    ],
    ['sundal', 'chinta_pulihora', 'curd_rice', 'garelu', 'paramannam', 'sooji_halwa', 'poori', 'bhoger_khichuri', 'labra', 'luchi', 'malida_laddu'],
  ),
  Festival(
    'diwali',
    'hindu',
    '271029 281017 291105 301026',
    ['Diwali', 'దీపావళి', 'दिवाली', 'தீபாவளி', 'ದೀಪಾವಳಿ'],
    [
      'Sweets that keep for a week. Make them two days before.',
      'వారం నిల్వ ఉండే మిఠాయిలు రెండు రోజుల ముందే చేసుకోండి.',
      'हफ़्ते भर चलने वाली मिठाइयाँ दो दिन पहले बना लें।',
      'ஒரு வாரம் தாங்கும் இனிப்புகளை இரண்டு நாள் முன்பே செய்யுங்கள்.',
      'ವಾರವಿಡೀ ಉಳಿಯುವ ಸಿಹಿಗಳನ್ನು ಎರಡು ದಿನ ಮೊದಲೇ ಮಾಡಿ.',
    ],
    ['besan_ladoo', 'kesari', 'carrot_halwa', 'nuvvula_laddu', 'kheer', 'maddur_vada', 'mysore_pak', 'chakkuli', 'kai_murukku', 'adhirasam', 'mohanthal', 'kakinada_kaja', 'khaja'],
  ),
  Festival(
    'chhath',
    'hindu',
    '271104 281023 291111 301031',
    ['Chhath Puja', 'ఛఠ్ పూజ', 'छठ पूजा', 'சத் பூஜை', 'ಛಠ್ ಪೂಜೆ'],
    [
      'Thekua and rasiya for the setting and the rising sun.',
      'సూర్యుడికి నైవేద్యంగా ఠేకువా, రసియా.',
      'डूबते और उगते सूरज के लिए ठेकुआ और रसिया।',
      'சூரியனுக்குப் படைக்க தேக்குவா, ரசியா.',
      'ಸೂರ್ಯನಿಗೆ ನೈವೇದ್ಯವಾಗಿ ಠೇಕುವಾ, ರಸಿಯಾ.',
    ],
    ['thekua', 'rasiya', 'kheer', 'poori', 'dal_pitha'],
  ),
  Festival(
    'ramadan',
    'muslim',
    '270209 280129 290117 300107',
    ['Ramadan begins', 'రంజాన్ నెల ప్రారంభం', 'रमज़ान शुरू', 'ரமலான் தொடக்கம்', 'ರಂಜಾನ್ ಆರಂಭ'],
    [
      'A filling suhoor before dawn, dates and something light at iftar.',
      'తెల్లవారుజామున కడుపు నిండా సహరీ, ఇఫ్తార్‌కు ఖర్జూరం, తేలికపాటి ఆహారం.',
      'सहरी में पेट भरने वाला खाना, इफ़्तार में खजूर और हल्का खाना।',
      'விடியலுக்கு முன் வயிறு நிறைய சஹர், இஃப்தாருக்குப் பேரீச்சை, நோன்புக் கஞ்சி.',
      'ಮುಂಜಾನೆ ಹೊಟ್ಟೆ ತುಂಬ ಸಹರಿ, ಇಫ್ತಾರ್‌ಗೆ ಖರ್ಜೂರ, ಹಗುರ ಊಟ.',
    ],
    ['nombu_kanji', 'haleem', 'fruit_bowl', 'aloo_tikki', 'keema_matar', 'chickpea_salad', 'lukhmi', 'shikampuri_kebab', 'phirni'],
  ),
  Festival(
    'eid',
    'muslim',
    '270310 280227 290215 300205',
    ['Eid al-Fitr', 'రంజాన్ పండుగ', 'ईद-उल-फ़ित्र', 'ரம்ஜான் பண்டிகை', 'ಈದ್-ಉಲ್-ಫಿತ್ರ್'],
    [
      'Sheer khurma in the morning, biryani for lunch.',
      'ఉదయం షీర్ ఖుర్మా, మధ్యాహ్నం బిర్యానీ.',
      'सुबह शीर ख़ुरमा, दोपहर में बिरयानी।',
      'காலையில் ஷீர் குர்மா, மதியம் பிரியாணி.',
      'ಬೆಳಗ್ಗೆ ಶೀರ್ ಖುರ್ಮಾ, ಮಧ್ಯಾಹ್ನ ಬಿರಿಯಾನಿ.',
    ],
    ['sheer_khurma', 'chicken_biryani', 'mutton_curry', 'double_ka_meetha', 'seviyan_muzaffar', 'lucknow_biryani', 'mutton_biryani', 'galouti_kebab'],
  ),
  Festival(
    'bakrid',
    'muslim',
    '270517 280505 290425 300414',
    ['Bakrid', 'బక్రీద్', 'बकरीद', 'பக்ரீத்', 'ಬಕ್ರೀದ್'],
    [
      'A day for mutton: curry, keema and biryani.',
      'మటన్ కూర, ఖీమా, బిర్యానీ రోజు.',
      'मटन करी, क़ीमा और बिरयानी का दिन।',
      'மட்டன் குழம்பு, கீமா, பிரியாணி நாள்.',
      'ಮಟನ್ ಸಾರು, ಖೀಮಾ, ಬಿರಿಯಾನಿ ದಿನ.',
    ],
    ['mutton_curry', 'keema_matar', 'chicken_biryani', 'sheer_khurma', 'tala_hua_gosht', 'pathar_ka_gosht', 'nihari', 'mutton_biryani', 'rogan_josh'],
  ),
  Festival(
    'christmas',
    'christian',
    '271225 281225 291225 301225',
    ['Christmas', 'క్రిస్మస్', 'क्रिसमस', 'கிறிஸ்துமஸ்', 'ಕ್ರಿಸ್‌ಮಸ್'],
    [
      'A long lunch with biryani and something sweet to share.',
      'బిర్యానీ, పంచుకోవడానికి తీపి వంటలతో పండుగ భోజనం.',
      'बिरयानी और बाँटने के लिए मिठाई के साथ बड़ा भोजन।',
      'பிரியாணி, பகிர்ந்து கொள்ள இனிப்புடன் விருந்து.',
      'ಬಿರಿಯಾನಿ, ಹಂಚಲು ಸಿಹಿಯೊಂದಿಗೆ ಹಬ್ಬದೂಟ.',
    ],
    ['chicken_biryani', 'pepper_chicken', 'double_ka_meetha', 'carrot_halwa', 'mutton_curry', 'bebinca', 'appam', 'chicken_stew', 'goan_prawn_pulao'],
  ),
];
