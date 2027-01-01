/// The words that tell Genie what a question is about, so that it can answer
/// from the app's own data without any AI. Words are separated by "|".
/// Latin words must match whole ("make*" also matches "makes"); words in the
/// Indian scripts match anywhere, because endings are joined to them.
library;

// ── Kitchen accidents ────────────────────────────────────────────────────

const tooMuch =
    'too|much|extra|more|excess|over|high|ekkuva|ekkuvaindi|zyada|jyada|tez|jasti|jaasti|adhigam|hechu|hecchu|'
    'ఎక్కువ|బాగా|ज्यादा|ज़्यादा|अधिक|तेज|அதிக|ஜாஸ்தி|கூடி|கூட|ஓவர்|ಹೆಚ್ಚ|ಜಾಸ್ತಿ|ತುಂಬ';
const salt = 'salt|uppu|namak|ఉప్పు|नमक|உப்பு|ಉಪ್ಪು';
const salty = 'salty|oversalted|ఉప్పగా|खारा|खारी|உப்பாக|உப்பா இரு|ಉಪ್ಪಾಗಿ';
const chilli = 'chilli|chili|karam|kaaram|mirch|mirchi|teekha|khara|కారం|मिर्च|तीखा|तीखी|காரம்|ಖಾರ';
const spicy = 'spicy|hot|కారంగా|காரமாக|ಖಾರವಾಗಿ';
const sourWords = 'sour|pulupu|khatta|pulippu|huli|పులుపు|పుల్లగా|खट्टा|खट्टी|புளிப்பு|ಹುಳಿ';
const sweetWords = 'sweet|teepi|theepi|meetha|inippu|sihi|తీపి|తియ్యగా|मीठा|मीठी|இனிப்பு|ಸಿಹಿ';
const bitterWords = 'bitter|chedu|kadwa|kasappu|kahi|చేదు|कड़वा|कड़वी|கசப்பு|கசக்க|ಕಹಿ';
const burnt =
    'burnt|burned|burn|scorched|madipoyindi|maadipoyindi|adugantindi|jal gaya|jal gayi|మాడి|అడుగంట|जल ग|जला हुआ|'
    'கருகி|கருகிய|அடிபிடி|அடிப்பிடி|தீஞ்சு|தீய்ந்த|ಸೀದ|ಸೀದು|ತಳ ಹಿಡಿ|ಸುಟ್ಟ';
const watery =
    'watery|too thin|runny|neellaga|patla|patli|నీళ్లగా|నీళ్ళగా|పలుచగా|పల్చగా|పలచగా|నీరుగా|पतला|पतली|'
    'தண்ணியா|நீர்த்து|நீர்த்த|தண்ணீராக|ನೀರಾಗಿ|ನೀರು ನೀರು|ತೆಳುವಾ|ತೆಳ್ಳಗೆ';
const rice = 'rice|annam|chawal|sadam|anna|అన్నం|चावल|சாதம்|சோறு|ಅನ್ನ';
const mushy =
    'mushy|sticky|overcooked|soggy|too soft|మెత్తగా|ముద్ద|ముద్దగా|जिगट|गीला|गीले|चिपचिप|चिपक|गल गए|குழைந்|குழஞ்சு|'
    'ಮೆತ್ತಗೆ|ಮುದ್ದೆ';
const pulses =
    'dal|daal|toor|chana|rajma|chickpeas|beans|lentils|pappu|paruppu|bele|పప్పు|శనగలు|రాజ్మా|दाल|राजमा|छोले|चना|'
    'பருப்பு|கடலை|ಬೇಳೆ|ಕಡಲೆ';
const stillHard =
    'hard|not cooked|not cooking|not soft|undercooked|uncooked|wont cook|won t cook|udakatledu|udakaledu|ఉడకట్లే|ఉడకలే|'
    'ఉడకడం లే|ఉడకటం లే|गल नहीं|नहीं गल|नहीं पक|कच्ची|कच्चा|வேகல|வேகவில்லை|வேக மாட்|ಬೇಯ್ತಿಲ್ಲ|ಬೇಯುತ್ತಿಲ್ಲ|ಬೇಯಲಿಲ್ಲ|ಬೆಂದಿಲ್ಲ|ಗಟ್ಟಿ';
