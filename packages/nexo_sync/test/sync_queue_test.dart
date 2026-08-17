import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_data/nexo_data.dart';
import 'package:nexo_domain/nexo_domain.dart';
import 'package:nexo_sync/nexo_sync.dart';
import 'package:test/test.dart';

final DateTime t0 = DateTime.utc(2026, 8, 17, 9);

const _retryable = NexoFailure(
  code: FailureCode.peerUnreachable,
  message: 'peer offline',
  isRetryable: true,
);

const _permanent = NexoFailure(
  code: FailureCode.transferChecksumMismatch,
  message: 'checksum mismatch',
);

/// Deterministic jitter, so scheduled times can be asserted exactly.
class _CentredRandom implements Random {
  @override
  double nextDouble() => 0.5;
  @override
  bool nextBool() => throw UnimplementedError();
  @override
  int nextInt(int max) => throw UnimplementedError();
}

SyncQueueItem item(
  String id, {
  SyncOperationType operation = SyncOperationType.createTransfer,
  String entityType = 'transfer',
  String? entityId,
  int priority = 0,
  DateTime? createdAt,
  DateTime? nextRetryAt,
}) {
  return SyncQueueItem(
    id: id,
    operationType: operation,
    entityType: entityType,
    entityId: entityId ?? id,
    priority: priority,
    createdAt: createdAt ?? t0,
    nextRetryAt: nextRetryAt,
  );
}

T expectOk<T>(Result<T> result) => result.fold(
  (value) => value,
  (failure) => fail('Expected Ok, got Err(${failure.code})'),
);

NexoFailure expectErr<T>(Result<T> result) => result.fold(
  (value) => fail('Expected Err, got Ok($value)'),
  (failure) => failure,
);

