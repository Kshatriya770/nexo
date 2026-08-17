import 'dart:convert';

import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_domain/nexo_domain.dart';
import 'package:nexo_network/nexo_network.dart';
import 'package:test/test.dart';

void main() {
  final invitation = PairingInvitation(
    version: PairingInvitation.currentVersion,
    hostDeviceId: 'MFZWI3DBONSGYYLTMRWGC43ENRQXGZDM',
    hostName: "Saurabh's MacBook",
    hostPlatform: DevicePlatform.macos,
    addresses: const ['192.168.1.24'],
    port: 53319,
    token: 'dG9rZW4tYnl0ZXMtZ28taGVyZQ',
    expiresAt: DateTime.utc(2026, 8, 17, 12),
  );

  group('encode/decode', () {
    test('round-trips every field', () {
      final decoded = PairingInvitation.decode(invitation.encode());

      expect(decoded, isA<Ok<PairingInvitation>>());
      final value = decoded.valueOrNull!;
      expect(value.hostDeviceId, invitation.hostDeviceId);
      expect(value.hostName, invitation.hostName);
      expect(value.hostPlatform, DevicePlatform.macos);
      expect(value.addresses, ['192.168.1.24']);
      expect(value.port, 53319);
      expect(value.token, invitation.token);
      expect(value.expiresAt, invitation.expiresAt);
    });

    test('encodes to the compact field names the protocol specifies', () {
      final json = jsonDecode(
        utf8.decode(base64Url.decode(invitation.encode())),
      ) as Map<String, Object?>;

      expect(json.keys.toSet(), {
        'v',
        'fp',
        'name',
        'plat',
        'addr',
        'port',
        'tok',
        'exp',
      });
      // Unix *seconds*, not milliseconds: 2026-08-17T12:00:00Z.
      expect(json['exp'], 1786968000);
    });

    test('refuses a payload from a future protocol version', () {
      final future = base64Url.encode(
        utf8.encode(
          jsonEncode({
            'v': PairingInvitation.currentVersion + 1,
            'fp': invitation.hostDeviceId,
            'name': 'x',
            'plat': 'MACOS',
            'addr': <String>[],
            'port': 1,
            'tok': 't',
            'exp': 1,
          }),
        ),
      );

      final decoded = PairingInvitation.decode(future);

      expect(
        decoded.failureOrNull?.code,
        FailureCode.pairingPayloadUnsupported,
      );
    });

    test('refuses a payload that is not base64url JSON', () {
      final decoded = PairingInvitation.decode('not a qr payload');

      expect(
        decoded.failureOrNull?.code,
        FailureCode.pairingPayloadUnsupported,
      );
    });

    test('refuses a payload missing a required field', () {
      final incomplete = base64Url.encode(
        utf8.encode(
          jsonEncode({
            'v': PairingInvitation.currentVersion,
            'fp': invitation.hostDeviceId,
            'port': 53319,
          }),
        ),
      );

      final decoded = PairingInvitation.decode(incomplete);

      expect(
        decoded.failureOrNull?.code,
        FailureCode.pairingPayloadUnsupported,
      );
    });

    test('an unknown platform decodes as unknown rather than failing', () {
      final payload = base64Url.encode(
        utf8.encode(
          jsonEncode({
            'v': PairingInvitation.currentVersion,
            'fp': invitation.hostDeviceId,
            'name': 'Someone\'s Fridge',
            'plat': 'FRIDGEOS',
            'addr': <String>[],
            'port': 1,
            'tok': 't',
            'exp': 1,
          }),
        ),
      );

      expect(
        PairingInvitation.decode(payload).valueOrNull?.hostPlatform,
        DevicePlatform.unknown,
      );
    });
  });

  group('expiry', () {
    test('is expired once the clock passes exp', () {
      expect(
        invitation.isExpiredAt(DateTime.utc(2026, 8, 17, 11, 59, 59)),
        isFalse,
      );
      expect(invitation.isExpiredAt(DateTime.utc(2026, 8, 17, 12)), isTrue);
      expect(
        invitation.isExpiredAt(DateTime.utc(2026, 8, 17, 12, 0, 1)),
        isTrue,
      );
    });
  });

  test('toString does not leak the token', () {
    expect(invitation.toString(), isNot(contains(invitation.token)));
  });
}
