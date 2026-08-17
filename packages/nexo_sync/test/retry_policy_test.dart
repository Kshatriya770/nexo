import 'dart:math';

import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_sync/nexo_sync.dart';
import 'package:test/test.dart';

/// A [Random] that returns a fixed sequence, so jitter bounds can be asserted
/// exactly rather than probabilistically.
class _FixedRandom implements Random {
  _FixedRandom(this.value);

  final double value;

  @override
  double nextDouble() => value;

  @override
  bool nextBool() => throw UnimplementedError();

  @override
  int nextInt(int max) => throw UnimplementedError();
}

const _retryable = NexoFailure(
  code: FailureCode.peerUnreachable,
  message: 'peer offline',
  isRetryable: true,
);

const _permanent = NexoFailure(
  code: FailureCode.transferChecksumMismatch,
  message: 'checksum mismatch',
);

void main() {
  const policy = RetryPolicy(
    baseDelay: Duration(seconds: 2),
    maxDelay: Duration(minutes: 5),
    maxAttempts: 8,
    jitterFraction: 0.2,
  );

  group('backoff', () {
    // No jitter here: the doubling is the property under test.
    const plain = RetryPolicy(
      baseDelay: Duration(seconds: 2),
      maxDelay: Duration(minutes: 5),
      jitterFraction: 0,
    );

    test('doubles with each attempt', () {
      expect(plain.delayAfter(1), const Duration(seconds: 2));
      expect(plain.delayAfter(2), const Duration(seconds: 4));
      expect(plain.delayAfter(3), const Duration(seconds: 8));
      expect(plain.delayAfter(4), const Duration(seconds: 16));
    });

    test('is capped', () {
      // The cap is the difference between "retry in five minutes" and
      // "retry next Tuesday".
      expect(plain.delayAfter(20), const Duration(minutes: 5));
      expect(plain.delayAfter(1000), const Duration(minutes: 5));
    });

    test('never overflows for an absurd attempt count', () {
      expect(plain.delayAfter(100000), const Duration(minutes: 5));
      expect(plain.delayAfter(100000).isNegative, isFalse);
    });

    test('rejects an attempt number below 1', () {
      expect(() => plain.delayAfter(0), throwsArgumentError);
    });
  });

  group('jitter', () {
    test('spreads delays symmetrically around the backoff', () {
      // Without jitter every item that failed during the same Wi-Fi drop
      // retries at the same instant, and the stampede causes the next failure.
      expect(
        policy.delayAfter(1, random: _FixedRandom(0)),
        const Duration(milliseconds: 1600),
      ); // -20%
      expect(
        policy.delayAfter(1, random: _FixedRandom(0.5)),
        const Duration(seconds: 2),
      ); // centre
      expect(
        policy.delayAfter(1, random: _FixedRandom(0.999)),
        closeTo1(const Duration(milliseconds: 2400)),
      ); // +20%
    });

    test('stays inside the cap even at the top of the jitter range', () {
      final delay = policy.delayAfter(30, random: _FixedRandom(0.999));
      expect(delay, lessThanOrEqualTo(const Duration(minutes: 5)));
    });

    test('is never negative', () {
      final delay = policy.delayAfter(1, random: _FixedRandom(0));
      expect(delay.isNegative, isFalse);
    });
  });

  group('attempt ceiling', () {
    test('stops retrying once attempts are exhausted', () {
      // PRD §27: unbounded retry loops are forbidden.
      expect(policy.shouldRetry(7, _retryable), isTrue);
      expect(policy.shouldRetry(8, _retryable), isFalse);
      expect(policy.shouldRetry(9, _retryable), isFalse);
    });

    test('does not retry a failure that cannot succeed', () {
      // A checksum mismatch fails identically every time; eight attempts only
      // delay telling the user.
      expect(policy.shouldRetry(1, _permanent), isFalse);
    });

    test('rejects a policy that would never attempt anything', () {
      expect(() => RetryPolicy(maxAttempts: 0), throwsA(isA<AssertionError>()));
    });
  });
}

/// Rounding in the jitter maths can land a microsecond either side.
Matcher closeTo1(Duration expected) => predicate<Duration>(
  (actual) => (actual.inMicroseconds - expected.inMicroseconds).abs() <= 1000,
  'within 1ms of $expected',
);
