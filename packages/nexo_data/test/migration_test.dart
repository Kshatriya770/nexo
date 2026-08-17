import 'package:drift_dev/api/migrations_native.dart';
import 'package:nexo_data/nexo_data.dart';
import 'package:nexo_domain/nexo_domain.dart';
import 'package:test/test.dart';

import 'generated_migrations/schema.dart';

/// Migrations are the long pole in a local-first app: a user's device can
/// never be wiped to recover from a schema mistake (ADR-003). These tests are
/// what make that survivable, and they must grow with every schema bump.
///
/// The checklist for bumping `schemaVersion`:
///   1. add the `onUpgrade` step in `NexoDatabase.migration`
///   2. `dart run drift_dev schema dump lib/src/database.dart drift_schemas/`
///   3. `dart run drift_dev schema generate drift_schemas/ test/generated_migrations/`
///   4. add a `verifier.migrateAndValidate` case below
void main() {
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  test('a fresh database matches the schema the generated code expects', () async {
    final db = NexoDatabase(inMemoryExecutor());
    addTearDown(db.close);

    // Catches the failure mode this whole file exists for: editing a table and
    // forgetting the migration. Without it the app runs happily until a query
    // touches the column that was never created.
    await db.validateDatabaseSchema();
  });

  test('the committed v1 snapshot is the schema v1 actually creates', () async {
    // Guards `drift_schemas/drift_schema_v1.json` against silent drift. Every
    // later migration test starts from this file, so if it stops describing
    // reality, every one of them is verifying the wrong thing.
    final connection = await verifier.startAt(1);
    final db = NexoDatabase(connection);
    addTearDown(db.close);

    await db.validateDatabaseSchema();
  });

  test('every declared index exists in the created schema', () async {
    final db = NexoDatabase(inMemoryExecutor());
    addTearDown(db.close);

    final rows = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' "
          "AND name NOT LIKE 'sqlite_%'",
        )
        .get();
    final indexes = rows.map((r) => r.read<String>('name')).toSet();

    // Named explicitly rather than derived from the schema: the point is to
    // fail when someone deletes an index, and a derived list would delete
    // itself alongside it. Each of these backs a query that would otherwise
    // become a full table scan as history grows.
    expect(
      indexes,
      containsAll(<String>[
        'idx_paired_devices_revoked_at',
        'idx_transfers_status',
        'idx_transfers_created_at',
        'idx_clipboard_items_expires_at',
        'idx_clipboard_items_created_at',
        'idx_sync_queue_due',
        'idx_sync_queue_dedupe',
      ]),
    );
  });

  test('timestamps are stored as ISO-8601 text, not unix seconds', () async {
    final db = NexoDatabase(inMemoryExecutor());
    addTearDown(db.close);

    // Sub-second precision is load-bearing: clipboard expiry, retry scheduling
    // and same-millisecond history ordering all compare times inside one
    // second. Drift's default integer format would silently truncate them, and
    // the truncation would only show up as flaky ordering much later.
    await db
        .into(db.clipboardItems)
        .insert(
          ClipboardItemsCompanion.insert(
            id: 'item-1',
            content: 'hello',
            contentType: TransferType.text,
            sourceDeviceId: 'device-a',
            createdAt: DateTime.utc(2026, 8, 17, 12, 30, 45, 123),
          ),
        );

    final raw = await db
        .customSelect('SELECT created_at FROM clipboard_items')
        .getSingle();
    final stored = raw.read<String>('created_at');

    expect(stored, startsWith('2026-08-17'));
    expect(stored, contains('.123'));
  });
}
