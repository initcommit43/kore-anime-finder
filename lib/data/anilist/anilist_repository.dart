import 'package:dio/dio.dart';

import '../../domain/add_action.dart';
import '../../domain/media.dart';

/// AniList's GraphQL API. Rate limit is currently 30 requests/min, so it
/// makes one request per search and remembers what it got for the session.
class AniListRepository {
  /// [withListEntry] also fetches the viewer's list entry; only set it when
  /// requests carry a token (M2).
  AniListRepository(this._dio, {this.withListEntry = false});

  factory AniListRepository.create({bool withListEntry = false}) =>
      AniListRepository(
        Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 15),
          ),
        ),
        withListEntry: withListEntry,
      );

  static const _url = 'https://graphql.anilist.co';

  /// `Page` returns at most 50; trace.moe returns about 10 results.
  static const _maxPerPage = 50;

  final Dio _dio;
  final bool withListEntry;
  final _cache = <int, Media>{};

  /// Media for [ids], in one request for those not looked up yet this
  /// session. Ids it couldn't get are left out: unknown. Never throws;
  /// failures aren't cached, so the next search tries again.
  Future<Map<int, Media>> lookup(List<int> ids) async {
    final missing = {...ids}
        .where((id) => !_cache.containsKey(id))
        .take(_maxPerPage)
        .toList();
    if (missing.isNotEmpty) {
      try {
        final response = await _dio.post<Map<String, dynamic>>(
          _url,
          data: {
            'query': _query(withListEntry: withListEntry),
            'variables': {'ids': missing, 'perPage': missing.length},
          },
        );
        final data = response.data!['data'] as Map<String, dynamic>?;
        final page = data?['Page'] as Map<String, dynamic>?;
        for (final json in (page?['media'] as List<dynamic>? ?? const [])) {
          final media = _media(json as Map<String, dynamic>);
          _cache[media.id] = media;
        }
      } catch (_) {
        // Anything goes wrong (offline, 429, GraphQL error, unexpected
        // shape): the matches stay unknown and the UI falls back.
      }
    }
    return {for (final id in ids) id: ?_cache[id]};
  }

  /// Media already looked up this session, without a request; null when
  /// unknown.
  Media? cached(int id) => _cache[id];

  static String _query({required bool withListEntry}) =>
      '''
query (\$ids: [Int], \$perPage: Int) {
  Page(perPage: \$perPage) {
    media(id_in: \$ids) {
      id title { romaji } coverImage { large } isAdult description genres status episodes format${withListEntry ? '\n      mediaListEntry { id status progress }' : ''}
    }
  }
}''';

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
    listEntry: switch (j['mediaListEntry']) {
      {'status': final String status, 'progress': final int progress} =>
        ListEntry(status: _listStatus[status]!, progress: progress),
      _ => null,
    },
  );

  static const _listStatus = {
    'CURRENT': ListStatus.watching,
    'PLANNING': ListStatus.planning,
    'COMPLETED': ListStatus.completed,
    'DROPPED': ListStatus.dropped,
    'PAUSED': ListStatus.paused,
    'REPEATING': ListStatus.rewatching,
  };
}
