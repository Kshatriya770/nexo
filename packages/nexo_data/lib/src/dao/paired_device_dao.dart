import 'package:drift/drift.dart';

import '../database.dart';
import '../tables.dart';

part 'paired_device_dao.g.dart';

/// Outcome of a revocation attempt, so the repository can tell "no such
/// device" from "already revoked" without a second round trip.
enum RevokeOutcome { revoked, alreadyRevoked, notFound }

@DriftAccessor(tables: [PairedDevices])
class PairedDeviceDao extends DatabaseAccessor<NexoDatabase>
    with _$PairedDeviceDaoMixin {
  PairedDeviceDao(super.db);

  Future<void> upsert(PairedDevicesCompanion device) =>
      into(pairedDevices).insertOnConflictUpdate(device);

  Future<PairedDeviceRow?> findById(String deviceId) => (select(
    pairedDevices,
  )..where((d) => d.deviceId.equals(deviceId))).getSingleOrNull();

  Future<List<PairedDeviceRow>> listActive() => _activeQuery().get();

  Stream<List<PairedDeviceRow>> watchActive() => _activeQuery().watch();

  /// Revocation is a tombstone, not a delete: the row stays so the revoked
  /// certificate can never be re-trusted by a stale pairing attempt, and so
  /// transfer history keeps the device's name.
  ///
  /// Wrapped in a transaction because the read and the write together decide
  /// the outcome; without it a concurrent revoke could report `revoked` twice.
  Future<RevokeOutcome> revoke(String deviceId, DateTime at) {
    return transaction(() async {
      final existing = await findById(deviceId);
      if (existing == null) return RevokeOutcome.notFound;
      if (existing.revokedAt != null) return RevokeOutcome.alreadyRevoked;

      await (update(pairedDevices)..where((d) => d.deviceId.equals(deviceId)))
          .write(PairedDevicesCompanion(revokedAt: Value(at.toUtc())));
      return RevokeOutcome.revoked;
    });
  }

  /// Deterministically ordered. The order is part of the contract: the
  /// repository compares consecutive emissions to decide whether the TLS trust
  /// bundle actually changed, and an unstable order would make every emission
  /// look like a change.
  SimpleSelectStatement<$PairedDevicesTable, PairedDeviceRow> _activeQuery() =>
      select(pairedDevices)
        ..where((d) => d.revokedAt.isNull())
        ..orderBy([
          (d) => OrderingTerm.asc(d.pairedAt),
          (d) => OrderingTerm.asc(d.deviceId),
        ]);
}
