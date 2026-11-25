import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kore/data/anilist/login.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kore/domain/add_button.dart';
import 'package:kore/domain/match_view.dart';

import 'package:kore/domain/media.dart';
import 'package:kore/domain/search_outcome.dart';
import 'package:kore/search/search_flow.dart';
import 'package:kore/ui/match_views.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes.dart';

void main() {
  late FakeTraceMoe traceMoe;
  late FakeAniList aniList;
  late FakeBrowser browser;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    traceMoe = FakeTraceMoe();
    browser = FakeBrowser();
    aniList = FakeAniList()
      ..known[21] = Media(
        id: 21,
        title: 'ONE PIECE',
        coverUrl: 'https://img.anili.st/21.jpg',
        isAdult: false,
        description: 'Gold Roger.<br>Pirate King.',
        genres: const ['Action'],
        status: 'RELEASING',
        episodes: null,
        format: 'TV',
      )
      ..known[30] = media(30, isAdult: true);
    container = ProviderContainer.test(
      overrides: fakeRepositories(traceMoe, aniList, browser: browser),
    );
    await pumpEventQueue();
    await search(
      container,
      traceMoe,
      response([match(21, 0.95), match(30, 0.5), match(99, 0.4)]),
    );
  });

  MatchView view(int id) => container.read(matchViewProvider(id));

  test('Media fields come from the Media store', () {
    final onePiece = view(21);

    expect(onePiece.title, 'ONE PIECE');
    expect(onePiece.info, 'TV · Airing');
    expect(onePiece.genres, ['Action']);
    expect(onePiece.synopsis, 'Gold Roger.\nPirate King.');
    expect(onePiece.lookup, MediaLookup.found);
  });

  test('the still is the matched frame; the cover falls back to it', () {
    expect(view(21).stillUrl, match(21, 0).imageUrl);
    expect(view(21).coverUrl, 'https://img.anili.st/21.jpg');

    expect(view(30).coverUrl, match(30, 0).imageUrl, reason: 'no cover');
    expect(view(99).coverUrl, match(99, 0).imageUrl, reason: 'no Media');
    expect(view(99).lookup, MediaLookup.unknown);
  });

  test('an alternative has its own Match', () {
    expect(view(30).match!.anilistId, 30);
    expect(view(30).positionAndSimilarity, 'Episode 7 · 12:34 · 50 %');
  });

  test('an id outside the result has no Match', () {
    expect(view(424242).match, isNull);
    expect(view(424242).positionAndSimilarity, isNull);
  });

  test('adult images stay blurred until revealed', () {
    expect(view(30).blurred, isTrue);
    expect(view(99).blurred, isTrue, reason: 'unknown fails closed');

    container.read(revealedProvider.notifier).reveal(30);

    expect(view(30).blurred, isFalse);
    expect(view(99).blurred, isTrue);
  });

  test('a swap moves the alternative into the main slot', () {
    container.read(searchFlowProvider.notifier).swap(view(30).match!);

    final outcome =
        (container.read(searchFlowProvider) as SearchDone).result.outcome
            as Matched;
    expect(outcome.main.anilistId, 30);
    expect(outcome.alternatives.map((m) => m.anilistId), [21, 99]);
    expect(view(21).match, isNotNull, reason: 'still in the result');
  });

  test(
    'logged out: Add logs in; while the login page is open it waits',
    () async {
      expect(view(21).add, isA<AddLogsIn>());

      browser.gate = Completer();
      final login = container.read(loginProvider.notifier).login();

      expect(view(21).add, isA<AddDisabled>());
      browser.gate!.complete();
      await login;
      await pumpEventQueue();
      expect(view(21).add, isA<AddOpensSheet>());
    },
  );
}
