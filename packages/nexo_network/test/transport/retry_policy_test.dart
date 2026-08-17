import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_network/nexo_network.dart';
import 'package:test/test.dart';

void main() {
  const policy = RetryPolicy();

  group('delayForAttempt', () {
    test('grows exponentially from the base delay', () {
      expect(policy.ceilingForAttempt(0), const Duration(seconds: 1));
      expect(policy.ceilingForAttempt(1), const Duration(seconds: 2));
      expect(policy.ceilingForAttempt(2), const Duration(seconds: 4));
      expect(policy.ceilingForAttempt(3), const Duration(seconds: 8));
    });

    test('is capped, so a long-running retry never sleeps for hours', () {
      expect(policy.ceilingForAttempt(50), policy.maxDelay);
    });

    test('applies full jitter, staying within the ceiling', () {
      for (var attempt = 0; attempt < 5; attempt++) {
        for (var i = 0; i < 50; i++) {
          final delay = policy.delayForAttempt(attempt);
          expect(delay, greaterThanOrEqualTo(Duration.zero));
          expect(delay, lessThanOrEqualTo(policy.ceilingForAttempt(attempt)));
        }
      }
    });

    test('does not return the same delay every time', () {
      final delays = {
        for (var i = 0; i < 25; i++) policy.delayForAttempt(3).inMilliseconds,
      };

      expect(
        delays.length,
        greaterThan(1),
        reason: 'without jitter every retrying device reconnects in lockstep',
      );
    });
  });

  group('shouldRetry', () {
    const retryable = NexoFailure(
      code: FailureCode.peerUnreachable,
      message: 'unreachable',
      isRetryable: true,
    );
    const permanent = NexoFailure(
      code: FailureCode.transferRejected,
      message: 'the user said no',
    );

    test('retries a retryable failure while attempts remain', () {
      expect(policy.shouldRetry(attempt: 0, failure: retryable), isTrue);
      expect(policy.shouldRetry(attempt: 3, failure: retryable), isTrue);
    });

    test('stops at the attempt limit — unbounded retry is forbidden', () {
      expect(policy.shouldRetry(attempt: 4, failure: retryable), isFalse);
      expect(policy.shouldRetry(attempt: 99, failure: retryable), isFalse);
    });

    test('never retries a failure the peer will keep refusing', () {
      expect(policy.shouldRetry(attempt: 0, failure: permanent), isFalse);
    });

    test('never retries a checksum mismatch in a loop', () {
      expect(
        policy.shouldRetry(
          attempt: 0,
          failure: const NexoFailure(
            code: FailureCode.transferChecksumMismatch,
            message: 'mismatch',
            // Even when something upstream marks it retryable: one full
            // re-transfer is handled explicitly, a loop never is.
            isRetryable: true,
          ),
        ),
        isFalse,
      );
    });

    test('never retries a cancellation', () {
      expect(
        policy.shouldRetry(
          attempt: 0,
          failure: const NexoFailure(
            code: FailureCode.transferCancelled,
            message: 'cancelled',
            isRetryable: true,
          ),
        ),
        isFalse,
      );
    });
  });

  test('the default attempt limit matches the transfer protocol', () {
    expect(policy.maxAttempts, 5);
    expect(policy.baseDelay, const Duration(seconds: 1));
  });
}
