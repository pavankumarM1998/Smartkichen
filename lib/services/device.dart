import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:timezone/timezone.dart' as tz;

import '../core/l10n.dart';
import '../logic/calendar.dart';
import '../logic/kitchen.dart';
import '../models.dart';
import 'browser.dart' as browser;

bool get _phone =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

/// Reads recipe steps aloud with the phone's own voices, so it works offline.
class Voice {
  final _tts = FlutterTts();
  var _waits = false;

  /// Returns when it has finished speaking; false when the phone has no voice
  /// for that language.
  Future<bool> speak(String text, String lang) async {
    try {
      final code = '$lang-IN';
      if (!_waits) {
        await _tts.awaitSpeakCompletion(true);
        _waits = true;
      }
      await _tts.stop();
      if (kIsWeb) {
        final voice = await browser.voiceFor(lang);
        if (voice == null) return false;
        await _tts.setLanguage(voice);
      } else {
        if (await _tts.isLanguageAvailable(code) != true) return false;
        await _tts.setLanguage(code);
      }
      await _tts.setSpeechRate(kIsWeb ? 0.9 : 0.45);
      await _tts.speak(text);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}

/// Speech to text with the phone's own recogniser.
class Ears {
  final _speech = SpeechToText();
  void Function(String text, bool last)? _heard;
  VoidCallback? _ended;

  /// Counts turns, so that a late answer to one turn is never taken for the
  /// next: the same "next" twice would skip a step of the recipe.
  int _turn = 0;

  /// The phone is recording for the current turn.
  bool _live = false;

  /// The phone has given its last answer for the current turn.
  bool _said = false;

  /// The current turn waits for a command, not for a list of food.
  bool _command = false;

  /// Set while the phone still has to finish a turn that was stopped.
  Completer<void>? _closing;

  bool get listening => _ended != null;

  /// Listens until the person pauses. [heard] gets the words so far and
  /// [ended] is called once at the end. Returns false when the phone can't
  /// listen or the microphone isn't allowed.
  ///
  /// For a spoken [command] the phone itself decides when the person is done;
  /// a fixed pause would cut off a word every few seconds. It is told to expect
  /// a short phrase, because in dictation it drops half of all single words as
  /// noise. Its second guesses are passed on too, as unfinished text.
  Future<bool> listen(
    String lang,
    void Function(String text, bool last) heard,
    VoidCallback ended, {
    bool command = false,
  }) async {
    if (_live) await stop();
    final turn = ++_turn;
    try {
      final ok = await _speech.initialize(
        onError: (e) {
          debugPrint('Speech: ${e.errorMsg}');
          _over();
        },
        onStatus: (s) {
          // "Done" never comes when the phone heard noise but no words.
          if (s == SpeechToText.doneStatus || (_command && s == SpeechToText.notListeningStatus)) _over();
        },
      );
      if (!ok) return false;
      await _closing?.future.timeout(const Duration(milliseconds: 800), onTimeout: () {});
      if (turn != _turn) return true;
      _closing = null;
      _heard = heard;
      _ended = ended;
      _live = true;
      _said = false;
      _command = command;
      await _speech.listen(
        onResult: (r) {
          if (r.finalResult && _closing?.isCompleted == false) _closing!.complete();
          if (turn != _turn) return;
          _said = r.finalResult;
          _heard?.call(r.recognizedWords, r.finalResult);
          if (command) {
            for (final a in r.alternates.skip(1)) {
              _heard?.call(a.recognizedWords, false);
            }
            // Not a command: listen again without waiting for the phone.
            if (r.finalResult && turn == _turn) {
              final f = _ended;
              stop();
              f?.call();
            }
          }
        },
        listenOptions: SpeechListenOptions(
          localeId: kIsWeb ? '$lang-IN' : '${lang}_IN',
          listenMode: command ? ListenMode.search : ListenMode.dictation,
          cancelOnError: true,
          pauseFor: command ? null : const Duration(seconds: 4),
          listenFor: Duration(seconds: command ? 20 : 50),
        ),
      );
      return true;
    } catch (e) {
      debugPrint('Speech: $e');
      _live = false;
      _heard = null;
      _ended = null;
      return false;
    }
  }

  /// The phone says the turn is over.
  void _over() {
    final f = _ended;
    if (f == null) return;
    _live = false;
    _heard = null;
    _ended = null;
    f();
  }

  /// Stops without calling back.
  Future<void> stop() async {
    _turn++;
    _heard = null;
    _ended = null;
    if (!_live) return;
    _live = false;
    try {
      if (_said) return await _speech.cancel();
      _closing = Completer();
      await _speech.stop();
    } catch (_) {}
  }
}

/// Use-soon reminders in the morning, and kitchen timers.
class Reminders {
  final _plugin = FlutterLocalNotificationsPlugin();
  var _ready = false;

  bool get supported => _phone;

  Future<void> _init() async {
    if (_ready) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notify'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _ready = true;
  }

  Future<bool> askPermission() async {
    if (!_phone) return false;
    try {
      await _init();
      if (defaultTargetPlatform == TargetPlatform.android) {
        return await _plugin
                .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
                ?.requestNotificationsPermission() ??
            false;
      }
      return await _plugin
              .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
              ?.requestPermissions(alert: true, sound: true) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<void> reschedule(List<PantryItem> pantry, Profile p, Gas gas) async {
    if (!_phone) return;
    try {
      await _init();
      for (var i = 0; i < 20; i++) {
        await _plugin.cancel(id: 100 + i);
      }
      if (!p.reminders) return;
      final now = DateTime.now();
      final all = [...planReminders(pantry, p, now), ...otherReminders(gas, p, now)];
      for (final (i, r) in all.take(20).indexed) {
        await _plugin.zonedSchedule(
          id: 100 + i,
          title: r.title,
          body: r.body,
          // The exact moment is what matters here, so UTC is enough.
          scheduledDate: tz.TZDateTime.from(r.at, tz.UTC),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails('expiry', 'Use-soon reminders'),
            iOS: DarwinNotificationDetails(),
          ),
        );
      }
    } catch (e) {
      debugPrint('Reminders: $e');
    }
  }

  static const _timer = NotificationDetails(
    android: AndroidNotificationDetails(
      'timer',
      'Kitchen timers',
      importance: Importance.max,
      priority: Priority.max,
      category: AndroidNotificationCategory.alarm,
    ),
    iOS: DarwinNotificationDetails(interruptionLevel: InterruptionLevel.timeSensitive),
  );

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Opens the phone's "Alarms & reminders" page for this app. True when the
  /// person allowed it.
  Future<bool> askExact() async {
    try {
      return await _android?.requestExactAlarmsPermission() ?? true;
    } catch (_) {
      return false;
    }
  }

  /// Lets a kitchen timer ring while another app is open or the screen is off.
  /// False when the phone may then deliver it some minutes late.
  Future<bool> scheduleTimer(int step, DateTime at, String text) async {
    if (kIsWeb) browser.ringAt(step, at);
    if (!await askPermission()) return true;
    try {
      // One that has rung may still be on show.
      await _plugin.cancel(id: 500 + step);
      final exact = await _android?.canScheduleExactNotifications() ?? true;
      await _plugin.zonedSchedule(
        id: 500 + step,
        title: 'CookGenie',
        body: text,
        scheduledDate: tz.TZDateTime.from(at, tz.UTC),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        notificationDetails: _timer,
      );
      return exact;
    } catch (e) {
      debugPrint('Timer: $e');
      return true;
    }
  }

  /// Rings now. Replaces the scheduled one, which the phone may deliver late.
  Future<void> ringTimer(int step, String text) async {
    if (!_phone) return;
    try {
      await _init();
      await _plugin.cancel(id: 500 + step);
      await _plugin.show(id: 500 + step, title: 'CookGenie', body: text, notificationDetails: _timer);
    } catch (e) {
      debugPrint('Timer: $e');
    }
  }

  Future<void> cancelTimer(int step) async {
    if (kIsWeb) browser.stopRing(step);
    if (!_phone) return;
    try {
      await _init();
      await _plugin.cancel(id: 500 + step);
    } catch (_) {}
  }
}

class Reminder {
  final DateTime at;
  final String title, body;
  const Reminder(this.at, this.title, this.body);
}

/// For the next two weeks: a reminder on any morning when food expires that
/// day or the next.
List<Reminder> planReminders(List<PantryItem> pantry, Profile p, DateTime now) {
  final out = <Reminder>[];
  String tr(String en, String te, [List<Object?> args = const []]) => trIn(p.lang, en, te, args);
  for (var d = 0; d < 14; d++) {
    final day = addDays(now, d);
    final at = DateTime(day.year, day.month, day.day, p.reminderHour, p.reminderMinute);
    if (!at.isAfter(now)) continue;
    final names = [
      for (final i in pantry)
        if (i.expiry != null && {0, 1}.contains(daysBetween(day, i.expiry!))) i.label(p.lang),
    ];
    if (names.isEmpty) continue;
    final shown = names.take(3).join(', ');
    final more = names.length > 3 ? ' +${names.length - 3}' : '';
    out.add(
      Reminder(
        at,
        tr('Use these first', 'ఇవి ముందు వాడండి'),
        tr('{0}. See what you can cook with them.', '{0}. వీటితో ఏం వండవచ్చో చూడండి.', ['$shown$more']),
      ),
    );
  }
  return out;
}

/// Gas to book, and an evening note before a fasting day.
List<Reminder> otherReminders(Gas gas, Profile p, DateTime now) {
  String tr(String en, String te, [List<Object?> args = const []]) => trIn(p.lang, en, te, args);
  final out = <Reminder>[];
  final book = gas.booked ? null : gasBookBy(gas, p.people);
  if (book != null) {
    var at = DateTime(book.year, book.month, book.day, p.reminderHour, p.reminderMinute);
    if (!at.isAfter(now)) at = addDays(dayOf(now), 1).add(Duration(hours: p.reminderHour, minutes: p.reminderMinute));
    out.add(
      Reminder(
        at,
        tr('Book the gas cylinder', 'గ్యాస్ సిలిండర్ బుక్ చేయండి'),
        tr('It should run out in about a week.', 'ఇంకో వారంలో అయిపోవచ్చు.'),
      ),
    );
  }
  for (var d = 1; d <= 14 && out.length < 6; d++) {
    final day = addDays(now, d);
    // Weekly fasts are a habit; only the ones that move need a reminder.
    if (p.fastDays.contains('${day.weekday}') || !fastingOn(p, day)) continue;
    final at = DateTime(day.year, day.month, day.day - 1, 18);
    if (!at.isAfter(now)) continue;
    out.add(
      Reminder(
        at,
        tr('Fasting day tomorrow', 'రేపు ఉపవాసం'),
        tr('See what you can cook without grains and dals.', 'ధాన్యాలు, పప్పులు లేకుండా ఏం వండవచ్చో చూడండి.'),
      ),
    );
  }
  return out;
}
