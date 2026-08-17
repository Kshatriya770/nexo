import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:nexo_domain/nexo_domain.dart';

/// Stores [DevicePlatform] using its wire spelling rather than its Dart name.
///
/// A hand-written converter rather than drift's `textEnum` because
/// [DevicePlatform.fromWire] degrades an unrecognised value to
/// [DevicePlatform.unknown]. `textEnum` throws instead, which would turn a
/// database written by a newer build into an unopenable one — exactly the
/// forward-compatibility the domain's `unknown` member exists to provide
/// (PRD §15).
class DevicePlatformConverter extends TypeConverter<DevicePlatform, String> {
  const DevicePlatformConverter();

  @override
  DevicePlatform fromSql(String fromDb) => DevicePlatform.fromWire(fromDb);

  @override
  String toSql(DevicePlatform value) => value.wire;
}

/// Stores [SyncOperationType] using the SCREAMING_SNAKE wire spelling from
/// PRD §26, so renaming the Dart identifier cannot orphan queued rows.
///
/// An unrecognised operation is a genuine data error — the queue cannot guess
/// what work to perform — so this throws rather than inventing a fallback.
class SyncOperationTypeConverter
    extends TypeConverter<SyncOperationType, String> {
  const SyncOperationTypeConverter();

  @override
  SyncOperationType fromSql(String fromDb) {
    final op = SyncOperationType.fromWire(fromDb);
    if (op == null) {
      throw FormatException('Unknown sync operation type in database', fromDb);
    }
    return op;
  }

  @override
  String toSql(SyncOperationType value) => value.wire;
}

/// Serialises [TransferMetadata] to a single JSON column.
///
/// Metadata is descriptive, never queried on, and open-ended (`extra`). One
/// JSON column keeps the schema stable as new metadata keys appear; a column
/// per key would mean a migration for every one of them.
class TransferMetadataConverter
    extends TypeConverter<TransferMetadata, String> {
  const TransferMetadataConverter();

  @override
  TransferMetadata fromSql(String fromDb) {
    final decoded = json.decode(fromDb);
    if (decoded is! Map<String, dynamic>) {
      throw FormatException('Transfer metadata is not a JSON object', fromDb);
    }
    final sourceCreatedAt = decoded['sourceCreatedAt'];
    final extra = decoded['extra'];
    return TransferMetadata(
      fileName: decoded['fileName'] as String?,
      mimeType: decoded['mimeType'] as String?,
      sourceCreatedAt: sourceCreatedAt is String
          ? DateTime.parse(sourceCreatedAt).toUtc()
          : null,
      extra: extra is Map
          ? {
              for (final entry in extra.entries)
                entry.key.toString(): entry.value.toString(),
            }
          : const {},
    );
  }

  @override
  String toSql(TransferMetadata value) => json.encode({
    if (value.fileName != null) 'fileName': value.fileName,
    if (value.mimeType != null) 'mimeType': value.mimeType,
    if (value.sourceCreatedAt != null)
      'sourceCreatedAt': value.sourceCreatedAt!.toUtc().toIso8601String(),
    if (value.extra.isNotEmpty) 'extra': value.extra,
  });
}
