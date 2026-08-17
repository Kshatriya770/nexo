import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexo_app/src/features/pairing/pairing_controller.dart';
import 'package:nexo_app/src/providers/app_providers.dart';
import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_domain/nexo_domain.dart';
import 'package:nexo_network/nexo_network.dart';

final _now = DateTime.utc(2026, 8, 17, 12);

String _invitation({required DateTime expiresAt}) => PairingInvitation(
      version: PairingInvitation.currentVersion,
      hostDeviceId: 'MFZWI3DBONSGYYLTMRWGC43ENRQXGZDMMFZWI3DBONSGYYLTMRWA',
      hostName: 'MacBook',
      hostPlatform: DevicePlatform.macos,
      addresses: const ['192.168.1.10'],
      port: 53319,
      token: 'dG9rZW4tdmFsdWUtaGVyZQ',
      expiresAt: expiresAt,
    ).encode();

ProviderContainer _container() => ProviderContainer(
      overrides: [clockProvider.overrideWithValue(FakeClock(_now))],
    );

void main() {
  group('joiner side', () {
    test('ignores a scan when not scanning', () async {
      // The camera fires repeatedly. Redeeming twice would spend the
      // single-use token and report failure on a pairing that succeeded.
      final container = _container();
      addTearDown(container.dispose);
      final notifier = container.read(pairingControllerProvider.notifier);

      expect(container.read(pairingControllerProvider), isA<PairingIdle>());
      await notifier.submitScannedPayload(
          _invitation(expiresAt: _now.add(const Duration(seconds: 60))));

      expect(container.read(pairingControllerProvider), isA<PairingIdle>(),
          reason: 'a scan outside the scanning state must be ignored');
    });

    test('rejects an expired code before opening a socket', () async {
      final container = _container();
      addTearDown(container.dispose);
      final notifier = container.read(pairingControllerProvider.notifier);

      notifier.startScanning();
      await notifier.submitScannedPayload(
          _invitation(expiresAt: _now.subtract(const Duration(seconds: 1))));

      final state = container.read(pairingControllerProvider);
      expect(state, isA<PairingFailed>());
      expect((state as PairingFailed).failure.code,
          FailureCode.pairingTokenExpired,
          reason: 'an expired code cannot succeed, and "expired" is a far '
              'better message than a connection timeout');
    });

    test('rejects a payload that is not a Nexo invitation', () async {
      final container = _container();
      addTearDown(container.dispose);
      final notifier = container.read(pairingControllerProvider.notifier);

      notifier.startScanning();
      // Users point the camera at whatever QR is nearby.
      await notifier.submitScannedPayload('https://example.com');

      expect(container.read(pairingControllerProvider), isA<PairingFailed>());
    });

    test('startScanning moves out of idle', () {
      final container = _container();
      addTearDown(container.dispose);

      container.read(pairingControllerProvider.notifier).startScanning();
      expect(container.read(pairingControllerProvider), isA<PairingScanning>());
    });
  });
}
