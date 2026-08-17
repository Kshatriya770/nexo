import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_domain/nexo_domain.dart';
import 'package:test/test.dart';

final _now = DateTime.utc(2026, 8, 17, 12);

Transfer _transfer({
  TransferStatus status = TransferStatus.created,
  int sizeBytes = 1000,
  int bytesTransferred = 0,
}) {
  return Transfer(
    id: '01J9XTESTTESTTESTTESTTESTT',
    senderDeviceId: 'MAC',
    receiverDeviceId: 'ANDROID',
    type: TransferType.text,
    status: status,
    transport: TransportType.localP2p,
    sizeBytes: sizeBytes,
    bytesTransferred: bytesTransferred,
    createdAt: _now,
  );
}

Transfer _apply(Transfer t, TransferEvent e) {
  final result = applyTransition(t, e, now: _now);
  expect(result.isOk, isTrue,
      reason: 'expected ${e.runtimeType} to be legal in ${t.status.name}, '
          'got ${result.failureOrNull?.message}');
  return result.valueOrNull!;
}

void _expectIllegal(Transfer t, TransferEvent e) {
  final result = applyTransition(t, e, now: _now);
  expect(result.isOk, isFalse,
      reason: '${e.runtimeType} should be illegal in ${t.status.name}');
  expect(result.failureOrNull!.code, FailureCode.transferIllegalTransition);
}

