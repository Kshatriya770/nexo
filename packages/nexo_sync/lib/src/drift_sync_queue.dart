import 'dart:math';

import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_data/nexo_data.dart';
import 'package:nexo_domain/nexo_domain.dart';

import 'retry_policy.dart';

/// The durable offline queue (PRD §26, §27).
///
/// Storage is a table in `nexo_data`'s database; the decisions — when to retry,
/// when to stop — live here. That split is deliberate: the DAO knows how to
/// persist a decision, not how to make one, so the retry rules stay testable
/// without a database and the database stays testable without a policy.
final class DriftSyncQueue implements SyncQueue {
  DriftSyncQueue(
    NexoDatabase database, {
    Clock clock = const SystemClock(),
    RetryPolicy policy = const RetryPolicy(),
    Random? random,
    NexoLogger logger = const NullLogger(),
  }) : _dao = SyncQueueDao(database),
       _clock = clock,
       _policy = policy,
       _random = random ?? Random(),
       _logger = logger;

  final SyncQueueDao _dao;
  final Clock _clock;
  final RetryPolicy _policy;
  final Random _random;
  final NexoLogger _logger;

  RetryPolicy get policy => _policy;

  /// Idempotent by entity.
  ///
  /// A duplicate is reported as success, not as an error: the caller asked for
  /// this work to happen and it is already queued to happen. Failing here
  /// would push every caller into writing the same "unless it already exists"
  /// dance, which is where duplicate-suppression bugs come from.
  @override
  Future<Result<void>> enqueue(SyncQueueItem item) async {
    final result = await guardStorage(
      'syncQueue.enqueue',
      () => _dao.enqueue(item.toCompanion()),
      logger: _logger,
      context: {'itemId': item.id, 'dedupeKey': item.dedupeKey},
    );

    return result.map((outcome) {
      if (outcome == EnqueueOutcome.duplicate) {
        _logger.debug(
          LogCategory.sync,
          'Dropped duplicate queue item',
          context: {'dedupeKey': item.dedupeKey},
        );
      }
    });
  }

  @override
  Future<Result<List<SyncQueueItem>>> claimDue({
    required int limit,
    required DateTime now,
  }) {
    return guardStorage(
      'syncQueue.claimDue',
      () async => (await _dao.claimDue(
        limit: limit,
        now: now,
      )).map((row) => row.toDomain()).toList(growable: false),
      logger: _logger,
      context: {'limit': limit},
    );
  }

  @override
  Future<Result<void>> markSucceeded(String id) async {
    final result = await guardStorage(
      'syncQueue.markSucceeded',
      () => _dao.markSucceeded(id),
      logger: _logger,
      context: {'itemId': id},
    );

    return result.flatMap((found) => found ? okVoid : _noSuchItem(id));
  }

  /// Records a failure and decides what happens next.
  ///
  /// Three outcomes, and the third is the one that matters:
  ///   * retryable, attempts left → pending again, scheduled with backoff
  ///   * not retryable → terminally failed immediately, because it would fail
  ///     identically on every future attempt
  ///   * attempts exhausted → terminally failed, **kept**, and visible through
  ///     [watchTerminallyFailed]. PRD §27 requires a graceful, actionable
  ///     state; an item that silently disappeared would be worse than the
  ///     failure itself.
  @override
  Future<Result<void>> markFailed(String id, NexoFailure failure) async {
    final now = _clock.now();

    final lookup = await guardStorage(
      'syncQueue.markFailed.lookup',
      () => _dao.findById(id),
      logger: _logger,
      context: {'itemId': id},
    );

    final SyncQueueRow? row;
    switch (lookup) {
      case Ok(:final value):
        row = value;
      case Err(failure: final readFailure):
        return Err(readFailure);
    }

    if (row == null) return _noSuchItem(id);

    final attempt = row.retryCount + 1;
    final willRetry = _policy.shouldRetry(attempt, failure);
    final nextRetryAt = willRetry
        ? now.add(_policy.delayAfter(attempt, random: _random))
        : now;

    final applied = await guardStorage(
      'syncQueue.markFailed.apply',
      () => _dao.applyRetryDecision(
        id,
        retryCount: attempt,
        nextRetryAt: nextRetryAt,
        status: willRetry ? SyncStatus.pending : SyncStatus.failed,
        lastFailureCode: failure.code,
      ),
      logger: _logger,
      context: {'itemId': id, 'attempt': attempt},
    );

    return applied.flatMap((found) {
      if (!found) return _noSuchItem(id);
      if (!willRetry) {
        _logger.warn(
          LogCategory.sync,
          'Sync item terminally failed',
          context: {
            'itemId': id,
            'attempts': attempt,
            'code': failure.code,
            'retryable': failure.isRetryable,
          },
        );
      }
      return okVoid;
    });
  }

  /// Returns items abandoned mid-flight to the pending state.
  ///
  /// Call once at startup. An item that was in flight when the app was killed
  /// is claimed by a worker that no longer exists, and without this it stays
  /// that way forever — which is how a persistent queue quietly stops draining
  /// (PRD §26: the queue must survive app restarts).
  Future<Result<int>> recoverAbandonedItems() {
    return guardStorage(
      'syncQueue.recoverAbandonedItems',
      () => _dao.requeueInFlight(_clock.now()),
      logger: _logger,
    );
  }

  /// Items that exhausted their attempts, or failed for a reason retrying
  /// cannot fix. They are the user's to resolve — they do not vanish.
  Future<Result<List<SyncQueueItem>>> listTerminallyFailed({int limit = 50}) {
    return guardStorage(
      'syncQueue.listTerminallyFailed',
      () async =>
          (await _dao.listTerminallyFailed(limit: limit))
              .map((row) => row.toDomain())
              .toList(growable: false),
      logger: _logger,
    );
  }

  Stream<List<SyncQueueItem>> watchTerminallyFailed({int limit = 50}) {
    return guardStream(
      _dao.watchTerminallyFailed(limit: limit),
      'syncQueue.watchTerminallyFailed',
      logger: _logger,
    ).map((rows) => rows.map((row) => row.toDomain()).toList(growable: false));
  }

  Result<void> _noSuchItem(String id) => Err(
    NexoFailure(
      code: FailureCode.storageFailure,
      message: 'No sync queue item with this id',
      context: {'itemId': id},
    ),
  );
}