const oil = 'oil|noone|nune|tel|ennai|enne|నూనె|तेल|எண்ணெய்|ಎಣ್ಣೆ';
const oily = 'oily|greasy|నూనెగా|எண்ணெயாக';
const dough = 'dough|atta|pindi|maavu|hittu|పిండి|आटा|मैदा|மாவு|ಹಿಟ್ಟು';
const clings = 'sticky|sticks|sticking|wet|loose|జిగురు|అంటు|అతుక్కు|చేతికి|चिपक|चिपचिप|गीला|ஒட்டு|ஒட்டுது|ಅಂಟು|ಅಂಟಿ';
const batter = 'batter|idli batter|dosa batter|idli|dosa|పిండి|ఇడ్లీ|దోశ|घोल|बैटर|इडली|डोसा|மாவு|இட்லி|தோசை|ಹಿಟ್ಟು|ಇಡ್ಲಿ|ದೋಸೆ';
const notRising =
    'ferment*|not rising|not rise|didn t rise|did not rise|పులవ|పులియ|పొంగలే|పొంగట్లే|खमीर|नहीं फूल|फूला नहीं|'
    'புளிக்கல|புளிக்கவில்லை|புளிக்க|பொங்கல|பொங்கவில்லை|ಹುದುಗ|ಉಬ್ಬಿಲ್ಲ|ಉಬ್ಬುತ್ತಿಲ್ಲ';
const milkWords = 'milk|palu|paalu|doodh|paal|haalu|పాలు|दूध|பால்|ಹಾಲು';
const split = 'curdled|curdle|split|virigi*|phat gaya|విరిగ|విరిగి|फट|திரிந்|திரிஞ்சு|ಒಡೆದ|ಒಡೆದು';

// ── What is being asked ──────────────────────────────────────────────────

const howLong =
    'how long|how many days|last long*|stay fresh|keep fresh|keep for|shelf life|store|storage|enni rojulu|kitne din|'
    'kab tak|ethanai naal|eshtu dina|ఎన్ని రోజులు|ఎన్నాళ్లు|ఎన్నాళ్ళు|ఎంతకాలం|ఎంత కాలం|నిల్వ|कितने दिन|कब तक|कितने समय|'
    'கெடாமல்|எத்தனை நாள்|எவ்வளவு நாள்|எவ்வளவு நேரம்|ಎಷ್ಟು ದಿನ|ಎಷ್ಟು ಸಮಯ|ಕೆಡದ';
const cookedWords =
    'cooked|leftover|boiled|made|వండిన|మిగిలిన|ఉడికించిన|पका|पकी|पके|बचा|बची|बचे|சமைத்த|மீதி|மிச்ச|வேகவைத்த|ಬೇಯಿಸಿದ|ಉಳಿದ|ಮಾಡಿದ';
const goingBad =
    'expir*|use soon|use first|going bad|go bad|spoil*|about to|getting old|paadavutundi|padaipo*|kharab|గడువు|పాడవు|పాడై|'
    'పాడయ్యే|ముందు వాడ|ముందుగా వాడ|త్వరగా వాడ|खराब|एक्सपायर|पहले इस्तेमाल|जल्दी इस्तेमाल|கெட்டு|கெடும்|கெட|காலாவதி|'
    'முதலில் பயன்|சீக்கிரம் பயன்|ಹಾಳಾ|ಕೆಡು|ಅವಧಿ|ಮೊದಲು ಬಳಸ|ಬೇಗ ಬಳಸ';
/// Both together, with other words between them: "What should I use first?"
const firstOfAll = 'first|mundu|mundhu|pehle|pahle|mudhalil|mudalil|modalu|ముందు|ముందుగా|మొదట|पहले|முதலில்|ಮೊದಲು';
const toUse = 'use|finish|vadali|vaadali|istemal|వాడ|ఉపయోగ|इस्तेमाल|उपयोग|பயன்படு|உபயோக|ಬಳಸ|ಉಪಯೋಗ';
/// Wishes for a dish that is not in the book.
const newWords =
    'new dish*|new recipe*|new snack*|new curry|new curries|new breakfast*|new lunch|new dinner|new sweet*|new item*|'
    'new idea*|new food*|new tiffin*|something new|something different|something unique|never tried|not tried|'
    'not in the app|not in app|surprise me|invent*|kotha|kothaga|naya|nayi|naye|nai dish|nai recipe|pudhu|pudhusa|'
    'puthiya|hosa';

