import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexo_app/src/application/pairing_service.dart';
import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_data/nexo_data.dart';
import 'package:nexo_domain/nexo_domain.dart';
import 'package:nexo_network/nexo_network.dart';

final _now = DateTime.utc(2026, 8, 17, 12);

PairedDevice _peer([String id = 'PEERID']) => PairedDevice(
      deviceId: id,
      name: 'Android',
      platform: DevicePlatform.android,
      certificatePem: '-----BEGIN CERTIFICATE-----\nx\n-----END CERTIFICATE-----',
      pairedAt: _now,
    );

/// A channel whose completions we drive by hand.
final class _FakeChannel implements PairingChannel {
  final _completions = StreamController<PairingResult>.broadcast();
  bool cancelled = false;

  @override
  Stream<PairingResult> get completions => _completions.stream;

  void complete(PairingResult r) => _completions.add(r);

  @override
  Future<void> cancelHosting() async => cancelled = true;

  @override
  Future<Result<PairingInvitation>> host({Duration validity = const Duration(seconds: 120)}) async =>
      Err(const NexoFailure(code: 'unused', message: 'not used in this test'));

  @override
  Future<Result<PairingResult>> join(PairingInvitation invitation) async =>
      Err(const NexoFailure(code: 'unused', message: 'not used in this test'));

  Future<void> close() => _completions.close();
}

/// A repository that can be told to fail, so the failure path is exercised.
final class _FakeDevices implements PairedDeviceRepository {
  _FakeDevices({this.failWrites = false});

  final bool failWrites;
  final stored = <PairedDevice>[];

  @override
  Future<Result<void>> upsert(PairedDevice device) async {
    if (failWrites) {
      return const Err(NexoFailure(
        code: FailureCode.storageFailure,
        message: 'disk full',
      ));
    }
    stored.add(device);
    return okVoid;
  }

  @override
  Future<Result<PairedDevice?>> findById(String deviceId) async => const Ok(null);

  @override
  Future<Result<List<PairedDevice>>> listActive() async => Ok(stored);

  @override
  Future<Result<void>> revoke(String deviceId) async => okVoid;

  @override
  Stream<List<PairedDevice>> watchActive() => Stream.value(stored);
}

void main() {
  group('PairingService', () {
    test('persists the peer when a pairing completes', () async {
      final channel = _FakeChannel();
      final devices = _FakeDevices();
      final service = PairingService(
        channel: channel,
        devices: devices,
        clock: FakeClock(_now),
      );

      final outcome = service.outcomes.first;
      channel.complete(PairingResult(peer: _peer(), shortAuthString: 'ABC123'));

      expect((await outcome).isOk, isTrue);
      expect(devices.stored.single.deviceId, 'PEERID');

      await service.dispose();
      await channel.close();
    });

    test('reports failure when the peer cannot be stored', () async {
      // The rule this service exists to enforce. The handshake succeeded, but
      // a peer that is not on disk will be gone next launch — so the user must
      // not be told the devices are paired.
      final channel = _FakeChannel();
      final service = PairingService(
        channel: channel,
        devices: _FakeDevices(failWrites: true),
        clock: FakeClock(_now),
      );

      final outcome = service.outcomes.first;
      channel.complete(PairingResult(peer: _peer(), shortAuthString: 'ABC123'));

      final result = await outcome;
      expect(result.isOk, isFalse,
          reason: 'a pairing that was not persisted is not a pairing');
      expect(result.failureOrNull!.code, FailureCode.storageFailure);

      await service.dispose();
      await channel.close();
    });

    test('stamps lastSeenAt so a fresh pairing is not treated as stale',
        () async {
      final channel = _FakeChannel();
      final devices = _FakeDevices();
      final service = PairingService(
        channel: channel,
        devices: devices,
        clock: FakeClock(_now),
      );

      final outcome = service.outcomes.first;
      channel.complete(PairingResult(peer: _peer(), shortAuthString: 'ABC123'));
      await outcome;

      expect(devices.stored.single.lastSeenAt, _now);

      await service.dispose();
      await channel.close();
    });

    test('closes the pairing window on dispose', () async {
      // An invitation outliving the screen that showed it would leave a token
      // accepting connections nobody is watching for.
      final channel = _FakeChannel();
      final service = PairingService(
        channel: channel,
        devices: _FakeDevices(),
        clock: FakeClock(_now),
      );

      await service.dispose();
      expect(channel.cancelled, isTrue);
      await channel.close();
    });
  });
}
