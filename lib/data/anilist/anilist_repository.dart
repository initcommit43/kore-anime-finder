import 'package:dio/dio.dart';

import '../../domain/list_entry.dart';
import '../../domain/anilist_failure.dart';
import '../../domain/media.dart';
import '../../domain/media_details.dart';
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
  Future<MediaDetails> details(int id) => _guard(() async {
    final data = await _post(_detailsQuery, {'id': id}, token: null);
    return _details(data['Media'] as Map<String, dynamic>);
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

  static const _detailsQuery = r'''
query ($id: Int) {
  Media(id: $id) {
    id bannerImage title { native english } season seasonYear
    startDate { year month day } duration averageScore source(version: 3)
    studios(isMain: true) { nodes { name } }
    nextAiringEpisode { episode airingAt }
    characters(sort: [ROLE, RELEVANCE], perPage: 12) {
      edges {
        role
        node { name { full } image { medium } }
        voiceActors(language: JAPANESE, sort: [RELEVANCE]) { name { full } image { medium } }
      }
    }
    staff(sort: [RELEVANCE], perPage: 8) {
      edges { role node { name { full } image { medium } } }
    }
    relations {
      edges {
        relationType(version: 2)
        node { id type format isAdult title { romaji } coverImage { medium } }
      }
    }
    recommendations(sort: [RATING_DESC], perPage: 8) {
      nodes {
        mediaRecommendation { id type format isAdult title { romaji } coverImage { medium } }
      }
    }
  }
}''';

  static MediaDetails _details(Map<String, dynamic> j) => MediaDetails(
    id: j['id'] as int,
    bannerUrl: j['bannerImage'] as String?,
    nativeTitle: (j['title'] as Map<String, dynamic>?)?['native'] as String?,
    englishTitle: (j['title'] as Map<String, dynamic>?)?['english'] as String?,
    season: j['season'] as String?,
    seasonYear: j['seasonYear'] as int?,
    startDate: switch (j['startDate']) {
      {
        'year': final int? year,
        'month': final int? month,
        'day': final int? day,
      } =>
        FuzzyDate(year: year, month: month, day: day),
      _ => null,
    },
    duration: j['duration'] as int?,
    averageScore: j['averageScore'] as int?,
    source: j['source'] as String?,
    studios: [
      for (final s in _list(j['studios'], 'nodes')) s['name'] as String,
    ],
    nextAiring: switch (j['nextAiringEpisode']) {
      {'episode': final int episode, 'airingAt': final int airingAt} =>
        NextAiring(
          episode: episode,
          airingAt: DateTime.fromMillisecondsSinceEpoch(airingAt * 1000),
        ),
      _ => null,
    },
    characters: [
      for (final e in _list(j['characters'], 'edges'))
        if (_person(e['node']) case final person?)
          Character(
            person: person,
            role: e['role'] as String?,
            voiceActor: switch (e['voiceActors']) {
              [final first, ...] => _person(first),
              _ => null,
            },
          ),
    ],
    staff: [
      for (final e in _list(j['staff'], 'edges'))
        if (_person(e['node']) case final person?)
          StaffMember(person: person, role: e['role'] as String?),
    ],
    relations: [
      for (final e in _list(j['relations'], 'edges'))
        ?_related(e['node'], relation: e['relationType'] as String?),
    ],
    recommendations: [
      for (final n in _list(j['recommendations'], 'nodes'))
        ?_related(n['mediaRecommendation']),
    ],
  );

  /// `connection[key]` as JSON objects; empty when AniList left it out.
  static List<Map<String, dynamic>> _list(Object? connection, String key) {
    final items = connection is Map<String, dynamic> ? connection[key] : null;
    return items is List<dynamic>
        ? items.whereType<Map<String, dynamic>>().toList()
        : const [];
  }

  static Person? _person(Object? j) => switch (j) {
    {'name': {'full': final String name}} => Person(
      name: name,
      imageUrl: switch (j) {
        {'image': {'medium': final String url}} => url,
        _ => null,
      },
    ),
    _ => null,
  };

  /// Null for anything that isn't an anime: the detail page is for anime.
  static RelatedAnime? _related(Object? j, {String? relation}) => switch (j) {
    {
      'id': final int id,
      'type': 'ANIME',
      'title': {'romaji': final String title},
    } =>
      RelatedAnime(
        id: id,
        title: title,
        // Unknown counts as adult, so its cover stays blurred: fail closed.
        isAdult: j['isAdult'] != false,
        coverUrl: switch (j) {
          {'coverImage': {'medium': final String url}} => url,
          _ => null,
        },
        format: j['format'] as String?,
        relation: relation,
      ),
    _ => null,
  };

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
