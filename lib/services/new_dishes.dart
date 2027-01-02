import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models.dart';
import 'ai_service.dart';
import 'photos.dart';

/// The shared book: new dishes that were approved after this version of the
/// app came out. They are kept on the phone, so they also open without internet.
class NewDishes {
  final http.Client client;
  final String server;
  NewDishes({http.Client? client, this.server = AiService.serverUrl}) : client = client ?? http.Client();

  static const _file = 'new_dishes';
  int _upTo = 0;
  Map<String, Map<String, dynamic>> _dishes = {};
  String _lang = '';
  List<Recipe> _recipes = const [];

  /// The newest first.
  List<Recipe> recipes(String lang) {
    if (_dishes.isEmpty) return const [];
    if (lang != _lang) {
      _lang = lang;
      final all = _dishes.values.toList()..sort((a, b) => (b['changed'] as num).compareTo(a['changed'] as num));
      _recipes = [for (final d in all) ?_recipe(d, lang)];
    }
    return _recipes;
  }

  static Recipe? _recipe(Map<String, dynamic> d, String lang) {
    try {
      return AiService.recipeFromServer(
        d,
        lang,
        id: 'net_${d['id']}',
        photo: d['photo'] == true ? 'net_${d['id']}_${d['changed']}' : null,
      );
    } catch (e) {
      debugPrint('New dish ${d['id']}: $e');
      return null;
    }
  }

  /// What an earlier look brought.
  Future<void> load() async {
    if (server.isEmpty) return;
    final b = await readPhoto(_file);
    if (b == null) return;
    try {
      final Map<String, dynamic> j = jsonDecode(utf8.decode(b));
      _dishes = {for (final d in j['dishes'] as List) d['id']: d as Map<String, dynamic>};
      _upTo = j['upTo'];
      _lang = '';
    } catch (e) {
      debugPrint('New dishes: $e');
    }
  }

  /// Fetches what changed. True when something did, null when it didn't work.
  Future<bool?> look() async {
    if (server.isEmpty) return false;
    final dishes = {..._dishes};
    var upTo = _upTo;
    try {
      for (var more = true; more;) {
        final r = await client.get(Uri.parse('$server/dishes?since=$upTo')).timeout(const Duration(seconds: 40));
        if (r.statusCode != 200) return null;
        final Map<String, dynamic> j = jsonDecode(utf8.decode(r.bodyBytes));
        for (final d in (j['dishes'] as List).cast<Map<String, dynamic>>()) {
          // The id becomes part of a file name.
          if (!RegExp(r'^[\w-]{1,20}$').hasMatch('${d['id']}')) continue;
          _dropPhoto(dishes[d['id']]);
          dishes[d['id']] = d;
        }
        for (final id in j['gone'] as List) {
          _dropPhoto(dishes.remove(id));
        }
        more = j['more'] == true && (j['upTo'] as int) > upTo;
        upTo = j['upTo'];
      }
    } catch (e) {
      debugPrint('New dishes: $e');
      return null;
    }
    if (upTo == _upTo) return false;
    _dishes = dishes;
    _upTo = upTo;
    _lang = '';
    try {
      await savePhoto(_file, utf8.encode(jsonEncode({'upTo': upTo, 'dishes': dishes.values.toList()})));
    } catch (e) {
      debugPrint('New dishes: $e');
    }
    return true;
  }

  static void _dropPhoto(Map<String, dynamic>? d) {
    if (d != null && d['photo'] == true) deletePhoto('net_${d['id']}_${d['changed']}');
  }

  /// The photo named [name], from the phone or, the first time, from the server.
  static Future<Uint8List?> photo(String name) async {
    final have = await readPhoto(name);
    if (have != null || AiService.serverUrl.isEmpty) return have;
    final id = name.split('_')[1];
    final r = await http.get(Uri.parse('${AiService.serverUrl}/dishes/$id.jpg')).timeout(const Duration(seconds: 40));
    if (r.statusCode != 200) return null;
    await savePhoto(name, r.bodyBytes);
    return r.bodyBytes;
  }

  /// Offers a dish Genie made to everyone. The owner of the app looks at it first.
  Future<void> offer(Recipe r, String phone) async {
    final http.Response a;
    try {
      a = await client
          .post(
            Uri.parse('$server/share'),
            headers: {'content-type': 'application/json', 'x-phone': phone},
            body: jsonEncode({'dish': AiService.toServer(r)}),
          )
          .timeout(const Duration(seconds: 40));
    } catch (e) {
      throw AiException(AiError.offline, '$e');
    }
    if (a.statusCode == 200) return;
    throw AiException(a.statusCode == 429 ? AiError.yours : AiError.failed, '${a.statusCode}');
  }
}
