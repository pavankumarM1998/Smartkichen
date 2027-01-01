import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart';

// ── Kitchen timers ─────────────────────────────────────────────────────────

AudioContext? _audio;
final _bells = <int, List<OscillatorNode>>{};

/// Rings at [at]. The bell is handed to the browser's sound clock right away:
/// that clock keeps running in a tab nobody looks at, where the timers of a
/// page may be a minute late.
void ringAt(int id, DateTime at) {
  stopRing(id);
  final sound = _audio ??= AudioContext();
  sound.resume();
  final from = sound.currentTime + at.difference(DateTime.now()).inMilliseconds / 1000;
  _bells[id] = [
    // Three times "ding-dong".
    for (var i = 0; i < 6; i++) _bell(sound, from + (i ~/ 2) * 1.1 + (i % 2) * .32, i.isEven ? 1046.5 : 784),
  ];
}

OscillatorNode _bell(AudioContext sound, double at, double pitch) {
  final gain = sound.createGain(), tone = sound.createOscillator();
  tone.type = 'triangle';
  tone.frequency.value = pitch;
  gain.gain.setValueAtTime(.0001, at);
  gain.gain.exponentialRampToValueAtTime(.55, at + .015);
  gain.gain.exponentialRampToValueAtTime(.0001, at + .75);
  tone.connect(gain);
  gain.connect(sound.destination);
  tone.start(at);
  tone.stop(at + .8);
  return tone;
}

void stopRing(int id) {
  for (final b in _bells.remove(id) ?? const <OscillatorNode>[]) {
    b.disconnect();
  }
}

// ── Reading aloud ──────────────────────────────────────────────────────────

/// The name of the browser's voice for a language, such as "te-IN", or null
/// when it has none. An English voice would read Telugu letters as nothing.
Future<String?> voiceFor(String lang) async {
  final speech = window.speechSynthesis;
  var all = speech.getVoices().toDart;
  // The list comes a moment after the first question.
  for (var i = 0; all.isEmpty && i < 12; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    all = speech.getVoices().toDart;
  }
  String plain(SpeechSynthesisVoice v) => v.lang.replaceAll('_', '-').toLowerCase();
  final fit = [
    for (final v in all)
      if (plain(v) == lang || plain(v).startsWith('$lang-')) v,
  ];
  return (fit.where((v) => plain(v) == '$lang-in').firstOrNull ?? fit.firstOrNull)?.lang;
}

// ── The window ─────────────────────────────────────────────────────────────

/// Shown on the tab, in the history and in bookmarks.
void nameWindow(String title) => document.title = title;

/// The browser's own bar on a phone, and the title bar of the installed app:
/// 0xRRGGBB. web/index.html has the colours for the time before that.
void tintWindow(int rgb) {
  final all = document.querySelectorAll('meta[name="theme-color"]');
  for (var i = 0; i < all.length; i++) {
    final meta = all.item(i) as HTMLMetaElement;
    meta.removeAttribute('media');
    meta.content = '#${rgb.toRadixString(16).padLeft(6, '0')}';
  }
}

/// Where the app lives, such as https://cookgenie.pages.dev
String get address => window.location.origin;

// ── Photos ─────────────────────────────────────────────────────────────────

/// Photos go into the browser's database: its simple store holds only about
/// 5 MB in all, and the lists and recipes need that.
Future<IDBObjectStore> _store(String mode) async {
  final ask = window.indexedDB.open('cookgenie', 1);
  ask.onupgradeneeded = ((Event _) {
    (ask.result as IDBDatabase).createObjectStore('photos');
  }).toJS;
  await _done(ask);
  final db = ask.result as IDBDatabase;
  final work = db.transaction('photos'.toJS, mode);
  work.oncomplete = ((Event _) => db.close()).toJS;
  return work.objectStore('photos');
}

Future<void> _done(IDBRequest r) {
  final c = Completer<void>();
  r.onsuccess = ((Event _) => c.complete()).toJS;
  r.onerror = ((Event _) => c.completeError(StateError(r.error?.message ?? 'database'))).toJS;
  return c.future;
}

Future<void> putFile(String name, Uint8List bytes) async => _done((await _store('readwrite')).put(bytes.toJS, name.toJS));

Future<Uint8List?> getFile(String name) async {
  final ask = (await _store('readonly')).get(name.toJS);
  await _done(ask);
  final got = ask.result;
  return got.isA<JSUint8Array>() ? (got as JSUint8Array).toDart : null;
}

Future<void> dropFile(String name) async => _done((await _store('readwrite')).delete(name.toJS));