void main() {
  group('happy path', () {
    test('walks created -> completed through every intermediate state', () {
      var t = _transfer();
      expect(t.status, TransferStatus.created);

      t = _apply(t, const TransferQueued());
      expect(t.status, TransferStatus.queued);

      t = _apply(t, const PeerLookupStarted());
      expect(t.status, TransferStatus.discovering);

      t = _apply(t, const PeerFound());
      expect(t.status, TransferStatus.connecting);

      t = _apply(t, const OfferAccepted());
      expect(t.status, TransferStatus.transferring);

      t = _apply(t, const BytesTransferred(500));
      expect(t.bytesTransferred, 500);
      expect(t.progress, 0.5);

      t = _apply(t, const VerificationStarted());
      expect(t.status, TransferStatus.verifying);

      t = _apply(t, const VerificationSucceeded());
      expect(t.status, TransferStatus.completed);
      expect(t.completedAt, _now);
      expect(t.isTerminal, isTrue);
    });

    test('records startedAt once and does not move it on later events', () {
      var t = _transfer();
      t = _apply(t, const TransferQueued());
      t = _apply(t, const PeerLookupStarted());
      final started = t.startedAt;
      expect(started, isNotNull);

      t = _apply(t, const PeerFound());
      t = _apply(t, const OfferAccepted());
      expect(t.startedAt, started);
    });
  });

  group('resume', () {
    test('a lost connection pauses without losing progress', () {
      var t = _transfer(status: TransferStatus.transferring, bytesTransferred: 800);
      t = _apply(t, const ConnectionLost());

      expect(t.status, TransferStatus.paused);
      expect(t.bytesTransferred, 800, reason: 'progress must survive the drop');
      expect(t.isResumable, isTrue);
    });

    test('resuming re-queues and clears the previous failure', () {
      var t = _transfer(status: TransferStatus.paused, bytesTransferred: 800)
          .copyWith(
        failure: const NexoFailure(
          code: FailureCode.peerUnreachable,
          message: 'earlier attempt failed',
        ),
      );

      t = _apply(t, const ResumeRequested());
      expect(t.status, TransferStatus.queued);
      expect(t.failure, isNull, reason: 'a stale failure must not linger');
      expect(t.bytesTransferred, 800);
    });

    test("adopts the receiver's offset even when it is behind our own count", () {
      // The receiver is authoritative: it knows what actually reached disk. If
      // we kept our own higher count we would skip bytes and corrupt the file.
      var t = _transfer(status: TransferStatus.connecting, bytesTransferred: 900);
      t = _apply(t, const OfferAccepted(resumeFromByte: 750));

      expect(t.bytesTransferred, 750);
    });

    test('progress never moves backwards on a late report', () {
      var t = _transfer(status: TransferStatus.transferring, bytesTransferred: 800);
      t = _apply(t, const BytesTransferred(500)); // stale report from an old attempt

      expect(t.bytesTransferred, 800);
    });
  });

  group('illegal transitions are rejected, not ignored', () {
    test('cannot transfer before connecting', () {
      _expectIllegal(_transfer(status: TransferStatus.queued), const OfferAccepted());
    });

    test('cannot verify before transferring', () {
      _expectIllegal(
          _transfer(status: TransferStatus.connecting), const VerificationStarted());
    });

    test('cannot complete without verifying', () {
      _expectIllegal(_transfer(status: TransferStatus.transferring),
          const VerificationSucceeded());
    });

    test('cannot resume something that is not paused', () {
      _expectIllegal(
          _transfer(status: TransferStatus.transferring), const ResumeRequested());
    });

    test('cannot report bytes while not transferring', () {
      _expectIllegal(
          _transfer(status: TransferStatus.paused), const BytesTransferred(10));
    });

    test('a completed transfer accepts no further events', () {
      final done = _transfer(status: TransferStatus.completed);
      _expectIllegal(done, const TransferQueued());
      _expectIllegal(done, const ConnectionLost());
      _expectIllegal(
        done,
        const TransferFailed(
          NexoFailure(code: FailureCode.unknown, message: 'late failure'),
        ),
      );
    });

    test('the failure carries enough context to debug it', () {
      final result = applyTransition(
          _transfer(status: TransferStatus.queued), const OfferAccepted(),
          now: _now);
      final f = result.failureOrNull!;

      expect(f.context['status'], 'queued');
      expect(f.context['event'], 'OfferAccepted');
      expect(f.context['transferId'], isNotNull);
    });
  });

  group('cancellation', () {
    test('is permitted from every non-terminal state', () {
      for (final status in TransferStatus.values.where((s) => !s.isTerminal)) {
        final t = _apply(_transfer(status: status), const TransferCancelled());
        expect(t.status, TransferStatus.cancelled,
            reason: 'cancel should work from ${status.name}');
      }
    });

    test('is refused once the transfer already finished', () {
      _expectIllegal(
          _transfer(status: TransferStatus.completed), const TransferCancelled());
    });
  });

  group('failure', () {
    test('checksum mismatch fails from verifying (PRD §20)', () {
      var t = _transfer(status: TransferStatus.verifying);
      t = _apply(
        t,
        const TransferFailed(
          NexoFailure(
            code: FailureCode.transferChecksumMismatch,
            message: 'checksum did not match',
          ),
        ),
      );

      expect(t.status, TransferStatus.failed);
      expect(t.failure!.code, FailureCode.transferChecksumMismatch);
    });

    test('a peer that cannot be found fails from discovering', () {
      var t = _transfer(status: TransferStatus.discovering);
      t = _apply(
        t,
        const TransferFailed(
          NexoFailure(
            code: FailureCode.peerUnreachable,
            message: 'no route to peer',
            isRetryable: true,
          ),
        ),
      );

      expect(t.status, TransferStatus.failed);
      expect(t.failure!.isRetryable, isTrue);
    });
  });

  group('progress reporting', () {
    test('is null when the payload size is unknown', () {
      expect(_transfer(sizeBytes: -1).progress, isNull);
    });

    test('is clamped rather than exceeding 1.0', () {
      expect(_transfer(sizeBytes: 100, bytesTransferred: 150).progress, 1.0);
    });

    test('completion snaps the byte count to the full size', () {
      var t = _transfer(status: TransferStatus.verifying, bytesTransferred: 999);
      t = _apply(t, const VerificationSucceeded());
      expect(t.bytesTransferred, 1000);
    });
  });
}
