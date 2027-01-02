// Gets a finished web build ready to go online. Run from the project folder, after "flutter build web":
//
//   dart run tool/web/pack.dart            only prepares build/web
//   dart run tool/web/pack.dart --server   also puts it into server/public, next to the server
//
// It gives the program a name of its own for every build, so that browsers can keep it for good, leaves the letters of
// three languages for later (lib/core/fonts.dart), tells sw.js what belongs to this build, and removes unused files.
import 'dart:convert';
import 'dart:io';

final web = Directory('build/web');
String at(String path) => '${web.path}/$path';

/// A short code that changes when a file changes.
String code(Iterable<List<int>> files) {
  var a = 0xcbf29ce4, b = 0x84222325;
  for (final f in files) {
    for (final x in f) {
      a = ((a ^ x) * 0x01000193) & 0xffffffff;
      b = ((b + x) * 0x85ebca6b ^ (b >> 13)) & 0xffffffff;
    }
  }
  return (a.toRadixString(16).padLeft(8, '0') + b.toRadixString(16).padLeft(8, '0')).substring(0, 12);
}

void change(String path, Map<Pattern, String> to) {
  final f = File(at(path));
  var text = f.readAsStringSync();
  to.forEach((from, with_) {
    if (!text.contains(from)) throw StateError('$path has no "$from". Build again before packing.');
    text = text.replaceAll(from, with_);
  });
  f.writeAsStringSync(text);
}

void main(List<String> args) {
  final program = File(at('main.dart.js'));
  if (!program.existsSync()) {
    stderr.writeln('No new build in build/web. Run "flutter build web" first; README.md has the whole command.');
    exit(1);
  }

  // Only the letters that the first picture needs. Roboto is what Flutter would otherwise get from Google.
  final fonts = File(at('assets/FontManifest.json'));
  const later = {'AnekDevanagari', 'AnekTamil', 'AnekKannada'};
  final list = [
    for (final f in jsonDecode(fonts.readAsStringSync()) as List)
      if (!later.contains(f['family'])) f,
    for (final name in const ['NamesDevanagari', 'NamesTamil', 'NamesKannada'])
      {
        'family': name,
        'fonts': [
          {'asset': 'assets/fonts/$name.ttf'},
        ],
      },
    {
      'family': 'Roboto',
      'fonts': [
        {'asset': 'assets/fonts/AnekTelugu-400.ttf'},
      ],
    },
  ];
  for (final name in const ['NamesDevanagari', 'NamesTamil', 'NamesKannada']) {
    File('tool/web/$name.ttf').copySync(at('assets/assets/fonts/$name.ttf'));
  }
  fonts.writeAsStringSync(jsonEncode(list));

  // Not used by this kind of build.
  for (final f in web.listSync(recursive: true).whereType<File>()) {
    final path = f.path.replaceAll(r'\', '/');
    if (path.contains('/canvaskit/skwasm') || path.endsWith('.symbols') || path.endsWith('/flutter_service_worker.js') || path.endsWith('/flutter.js')) {
      f.deleteSync();
    }
  }

  final all = [for (final f in web.listSync(recursive: true).whereType<File>()) f]..sort((a, b) => a.path.compareTo(b.path));
  bool photo(File f) => f.path.replaceAll(r'\', '/').contains('/assets/dishes/');
  final name = 'main.${code([program.readAsBytesSync()])}.js';
  final app = code([for (final f in all) if (!photo(f)) f.readAsBytesSync()]);
  final photos = code([for (final f in all) if (photo(f)) f.readAsBytesSync()]);
  program.renameSync(at(name));
  change('flutter_bootstrap.js', {'"mainJsPath":"main.dart.js"': '"mainJsPath":"$name"'});
  // Files that are first asked for in the middle of using the app, perhaps without internet.
  final small = [
    for (final f in all)
      if (f.path.replaceAll(r'\', '/') case final p when p.contains('/assets/shaders/') || p.endsWith('/no_sleep.js')) p.substring(web.path.length),
  ];
  change('sw.js', {"'app-dev'": "'app-$app'", "'photos-dev'": "'photos-$photos'", 'SMALL = []': 'SMALL = ${jsonEncode(small)}'});

  // A new build must be seen at once, so the files without a name of their own carry it in the address.
  change('index.html', {'"flutter_bootstrap.js"': '"flutter_bootstrap.js?$app"', '"start.css"': '"start.css?$app"'});

  final size = all.fold<int>(0, (n, f) => n + (f.existsSync() ? f.lengthSync() : 0));
  stdout.writeln('Ready: $name, build $app, ${all.length} files, ${(size / 1e6).toStringAsFixed(1)} MB');

  if (!args.contains('--server')) return;
  final to = Directory('server/public');
  const own = {'_worker.js', '_routes.json', '_headers', '_redirects'};
  for (final f in to.listSync()) {
    if (!own.contains(f.uri.pathSegments.lastWhere((s) => s.isNotEmpty))) f.deleteSync(recursive: true);
  }
  for (final f in web.listSync(recursive: true).whereType<File>()) {
    final path = f.path.substring(web.path.length + 1);
    if (path.startsWith('.')) continue;
    final there = File('${to.path}/$path');
    there.parent.createSync(recursive: true);
    f.copySync(there.path);
  }
  stdout.writeln('Copied to ${to.path}');
}
