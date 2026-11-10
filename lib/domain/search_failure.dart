/// Why a trace.moe search failed. The repository layer produces it, so the
/// rest of the app never sees a raw `DioException`.
sealed class SearchFailure {
  const SearchFailure();

  /// Maps an HTTP error status from trace.moe.
  factory SearchFailure.fromStatus(int statusCode) => switch (statusCode) {
    402 => const QuotaUsedUp(),
    429 || 503 => const Busy(),
    _ => OtherHttpError(statusCode),
  };
}

/// 402: the daily searches for this IP are used up (or a parallel request).
class QuotaUsedUp extends SearchFailure {
  const QuotaUsedUp();
}

/// 429 or 503.
class Busy extends SearchFailure {
  const Busy();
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
  OtherHttpError() => const FailureMessage('Search failed', canRetry: true),
};

/// Home quota counter, from trace.moe `/me`.
String quotaText({required int quota, required int quotaUsed}) {
  final left = quota - quotaUsed;
  return '${left < 0 ? 0 : left} of $quota searches left today';
}
