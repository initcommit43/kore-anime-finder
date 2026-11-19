import 'package:dio/dio.dart';

import '../../domain/add_action.dart';
import '../../domain/media.dart';

/// One anime as AniList returned it, with the viewer's List entry when it was
/// asked for (null then means: not on their list).
typedef Lookup = ({Media media, ListEntry? listEntry});

/// AniList's GraphQL API. Rate limit is currently 30 requests/min, so callers
/// batch ids into one request. Remembering what came back is the Media
/// store's job, not this one's.
class AniListRepository {
  AniListRepository(this._dio);

  factory AniListRepository.create() => AniListRepository(
    Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 15),
      ),
    ),
  );

  static const _url = 'https://graphql.anilist.co';

  /// `Page` returns at most 50; trace.moe returns about 10 results.
  static const maxPerPage = 50;

  final Dio _dio;

  /// Media for [ids] in one request (at most [maxPerPage] distinct ids), by
  /// id. [withListEntry] also asks for the viewer's List entry; only set it
  /// when requests carry a token. Ids AniList doesn't return are left out.
  /// Never throws: on any failure the result is empty.
  Future<Map<int, Lookup>> lookup(
    List<int> ids, {
    bool withListEntry = false,
  }) async {
    final wanted = {...ids}.take(maxPerPage).toList();
    if (wanted.isEmpty) return const {};
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        _url,
        data: {
          'query': _query(withListEntry: withListEntry),
          'variables': {'ids': wanted, 'perPage': wanted.length},
        },
      );
      final data = response.data!['data'] as Map<String, dynamic>?;
      final page = data?['Page'] as Map<String, dynamic>?;
      final found = [
        for (final json in (page?['media'] as List<dynamic>? ?? const []))
          _lookup(json as Map<String, dynamic>),
      ];
      return {for (final f in found) f.media.id: f};
    } catch (_) {
      // Anything goes wrong (offline, 429, GraphQL error, unexpected shape):
      // the ids stay unknown and the UI falls back.
      return const {};
    }
  }

  static String _query({required bool withListEntry}) =>
      '''
query (\$ids: [Int], \$perPage: Int) {
  Page(perPage: \$perPage) {
    media(id_in: \$ids) {
      id title { romaji } coverImage { large } isAdult description genres status episodes format${withListEntry ? '\n      mediaListEntry { id status progress }' : ''}
    }
  }
}''';

  static Lookup _lookup(Map<String, dynamic> j) => (
    media: _media(j),
    listEntry: switch (j['mediaListEntry']) {
      {'status': final String status, 'progress': final int progress} =>
        ListEntry(status: _listStatus[status]!, progress: progress),
      _ => null,
    },
  );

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
}
