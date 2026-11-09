import 'package:flutter_test/flutter_test.dart';
import 'package:kore/domain/episode.dart';
import 'package:kore/domain/search_outcome.dart';

TraceMatch match(int anilistId, double similarity) => TraceMatch(
  anilistId: anilistId,
  filename: 'show-$anilistId.mkv',
  episode: Episode.parse(1),
  from: 0,
  similarity: similarity,
  imageUrl: 'https://example.test/$anilistId.jpg',
);

void main() {
  group('classify', () {
    test('no results is no match', () {
      expect(classify([]), isA<NoMatch>());
    });

    test('top result at exactly 90 % is confident', () {
      final outcome = classify([match(1, 0.90)]) as Matched;
      expect(outcome.confidence, Confidence.confident);
      expect(outcome.main.anilistId, 1);
    });

    test('top result just under 90 % is not sure', () {
      final outcome = classify([match(1, 0.8999)]) as Matched;
      expect(outcome.confidence, Confidence.notSure);
      expect(outcome.main.anilistId, 1);
    });

    test('alternatives are up to 3 other shows, best first, no repeats', () {
      final outcome = classify([
        match(1, 0.95),
        match(1, 0.93),
        match(2, 0.80),
        match(2, 0.79),
        match(3, 0.70),
        match(4, 0.60),
        match(5, 0.50),
      ]) as Matched;
      expect(outcome.alternatives.map((m) => m.anilistId), [2, 3, 4]);
      expect(outcome.alternatives.first.similarity, 0.80);
    });

    test('the best result is the main one whatever the input order', () {
      final outcome =
          classify([match(2, 0.70), match(1, 0.95), match(3, 0.80)]) as Matched;
      expect(outcome.main.anilistId, 1);
      expect(outcome.confidence, Confidence.confident);
      expect(outcome.alternatives.map((m) => m.anilistId), [3, 2]);
    });

    test('all results from the same show leave no alternatives', () {
      final outcome =
          classify([match(1, 0.95), match(1, 0.90), match(1, 0.85)]) as Matched;
      expect(outcome.alternatives, isEmpty);
    });
  });

  group('swap', () {
    test('puts the tapped alternative in the main slot, old main takes its '
        'place, and a "not sure" result stays "not sure"', () {
      final outcome =
          classify([match(1, 0.80), match(2, 0.75), match(3, 0.70)]) as Matched;
      final swapped = outcome.swap(outcome.alternatives[1]);
      expect(swapped.main.anilistId, 3);
      expect(swapped.alternatives.map((m) => m.anilistId), [2, 1]);
      expect(swapped.confidence, Confidence.notSure);
    });
  });
}
