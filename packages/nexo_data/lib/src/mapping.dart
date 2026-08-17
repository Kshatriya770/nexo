import 'package:drift/drift.dart';
import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_domain/nexo_domain.dart';

import 'database.dart';

/// Translation between drift rows and domain entities.
///
/// Kept in one file on purpose: a row and its entity drifting apart is the
/// classic persistence bug, and it is much easier to spot when both directions
/// sit side by side.
///
/// Timestamps are normalised to UTC on the way out. Drift returns what it
/// stored, and every writer here stores UTC; forcing it again makes a
/// mis-stored local time fail loudly in tests rather than quietly in a user's
/// history.
extension PairedDeviceRowMapping on PairedDeviceRow {
  PairedDevice toDomain() => PairedDevice(
    deviceId: deviceId,
    name: name,
    platform: platform,
    certificatePem: certificatePem,
    pairedAt: pairedAt.toUtc(),
    lastSeenAt: lastSeenAt?.toUtc(),
    revokedAt: revokedAt?.toUtc(),
  );
}

extension PairedDeviceMapping on PairedDevice {
  PairedDevicesCompanion toCompanion() => PairedDevicesCompanion(
    deviceId: Value(deviceId),
    name: Value(name),
    platform: Value(platform),
    certificatePem: Value(certificatePem),
    pairedAt: Value(pairedAt.toUtc()),
    lastSeenAt: Value(lastSeenAt?.toUtc()),
    revokedAt: Value(revokedAt?.toUtc()),
  );
}

extension TransferRowMapping on TransferRow {
  Transfer toDomain() => Transfer(
    id: id,
    senderDeviceId: senderDeviceId,
    receiverDeviceId: receiverDeviceId,
    type: type,
    status: status,
    transport: transport,
    sizeBytes: sizeBytes,
    bytesTransferred: bytesTransferred,
    checksum: _checksum(),
    metadata: metadata,
    failure: _failure(),
    createdAt: createdAt.toUtc(),
    startedAt: startedAt?.toUtc(),
    completedAt: completedAt?.toUtc(),
  );

  Checksum? _checksum() {
    final algorithm = checksumAlgorithm;
    final value = checksumValue;
    // Both columns or neither. A half-written checksum would be worse than
    // none, because verification would compare against a null algorithm.
    if (algorithm == null || value == null) return null;
    return Checksum(algorithm: algorithm, value: value);
  }

  NexoFailure? _failure() {
    final code = failureCode;
    if (code == null) return null;
    return NexoFailure(
      code: code,
      message: failureMessage ?? 'Persisted failure with no message',
      isRetryable: failureIsRetryable ?? false,
      context: {'transferId': id},
    );
  }
}

extension TransferMapping on Transfer {
  TransfersCompanion toCompanion() => TransfersCompanion(
    id: Value(id),
    senderDeviceId: Value(senderDeviceId),
    receiverDeviceId: Value(receiverDeviceId),
    type: Value(type),
    status: Value(status),
    transport: Value(transport),
    sizeBytes: Value(sizeBytes),
    bytesTransferred: Value(bytesTransferred),
    checksumAlgorithm: Value(checksum?.algorithm),
    checksumValue: Value(checksum?.value),
    metadata: Value(metadata),
    failureCode: Value(failure?.code),
    failureMessage: Value(failure?.message),
    failureIsRetryable: Value(failure?.isRetryable),
    createdAt: Value(createdAt.toUtc()),
    startedAt: Value(startedAt?.toUtc()),
    completedAt: Value(completedAt?.toUtc()),
  );
}

extension ClipboardItemRowMapping on ClipboardItemRow {
  ClipboardItem toDomain() => ClipboardItem(
    id: id,
    content: content,
    contentType: contentType,
    sourceDeviceId: sourceDeviceId,
    createdAt: createdAt.toUtc(),
    isSensitive: isSensitive,
    expiresAt: expiresAt?.toUtc(),
  );
}

extension ClipboardItemMapping on ClipboardItem {
  ClipboardItemsCompanion toCompanion() => ClipboardItemsCompanion(
    id: Value(id),
    content: Value(content),
    contentType: Value(contentType),
    isSensitive: Value(isSensitive),
    sourceDeviceId: Value(sourceDeviceId),
    createdAt: Value(createdAt.toUtc()),
    expiresAt: Value(expiresAt?.toUtc()),
  );
}

extension SyncQueueRowMapping on SyncQueueRow {
  SyncQueueItem toDomain() => SyncQueueItem(
    id: id,
    operationType: operationType,
    entityType: entityType,
    entityId: entityId,
    priority: priority,
    retryCount: retryCount,
    nextRetryAt: nextRetryAt.toUtc(),
    status: status,
    createdAt: createdAt.toUtc(),
    lastFailureCode: lastFailureCode,
  );
}

extension SyncQueueItemMapping on SyncQueueItem {
  SyncQueueEntriesCompanion toCompanion() => SyncQueueEntriesCompanion(
    id: Value(id),
    operationType: Value(operationType),
    entityType: Value(entityType),
    entityId: Value(entityId),
    priority: Value(priority),
    retryCount: Value(retryCount),
    nextRetryAt: Value(nextRetryAt.toUtc()),
    status: Value(status),
    createdAt: Value(createdAt.toUtc()),
    lastFailureCode: Value(lastFailureCode),
  );
}
