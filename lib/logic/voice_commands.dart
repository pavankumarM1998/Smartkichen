import 'quick_add.dart' show withoutDots;

enum Say { next, back, repeat, timer, ingredients, finish }

/// What someone with flour on their hands might say. English words work in
/// every language, because most Indian kitchens mix them in.
const _words = {
  Say.finish: [
    'finish', 'finished', 'all done', //
    'పూర్తి', 'అయిపోయింది',
    'खत्म', 'ख़त्म', 'हो गया', 'पूरा',
    'முடிந்தது', 'முடிஞ்சது', 'முடிஞ்சுது',
    'ಮುಗಿಯಿತು', 'ಮುಗೀತು', 'ಆಯ್ತು',
  ],
  Say.repeat: [
    'repeat', 'again', 'once more', //
    'మళ్ళీ', 'మళ్లీ', 'ఇంకోసారి', 'మరోసారి',
    'फिर से', 'दोबारा', 'दुबारा', 'एक बार और',
    'மீண்டும்', 'மறுபடி', 'திரும்ப', 'இன்னொரு முறை', 'இன்னொரு தடவை',
    'ಮತ್ತೆ', 'ಇನ್ನೊಮ್ಮೆ', 'ಮತ್ತೊಮ್ಮೆ',
  ],
  Say.back: [
    'back', 'previous', //
    'వెనక్కి', 'వెనుక', 'ముందుది', 'ముందు దశ',
    'पीछे', 'पिछला', 'पिछली',
    'பின்னால்', 'முந்தைய', 'முன்னாடி',
    'ಹಿಂದೆ', 'ಹಿಂದಿನ',
  ],
  Say.timer: ['timer', 'టైమర్', 'टाइमर', 'டைமர்', 'டைமர', 'ಟೈಮರ್'],
  Say.ingredients: [
    'ingredients', 'how much', //
    'కావలసినవి', 'ఎంత',
    'सामग्री', 'कितना', 'कितनी',
    'பொருட்கள்', 'பொருள்', 'தேவையான', 'எவ்வளவு',
    'ಸಾಮಗ್ರಿ', 'ಬೇಕಾಗುವ', 'ಎಷ್ಟು',
  ],
  Say.next: [
    'next', 'continue', 'go on', //
    'తర్వాత', 'తరువాత', 'తరవాత', 'నెక్స్ట్',
    'आगे', 'अगला', 'अगली', 'नेक्स्ट',
    'அடுத்த', 'அடுத்து', 'நெக்ஸ்ட்',
    'ಮುಂದೆ', 'ಮುಂದಿನ', 'ನೆಕ್ಸ್ಟ್',
  ],
};

/// Kitchens are noisy, so only short phrases count: a long sentence that
/// happens to contain "next" is somebody talking. While the person is still
/// speaking ([last] is false) only one or two words are enough to be sure.
Say? commandIn(String heard, {bool last = true}) {
  final s = withoutDots(heard).toLowerCase().trim();
  if (s.isEmpty || s.split(RegExp(r'\s+')).length > (last ? 5 : 2)) return null;
  for (final e in _words.entries) {
    if (e.value.any((w) => RegExp(r'^[a-z ]+$').hasMatch(w) ? RegExp('\\b$w\\b').hasMatch(s) : s.contains(withoutDots(w)))) {
      return e.key;
    }
  }
  return null;
}
