import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_domain/nexo_domain.dart';
import 'package:nexo_network/nexo_network.dart';
import 'package:test/test.dart';

void main() {
  late Directory staging;
  late StagingStore store;

  setUp(() async {
    staging = await Directory.systemTemp.createTemp('nexo_staging_test');
    store = StagingStore(staging);
  });

  tearDown(() async {
    if (staging.existsSync()) await staging.delete(recursive: true);
  });

  Stream<List<int>> bytes(String text) => Stream.value(utf8.encode(text));

  group('append', () {
    test('starts a new transfer at offset zero', () async {
      final result = await store.append('t1', 0, bytes('hello'));

      expect(result.valueOrNull, 5);
      expect(await store.bytesReceived('t1'), 5);
    });

    test('appends at the offset it already holds', () async {
      await store.append('t1', 0, bytes('hello'));

      final result = await store.append('t1', 5, bytes(' world'));

      expect(result.valueOrNull, 11);
      expect(await store.bytesReceived('t1'), 11);
    });

    test('refuses an offset ahead of what it holds', () async {
      await store.append('t1', 0, bytes('hello'));

      final result = await store.append('t1', 9, bytes('!'));

      expect(result.failureOrNull?.code, FailureCode.transferOffsetConflict);
    });

    test('refuses an offset behind what it holds', () async {
      await store.append('t1', 0, bytes('hello'));

      final result = await store.append('t1', 2, bytes('!'));

      expect(result.failureOrNull?.code, FailureCode.transferOffsetConflict);
    });

    test('a refused offset leaves the staged bytes untouched', () async {
      await store.append('t1', 0, bytes('hello'));

      await store.append('t1', 2, bytes('CORRUPTION'));

      expect(await store.bytesReceived('t1'), 5);
      expect(await store.readStaged('t1'), 'hello');
    });

    test(
      'reports the offset it actually wants, so the sender can adopt it',
      () async {
        await store.append('t1', 0, bytes('hello'));

        final result = await store.append('t1', 9, bytes('!'));

        expect(result.failureOrNull?.context['expectedOffset'], 5);
      },
    );

    test('keeps transfers separate', () async {
      await store.append('t1', 0, bytes('one'));
      await store.append('t2', 0, bytes('two-two'));

      expect(await store.bytesReceived('t1'), 3);
      expect(await store.bytesReceived('t2'), 7);
    });

    test('reports progress as bytes land', () async {
      final seen = <int>[];

      await store.append(
        't1',
        0,
        Stream.fromIterable([utf8.encode('abc'), utf8.encode('de')]),
        onProgress: seen.add,
      );

      expect(seen, [3, 5]);
    });
  });

  group('bytesReceived', () {
    test('is zero for a transfer that has never been seen', () async {
      expect(await store.bytesReceived('unknown'), 0);
    });
  });

  group('verify', () {
    test('accepts a checksum that matches the staged bytes', () async {
      await store.append('t1', 0, bytes('hello world'));
      final expected = Checksum.sha256(
        sha256.convert(utf8.encode('hello world')).toString(),
      );

      expect((await store.verify('t1', expected)).isOk, isTrue);
    });

    test('rejects a checksum that does not match', () async {
      await store.append('t1', 0, bytes('hello world'));
      final wrong = Checksum.sha256(
        sha256.convert(utf8.encode('goodbye')).toString(),
      );

      final result = await store.verify('t1', wrong);

      expect(result.failureOrNull?.code, FailureCode.transferChecksumMismatch);
    });

    test(
      'computes the checksum when the sender did not know it up front',
      () async {
        await store.append('t1', 0, bytes('hello world'));

        final computed = await store.computeChecksum('t1');

        expect(
          computed.valueOrNull?.value,
          sha256.convert(utf8.encode('hello world')).toString(),
        );
      },
    );
  });

  group('deliver', () {
    test(
      'streams the staged bytes into the sink and clears the staging file',
      () async {
        await store.append('t1', 0, bytes('hello world'));
        final destination = File('${staging.path}/out.txt');

        final result = await store.deliver('t1', destination.openWrite);

        expect(result.isOk, isTrue);
        expect(destination.readAsStringSync(), 'hello world');
        expect(await store.bytesReceived('t1'), 0);
      },
    );

    test(
      'fails rather than delivering a transfer that was never staged',
      () async {
        final destination = File('${staging.path}/out.txt');

        final result = await store.deliver('missing', destination.openWrite);

        expect(result.failureOrNull?.code, FailureCode.storageFailure);
        expect(destination.existsSync(), isFalse);
      },
    );
  });

  group('discard', () {
    test('removes the staged bytes', () async {
      await store.append('t1', 0, bytes('hello'));

      await store.discard('t1');

      expect(await store.bytesReceived('t1'), 0);
    });

    test('is safe to call for a transfer that does not exist', () async {
      await expectLater(store.discard('nope'), completes);
    });
  });

  group('rewindTo', () {
    test('drops bytes the receiver no longer wants to claim', () async {
      await store.append('t1', 0, bytes('hello world'));

      await store.rewindTo('t1', 5);

      expect(await store.bytesReceived('t1'), 5);
      expect(await store.readStaged('t1'), 'hello');
    });

    test('never grows the staged file, because the receiver must not claim '
        'bytes it does not hold', () async {
      await store.append('t1', 0, bytes('hello'));

      await store.rewindTo('t1', 500);

      expect(await store.bytesReceived('t1'), 5);
    });
  });

  test(
    'a transfer id that tries to escape the staging directory is refused',
    () async {
      final result = await store.append('../../etc/passwd', 0, bytes('x'));

      expect(result.failureOrNull?.code, FailureCode.storageFailure);
      expect(File('${staging.path}/../../etc/passwd').existsSync(), isFalse);
    },
  );
}
