import 'package:nexo_core/nexo_core.dart';

import 'enums.dart';
import 'transfer.dart';

/// Events that can move a transfer between states.
sealed class TransferEvent {
  const TransferEvent();
}

/// The transfer has been accepted into the queue and will be attempted.
final class TransferQueued extends TransferEvent {
  const TransferQueued();
}

/// Looking for the peer on the network.
final class PeerLookupStarted extends TransferEvent {
  const PeerLookupStarted();
}

/// The peer's address is known; a connection is being established.
final class PeerFound extends TransferEvent {
  const PeerFound();
}

/// The peer accepted the offer and bytes may now flow.
final class OfferAccepted extends TransferEvent {
  const OfferAccepted({this.resumeFromByte = 0});

  /// Where the receiver says it already is. Drives resume.
  final int resumeFromByte;
}

/// Progress report. Does not change state, but updates the durable byte count.
final class BytesTransferred extends TransferEvent {
  const BytesTransferred(this.totalBytes);
  final int totalBytes;
}

/// All bytes sent; the receiver is verifying the checksum.
final class VerificationStarted extends TransferEvent {
  const VerificationStarted();
}

/// The receiver confirmed the checksum matched.
final class VerificationSucceeded extends TransferEvent {
  const VerificationSucceeded();
}

/// The connection dropped mid-transfer. Recoverable — the transfer keeps its
/// byte count so it can resume rather than restart.
final class ConnectionLost extends TransferEvent {
  const ConnectionLost();
}

/// Resume a paused transfer.
final class ResumeRequested extends TransferEvent {
  const ResumeRequested();
}

/// Terminal failure.
final class TransferFailed extends TransferEvent {
  const TransferFailed(this.failure);
  final NexoFailure failure;
}

/// The user cancelled.
final class TransferCancelled extends TransferEvent {
  const TransferCancelled();
}

/// Applies [event] to [transfer], returning the new transfer or a failure if the
/// transition is illegal.
///
/// This is a pure function on purpose. The transfer lifecycle is the part of
/// Nexo most likely to be got subtly wrong, and it is owned by three different
/// agents at once (transport reports events, the data layer persists results,
/// the UI renders them). Keeping the rules in one testable function is what
/// stops those three from each inventing their own slightly different version.
///
/// Illegal transitions return [FailureCode.transferIllegalTransition] rather
/// than being ignored: silently dropping them would hide real bugs (PRD §27).
///
/// The legal transitions are those in PRD §17, plus three the PRD does not list
/// explicitly but which the rest of the specification requires:
///   * `discovering -> failed`, when the peer cannot be found at all.
///   * `verifying  -> failed`, required by PRD §20's checksum mismatch branch.
///   * cancellation from any non-terminal state, required by the [Cancel] action
///     PRD §42 offers during a large transfer.
Result<Transfer> applyTransition(
  Transfer transfer,
  TransferEvent event, {
  required DateTime now,
}) {
  if (transfer.isTerminal && event is! TransferCancelled) {
    return Err(_illegal(transfer, event, 'transfer is already terminal'));
  }

  return switch (event) {
    TransferQueued() => _require(
      transfer,
      event,
      transfer.status == TransferStatus.created ||
          transfer.status == TransferStatus.paused,
      () =>
          transfer.copyWith(status: TransferStatus.queued, clearFailure: true),
    ),

    PeerLookupStarted() => _require(
      transfer,
      event,
      transfer.status == TransferStatus.queued,
      () => transfer.copyWith(
        status: TransferStatus.discovering,
        startedAt: transfer.startedAt ?? now,
      ),
    ),

    PeerFound() => _require(
      transfer,
      event,
      transfer.status == TransferStatus.discovering,
      () => transfer.copyWith(status: TransferStatus.connecting),
    ),

    OfferAccepted(:final resumeFromByte) => _require(
      transfer,
      event,
      transfer.status == TransferStatus.connecting,
      () => transfer.copyWith(
        status: TransferStatus.transferring,
        // Adopt the receiver's offset. It is authoritative: it knows what it
        // actually has on disk, and trusting our own count would corrupt the
        // file after a crash.
        bytesTransferred: resumeFromByte,
        startedAt: transfer.startedAt ?? now,
      ),
    ),

    BytesTransferred(:final totalBytes) => _require(
      transfer,
      event,
      transfer.status == TransferStatus.transferring,
      () => transfer.copyWith(
        // Progress must never go backwards: a late-arriving report from a
        // previous attempt would otherwise rewind resume state.
        bytesTransferred: totalBytes > transfer.bytesTransferred
            ? totalBytes
            : transfer.bytesTransferred,
      ),
    ),

    VerificationStarted() => _require(
      transfer,
      event,
      transfer.status == TransferStatus.transferring,
      () => transfer.copyWith(status: TransferStatus.verifying),
    ),

    VerificationSucceeded() => _require(
      transfer,
      event,
      transfer.status == TransferStatus.verifying,
      () => transfer.copyWith(
        status: TransferStatus.completed,
        completedAt: now,
        bytesTransferred: transfer.sizeBytes >= 0
            ? transfer.sizeBytes
            : transfer.bytesTransferred,
      ),
    ),

    ConnectionLost() => _require(
      transfer,
      event,
      transfer.status == TransferStatus.transferring ||
          transfer.status == TransferStatus.connecting ||
          transfer.status == TransferStatus.verifying,
      () => transfer.copyWith(status: TransferStatus.paused),
    ),

    ResumeRequested() => _require(
      transfer,
      event,
      transfer.status == TransferStatus.paused,
      () =>
          transfer.copyWith(status: TransferStatus.queued, clearFailure: true),
    ),

    TransferFailed(:final failure) => _require(
      transfer,
      event,
      !transfer.isTerminal,
      () => transfer.copyWith(
        status: TransferStatus.failed,
        failure: failure,
        completedAt: now,
      ),
    ),

    TransferCancelled() => _require(
      transfer,
      event,
      !transfer.isTerminal,
      () =>
          transfer.copyWith(status: TransferStatus.cancelled, completedAt: now),
    ),
  };
}

Result<Transfer> _require(
  Transfer transfer,
  TransferEvent event,
  bool condition,
  Transfer Function() build,
) {
  if (!condition) return Err(_illegal(transfer, event, 'not permitted here'));
  return Ok(build());
}

NexoFailure _illegal(Transfer transfer, TransferEvent event, String why) {
  return NexoFailure(
    code: FailureCode.transferIllegalTransition,
    message:
        'Cannot apply ${event.runtimeType} while transfer is ${transfer.status.name}: $why',
    context: {
      'transferId': transfer.id,
      'status': transfer.status.name,
      'event': event.runtimeType.toString(),
    },
  );
}
