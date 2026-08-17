/// Nexo's persistent sync queue.
///
/// The queue is what turns "your laptop is asleep" into a queued transfer
/// rather than a failure (PRD §27). It survives app restarts, network loss and
/// device sleep because it is a table, not an in-memory job list.
///
/// The `SyncQueue` interface itself lives in `nexo_data`, where
/// `shared-contracts.md` places it; this package implements it.
library;

export 'package:nexo_data/nexo_data.dart' show SyncQueue;

export 'src/drift_sync_queue.dart';
export 'src/retry_policy.dart';
