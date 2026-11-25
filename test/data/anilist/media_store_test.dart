import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kore/data/anilist/login.dart';
import 'package:kore/data/anilist/media_store.dart';
import 'package:kore/domain/media.dart';
import 'package:kore/domain/add_action.dart';
import 'package:kore/domain/anilist_failure.dart';

import '../../fakes.dart';

void main() {
  late FakeAniList aniList;
  late ProviderContainer container;

  Future<void> start({bool loggedIn = false}) async {
    container = ProviderContainer.test(
      overrides: fakeRepositories(
        FakeTraceMoe(),
        aniList,
        tokens: MemoryTokenStore(loggedIn ? 'saved-token' : null),
      ),
    );
    // Keep it alive and its login listener running, like a screen would.
    container.listen(mediaStoreProvider, (_, _) {});
    await pumpEventQueue();
    aniList.lookedUp.clear();
  }

  setUp(() {
    aniList = FakeAniList()
      ..known[21] = media(21)
      ..known[30] = media(30)
      ..entries[21] = const ListEntry(status: ListStatus.watching, progress: 4);
  });

  MediaStore store() => container.read(mediaStoreProvider.notifier);
  MediaStoreState state() => container.read(mediaStoreProvider);
  Login login() => container.read(loginProvider.notifier);

  group('logged out', () {
    setUp(start);

    test('looks up Media in one request, without List entries', () async {
      await store().lookup([21, 30, 21]);

      expect(aniList.lookedUp, hasLength(1));
      expect(aniList.lookedUp.single.ids, unorderedEquals([21, 30]));
      expect(aniList.lookedUp.single.withListEntries, isFalse);
      expect(state().media(21)!.title, 'Show 21');
      expect(state().listEntry(21), isA<ListEntryUnknown>());
    });

    test('known Media is not asked for again', () async {
      await store().lookup([21]);

      await store().lookup([21, 30]);

      expect(aniList.lookedUp.last.ids, [30]);
      await store().lookup([30, 21]);
      expect(aniList.lookedUp, hasLength(2));
    });

    test('an id AniList does not know stays unknown', () async {
      await store().lookup([424242]);

      expect(state().media(424242), isNull);
    });

    test('a failed lookup stays unknown and is tried again', () async {
      aniList.failing = true;
      await store().lookup([21]);
      expect(state().media(21), isNull);
      expect(state().status(21), MediaLookup.failed);

      aniList.failing = false;
      await store().lookup([21]);

      expect(aniList.lookedUp, hasLength(2));
      expect(state().media(21)!.title, 'Show 21');
      expect(state().status(21), MediaLookup.found);
    });

    test('loading while asked; unknown when AniList has no such id', () async {
      final lookup = store().lookup([21, 424242]);
      await Future<void>.microtask(() {});
      expect(state().status(21), MediaLookup.loading);

      await lookup;

      expect(state().status(21), MediaLookup.found);
      expect(state().status(424242), MediaLookup.unknown);
    });

    test('lookups asked for together go out as one request', () async {
      await Future.wait([
        store().lookup([21]),
        store().lookup([30]),
      ]);

      expect(aniList.lookedUp.single.ids, unorderedEquals([21, 30]));
    });

    test('an id already on its way is not asked for twice', () async {
      final first = store().lookup([21]);
      await Future<void>.microtask(() {});

      await store().lookup([21]);
      await first;

      expect(aniList.lookedUp, hasLength(1));
      expect(state().media(21), isNotNull);
    });

    test('no ids sends no request', () async {
      await store().lookup([]);

      expect(aniList.lookedUp, isEmpty);
    });
  });

  group('logged in', () {
    setUp(() => start(loggedIn: true));

    test(
      'asks for List entries; not on the list differs from unknown',
      () async {
        await store().lookup([21, 30]);

        expect(aniList.lookedUp.single.withListEntries, isTrue);
        final entry = (state().listEntry(21) as OnList).entry;
        expect(entry.status, ListStatus.watching);
        expect(entry.progress, 4);
        expect(state().listEntry(30), isA<NotOnList>());
        expect(state().listEntry(99), isA<ListEntryUnknown>());
      },
    );

    test(
      'a failed lookup leaves the List entry unknown, not "not on list"',
      () async {
        aniList.failing = true;

        await store().lookup([21]);

        expect(state().listEntry(21), isA<ListEntryUnknown>());
      },
    );

    test('known Media and List entry: no request', () async {
      await store().lookup([21]);

      await store().lookup([21]);

      expect(aniList.lookedUp, hasLength(1));
    });

    test('logging out clears List entries but keeps Media', () async {
      await store().lookup([21, 30]);

      await login().logout();
      await pumpEventQueue();

      expect(state().listEntry(21), isA<ListEntryUnknown>());
      expect(state().listEntry(30), isA<ListEntryUnknown>());
      expect(state().media(21)!.title, 'Show 21');
      expect(aniList.lookedUp, hasLength(1), reason: 'nothing to refetch');
    });

    test('entries arriving after a logout are dropped', () async {
      final lookup = store().lookup([21]);
      await login().logout();
      await lookup;

      expect(state().media(21), isNotNull);
      expect(state().listEntry(21), isA<ListEntryUnknown>());
    });

    test('a rejected token logs out and clears List entries', () async {
      await store().lookup([21]);
      expect(state().listEntry(21), isA<OnList>());
      aniList.revoked.add('saved-token');

      await store().lookup([99]);
      await pumpEventQueue();

      expect(container.read(loginProvider), isA<LoggedOut>());
      expect(state().listEntry(21), isA<ListEntryUnknown>());
      expect(state().media(21), isNotNull);
    });
  });

  group('logging in', () {
    setUp(start);

    test('refetches List entries for everything looked up while logged out, '
        'in one request', () async {
      await store().lookup([21]);
      await store().lookup([30]);
      expect(state().listEntry(21), isA<ListEntryUnknown>());

      await login().login();
      await pumpEventQueue();

      expect(aniList.lookedUp, hasLength(3));
      expect(aniList.lookedUp.last.ids, unorderedEquals([21, 30]));
      expect(aniList.lookedUp.last.withListEntries, isTrue);
      expect(state().listEntry(21), isA<OnList>());
      expect(state().listEntry(30), isA<NotOnList>());
    });

    test('with nothing looked up yet, sends nothing', () async {
      await login().login();
      await pumpEventQueue();

      expect(aniList.lookedUp, isEmpty);
    });

    test('the next search asks for List entries of known Media', () async {
      await store().lookup([21]);
      aniList.failing = true;
      await login().login();
      await pumpEventQueue();
      expect(state().listEntry(21), isA<ListEntryUnknown>());

      aniList.failing = false;
      await store().lookup([21]);

      expect(state().listEntry(21), isA<OnList>());
    });
  });

  group('save', () {
    setUp(() => start(loggedIn: true));

    test('shows the saved entry once AniList confirms it', () async {
      await store().lookup([30]);
      expect(state().listEntry(30), isA<NotOnList>());

      await store().save(30, status: ListStatus.watching, progress: 7);

      final entry = (state().listEntry(30) as OnList).entry;
      expect(entry.status, ListStatus.watching);
      expect(entry.progress, 7);
      expect(aniList.lookedUp, hasLength(1), reason: 'no refetch needed');
    });

    test('a failed save throws and leaves the entry as it was', () async {
      await store().lookup([30]);
      aniList.saveFailure = const AniListBusy();

      await expectLater(
        store().save(30, status: ListStatus.watching, progress: 7),
        throwsA(isA<AniListBusy>()),
      );
      expect(state().listEntry(30), isA<NotOnList>());
    });

    test('a save that lands after a logout is not stored', () async {
      final save = store().save(30, status: ListStatus.watching);
      await login().logout();
      await save;

      expect(state().listEntry(30), isA<ListEntryUnknown>());
    });
  });
}
