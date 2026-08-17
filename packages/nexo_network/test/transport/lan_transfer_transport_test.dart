import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_domain/nexo_domain.dart';
import 'package:nexo_network/nexo_network.dart';
import 'package:nexo_security/nexo_security.dart';
import 'package:test/test.dart';

import '../support/test_peers.dart';

void main() {
  late DeviceIdentity receiverIdentity;
  late DeviceIdentity senderIdentity;
  late DeviceIdentity strangerIdentity;

  setUpAll(() {
    receiverIdentity = IdentityFactory.generate(commonName: 'nexo-mac');
    senderIdentity = IdentityFactory.generate(commonName: 'nexo-android');
    strangerIdentity = IdentityFactory.generate(commonName: 'nexo-rogue');
  });

  late Directory workspace;
  late MutableTrustProvider receiverTrust;
  late MutableTrustProvider senderTrust;
  late LanTransferTransport receiver;
  late LanTransferTransport sender;
  late PairedDevice receiverAsPeer;
  late PairedDevice senderAsPeer;

  setUp(() async {
    workspace = await Directory.systemTemp.createTemp('nexo_transport_test');

    receiverAsPeer = pairedDeviceFor(
      receiverIdentity,
      name: 'Mac',
      platform: DevicePlatform.macos,
    );
    senderAsPeer = pairedDeviceFor(senderIdentity, name: 'Pixel');

    receiverTrust = MutableTrustProvider([senderAsPeer]);
    senderTrust = MutableTrustProvider([receiverAsPeer]);

    receiver = LanTransferTransport(
      identity: receiverIdentity,
      deviceName: 'Mac',
      platform: DevicePlatform.macos,
      trust: receiverTrust,
      staging: StagingStore(Directory('${workspace.path}/staging-receiver')),
      clock: const SystemClock(),
      port: 0,
    );
    expect((await receiver.start()).failureOrNull, isNull);

    sender = LanTransferTransport(
      identity: senderIdentity,
      deviceName: 'Pixel',
      platform: DevicePlatform.android,
      trust: senderTrust,
      staging: StagingStore(Directory('${workspace.path}/staging-sender')),
      clock: const SystemClock(),
      port: 0,
      resolver: FixedAddressResolver(receiver.boundPort),
    );
    expect((await sender.start()).failureOrNull, isNull);
  });

  tearDown(() async {
    await sender.stop();
    await receiver.stop();
    await receiverTrust.close();
    await senderTrust.close();
    if (workspace.existsSync()) await workspace.delete(recursive: true);
  });

  Uri receiverUri(String path) =>
      Uri.parse('https://127.0.0.1:${receiver.boundPort}/nexo/v1$path');

  /// Accepts every inbound offer, writing to a file named after the transfer.
  /// Returns the files as they are delivered.
  Stream<File> autoAccept({int resumeFrom = 0}) {
    // Single-subscription on purpose: it buffers, so a test may await the
    // delivery after the send has already finished.
    final delivered = StreamController<File>();
    receiver.incoming.listen((request) async {
      final destination = File(
        '${workspace.path}/received-${request.offer.id}.bin',
      );
      await request.accept(destination.openWrite, resumeFrom: resumeFrom);
      unawaited(
        request.completed.then(
          (_) => delivered.add(destination),
          // A cancelled or corrupted transfer never delivers; that is the
          // behaviour under test elsewhere, not an error here.
          onError: (Object _) {},
        ),
      );
    });
    return delivered.stream;
  }

  group('the authentication gate', () {
    // The single most important test in the transport. Dart cannot require a
    // client certificate during the handshake, so a client that sends none
    // reaches the request handler with certificate == null — verified live in
    // spikes/dart_mtls/bin/diag.dart, case D. If the gate's null check is
    // removed, this port is wide open while every other test still passes.
    test('rejects a client that presents no certificate at all', () async {
      final client = clientFor(null);
      addTearDown(() => client.close(force: true));

      final response = await (await client.getUrl(receiverUri('/info')))
          .close();

      expect(response.statusCode, HttpStatus.unauthorized);
    });

    test(
      'rejects an anonymous client on every endpoint, not just /info',
      () async {
        final client = clientFor(null);
        addTearDown(() => client.close(force: true));

        for (final request in [
          await client.getUrl(receiverUri('/info')),
          await client.postUrl(receiverUri('/transfers')),
          await client.getUrl(receiverUri('/transfers/01J9X')),
          await client.putUrl(receiverUri('/transfers/01J9X/data')),
          await client.postUrl(receiverUri('/transfers/01J9X/complete')),
          await client.deleteUrl(receiverUri('/transfers/01J9X')),
        ]) {
          final response = await request.close();
          expect(
            response.statusCode,
            HttpStatus.unauthorized,
            reason: '${request.method} ${request.uri.path} was not gated',
          );
          await response.drain<void>();
        }
      },
    );

    test('an anonymous client is told nothing about the device', () async {
      final client = clientFor(null);
      addTearDown(() => client.close(force: true));

      final response = await (await client.getUrl(receiverUri('/info')))
          .close();
      final body = await utf8.decoder.bind(response).join();

      expect(body, isNot(contains(receiverIdentity.deviceId)));
      expect(body, isNot(contains('Mac')));
    });

    test('rejects a device that was never paired, at the TLS layer', () async {
      final client = clientFor(strangerIdentity);
      addTearDown(() => client.close(force: true));

      // The handshake itself aborts: the stranger's certificate is not a trust
      // anchor on the receiver, so no application code ever runs.
      await expectLater(
        client.getUrl(receiverUri('/info')).then((r) => r.close()),
        throwsA(
          anyOf(
            isA<HandshakeException>(),
            isA<HttpException>(),
            isA<SocketException>(),
          ),
        ),
      );
    });

    test('accepts a paired device', () async {
      final client = clientFor(
        senderIdentity,
        pinnedFingerprint: receiverIdentity.deviceId,
      );
      addTearDown(() => client.close(force: true));

      final response = await (await client.getUrl(receiverUri('/info')))
          .close();
      final body = jsonDecode(
        await utf8.decoder.bind(response).join(),
      ) as Map<String, Object?>;

      expect(response.statusCode, HttpStatus.ok);
      expect(body['deviceId'], receiverIdentity.deviceId);
      expect(body['name'], 'Mac');
      expect(body['protocolVersions'], contains(1));
    });
  });

  group('revocation', () {
    test('a revoked device can no longer complete a handshake', () async {
      final client = clientFor(senderIdentity);
      addTearDown(() => client.close(force: true));
      expect(
        (await (await client.getUrl(receiverUri('/info'))).close()).statusCode,
        HttpStatus.ok,
      );

      receiverTrust.update([
        pairedDeviceFor(senderIdentity, revokedAt: DateTime.utc(2026, 8, 18)),
      ]);
      await receiver.trustSettled;

      final afterRevocation = clientFor(senderIdentity);
      addTearDown(() => afterRevocation.close(force: true));
      await expectLater(
        afterRevocation.getUrl(receiverUri('/info')).then((r) => r.close()),
        throwsA(isA<Exception>()),
      );
    });

    test('the listener keeps its port across a trust rebuild, so peers do not '
        'have to rediscover it', () async {
      final before = receiver.boundPort;

      receiverTrust.update([senderAsPeer, pairedDeviceFor(strangerIdentity)]);
      await receiver.trustSettled;

      expect(receiver.boundPort, before);
      // And it is genuinely listening again, not merely remembering a number.
      final client = clientFor(senderIdentity);
      addTearDown(() => client.close(force: true));
      expect(
        (await (await client.getUrl(receiverUri('/info'))).close()).statusCode,
        HttpStatus.ok,
      );
    });

    test('a newly paired device works without restarting anything', () async {
      receiverTrust.update([senderAsPeer, pairedDeviceFor(strangerIdentity)]);
      await receiver.trustSettled;

      final client = clientFor(strangerIdentity);
      addTearDown(() => client.close(force: true));

      expect(
        (await (await client.getUrl(receiverUri('/info'))).close()).statusCode,
        HttpStatus.ok,
      );
    });
  });

  group('a complete transfer', () {
    test('arrives intact and is delivered only after verification', () async {
      final payload = utf8.encode('the quick brown fox' * 100);
      final delivered = autoAccept();
      final transfer = textTransfer(
        id: '01J9XTRANSFER0000000000001',
        senderDeviceId: senderIdentity.deviceId,
        receiverDeviceId: receiverIdentity.deviceId,
        payload: payload,
      );

      final result = await sender.send(
        transfer: transfer,
        peer: receiverAsPeer,
        openPayload: (offset) => Stream.value(payload.sublist(offset)),
        onProgress: (_) {},
      );

      expect(result.failureOrNull, isNull);
      final file = await delivered.first.timeout(const Duration(seconds: 10));
      expect(file.readAsBytesSync(), payload);
    });

    test('reports progress that ends at the payload size', () async {
      final payload = Uint8List(300 * 1024);
      autoAccept();
      final progress = <TransferProgress>[];

      await sender.send(
        transfer: textTransfer(
          id: '01J9XTRANSFER0000000000002',
          senderDeviceId: senderIdentity.deviceId,
          receiverDeviceId: receiverIdentity.deviceId,
          payload: payload,
        ),
        peer: receiverAsPeer,
        openPayload: (offset) => Stream.value(payload.sublist(offset)),
        onProgress: progress.add,
      );

      expect(progress, isNotEmpty);
      expect(progress.last.bytesTransferred, payload.length);
      expect(progress.last.totalBytes, payload.length);
      expect(
        progress.map((p) => p.bytesTransferred).toList(),
        orderedEquals(progress.map((p) => p.bytesTransferred).toList()..sort()),
      );
    });

    test('carries the sender\'s metadata to the receiver', () async {
      final payload = utf8.encode('hello');
      Transfer? offered;
      receiver.incoming.listen((request) async {
        offered = request.offer;
        await request.accept(File('${workspace.path}/meta.bin').openWrite);
      });

      await sender.send(
        transfer: textTransfer(
          id: '01J9XTRANSFER0000000000003',
          senderDeviceId: senderIdentity.deviceId,
          receiverDeviceId: receiverIdentity.deviceId,
          payload: payload,
          fileName: 'shopping list.txt',
        ),
        peer: receiverAsPeer,
        openPayload: (offset) => Stream.value(payload.sublist(offset)),
        onProgress: (_) {},
      );

      expect(offered?.metadata.fileName, 'shopping list.txt');
      expect(offered?.sizeBytes, payload.length);
      expect(offered?.senderDeviceId, senderIdentity.deviceId);
    });

    test('completes when the sender does not know the size up front', () async {
      // The Android cloud-provider case: OpenableColumns.SIZE is null, the
      // stream is not seekable, and the length is only known once it ends.
      final payload = utf8.encode('streamed without a length' * 40);
      final delivered = autoAccept();

      final result = await sender.send(
        transfer: textTransfer(
          id: '01J9XTRANSFER0000000000004',
          senderDeviceId: senderIdentity.deviceId,
          receiverDeviceId: receiverIdentity.deviceId,
          payload: payload,
          declareSize: false,
          declareChecksum: false,
        ),
        peer: receiverAsPeer,
        openPayload: (offset) => Stream.value(payload.sublist(offset)),
        onProgress: (_) {},
      );

      expect(result.failureOrNull, isNull);
      final file = await delivered.first.timeout(const Duration(seconds: 10));
      expect(file.readAsBytesSync(), payload);
    });
  });

  group('memory', () {
    test('stays flat while transferring a payload far larger than any buffer', () async {
      // A true "larger than RAM" run belongs on a device; what this pins down is
      // the property that makes that run possible — peak memory does not scale
      // with payload size. If any layer buffered the payload, the delta below
      // would exceed the payload itself.
      const megabytes = 64;
      final source = File('${workspace.path}/large.bin');
      final writer = source.openWrite();
      final block = Uint8List(1024 * 1024);
      for (var i = 0; i < megabytes; i++) {
        block[0] = i; // defeat any sparse-file or dedupe cleverness
        writer.add(block);
        // Flushed as we go, so building the fixture does not itself balloon the
        // process and skew the baseline this test is measuring against.
        await writer.flush();
      }
      await writer.close();

      final digest = await sha256.bind(source.openRead()).first;
      final delivered = autoAccept();

      final transfer = Transfer(
        id: '01J9XTRANSFER0000000000LARGE',
        senderDeviceId: senderIdentity.deviceId,
        receiverDeviceId: receiverIdentity.deviceId,
        type: TransferType.file,
        status: TransferStatus.connecting,
        transport: TransportType.localP2p,
        sizeBytes: await source.length(),
        checksum: Checksum.sha256(digest.toString()),
        metadata: const TransferMetadata(fileName: 'large.bin'),
        createdAt: DateTime.utc(2026, 8, 17),
      );

      final baseline = ProcessInfo.currentRss;
      var peak = baseline;

      final result = await sender.send(
        transfer: transfer,
        peer: receiverAsPeer,
        openPayload: source.openRead,
        onProgress: (_) {
          final rss = ProcessInfo.currentRss;
          if (rss > peak) peak = rss;
        },
      );

      expect(result.failureOrNull, isNull);
      final received = await delivered.first.timeout(
        const Duration(minutes: 2),
      );
      expect(await received.length(), await source.length());

      final growthMiB = (peak - baseline) / (1024 * 1024);
      // Measured at ~19 MiB for both a 64 MiB and a 192 MiB payload, which is
      // the point: the number does not move with the payload.
      expect(
        growthMiB,
        lessThan(32),
        reason:
            'peak memory grew by ${growthMiB.toStringAsFixed(1)} MiB '
            'transferring $megabytes MiB — something is buffering',
      );
    }, timeout: const Timeout(Duration(minutes: 3)));
  });

  group('resume', () {
    test('sends only the remaining bytes after the connection drops', () async {
      final payload = Uint8List.fromList(
        List<int>.generate(512 * 1024, (i) => i % 256),
      );
      final delivered = autoAccept();
      final transfer = textTransfer(
        id: '01J9XTRANSFER0000000000005',
        senderDeviceId: senderIdentity.deviceId,
        receiverDeviceId: receiverIdentity.deviceId,
        payload: payload,
      );

      // First attempt dies a third of the way through, the way a Wi-Fi drop
      // does: bytes already accepted stay staged. A single-attempt transport so
      // the drop is observed rather than papered over by the retry loop.
      final flaky = LanTransferTransport(
        identity: senderIdentity,
        deviceName: 'Pixel',
        platform: DevicePlatform.android,
        trust: senderTrust,
        staging: StagingStore(Directory('${workspace.path}/staging-flaky')),
        clock: const SystemClock(),
        port: 0,
        resolver: FixedAddressResolver(receiver.boundPort),
        retryPolicy: const RetryPolicy(maxAttempts: 1),
      );
      addTearDown(flaky.stop);
      await flaky.start();

      final firstAttempt = await flaky.send(
        transfer: transfer,
        peer: receiverAsPeer,
        openPayload: (offset) async* {
          yield payload.sublist(offset, 160 * 1024);
          throw const SocketException('connection reset by peer');
        },
        onProgress: (_) {},
      );
      expect(firstAttempt.failureOrNull, isNotNull);

      final requestedOffsets = <int>[];
      final second = await sender.send(
        transfer: transfer,
        peer: receiverAsPeer,
        openPayload: (offset) {
          requestedOffsets.add(offset);
          return Stream.value(payload.sublist(offset));
        },
        onProgress: (_) {},
      );

      expect(second.failureOrNull, isNull);
      expect(
        requestedOffsets.single,
        greaterThan(0),
        reason: 'the sender re-sent bytes the receiver already had',
      );
      final file = await delivered.first.timeout(const Duration(seconds: 20));
      expect(
        file.readAsBytesSync(),
        payload,
        reason: 'the resumed file did not reassemble correctly',
      );
    });

    test(
      'adopts the receiver\'s offset when the sender guesses wrong',
      () async {
        final payload = utf8.encode('0123456789' * 100);
        final delivered = autoAccept();
        final transfer = textTransfer(
          id: '01J9XTRANSFER0000000000006',
          senderDeviceId: senderIdentity.deviceId,
          receiverDeviceId: receiverIdentity.deviceId,
          payload: payload,
        );

        // Put 400 bytes on the receiver by hand, then offer from zero. The
        // receiver answers 409 with the offset it actually holds and the sender
        // continues from there rather than corrupting the file.
        final client = clientFor(senderIdentity);
        addTearDown(() => client.close(force: true));
        final offer = await client.postUrl(receiverUri('/transfers'));
        offer.headers.contentType = ContentType.json;
        offer.write(
          jsonEncode({
            'transferId': transfer.id,
            'type': 'FILE',
            'size': payload.length,
            'checksum': {
              'algorithm': 'SHA-256',
              'value': sha256.convert(payload).toString(),
            },
            'metadata': {'fileName': 'notes.txt'},
          }),
        );
        await (await offer.close()).drain<void>();

        final put = await client.putUrl(
          receiverUri('/transfers/${transfer.id}/data'),
        );
        put.headers.set('Nexo-Offset', '0');
        put.add(payload.sublist(0, 400));
        await (await put.close()).drain<void>();

        final requestedOffsets = <int>[];
        final result = await sender.send(
          transfer: transfer,
          peer: receiverAsPeer,
          openPayload: (offset) {
            requestedOffsets.add(offset);
            return Stream.value(payload.sublist(offset));
          },
          onProgress: (_) {},
        );

        expect(result.failureOrNull, isNull);
        expect(requestedOffsets, contains(400));
        final file = await delivered.first.timeout(const Duration(seconds: 10));
        expect(file.readAsBytesSync(), payload);
      },
    );

    test('re-offering the same transfer id is idempotent', () async {
      final payload = utf8.encode('idempotent');
      autoAccept();
      final client = clientFor(senderIdentity);
      addTearDown(() => client.close(force: true));

      Future<Map<String, Object?>> makeOffer() async {
        final request = await client.postUrl(receiverUri('/transfers'));
        request.headers.contentType = ContentType.json;
        request.write(
          jsonEncode({
            'transferId': '01J9XTRANSFER0000000000007',
            'type': 'FILE',
            'size': payload.length,
            'checksum': {
              'algorithm': 'SHA-256',
              'value': sha256.convert(payload).toString(),
            },
            'metadata': {'fileName': 'notes.txt'},
          }),
        );
        final response = await request.close();
        return jsonDecode(await utf8.decoder.bind(response).join())
            as Map<String, Object?>;
      }

      final first = await makeOffer();
      final second = await makeOffer();

      expect(first['accepted'], isTrue);
      expect(second['accepted'], isTrue);
      expect(second['resumeOffset'], first['resumeOffset']);
    });
  });

  group('integrity', () {
    test(
      'a corrupted payload is refused and no destination file is created',
      () async {
        final payload = utf8.encode('the real payload');
        final destination = File('${workspace.path}/never-created.bin');
        receiver.incoming.listen((request) async {
          await request.accept(destination.openWrite);
        });

        final result = await sender.send(
          transfer: textTransfer(
            id: '01J9XTRANSFER0000000000008',
            senderDeviceId: senderIdentity.deviceId,
            receiverDeviceId: receiverIdentity.deviceId,
            // The offer advertises this checksum...
            payload: payload,
          ),
          peer: receiverAsPeer,
          // ...but these are the bytes that actually go on the wire.
          openPayload: (offset) =>
              Stream.value(utf8.encode('corrupted!!!!!!!')),
          onProgress: (_) {},
        );

        expect(
          result.failureOrNull?.code,
          FailureCode.transferChecksumMismatch,
        );
        expect(
          destination.existsSync(),
          isFalse,
          reason: 'a file was created for a payload that failed verification',
        );
      },
    );

    test('a checksum mismatch is not retried in a loop', () async {
      final payload = utf8.encode('the real payload');
      var attempts = 0;
      receiver.incoming.listen((request) async {
        await request.accept(File('${workspace.path}/x.bin').openWrite);
      });

      await sender.send(
        transfer: textTransfer(
          id: '01J9XTRANSFER0000000000009',
          senderDeviceId: senderIdentity.deviceId,
          receiverDeviceId: receiverIdentity.deviceId,
          payload: payload,
        ),
        peer: receiverAsPeer,
        openPayload: (offset) {
          attempts++;
          return Stream.value(utf8.encode('wrong bytes!!!!!'));
        },
        onProgress: (_) {},
      );

      expect(
        attempts,
        lessThanOrEqualTo(2),
        reason: 'the protocol allows one re-transfer, never a loop',
      );
    });

    test('the staged file is discarded when verification fails', () async {
      final staging = StagingStore(
        Directory('${workspace.path}/staging-receiver'),
      );
      final payload = utf8.encode('the real payload');
      receiver.incoming.listen((request) async {
        await request.accept(File('${workspace.path}/y.bin').openWrite);
      });

      await sender.send(
        transfer: textTransfer(
          id: '01J9XTRANSFER0000000000010',
          senderDeviceId: senderIdentity.deviceId,
          receiverDeviceId: receiverIdentity.deviceId,
          payload: payload,
        ),
        peer: receiverAsPeer,
        openPayload: (offset) => Stream.value(utf8.encode('wrong bytes!!!!!')),
        onProgress: (_) {},
      );

      expect(await staging.bytesReceived('01J9XTRANSFER0000000000010'), 0);
    });
  });

  group('rejection', () {
    test(
      'a rejected offer fails the send without transferring anything',
      () async {
        receiver.incoming.listen((request) async {
          await request.reject('REJECTED_BY_USER');
        });
        var payloadOpened = false;

        final result = await sender.send(
          transfer: textTransfer(
            id: '01J9XTRANSFER0000000000011',
            senderDeviceId: senderIdentity.deviceId,
            receiverDeviceId: receiverIdentity.deviceId,
            payload: utf8.encode('unwanted'),
          ),
          peer: receiverAsPeer,
          openPayload: (offset) {
            payloadOpened = true;
            return const Stream<List<int>>.empty();
          },
          onProgress: (_) {},
        );

        expect(result.failureOrNull?.code, FailureCode.transferRejected);
        expect(payloadOpened, isFalse);
      },
    );

    test('a rejection is never retried automatically', () async {
      var offers = 0;
      receiver.incoming.listen((request) async {
        offers++;
        await request.reject('REJECTED_BY_USER');
      });

      await sender.send(
        transfer: textTransfer(
          id: '01J9XTRANSFER0000000000012',
          senderDeviceId: senderIdentity.deviceId,
          receiverDeviceId: receiverIdentity.deviceId,
          payload: utf8.encode('unwanted'),
        ),
        peer: receiverAsPeer,
        openPayload: (offset) => const Stream<List<int>>.empty(),
        onProgress: (_) {},
      );

      expect(offers, 1);
    });
  });

  group('cancellation', () {
    test('stops the transfer and reports it as cancelled', () async {
      final payload = Uint8List(4 * 1024 * 1024);
      autoAccept();
      final token = CancellationToken();

      final result = await sender.send(
        transfer: textTransfer(
          id: '01J9XTRANSFER0000000000013',
          senderDeviceId: senderIdentity.deviceId,
          receiverDeviceId: receiverIdentity.deviceId,
          payload: payload,
        ),
        peer: receiverAsPeer,
        openPayload: (offset) async* {
          yield payload.sublist(offset, offset + 64 * 1024);
          token.cancel();
          yield payload.sublist(offset + 64 * 1024);
        },
        onProgress: (_) {},
        cancel: token,
      );

      expect(result.failureOrNull?.code, FailureCode.transferCancelled);
    });

    test(
      'a transfer cancelled before it starts never opens the payload',
      () async {
        autoAccept();
        final token = CancellationToken()..cancel();
        var opened = false;

        final result = await sender.send(
          transfer: textTransfer(
            id: '01J9XTRANSFER0000000000014',
            senderDeviceId: senderIdentity.deviceId,
            receiverDeviceId: receiverIdentity.deviceId,
            payload: utf8.encode('never sent'),
          ),
          peer: receiverAsPeer,
          openPayload: (offset) {
            opened = true;
            return const Stream<List<int>>.empty();
          },
          onProgress: (_) {},
          cancel: token,
        );

        expect(result.failureOrNull?.code, FailureCode.transferCancelled);
        expect(opened, isFalse);
      },
    );
  });

  group('unreachable peers', () {
    test('report an actionable failure rather than a socket error', () async {
      final orphan = LanTransferTransport(
        identity: senderIdentity,
        deviceName: 'Pixel',
        platform: DevicePlatform.android,
        trust: senderTrust,
        staging: StagingStore(Directory('${workspace.path}/staging-orphan')),
        clock: const SystemClock(),
        port: 0,
        // A port nothing is listening on.
        resolver: FixedAddressResolver(1),
        retryPolicy: const RetryPolicy(
          maxAttempts: 2,
          baseDelay: Duration(milliseconds: 1),
        ),
      );
      addTearDown(orphan.stop);
      await orphan.start();

      final result = await orphan.send(
        transfer: textTransfer(
          id: '01J9XTRANSFER0000000000015',
          senderDeviceId: senderIdentity.deviceId,
          receiverDeviceId: receiverIdentity.deviceId,
          payload: utf8.encode('nobody home'),
        ),
        peer: receiverAsPeer,
        openPayload: (offset) => const Stream<List<int>>.empty(),
        onProgress: (_) {},
      );

      expect(result.failureOrNull?.code, FailureCode.peerUnreachable);
      expect(result.failureOrNull?.isRetryable, isTrue);
    });
  });

  test('canHandle accepts LAN transfers and declines cloud ones', () {
    final transfer = textTransfer(
      id: '01J9XTRANSFER0000000000016',
      senderDeviceId: senderIdentity.deviceId,
      receiverDeviceId: receiverIdentity.deviceId,
      payload: utf8.encode('x'),
    );

    expect(sender.type, TransportType.localP2p);
    expect(sender.canHandle(transfer, receiverAsPeer), isTrue);
    expect(
      sender.canHandle(
        transfer.copyWith(transport: TransportType.cloudRelay),
        receiverAsPeer,
      ),
      isFalse,
    );
  });

  test('declines to send to a revoked peer without touching the network', () {
    final transfer = textTransfer(
      id: '01J9XTRANSFER0000000000017',
      senderDeviceId: senderIdentity.deviceId,
      receiverDeviceId: receiverIdentity.deviceId,
      payload: utf8.encode('x'),
    );

    expect(
      sender.canHandle(
        transfer,
        pairedDeviceFor(receiverIdentity, revokedAt: DateTime.utc(2026, 8, 18)),
      ),
      isFalse,
    );
  });
}
