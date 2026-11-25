import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kore/data/anilist/login.dart';
import 'package:kore/data/share_receiver.dart';
import 'package:kore/domain/search_outcome.dart';
import 'package:kore/search/search_flow.dart';
import 'package:kore/ui/app_events.dart';

import '../fakes.dart';

void main() {
  late FakeTraceMoe traceMoe;
  late FakeAniList aniList;
  late FakeBrowser browser;
  late FakeShareReceiver shares;
  late ProviderContainer container;
  late List<AppEvent> events;

  Future<void> start({String? saved}) async {
    container = ProviderContainer.test(
      overrides: [
        ...fakeRepositories(
          traceMoe,
          aniList,
          tokens: MemoryTokenStore(saved),
          browser: browser,
        ),
        shareReceiverProvider.overrideWithValue(shares),
      ],
    );
    events = [];
    container.read(appEventsProvider).listen(events.add);
    await pumpEventQueue();
  }

  List<String> messages() => [
    for (final e in events)
      if (e case ShowMessage(:final text)) text,
  ];

  setUp(() {
    traceMoe = FakeTraceMoe();
    aniList = FakeAniList();
    browser = FakeBrowser();
    shares = FakeShareReceiver();
  });

  test('a finished search opens Results', () async {
    await start();

    await search(container, traceMoe, response([match(21, 0.97)]));

    expect(events.single, isA<OpenResults>());
  });

  test('a swap on Results opens nothing', () async {
    await start();
    await search(
      container,
      traceMoe,
      response([match(21, 0.97), match(30, 0.5)]),
    );
    events.clear();

    final done = container.read(searchFlowProvider) as SearchDone;
    container
        .read(searchFlowProvider.notifier)
        .swap((done.result.outcome as Matched).alternatives.single);

    expect(events, isEmpty);
  });

  test('a shared image is searched and opens Results', () async {
    await start();
    traceMoe.replies.add(response([match(21, 0.97)]));

    shares.share(FakeImage('/cache/shared/a.png'));
    await pumpEventQueue();

    expect(traceMoe.preparedPaths, ['/cache/shared/a.png']);
    expect(events.single, isA<OpenResults>());
  });

  test('a share while a search runs says so and searches nothing', () async {
    await start();
    traceMoe.gate = Completer();
    final running = search(container, traceMoe, response([match(21, 0.97)]));
    await pumpEventQueue();

    shares.share(FakeImage('/cache/shared/b.png'));
    await pumpEventQueue();

    expect(messages(), ['A search is already running']);
    expect(traceMoe.preparedPaths, ['shot.png']);
    traceMoe.gate!.complete();
    await running;
  });

  test('a rejected token says to log in again, once', () async {
    aniList.revoked.add('saved-token');

    await start(saved: 'saved-token');

    expect(messages(), ['Logged out, log in again']);
  });

  test('a failed login says so; a cancelled one says nothing', () async {
    await start();
    aniList.viewerFailing = true;

    await container.read(loginProvider.notifier).login();
    expect(messages(), ["Couldn't log in to AniList"]);

    browser.token = null;
    await container.read(loginProvider.notifier).login();
    expect(messages(), hasLength(1));

    browser.token = 'new-token';
    await container.read(loginProvider.notifier).login();
    expect(messages(), hasLength(2), reason: 'each failure is reported');
  });
}
