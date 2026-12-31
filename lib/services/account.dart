import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

enum AccountError { wrongLogin, mailUsed, weakPassword, badMail, tooMany, offline, tooBig, signedOut, newerCopy, failed }

class AccountException implements Exception {
  final AccountError kind;
  final String detail;
  const AccountException(this.kind, [this.detail = '']);
  @override
  String toString() => 'AccountException(${kind.name}) $detail';
}

/// Who is signed in. Only [refresh] is needed to stay signed in; it is kept in
/// the phone's secure storage.
class Account {
  final String uid, mail, refresh;
  final bool verified;
  const Account({required this.uid, required this.mail, required this.refresh, this.verified = false});

  Account copyWith({String? refresh, bool? verified}) =>
      Account(uid: uid, mail: mail, refresh: refresh ?? this.refresh, verified: verified ?? this.verified);

  String toText() => jsonEncode({'uid': uid, 'mail': mail, 'refresh': refresh, 'verified': verified});
  static Account? fromText(String? s) {
    if (s == null) return null;
    try {
      final j = jsonDecode(s);
      return Account(uid: j['uid'], mail: j['mail'], refresh: j['refresh'], verified: j['verified'] ?? false);
    } catch (_) {
      return null;
    }
  }
}

/// The copy of someone's kitchen on the server. [version] names this very copy.
class CloudCopy {
  final String text, version;
  final DateTime at;
  const CloudCopy(this.text, this.at, this.version);
}

/// Mail login and one backup per person, on Firebase. It talks to Google's web
/// addresses directly, so the app needs no Firebase packages and the web
/// version can use the same code.
///
/// The project is named when the app is built (see README, "Login"):
/// `--dart-define-from-file=config/firebase.json`. Without it, login is hidden.
class AccountService {
  static const _key = String.fromEnvironment('FIREBASE_KEY');
  static const _project = String.fromEnvironment('FIREBASE_PROJECT');

  final String key, project;
  final http.Client _http;
  AccountService({http.Client? client, this.key = _key, this.project = _project}) : _http = client ?? http.Client();

  bool get available => key.isNotEmpty && project.isNotEmpty;

  String? _token;
  DateTime _tokenEnds = DateTime(2000);

  void forget() => _token = null;

