import 'package:drift/drift.dart';

import '../database.dart';
import '../tables.dart';

part 'clipboard_dao.g.dart';

@DriftAccessor(tables: [ClipboardItems])
class ClipboardDao extends DatabaseAccessor<NexoDatabase>
    with _$ClipboardDaoMixin {
  ClipboardDao(super.db);

  Future<void> add(ClipboardItemsCompanion item) =>
      into(clipboardItems).insertOnConflictUpdate(item);

  Future<List<ClipboardItemRow>> recent({
    required int limit,
    required DateTime now,
  }) => _recentQuery(limit: limit, now: now).get();

  Stream<List<ClipboardItemRow>> watchRecent({
    required int limit,
    required DateTime now,
  }) => _recentQuery(limit: limit, now: now).watch();

  /// Removes items whose stored `expiresAt` has been reached.
  ///
  /// Returns the number of rows deleted so the caller can log a sweep that
  /// actually did something, and so the test can prove it did.
  Future<int> deleteExpired(DateTime at) =>
      (delete(clipboardItems)..where(
            (c) =>
                c.expiresAt.isNotNull() & c.expiresAt.isSmallerOrEqualValue(at),
          ))
          .go();

  /// Reads also filter on the *stored* deadline.
  ///
  /// That is defence in depth, not the mechanism: [deleteExpired] is what
  /// removes the data. Filtering here means an item is never shown after its
  /// deadline just because the sweeper has not run yet — while still never
  /// recomputing expiry from the current retention setting, which is what
  /// would resurrect already-expired items when the user lengthens retention
  /// (PRD §31).
  SimpleSelectStatement<$ClipboardItemsTable, ClipboardItemRow> _recentQuery({
    required int limit,
    required DateTime now,
  }) => select(clipboardItems)
    ..where((c) => c.expiresAt.isNull() | c.expiresAt.isBiggerThanValue(now))
    ..orderBy([
      (c) => OrderingTerm.desc(c.createdAt),
      (c) => OrderingTerm.desc(c.id),
    ])
    ..limit(limit);
}
