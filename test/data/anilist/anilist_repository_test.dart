import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:kore/data/anilist/anilist_repository.dart';
import 'package:kore/domain/add_action.dart';

Object? fixture(String name) =>
    jsonDecode(File('test/fixtures/anilist/$name.json').readAsStringSync());

const url = 'https://graphql.anilist.co';

void main() {
  late Dio dio;
  late DioAdapter server;
  late AniListRepository repo;
  late List<RequestOptions> sent;

  setUp(() {
    dio = Dio();
    server = DioAdapter(dio: dio);
    sent = [];
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          sent.add(options);
          handler.next(options);
        },
      ),
    );
    repo = AniListRepository(dio);
  });

  void reply(int status, String name) => server.onPost(
    url,
    (s) => s.reply(status, fixture(name)),
    data: Matchers.any,
  );

  void failWithConnectionError() => server.onPost(
    url,
    (s) => s.throws(
      0,
      DioException.connectionError(
        requestOptions: RequestOptions(path: url),
        reason: 'Failed host lookup',
      ),
    ),
    data: Matchers.any,
  );

  test('asks for all ids in one request, without the list entry', () async {
    reply(200, 'media_batch');

    await repo.lookup([21, 116589, 21]);

    expect(sent, hasLength(1));
    final body = sent.single.data as Map<String, dynamic>;
    expect(body['variables'], {
      'ids': [21, 116589],
      'perPage': 2,
    });
    final query = body['query'] as String;
    expect(query, contains('media(id_in: \$ids)'));
    expect(query, contains('isAdult'));
    expect(query, isNot(contains('mediaListEntry')));
  });

  test('parses a normal batch', () async {
    reply(200, 'media_batch');

    final media = await repo.lookup([21, 116589]);

    final onePiece = media[21]!;
    expect(onePiece.title, 'ONE PIECE');
    expect(onePiece.coverUrl, contains('bx21'));
    expect(onePiece.isAdult, isFalse);
    expect(onePiece.description, startsWith('Gold Roger'));
    expect(onePiece.genres, ['Action', 'Adventure', 'Comedy']);
    expect(onePiece.status, 'RELEASING');
    expect(onePiece.episodes, isNull);
    expect(onePiece.format, 'TV');
    expect(onePiece.listEntry, isNull);

    final other = media[116589]!;
    expect(other.episodes, 12);
    expect(other.description, isNull);
  });

  test('marks an adult title as adult', () async {
    reply(200, 'media_batch_adult');

    final media = await repo.lookup([900001, 21]);

    expect(media[900001]!.isAdult, isTrue);
    expect(media[21]!.isAdult, isFalse);
  });

  test('an id AniList does not return is left out (unknown)', () async {
    reply(200, 'media_batch');

    final media = await repo.lookup([21, 116589, 424242]);

    expect(media.keys, unorderedEquals([21, 116589]));
    expect(media[424242], isNull);
  });

  test('429 gives an empty result instead of throwing', () async {
    reply(429, 'error_429');

    expect(await repo.lookup([21]), isEmpty);
  });

  test('a GraphQL error gives an empty result', () async {
    reply(200, 'error_graphql');

    expect(await repo.lookup([21]), isEmpty);
  });

  test('no connection gives an empty result', () async {
    failWithConnectionError();

    expect(await repo.lookup([21]), isEmpty);
  });

  test('no ids sends no request', () async {
    expect(await repo.lookup([]), isEmpty);
    expect(sent, isEmpty);
  });

  group('session cache', () {
    test('ids already looked up are not requested again', () async {
      reply(200, 'media_batch');
      await repo.lookup([21, 116589]);

      final media = await repo.lookup([116589, 21]);

      expect(sent, hasLength(1));
      expect(media[21]!.title, 'ONE PIECE');
    });

    test('cached returns looked-up media without a request', () async {
      reply(200, 'media_batch');
      await repo.lookup([21]);

      expect(repo.cached(21)!.title, 'ONE PIECE');
      expect(repo.cached(424242), isNull);
      expect(sent, hasLength(1));
    });

    test('only ids not looked up yet are requested', () async {
      reply(200, 'media_batch');
      await repo.lookup([21]);
      reply(200, 'media_batch_adult');

      final media = await repo.lookup([21, 900001]);

      expect(sent, hasLength(2));
      expect((sent.last.data as Map)['variables'], {
        'ids': [900001],
        'perPage': 1,
      });
      expect(media.keys, unorderedEquals([21, 900001]));
    });

    test('a failed lookup is tried again next time', () async {
      failWithConnectionError();
      await repo.lookup([21]);
      reply(200, 'media_batch');

      final media = await repo.lookup([21]);

      expect(sent, hasLength(2));
      expect(media[21]!.title, 'ONE PIECE');
    });
  });

  group('with the list entry (logged in, M2)', () {
    test('asks for it and parses it', () async {
      repo = AniListRepository(dio, withListEntry: true);
      reply(200, 'media_batch_with_list_entry');

      final media = await repo.lookup([116589, 21]);

      expect(
        (sent.single.data as Map)['query'] as String,
        contains('mediaListEntry { id status progress }'),
      );
      final entry = media[116589]!.listEntry!;
      expect(entry.status, ListStatus.watching);
      expect(entry.progress, 4);
      expect(media[21]!.listEntry, isNull);
    });
  });
}
