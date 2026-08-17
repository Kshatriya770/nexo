import 'enums.dart';

/// Operations the sync queue can carry (PRD §26).
///
/// The wire form is the SCREAMING_SNAKE spelling the PRD uses, kept stable
/// because it is persisted: renaming a Dart identifier must not orphan rows in
/// a user's database.
enum SyncOperationType {
  createTransfer('CREATE_TRANSFER'),
  uploadChunk('UPLOAD_CHUNK'),
  updateTransfer('UPDATE_TRANSFER'),
  syncClipboard('SYNC_CLIPBOARD'),
  deleteItem('DELETE_ITEM'),
  revokeDevice('REVOKE_DEVICE');

  const SyncOperationType(this.wire);

  final String wire;

  static SyncOperationType? fromWire(String value) {
    for (final op in SyncOperationType.values) {
      if (op.wire == value) return op;
    }
    return null;
  }
}

/// A durable unit of work in the offline queue (PRD §26, §27).
///
/// The queue exists so a transfer to a sleeping laptop is *queued*, not failed.
/// It therefore has to survive app restarts, which is why this is a persisted
/// entity rather than an in-memory job.
final class SyncQueueItem {
  SyncQueueItem({
    required this.id,
    required this.operationType,
    required this.entityType,
    required this.entityId,
    required DateTime createdAt,
    DateTime? nextRetryAt,
    this.priority = 0,
    this.retryCount = 0,
    this.status = SyncStatus.pending,
    this.lastFailureCode,
  }) : createdAt = createdAt,
       // A freshly enqueued item is due immediately; backoff only ever pushes
       // this forward.
       nextRetryAt = nextRetryAt ?? createdAt;

  /// ULID.
  final String id;

  final SyncOperationType operationType;

  /// The kind of entity the operation acts on — 'transfer', 'clipboard_item',
  /// 'paired_device'. A string rather than an enum so a new entity type does
  /// not require a domain change *and* a migration.
  final String entityType;

  /// The entity's own id. Combined with [operationType] and [entityType] this
  /// forms the deduplication key: re-enqueuing the same work must not produce
  /// a second row (PRD §44, "duplicate event").
  final String entityId;

  /// Higher runs first. Interactive work outranks background reconciliation.
  final int priority;

  final int retryCount;

  /// When this item next becomes eligible. Capped exponential backoff with
  /// jitter; never unbounded (PRD §27).
  final DateTime nextRetryAt;

  final SyncStatus status;

  final DateTime createdAt;

  /// [FailureCode] of the most recent attempt, so a terminally failed item can
  /// tell the user *why* rather than just that it failed.
  final String? lastFailureCode;

  /// Deduplication key for pending work.
  String get dedupeKey => '${operationType.wire}:$entityType:$entityId';

  bool get isTerminal =>
      status == SyncStatus.succeeded || status == SyncStatus.failed;

  bool isDueAt(DateTime now) =>
      status == SyncStatus.pending && !nextRetryAt.isAfter(now);

  SyncQueueItem copyWith({
    int? priority,
    int? retryCount,
    DateTime? nextRetryAt,
    SyncStatus? status,
    String? lastFailureCode,
    bool clearLastFailureCode = false,
  }) {
    return SyncQueueItem(
      id: id,
      operationType: operationType,
      entityType: entityType,
      entityId: entityId,
      createdAt: createdAt,
      nextRetryAt: nextRetryAt ?? this.nextRetryAt,
      priority: priority ?? this.priority,
      retryCount: retryCount ?? this.retryCount,
      status: status ?? this.status,
      lastFailureCode: clearLastFailureCode
          ? null
          : (lastFailureCode ?? this.lastFailureCode),
    );
  }

  @override
  bool operator ==(Object other) => other is SyncQueueItem && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'SyncQueueItem($id, ${operationType.wire}, '
      '$entityType/$entityId, ${status.name}, attempts=$retryCount)';
}
