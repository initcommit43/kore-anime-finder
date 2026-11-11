import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../domain/episode.dart';
import '../../domain/search_failure.dart';
import '../../domain/search_outcome.dart';
import 'compress.dart';

/// Searches for each 24 hours on this network, from `/me` or a search.
class Quota {
  const Quota({required this.quota, required this.quotaUsed});

  final int quota;
  final int quotaUsed;
}

class SearchResponse extends Quota {
  const SearchResponse({
    required this.matches,
    required super.quota,
    required super.quotaUsed,
  });

  /// Best first, as trace.moe sorts them.
  final List<TraceMatch> matches;
}

/// trace.moe without an API key: the quota is per IP. Every call throws a
/// [SearchFailure] when it fails.
class TraceMoeRepository {
  TraceMoeRepository(this._dio, {this._compress = compressForSearch});

  /// With timeouts suited to the free tier, which queues behind sponsors.
  factory TraceMoeRepository.create() => TraceMoeRepository(
    Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 60),
      ),
    ),
  );

  static const _base = 'https://api.trace.moe';

  final Dio _dio;
  final Future<Uint8List> Function(Uint8List) _compress;

  /// Compresses [image] for [search]. Kept separate so a retry re-sends the
  /// same bytes. Throws [ImageTooLarge] when they're still over the limit.
  Future<Uint8List> prepare(Uint8List image) async {
    final bytes = await _compress(image);
    if (bytes.length > maxUploadBytes) throw const ImageTooLarge();
    return bytes;
  }

  /// Uploads [bytes] from [prepare] as the whole image, without
  /// `cutBorders`, `anilistInfo` or `url`, so a search costs exactly 1 quota.
  /// Preview URLs in the result expire after 300 s; don't cache them.
  Future<SearchResponse> search(Uint8List bytes) async {
    final json = await _guard(
      () => _dio.post<Map<String, dynamic>>(
        '$_base/search',
        data: bytes,
        options: Options(contentType: 'image/jpeg'),
      ),
    );
    return SearchResponse(
      matches: [
        for (final item in json['result'] as List<dynamic>)
          _match(item as Map<String, dynamic>),
      ],
      quota: (json['quota'] as num).toInt(),
      quotaUsed: (json['quotaUsed'] as num).toInt(),
    );
  }

  /// Free: calling it doesn't use quota (checked 2026-11-10).
  Future<Quota> me() async {
    final json = await _guard(
      () => _dio.get<Map<String, dynamic>>('$_base/me'),
    );
    return Quota(
      quota: (json['quota'] as num).toInt(),
      quotaUsed: (json['quotaUsed'] as num).toInt(),
    );
  }

  Future<Map<String, dynamic>> _guard(
    Future<Response<Map<String, dynamic>>> Function() call,
  ) async {
    try {
      return (await call()).data!;
    } on DioException catch (e) {
      final response = e.response;
      if (e.type == DioExceptionType.badResponse && response != null) {
        throw SearchFailure.fromStatus(
          response.statusCode ?? 0,
          body: response.data,
        );
      }
      if (e.type == DioExceptionType.cancel) rethrow;
      // Connection errors, timeouts, and anything else without a response.
      throw const Offline();
    }
  }

  static TraceMatch _match(Map<String, dynamic> j) {
    final anilist = j['anilist'];
    final image = Uri.parse(j['image'] as String);
    return TraceMatch(
      anilistId: anilist is Map ? anilist['id'] as int : anilist as int,
      filename: j['filename'] as String,
      episode: _episode(j),
      from: (j['from'] as num).toDouble(),
      similarity: (j['similarity'] as num).toDouble(),
      imageUrl: image
          .replace(queryParameters: {...image.queryParameters, 'size': 'l'})
          .toString(),
    );
  }

  /// `episode_start`/`episode_end` follow AniList's numbering (a season 2
  /// file named "13" is episode 1), so they win. `episode` is only parsed
  /// from the filename and is the fallback, e.g. for "OVA".
  static Episode _episode(Map<String, dynamic> j) {
    final (start, end) = (j['episode_start'], j['episode_end']);
    if (start is int && end is int) return Episode.parse([start, end]);
    return Episode.parse(j['episode']);
  }
}
