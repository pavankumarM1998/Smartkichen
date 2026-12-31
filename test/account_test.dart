import 'dart:convert';

import 'package:cookgenie/models.dart';
import 'package:cookgenie/services/account.dart';
import 'package:cookgenie/state.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Answers like Google's servers do, for one project with one key.
class FakeCloud {
  final users = <String, String>{}; // mail → password
  final docs = <String, (String, int)>{}; // uid → text, version
  final calls = <String>[];
  bool offline = false, verified = false;
  int _clock = 0;

  String _time(int v) => DateTime.utc(2027, 1, 1, 8, v).toIso8601String();

  http.Response _error(int code, String status) =>
      http.Response(jsonEncode({'error': {'code': code, 'message': status, 'status': status}}), code);

  Future<http.Response> call(http.Request r) async {
    if (offline) throw http.ClientException('no route');
    calls.add('${r.method} ${r.url.path.split('/').last}');
    if (r.url.host == 'firestore.googleapis.com') {
      final uid = r.url.pathSegments.last;
      expect(r.url.path, '/v1/projects/test/databases/(default)/documents/backups/$uid');
      if (r.headers['Authorization'] != 'Bearer id-$uid') return _error(403, 'PERMISSION_DENIED');
      final old = docs[uid], q = r.url.queryParameters;
      http.Response doc() => http.Response(
        jsonEncode({'fields': {'data': {'stringValue': docs[uid]!.$1}}, 'updateTime': _time(docs[uid]!.$2)}),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
      switch (r.method) {
        case 'GET':
          return old == null ? _error(404, 'NOT_FOUND') : doc();
        case 'DELETE':
          docs.remove(uid);
          return http.Response('{}', 200);
        default:
          if (q['currentDocument.exists'] == 'false' && old != null) return _error(409, 'ALREADY_EXISTS');
          final over = q['currentDocument.updateTime'];
          if (over != null && (old == null || _time(old.$2) != over)) return _error(400, 'FAILED_PRECONDITION');
          docs[uid] = (jsonDecode(r.body)['fields']['data']['stringValue'], ++_clock);
          return doc();
      }
    }
    expect(r.url.queryParameters['key'], 'k');
    if (r.url.host == 'securetoken.googleapis.com') {
      final uid = Uri.splitQueryString(r.body)['refresh_token']!.substring(2);
      if (!users.keys.any((m) => m.split('@').first == uid)) return _error(400, 'USER_NOT_FOUND');
      return http.Response(jsonEncode({'id_token': 'id-$uid', 'expires_in': '3600'}), 200);
    }
    final b = jsonDecode(r.body) as Map<String, dynamic>;
    http.Response user(String mail) {
      final uid = mail.split('@').first;
      return http.Response(
        jsonEncode({'idToken': 'id-$uid', 'refreshToken': 'r-$uid', 'expiresIn': '3600', 'localId': uid, 'email': mail}),
        200,
      );
    }

    switch (r.url.path.split(':').last) {
      case 'signUp':
        if (users.containsKey(b['email'])) return _error(400, 'EMAIL_EXISTS');
        users[b['email']] = b['password'];
        return user(b['email']);
      case 'signInWithPassword':
        return users[b['email']] == b['password'] ? user(b['email']) : _error(400, 'INVALID_LOGIN_CREDENTIALS');
      case 'lookup':
        return http.Response(jsonEncode({'users': [{'emailVerified': verified}]}), 200);
      case 'sendOobCode':
        return http.Response('{}', 200);
      case 'delete':
        users.removeWhere((m, _) => 'id-${m.split('@').first}' == b['idToken']);
        return http.Response('{}', 200);
    }
    return _error(400, 'UNKNOWN');
  }

  AccountService service() => AccountService(client: MockClient(call), key: 'k', project: 'test');
}

Matcher fails(AccountError kind) => throwsA(isA<AccountException>().having((e) => e.kind, 'kind', kind));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeCloud cloud;
  setUp(() {
    cloud = FakeCloud();
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<AppState> phone() async {
    SharedPreferences.setMockInitialValues({});
    return AppState(await SharedPreferences.getInstance(), cloud: cloud.service());
  }

  test('login is hidden when the app is built without a project', () {
    expect(AccountService(key: '', project: '').available, isFalse);
    expect(cloud.service().available, isTrue);
  });

  test('every way of failing has its own words', () async {
    final s = cloud.service();
    await s.signUp('asha@x.in', 'longenough');
    expect(cloud.calls, contains('POST accounts:sendOobCode'));
    await expectLater(s.signUp('asha@x.in', 'longenough'), fails(AccountError.mailUsed));
    await expectLater(s.signIn('asha@x.in', 'wrong'), fails(AccountError.wrongLogin));
    await expectLater(s.signIn('nobody@x.in', 'wrong'), fails(AccountError.wrongLogin));
    cloud.offline = true;
    await expectLater(s.signIn('asha@x.in', 'longenough'), fails(AccountError.offline));
  });

  test('a new phone gets the kitchen back', () async {
    final one = await phone();
    one.setProfile(const Profile(name: 'Asha', onboarded: true, people: 5, lang: 'te'));
    one.addToShopping([ShopItem(ingId: 'milk', name: 'Milk', qty: 1, unit: 'l')]);
    expect(await one.signedIn(await one.cloud.signUp('asha@x.in', 'longenough')), isNull);
    expect(one.backedUp, isNotNull);
    expect(cloud.docs, hasLength(1));

    final two = await phone();
    expect(await two.signedIn(await two.cloud.signIn('asha@x.in', 'longenough')), isNull);
    expect(two.profile.name, 'Asha');
    expect(two.profile.people, 5);
    expect(two.shopping.single.name, 'Milk');
    expect(two.account!.mail, 'asha@x.in');
    one.dispose();
    two.dispose();
  });

  test('a phone with its own data asks first, and nothing is overwritten by itself', () async {
    final one = await phone();
    one.addToShopping([ShopItem(ingId: 'milk', name: 'Milk', qty: 1, unit: 'l')]);
    await one.signedIn(await one.cloud.signUp('asha@x.in', 'longenough'));

    final two = await phone();
    two.addToShopping([ShopItem(ingId: 'rice', name: 'Rice', qty: 5, unit: 'kg')]);
    final there = await two.signedIn(await two.cloud.signIn('asha@x.in', 'longenough'));
    expect(there, isNotNull);
    expect(two.newerCopy, isTrue);
    expect(two.shopping.single.name, 'Rice');
    await two.backUp(); // Not decided yet: does nothing.
    expect(cloud.docs.values.single.$1, contains('Milk'));

    // Keeps this phone's. The first phone then hears about it.
    await two.backUp(force: true);
    expect(two.newerCopy, isFalse);
    expect(cloud.docs.values.single.$1, contains('Rice'));
    one.addToShopping([ShopItem(ingId: 'salt', name: 'Salt', qty: 1, unit: 'kg')]);
    await one.backUp();
    expect(one.newerCopy, isTrue);
    expect(cloud.docs.values.single.$1, isNot(contains('Salt')));
    one.bringIn((await one.cloud.load(one.account!))!);
    expect(one.shopping.single.name, 'Rice');
    expect(one.newerCopy, isFalse);
    one.dispose();
    two.dispose();
  });

  test('a change made without internet is sent later', () async {
    final app = await phone();
    await app.signedIn(await app.cloud.signUp('asha@x.in', 'longenough'));
    cloud.offline = true;
    app.addToShopping([ShopItem(ingId: 'milk', name: 'Milk', qty: 1, unit: 'l')]);
    await app.backUp();
    expect(app.prefs.getBool('unsaved'), isTrue);
    cloud.offline = false;
    await app.backUpIfNeeded();
    expect(cloud.docs.values.single.$1, contains('Milk'));
    expect(app.prefs.getBool('unsaved'), isFalse);
    app.dispose();
  });

  test('stays signed in after a restart, and learns of a newer copy', () async {
    final app = await phone();
    await app.signedIn(await app.cloud.signUp('asha@x.in', 'longenough'));
    final again = AppState(app.prefs, cloud: cloud.service());
    await again.loadAccount();
    expect(again.account!.uid, 'asha');
    expect(again.newerCopy, isFalse);
    cloud.docs['asha'] = (cloud.docs['asha']!.$1, 40);
    final third = AppState(app.prefs, cloud: cloud.service());
    await third.loadAccount();
    expect(third.newerCopy, isTrue);
    for (final a in [app, again, third]) {
      a.dispose();
    }
  });

  test('signing out keeps the data here; deleting needs the password', () async {
    final app = await phone();
    app.addToShopping([ShopItem(ingId: 'milk', name: 'Milk', qty: 1, unit: 'l')]);
    await app.signedIn(await app.cloud.signUp('asha@x.in', 'longenough'));
    await expectLater(app.deleteAccount('nope'), fails(AccountError.wrongLogin));
    expect(cloud.docs, hasLength(1));
    expect(app.account, isNotNull);
    await app.deleteAccount('longenough');
    expect(cloud.docs, isEmpty);
    expect(cloud.users, isEmpty);
    expect(app.account, isNull);
    expect(app.shopping.single.name, 'Milk');
    app.dispose();
  });

  test('the account is not part of the backup', () async {
    final app = await phone();
    await app.signedIn(await app.cloud.signUp('asha@x.in', 'longenough'));
    expect(app.exportBackup(), isNot(contains('asha@x.in')));
    expect(app.exportBackup(), isNot(contains('r-asha')));
    app.dispose();
  });
}