void main() {
  late NexoDatabase db;
  late FakeClock clock;
  late DriftSyncQueue queue;

  const policy = RetryPolicy(
    baseDelay: Duration(seconds: 2),
    maxDelay: Duration(minutes: 5),
    maxAttempts: 3,
    jitterFraction: 0.2,
  );

  setUpAll(() {
    // The restart test deliberately opens the same file twice, sequentially,
    // to simulate an app relaunch. Drift's warning is about opening it twice
    // *concurrently*, which is not what happens here — and the warning's stack
    // trace drowns the actual test output.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  tearDownAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = false;
  });

  setUp(() {
    db = NexoDatabase(inMemoryExecutor());
    addTearDown(db.close);
    clock = FakeClock(t0);
    queue = DriftSyncQueue(
      db,
      clock: clock,
      policy: policy,
      random: _CentredRandom(),
    );
  });

  group('durability', () {
    test('an enqueued item is still there after the database is reopened', () async {
      // PRD §26: the queue must survive app restarts. A queue that only lives
      // in memory looks identical in every manual test and loses everything on
      // the first crash.
      final file = _tempDatabaseFile();
      addTearDown(() => file.deleteSync());

      final first = NexoDatabase(fileExecutor(file));
      expectOk(await DriftSyncQueue(first, clock: clock).enqueue(item('S1')));
      await first.close();

      final second = NexoDatabase(fileExecutor(file));
      addTearDown(second.close);
      final claimed = expectOk(
        await DriftSyncQueue(second, clock: clock).claimDue(limit: 10, now: t0),
      );

      expect(claimed.map((i) => i.id), ['S1']);
    });
  });

  group('enqueue', () {
    test('makes an item immediately due', () async {
      expectOk(await queue.enqueue(item('S1')));

      final claimed = expectOk(await queue.claimDue(limit: 10, now: t0));
      expect(claimed.map((i) => i.id), ['S1']);
    });

    test('drops a duplicate of pending work', () async {
      expectOk(await queue.enqueue(item('S1', entityId: 'T1')));
      // Same operation, same entity, different row id — the shape a retried
      // caller produces. PRD §44 names duplicate events as a failure mode.
      expectOk(await queue.enqueue(item('S2', entityId: 'T1')));

      final claimed = expectOk(await queue.claimDue(limit: 10, now: t0));
      expect(claimed.map((i) => i.id), ['S1']);
    });

    test('re-enqueuing the same ULID updates in place', () async {
      expectOk(await queue.enqueue(item('S1', entityId: 'T1')));
      expectOk(await queue.enqueue(item('S1', entityId: 'T1', priority: 9)));

      final claimed = expectOk(await queue.claimDue(limit: 10, now: t0));
      expect(claimed, hasLength(1));
      expect(claimed.single.priority, 9);
    });

    test(
      'different operations on the same entity are not duplicates',
      () async {
        expectOk(
          await queue.enqueue(
            item(
              'S1',
              operation: SyncOperationType.createTransfer,
              entityId: 'T1',
            ),
          ),
        );
        expectOk(
          await queue.enqueue(
            item(
              'S2',
              operation: SyncOperationType.updateTransfer,
              entityId: 'T1',
            ),
          ),
        );

        expect(
          expectOk(await queue.claimDue(limit: 10, now: t0)),
          hasLength(2),
        );
      },
    );

    test('does not deduplicate against work that already succeeded', () async {
      expectOk(await queue.enqueue(item('S1', entityId: 'T1')));
      expectOk(await queue.claimDue(limit: 10, now: t0));
      expectOk(await queue.markSucceeded('S1'));

      // The same entity legitimately needs syncing again later.
      expectOk(await queue.enqueue(item('S2', entityId: 'T1')));
      expect(expectOk(await queue.claimDue(limit: 10, now: t0)), hasLength(1));
    });
  });

  group('claimDue', () {
    test('does not claim an item whose retry time is in the future', () async {
      expectOk(
        await queue.enqueue(
          item('S1', nextRetryAt: t0.add(const Duration(minutes: 5))),
        ),
      );

      expect(expectOk(await queue.claimDue(limit: 10, now: t0)), isEmpty);
      expect(
        expectOk(
          await queue.claimDue(
            limit: 10,
            now: t0.add(const Duration(minutes: 5)),
          ),
        ),
        hasLength(1),
      );
    });

    test('claims in priority order, then by due time', () async {
      expectOk(await queue.enqueue(item('low', priority: 0)));
      expectOk(await queue.enqueue(item('high', priority: 10)));
      expectOk(await queue.enqueue(item('mid', priority: 5)));

      final claimed = expectOk(await queue.claimDue(limit: 10, now: t0));
      expect(claimed.map((i) => i.id), ['high', 'mid', 'low']);
    });

    test('respects the limit', () async {
      for (var i = 0; i < 5; i++) {
        expectOk(await queue.enqueue(item('S$i')));
      }
      expect(expectOk(await queue.claimDue(limit: 2, now: t0)), hasLength(2));
    });

    test('a claimed item is not claimed again', () async {
      expectOk(await queue.enqueue(item('S1')));

      expect(expectOk(await queue.claimDue(limit: 10, now: t0)), hasLength(1));
      expect(expectOk(await queue.claimDue(limit: 10, now: t0)), isEmpty);
    });

    test('two concurrent workers never receive the same item', () async {
      for (var i = 0; i < 20; i++) {
        expectOk(await queue.enqueue(item('S$i')));
      }

      // The whole point of the atomic claim. Without it both workers select
      // the same rows, both mark them in flight, and the work runs twice —
      // which for CREATE_TRANSFER means a duplicate transfer.
      final results = await Future.wait([
        queue.claimDue(limit: 20, now: t0),
        queue.claimDue(limit: 20, now: t0),
        queue.claimDue(limit: 20, now: t0),
      ]);

      final claimedIds = results
          .expand((r) => expectOk(r))
          .map((i) => i.id)
          .toList();
      expect(claimedIds, hasLength(20));
      expect(claimedIds.toSet(), hasLength(20));
    });

    test('returns items marked in flight', () async {
      expectOk(await queue.enqueue(item('S1')));
      final claimed = expectOk(await queue.claimDue(limit: 10, now: t0));
      expect(claimed.single.status, SyncStatus.inFlight);
    });
  });

  group('retry', () {
    Future<SyncQueueItem?> read(String id) async =>
        (await db.select(db.syncQueueEntries).getSingleOrNull())?.toDomain();

    test('schedules the next attempt with capped backoff', () async {
      expectOk(await queue.enqueue(item('S1')));
      expectOk(await queue.claimDue(limit: 10, now: t0));

      expectOk(await queue.markFailed('S1', _retryable));

      final after = (await read('S1'))!;
      expect(after.status, SyncStatus.pending);
      expect(after.retryCount, 1);
      // Centred jitter, so exactly the base delay.
      expect(after.nextRetryAt, t0.add(const Duration(seconds: 2)));
      expect(after.lastFailureCode, FailureCode.peerUnreachable);
    });

    test('backs off further on each subsequent failure', () async {
      expectOk(await queue.enqueue(item('S1')));

      expectOk(await queue.claimDue(limit: 10, now: t0));
      expectOk(await queue.markFailed('S1', _retryable));
      expect(
        (await read('S1'))!.nextRetryAt,
        t0.add(const Duration(seconds: 2)),
      );

      clock.set(t0.add(const Duration(seconds: 2)));
      expectOk(await queue.claimDue(limit: 10, now: clock.now()));
      expectOk(await queue.markFailed('S1', _retryable));
      expect(
        (await read('S1'))!.nextRetryAt,
        t0.add(const Duration(seconds: 2 + 4)),
      );
    });

    test('gives up after maxAttempts and keeps the item', () async {
      expectOk(await queue.enqueue(item('S1')));

      for (var attempt = 1; attempt <= 3; attempt++) {
        clock.set(t0.add(Duration(minutes: attempt)));
        expectOk(await queue.claimDue(limit: 10, now: clock.now()));
        expectOk(await queue.markFailed('S1', _retryable));
      }

      final after = (await read('S1'))!;
      expect(after.retryCount, 3);
      expect(after.status, SyncStatus.failed);
      // It does not vanish: PRD §27 requires a state the user can see and act
      // on, not a silent disappearance.
      expect(after.lastFailureCode, FailureCode.peerUnreachable);
      expect(expectOk(await queue.listTerminallyFailed()).map((i) => i.id), [
        'S1',
      ]);
    });

    test('a terminally failed item is never claimed again', () async {
      expectOk(await queue.enqueue(item('S1')));
      for (var attempt = 1; attempt <= 3; attempt++) {
        clock.set(t0.add(Duration(minutes: attempt)));
        expectOk(await queue.claimDue(limit: 10, now: clock.now()));
        expectOk(await queue.markFailed('S1', _retryable));
      }

      expect(
        expectOk(
          await queue.claimDue(
            limit: 10,
            now: t0.add(const Duration(days: 365)),
          ),
        ),
        isEmpty,
      );
    });

    test(
      'a non-retryable failure fails terminally on the first attempt',
      () async {
        expectOk(await queue.enqueue(item('S1')));
        expectOk(await queue.claimDue(limit: 10, now: t0));

        expectOk(await queue.markFailed('S1', _permanent));

        final after = (await read('S1'))!;
        expect(after.status, SyncStatus.failed);
        expect(after.retryCount, 1);
        expect(after.lastFailureCode, FailureCode.transferChecksumMismatch);
      },
    );

    test(
      'markFailed on an unknown item reports it rather than pretending',
      () async {
        expect(
          expectErr(await queue.markFailed('nope', _retryable)).code,
          FailureCode.storageFailure,
        );
      },
    );

    test('markSucceeded on an unknown item reports it', () async {
      expect(
        expectErr(await queue.markSucceeded('nope')).code,
        FailureCode.storageFailure,
      );
    });

    test('a succeeded item clears its last failure code', () async {
      expectOk(await queue.enqueue(item('S1')));
      expectOk(await queue.claimDue(limit: 10, now: t0));
      expectOk(await queue.markFailed('S1', _retryable));

      clock.set(t0.add(const Duration(minutes: 1)));
      expectOk(await queue.claimDue(limit: 10, now: clock.now()));
      expectOk(await queue.markSucceeded('S1'));

      final after = (await read('S1'))!;
      expect(after.status, SyncStatus.succeeded);
      expect(after.lastFailureCode, isNull);
    });
  });

  group('restart recovery', () {
    test('returns items abandoned in flight to the pending state', () async {
      expectOk(await queue.enqueue(item('S1')));
      expectOk(await queue.claimDue(limit: 10, now: t0));

      // Simulates the app being killed while the item was being processed.
      // Without recovery the row stays claimed by a worker that no longer
      // exists and the queue quietly stops draining.
      expect(expectOk(await queue.claimDue(limit: 10, now: t0)), isEmpty);

      expect(expectOk(await queue.recoverAbandonedItems()), 1);
      expect(expectOk(await queue.claimDue(limit: 10, now: t0)), hasLength(1));
    });

    test('does not disturb items that already finished', () async {
      expectOk(await queue.enqueue(item('done')));
      expectOk(await queue.claimDue(limit: 10, now: t0));
      expectOk(await queue.markSucceeded('done'));

      expect(expectOk(await queue.recoverAbandonedItems()), 0);
    });
  });
}

File _tempDatabaseFile() {
  final dir = Directory.systemTemp.createTempSync('nexo_sync_test');
  addTearDown(() => dir.deleteSync(recursive: true));
  return File('${dir.path}/nexo.sqlite');
}
