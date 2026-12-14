import 'package:flutter_test/flutter_test.dart';
import 'package:kore/domain/detail_labels.dart';
import 'package:kore/domain/media.dart';
import 'package:kore/domain/media_details.dart';

Media show({String? format = 'ONA', int? episodes = 12, String? status}) =>
    Media(
      id: 1,
      title: 'Overgeared',
      coverUrl: null,
      isAdult: false,
      description: null,
      genres: const ['Action'],
      status: status ?? 'RELEASING',
      episodes: episodes,
      format: format,
    );

void main() {
  group('airing', () {
    final now = DateTime(2026, 12, 14, 20);
    NextAiring inA(Duration d) => NextAiring(episode: 12, airingAt: now.add(d));

    test('whole days, rounded down', () {
      expect(
        airingLabel(inA(const Duration(days: 4, hours: 23)), now),
        'Ep 12 in 4 days',
      );
      expect(airingLabel(inA(const Duration(days: 1)), now), 'Ep 12 in 1 day');
    });

    test('hours, then minutes, under a day', () {
      expect(
        airingLabel(inA(const Duration(hours: 5, minutes: 59)), now),
        'Ep 12 in 5 hours',
      );
      expect(
        airingLabel(inA(const Duration(minutes: 1)), now),
        'Ep 12 in 1 minute',
      );
    });

    test('due or past: airs soon, until AniList moves on', () {
      expect(
        airingLabel(inA(const Duration(seconds: 30)), now),
        'Ep 12 airs soon',
      );
      expect(
        airingLabel(inA(const Duration(hours: -2)), now),
        'Ep 12 airs soon',
      );
    });
  });

  group('dates', () {
    test('as precise as AniList knows', () {
      expect(
        dateLabel(const FuzzyDate(year: 2026, month: 9, day: 27)),
        'Sep 27, 2026',
      );
      expect(dateLabel(const FuzzyDate(year: 2026, month: 9)), 'Sep 2026');
      expect(dateLabel(const FuzzyDate(year: 2026)), '2026');
    });

    test('no year, no date', () {
      expect(dateLabel(const FuzzyDate(month: 9, day: 27)), isNull);
      expect(dateLabel(null), isNull);
    });
  });

  test('season needs both name and year', () {
    expect(seasonLabel('FALL', 2026), 'Fall 2026');
    expect(seasonLabel('FALL', null), isNull);
    expect(seasonLabel(null, 2026), isNull);
  });

  test('source in words; unknown values left out', () {
    expect(sourceLabel('WEB_NOVEL'), 'Web novel');
    expect(sourceLabel('SOMETHING_NEW'), isNull);
  });

  test('relations in words, new ones from their name', () {
    expect(relationLabel('SIDE_STORY'), 'Side story');
    expect(relationLabel('SPIN_OFF'), 'Spin-off');
    expect(relationLabel('FAN_EDIT'), 'Fan edit');
  });

  test('character roles', () {
    expect(characterRoleLabel('MAIN'), 'Main');
    expect(characterRoleLabel(null), isNull);
  });

  group('meta line', () {
    test('format, year, native title', () {
      const details = MediaDetails(
        id: 1,
        seasonYear: 2026,
        nativeTitle: 'テムパル',
      );
      expect(detailMeta(show(), details), 'ONA · 2026 · テムパル');
    });

    test('the start year stands in for the season year', () {
      const details = MediaDetails(id: 1, startDate: FuzzyDate(year: 2025));
      expect(detailMeta(show(), details), 'ONA · 2025');
    });

    test('just the format while the extras load', () {
      expect(detailMeta(show(), null), 'ONA');
    });
  });

  group('info rows', () {
    test('in page order', () {
      const details = MediaDetails(
        id: 1,
        duration: 24,
        averageScore: 79,
        startDate: FuzzyDate(year: 2026, month: 9, day: 27),
        season: 'FALL',
        seasonYear: 2026,
        studios: ['Studio A'],
        source: 'WEB_NOVEL',
      );
      expect(infoRows(show(), details), [
        (label: 'Format', value: 'ONA'),
        (label: 'Episodes', value: '12'),
        (label: 'Duration', value: '24 min'),
        (label: 'Average score', value: '79%'),
        (label: 'Status', value: 'Airing'),
        (label: 'Start date', value: 'Sep 27, 2026'),
        (label: 'Season', value: 'Fall 2026'),
        (label: 'Studio', value: 'Studio A'),
        (label: 'Source', value: 'Web novel'),
      ]);
    });

    test('unknown values are left out', () {
      expect(infoRows(show(format: null, episodes: null), null), [
        (label: 'Status', value: 'Airing'),
      ]);
    });

    test('several studios', () {
      const details = MediaDetails(id: 1, studios: ['A', 'B']);
      expect(
        infoRows(show(), details),
        contains((label: 'Studios', value: 'A, B')),
      );
    });
  });
}
