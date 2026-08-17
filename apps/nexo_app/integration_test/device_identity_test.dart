import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nexo_app/src/platform/flutter_secure_key_value_store.dart';
import 'package:nexo_app/src/platform/local_device_info.dart';
import 'package:nexo_security/nexo_security.dart';

/// Verifies device identity against the **real** platform keystore.
///
/// This cannot be a widget test: `flutter_secure_storage` goes through a
/// platform channel to the macOS Keychain / Android Keystore, and a widget test
/// has no platform to talk to. The bug this guards against — an identity that
/// appears to save and silently does not persist — is invisible everywhere
/// except here.
///
/// Run with:
///   flutter test integration_test/device_identity_test.dart -d macos
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('device identity on the real keystore', () {
    late FlutterSecureKeyValueStore store;
    late LocalDeviceInfo info;

    setUp(() async {
      store = FlutterSecureKeyValueStore();
      info = await LocalDeviceInfo.load();
      // Start from a known state so a previous run cannot mask a failure.
      await StoredDeviceIdentityService(
        store: store,
        commonName: info.certificateCommonName,
      ).reset();
    });

    testWidgets('generates a usable identity on first launch', (_) async {
      final service = StoredDeviceIdentityService(
        store: store,
        commonName: info.certificateCommonName,
      );

      final result = await service.getOrCreate();

      expect(result.isOk, isTrue,
          reason: 'identity generation failed: ${result.failureOrNull}');

      final identity = result.valueOrNull!;
      expect(identity.certificatePem, contains('BEGIN CERTIFICATE'));
      expect(identity.privateKeyPem, contains('EC PRIVATE KEY'));
      expect(identity.deviceId.length, 52);
      expect(
        identity.deviceId,
        DeviceFingerprint.fromCertificatePem(identity.certificatePem),
        reason: 'the device id must be derived from the certificate',
      );
    });

    testWidgets('the identity actually persists in the keystore', (_) async {
      // The real assertion. A store that silently fails to write still passes
      // the test above, because the in-memory value is returned either way.
      final first = await StoredDeviceIdentityService(
        store: store,
        commonName: info.certificateCommonName,
      ).getOrCreate();

      // A fresh service over a fresh store handle simulates relaunching.
      final second = await StoredDeviceIdentityService(
        store: FlutterSecureKeyValueStore(),
        commonName: info.certificateCommonName,
      ).getOrCreate();

      expect(first.isOk && second.isOk, isTrue);
      expect(
        second.valueOrNull!.deviceId,
        first.valueOrNull!.deviceId,
        reason: 'identity did not survive — the keychain write did not persist, '
            'which would silently unpair every device on every launch',
      );
    });

    testWidgets('reset produces a genuinely different identity', (_) async {
      final service = StoredDeviceIdentityService(
        store: store,
        commonName: info.certificateCommonName,
      );

      final before = (await service.getOrCreate()).valueOrNull!;
      await service.reset();
      final after = (await StoredDeviceIdentityService(
        store: store,
        commonName: info.certificateCommonName,
      ).getOrCreate())
          .valueOrNull!;

      expect(after.deviceId, isNot(before.deviceId));
    });
  });
}
