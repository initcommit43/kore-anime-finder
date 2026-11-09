import 'package:flutter_test/flutter_test.dart';
import 'package:kore/domain/add_action.dart';

void main() {
  group('decideAddAction', () {
    test('not on list: pre-fill Watching at the matched episode', () {
      final action = decideAddAction(entry: null, episode: 7);
      expect(action, isA<AddNew>());
      action as AddNew;
      expect(action.status, ListStatus.watching);
      expect(action.progress, 7);
    });

    test('watching, behind the match: update progress, keep status', () {
      final action = decideAddAction(
        entry: const ListEntry(status: ListStatus.watching, progress: 4),
        episode: 7,
      );
      expect(action, isA<UpdateProgress>());
      action as UpdateProgress;
      expect(action.from, 4);
      expect(action.to, 7);
      expect(action.status, ListStatus.watching);
    });

    test('planning, behind the match: update progress, move to watching', () {
      final action = decideAddAction(
        entry: const ListEntry(status: ListStatus.planning, progress: 0),
        episode: 3,
      ) as UpdateProgress;
      expect(action.from, 0);
      expect(action.to, 3);
      expect(action.status, ListStatus.watching);
    });

    test('paused, dropped or rewatching, behind the match: status kept', () {
      for (final status in [
        ListStatus.paused,
        ListStatus.dropped,
        ListStatus.rewatching,
      ]) {
        final action = decideAddAction(
          entry: ListEntry(status: status, progress: 1),
          episode: 2,
        ) as UpdateProgress;
        expect(action.status, status);
        expect(action.to, 2);
      }
    });

    test('progress already at or past the match: never moves backwards', () {
      for (final progress in [7, 9]) {
        final action = decideAddAction(
          entry: ListEntry(status: ListStatus.watching, progress: progress),
          episode: 7,
        );
        expect(action, isA<AlreadyOnList>());
        expect((action as AlreadyOnList).status, ListStatus.watching);
      }
    });

    test('completed is never changed, even with lower recorded progress', () {
      final action = decideAddAction(
        entry: const ListEntry(status: ListStatus.completed, progress: 3),
        episode: 7,
      );
      expect(action, isA<AlreadyOnList>());
      expect((action as AlreadyOnList).status, ListStatus.completed);
    });

    test('no episode, not on list: status only, no progress', () {
      final action = decideAddAction(entry: null, episode: null) as AddNew;
      expect(action.status, ListStatus.watching);
      expect(action.progress, isNull);
    });

    test('no episode, already on list: nothing to move forward', () {
      final action = decideAddAction(
        entry: const ListEntry(status: ListStatus.planning, progress: 0),
        episode: null,
      );
      expect(action, isA<AlreadyOnList>());
      expect((action as AlreadyOnList).status, ListStatus.planning);
    });

    test('episode past the episode count is capped at the count', () {
      final added = decideAddAction(
        entry: null,
        episode: 30,
        totalEpisodes: 12,
      ) as AddNew;
      expect(added.progress, 12);

      final atEnd = decideAddAction(
        entry: const ListEntry(status: ListStatus.watching, progress: 12),
        episode: 30,
        totalEpisodes: 12,
      );
      expect(atEnd, isA<AlreadyOnList>());
    });

    test('unknown episode count (still airing) does not cap', () {
      final added = decideAddAction(
        entry: null,
        episode: 30,
        totalEpisodes: null,
      ) as AddNew;
      expect(added.progress, 30);
    });
  });
}
