import 'package:drift/drift.dart';
import 'package:nexo_domain/nexo_domain.dart';

import 'converters.dart';

/// Devices this user has paired with (PRD §14, §16).
///
/// No foreign keys point at this table. Device ids appear in `transfers` and
/// `clipboard_items` for *this* device too, which is not a row here, and
/// history must survive unpairing — a foreign key would either reject those
/// rows or cascade a user's history away.
@DataClassName('PairedDeviceRow')
@TableIndex(name: 'idx_paired_devices_revoked_at', columns: {#revokedAt})
class PairedDevices extends Table {
  /// base32(SHA-256(certificate DER)). Derived from [certificatePem] and never
  /// stored independently of it.
  TextColumn get deviceId => text()();

  /// Learned over the authenticated pairing channel, never from an
  /// unauthenticated LAN announcement.
  TextColumn get name => text()();

  TextColumn get platform => text().map(const DevicePlatformConverter())();

  /// The peer's self-signed certificate, and the whole reason this table
  /// exists: the TLS trust bundle is built from these bytes. A row without it
  /// cannot be authenticated at all, so it is NOT NULL and has no default.
  TextColumn get certificatePem => text()();

  DateTimeColumn get pairedAt => dateTime()();
  DateTimeColumn get lastSeenAt => dateTime().nullable()();

  /// Non-null means revoked. Kept as a tombstone rather than deleting the row
  /// so a revoked certificate can never be silently re-trusted by a stale
  /// pairing attempt, and so history retains the device's name.
  DateTimeColumn get revokedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {deviceId};
}

/// Transfer records and history (PRD §14, §17).
@DataClassName('TransferRow')
@TableIndex(name: 'idx_transfers_status', columns: {#status})
@TableIndex(name: 'idx_transfers_created_at', columns: {#createdAt})
class Transfers extends Table {
  /// ULID chosen by the sender. Also the idempotency key for the whole
  /// transfer: re-offering the same id must never create a duplicate.
  TextColumn get id => text()();

  TextColumn get senderDeviceId => text()();
  TextColumn get receiverDeviceId => text()();

  TextColumn get type => textEnum<TransferType>()();
  TextColumn get status => textEnum<TransferStatus>()();
  TextColumn get transport => textEnum<TransportType>()();

  /// -1 when the payload length is unknown (a streaming source).
  IntColumn get sizeBytes => integer()();

  /// Durable progress, and the value resume depends on. Written by a targeted
  /// single-column UPDATE — see `TransferDao.recordProgress`.
  IntColumn get bytesTransferred => integer().withDefault(const Constant(0))();

  TextColumn get checksumAlgorithm => text().nullable()();
  TextColumn get checksumValue => text().nullable()();

  /// Descriptive only, never queried on, and open-ended — so it is one JSON
  /// column rather than a migration per metadata key.
  TextColumn get metadata => text().map(const TransferMetadataConverter())();

  /// The three columns below reconstitute a [NexoFailure]. The code alone is
  /// not enough: the UI maps the code to a sentence, but a bug report needs the
  /// developer-facing message, and the retry decision needs `isRetryable`.
  TextColumn get failureCode => text().nullable()();
  TextColumn get failureMessage => text().nullable()();
  BoolColumn get failureIsRetryable => boolean().nullable()();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get startedAt => dateTime().nullable()();
  DateTimeColumn get completedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Local clipboard history (PRD §28–§31).
@DataClassName('ClipboardItemRow')
@TableIndex(name: 'idx_clipboard_items_expires_at', columns: {#expiresAt})
@TableIndex(name: 'idx_clipboard_items_created_at', columns: {#createdAt})
class ClipboardItems extends Table {
  TextColumn get id => text()();

  /// Clipboard plaintext. Never logged (PRD §43).
  TextColumn get content => text()();

  TextColumn get contentType => textEnum<TransferType>()();

  BoolColumn get isSensitive => boolean().withDefault(const Constant(false))();

  /// Which device produced this. The loop-breaker for PRD §29.
  TextColumn get sourceDeviceId => text()();

  DateTimeColumn get createdAt => dateTime()();

  /// Absolute expiry, stamped at write time from the retention setting.
  /// NULL means "forever" (PRD §31).
  DateTimeColumn get expiresAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// The persistent offline queue (PRD §26).
///
/// Row classes throughout this file are suffixed `Row` via [DataClassName]:
/// drift would otherwise generate `PairedDevice`, `Transfer` and
/// `ClipboardItem`, colliding with the domain entities of those exact names.
/// The SQL table keeps the PRD's `sync_queue` spelling.
@DataClassName('SyncQueueRow')
@TableIndex(name: 'idx_sync_queue_due', columns: {#status, #nextRetryAt})
@TableIndex(
  name: 'idx_sync_queue_dedupe',
  columns: {#operationType, #entityType, #entityId, #status},
)
class SyncQueueEntries extends Table {
  @override
  String get tableName => 'sync_queue';

  TextColumn get id => text()();

  TextColumn get operationType =>
      text().map(const SyncOperationTypeConverter())();

  TextColumn get entityType => text()();
  TextColumn get entityId => text()();

  /// Higher runs first.
  IntColumn get priority => integer().withDefault(const Constant(0))();

  IntColumn get retryCount => integer().withDefault(const Constant(0))();

  /// When this item next becomes eligible. Only ever moves forward, and only
  /// by a capped amount (PRD §27).
  DateTimeColumn get nextRetryAt => dateTime()();

  TextColumn get status => textEnum<SyncStatus>()();

  DateTimeColumn get createdAt => dateTime()();

  /// [FailureCode] of the last attempt, so a terminally failed item can tell
  /// the user why instead of merely vanishing.
  TextColumn get lastFailureCode => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
