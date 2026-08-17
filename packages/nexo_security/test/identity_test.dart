import 'dart:convert';

import 'package:nexo_domain/nexo_domain.dart';
import 'package:nexo_security/nexo_security.dart';
import 'package:test/test.dart';

void main() {
  group('DeviceFingerprint', () {
    test('base32 matches RFC 4648 test vectors', () {
      String enc(String s) => DeviceFingerprint.encodeBase32(utf8.encode(s));

      expect(enc(''), '');
      expect(enc('f'), 'MY');
      expect(enc('fo'), 'MZXQ');
      expect(enc('foo'), 'MZXW6');
      expect(enc('foob'), 'MZXW6YQ');
      expect(enc('fooba'), 'MZXW6YTB');
      expect(enc('foobar'), 'MZXW6YTBOI');
    });

    test('a 256-bit hash encodes to 52 characters', () {
      final id = DeviceFingerprint.fromCertificateDer(List.filled(64, 7));
      expect(id.length, 52);
      expect(RegExp(r'^[A-Z2-7]+$').hasMatch(id), isTrue);
    });

    test('different certificates produce different ids', () {
      final a = DeviceFingerprint.fromCertificateDer([1, 2, 3]);
      final b = DeviceFingerprint.fromCertificateDer([1, 2, 4]);
      expect(a, isNot(b));
    });

    test('grouping is reversible', () {
      final id = DeviceFingerprint.fromCertificateDer([9, 9, 9]);
      final grouped = DeviceFingerprint.group(id);

      expect(grouped, contains('-'));
      expect(DeviceFingerprint.ungroup(grouped), id);
    });

    test('rejects text that is not a PEM certificate', () {
      expect(() => DeviceFingerprint.fromCertificatePem('nonsense'),
          throwsFormatException);
    });
  });

  group('IdentityFactory', () {
    test('generates a usable identity whose id derives from its certificate',
        () {
      final identity = IdentityFactory.generate(commonName: 'nexo-test');

      expect(identity.certificatePem, contains('BEGIN CERTIFICATE'));
      expect(identity.privateKeyPem, contains('EC PRIVATE KEY'));
      expect(
        identity.deviceId,
        DeviceFingerprint.fromCertificatePem(identity.certificatePem),
        reason: 'the id must be derived, never stored independently',
      );
    });

    test('two devices never share an identity', () {
      final a = IdentityFactory.generate(commonName: 'nexo-a');
      final b = IdentityFactory.generate(commonName: 'nexo-b');
      expect(a.deviceId, isNot(b.deviceId));
    });

    test('does not leak the private key through toString', () {
      final identity = IdentityFactory.generate(commonName: 'nexo-test');
      expect(identity.toString(), isNot(contains('PRIVATE KEY')));
      expect(identity.toString(), contains(identity.deviceId));
    });
  });

  group('StoredDeviceIdentityService', () {
    late InMemorySecureKeyValueStore store;
    late StoredDeviceIdentityService service;

    setUp(() {
      store = InMemorySecureKeyValueStore();
      service = StoredDeviceIdentityService(
          store: store, commonName: 'nexo-test');
    });

    test('generates once and returns the same identity afterwards', () async {
      final first = await service.getOrCreate();
      final second = await service.getOrCreate();

      expect(first.isOk, isTrue);
      expect(first.valueOrNull!.deviceId, second.valueOrNull!.deviceId);
    });

    test('survives a restart by reloading from the store', () async {
      final original = (await service.getOrCreate()).valueOrNull!;

      // A new service over the same store simulates relaunching the app.
      final restarted = StoredDeviceIdentityService(
          store: store, commonName: 'nexo-test');
      final reloaded = (await restarted.getOrCreate()).valueOrNull!;

      expect(reloaded.deviceId, original.deviceId);
      expect(reloaded.privateKeyPem, original.privateKeyPem);
    });

    test('concurrent callers all observe one identity', () async {
      // Two generations racing would silently invalidate any pairing
      // established against the loser.
      final results = await Future.wait(
        List.generate(8, (_) => service.getOrCreate()),
      );

      final ids = results.map((r) => r.valueOrNull!.deviceId).toSet();
      expect(ids.length, 1);
    });

    test('regenerates when only half the identity survived', () async {
      await service.getOrCreate();
      await store.delete('nexo.identity.certificate');

      final recovered = StoredDeviceIdentityService(
          store: store, commonName: 'nexo-test');
      final result = await recovered.getOrCreate();

      expect(result.isOk, isTrue,
          reason: 'a torn write must not brick the device');
    });

    test('reset removes the identity entirely', () async {
      await service.getOrCreate();
      await service.reset();

      expect((await store.containsKey('nexo.identity.certificate')).valueOrNull,
          isFalse);
      expect((await store.containsKey('nexo.identity.private_key')).valueOrNull,
          isFalse);
    });
  });

  group('PeerTrustBundle', () {
    PairedDevice device(String name, {DateTime? revokedAt}) {
      final identity = IdentityFactory.generate(commonName: name);
      return PairedDevice(
        deviceId: identity.deviceId,
        name: name,
        platform: DevicePlatform.android,
        certificatePem: identity.certificatePem,
        pairedAt: DateTime.utc(2026, 8, 17),
        revokedAt: revokedAt,
      );
    }

    test('is null when nothing is paired', () {
      expect(PeerTrustBundle(const []).toPemBundle(), isNull,
          reason: 'a SecurityContext cannot take an empty trust store');
    });

    test('concatenates every trusted certificate', () {
      final bundle = PeerTrustBundle([device('a'), device('b')]);
      final pem = utf8.decode(bundle.toPemBundle()!);

      expect('BEGIN CERTIFICATE'.allMatches(pem).length, 2);
      expect(bundle.length, 2);
    });

    test('excludes revoked devices so revocation bites at the TLS layer', () {
      final revoked = device('gone', revokedAt: DateTime.utc(2026, 8, 17));
      final bundle = PeerTrustBundle([device('kept'), revoked]);

      expect(bundle.length, 1);
      expect(bundle.trusts(revoked.deviceId), isFalse);
    });

    test('resolves a peer from the certificate it presented', () {
      final peer = device('android');
      final bundle = PeerTrustBundle([peer]);
      final der = DeviceFingerprint.pemToDer(peer.certificatePem);

      expect(bundle.resolve(der)?.deviceId, peer.deviceId);
    });

    test('does not resolve a stranger', () {
      final bundle = PeerTrustBundle([device('known')]);
      final stranger = device('unknown');

      expect(
        bundle.resolve(DeviceFingerprint.pemToDer(stranger.certificatePem)),
        isNull,
        reason: 'null is what the transport turns into a rejected connection',
      );
    });
  });
}
