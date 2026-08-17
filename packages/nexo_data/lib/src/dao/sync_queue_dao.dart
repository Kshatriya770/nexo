import 'package:drift/drift.dart';
import 'package:nexo_domain/nexo_domain.dart';

import '../database.dart';
import '../tables.dart';

part 'sync_queue_dao.g.dart';

/// Why an enqueue did or did not add work.
enum EnqueueOutcome {
  /// A new row was written.
  enqueued,

  /// The same row id was re-enqueued; the existing row was updated in place.
  updated,

  /// Equivalent pending work already exists. PRD §44 names duplicate events as
  /// a failure mode to test for, so this is a first-class outcome rather than
  /// a silently-swallowed insert.
  duplicate,
}

@DriftAccessor(tables: [SyncQueueEntries])
class SyncQueueDao extends DatabaseAccessor<NexoDatabase>
    with _$SyncQueueDaoMixin {
  SyncQueueDao(super.db);

  /// Idempotent by entity: an item whose (operationType, entityType, entityId)
  /// already exists in a *pending* row is dropped.
  ///
  /// Only pending rows are deduplicated. An in-flight item may still fail and
  /// be retried, and a succeeded one is history — neither should block new
  /// work for the same entity.
  Future<EnqueueOutcome> enqueue(SyncQueueEntriesCompanion item) {
    return transaction(() async {
      final existing =
          await (select(syncQueueEntries)
                ..where(
                  (e) =>
                      e.status.equalsValue(SyncStatus.pending) &
                      e.operationType.equalsValue(item.operationType.value) &
                      e.entityType.equals(item.entityType.value) &
                      e.entityId.equals(item.entityId.value),
                )
                ..limit(1))
              .getSingleOrNull();

      if (existing != null && existing.id != item.id.value) {
        return EnqueueOutcome.duplicate;
      }

      await into(syncQueueEntries).insertOnConflictUpdate(item);
      return existing == null
          ? EnqueueOutcome.enqueued
          : EnqueueOutcome.updated;
    });
  }

  /// Atomically claims up to [limit] due items.
  ///
  /// Two workers must never receive the same item. The claim is a single
  /// `UPDATE ... WHERE status = pending` inside a transaction, and it returns
  /// the rows it actually changed — so a racing worker gets the rows it won,
  /// not the rows it merely selected a moment ago.
  ///
  /// Ordering: priority first, then due time, then creation. Without the
  /// tie-breakers a permanently-retrying item could starve newer work.
  Future<List<SyncQueueRow>> claimDue({
    required int limit,
    required DateTime now,
  }) {
    if (limit <= 0) return Future.value(const <SyncQueueRow>[]);

    return transaction(() async {
      final due =
          await (select(syncQueueEntries)
                ..where(
                  (e) =>
                      e.status.equalsValue(SyncStatus.pending) &
                      e.nextRetryAt.isSmallerOrEqualValue(now.toUtc()),
                )
                ..orderBy([
                  (e) => OrderingTerm.desc(e.priority),
                  (e) => OrderingTerm.asc(e.nextRetryAt),
                  (e) => OrderingTerm.asc(e.createdAt),
                ])
                ..limit(limit))
              .get();

      if (due.isEmpty) return const <SyncQueueRow>[];

      final ids = due.map((e) => e.id).toList(growable: false);
      final claimed =
          await (update(syncQueueEntries)..where(
                (e) =>
                    e.id.isIn(ids) & e.status.equalsValue(SyncStatus.pending),
              ))
              .writeReturning(
                const SyncQueueEntriesCompanion(
                  status: Value(SyncStatus.inFlight),
                ),
              );

      // `RETURNING` hands rows back in whatever order the update touched them,
      // which is storage order, not the order that was selected. Re-sorting is
      // what makes the priority meaningful to the worker that processes these:
      // otherwise high-priority work is merely claimed first and then run in an
      // arbitrary order.
      claimed.sort(_byClaimOrder);
      return claimed;
    });
  }

  static int _byClaimOrder(SyncQueueRow a, SyncQueueRow b) {
    final byPriority = b.priority.compareTo(a.priority);
    if (byPriority != 0) return byPriority;
    final byDue = a.nextRetryAt.compareTo(b.nextRetryAt);
    if (byDue != 0) return byDue;
    return a.createdAt.compareTo(b.createdAt);
  }

  Future<SyncQueueRow?> findById(String id) => (select(
    syncQueueEntries,
  )..where((e) => e.id.equals(id))).getSingleOrNull();

  /// Returns false when there is no such item, so the caller can report a
  /// missing row rather than assume success.
  Future<bool> markSucceeded(String id) async {
    final updated =
        await (update(syncQueueEntries)..where((e) => e.id.equals(id))).write(
          const SyncQueueEntriesCompanion(
            status: Value(SyncStatus.succeeded),
            // A succeeded item carries no failure: leaving the last code behind
            // would make the history read as though it had failed.
            lastFailureCode: Value<String?>(null),
          ),
        );
    return updated > 0;
  }

  /// Applies a retry decision computed by the caller.
  ///
  /// The backoff policy itself deliberately lives in `nexo_sync`, not here:
  /// this DAO knows how to persist a decision, not how to make one.
  Future<bool> applyRetryDecision(
    String id, {
    required int retryCount,
    required DateTime nextRetryAt,
    required SyncStatus status,
    required String lastFailureCode,
  }) async {
    final updated =
        await (update(syncQueueEntries)..where((e) => e.id.equals(id))).write(
          SyncQueueEntriesCompanion(
            retryCount: Value(retryCount),
            nextRetryAt: Value(nextRetryAt.toUtc()),
            status: Value(status),
            lastFailureCode: Value(lastFailureCode),
          ),
        );
    return updated > 0;
  }

  /// Items that exhausted their attempts. They do not vanish: PRD §27 requires
  /// a failure the user can see and act on.
  Future<List<SyncQueueRow>> listTerminallyFailed({required int limit}) =>
      _failedQuery(limit).get();

  Stream<List<SyncQueueRow>> watchTerminallyFailed({required int limit}) =>
      _failedQuery(limit).watch();

  /// Returns in-flight work to the pending state.
  ///
  /// Called at startup: an item that was in flight when the app was killed
  /// would otherwise stay claimed forever, which is how a persistent queue
  /// quietly stops draining (PRD §26 — the queue must survive app restarts).
  Future<int> requeueInFlight(DateTime now) =>
      (update(
        syncQueueEntries,
      )..where((e) => e.status.equalsValue(SyncStatus.inFlight))).write(
        SyncQueueEntriesCompanion(
          status: const Value(SyncStatus.pending),
          nextRetryAt: Value(now.toUtc()),
        ),
      );

  SimpleSelectStatement<$SyncQueueEntriesTable, SyncQueueRow> _failedQuery(
    int limit,
  ) => select(syncQueueEntries)
    ..where((e) => e.status.equalsValue(SyncStatus.failed))
    ..orderBy([(e) => OrderingTerm.desc(e.nextRetryAt)])
    ..limit(limit);
}