/// The same in other scripts, as whole words: "కొత్త" is also the start of coriander.
const newAlone = {
  'కొత్త', 'కొత్తది', 'కొత్తవి', 'కొత్తగా', 'వెరైటీ', 'नया', 'नई', 'नयी', 'नए', 'नये', 'अलग', 'புதிய', 'புது', 'புதுசா', 'புதுசு',
  'புதுமையான', 'வித்தியாசமான', 'ಹೊಸ', 'ಹೊಸದು', 'ಹೊಸದಾಗಿ', 'ವಿಭಿನ್ನ',
};
const insteadOf =
    'instead|substitute*|replace*|replacement|alternative*|swap|badulu|ki jagah|ke badle|badhil|badalu|బదులు|ప్రత్యామ్నాయం|'
    'की जगह|के बदले|बदले में|பதிலாக|பதில்|ಬದಲು|ಬದಲಿಗೆ|ಬದಲಾಗಿ';
const ranOut =
    'don t have|dont have|have no|no more|ran out|out of|finished|ledu|lekapothe|nahi hai|khatam|illa|లేదు|లేకపోతే|అయిపోయ|नहीं है|'
    'खत्म|न हो|இல்லை|தீர்ந்|இல்லைன்னா|ಇಲ್ಲ|ಮುಗಿದ|ಖಾಲಿ';
const withoutBefore = 'without|no|skip|minus|bina|बिना'; // the food comes after
const withoutAfter =
    'free|lekunda|illama|illamal|illade|illadhe|ke bina|లేకుండా|వద్దు|के बिना|இல்லாமல்|இல்லாம|வேண்டாம்|ಇಲ್ಲದೆ|ಇಲ್ಲದ|ಬೇಡ';
const missing =
    'missing|need*|ingredients|require*|to buy for|kavali|kavalsina|kya chahiye|samagri|enna venum|yenu beku|కావాలి|కావలసిన|'
    'ఏం కావాలి|चाहिए|सामग्री|வேண்டும்|வேணும்|தேவை|ಬೇಕು|ಬೇಕಾಗ|ಸಾಮಗ್ರಿ';
const haveIt =
    'do i have|do we have|have i got|is there|is there any|are there|how much|how many|left|in stock|in my kitchen|unda|unnaya|'
    'entha undi|hai kya|kitna hai|irukka|ideya|ఉందా|ఉన్నాయా|ఉన్నాయి|ఎంత ఉంది|ఎంత ఉన్న|ఎన్ని ఉన్న|है क्या|हैं क्या|कितना|कितनी|कितने|'
    'बचा है|बची है|இருக்கா|இருக்கிறதா|எவ்வளவு|எத்தனை|உள்ளதா|ಇದೆಯಾ|ಇದೆಯೇ|ಇದೆಯೆ|ಎಷ್ಟು ಇದೆ|ಎಷ್ಟಿದೆ|ಎಷ್ಟು';
const kitchenList =
    'what do i have|what do we have|whats in my kitchen|what is in my kitchen|what s in my kitchen|in my pantry|my stock|'
    'నా దగ్గర ఏమి|నా దగ్గర ఏం|వంటింట్లో ఏమి|వంటింట్లో ఏం|ఇంట్లో ఏమున్నాయి|ఇంట్లో ఏం ఉన్నాయి|मेरे पास क्या|रसोई में क्या|घर में क्या क्या|'
    'என்னிடம் என்ன|சமையலறையில் என்ன|வீட்டில் என்ன இருக்|ನನ್ನ ಬಳಿ ಏನು|ಅಡುಗೆಮನೆಯಲ್ಲಿ ಏನ|ಮನೆಯಲ್ಲಿ ಏನಿದೆ';
const nutritionWords =
    'calorie|calories|kcal|protein in|nutrition|how healthy|carbs in|క్యాలరీ|కేలరీ|పోషక|कैलोरी|पोषण|கலோரி|சத்து|ಕ್ಯಾಲೊರಿ|ಕ್ಯಾಲರಿ|ಪೋಷಕ';
