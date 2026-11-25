import 'package:flutter_test/flutter_test.dart';
import 'package:kore/domain/list_entry.dart';
import 'package:kore/domain/episode.dart';
import 'package:kore/domain/add_button.dart';
import 'package:kore/domain/match_view.dart';

import 'package:kore/domain/media.dart';
import 'package:kore/domain/search_outcome.dart';

import '../fakes.dart';

TraceMatch at(Object? episode, double from, {double similarity = 0.94}) =>
    TraceMatch(
      anilistId: 21,
      filename: 'show-21.mkv',
      episode: Episode.parse(episode),
      from: from,
      similarity: similarity,
      imageUrl: '',
    );

final ep7 = at(7, 754);
final known = media(21);
final adult = media(21, isAdult: true);

typedef Row = (
  String name,
  TraceMatch? match,
  Media? media,
  bool blurSetting,
  bool revealed,
  (String, String?, String?, bool) shows,
);

void main() {
  final rows = <Row>[
    (
      'known, not adult',
      ep7,
      known,
      true,
      false,
      ('Show 21', 'Episode 7 · 12:34', '94 %', false),
    ),
    (
      'adult',
      ep7,
      adult,
      true,
      false,
      ('Show 21', 'Episode 7 · 12:34', '94 %', true),
    ),
    (
      'adult, revealed',
      ep7,
      adult,
      true,
      true,
      ('Show 21', 'Episode 7 · 12:34', '94 %', false),
    ),
    (
      'adult, setting off',
      ep7,
      adult,
      false,
      false,
      ('Show 21', 'Episode 7 · 12:34', '94 %', false),
    ),
    (
      'unknown Media: fail closed',
      ep7,
      null,
      true,
      false,
      ('show-21.mkv', 'Episode 7 · 12:34', '94 %', true),
    ),
    (
      'unknown Media, revealed',
      ep7,
      null,
      true,
      true,
      ('show-21.mkv', 'Episode 7 · 12:34', '94 %', false),
    ),
    (
      'unknown Media, setting off',
      ep7,
      null,
      false,
      false,
      ('show-21.mkv', 'Episode 7 · 12:34', '94 %', false),
    ),
    (
      'no match, known',
      null,
      known,
      true,
      false,
      ('Show 21', null, null, false),
    ),
    (
      'no match, unknown Media',
      null,
      null,
      true,
      false,
      ('Unknown anime', null, null, true),
    ),
    (
      'a range of episodes',
      at([3, 4], 61),
      known,
      true,
      false,
      ('Show 21', 'Episodes 3–4 · 1:01', '94 %', false),
    ),
    (
      'no episode: timestamp only',
      at(null, 3725),
      known,
      true,
      false,
      ('Show 21', '1:02:05', '94 %', false),
    ),
    (
      'just below 90 % never reads 90',
      at(7, 754, similarity: 0.8999),
      known,
      true,
      false,
      ('Show 21', 'Episode 7 · 12:34', '89 %', false),
    ),
    (
      'no floating point drift',
      at(7, 754, similarity: 0.29),
      known,
      true,
      false,
      ('Show 21', 'Episode 7 · 12:34', '29 %', false),
    ),
    (
      '100 %',
      at(7, 754, similarity: 1),
      known,
      true,
      false,
      ('Show 21', 'Episode 7 · 12:34', '100 %', false),
    ),
  ];

  for (final (name, match, media, blurSetting, revealed, shows) in rows) {
    test(name, () {
      final view = MatchView.of(
        match: match,
        media: media,
        blurSetting: blurSetting,
        revealed: revealed,
        loggedIn: false,
        listEntry: const ListEntryUnknown(),
      );
      expect((view.title, view.position, view.similarity, view.blurred), shows);
    });
  }

  test('position and similarity on one line', () {
    final view = MatchView.of(
      match: ep7,
      media: known,
      blurSetting: true,
      revealed: false,
      loggedIn: false,
      listEntry: const ListEntryUnknown(),
    );
    expect(view.positionAndSimilarity, 'Episode 7 · 12:34 · 94 %');
  });

  group('Add to AniList', () {
    AddButton add({
      bool? loggedIn = true,
      ListEntryState listEntry = const NotOnList(),
      TraceMatch? match,
      Media? media,
    }) => MatchView.of(
      match: match ?? ep7,
      media: media ?? known,
      blurSetting: true,
      revealed: false,
      loggedIn: loggedIn,
      listEntry: listEntry,
    ).add;

    test('logged out: starts login', () {
      expect(add(loggedIn: false), isA<AddLogsIn>());
    });

    test('login still being checked: disabled', () {
      final button = add(loggedIn: null);
      expect(button, isA<AddDisabled>());
      expect(button.label, 'Add to AniList');
    });

    test('List entry unknown: disabled, the progress rule is not run', () {
      final button = add(listEntry: const ListEntryUnknown());
      expect(button, isA<AddDisabled>());
      expect(button.label, "Couldn't check your list");
    });

    test('not on the list: Watching at the matched episode', () {
      final button = add() as AddOpensSheet;
      expect(button.label, 'Add to AniList');
      expect(button.status, ListStatus.watching);
      expect(button.progress, 7);
      expect(button.maxProgress, known.episodes);
    });

    test('behind the match: update progress', () {
      final button = add(
        listEntry: const OnList(
          ListEntry(status: ListStatus.planning, progress: 3),
        ),
      ) as AddOpensSheet;
      expect(button.label, 'Update progress 3 → 7');
      expect(button.status, ListStatus.watching);
      expect(button.progress, 7);
    });

    test('completed: on your list, nothing moved', () {
      final button = add(
        listEntry: const OnList(
          ListEntry(status: ListStatus.completed, progress: 12),
        ),
      ) as AddOpensSheet;
      expect(button.label, 'On your list · Completed');
      expect(button.status, ListStatus.completed);
      expect(button.progress, 12);
    });

    test('no episode (Detail without a match): status only', () {
      final button =
          MatchView.of(
                match: null,
                media: known,
                blurSetting: true,
                revealed: false,
                loggedIn: true,
                listEntry: const OnList(
                  ListEntry(status: ListStatus.watching, progress: 4),
                ),
              ).add
              as AddOpensSheet;
      expect(button.label, 'On your list · Watching');
      expect(button.progress, isNull);
    });
  });
}
