import 'package:flutter_test/flutter_test.dart';
import 'package:kore/domain/add_button.dart';
import 'package:kore/domain/list_entry.dart';

/// Logged in, with the List entry known.
AddOpensSheet sheet({
  ListEntry? entry,
  required int? episode,
  int? totalEpisodes,
}) => addButton(
  loggedIn: true,
  listEntry: entry == null ? const NotOnList() : OnList(entry),
  episode: episode,
  totalEpisodes: totalEpisodes,
) as AddOpensSheet;

void main() {
  group('before the List entry is known', () {
    AddButton button({required bool? loggedIn}) => addButton(
      loggedIn: loggedIn,
      listEntry: const ListEntryUnknown(),
      episode: 7,
      totalEpisodes: 12,
    );

    test('logged out: starts login', () {
      expect(button(loggedIn: false), isA<AddLogsIn>());
    });

    test('login not settled: disabled', () {
      final add = button(loggedIn: null);
      expect(add, isA<AddDisabled>());
      expect(add.label, 'Add to AniList');
    });

    test(
      'logged in, entry unknown: disabled, the progress rule is not run',
      () {
        final add = button(loggedIn: true);
        expect(add, isA<AddDisabled>());
        expect(add.label, "Couldn't check your list");
      },
    );
  });

  test('not on list: add as Watching at the matched episode', () {
    final add = sheet(episode: 7, totalEpisodes: 12);
    expect(add.label, 'Add to AniList');
    expect(add.status, ListStatus.watching);
    expect(add.progress, 7);
    expect(add.maxProgress, 12);
  });

  test('watching, behind the match: update progress, keep status', () {
    final add = sheet(
      entry: const ListEntry(status: ListStatus.watching, progress: 4),
      episode: 7,
    );
    expect(add.label, 'Update progress 4 → 7');
    expect(add.status, ListStatus.watching);
    expect(add.progress, 7);
  });

  test('planning, behind the match: update progress, move to watching', () {
    final add = sheet(
      entry: const ListEntry(status: ListStatus.planning, progress: 0),
      episode: 3,
    );
    expect(add.label, 'Update progress 0 → 3');
    expect(add.status, ListStatus.watching);
  });

  test('paused, dropped or rewatching, behind the match: status kept', () {
    for (final status in [
      ListStatus.paused,
      ListStatus.dropped,
      ListStatus.rewatching,
    ]) {
      final add = sheet(
        entry: ListEntry(status: status, progress: 1),
        episode: 2,
      );
      expect(add.status, status);
      expect(add.progress, 2);
    }
  });

  test('progress at or past the match: never moves backwards', () {
    for (final progress in [7, 9]) {
      final add = sheet(
        entry: ListEntry(status: ListStatus.watching, progress: progress),
        episode: 7,
      );
      expect(add.label, 'On your list · Watching');
      expect(add.progress, progress, reason: 'the sheet opens at the list');
    }
  });

  test('completed is never changed, even with lower recorded progress', () {
    final add = sheet(
      entry: const ListEntry(status: ListStatus.completed, progress: 3),
      episode: 7,
    );
    expect(add.label, 'On your list · Completed');
    expect(add.status, ListStatus.completed);
    expect(add.progress, 3);
  });

  test('no episode, not on list: status only, no progress', () {
    final add = sheet(episode: null);
    expect(add.status, ListStatus.watching);
    expect(add.progress, isNull);
  });

  test('no episode, already on list: status only', () {
    final add = sheet(
      entry: const ListEntry(status: ListStatus.planning, progress: 0),
      episode: null,
    );
    expect(add.label, 'On your list · Planning');
    expect(add.progress, isNull);
  });

  test('episode past the episode count is capped at the count', () {
    expect(sheet(episode: 30, totalEpisodes: 12).progress, 12);

    final atEnd = sheet(
      entry: const ListEntry(status: ListStatus.watching, progress: 12),
      episode: 30,
      totalEpisodes: 12,
    );
    expect(atEnd.label, 'On your list · Watching');
  });

  test('unknown episode count (still airing) does not cap', () {
    expect(sheet(episode: 30).progress, 30);
  });
}