const shopWords =
    'shopping|shopping list|to buy|buy|groceries|grocery list|konali|kharid*|vaanga|కొనాలి|కొనవలసిన|కొనాల్సిన|షాపింగ్|సరుకుల జాబితా|'
    'खरीद|शॉपिंग|सामान की सूची|வாங்க வேண்டும்|வாங்கணும்|வாங்க வேண்டிய|ஷாப்பிங்|ಕೊಳ್ಳಬೇಕು|ಖರೀದಿ|ಕೊಂಡುಕೊಳ್ಳ|ಶಾಪಿಂಗ್|ತರಬೇಕು';
const planWords =
    'plan|planned|menu|whats for|what s for|what is for|ప్లాన్|ప్రణాళిక|మెనూ|प्लान|योजना|मेन्यू|திட்டம்|பிளான்|மெனு|ಯೋಜನೆ|ಪ್ಲಾನ್|ಮೆನು';
const tomorrow = 'tomorrow|repu|kal|naalai|nale|naale|రేపు|कल|நாளை|ನಾಳೆ';
const moneyWords =
    'spent|spend|budget|expense*|money|karchu|kharcha|ఖర్చు|బడ్జెట్|खर्च|बजट|செலவு|பட்ஜெட்|ಖರ್ಚು|ಬಜೆಟ್';
const gasWords = 'gas|గ్యాస్|गैस|கேஸ்|எரிவாயு|ಗ್ಯಾಸ್';
const cylinder = 'cylinder|cylindar|సిలిండర్|सिलेंडर|सिलिंडर|சிலிண்டர்|ಸಿಲಿಂಡರ್';
const gasAsk =
    'left|last|lasts|finish|over|when|days|book|అయిపో|ఎప్పుడు|ఎన్ని|బుక్|कब|कितने|खत्म|बुक|எப்ப|எத்தனை|தீரும்|புக்|ಯಾವಾಗ|ಎಷ್ಟು|ಮುಗಿ|ಬುಕ್';
const festivalWords = 'festival|festivals|panduga|tyohar|pandigai|habba|పండుగ|పండగ|त्योहार|त्यौहार|பண்டிகை|ಹಬ್ಬ';

const cookWords =
    'cook|make|made|prepare|recipe|recipes|dish|dishes|eat|idea|ideas|suggest*|curry|what can i do with|vanta|vandali|vandacchu|'
    'cheyyali|cheyali|cheyyacchu|cheyocchu|banau|banaye|banaun|khana|samaikka|samayal|seiyalam|seyyalam|madali|maduvudu|adige|'
    'వండ|వంట|చేయ|చేసు|చేస్త|చేద్దా|తిన|కూర|बना|पका|खाना|रेसिपी|व्यंजन|சமை|செய்ய|செய்வ|சாப்பிட|உணவு|ரெசிபி|ಮಾಡ|ಅಡುಗೆ|ತಿನ್ನ|ಊಟ|ರೆಸಿಪಿ';
const howTo =
    'how to|how do i|how do you|how can i|recipe for|recipe of|ela|kaise|eppadi|hege|ఎలా|कैसे|எப்படி|ಹೇಗೆ';
const ready =
    'now|right now|have|i have|at home|available|ippudu|abhi|ippo|ఇప్పుడు|ఉన్నవాటితో|ఇంట్లో ఉన్న|अभी|घर में|இப்போ|வீட்டில் உள்ள|ಈಗ|ಮನೆಯಲ್ಲಿರುವ';

// ── Kinds of food ────────────────────────────────────────────────────────

const boxWords =
    'lunchbox|lunch box|tiffin box|tiffin|school box|office box|dabba|లంచ్ బాక్స్|టిఫిన్ బాక్స్|లంచ్‌బాక్స్|బాక్స్|డబ్బా|टिफिन|लंच बॉक्स|डिब्बा|'
    'லஞ்ச் பாக்ஸ்|டிபன் பாக்ஸ்|பாக்ஸ்|ಲಂಚ್ ಬಾಕ್ಸ್|ಟಿಫಿನ್ ಬಾಕ್ಸ್|ಬಾಕ್ಸ್|ಡಬ್ಬಿ';
