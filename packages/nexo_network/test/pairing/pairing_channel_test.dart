import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_domain/nexo_domain.dart';
import 'package:nexo_network/nexo_network.dart';
import 'package:nexo_security/nexo_security.dart';
import 'package:test/test.dart';

void main() {
  // Real ECDSA P-256 identities, minted exactly as a real device mints its own.
  // Generating them is slow enough to be worth doing once, and there is no
  // useful fake: the whole point is that BoringSSL accepts these certificates.
  late DeviceIdentity hostIdentity;
  late DeviceIdentity joinerIdentity;

  setUpAll(() {
    hostIdentity = IdentityFactory.generate(commonName: 'nexo-mac');
    joinerIdentity = IdentityFactory.generate(commonName: 'nexo-android');
  });

  late FakeClock hostClock;
  late FakeClock joinerClock;
  late TlsPairingChannel host;
  late TlsPairingChannel joiner;

  setUp(() {
    hostClock = FakeClock(DateTime.utc(2026, 8, 17, 12));
    joinerClock = FakeClock(DateTime.utc(2026, 8, 17, 12));

    host = TlsPairingChannel(
      identity: hostIdentity,
      deviceName: "Saurabh's MacBook",
      platform: DevicePlatform.macos,
      clock: hostClock,
      // Port 0 so tests never collide with a real Nexo on the machine.
      port: 0,
      localAddresses: () async => ['127.0.0.1'],
    );
    joiner = TlsPairingChannel(
      identity: joinerIdentity,
      deviceName: 'Pixel 10 Pro XL',
      platform: DevicePlatform.android,
      clock: joinerClock,
      port: 0,
      localAddresses: () async => ['127.0.0.1'],
    );
  });

  tearDown(() async {
    await host.cancelHosting();
    await joiner.cancelHosting();
  });

  Future<PairingInvitation> openWindow({
    Duration validity = const Duration(seconds: 120),
  }) async {
    final result = await host.host(validity: validity);
    expect(
      result.failureOrNull,
      isNull,
      reason: 'the host could not open a pairing window',
    );
    return result.valueOrNull!;
  }

  group('happy path', () {
    test('establishes mutual trust and both sides agree on the SAS', () async {
      final completion = host.completions.first;
      final invitation = await openWindow();

      final joined = await joiner.join(invitation);

      expect(joined.failureOrNull, isNull);
      final joinerView = joined.valueOrNull!;
      final hostView = await completion.timeout(const Duration(seconds: 5));

      // Each side ends up holding the other's real certificate.
      expect(joinerView.peer.deviceId, hostIdentity.deviceId);
      expect(joinerView.peer.certificatePem, hostIdentity.certificatePem);
      expect(hostView.peer.deviceId, joinerIdentity.deviceId);
      expect(hostView.peer.certificatePem, joinerIdentity.certificatePem);

      expect(joinerView.shortAuthString, hostView.shortAuthString);
    });

    test(
      'names come from the authenticated channel, not from the QR',
      () async {
        final completion = host.completions.first;
        final invitation = await openWindow();
        final lying = PairingInvitation(
          version: invitation.version,
          hostDeviceId: invitation.hostDeviceId,
          hostName: 'Definitely Not A MacBook',
          hostPlatform: DevicePlatform.windows,
          addresses: invitation.addresses,
          port: invitation.port,
          token: invitation.token,
          expiresAt: invitation.expiresAt,
        );

        final joined = await joiner.join(lying);

        expect(joined.valueOrNull!.peer.name, "Saurabh's MacBook");
        expect(joined.valueOrNull!.peer.platform, DevicePlatform.macos);
        expect((await completion).peer.name, 'Pixel 10 Pro XL');
        expect((await completion).peer.platform, DevicePlatform.android);
      },
    );

    test(
      'records when the pairing happened, from the injected clock',
      () async {
        final invitation = await openWindow();

        final joined = await joiner.join(invitation);

        expect(joined.valueOrNull!.peer.pairedAt, joinerClock.now());
        expect(joined.valueOrNull!.peer.isRevoked, isFalse);
      },
    );
  });

  group('the joiner authenticates the host', () {
    test('refuses a host whose certificate does not match the QR', () async {
      final invitation = await openWindow();
      final impostor = PairingInvitation(
        version: invitation.version,
        // A structurally valid fingerprint belonging to somebody else.
        hostDeviceId: joinerIdentity.deviceId,
        hostName: invitation.hostName,
        hostPlatform: invitation.hostPlatform,
        addresses: invitation.addresses,
        port: invitation.port,
        token: invitation.token,
        expiresAt: invitation.expiresAt,
      );

      final joined = await joiner.join(impostor);

      expect(
        joined.failureOrNull?.code,
        FailureCode.pairingFingerprintMismatch,
      );
    });

    test('reports the mismatch in words a user can act on', () async {
      final invitation = await openWindow();
      final impostor = PairingInvitation(
        version: invitation.version,
        hostDeviceId: joinerIdentity.deviceId,
        hostName: invitation.hostName,
        hostPlatform: invitation.hostPlatform,
        addresses: invitation.addresses,
        port: invitation.port,
        token: invitation.token,
        expiresAt: invitation.expiresAt,
      );

      final joined = await joiner.join(impostor);

      expect(
        joined.failureOrNull?.message,
        'This is not the device in the QR code',
      );
    });

    test('aborts the handshake when the certificate served is not the pinned '
        'one, even if the body claims the right identity', () async {
      // The real man-in-the-middle: an attacker terminates TLS with its own
      // certificate and then hands back the genuine host's certificate, so
      // everything above the TLS layer looks correct. Only the pin catches this.
      final context = SecurityContext(withTrustedRoots: false)
        ..useCertificateChainBytes(utf8.encode(joinerIdentity.certificatePem))
        ..usePrivateKeyBytes(utf8.encode(joinerIdentity.privateKeyPem));
      final mitm = await HttpServer.bindSecure(
        InternetAddress.loopbackIPv4,
        0,
        context,
        requestClientCertificate: false,
      );
      addTearDown(() => mitm.close(force: true));

      unawaited(
        mitm
            .forEach((request) async {
              await request.drain<void>();
              request.response
                ..statusCode = HttpStatus.ok
                ..headers.contentType = ContentType.json
                ..write(
                  jsonEncode({
                    'cert':
                        hostIdentity.certificatePem, // the genuine host's cert
                    'name': "Saurabh's MacBook",
                    'plat': 'MACOS',
                    'sas': 'AAAAAA',
                  }),
                );
              await request.response.close();
            })
            .catchError((Object _) {}),
      );

      final joined = await joiner.join(
        PairingInvitation(
          version: PairingInvitation.currentVersion,
          hostDeviceId: hostIdentity.deviceId,
          hostName: 'Host',
          hostPlatform: DevicePlatform.macos,
          addresses: const ['127.0.0.1'],
          port: mitm.port,
          token: 'irrelevant',
          expiresAt: joinerClock.now().add(const Duration(seconds: 120)),
        ),
      );

      expect(
        joined.failureOrNull?.code,
        FailureCode.pairingFingerprintMismatch,
      );
    });

    test('refuses a host that hands over a different certificate than the one '
        'it authenticated with', () async {
      // A host that passes the pin, then puts somebody else's certificate in the
      // response body, would poison the joiner's trust bundle with a device it
      // never actually authenticated. Built with a real listener because the
      // whole point is what happens at the TLS layer.
      final context = SecurityContext(withTrustedRoots: false)
        ..useCertificateChainBytes(utf8.encode(hostIdentity.certificatePem))
        ..usePrivateKeyBytes(utf8.encode(hostIdentity.privateKeyPem));
      final rogue = await HttpServer.bindSecure(
        InternetAddress.loopbackIPv4,
        0,
        context,
        requestClientCertificate: false,
      );
      addTearDown(() => rogue.close(force: true));

      unawaited(
        rogue.first.then((request) async {
          await request.drain<void>();
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(
              jsonEncode({
                'cert': joinerIdentity.certificatePem, // not the cert it served
                'name': 'Impostor',
                'plat': 'MACOS',
                'sas': 'AAAAAA',
              }),
            );
          await request.response.close();
        }),
      );

      final joined = await joiner.join(
        PairingInvitation(
          version: PairingInvitation.currentVersion,
          hostDeviceId: hostIdentity.deviceId,
          hostName: 'Host',
          hostPlatform: DevicePlatform.macos,
          addresses: const ['127.0.0.1'],
          port: rogue.port,
          token: 'irrelevant',
          expiresAt: joinerClock.now().add(const Duration(seconds: 120)),
        ),
      );

      expect(
        joined.failureOrNull?.code,
        FailureCode.pairingFingerprintMismatch,
      );
    });
  });

  group('the host authenticates the joiner', () {
    test('refuses a token that is not the one in the QR', () async {
      final invitation = await openWindow();
      final wrongToken = PairingInvitation(
        version: invitation.version,
        hostDeviceId: invitation.hostDeviceId,
        hostName: invitation.hostName,
        hostPlatform: invitation.hostPlatform,
        addresses: invitation.addresses,
        port: invitation.port,
        token: base64Url.encode(List<int>.filled(32, 7)),
        expiresAt: invitation.expiresAt,
      );

      final joined = await joiner.join(wrongToken);

      expect(joined.failureOrNull?.code, FailureCode.pairingTokenInvalid);
    });

    test('refuses a token the host considers expired', () async {
      final invitation = await openWindow();
      // Only the host's clock moves, so the joiner still believes the token is
      // live and actually sends it — which is what puts the host's gate under
      // test rather than the joiner's pre-check.
      hostClock.advance(const Duration(seconds: 121));

      final joined = await joiner.join(invitation);

      expect(joined.failureOrNull?.code, FailureCode.pairingTokenExpired);
    });

    test('does not emit a completion when the token is refused', () async {
      final completions = <PairingResult>[];
      final subscription = host.completions.listen(completions.add);
      addTearDown(subscription.cancel);
      final invitation = await openWindow();

      await joiner.join(
        PairingInvitation(
          version: invitation.version,
          hostDeviceId: invitation.hostDeviceId,
          hostName: invitation.hostName,
          hostPlatform: invitation.hostPlatform,
          addresses: invitation.addresses,
          port: invitation.port,
          token: base64Url.encode(List<int>.filled(32, 7)),
          expiresAt: invitation.expiresAt,
        ),
      );
      await pumpEventQueue();

      expect(completions, isEmpty);
    });
  });

  group('the pairing window closes', () {
    test(
      'after a successful claim, so the QR cannot be redeemed twice',
      () async {
        final invitation = await openWindow();
        expect((await joiner.join(invitation)).failureOrNull, isNull);

        final second = await joiner.join(invitation);

        expect(second.failureOrNull?.code, FailureCode.peerUnreachable);
      },
    );

    test('when hosting is cancelled', () async {
      final invitation = await openWindow();

      await host.cancelHosting();

      expect(
        (await joiner.join(invitation)).failureOrNull?.code,
        FailureCode.peerUnreachable,
      );
    });

    test('when the validity window elapses', () async {
      final invitation = await openWindow(
        validity: const Duration(milliseconds: 150),
      );

      await Future<void>.delayed(const Duration(milliseconds: 300));

      expect(
        (await joiner.join(invitation)).failureOrNull?.code,
        FailureCode.peerUnreachable,
      );
    });
  });

  group('the joiner refuses before connecting', () {
    test('when the invitation has already expired on its own clock', () async {
      final invitation = await openWindow();
      joinerClock.advance(const Duration(seconds: 121));

      final joined = await joiner.join(invitation);

      expect(joined.failureOrNull?.code, FailureCode.pairingTokenExpired);
    });

    test('when no address in the invitation is reachable', () async {
      await openWindow();

      final joined = await joiner.join(
        PairingInvitation(
          version: PairingInvitation.currentVersion,
          hostDeviceId: hostIdentity.deviceId,
          hostName: 'Host',
          hostPlatform: DevicePlatform.macos,
          // Link-local addresses lose their scope id in Dart and are unusable.
          addresses: const ['fe80::1c2d'],
          port: 53319,
          token: 'irrelevant',
          expiresAt: joinerClock.now().add(const Duration(seconds: 120)),
        ),
      );

      expect(joined.failureOrNull?.code, FailureCode.peerUnreachable);
    });
  });

  test('the invitation carries the port the listener actually bound', () async {
    final invitation = await openWindow();

    expect(invitation.port, greaterThan(0));
    expect(invitation.hostDeviceId, hostIdentity.deviceId);
    expect(invitation.addresses, ['127.0.0.1']);
  });
}
