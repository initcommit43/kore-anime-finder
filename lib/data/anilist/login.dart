import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';

import '../../domain/anilist_failure.dart';
import '../../domain/viewer.dart';
import '../providers.dart';

/// Whether someone is logged in to AniList, and who.
sealed class LoginState {
  const LoginState();
}

/// Reading the saved token and checking it with AniList, at launch.
class LoginLoading extends LoginState {
  const LoginLoading();
}

class LoggedOut extends LoginState {
  const LoggedOut({this.rejected = false});

  /// AniList rejected the token (expired or revoked), so Kore logged out.
  final bool rejected;
}

class LoggedIn extends LoginState {
  const LoggedIn(this.viewer);

  /// Null when AniList couldn't be reached at launch: still logged in.
  final Viewer? viewer;
}

enum LoginResult { loggedIn, cancelled, failed }

/// The AniList API client id, passed at build time with
/// `--dart-define=ANILIST_CLIENT_ID=...`. Empty: login isn't available.
final aniListClientIdProvider = Provider<String>(
  (ref) => const String.fromEnvironment('ANILIST_CLIENT_ID'),
);

abstract interface class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

class SecureTokenStore implements TokenStore {
  static const _key = 'anilist_token';
  final _storage = const FlutterSecureStorage();

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String token) => _storage.write(key: _key, value: token);

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());

/// Opens [url] in the browser and returns the URL AniList redirected to, or
/// null when the viewer closed it.
typedef BrowserLogin = Future<String?> Function(Uri url);

final browserLoginProvider = Provider<BrowserLogin>(
  (ref) => (url) async {
    try {
      return await FlutterWebAuth2.authenticate(
        url: url.toString(),
        callbackUrlScheme: 'kore',
      );
    } on PlatformException catch (e) {
      if (e.code == 'CANCELED') return null;
      rethrow;
    }
  },
);

/// The implicit grant puts the token in the redirect's fragment:
/// `kore://auth#access_token=...&token_type=Bearer&expires_in=31536000`.
/// Null when there is none (e.g. the viewer denied access).
String? tokenFromCallback(String callbackUrl) {
  final fragment = Uri.tryParse(callbackUrl)?.fragment ?? '';
  if (fragment.isEmpty) return null;
  final token = Uri.splitQueryString(fragment)['access_token'];
  return (token == null || token.isEmpty) ? null : token;
}

final loginProvider = NotifierProvider<Login, LoginState>(Login.new);

class Login extends Notifier<LoginState> {
  /// Sent with every AniList request while set. Tokens last a year and can't
  /// be refreshed.
  String? _token;
  String? get token => _token;

  @override
  LoginState build() {
    unawaited(_restore());
    return const LoginLoading();
  }

  Future<void> _restore() async {
    final String? saved;
    try {
      saved = await ref.read(tokenStoreProvider).read();
    } catch (_) {
      state = const LoggedOut();
      return;
    }
    if (saved == null) {
      state = const LoggedOut();
      return;
    }
    _token = saved;
    try {
      final viewer = await ref.read(aniListProvider).viewer();
      if (_token == saved) state = LoggedIn(viewer);
    } on AniListFailure catch (failure) {
      // Offline at launch isn't a logout; a rejected token already logged out.
      if (failure is! AniListLoggedOut && _token == saved) {
        state = const LoggedIn(null);
      }
    }
  }

  Uri get _authorizeUrl => Uri.https('anilist.co', '/api/v2/oauth/authorize', {
    'client_id': ref.read(aniListClientIdProvider),
    'response_type': 'token',
  });

  /// Opens AniList's login page and, once the viewer approves, fetches their
  /// profile and saves the token.
  Future<LoginResult> login() async {
    final String? callback;
    try {
      callback = await ref.read(browserLoginProvider)(_authorizeUrl);
    } catch (_) {
      return LoginResult.failed;
    }
    if (callback == null) return LoginResult.cancelled;
    final token = tokenFromCallback(callback);
    if (token == null) return LoginResult.failed;
    _token = token;
    try {
      final viewer = await ref.read(aniListProvider).viewer();
      if (_token != token) return LoginResult.failed;
      await ref.read(tokenStoreProvider).write(token);
      state = LoggedIn(viewer);
      return LoginResult.loggedIn;
    } catch (_) {
      if (_token == token) _token = null;
      return LoginResult.failed;
    }
  }

  Future<void> logout() => _logout(rejected: false);

  /// AniList rejected [token]. Ignored when it isn't the current one any more
  /// (a request from before a logout or a new login).
  void rejected(String token) {
    if (token != _token) return;
    unawaited(_logout(rejected: state is! LoggedOut));
  }

  Future<void> _logout({required bool rejected}) async {
    _token = null;
    state = LoggedOut(rejected: rejected);
    try {
      await ref.read(tokenStoreProvider).clear();
    } catch (_) {}
  }
}
