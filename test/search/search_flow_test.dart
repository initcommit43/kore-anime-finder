import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kore/data/anilist/media_store.dart';
import 'package:kore/domain/search_failure.dart';
import 'package:kore/domain/search_outcome.dart';
import 'package:kore/search/search_flow.dart';

import '../fakes.dart';

void main() {
  late FakeTraceMoe traceMoe;
  late FakeAniList aniList;
  late ProviderContainer container;
  late File image;

  setUp(() {
    traceMoe = FakeTraceMoe();
    aniList = FakeAniList();
    container = ProviderContainer.test(
      overrides: fakeRepositories(traceMoe, aniList),
    );
    final dir = Directory.systemTemp.createTempSync('kore_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    image = File('${dir.path}/shot.png')..writeAsBytesSync([1, 2, 3]);
  });

  SearchFlow flow() => container.read(searchFlowProvider.notifier);
  SearchState state() => container.read(searchFlowProvider);

  test('starts idle', () {
    expect(state(), isA<SearchIdle>());
  });

  test(
    'a search compresses, searches, looks up AniList and classifies',
    () async {
      traceMoe.replies.add(response([match(21, 0.97), match(30, 0.80)]));
      aniList.known[21] = media(21);
      aniList.known[30] = media(30);

      await flow().startSearch(image);

      expect(traceMoe.prepared.single, [1, 2, 3]);
      expect(traceMoe.searched.single, preparedBytes);
      expect(aniList.lookedUp.single.ids, [21, 30]);
      final result = (state() as SearchDone).result;
      expect(result.image, image);
      expect(result.uploaded, preparedBytes);
      final store = container.read(mediaStoreProvider);
      expect(store.media(21)!.title, 'Show 21');
      expect(store.media(30)!.title, 'Show 30');
      final outcome = result.outcome as Matched;
      expect(outcome.confidence, Confidence.confident);
      expect(outcome.main.anilistId, 21);
      expect(outcome.alternatives.single.anilistId, 30);
    },
  );

  test('is running while the search is in flight', () async {
    traceMoe.gate = Completer();
    traceMoe.replies.add(response([]));

    final search = flow().startSearch(image);
    await pumpEventQueue();
    expect(state(), isA<SearchRunning>());

    traceMoe.gate!.complete();
    await search;
    expect(state(), isA<SearchDone>());
  });

  test('an empty result is NoMatch', () async {
    traceMoe.replies.add(response([]));

    await flow().startSearch(image);

    expect((state() as SearchDone).result.outcome, isA<NoMatch>());
  });

  test('AniList unknown still gives a classified result', () async {
    traceMoe.replies.add(response([match(21, 0.95)]));

    await flow().startSearch(image);

    final result = (state() as SearchDone).result;
    expect(container.read(mediaStoreProvider).media(21), isNull);
    expect((result.outcome as Matched).main.anilistId, 21);
  });

  group('failures', () {
    for (final failure in const <SearchFailure>[
      QuotaUsedUp(),
      Busy(),
      Offline(),
      OtherHttpError(500),
    ]) {
      test('${failure.runtimeType} from the search', () async {
        traceMoe.replies.add(failure);

        await flow().startSearch(image);

        expect((state() as SearchFailed).failure, same(failure));
        expect(aniList.lookedUp, isEmpty);
      });
    }

    test('ImageTooLarge from compression; nothing is uploaded', () async {
      traceMoe.prepareFailure = const ImageTooLarge();

      await flow().startSearch(image);

      expect((state() as SearchFailed).failure, isA<ImageTooLarge>());
      expect(traceMoe.searched, isEmpty);
    });

    test('an unreadable file goes back to idle and rethrows', () async {
      await expectLater(
        flow().startSearch(File('${image.parent.path}/missing.png')),
        throwsA(isA<FileSystemException>()),
      );
      expect(state(), isA<SearchIdle>());
    });
  });

  test('a second call while running answers busy and sends nothing', () async {
    traceMoe.gate = Completer();
    traceMoe.replies.add(response([]));

    final first = flow().startSearch(image);
    await pumpEventQueue();
    expect(await flow().startSearch(image), SearchStart.busy);
    traceMoe.gate!.complete();

    expect(await first, SearchStart.started);
    expect(traceMoe.prepared, hasLength(1));
    expect(traceMoe.searched, hasLength(1));
    expect(state(), isA<SearchDone>());
  });

  test('retry re-sends the same compressed bytes', () async {
    traceMoe.replies
      ..add(const Busy())
      ..add(response([match(21, 0.95)]));

    await flow().startSearch(image);
    expect(state(), isA<SearchFailed>());
    await flow().retry();

    expect(traceMoe.prepared, hasLength(1));
    expect(traceMoe.searched, [preparedBytes, preparedBytes]);
    expect(state(), isA<SearchDone>());
  });

  test('retry does nothing when the failure has no Retry', () async {
    traceMoe.replies.add(const QuotaUsedUp());

    await flow().startSearch(image);
    await flow().retry();

    expect(traceMoe.searched, hasLength(1));
  });

  group('quota', () {
    test('is loaded from /me', () async {
      final quota = await container.read(quotaProvider.future);

      expect(quota.quota, 100);
      expect(quota.quotaUsed, 4);
    });

    for (final (name, reply) in [
      ('success', response([]) as Object),
      ('failure', const Busy()),
    ]) {
      test('is refreshed after a search ($name)', () async {
        container.listen(quotaProvider, (_, _) {});
        await container.read(quotaProvider.future);
        traceMoe.replies.add(reply);

        await flow().startSearch(image);
        await container.read(quotaProvider.future);

        expect(traceMoe.meCalls, 2);
      });
    }
  });
}
