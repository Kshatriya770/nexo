/// The persistence boundary, transcribed from
/// `docs/architecture/shared-contracts.md`.
///
/// These signatures are owned by the Lead Agent. The Data Agent implements
/// them and must not change them: the Networking Agent and the app layer are
/// written against this file. If one cannot be satisfied, the conflict is
/// reported rather than resolved locally.
library;

import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_domain/nexo_domain.dart';

abstract interface class PairedDeviceRepository {
  Future<Result<void>> upsert(PairedDevice device);

  Future<Result<PairedDevice?>> findById(String deviceId);

  /// Excludes revoked devices.
  Future<Result<List<PairedDevice>>> listActive();

  Future<Result<void>> revoke(String deviceId);

  /// Drives `PeerTrustProvider.changes`, and therefore TLS listener rebuilds.
  ///
  /// Implementations MUST emit only when the *trust-relevant* projection
  /// changes — the set of (deviceId, certificatePem) pairs. Every emission
  /// costs the transport a `SecurityContext` rebuild and a listener restart,
  /// so a `lastSeenAt` bump must not trigger one.
  Stream<List<PairedDevice>> watchActive();
}

abstract interface class TransferRepository {
  Future<Result<void>> save(Transfer transfer);

  Future<Result<Transfer?>> findById(String id);

  Future<Result<List<Transfer>>> history({
    int limit,
    int offset,
    TransferType? type,
  });

  Stream<List<Transfer>> watchActive();

  /// Durable byte count for resume. Called frequently during a transfer, so it
  /// must be cheap and must not rewrite the whole row.
  Future<Result<void>> recordProgress(String id, int bytesTransferred);
}

abstract interface class ClipboardRepository {
  Future<Result<void>> add(ClipboardItem item);

  Future<Result<List<ClipboardItem>>> recent({int limit});

  /// Deletes items whose stored `expiresAt` has been reached. Callers pass the
  /// current time; expiry is never recomputed from the retention setting at
  /// read time (PRD §31).
  Future<Result<void>> deleteExpired(DateTime olderThan);

  Stream<List<ClipboardItem>> watchRecent({int limit});
}

/// Implemented by `nexo_sync`. The interface lives here because
/// `shared-contracts.md` places it in `nexo_data`, and because the queue's
/// storage is a table in this package's database.
abstract interface class SyncQueue {
  Future<Result<void>> enqueue(SyncQueueItem item);

  /// Claims due items so two workers cannot process the same item.
  Future<Result<List<SyncQueueItem>>> claimDue({
    required int limit,
    required DateTime now,
  });

  Future<Result<void>> markSucceeded(String id);

  /// Records the failure and schedules `nextRetryAt` with capped backoff.
  /// Must never schedule unbounded retries (PRD §27).
  Future<Result<void>> markFailed(String id, NexoFailure failure);
}
