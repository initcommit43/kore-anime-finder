import 'package:dio/dio.dart';

import '../../domain/add_action.dart';
import '../../domain/anilist_failure.dart';
import '../../domain/media.dart';
import '../../domain/viewer.dart';
import 'anilist.dart';
import 'session.dart';

/// AniList's GraphQL API. The rate limit is 30 requests a minute, so ids
/// are batched into one request.
class AniListRepository implements AniList {
  AniListRepository(this._dio, this._session) {
    _dio.interceptors.add(_RejectionInterceptor(_session));
  }

  static Dio createDio() => Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
    ),
  );

  static const _url = 'https://graphql.anilist.co';

  /// AniList's `Page` returns at most 50.
  static const maxPerPage = 50;

  final Dio _dio;
  final AniListSession _session;

  @override
  Future<LookupResult> lookup(List<int> ids) => _guard(() async {
    final wanted = {...ids}.take(maxPerPage).toList();
    if (wanted.isEmpty) {
      return (found: const <int, Lookup>{}, withListEntries: false);
    }
    // Read once, so the query and the header agree.
    final token = _session.token;
    final data = await _post(_mediaQuery(withListEntry: token != null), {
      'ids': wanted,
      'perPage': wanted.length,
    }, token: token);
    final page = data['Page'] as Map<String, dynamic>;
    final found = [
      for (final json in page['media'] as List<dynamic>)
        _lookup(json as Map<String, dynamic>),
    ];
    return (
      found: {for (final f in found) f.media.id: f},
      withListEntries: token != null,
    );
  });

  @override
  Future<Viewer> viewer() => _guard(() async {
    final data = await _post(_viewerQuery, const {}, token: _session.token);
    final json = data['Viewer'] as Map<String, dynamic>;
    return Viewer(
      name: json['name'] as String,
      avatarUrl:
          (json['avatar'] as Map<String, dynamic>?)?['medium'] as String?,
    );
  });

  @override
  Future<ListEntry> save(
    int mediaId, {
    required ListStatus status,
    int? progress,
  }) => _guard(() async {
    final data = await _post(_saveMutation, {
      'mediaId': mediaId,
      'status': _aniListStatus[status],
      'progress': ?progress,
    }, token: _session.token);
    return _listEntry(data['SaveMediaListEntry'] as Map<String, dynamic>)!;
  });

  Future<Map<String, dynamic>> _post(
    String query,
    Map<String, Object?> variables, {
    required String? token,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      _url,
      data: {'query': query, 'variables': variables},
      options: Options(
        headers: {if (token != null) 'Authorization': 'Bearer $token'},
      ),
    );
    final body = response.data!;
    if (body['errors'] case final List<dynamic> errors when errors.isNotEmpty) {
      throw const AniListFailed();
    }
    return body['data'] as Map<String, dynamic>;
  }

  static Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on AniListFailure {
      rethrow;
    } on DioException catch (e) {
      if (e.error case final AniListFailure failure) throw failure;
      if (e.response?.statusCode == 429) throw const AniListBusy();
      throw const AniListFailed();
    } catch (_) {
      throw const AniListFailed();
    }
  }

  static const _viewerQuery = '{ Viewer { name avatar { medium } } }';

  static String _mediaQuery({required bool withListEntry}) =>
      '''
query (\$ids: [Int], \$perPage: Int) {
  Page(perPage: \$perPage) {
    media(id_in: \$ids) {
      id title { romaji } coverImage { large } isAdult description genres status episodes format${withListEntry ? '\n      mediaListEntry { id status progress }' : ''}
    }
  }
}''';

  static const _saveMutation = r'''
mutation ($mediaId: Int, $status: MediaListStatus, $progress: Int) {
  SaveMediaListEntry(mediaId: $mediaId, status: $status, progress: $progress) {
    id status progress
  }
}''';

  static Lookup _lookup(Map<String, dynamic> j) =>
      (media: _media(j), listEntry: _listEntry(j['mediaListEntry']));

  static ListEntry? _listEntry(Object? j) => switch (j) {
    {'status': final String status, 'progress': final int progress} =>
      ListEntry(status: _listStatus[status]!, progress: progress),
    _ => null,
  };

  static Media _media(Map<String, dynamic> j) => Media(
    id: j['id'] as int,
    title: (j['title'] as Map<String, dynamic>)['romaji'] as String,
    coverUrl: (j['coverImage'] as Map<String, dynamic>?)?['large'] as String?,
    isAdult: j['isAdult'] as bool,
    description: j['description'] as String?,
    genres: [...?(j['genres'] as List<dynamic>?)?.cast<String>()],
    status: j['status'] as String?,
    episodes: j['episodes'] as int?,
    format: j['format'] as String?,
  );

  static const _listStatus = {
    'CURRENT': ListStatus.watching,
    'PLANNING': ListStatus.planning,
    'COMPLETED': ListStatus.completed,
    'DROPPED': ListStatus.dropped,
    'PAUSED': ListStatus.paused,
    'REPEATING': ListStatus.rewatching,
  };

  static final _aniListStatus = {
    for (final MapEntry(:key, :value) in _listStatus.entries) value: key,
  };
}

class _RejectionInterceptor extends Interceptor {
  _RejectionInterceptor(this._session);

  final AniListSession _session;

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final sent = err.requestOptions.headers['Authorization'];
    if (sent is String && _isRejection(err.response)) {
      _session.reject(sent.substring('Bearer '.length));
      handler.next(err.copyWith(error: const AniListLoggedOut()));
      return;
    }
    handler.next(err);
  }

  /// AniList answers a bad token with 400 "Invalid token", not 401.
  static bool _isRejection(Response<dynamic>? response) => switch (response) {
    Response(statusCode: 401) => true,
    Response(
      statusCode: 400,
      data: {'errors': [{'message': 'Invalid token'}, ...]},
    ) =>
      true,
    _ => false,
  };
}
