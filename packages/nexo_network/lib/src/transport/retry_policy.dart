import 'dart:math';

import 'package:nexo_core/nexo_core.dart';

/// Capped exponential backoff with full jitter.
///
/// The cap and the attempt limit are both required by the PRD (§27): an
/// unbounded retry loop turns one unreachable peer into a battery drain and a
/// network flood, and it hides the failure from the user instead of surfacing
/// it.
///
/// Full jitter — a delay chosen uniformly below the ceiling rather than the
/// ceiling itself — matters more than it looks. Without it, every device that
/// lost the same access point retries at the same instant, repeatedly.
final class RetryPolicy {
  const RetryPolicy({
    this.baseDelay = const Duration(seconds: 1),
    this.factor = 2,
    this.maxAttempts = 5,
    this.maxDelay = const Duration(seconds: 30),
    this.random,
  });

  final Duration baseDelay;
  final int factor;

  /// Total attempts, not retries after the first. Five, per the transfer
  /// protocol.
  final int maxAttempts;

  final Duration maxDelay;
  final Random? random;

  /// The longest this attempt may wait.
  Duration ceilingForAttempt(int attempt) {
    var millis = baseDelay.inMilliseconds;
    for (var i = 0; i < attempt; i++) {
      millis *= factor;
      if (millis >= maxDelay.inMilliseconds) return maxDelay;
    }
    return Duration(milliseconds: min(millis, maxDelay.inMilliseconds));
  }

  /// A jittered delay in `[0, ceiling]`.
  Duration delayForAttempt(int attempt) {
    final ceiling = ceilingForAttempt(attempt).inMilliseconds;
    final rng = random ?? _shared;
    return Duration(milliseconds: rng.nextInt(ceiling + 1));
  }

  /// Whether [attempt] (zero-based, already made) may be followed by another.
  bool shouldRetry({required int attempt, required NexoFailure failure}) {
    if (attempt >= maxAttempts - 1) return false;
    if (!failure.isRetryable) return false;

    // Some failures are marked retryable by the layer that produced them but
    // must never be retried automatically here: a rejection is the user's
    // decision, a cancellation is the user's decision, and a checksum mismatch
    // gets exactly one deliberate re-transfer rather than a loop.
    return switch (failure.code) {
      FailureCode.transferChecksumMismatch ||
      FailureCode.transferCancelled ||
      FailureCode.transferRejected ||
      FailureCode.transferTooLarge ||
      FailureCode.transferUnsupportedType ||
      FailureCode.peerNotPaired ||
      FailureCode.peerRevoked => false,
      _ => true,
    };
  }

  static final Random _shared = Random();
}
