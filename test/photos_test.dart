import 'dart:io';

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
  });

  test('no two dishes share a photo', () {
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
        if (f.lengthSync() > 100 * 1024) '$id: ${f.lengthSync() ~/ 1024} KB',
    ];
    expect(big, isEmpty);
    expect(files.values.fold(0, (a, f) => a + f.lengthSync()), lessThan(42 * 1024 * 1024));
  });

  test('every dish has its picture order, so any photo can be made again', () {
    final orders = {
      for (final f in Directory('tool/photos').listSync().whereType<File>())
        if (f.uri.pathSegments.last.startsWith('looks'))
          for (final l in f.readAsLinesSync())
            if (l.isNotEmpty && !l.startsWith('#')) l.split(':').first,
    };
    expect(orders, {for (final r in builtInRecipes) r.id});
  });
}
