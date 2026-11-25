import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kore/data/anilist/list_entry_edit.dart';
import 'package:kore/data/anilist/login.dart';
import 'package:kore/data/anilist/media_store.dart';
import 'package:kore/domain/add_button.dart';
import 'package:kore/domain/anilist_failure.dart';
import 'package:kore/domain/list_entry.dart';

import '../../fakes.dart';

ListEntryEdit edit({int? progress = 7, int? maxProgress = 12}) => ListEntryEdit(
  21,
  AddOpensSheet(
    'Add to AniList',
    status: ListStatus.watching,
    progress: progress,
    maxProgress: maxProgress,
  ),
);

void main() {
  group('progress', () {
    test('starts where "Add to AniList" offered', () {
      final e = edit();
      expect(e.status, ListStatus.watching);
      expect(e.progress, 7);
      expect(e.maxProgress, 12);
    });

    test('steps up to the episode count and no further', () {
      final e = edit(progress: 11);
      e.stepUp();
      expect(e.progress, 12);
      expect(e.canStepUp, isFalse);
      e.stepUp();
      expect(e.progress, 12);
    });

    test('steps down to 0 and no further', () {
      final e = edit(progress: 1);
      e.stepDown();
      expect(e.progress, 0);
      expect(e.canStepDown, isFalse);
      e.stepDown();
      expect(e.progress, 0);
    });

    test('without an episode count, no upper limit', () {
      final e = edit(progress: 500, maxProgress: null);
      expect(e.canStepUp, isTrue);
    });

    test('without an episode to go by, there is no stepper', () {
      final e = edit(progress: null);
      expect(e.canStepUp, isFalse);
      expect(e.canStepDown, isFalse);
    });
  });

  group('save', () {
    late FakeAniList aniList;
    late ProviderContainer container;

    setUp(() async {
      aniList = FakeAniList()..known[21] = media(21);
      container = ProviderContainer.test(
        overrides: fakeRepositories(
          FakeTraceMoe(),
          aniList,
          tokens: MemoryTokenStore('saved-token'),
        ),
      );
      container.listen(mediaStoreProvider, (_, _) {});
      await pumpEventQueue();
    });

    MediaStore store() => container.read(mediaStoreProvider.notifier);

    test('saves what was edited, locked while saving', () async {
      final e = edit()..status = ListStatus.paused;
      e.stepUp();

      final saving = e.save(store());
      expect(e.saving, isTrue);
      expect(e.canStepUp, isFalse);

      expect(await saving, isA<Saved>());
      expect(e.saving, isFalse);
      expect(aniList.saved.single, (
        mediaId: 21,
        status: ListStatus.paused,
        progress: 8,
      ));
      expect(
        (container.read(mediaStoreProvider).listEntry(21) as OnList)
            .entry
            .progress,
        8,
      );
    });

    test('busy: says to wait, then a retry clears the message', () async {
      aniList.saveFailure = const AniListBusy();
      final e = edit();

      final outcome = await e.save(store());

      expect((outcome as SaveFailed).message, 'Busy, try again in a minute');
      expect(e.error, 'Busy, try again in a minute');

      aniList.saveFailure = null;
      expect(await e.save(store()), isA<Saved>());
      expect(e.error, isNull);
    });

    test('any other failure: try again', () async {
      aniList.saveFailure = const AniListFailed();

      final outcome = await edit().save(store());

      expect((outcome as SaveFailed).message, "Couldn't save. Try again.");
    });

    test('token rejected: logged out, no error to show', () async {
      aniList.revoked.add('saved-token');
      final e = edit();

      expect(await e.save(store()), isA<SaveLoggedOut>());
      expect(e.error, isNull);
      await pumpEventQueue();
      expect(container.read(loginProvider), isA<LoggedOut>());
    });
  });
}
