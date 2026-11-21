import 'package:flutter_test/flutter_test.dart';
import 'package:kore/domain/episode.dart';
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
  // title, position, similarity, blurred
  (String, String?, String?, bool) shows,
);

void main() {
  final rows = <Row>[
    // Blurring.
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
    // Detail opened for a Media that isn't in the result.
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
    // Labels.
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
    );
    expect(view.positionAndSimilarity, 'Episode 7 · 12:34 · 94 %');
  });
}
