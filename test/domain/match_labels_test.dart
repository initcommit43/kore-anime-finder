import 'package:flutter_test/flutter_test.dart';
import 'package:kore/domain/episode.dart';
import 'package:kore/domain/match_labels.dart';
import 'package:kore/domain/search_outcome.dart';

import '../fakes.dart';

TraceMatch at(Object? episode, double from) => TraceMatch(
  anilistId: 1,
  filename: 'file.mkv',
  episode: Episode.parse(episode),
  from: from,
  similarity: 0.9,
  imageUrl: '',
);

void main() {
  group('matchTitle', () {
    test('AniList title when known', () {
      expect(matchTitle(match(21, 0.9), media(21)), 'Show 21');
    });

    test('filename when unknown', () {
      expect(matchTitle(match(21, 0.9), null), 'show-21.mkv');
    });
  });

  group('matchPosition', () {
    test('episode and timestamp', () {
      expect(matchPosition(at(7, 754)), 'Episode 7 · 12:34');
    });

    test('a range of episodes', () {
      expect(matchPosition(at([3, 4], 61)), 'Episodes 3–4 · 1:01');
    });

    test('only the timestamp without an episode', () {
      expect(matchPosition(at(null, 3725)), '1:02:05');
    });
  });

  group('similarityLabel', () {
    test('whole percent', () {
      expect(similarityLabel(0.94), '94 %');
    });

    test('rounds down so just below 90 % never reads 90', () {
      expect(similarityLabel(0.8999), '89 %');
    });

    test('no floating point drift', () {
      expect(similarityLabel(0.29), '29 %');
      expect(similarityLabel(1), '100 %');
    });
  });
}
