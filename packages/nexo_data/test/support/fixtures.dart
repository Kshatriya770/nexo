import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_data/nexo_data.dart';
import 'package:nexo_domain/nexo_domain.dart';
import 'package:test/test.dart';

/// A database per test, against real in-memory SQLite.
///
/// PRD §44 asks for repositories to be tested against a database rather than
/// mocks: converters, indexes, `ON CONFLICT` and transaction semantics are
/// exactly where persistence bugs live, and a mock proves none of them.
NexoDatabase newTestDatabase() {
  final db = NexoDatabase(inMemoryExecutor());
  addTearDown(db.close);
  return db;
}

final DateTime t0 = DateTime.utc(2026, 8, 17, 9);

/// Certificates here are placeholder strings, not real PEM.
///
/// Nothing in `nexo_data` parses a certificate — it stores the bytes that
/// `nexo_security` produced and hands them back for the trust bundle. Using
/// real PEM would test nexo_security, not this layer.
PairedDevice device(
  String id, {
  String? name,
  String certificate = 'CERT',
  DevicePlatform platform = DevicePlatform.macos,
  DateTime? pairedAt,
  DateTime? lastSeenAt,
  DateTime? revokedAt,
}) {
  return PairedDevice(
    deviceId: id,
    name: name ?? 'Device $id',
    platform: platform,
    certificatePem: '$certificate-$id',
    pairedAt: pairedAt ?? t0,
    lastSeenAt: lastSeenAt,
    revokedAt: revokedAt,
  );
}

Transfer transfer(
  String id, {
  TransferStatus status = TransferStatus.created,
  TransferType type = TransferType.text,
  int sizeBytes = 1024,
  int bytesTransferred = 0,
  DateTime? createdAt,
  Checksum? checksum,
  TransferMetadata metadata = const TransferMetadata(),
  NexoFailure? failure,
}) {
  return Transfer(
    id: id,
    senderDeviceId: 'sender',
    receiverDeviceId: 'receiver',
    type: type,
    status: status,
    transport: TransportType.localP2p,
    sizeBytes: sizeBytes,
    bytesTransferred: bytesTransferred,
    checksum: checksum,
    metadata: metadata,
    failure: failure,
    createdAt: createdAt ?? t0,
  );
}

ClipboardItem clipboardItem(
  String id, {
  String content = 'payload',
  TransferType contentType = TransferType.text,
  bool isSensitive = false,
  String sourceDeviceId = 'device-a',
  DateTime? createdAt,
  DateTime? expiresAt,
}) {
  return ClipboardItem(
    id: id,
    content: content,
    contentType: contentType,
    isSensitive: isSensitive,
    sourceDeviceId: sourceDeviceId,
    createdAt: createdAt ?? t0,
    expiresAt: expiresAt,
  );
}

/// Unwraps an [Ok], failing the test with the failure's code if it is an [Err].
///
/// Repositories return `Result` rather than throwing, so an unchecked call
/// would otherwise let a failing test pass silently.
T expectOk<T>(Result<T> result) {
  return result.fold(
    (value) => value,
    (failure) =>
        fail('Expected Ok, got Err(${failure.code}): ${failure.message}'),
  );
}

NexoFailure expectErr<T>(Result<T> result) {
  return result.fold(
    (value) => fail('Expected Err, got Ok($value)'),
    (failure) => failure,
  );
}
