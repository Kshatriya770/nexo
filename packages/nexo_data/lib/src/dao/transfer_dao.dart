import 'package:drift/drift.dart';
import 'package:nexo_domain/nexo_domain.dart';

import '../database.dart';
import '../tables.dart';

part 'transfer_dao.g.dart';

/// What `recordProgress` actually did. The three cases must stay
/// distinguishable: a stale report is normal and harmless, a missing transfer
/// is a bug worth surfacing.
enum ProgressOutcome { recorded, ignoredNotNewer, notFound }

@DriftAccessor(tables: [Transfers])
class TransferDao extends DatabaseAccessor<NexoDatabase>
    with _$TransferDaoMixin {
  TransferDao(super.db);

  /// Upsert by ULID. The transfer id is the idempotency key for the whole
  /// transfer, so re-saving the same id updates rather than duplicating.
  Future<void> save(TransfersCompanion transfer) =>
      into(transfers).insertOnConflictUpdate(transfer);

  Future<TransferRow?> findById(String id) =>
      (select(transfers)..where((t) => t.id.equals(id))).getSingleOrNull();

  /// Newest first. Ties break on id, which is a ULID and therefore already in
  /// creation order — so history paging is stable even for transfers created
  /// in the same millisecond.
  Future<List<TransferRow>> history({
    required int limit,
    required int offset,
    TransferType? type,
  }) {
    final query = select(transfers)
      ..orderBy([
        (t) => OrderingTerm.desc(t.createdAt),
        (t) => OrderingTerm.desc(t.id),
      ])
      ..limit(limit, offset: offset);
    if (type != null) {
      query.where((t) => t.type.equalsValue(type));
    }
    return query.get();
  }

  /// Everything not yet finished — including `created` and `paused`, because a
  /// paused transfer is still the user's business and still holds resume state.
  Stream<List<TransferRow>> watchActive() {
    final terminal = TransferStatus.values
        .where((s) => s.isTerminal)
        .toList(growable: false);
    return (select(transfers)
          ..where((t) => t.status.isNotInValues(terminal))
          ..orderBy([
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.id),
          ]))
        .watch();
  }

  /// Writes exactly one column, guarded so progress can only move forward.
  ///
  /// Called on every chunk, so it must not read-modify-write the row: that
  /// would serialise the whole transfer behind the database. The
  /// `bytesTransferred < ?` guard is what makes a late report from an
  /// abandoned attempt harmless — resume reads this value and must never see
  /// it rewind.
  Future<ProgressOutcome> recordProgress(
    String id,
    int bytesTransferred,
  ) async {
    final updated =
        await (update(transfers)..where(
              (t) =>
                  t.id.equals(id) &
                  t.bytesTransferred.isSmallerThanValue(bytesTransferred),
            ))
            .write(
              TransfersCompanion(bytesTransferred: Value(bytesTransferred)),
            );

    if (updated > 0) return ProgressOutcome.recorded;

    // Zero rows means either "not newer" or "no such transfer". Only now is it
    // worth a second query to find out which.
    final exists =
        await (selectOnly(transfers)
              ..addColumns([transfers.id])
              ..where(transfers.id.equals(id)))
            .getSingleOrNull();
    return exists == null
        ? ProgressOutcome.notFound
        : ProgressOutcome.ignoredNotNewer;
  }
}
