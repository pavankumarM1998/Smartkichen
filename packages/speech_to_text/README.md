# speech_to_text 7.4.0, with one fix

A copy of https://pub.dev/packages/speech_to_text 7.4.0 (BSD 3-Clause, see
LICENSE). 7.5.0 has the same fault and needs Flutter 3.44.

**The fix**, in `onEndOfSpeech` of `SpeechToTextPlugin.kt`: the timer that
reports "finished" one second after someone stops speaking now only counts for
the turn it was started in. Before, it ended the next turn, and hands-free
cooking went deaf for up to ten seconds after every command.

To go back to the published package once it is fixed there, delete this folder
and write `speech_to_text: ^x.y.z` in `pubspec.yaml`.
