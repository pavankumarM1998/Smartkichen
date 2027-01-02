import 'dart:convert';

import 'package:cookgenie/services/device.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Plays the phone's side of the speech plugin.
void main() {
  final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const channel = MethodChannel('plugin.csdcorp.com/speech_to_text');
  final calls = <String>[];

  // The plugin reports to the first one only, and the app has just one.
  final ears = Ears();

  Future<void> phone(String method, Object arg) => messenger.handlePlatformMessage(
    channel.name,
    channel.codec.encodeMethodCall(MethodCall(method, arg)),
    (_) {},
  );
  Future<void> says(List<String> words, {bool last = false}) => phone(
    'textRecognition',
    jsonEncode({
      'alternates': [
        for (final w in words) {'recognizedWords': w, 'confidence': .9},
      ],
      'resultType': last ? 2 : 0,
    }),
  );

  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(channel, (c) async {
      calls.add(c.method);
      return true;
    });
  });

  test('a late answer to the last turn is not taken for the next one', () async {
    final first = <String>[], second = <String>[];
    expect(await ears.listen('en', (t, _) => first.add(t), () {}, command: true), isTrue);
    await says(['next']);
    await ears.stop();
    final again = ears.listen('en', (t, _) => second.add(t), () {}, command: true);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(calls.where((c) => c == 'listen').length, 1, reason: 'the phone is still busy with the first turn');
    await says(['next'], last: true);
    expect(await again, isTrue);
    expect(calls.where((c) => c == 'listen').length, 2);
    await says(['back']);
    expect(first, ['next']);
    expect(second, ['back']);
    await ears.stop();
  });

  test('a phone that never answers does not block the next turn', () async {
    await ears.listen('en', (_, _) {}, () {}, command: true);
    await ears.stop();
    final watch = Stopwatch()..start();
    expect(await ears.listen('en', (_, _) {}, () {}, command: true), isTrue);
    expect(watch.elapsedMilliseconds, inInclusiveRange(700, 2000));
    expect(calls.where((c) => c == 'listen').length, 2);
    await ears.stop();
  });

  test('stopping while waiting for the phone means it does not start', () async {
    await ears.listen('en', (_, _) {}, () {}, command: true);
    await ears.stop();
    final again = ears.listen('en', (_, _) {}, () {}, command: true);
    await ears.stop();
    expect(await again, isTrue);
    expect(calls.where((c) => c == 'listen').length, 1);
    expect(ears.listening, isFalse);
  });

  test('talk that is not a command does not leave the phone deaf', () async {
    var ended = 0;
    await ears.listen('en', (_, _) {}, () => ended++, command: true);
    await says(['is the dal ready yet'], last: true);
    expect(ended, 1);
    expect(ears.listening, isFalse);

    await ears.listen('en', (_, _) {}, () => ended++, command: true);
    await says(['']);
    await phone('notifyStatus', 'notListening');
    expect(ended, 2, reason: 'noise without words');
  });

  test('a list of food waits for the last words', () async {
    final heard = <String>[];
    var ended = 0;
    await ears.listen('en', (t, _) => heard.add(t), () => ended++);
    await says(['two onions']);
    await phone('notifyStatus', 'notListening');
    expect(ended, 0);
    await says(['two onions and milk'], last: true);
    await phone('notifyStatus', 'done');
    expect(heard.last, 'two onions and milk');
    expect(ended, 1);
  });

  test('second guesses count for commands only', () async {
    final command = <String>[], list = <String>[];
    await ears.listen('en', (t, _) => command.add(t), () {}, command: true);
    await says(['text', 'next'], last: true);
    await ears.stop();
    await ears.listen('en', (t, _) => list.add(t), () {});
    await says(['two onions', 'too onions'], last: true);
    await ears.stop();
    expect(command, ['text', 'next']);
    expect(list, ['two onions']);
  });
}