const breakfastWords =
    'breakfast|morning|nashta|nasta|udayam|అల్పాహారం|ఉదయం|పొద్దున|టిఫిన్|బ్రేక్ ఫాస్ట్|नाश्ता|नाश्ते|सुबह|காலை|டிபன்|ಬೆಳಗ್ಗೆ|ಬೆಳಿಗ್ಗೆ|ತಿಂಡಿ';
const lunchWords = 'lunch|afternoon|madhyanam|dopahar|మధ్యాహ్నం|లంచ్|दोपहर|लंच|மதிய|லஞ்ச்|ಮಧ್ಯಾಹ್ನ';
const snackWords =
    'snack|snacks|evening|saayantram|shaam|సాయంత్రం|చిరుతిండి|స్నాక్|शाम|स्नैक|சாயங்கால|மாலை|சிற்றுண்டி|நொறுக்கு|ಸಂಜೆ|ಕುರುಕಲು|ಸ್ನ್ಯಾಕ್';
const dinnerWords = 'dinner|night|supper|tonight|raatri|raat|రాత్రి|డిన్నర్|रात|डिनर|இரவு|ராத்திரி|டின்னர்|ರಾತ್ರಿ';
const quickWords = 'quick|quickly|fast|easy|hurry|simple|tvaraga|jaldi|త్వరగా|తొందరగా|సులభ|जल्दी|झटपट|आसान|சீக்கிர|விரைவ|எளிதான|ಬೇಗ|ಸುಲಭ';
const fastingWords = 'fasting|vrat|upvas|upavasam|ekadashi|ఉపవాస|ఏకాదశి|व्रत|उपवास|एकादशी|விரத|ஏகாதசி|ಉಪವಾಸ|ಏಕಾದಶಿ';
const proteinWords = 'protein|ప్రోటీన్|प्रोटीन|புரத|புரோட்டீன்|ಪ್ರೋಟೀನ್';
const carbWords = 'low carb|less carb|keto|తక్కువ కార్బ్|कम कार्ब|குறைந்த கார்ப்|ಕಡಿಮೆ ಕಾರ್ಬ್';
const diabeticWords =
    'diabetic|diabetes|sugar patient*|షుగర్|మధుమేహ|डायबिटीज|मधुमेह|शुगर|நீரிழிவு|சர்க்கரை நோய்|சுகர்|ಮಧುಮೇಹ|ಶುಗರ್|ಸಕ್ಕರೆ ಕಾಯಿಲೆ';
const lightWords = 'light|weight loss|lose weight|low calorie|healthy|బరువు|తేలిక|ఆరోగ్యకర|वजन|हल्का|हेल्दी|எடை|லேசான|ಹಗುರ|ತೂಕ|ಆರೋಗ್ಯಕರ';
const kidWords = 'kid|kids|child|children|school|baby|toddler|పిల్లల|स्कूल|बच्च|குழந்தை|பள்ளி|ಮಕ್ಕಳ|ಶಾಲೆ|స్కూల్';
const dessertWords = 'dessert|sweets|sweet|teepi|meetha|తీపి|స్వీట్|मीठा|मिठाई|स्वीट|இனிப்பு|ஸ்வீட்|ಸಿಹಿ|ಸ್ವೀಟ್';
const meatWords = 'non veg|nonveg|non vegetarian|meat|మాంసాహార|నాన్ వెజ్|నాన్‌వెజ్|मांसाहारी|नॉन वेज|नॉनवेज|அசைவ|ಮಾಂಸಾಹಾರ|ನಾನ್ ವೆಜ್|ನಾನ್‌ವೆಜ್';
const vegWords = 'veg|vegetarian|శాకాహార|వెజ్|शाकाहारी|वेज|சைவ|ಸಸ್ಯಾಹಾರ|ವೆಜ್';

