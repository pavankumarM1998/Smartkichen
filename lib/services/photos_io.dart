import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

Future<File> _file(String name) async {
  final d = Directory('${(await getApplicationDocumentsDirectory()).path}/recipe_photos');
  await d.create(recursive: true);
  return File('${d.path}/$name.jpg');
}

Future<void> write(String name, Uint8List bytes) async => (await _file(name)).writeAsBytes(bytes, flush: true);
Future<Uint8List?> read(String name) async {
  final f = await _file(name);
  return await f.exists() ? f.readAsBytes() : null;
}

Future<void> remove(String name) async => (await _file(name)).delete();
