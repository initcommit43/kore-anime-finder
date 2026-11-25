import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Taken before a request to AniList, so the answer can be checked against
/// whoever is logged in when it arrives.
extension type const SessionMark._(int _generation) {}

/// The token sent with AniList requests. Tokens last a year and can't be
/// refreshed.
///
/// Every login and logout starts a new generation. A response that comes back
/// after one belongs to someone else, and [isCurrent] says so.
class AniListSession {
  String? _token;
  int _generation = 0;
  final _rejections = StreamController<void>.broadcast(sync: true);

  String? get token => _token;

  SessionMark get mark => SessionMark._(_generation);

  /// False once someone logged in or out after [mark] was taken.
  bool isCurrent(SessionMark mark) => mark._generation == _generation;

  /// Sends [token] from now on and returns the mark of the new generation.
  SessionMark open(String token) {
    _token = token;
    _generation++;
    return mark;
  }

  void close() {
    _token = null;
    _generation++;
  }

  /// AniList rejected [token] (expired or revoked). Closes the session and
  /// tells [rejections], unless [token] isn't the current one any more: a
  /// request from before a logout or a new login.
  void reject(String token) {
    if (token != _token) return;
    close();
    _rejections.add(null);
  }

  /// One event for every rejected current token.
  Stream<void> get rejections => _rejections.stream;

  void dispose() => unawaited(_rejections.close());
}

final aniListSessionProvider = Provider<AniListSession>((ref) {
  final session = AniListSession();
  ref.onDispose(session.dispose);
  return session;
});
