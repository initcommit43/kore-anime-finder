import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:kore/data/tracemoe/compress.dart';
import 'package:kore/data/tracemoe/tracemoe_repository.dart';
import 'package:kore/domain/search_failure.dart';

Object? fixture(String name) =>
    jsonDecode(File('test/fixtures/tracemoe/$name.json').readAsStringSync());

const searchUrl = 'https://api.trace.moe/search';
const meUrl = 'https://api.trace.moe/me';

void main() {
  late Dio dio;
  late DioAdapter server;
  late TraceMoeRepository repo;
  late List<Uint8List> compressed;
  final image = Uint8List.fromList([1, 2, 3]);

  setUp(() {
    dio = Dio();
    server = DioAdapter(dio: dio);
    compressed = [];
    repo = TraceMoeRepository(
      dio,
      compress: (bytes) async {
        compressed.add(bytes);
        return Uint8List.fromList([9, 9]);
      },
    );
  });

  void replySearch(int status, String name) => server.onPost(
    searchUrl,
    (s) => s.reply(status, fixture(name)),
    data: Matchers.any,
  );

  void failSearch(DioException error) =>
      server.onPost(searchUrl, (s) => s.throws(0, error), data: Matchers.any);

  group('search', () {
    test('uploads the prepared bytes as JPEG, with no parameters', () async {
      late RequestOptions sent;
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            sent = options;
            handler.next(options);
          },
        ),
      );
      replySearch(200, 'search_empty');

      await repo.search(await repo.prepare(image));

      expect(compressed, [image]);
      expect(sent.data, [9, 9]);
      expect(sent.uri.toString(), searchUrl);
      expect(sent.contentType, 'image/jpeg');
    });

    test('parses a confident result and the quota', () async {
      replySearch(200, 'search_confident');

      final response = await repo.search(image);

      expect(response.quota, 100);
      expect(response.quotaUsed, 4);
      expect(response.matches, hasLength(2));
      final top = response.matches.first;
      expect(top.anilistId, 21);
      expect(top.filename, '[Group] One Piece - 1071 (1080p).mkv');
      expect(top.episode.number, 1071);
      expect(top.from, 845.25);
      expect(top.similarity, 0.9712);
      expect(top.imageUrl, 'https://api.trace.moe/image/aaa111?size=l');
    });

    test('takes the episode in AniList numbering, not from the filename, and '
        'keeps other query parameters on the image URL', () async {
      replySearch(200, 'search_low_confidence');

      final matches = (await repo.search(image)).matches;

      expect(matches[0].episode.number, 1); // filename says 13
      expect(matches[0].similarity, 0.8123);
      expect(matches[1].episode.label, 'Episodes 7–8');
      expect(matches[1].from, 1500.0);
      expect(
        matches[1].imageUrl,
        'https://api.trace.moe/image/bbb222?now=1700000000&size=l',
      );
    });

    test('an empty result has no matches', () async {
      replySearch(200, 'search_empty');

      expect((await repo.search(image)).matches, isEmpty);
    });

    test('a match without any episode (an OVA) has no episode', () async {
      replySearch(200, 'search_adult');

      final match = (await repo.search(image)).matches.single;
      expect(match.anilistId, 99939);
      expect(match.episode.number, isNull);
    });

    test('402 with the quota used up throws QuotaUsedUp', () async {
      replySearch(402, 'error_402_quota');

      await expectLater(repo.search(image), throwsA(isA<QuotaUsedUp>()));
    });

    test('402 for a search already running throws Busy', () async {
      replySearch(402, 'error_402_concurrency');

      await expectLater(repo.search(image), throwsA(isA<Busy>()));
    });

    test('429 throws Busy', () async {
      replySearch(429, 'error_429');

      await expectLater(repo.search(image), throwsA(isA<Busy>()));
    });

    test('no connection throws Offline', () async {
      failSearch(
        DioException.connectionError(
          requestOptions: RequestOptions(path: searchUrl),
          reason: 'Failed host lookup',
        ),
      );

      await expectLater(repo.search(image), throwsA(isA<Offline>()));
    });

    test('a timeout throws Offline', () async {
      failSearch(
        DioException.receiveTimeout(
          timeout: const Duration(seconds: 60),
          requestOptions: RequestOptions(path: searchUrl),
        ),
      );

      await expectLater(repo.search(image), throwsA(isA<Offline>()));
    });
  });

  group('prepare', () {
    test('returns the compressed bytes', () async {
      expect(await repo.prepare(image), [9, 9]);
      expect(compressed, [image]);
    });

    test('over 25 MB after compression throws ImageTooLarge', () async {
      repo = TraceMoeRepository(
        dio,
        compress: (_) async => Uint8List(maxUploadBytes + 1),
      );

      await expectLater(repo.prepare(image), throwsA(isA<ImageTooLarge>()));
    });
  });

  group('me', () {
    test('returns quota and quota used', () async {
      server.onGet(meUrl, (s) => s.reply(200, fixture('me')));

      final me = await repo.me();
      expect(me.quota, 100);
      expect(me.quotaUsed, 43);
    });

    test('no connection throws Offline', () async {
      server.onGet(
        meUrl,
        (s) => s.throws(
          0,
          DioException.connectionError(
            requestOptions: RequestOptions(path: meUrl),
            reason: 'Failed host lookup',
          ),
        ),
      );

      await expectLater(repo.me(), throwsA(isA<Offline>()));
    });
  });
}
