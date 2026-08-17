import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_data/nexo_data.dart';
import 'package:nexo_domain/nexo_domain.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  late NexoDatabase db;
  late DriftTransferRepository repo;

  setUp(() {
    db = newTestDatabase();
    repo = DriftTransferRepository(db);
  });

  group('persistence', () {
    test('round-trips every field, including checksum and metadata', () async {
      final original = transfer(
        'T1',
        status: TransferStatus.transferring,
        type: TransferType.file,
        sizeBytes: 4096,
        bytesTransferred: 1024,
        checksum: Checksum.sha256('ABCDEF'),
        metadata: TransferMetadata(
          fileName: 'notes.txt',
          mimeType: 'text/plain',
          sourceCreatedAt: DateTime.utc(2026, 1, 2, 3, 4, 5),
          extra: const {'origin': 'share-sheet'},
        ),
      );
      expectOk(await repo.save(original));

      final found = expectOk(await repo.findById('T1'))!;
      expect(found.status, TransferStatus.transferring);
      expect(found.type, TransferType.file);
      expect(found.sizeBytes, 4096);
      expect(found.bytesTransferred, 1024);
      expect(found.checksum, Checksum.sha256('abcdef'));
      expect(found.metadata.fileName, 'notes.txt');
      expect(found.metadata.mimeType, 'text/plain');
      expect(found.metadata.sourceCreatedAt, DateTime.utc(2026, 1, 2, 3, 4, 5));
      expect(found.metadata.extra, {'origin': 'share-sheet'});
    });

    test(
      'round-trips a failure so the UI can still explain it later',
      () async {
        expectOk(
          await repo.save(
            transfer(
              'T1',
              status: TransferStatus.failed,
              failure: const NexoFailure(
                code: FailureCode.peerUnreachable,
                message: 'No route to peer',
                isRetryable: true,
              ),
            ),
          ),
        );

        final found = expectOk(await repo.findById('T1'))!;
        expect(found.failure, isNotNull);
        expect(found.failure!.code, FailureCode.peerUnreachable);
        expect(found.failure!.message, 'No route to peer');
        // Persisting the code alone would leave the queue unable to decide
        // whether retrying this is worth doing.
        expect(found.failure!.isRetryable, isTrue);
      },
    );

    test('a transfer with no checksum reads back with no checksum', () async {
      expectOk(await repo.save(transfer('T1')));
      expect(expectOk(await repo.findById('T1'))!.checksum, isNull);
    });

    test('re-saving the same ULID updates rather than duplicating', () async {
      expectOk(await repo.save(transfer('T1', status: TransferStatus.created)));
      expectOk(await repo.save(transfer('T1', status: TransferStatus.queued)));

      final history = expectOk(await repo.history());
      expect(history, hasLength(1));
      expect(history.single.status, TransferStatus.queued);
    });
  });

  group('history', () {
    setUp(() async {
      for (var i = 0; i < 5; i++) {
        expectOk(
          await repo.save(
            transfer(
              'T$i',
              type: i.isEven ? TransferType.text : TransferType.file,
              status: TransferStatus.completed,
              createdAt: t0.add(Duration(minutes: i)),
            ),
          ),
        );
      }
    });

    test('returns newest first', () async {
      final history = expectOk(await repo.history());
      expect(history.map((t) => t.id), ['T4', 'T3', 'T2', 'T1', 'T0']);
    });

    test('pages without overlapping or skipping', () async {
      final first = expectOk(await repo.history(limit: 2));
      final second = expectOk(await repo.history(limit: 2, offset: 2));

      expect(first.map((t) => t.id), ['T4', 'T3']);
      expect(second.map((t) => t.id), ['T2', 'T1']);
    });

    test('filters by type', () async {
      final files = expectOk(await repo.history(type: TransferType.file));
      expect(files.map((t) => t.id), ['T3', 'T1']);
    });

    test(
      'rejects a non-positive limit rather than silently returning nothing',
      () async {
        expect(
          expectErr(await repo.history(limit: 0)).code,
          FailureCode.storageFailure,
        );
      },
    );
  });

  group('watchActive', () {
    test('excludes terminal transfers and includes paused ones', () async {
      expectOk(
        await repo.save(transfer('done', status: TransferStatus.completed)),
      );
      expectOk(
        await repo.save(transfer('gone', status: TransferStatus.cancelled)),
      );
      expectOk(await repo.save(transfer('bad', status: TransferStatus.failed)));
      expectOk(
        await repo.save(transfer('live', status: TransferStatus.transferring)),
      );
      // Paused is not finished: it still holds the byte count resume needs.
      expectOk(
        await repo.save(transfer('held', status: TransferStatus.paused)),
      );

      final active = await repo.watchActive().first;
      expect(active.map((t) => t.id).toSet(), {'live', 'held'});
    });

    test('emits when a transfer completes and leaves the active set', () async {
      final t = transfer('T1', status: TransferStatus.transferring);
      expectOk(await repo.save(t));

      final emissions = <List<Transfer>>[];
      final sub = repo.watchActive().listen(emissions.add);
      addTearDown(sub.cancel);
      await pumpEventQueue();

      expectOk(await repo.save(t.copyWith(status: TransferStatus.completed)));
      await pumpEventQueue();

      expect(emissions.last, isEmpty);
    });
  });

  group('recordProgress', () {
    test('advances the durable byte count', () async {
      expectOk(
        await repo.save(transfer('T1', status: TransferStatus.transferring)),
      );

      expectOk(await repo.recordProgress('T1', 512));

      expect(expectOk(await repo.findById('T1'))!.bytesTransferred, 512);
    });

    test('never rewinds progress', () async {
      expectOk(
        await repo.save(transfer('T1', status: TransferStatus.transferring)),
      );
      expectOk(await repo.recordProgress('T1', 900));

      // A late report from an attempt that has already been superseded. If
      // this were applied, resume would ask the peer to restart from 100 and
      // the receiver's file would be corrupted.
      expectOk(await repo.recordProgress('T1', 100));

      expect(expectOk(await repo.findById('T1'))!.bytesTransferred, 900);
    });

    test('an equal report is accepted and changes nothing', () async {
      expectOk(
        await repo.save(transfer('T1', status: TransferStatus.transferring)),
      );
      expectOk(await repo.recordProgress('T1', 512));
      expectOk(await repo.recordProgress('T1', 512));

      expect(expectOk(await repo.findById('T1'))!.bytesTransferred, 512);
    });

    test('touches only the byte count, not the rest of the row', () async {
      final original = transfer(
        'T1',
        status: TransferStatus.transferring,
        checksum: Checksum.sha256('abc'),
        metadata: const TransferMetadata(fileName: 'a.bin'),
      );
      expectOk(await repo.save(original));

      expectOk(await repo.recordProgress('T1', 777));

      final found = expectOk(await repo.findById('T1'))!;
      expect(found.bytesTransferred, 777);
      expect(found.status, TransferStatus.transferring);
      expect(found.checksum, Checksum.sha256('abc'));
      expect(found.metadata.fileName, 'a.bin');
      expect(found.createdAt, t0);
    });

    test(
      'fails for an unknown transfer instead of silently doing nothing',
      () async {
        expect(
          expectErr(await repo.recordProgress('nope', 1)).code,
          FailureCode.storageFailure,
        );
      },
    );

    test('rejects a negative byte count', () async {
      expectOk(await repo.save(transfer('T1')));
      expect(
        expectErr(await repo.recordProgress('T1', -1)).code,
        FailureCode.transferOffsetConflict,
      );
    });
  });
}
