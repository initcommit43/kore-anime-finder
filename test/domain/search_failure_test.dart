import 'package:flutter_test/flutter_test.dart';
import 'package:kore/domain/search_failure.dart';

void main() {
  group('SearchFailure.fromStatus', () {
    test('402 with the quota used up is quota used up', () {
      expect(
        SearchFailure.fromStatus(402, body: {'quota': 100, 'quotaUsed': 100}),
        isA<QuotaUsedUp>(),
      );
    });

    test('402 without quota numbers is a search already running: busy', () {
      expect(
        SearchFailure.fromStatus(
          402,
          body: {'error': 'Concurrency limit exceeded'},
        ),
        isA<Busy>(),
      );
      expect(SearchFailure.fromStatus(402), isA<Busy>());
    });

    test('402 with quota left is busy', () {
      expect(
        SearchFailure.fromStatus(402, body: {'quota': 100, 'quotaUsed': 40}),
        isA<Busy>(),
      );
    });

    test('429, 503 and 504 are busy', () {
      for (final status in [429, 503, 504]) {
        expect(SearchFailure.fromStatus(status), isA<Busy>());
      }
    });

    test('413 is an image too large', () {
      expect(SearchFailure.fromStatus(413), isA<ImageTooLarge>());
    });

    test('other 4xx and 5xx are a failed search with the status kept', () {
      for (final status in [400, 404, 405, 500, 502]) {
        final failure = SearchFailure.fromStatus(status);
        expect(failure, isA<OtherHttpError>());
        expect((failure as OtherHttpError).statusCode, status);
      }
    });
  });

  group('messageFor', () {
    test('quota used up explains the per-network daily limit, no retry', () {
      final m = messageFor(const QuotaUsedUp());
      expect(
        m.text,
        "Today's free searches on this network are used up. Resets within 24 "
        'hours. Switching between Wi-Fi and mobile data may help.',
      );
      expect(m.canRetry, isFalse);
    });

    test('busy asks to try again in a minute, with retry', () {
      final m = messageFor(const Busy());
      expect(m.text, 'Busy, try again in a minute');
      expect(m.canRetry, isTrue);
    });

    test('offline gives a short offline message, with retry', () {
      final m = messageFor(const Offline());
      expect(m.text, "You're offline. Check your connection.");
      expect(m.canRetry, isTrue);
    });

    test('image too large says so, no retry', () {
      final m = messageFor(const ImageTooLarge());
      expect(m.text, 'This image is too large to search');
      expect(m.canRetry, isFalse);
    });

    test('any other HTTP error is "Search failed", with retry', () {
      final m = messageFor(const OtherHttpError(500));
      expect(m.text, 'Search failed');
      expect(m.canRetry, isTrue);
    });
  });

  group('quotaText', () {
    test('shows searches left out of the daily quota', () {
      expect(
        quotaText(quota: 100, quotaUsed: 37),
        '63 of 100 searches left today',
      );
    });

    test('never goes below 0', () {
      expect(
        quotaText(quota: 100, quotaUsed: 104),
        '0 of 100 searches left today',
      );
    });
  });
}
