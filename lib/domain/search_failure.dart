/// Why a trace.moe search failed. The repository layer produces it, so the
/// rest of the app never sees a raw `DioException`.
sealed class SearchFailure implements Exception {
  const SearchFailure();

  /// Maps an HTTP error status from trace.moe, with the response [body].
  ///
  /// trace.moe answers 402 both when the quota is used up and when a search
  /// from the same IP is still running (e.g. another device on the network).
  /// Only the first carries the quota numbers.
  factory SearchFailure.fromStatus(int statusCode, {Object? body}) =>
      switch (statusCode) {
        402 when _quotaUsedUp(body) => const QuotaUsedUp(),
        402 || 429 || 503 || 504 => const Busy(),
        413 => const ImageTooLarge(),
        _ => OtherHttpError(statusCode),
      };

  static bool _quotaUsedUp(Object? body) => switch (body) {
    {'quota': final num quota, 'quotaUsed': final num used} => used >= quota,
    _ => false,
  };
}

/// 402 with the daily searches for this IP used up.
class QuotaUsedUp extends SearchFailure {
  const QuotaUsedUp();
}

/// 429, 503, 504, or 402 because a search is already running.
class Busy extends SearchFailure {
  const Busy();
}

/// Over trace.moe's 25 MB limit, even after compression (or 413).
class ImageTooLarge extends SearchFailure {
  const ImageTooLarge();
}

/// No connection or a timeout.
class Offline extends SearchFailure {
  const Offline();
}

/// Any other 4xx or 5xx.
class OtherHttpError extends SearchFailure {
  const OtherHttpError(this.statusCode);

  final int statusCode;
}

/// What the user sees for a failed search.
class FailureMessage {
  const FailureMessage(this.text, {required this.canRetry});

  final String text;

  /// Whether a Retry button is shown.
  final bool canRetry;
}

FailureMessage messageFor(SearchFailure failure) => switch (failure) {
  QuotaUsedUp() => const FailureMessage(
    "Today's free searches on this network are used up. Resets within 24 "
    'hours. Switching between Wi-Fi and mobile data may help.',
    canRetry: false,
  ),
  Busy() => const FailureMessage('Busy, try again in a minute', canRetry: true),
  Offline() => const FailureMessage(
    "You're offline. Check your connection.",
    canRetry: true,
  ),
  ImageTooLarge() => const FailureMessage(
    'This image is too large to search',
    canRetry: false,
  ),
  OtherHttpError() => const FailureMessage('Search failed', canRetry: true),
};

/// Home quota counter, from trace.moe `/me`.
String quotaText({required int quota, required int quotaUsed}) {
  final left = quota - quotaUsed;
  return '${left < 0 ? 0 : left} of $quota searches left today';
}
