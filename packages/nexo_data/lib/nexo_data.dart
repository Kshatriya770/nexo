/// Nexo's local persistence layer.
///
/// The app is local-first (PRD §25): this database is authoritative for the
/// UI, and a user's device can never be wiped to recover from a schema
/// mistake. That is why the schema is snapshotted in `drift_schemas/` from
/// version 1 and why migrations are tested rather than assumed.
///
/// Pure Dart on purpose. The Flutter connection — `driftDatabase(name:)`, on a
/// background isolate — lives in `nexo_data_flutter`, so everything here can be
/// tested against real in-memory SQLite under `dart test`.
library;

export 'src/connection.dart';
export 'src/contracts.dart';
export 'src/dao/clipboard_dao.dart';
export 'src/dao/paired_device_dao.dart';
export 'src/dao/sync_queue_dao.dart';
export 'src/dao/transfer_dao.dart';
export 'src/database.dart';
export 'src/mapping.dart';
export 'src/repositories/drift_clipboard_repository.dart';
export 'src/repositories/drift_paired_device_repository.dart';
export 'src/repositories/drift_transfer_repository.dart';
export 'src/storage_guard.dart';
export 'src/tables.dart';
