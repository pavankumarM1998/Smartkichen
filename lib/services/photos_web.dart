import 'dart:typed_data';

import 'browser.dart';

Future<void> write(String name, Uint8List bytes) => putFile(name, bytes);
Future<Uint8List?> read(String name) => getFile(name);
Future<void> remove(String name) => dropFile(name);