/// Region id → its names.
const regionWords = {
  'Andhra': 'andhra|ఆంధ్ర|आंध्र|ஆந்திர|ಆಂಧ್ರ',
  'Telangana': 'telangana|hyderabadi|తెలంగాణ|హైదరాబాద్|तेलंगाना|हैदराबादी|தெலங்கானா|ಹೈದರಾಬಾದ್|ತೆಲಂಗಾಣ',
  'Tamil': 'tamil|tamilnadu|chettinad|తమిళ|तमिल|தமிழ்நாட்டு|தமிழ்|செட்டிநாடு|ತಮಿಳು',
  'Karnataka': 'karnataka|kannada|mangalore|udupi|కర్ణాటక|कर्नाटक|கர்நாடக|ಕರ್ನಾಟಕ|ಮಂಗಳೂರು|ಉಡುಪಿ',
  'Kerala': 'kerala|malabar|కేరళ|केरल|கேரள|ಕೇರಳ',
  'Punjabi': 'punjabi|punjab|పంజాబీ|पंजाबी|பஞ்சாபி|ಪಂಜಾಬಿ',
  'Uttar Pradesh': 'uttar pradesh|lucknow|awadhi|ఉత్తర ప్రదేశ్|उत्तर प्रदेश|लखनवी|अवधी|உத்தர பிரதேச|ಉತ್ತರ ಪ್ರದೇಶ',
  'Rajasthani': 'rajasthani|rajasthan|రాజస్థాన|राजस्थानी|ராஜஸ்தானி|ರಾಜಸ್ಥಾನಿ',
  'Gujarati': 'gujarati|gujarat|గుజరాతీ|गुजराती|குஜராத்தி|ಗುಜರಾತಿ',
  'Maharashtrian': 'maharashtrian|maharashtra|marathi|మహారాష్ట్ర|महाराष्ट्र|मराठी|மகாராஷ்டிர|ಮಹಾರಾಷ್ಟ್ರ',
  'Goan': 'goan|goa|గోవా|गोवा|கோவா|ಗೋವಾ',
  'Bengali': 'bengali|bengal|బెంగాలీ|बंगाली|வங்காள|பெங்காலி|ಬಂಗಾಳಿ',
  'Odia': 'odia|odisha|orissa|ఒడిశా|ఒడియా|ओडिया|ओडिशा|ஒடியா|ஒடிசா|ಒಡಿಯಾ|ಒಡಿಶಾ',
  'Bihari': 'bihari|bihar|బీహారీ|बिहारी|பீகாரி|ಬಿಹಾರಿ',
  'Kashmiri': 'kashmiri|kashmir|కాశ్మీరీ|कश्मीरी|காஷ்மீரி|ಕಾಶ್ಮೀರಿ',
  'Madhya Pradesh': 'madhya pradesh|bhopali|indori|మధ్య ప్రదేశ్|मध्य प्रदेश|भोपाली|इंदौरी|மத்திய பிரதேச|ಮಧ್ಯ ಪ್ರದೇಶ',
  'North East': 'north east|northeast|assamese|assam|manipur*|naga|ఈశాన్య|असमिया|पूर्वोत्तर|வடகிழக்கு|அசாமிய|ಈಶಾನ್ಯ|ಅಸ್ಸಾಮಿ',
};

// ── Best left to a person, a doctor or the AI ────────────────────────────

const notForBook =
    'why|safe|good for|bad for|pregnan*|medicine|doctor|disease|history|weather|who|price of|clean|wash|'
    'freez*|frozen|ఫ్రీజర|फ्रीजर|फ़्रीज़र|ப்ரீச|ಫ್ರೀಜರ|'
    'ఎందుకు|మంచిదా|తినవచ్చా|తినొచ్చా|గర్భిణ|क्यों|अच्छा है|खा सकते|गर्भव|ஏன்|நல்லதா|சாப்பிடலாமா|கர்ப்ப|ಯಾಕೆ|ಏಕೆ|ಒಳ್ಳೆಯದ|ತಿನ್ನಬಹುದ|ಗರ್ಭಿಣಿ';
const helloWords =
    'hi|hello|hey|namaste|namaskaram|vanakkam|namaskara|help|what can you do|thanks|thank you|'
    'హాయ్|నమస్తే|నమస్కారం|సహాయం|ధన్యవాద|नमस्ते|मदद|धन्यवाद|शुक्रिया|வணக்கம்|உதவி|நன்றி|ನಮಸ್ಕಾರ|ನಮಸ್ತೆ|ಸಹಾಯ|ಧನ್ಯವಾದ';
