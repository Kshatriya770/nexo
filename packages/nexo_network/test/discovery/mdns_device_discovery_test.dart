import 'dart:async';

import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_domain/nexo_domain.dart';
import 'package:nexo_network/nexo_network.dart';
import 'package:test/test.dart';

/// An in-memory stand-in for the platform mDNS plugin.
///
/// Real enough to be worth testing against: it records what was registered, and
/// it can reproduce the behaviours the research documented — repeated
/// `onServiceFound` events, instance renaming on conflict, and a registration
/// that reports success while receiving nothing.
final class FakeMdnsBackend implements MdnsBackend {
  final _resolved = StreamController<MdnsService>.broadcast();
  final registrations = <({String serviceType, String name, int port})>[];
  final txtRecords = <Map<String, String>>[];
  int unregisterCount = 0;
  int browseCount = 0;
  Object? registerError;

  @override
  Future<void> register({
    required String serviceType,
    required String name,
    required int port,
    required Map<String, String> txt,
  }) async {
    if (registerError != null) throw registerError!;
    registrations.add((serviceType: serviceType, name: name, port: port));
    txtRecords.add(txt);
  }

  @override
  Future<void> unregister() async => unregisterCount++;

  @override
  Future<void> startBrowse(String serviceType) async => browseCount++;

  @override
  Future<void> stopBrowse() async {}

  @override
  Stream<MdnsService> get resolved => _resolved.stream;

  void emit({
    required String deviceId,
    String? name,
    String serviceType = '_nexo._tcp.local.',
    List<String> addresses = const ['192.168.1.24'],
    int port = 53318,
    String version = '1',
    Map<String, String>? txt,
  }) {
    _resolved.add(
      MdnsService(
        name: name ?? instanceNameFor(deviceId),
        serviceType: serviceType,
        addresses: addresses,
        port: port,
        txt: txt ?? {'id': deviceId, 'v': version},
      ),
    );
  }

  Future<void> close() => _resolved.close();
}

