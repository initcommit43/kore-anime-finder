import 'package:flutter_test/flutter_test.dart';
import 'package:kore/domain/episode.dart';

void main() {
  group('Episode.parse', () {
    test('a single number is that episode', () {
      final episode = Episode.parse(7);
      expect(episode.number, 7);
      expect(episode.label, 'Episode 7');
    });

    test('missing episode (movies, some specials) has no number or label', () {
      final episode = Episode.parse(null);
      expect(episode.number, isNull);
      expect(episode.label, isNull);
    });

    test('a list of episodes uses the lowest for progress', () {
      final episode = Episode.parse([3, 2]);
      expect(episode.number, 2);
      expect(episode.label, 'Episodes 2–3');
    });

    test('a non-numeric episode is shown but has no number', () {
      final episode = Episode.parse('OVA');
      expect(episode.number, isNull);
      expect(episode.label, 'OVA');
    });

    test('a number sent as text is a normal episode', () {
      final episode = Episode.parse('12');
      expect(episode.number, 12);
      expect(episode.label, 'Episode 12');
    });

    test('an empty list is treated as no episode', () {
      final episode = Episode.parse(<int>[]);
      expect(episode.number, isNull);
      expect(episode.label, isNull);
    });

    test('a one-item list is a single episode', () {
      final episode = Episode.parse([5]);
      expect(episode.number, 5);
      expect(episode.label, 'Episode 5');
    });
  });
}
