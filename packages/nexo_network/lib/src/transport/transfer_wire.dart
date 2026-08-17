import 'package:nexo_domain/nexo_domain.dart';

/// JSON shapes for the transfer protocol.
///
/// Kept in one file so the wire format can be read end to end. The domain model
/// deliberately has no `wire` accessors for these — the protocol is allowed to
/// evolve separately from the entities.
abstract final class TransferWire {
  static const pathPrefix = '/nexo/v1';

  /// Offset the sender is writing from. A header rather than a query parameter
  /// so it cannot be lost by a proxy that rewrites URLs.
  static const offsetHeader = 'Nexo-Offset';

  static const protocolVersion = 1;

  /// What the receiver asks the sender to send per request. Large enough to keep
  /// throughput up, small enough that a dropped connection wastes little.
  static const preferredChunkBytes = 64 * 1024;

  /// Payloads at or below this may be inlined into the offer. Reserved for
  /// clipboard latency; correctness never depends on it.
  static const maxInlineBytes = 32 * 1024;

  static String transferTypeToWire(TransferType type) => switch (type) {
    TransferType.text => 'TEXT',
    TransferType.url => 'URL',
    TransferType.image => 'IMAGE',
    TransferType.screenshot => 'SCREENSHOT',
    TransferType.file => 'FILE',
    TransferType.folder => 'FOLDER',
    TransferType.code => 'CODE',
    TransferType.json => 'JSON',
  };

  static TransferType? transferTypeFromWire(String value) =>
      switch (value.toUpperCase()) {
        'TEXT' => TransferType.text,
        'URL' => TransferType.url,
        'IMAGE' => TransferType.image,
        'SCREENSHOT' => TransferType.screenshot,
        'FILE' => TransferType.file,
        'FOLDER' => TransferType.folder,
        'CODE' => TransferType.code,
        'JSON' => TransferType.json,
        // Unlike an unknown platform, an unknown transfer type cannot be
        // tolerated: we would have nowhere sensible to put the bytes.
        _ => null,
      };

  static Map<String, Object?> encodeOffer(Transfer transfer) => {
    'transferId': transfer.id,
    'type': transferTypeToWire(transfer.type),
    // null, not -1, on the wire: "unknown" is a protocol concept and JSON
    // already has a word for it.
    'size': transfer.sizeBytes < 0 ? null : transfer.sizeBytes,
    'checksum': transfer.checksum == null
        ? null
        : {
            'algorithm': transfer.checksum!.algorithm,
            'value': transfer.checksum!.value,
          },
    'metadata': {
      'fileName': transfer.metadata.fileName,
      'mimeType': transfer.metadata.mimeType,
      'createdAt': transfer.metadata.sourceCreatedAt?.toIso8601String(),
      ...transfer.metadata.extra,
    },
    'inline': null,
  };

  /// Rebuilds the offered transfer from the sender's JSON.
  ///
  /// Returns null when the payload is unusable. Everything trusted here is
  /// descriptive only: identity comes from the TLS certificate, never from the
  /// body, so a lying sender can misname a file but cannot become someone else.
  static Transfer? decodeOffer(
    Map<String, Object?> json, {
    required String senderDeviceId,
    required String receiverDeviceId,
    required DateTime now,
  }) {
    final id = json['transferId'];
    final type = json['type'];
    if (id is! String || id.isEmpty || type is! String) return null;

    final decodedType = transferTypeFromWire(type);
    if (decodedType == null) return null;

    final size = json['size'];
    if (size != null && size is! int) return null;

    Checksum? checksum;
    final rawChecksum = json['checksum'];
    if (rawChecksum is Map<String, Object?>) {
      final algorithm = rawChecksum['algorithm'];
      final value = rawChecksum['value'];
      if (algorithm is! String || value is! String) return null;
      checksum = Checksum(algorithm: algorithm, value: value.toLowerCase());
    }

    final rawMetadata = json['metadata'];
    final metadata = rawMetadata is Map<String, Object?>
        ? TransferMetadata(
            fileName: rawMetadata['fileName'] as String?,
            mimeType: rawMetadata['mimeType'] as String?,
            sourceCreatedAt: switch (rawMetadata['createdAt']) {
              final String iso => DateTime.tryParse(iso),
              _ => null,
            },
          )
        : const TransferMetadata();

    return Transfer(
      id: id,
      senderDeviceId: senderDeviceId,
      receiverDeviceId: receiverDeviceId,
      type: decodedType,
      status: TransferStatus.created,
      transport: TransportType.localP2p,
      sizeBytes: size is int ? size : -1,
      checksum: checksum,
      metadata: metadata,
      createdAt: now,
    );
  }

  static Map<String, Object?> accepted(int resumeOffset) => {
    'accepted': true,
    'resumeOffset': resumeOffset,
    'preferredChunkBytes': preferredChunkBytes,
  };

  static Map<String, Object?> rejected(String reasonCode) => {
    'accepted': false,
    'reason': reasonCode,
  };

  static Map<String, Object?> status(String transferId, int bytesReceived) => {
    'transferId': transferId,
    'status': 'TRANSFERRING',
    'bytesReceived': bytesReceived,
  };

  static Map<String, Object?> offsetConflict(int expectedOffset) => {
    'code': 'transfer.offset_conflict',
    'expectedOffset': expectedOffset,
  };

  static Map<String, Object?> completed(Checksum verified) => {
    'status': 'COMPLETED',
    'verifiedChecksum': verified.value,
  };

  static Map<String, Object?> error(String code, [String? detail]) => {
    'code': code,
    'detail': ?detail,
  };
}
