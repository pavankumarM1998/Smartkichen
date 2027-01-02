import 'dart:typed_data';

import 'photos_web.dart' if (dart.library.io) 'photos_io.dart' as store;

/// Photos of own recipes, by name. Filled when the app starts.
final photoCache = <String, Uint8List>{};

Future<String> savePhoto(String id, Uint8List bytes) async {
  await store.write(id, bytes);
  return id;
}

Future<Uint8List?> readPhoto(String name) async {
  try {
    return await store.read(name);
  } catch (_) {
    return null;
  }
}

Future<void> deletePhoto(String name) async {
  photoCache.remove(name);
  try {
    await store.remove(name);
  } catch (_) {}
}
