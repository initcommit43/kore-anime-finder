import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:kore/data/anilist/login.dart';
import 'package:kore/data/anilist/session.dart';
import 'package:kore/data/providers.dart';

import '../../fakes.dart';

void main() {
  group('tokenFromCallback', () {
    test('reads access_token from the fragment', () {
      expect(
        tokenFromCallback(
          'kore://auth#access_token=abc.def&token_type=Bearer&expires_in=31536000',
        ),
        'abc.def',
      );
    });

    test('null without a fragment, e.g. when access was denied', () {
      expect(tokenFromCallback('kore://auth?error=access_denied'), isNull);
      expect(tokenFromCallback('kore://auth'), isNull);
    });

    test('null for an empty token', () {
      expect(tokenFromCallback('kore://auth#access_token=&x=1'), isNull);
    });
  });

  late FakeAniList aniList;
  late MemoryTokenStore tokens;
  late FakeBrowser browser;
  late ProviderContainer container;

  Future<void> start({String? saved}) async {
    tokens = MemoryTokenStore(saved);
    container = ProviderContainer.test(
      overrides: fakeRepositories(
        FakeTraceMoe(),
        aniList,
        tokens: tokens,
        browser: browser,
      ),
    );
    container.listen(loginProvider, (_, _) {});
    await pumpEventQueue();
  }

  LoginState state() => container.read(loginProvider);
  Login login() => container.read(loginProvider.notifier);
  AniListSession session() => container.read(aniListSessionProvider);

  setUp(() {
    aniList = FakeAniList();
    browser = FakeBrowser();
  });

  group('at launch', () {
    test('loading until the saved token has been read', () {
      container = ProviderContainer.test(
        overrides: fakeRepositories(FakeTraceMoe(), aniList),
      );

      expect(container.read(loginProvider), isA<LoginLoading>());
    });

    test('no saved token: logged out, AniList not asked', () async {
      await start();

      expect(state(), isA<LoggedOut>());
      expect(aniList.viewerCalls, 0);
    });

    test('a saved token: logged in with the viewer\'s profile', () async {
      await start(saved: 'saved-token');

      expect((state() as LoggedIn).viewer!.name, 'Kana');
      expect(session().token, 'saved-token');
    });

    test('a revoked token: logged out and the token is forgotten', () async {
      aniList.revoked.add('saved-token');

      await start(saved: 'saved-token');

      expect(state(), isA<LoggedOut>());
      expect((state() as LoggedOut).rejected, isTrue);
      expect(tokens.token, isNull);
      expect(session().token, isNull);
    });

    test('offline: still logged in, without a profile', () async {
      aniList.viewerFailing = true;

      await start(saved: 'saved-token');

      expect((state() as LoggedIn).viewer, isNull);
      expect(tokens.token, 'saved-token');
    });
  });

  group('login', () {
    setUp(start);

    test('opens the implicit grant page for the client id', () async {
      await login().login();

      final url = browser.opened.single;
      expect(url.host, 'anilist.co');
      expect(url.path, '/api/v2/oauth/authorize');
      expect(url.queryParameters, {
        'client_id': '1234',
        'response_type': 'token',
      });
    });

    test('logs in, saves the token and shows the profile', () async {
      final result = await login().login();

      expect(result, LoginResult.loggedIn);
      expect((state() as LoggedIn).viewer!.name, 'Kana');
      expect(tokens.token, 'new-token');
      expect(session().token, 'new-token');
    });

    test('closing the page: cancelled, still logged out', () async {
      browser.token = null;

      final result = await login().login();

      expect(result, LoginResult.cancelled);
      expect(state(), isA<LoggedOut>());
      expect(tokens.token, isNull);
    });

    test(
      'AniList unreachable after approving: failed, nothing saved',
      () async {
        aniList.viewerFailing = true;

        final result = await login().login();

        expect(result, LoginResult.failed);
        expect(state(), isA<LoggedOut>());
        expect(tokens.token, isNull);
        expect(session().token, isNull);
      },
    );

    test('a token rejected right away: failed, no "log in again"', () async {
      aniList.revoked.add('new-token');

      final result = await login().login();

      expect(result, LoginResult.failed);
      expect((state() as LoggedOut).rejected, isFalse);
    });

    test('logging in while the page is open', () async {
      browser.gate = Completer();

      final result = login().login();

      expect((state() as LoggedOut).loggingIn, isTrue);
      browser.gate!.complete();
      await result;
      expect(state(), isA<LoggedIn>());
    });

    test('a second login joins the first instead of opening a page', () async {
      final first = login().login();
      final second = login().login();

      expect(await second, LoginResult.loggedIn);
      expect(await first, LoginResult.loggedIn);
      expect(browser.opened, hasLength(1));
    });

    test('a failed login is marked, a cancelled one is not', () async {
      aniList.viewerFailing = true;
      await login().login();
      expect((state() as LoggedOut).loginFailed, isTrue);

      browser.token = null;
      await login().login();
      expect((state() as LoggedOut).loginFailed, isFalse);
    });
  });

  group('logout', () {
    setUp(() => start(saved: 'saved-token'));

    test('forgets the token', () async {
      await login().logout();

      expect(state(), isA<LoggedOut>());
      expect((state() as LoggedOut).rejected, isFalse);
      expect(tokens.token, isNull);
      expect(session().token, isNull);
    });

    test('a rejection of an earlier token is ignored', () async {
      await login().logout();
      await login().login();

      session().reject('saved-token');
      await pumpEventQueue();

      expect(state(), isA<LoggedIn>());
      expect(tokens.token, 'new-token');
    });
  });

  test(
    'with the real repository, a revoked token at launch logs out',
    () async {
      final dio = Dio();
      final sent = <RequestOptions>[];
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            sent.add(options);
            handler.next(options);
          },
        ),
      );
      DioAdapter(dio: dio).onPost(
        'https://graphql.anilist.co',
        (server) => server.reply(
          400,
          jsonDecode(
            File('test/fixtures/anilist/error_invalid_token.json')
                .readAsStringSync(),
          ),
        ),
        data: Matchers.any,
      );
      tokens = MemoryTokenStore('saved-token');
      container = ProviderContainer.test(
        overrides: [
          aniListDioProvider.overrideWithValue(dio),
          tokenStoreProvider.overrideWithValue(tokens),
        ],
      );
      container.listen(loginProvider, (_, _) {});

      await pumpEventQueue();

      expect(sent.single.headers['Authorization'], 'Bearer saved-token');
      expect((state() as LoggedOut).rejected, isTrue);
      expect(tokens.token, isNull);
    },
  );
}