void main() {
  const deviceId = 'MFZWI3DBONSGYYLTMRWGC43ENRQXGZDM';
  const otherDeviceId = 'AAZWI3DBONSGYYLTMRWGC43ENRQXGZDM';

  late FakeMdnsBackend backend;
  late MdnsDeviceDiscovery discovery;

  setUp(() {
    backend = FakeMdnsBackend();
    discovery = MdnsDeviceDiscovery(
      backend: backend,
      clock: const SystemClock(),
      peerTtl: const Duration(milliseconds: 200),
      sweepInterval: const Duration(milliseconds: 40),
      readvertiseInterval: const Duration(milliseconds: 60),
    );
  });

  tearDown(() async {
    await discovery.dispose();
    await backend.close();
  });

  group('advertising', () {
    test('announces the fingerprint and version, and nothing else', () async {
      await discovery.startAdvertising(
        const DeviceAdvertisement(deviceId: deviceId, port: 53318),
      );

      expect(backend.txtRecords.single, {'id': deviceId, 'v': '1'});
    });

    test('carries no device name — a LAN announcement is public', () async {
      await discovery.startAdvertising(
        const DeviceAdvertisement(deviceId: deviceId, port: 53318),
      );

      final registration = backend.registrations.single;
      expect(registration.serviceType, '_nexo._tcp');
      expect(registration.name, 'nexo-MFZWI3D');
      expect(backend.txtRecords.single.values, isNot(contains('MacBook')));
    });

    test('re-advertises on a watchdog, because the broadcast goes quiet '
        'after idle', () async {
      await discovery.startAdvertising(
        const DeviceAdvertisement(deviceId: deviceId, port: 53318),
      );

      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(backend.registrations.length, greaterThan(1));
      expect(
        backend.unregisterCount,
        greaterThan(0),
        reason:
            'every register must be balanced by an unregister — leaked '
            'listeners hit FAILURE_MAX_LIMIT and poison unrelated discovery',
      );
    });

    test(
      'reports a failure rather than pretending it is advertising',
      () async {
        backend.registerError = StateError('registration failed');

        final result = await discovery.startAdvertising(
          const DeviceAdvertisement(deviceId: deviceId, port: 53318),
        );

        expect(result.failureOrNull?.code, FailureCode.discoveryUnavailable);
      },
    );

    test('stops the watchdog when advertising stops', () async {
      await discovery.startAdvertising(
        const DeviceAdvertisement(deviceId: deviceId, port: 53318),
      );
      await discovery.stopAdvertising();
      final registrationsAfterStop = backend.registrations.length;

      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(backend.registrations.length, registrationsAfterStop);
    });
  });

  group('browsing', () {
    test('emits a device that appears on the network', () async {
      await discovery.startBrowsing();
      final first = discovery.discovered.first;

      backend.emit(deviceId: deviceId);

      final device = await first.timeout(const Duration(seconds: 2));
      expect(device.deviceId, deviceId);
      expect(device.addresses, ['192.168.1.24']);
      expect(device.port, 53318);
    });

    test('deduplicates repeated announcements of the same service', () async {
      await discovery.startBrowsing();
      final seen = <DiscoveredDevice>[];
      discovery.discovered.listen(seen.add);

      // onServiceFound fires repeatedly — reportedly three times for services
      // on the same machine.
      backend.emit(deviceId: deviceId);
      backend.emit(deviceId: deviceId);
      backend.emit(deviceId: deviceId);
      await pumpEventQueue();

      expect(seen, hasLength(1));
    });

    test('re-emits when a known device changes address', () async {
      await discovery.startBrowsing();
      final seen = <DiscoveredDevice>[];
      discovery.discovered.listen(seen.add);

      backend.emit(deviceId: deviceId, addresses: const ['192.168.1.24']);
      await pumpEventQueue();
      backend.emit(deviceId: deviceId, addresses: const ['192.168.1.99']);
      await pumpEventQueue();

      expect(seen, hasLength(2));
      expect(seen.last.addresses, ['192.168.1.99']);
    });

    test('identifies devices by fingerprint, never by instance name', () async {
      await discovery.startBrowsing();
      final seen = <DiscoveredDevice>[];
      discovery.discovered.listen(seen.add);

      // mDNS renames on conflict, including after registration reported
      // success. The same device, announced under a renamed instance, must not
      // become a second device.
      backend.emit(deviceId: deviceId, name: 'nexo-MFZWI3D');
      await pumpEventQueue();
      backend.emit(deviceId: deviceId, name: 'nexo-MFZWI3D (2)');
      await pumpEventQueue();

      expect(seen, hasLength(1));
      expect(discovery.activePeers, hasLength(1));
    });

    test('filters link-local addresses out of the candidates', () async {
      await discovery.startBrowsing();
      final first = discovery.discovered.first;

      backend.emit(
        deviceId: deviceId,
        addresses: const ['fe80::1c2d', '192.168.1.24'],
      );

      final device = await first.timeout(const Duration(seconds: 2));
      expect(device.addresses, ['192.168.1.24']);
    });

    test('ignores a service whose addresses are all unusable', () async {
      await discovery.startBrowsing();
      final seen = <DiscoveredDevice>[];
      discovery.discovered.listen(seen.add);

      backend.emit(deviceId: deviceId, addresses: const ['fe80::1', 'fe80::2']);
      await pumpEventQueue();

      expect(seen, isEmpty);
    });

    test(
      'accepts the service type in whatever form the platform returns it',
      () async {
        await discovery.startBrowsing();
        final seen = <DiscoveredDevice>[];
        discovery.discovered.listen(seen.add);

        backend.emit(deviceId: deviceId, serviceType: '_nexo._tcp');
        backend.emit(deviceId: otherDeviceId, serviceType: '_nexo._tcp.local.');
        await pumpEventQueue();

        expect(seen, hasLength(2));
      },
    );

    test('ignores services that are not ours', () async {
      await discovery.startBrowsing();
      final seen = <DiscoveredDevice>[];
      discovery.discovered.listen(seen.add);

      backend.emit(deviceId: deviceId, serviceType: '_http._tcp');
      await pumpEventQueue();

      expect(seen, isEmpty);
    });

    test(
      'ignores a record with no fingerprint, since it identifies nobody',
      () async {
        await discovery.startBrowsing();
        final seen = <DiscoveredDevice>[];
        discovery.discovered.listen(seen.add);

        backend.emit(deviceId: deviceId, txt: const {'v': '1'});
        await pumpEventQueue();

        expect(seen, isEmpty);
      },
    );

    test('ignores a record from a protocol version it does not know', () async {
      await discovery.startBrowsing();
      final seen = <DiscoveredDevice>[];
      discovery.discovered.listen(seen.add);

      backend.emit(deviceId: deviceId, version: '99');
      await pumpEventQueue();

      expect(seen, isEmpty);
    });
  });

  group('expiry', () {
    test('drops a peer that stops advertising', () async {
      await discovery.startBrowsing();
      backend.emit(deviceId: deviceId);
      await pumpEventQueue();
      expect(discovery.activePeers, hasLength(1));

      await Future<void>.delayed(const Duration(milliseconds: 400));

      expect(discovery.activePeers, isEmpty);
    });

    test('keeps a peer that keeps announcing', () async {
      await discovery.startBrowsing();
      for (var i = 0; i < 6; i++) {
        backend.emit(deviceId: deviceId);
        await Future<void>.delayed(const Duration(milliseconds: 60));
      }

      expect(discovery.activePeers, hasLength(1));
    });
  });

  group('status', () {
    test('starts idle, then searches', () async {
      expect(discovery.status, DiscoveryStatus.idle);

      await discovery.startBrowsing();

      expect(discovery.status, DiscoveryStatus.searching);
    });

    test('reports found once a peer appears', () async {
      await discovery.startBrowsing();

      backend.emit(deviceId: deviceId);
      await pumpEventQueue();

      expect(discovery.status, DiscoveryStatus.found);
    });

    test('reports unavailable when the platform will not browse, so the UI can '
        'offer the manual path instead of spinning forever', () async {
      backend.registerError = StateError('no local network permission');
      final failing = MdnsDeviceDiscovery(
        backend: _FailingBrowseBackend(),
        clock: const SystemClock(),
      );
      addTearDown(failing.dispose);

      final result = await failing.startBrowsing();

      expect(result.failureOrNull?.code, FailureCode.discoveryUnavailable);
      expect(failing.status, DiscoveryStatus.unavailable);
    });
  });

  group('resolve', () {
    test('answers immediately for a peer already seen', () async {
      await discovery.startBrowsing();
      backend.emit(deviceId: deviceId);
      await pumpEventQueue();

      final resolved = await discovery.resolve(deviceId);

      expect(resolved.valueOrNull?.port, 53318);
    });

    test('waits for a peer that has not announced yet', () async {
      await discovery.startBrowsing();
      final pending = discovery.resolve(
        deviceId,
        timeout: const Duration(seconds: 2),
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));
      backend.emit(deviceId: deviceId);

      expect((await pending).valueOrNull?.deviceId, deviceId);
    });

    test('gives up rather than waiting forever', () async {
      await discovery.startBrowsing();

      final resolved = await discovery.resolve(
        deviceId,
        timeout: const Duration(milliseconds: 100),
      );

      expect(resolved.failureOrNull?.code, FailureCode.peerUnreachable);
      expect(resolved.failureOrNull?.isRetryable, isTrue);
    });

    test('says discovery is unavailable rather than unreachable when it never '
        'started', () async {
      final resolved = await discovery.resolve(
        deviceId,
        timeout: const Duration(milliseconds: 50),
      );

      expect(resolved.failureOrNull?.code, FailureCode.discoveryUnavailable);
    });
  });
}

final class _FailingBrowseBackend implements MdnsBackend {
  @override
  Future<void> register({
    required String serviceType,
    required String name,
    required int port,
    required Map<String, String> txt,
  }) async {}

  @override
  Stream<MdnsService> get resolved => const Stream.empty();

  @override
  Future<void> startBrowse(String serviceType) async =>
      throw StateError('local network permission denied');

  @override
  Future<void> stopBrowse() async {}

  @override
  Future<void> unregister() async {}
}
