import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:kore/data/anilist/anilist_repository.dart';
import 'package:kore/data/anilist/session.dart';
import 'package:kore/domain/list_entry.dart';
import 'package:kore/domain/anilist_failure.dart';

Object? fixture(String name) =>
    jsonDecode(File('test/fixtures/anilist/$name.json').readAsStringSync());

const url = 'https://graphql.anilist.co';

void main() {
  late DioAdapter server;
  late AniListRepository repo;
  late List<RequestOptions> sent;
  late AniListSession session;
  late int rejections;

  setUp(() {
    final dio = Dio();
    server = DioAdapter(dio: dio);
    sent = [];
    session = AniListSession();
    rejections = 0;
    session.rejections.listen((_) => rejections++);
    repo = AniListRepository(dio, session);
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          sent.add(options);
          handler.next(options);
        },
      ),
    );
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

  group('logged out', () {
    test('asks for all ids in one request, without List entries', () async {
      reply(200, 'media_batch');

      final result = await repo.lookup([21, 116589, 21]);

      expect(sent, hasLength(1));
      expect(sent.single.headers, isNot(contains('Authorization')));
      final body = sent.single.data as Map<String, dynamic>;
      expect(body['variables'], {
        'ids': [21, 116589],
        'perPage': 2,
      });
      final query = body['query'] as String;
      expect(query, contains('media(id_in: \$ids)'));
      expect(query, contains('isAdult'));
      expect(query, isNot(contains('mediaListEntry')));
      expect(result.withListEntries, isFalse);
    });

    test('parses a normal batch', () async {
      reply(200, 'media_batch');

      final found = (await repo.lookup([21, 116589])).found;

      final onePiece = found[21]!.media;
      expect(onePiece.title, 'ONE PIECE');
      expect(onePiece.coverUrl, contains('bx21'));
      expect(onePiece.isAdult, isFalse);
      expect(onePiece.description, startsWith('Gold Roger'));
      expect(onePiece.genres, ['Action', 'Adventure', 'Comedy']);
      expect(onePiece.status, 'RELEASING');
      expect(onePiece.episodes, isNull);
      expect(onePiece.format, 'TV');
      expect(found[21]!.listEntry, isNull);

      final other = found[116589]!.media;
      expect(other.episodes, 12);
      expect(other.description, isNull);
    });

    test('marks an adult title as adult', () async {
      reply(200, 'media_batch_adult');

      final found = (await repo.lookup([900001, 21])).found;

      expect(found[900001]!.media.isAdult, isTrue);
      expect(found[21]!.media.isAdult, isFalse);
    });

    test('an id AniList does not return is left out (unknown)', () async {
      reply(200, 'media_batch');

      final found = (await repo.lookup([21, 116589, 424242])).found;

      expect(found.keys, unorderedEquals([21, 116589]));
    });

    test('no ids sends no request', () async {
      expect((await repo.lookup([])).found, isEmpty);
      expect(sent, isEmpty);
    });

    test('a 401 without a token is not a rejected token', () async {
      reply(401, 'error_unauthorized');

      await expectLater(repo.viewer(), throwsA(isA<AniListFailed>()));
      expect(rejections, 0);
    });
  });

  group('logged in', () {
    setUp(() => session.open('abc'));

    test('sends the token and asks for List entries', () async {
      reply(200, 'media_batch_with_list_entry');

      final result = await repo.lookup([116589, 21]);

      expect(sent.single.headers['Authorization'], 'Bearer abc');
      expect(
        (sent.single.data as Map)['query'] as String,
        contains('mediaListEntry { id status progress }'),
      );
      expect(result.withListEntries, isTrue);
      final entry = result.found[116589]!.listEntry!;
      expect(entry.status, ListStatus.watching);
      expect(entry.progress, 4);
      expect(result.found[21]!.listEntry, isNull);
    });

    test('the token is read per request, nothing is rebuilt', () async {
      reply(200, 'media_batch');
      await repo.lookup([21]);

      session.close();
      await repo.lookup([21]);

      expect(sent[0].headers['Authorization'], 'Bearer abc');
      expect(sent[1].headers, isNot(contains('Authorization')));
    });

    test('fetches the viewer', () async {
      reply(200, 'viewer');

      final viewer = await repo.viewer();

      expect(viewer.name, 'Kana');
      expect(viewer.avatarUrl, endsWith('default.png'));
    });

    test(
      '400 "Invalid token": reports the token and throws logged out',
      () async {
        reply(400, 'error_invalid_token');

        await expectLater(repo.lookup([21]), throwsA(isA<AniListLoggedOut>()));
        expect(rejections, 1);
        expect(session.token, isNull);
      },
    );

    test('401: reports the token and throws logged out', () async {
      reply(401, 'error_unauthorized');

      await expectLater(repo.viewer(), throwsA(isA<AniListLoggedOut>()));
      expect(rejections, 1);
      expect(session.token, isNull);
    });

    test('saves an entry and returns it as AniList saved it', () async {
      reply(200, 'save_entry');

      final entry = await repo.save(
        116589,
        status: ListStatus.watching,
        progress: 7,
      );

      final body = sent.single.data as Map<String, dynamic>;
      expect(body['query'], contains('SaveMediaListEntry'));
      expect(body['variables'], {
        'mediaId': 116589,
        'status': 'CURRENT',
        'progress': 7,
      });
      expect(entry.status, ListStatus.watching);
      expect(entry.progress, 7);
    });

    test('saving without progress leaves it out of the request', () async {
      reply(200, 'save_entry');

      await repo.save(116589, status: ListStatus.rewatching);

      expect((sent.single.data as Map)['variables'], {
        'mediaId': 116589,
        'status': 'REPEATING',
      });
    });

    test('a failed save throws', () async {
      reply(429, 'error_429');

      await expectLater(
        repo.save(116589, status: ListStatus.watching),
        throwsA(isA<AniListBusy>()),
      );
    });
  });

  group('failures', () {
    test('429 is busy', () async {
      reply(429, 'error_429');

      await expectLater(repo.lookup([21]), throwsA(isA<AniListBusy>()));
    });

    test('a GraphQL error fails', () async {
      reply(200, 'error_graphql');

      await expectLater(repo.lookup([21]), throwsA(isA<AniListFailed>()));
    });

    test('a 500 fails', () async {
      reply(500, 'error_graphql');

      await expectLater(repo.lookup([21]), throwsA(isA<AniListFailed>()));
    });

    test('no connection fails', () async {
      failWithConnectionError();

      await expectLater(repo.lookup([21]), throwsA(isA<AniListFailed>()));
    });

    test('a response of unexpected shape fails', () async {
      server.onPost(
        url,
        (s) => s.reply(200, {
          'data': {'Page': 3},
        }),
        data: Matchers.any,
      );

      await expectLater(repo.lookup([21]), throwsA(isA<AniListFailed>()));
    });
  });
  group('details', () {
    test('asks for one id without a token and parses the extras', () async {
      session.open('token-1');
      reply(200, 'media_details');

      final details = await repo.details(21);

      expect(sent.single.headers, isNot(contains('Authorization')));
      expect((sent.single.data as Map<String, dynamic>)['variables'], {
        'id': 21,
      });
      expect(details.bannerUrl, endsWith('banner/21.jpg'));
      expect(details.nativeTitle, 'ONE PIECE');
      expect((details.season, details.seasonYear), ('FALL', 1999));
      expect(details.startDate?.month, 10);
      expect((details.duration, details.averageScore), (24, 88));
      expect(details.source, 'MANGA');
      expect(details.studios, ['Studio One']);
      expect(details.nextAiring?.episode, 1160);
      expect(
        details.nextAiring?.airingAt,
        DateTime.fromMillisecondsSinceEpoch(1800000000 * 1000),
      );
    });

    test('characters keep their first voice actor; staff their role', () async {
      reply(200, 'media_details');

      final details = await repo.details(21);

      expect(details.characters, hasLength(2));
      final captain = details.characters.first;
      expect(captain.person.name, 'Captain One');
      expect(captain.role, 'MAIN');
      expect(captain.voiceActor?.name, 'Voice One');
      expect(details.characters.last.voiceActor, isNull);
      expect(details.characters.last.person.imageUrl, isNull);
      expect(details.staff.single.role, 'Original Creator');
    });

    test(
      'keeps anime relations only; unknown adult flag counts as adult',
      () async {
        reply(200, 'media_details');

        final details = await repo.details(21);

        expect(details.relations.single.id, 459);
        expect(details.relations.single.relation, 'SIDE_STORY');
        expect(details.relations.single.isAdult, isFalse);
        final recommended = details.recommendations.single;
        expect(recommended.id, 1735);
        expect(recommended.isAdult, isTrue);
        expect(recommended.coverUrl, isNull);
      },
    );

    test('a GraphQL error fails', () async {
      reply(200, 'error_graphql');

      await expectLater(repo.details(21), throwsA(isA<AniListFailed>()));
    });
  });
}
