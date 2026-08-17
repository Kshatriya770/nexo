import 'package:nexo_core/nexo_core.dart';

import 'enums.dart';

final class Checksum {
  const Checksum({required this.algorithm, required this.value});

  /// Currently always 'SHA-256'. Named rather than assumed so the wire format
  /// can carry a different algorithm later without a breaking change.
  final String algorithm;

  /// Lowercase hex.
  final String value;

  static const sha256Algorithm = 'SHA-256';

  factory Checksum.sha256(String hex) =>
      Checksum(algorithm: sha256Algorithm, value: hex.toLowerCase());

  bool matches(Checksum other) =>
      algorithm == other.algorithm &&
      value.toLowerCase() == other.value.toLowerCase();

  @override
  bool operator ==(Object other) =>
      other is Checksum && other.algorithm == algorithm && other.value == value;

  @override
  int get hashCode => Object.hash(algorithm, value);

  @override
  String toString() => '$algorithm:${redact(value, keep: 8)}';
}

final class TransferMetadata {
  const TransferMetadata({
    this.fileName,
    this.mimeType,
    this.sourceCreatedAt,
    this.extra = const {},
  });

  final String? fileName;
  final String? mimeType;
  final DateTime? sourceCreatedAt;
  final Map<String, String> extra;

  @override
  String toString() => 'TransferMetadata($fileName, $mimeType)';
}

/// A single transfer between two devices.
///
/// Immutable. State changes go through the transfer state machine, which is the
/// only thing permitted to produce a new [Transfer] with a different status.
final class Transfer {
  const Transfer({
    required this.id,
    required this.senderDeviceId,
    required this.receiverDeviceId,
    required this.type,
    required this.status,
    required this.transport,
    required this.sizeBytes,
    required this.createdAt,
    this.bytesTransferred = 0,
    this.checksum,
    this.metadata = const TransferMetadata(),
    this.failure,
    this.startedAt,
    this.completedAt,
  });

  /// ULID chosen by the sender. Idempotency key for the whole transfer: re-offering
  /// the same id must never create a duplicate (see transfer-protocol.md).
  final String id;

  final String senderDeviceId;
  final String receiverDeviceId;
  final TransferType type;
  final TransferStatus status;
  final TransportType transport;

  /// Total payload size. -1 means unknown (streaming source with no known length).
  final int sizeBytes;

  /// Durably-recorded progress. Never optimistic: this is what resume relies on,
  /// so it may lag reality but must never exceed it.
  final int bytesTransferred;

  final Checksum? checksum;
  final TransferMetadata metadata;

  /// Populated only in [TransferStatus.failed].
  final NexoFailure? failure;

  final DateTime createdAt;
  final DateTime? startedAt;
  final DateTime? completedAt;

  bool get isTerminal => status.isTerminal;

  /// Fraction complete in 0..1, or null when the size is unknown.
  double? get progress {
    if (sizeBytes <= 0) return null;
    return (bytesTransferred / sizeBytes).clamp(0.0, 1.0);
  }

  /// Whether this transfer can be resumed rather than restarted.
  bool get isResumable =>
      status == TransferStatus.paused && bytesTransferred > 0;

  Transfer copyWith({
    TransferStatus? status,
    int? bytesTransferred,
    Checksum? checksum,
    TransferMetadata? metadata,
    NexoFailure? failure,
    DateTime? startedAt,
    DateTime? completedAt,
    TransportType? transport,
    bool clearFailure = false,
  }) {
    return Transfer(
      id: id,
      senderDeviceId: senderDeviceId,
      receiverDeviceId: receiverDeviceId,
      type: type,
      status: status ?? this.status,
      transport: transport ?? this.transport,
      sizeBytes: sizeBytes,
      bytesTransferred: bytesTransferred ?? this.bytesTransferred,
      checksum: checksum ?? this.checksum,
      metadata: metadata ?? this.metadata,
      failure: clearFailure ? null : (failure ?? this.failure),
      createdAt: createdAt,
      startedAt: startedAt ?? this.startedAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  @override
  bool operator ==(Object other) => other is Transfer && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'Transfer($id, ${type.name}, ${status.name}, $bytesTransferred/$sizeBytes)';
}
