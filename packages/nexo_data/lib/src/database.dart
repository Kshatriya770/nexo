import 'package:drift/drift.dart';
// Imported for `database.g.dart`, which is a part of this library: the
// generated companions and row classes are typed in domain enums and in the
// converters, and a part file has no imports of its own.
// ignore: unused_import
import 'package:nexo_domain/nexo_domain.dart';

// ignore: unused_import
import 'converters.dart';
import 'tables.dart';

part 'database.g.dart';

/// Nexo's local database.
///
/// Local-first means this file is authoritative for the UI (PRD §25) and that
/// a user's device can never be wiped to fix a mistake here. That makes
/// migrations the long pole, which is why `drift_schemas/` is committed from
/// version 1 and every bump gets a migration test (ADR-003).
@DriftDatabase(
  tables: [PairedDevices, Transfers, ClipboardItems, SyncQueueEntries],
)
class NexoDatabase extends _$NexoDatabase {
  NexoDatabase(super.e);

  /// Bumping this requires: a step in [migration], a regenerated
  /// `drift_schemas/drift_schema_vN.json`, and a `SchemaVerifier` test. All
  /// three, every time.
  @override
  int get schemaVersion => 1;

  /// Timestamps are stored as ISO-8601 UTC text, not as unix seconds.
  ///
  /// Drift's default integer format has one-second resolution, which is too
  /// coarse for Nexo: clipboard expiry, retry scheduling and ULID-ordered
  /// history all compare times that can fall inside the same second. Text also
  /// sorts correctly and stays readable when debugging a user's database.
  @override
  DriftDatabaseOptions get options =>
      const DriftDatabaseOptions(storeDateTimeAsText: true);

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
    },
    onUpgrade: (m, from, to) async {
      // No versions to migrate between yet. Each future bump adds an
      // explicit step here plus a SchemaVerifier test; `createAll()` is
      // never an acceptable upgrade path because it would silently skip
      // existing users' data.
      throw StateError('No migration from schema v$from to v$to');
    },
  );
}
