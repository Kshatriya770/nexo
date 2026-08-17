import 'dart:async';
import 'dart:io';

import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_domain/nexo_domain.dart';

import 'cancellation_token.dart';

/// Progress for a transfer in flight.
final class TransferProgress {
  const TransferProgress({
    required this.transferId,
    required this.bytesTransferred,
    required this.totalBytes,
    required this.bytesPerSecond,
  });

  final String transferId;
  final int bytesTransferred;

  /// -1 when the source has no known length — see the transfer protocol's note
  /// on Android cloud providers. The UI must show indeterminate progress rather
  /// than inventing a percentage.
  final int totalBytes;

  final int bytesPerSecond;

  double? get fraction {
    if (totalBytes <= 0) return null;
    return (bytesTransferred / totalBytes).clamp(0.0, 1.0);
  }

  @override
  String toString() =>
      'TransferProgress($transferId, $bytesTransferred/$totalBytes, '
      '$bytesPerSecond B/s)';
}

/// An inbound transfer awaiting the application's decision.
///
/// The transport does not decide whether to accept: that is a product question
/// (is the app in do-not-disturb, is there disk space, did the user say no) and
/// it belongs above the socket layer.
abstract interface class IncomingTransferRequest {
  Transfer get offer;

  /// The authenticated sender. Established by the TLS certificate, never by
  /// anything the peer merely claimed in the request body.
  PairedDevice get from;

  /// Accepts the transfer and says where the bytes should end up.
  ///
  /// [openSink] is **not** called now. Inbound bytes are staged first and the
  /// sink is opened only once the checksum verifies, which is what guarantees
  /// that a corrupted transfer never produces a destination file.
  ///
  /// [resumeFrom] lets the receiver claim fewer bytes than are staged — for
  /// instance after discarding a partial file. It can only ever shrink what the
  /// receiver holds: claiming more than is staged would make the sender skip
  /// bytes that were never received.
  Future<void> accept(IOSink Function() openSink, {int resumeFrom = 0});

  /// Declines, with a machine-readable reason from the transfer protocol
  /// (`REJECTED_BY_USER`, `INSUFFICIENT_SPACE`, `UNSUPPORTED_TYPE`,
  /// `TOO_LARGE`).
  Future<void> reject(String reasonCode);

  /// Completes when the bytes have been verified and delivered, or completes
  /// with an error if the transfer failed after acceptance.
  Future<void> get completed;
}

/// A way to move a transfer between two devices.
///
/// Implementations are selected by [type], so a cloud relay can be added later
/// without the domain layer learning anything about it (PRD §22).
abstract interface class TransferTransport {
  TransportType get type;

  bool canHandle(Transfer transfer, PairedDevice peer);

  /// Starts the listener. Must re-bind when `PeerTrustProvider.changes` fires,
  /// because TLS trust anchors are fixed when a `SecurityContext` is built.
  Future<Result<void>> start();

  Future<void> stop();

  /// Pushes a payload to a peer.
  ///
  /// `openPayload(offset)` is called by the transport to obtain a byte stream
  /// starting at [offset], which is what makes resume possible without the
  /// transport knowing whether the source is a file, clipboard text or a socket.
  ///
  /// Implementations MUST stream and MUST NOT buffer the payload (PRD §19).
  Future<Result<void>> send({
    required Transfer transfer,
    required PairedDevice peer,
    required Stream<List<int>> Function(int offset) openPayload,
    required void Function(TransferProgress) onProgress,
    CancellationToken? cancel,
  });

  /// Inbound transfers awaiting a decision.
  Stream<IncomingTransferRequest> get incoming;
}
