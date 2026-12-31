import 'dart:io';

import 'package:cookgenie/data/dish_photos.dart';
import 'package:cookgenie/data/recipes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final files = {
    for (final f in Directory('assets/dishes').listSync().whereType<File>())
      f.uri.pathSegments.last.replaceAll('.webp', ''): f,
  };

  test('every built-in dish has a photo, and no photo is left over', () {
    final ids = {for (final r in builtInRecipes) r.id};
    expect(ids.difference(files.keys.toSet()), isEmpty, reason: 'dishes without a photo');
    expect(files.keys.toSet().difference(ids), isEmpty, reason: 'photos without a dish');
    expect(dishPhotos.keys.toSet(), ids, reason: 'credits');
  });

  test('no two dishes share a photo', () {
    expect({for (final p in dishPhotos.values) p.page}.length, dishPhotos.length);
    final seen = <int, String>{}, same = <String>[];
    files.forEach((id, f) {
      final first = seen.putIfAbsent(Object.hashAll(f.readAsBytesSync()), () => id);
      if (first != id) same.add('$first = $id');
    });
    expect(same, isEmpty);
  });

  test('photos are small enough to keep the app light', () {
    final big = [
      for (final MapEntry(key: id, value: f) in files.entries)
        if (f.lengthSync() > 260 * 1024) '$id: ${f.lengthSync() ~/ 1024} KB',
    ];
    expect(big, isEmpty);
    expect(files.values.fold(0, (a, f) => a + f.lengthSync()), lessThan(26 * 1024 * 1024));
  });

  test('every credit names the photo, its author and a licence that allows use', () {
    for (final MapEntry(key: id, value: p) in dishPhotos.entries) {
      expect(p.title.trim(), isNotEmpty, reason: id);
      expect(p.author.trim(), isNotEmpty, reason: id);
      expect(p.license, matches(r'^(CC0|CC BY(-SA)? \d\.\d|Public domain)$'), reason: id);
      expect(p.licenseUrl.startsWith('https://') || p.license == 'Public domain', isTrue, reason: id);
      expect(p.page, startsWith('https://commons.wikimedia.org/wiki/File:'), reason: id);
      expect('${p.title}${p.author}', isNot(matches(r'<[a-z/]|&[a-z]+;')), reason: id);
    }
  });
}
