import 'package:dio/dio.dart';

import '../../domain/add_action.dart';
import '../../domain/anilist_failure.dart';
import '../../domain/media.dart';
import '../../domain/viewer.dart';
import 'anilist.dart';

/// AniList's GraphQL API. The rate limit is 30 requests a minute, so ids
/// are batched into one request.
class AniListRepository implements AniList {
  AniListRepository(
    this._dio, {
    required String? Function() token,
    required void Function(String token) onRejected,
  }) : _token = token {
    _dio.interceptors.add(_TokenInterceptor(token, onRejected));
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
  final String? Function() _token;

  @override
  Future<LookupResult> lookup(List<int> ids) => _guard(() async {
    final wanted = {...ids}.take(maxPerPage).toList();
    if (wanted.isEmpty) {
      return (found: const <int, Lookup>{}, withListEntries: false);
    }
    final (:data, :sentToken) = await _post(
      _mediaQuery(withListEntry: _token() != null),
      {'ids': wanted, 'perPage': wanted.length},
    );
    final page = data['Page'] as Map<String, dynamic>;
    final found = [
      for (final json in page['media'] as List<dynamic>)
        _lookup(json as Map<String, dynamic>),
    ];
    return (
      found: {for (final f in found) f.media.id: f},
      withListEntries: sentToken && _token() != null,
    );
  });

  @override
  Future<Viewer> viewer() => _guard(() async {
    final (:data, sentToken: _) = await _post(_viewerQuery, const {});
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
    final (:data, sentToken: _) = await _post(_saveMutation, {
      'mediaId': mediaId,
      'status': _aniListStatus[status],
      'progress': ?progress,
    });
    return _listEntry(data['SaveMediaListEntry'] as Map<String, dynamic>)!;
  });

  Future<({Map<String, dynamic> data, bool sentToken})> _post(
    String query,
    Map<String, Object?> variables,
  ) async {
    final response = await _dio.post<Map<String, dynamic>>(
      _url,
      data: {'query': query, 'variables': variables},
    );
    final body = response.data!;
    if (body['errors'] case final List<dynamic> errors when errors.isNotEmpty) {
      throw const AniListFailed();
    }
    return (
      data: body['data'] as Map<String, dynamic>,
      sentToken: response.requestOptions.headers.containsKey('Authorization'),
    );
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

class _TokenInterceptor extends Interceptor {
  _TokenInterceptor(this._token, this._onRejected);

  final String? Function() _token;
  final void Function(String token) _onRejected;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (_token() case final token?) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final sent = err.requestOptions.headers['Authorization'];
    if (sent is String && _isRejection(err.response)) {
      _onRejected(sent.substring('Bearer '.length));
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
