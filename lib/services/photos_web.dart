import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

Future<void> write(String name, Uint8List bytes) async =>
    (await SharedPreferences.getInstance()).setString('photo_$name', base64Encode(bytes));
Future<Uint8List?> read(String name) async {
  final s = (await SharedPreferences.getInstance()).getString('photo_$name');
  return s == null ? null : base64Decode(s);
}

Future<void> remove(String name) async => (await SharedPreferences.getInstance()).remove('photo_$name');
