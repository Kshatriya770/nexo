import 'dart:math';

import 'package:nexo_core/nexo_core.dart';

/// Capped exponential backoff with jitter, and a hard attempt ceiling.
///
/// PRD §27 forbids unbounded retry loops, and CLAUDE.md repeats it as a hard
/// rule. Both halves matter and fail differently:
///
///   * **Uncapped delay** turns a peer that comes back after an hour into a
///     transfer that waits days for its next attempt.
///   * **Unbounded attempts** turn a permanently broken item into a battery
///     drain that never surfaces to the user.
///
/// Jitter is not decoration. Without it, every queued item that failed during
/// the same Wi-Fi drop retries at the same instant, and the reconnection
/// stampede causes the next failure.
final class RetryPolicy {
  const RetryPolicy({
    this.baseDelay = const Duration(seconds: 2),
    this.maxDelay = const Duration(minutes: 5),
    this.maxAttempts = 8,
    this.jitterFraction = 0.2,
  }) : assert(maxAttempts > 0, 'A queue that never attempts is a dropped item'),
       assert(
         jitterFraction >= 0 && jitterFraction < 1,
         'Jitter beyond ±100% could produce a negative delay',
       );

  /// Delay after the first failure.
  final Duration baseDelay;

  /// The ceiling. Doubling stops here, however many attempts have been made.
  final Duration maxDelay;

  /// After this many failed attempts the item is terminally failed and
  /// surfaces to the user. It is never retried again, and it never vanishes.
  final int maxAttempts;

  /// Delays are spread by ±this fraction.
  final double jitterFraction;

  /// Guards against `1 << n` overflowing into nonsense for an absurd attempt
  /// count. Anything past this is already pinned to [maxDelay] anyway.
  static const int _maxExponent = 30;

  bool hasAttemptsLeft(int attempt) => attempt < maxAttempts;

  /// Whether a failure is worth another attempt at all.
  ///
  /// A non-retryable failure — a checksum mismatch, an unsupported payload —
  /// will fail identically forever. Retrying it eight times just delays
  /// telling the user something they need to act on.
  bool shouldRetry(int attempt, NexoFailure failure) =>
      failure.isRetryable && hasAttemptsLeft(attempt);

  /// The delay after [attempt] failures (1 for the first failure).
  ///
  /// [random] is injected so tests can assert the bounds deterministically
  /// rather than probabilistically.
  Duration delayAfter(int attempt, {Random? random}) {
    if (attempt < 1) {
      throw ArgumentError.value(attempt, 'attempt', 'must be at least 1');
    }

    final exponent = min(attempt - 1, _maxExponent);
    final uncapped = baseDelay.inMicroseconds * (1 << exponent);
    final capped = min(uncapped, maxDelay.inMicroseconds);

    if (jitterFraction == 0) return Duration(microseconds: capped);

    // Symmetric jitter around the capped delay, then clamped back under the
    // cap so the ceiling is a real ceiling rather than an average.
    final roll = (random ?? Random()).nextDouble();
    final factor = 1 + jitterFraction * (2 * roll - 1);
    final jittered = (capped * factor).round();

    return Duration(microseconds: jittered.clamp(0, maxDelay.inMicroseconds));
  }
}
