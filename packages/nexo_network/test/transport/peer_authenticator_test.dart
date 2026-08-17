import 'package:nexo_domain/nexo_domain.dart';
import 'package:nexo_network/nexo_network.dart';
import 'package:nexo_security/nexo_security.dart';
import 'package:test/test.dart';

void main() {
  late DeviceIdentity paired;
  late DeviceIdentity revoked;
  late DeviceIdentity stranger;

  setUpAll(() {
    paired = IdentityFactory.generate(commonName: 'nexo-paired');
    revoked = IdentityFactory.generate(commonName: 'nexo-revoked');
    stranger = IdentityFactory.generate(commonName: 'nexo-stranger');
  });

  PairedDevice device(DeviceIdentity identity, {DateTime? revokedAt}) =>
      PairedDevice(
        deviceId: identity.deviceId,
        name: 'device',
        platform: DevicePlatform.android,
        certificatePem: identity.certificatePem,
        pairedAt: DateTime.utc(2026, 8, 17),
        revokedAt: revokedAt,
      );

  late PeerAuthenticator authenticator;

  setUp(() {
    authenticator = PeerAuthenticator(
      PeerTrustBundle([
        device(paired),
        device(revoked, revokedAt: DateTime.utc(2026, 8, 17, 13)),
      ]),
    );
  });

  List<int> der(DeviceIdentity identity) =>
      DeviceFingerprint.pemToDer(identity.certificatePem);

  test('resolves a paired peer from its certificate', () {
    final peer = authenticator.authenticateDer(der(paired));

    expect(peer?.deviceId, paired.deviceId);
  });

  // This is the one that matters. Dart's HttpServer cannot require a client
  // certificate during the handshake, so an anonymous client reaches the request
  // handler with a null certificate and the happy path looks identical either
  // way. See spike finding F6.
  test('rejects a null certificate', () {
    expect(authenticator.authenticateDer(null), isNull);
  });

  test('rejects a certificate that is not in the trust bundle', () {
    expect(authenticator.authenticateDer(der(stranger)), isNull);
  });

  test('rejects a revoked peer', () {
    expect(authenticator.authenticateDer(der(revoked)), isNull);
  });

  test('rejects an empty certificate', () {
    expect(authenticator.authenticateDer(const []), isNull);
  });

  test('an empty trust bundle authenticates nobody', () {
    final empty = PeerAuthenticator(PeerTrustBundle(const []));

    expect(empty.authenticateDer(der(paired)), isNull);
    expect(empty.authenticateDer(null), isNull);
  });

  test('a rebuilt bundle takes effect immediately, which is what makes '
      'revocation real', () {
    expect(authenticator.authenticateDer(der(paired)), isNotNull);

    authenticator.bundle = PeerTrustBundle([
      device(paired, revokedAt: DateTime.utc(2026, 8, 17, 14)),
    ]);

    expect(authenticator.authenticateDer(der(paired)), isNull);
  });
}