  Future<Map<String, dynamic>> _send(Future<http.Response> Function() call) async {
    final http.Response r;
    try {
      r = await call().timeout(const Duration(seconds: 20));
    } on Exception catch (e) {
      throw AccountException(AccountError.offline, '$e');
    }
    dynamic j;
    try {
      j = jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {}
    if (r.statusCode >= 200 && r.statusCode < 300 && j is Map<String, dynamic>) return j;
    final e = j is Map ? j['error'] : null;
    final text = e is Map ? '${e['status'] ?? ''} ${e['message'] ?? ''}' : '$e';
    throw AccountException(_kind(r.statusCode, text), '${r.statusCode} $text');
  }

  static AccountError _kind(int status, String s) {
    bool has(String x) => s.contains(x);
    if (has('INVALID_LOGIN_CREDENTIALS') || has('INVALID_PASSWORD') || has('EMAIL_NOT_FOUND') || has('USER_DISABLED')) {
      return AccountError.wrongLogin;
    }
    if (has('EMAIL_EXISTS')) return AccountError.mailUsed;
    if (has('WEAK_PASSWORD') || has('PASSWORD_DOES_NOT_MEET')) return AccountError.weakPassword;
    if (has('INVALID_EMAIL') || has('MISSING_EMAIL')) return AccountError.badMail;
    if (has('TOO_MANY_ATTEMPTS') || status == 429) return AccountError.tooMany;
    if (has('TOKEN_EXPIRED') || has('INVALID_REFRESH_TOKEN') || has('USER_NOT_FOUND') || has('CREDENTIAL_TOO_OLD') || status == 401) {
      return AccountError.signedOut;
    }
    if (has('FAILED_PRECONDITION') || has('ALREADY_EXISTS') || status == 409 || status == 412) return AccountError.newerCopy;
    return AccountError.failed;
  }

  Future<Map<String, dynamic>> _auth(String what, Map<String, dynamic> body, {String? lang}) => _send(
    () => _http.post(
      Uri.https('identitytoolkit.googleapis.com', '/v1/accounts:$what', {'key': key}),
      headers: {'Content-Type': 'application/json', 'X-Firebase-Locale': ?lang},
      body: jsonEncode(body),
    ),
  );

  Account _from(Map<String, dynamic> j, {bool verified = false}) {
    _hold(j['idToken'], j['expiresIn']);
    return Account(uid: j['localId'], mail: j['email'], refresh: j['refreshToken'], verified: verified);
  }

  void _hold(String token, dynamic seconds) {
    _token = token;
    _tokenEnds = DateTime.now().add(Duration(seconds: (int.tryParse('$seconds') ?? 3600) - 120));
  }

  /// Makes an account and sends the mail that confirms the address.
  Future<Account> signUp(String mail, String password, {String lang = 'en'}) async {
    final a = _from(await _auth('signUp', {'email': mail, 'password': password, 'returnSecureToken': true}));
    try {
      await confirmMail(a, lang: lang);
    } on AccountException {
      // The account is there; the mail can be sent again from the profile.
    }
    return a;
  }

  Future<Account> signIn(String mail, String password) async {
    final a = _from(await _auth('signInWithPassword', {'email': mail, 'password': password, 'returnSecureToken': true}));
    return a.copyWith(verified: await _verified(a).catchError((_) => false));
  }

  Future<bool> _verified(Account a) async {
    final j = await _auth('lookup', {'idToken': await token(a)});
    return ((j['users'] as List).first as Map)['emailVerified'] == true;
  }

  Future<Account> refreshed(Account a) async => a.copyWith(verified: await _verified(a));

  Future<void> confirmMail(Account a, {String lang = 'en'}) async =>
      _auth('sendOobCode', {'requestType': 'VERIFY_EMAIL', 'idToken': await token(a)}, lang: lang);

  /// Always answers the same, whether or not the address has an account.
  Future<void> resetPassword(String mail, {String lang = 'en'}) async {
    try {
      await _auth('sendOobCode', {'requestType': 'PASSWORD_RESET', 'email': mail}, lang: lang);
    } on AccountException catch (e) {
      if (e.kind != AccountError.wrongLogin) rethrow;
    }
  }

  /// Removes the backup and the account for good. Asks for the password again,
  /// as the phone may be in someone else's hands.
  Future<void> delete(Account a, String password) async {
    await signIn(a.mail, password);
    await _doc(a, (u, h) => _http.delete(u, headers: h));
    await _auth('delete', {'idToken': await token(a)});
    forget();
  }

  /// A key for the next hour, renewed when it runs out.
  Future<String> token(Account a) async {
    if (_token != null && DateTime.now().isBefore(_tokenEnds)) return _token!;
    final j = await _send(
      () => _http.post(
        Uri.https('securetoken.googleapis.com', '/v1/token', {'key': key}),
        body: {'grant_type': 'refresh_token', 'refresh_token': a.refresh},
      ),
    );
    _hold(j['id_token'], j['expires_in']);
    return _token!;
  }

  Future<Map<String, dynamic>> _doc(
    Account a,
    Future<http.Response> Function(Uri, Map<String, String>) call, [
    Map<String, dynamic>? query,
  ]) async {
    final h = {'Authorization': 'Bearer ${await token(a)}', 'Content-Type': 'application/json'};
    final u = Uri.https(
      'firestore.googleapis.com',
      '/v1/projects/$project/databases/(default)/documents/backups/${a.uid}',
      query,
    );
    return _send(() => call(u, h));
  }

  /// The backup, or null when there is none yet.
  Future<CloudCopy?> load(Account a) async {
    try {
      final j = await _doc(a, (u, h) => _http.get(u, headers: h));
      final text = (j['fields']?['data']?['stringValue']) as String?;
      return text == null ? null : CloudCopy(text, DateTime.parse(j['updateTime']).toLocal(), j['updateTime']);
    } on AccountException catch (e) {
      if (e.detail.startsWith('404')) return null;
      rethrow;
    }
  }

  /// Saves the backup and returns its version. [over] is the version it was
  /// made from: when another phone has saved since, nothing is written and a
  /// newerCopy error comes back. Null means "only if there is none yet".
  /// With [force] it replaces whatever is there.
  Future<CloudCopy> save(Account a, String text, {String? over, bool force = false}) async {
    if (utf8.encode(text).length > 1000000) throw const AccountException(AccountError.tooBig);
    final j = await _doc(
      a,
      (u, h) => _http.patch(
        u,
        headers: h,
        body: jsonEncode({
          'fields': {
            'data': {'stringValue': text},
          },
        }),
      ),
      force
          ? null
          : over == null
          ? {'currentDocument.exists': 'false'}
          : {'currentDocument.updateTime': over},
    );
    return CloudCopy(text, DateTime.parse(j['updateTime']).toLocal(), j['updateTime']);
  }
}
