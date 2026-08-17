import 'dart:convert';

import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_domain/nexo_domain.dart';

/// The payload a host encodes into its QR code, per the pairing protocol.
///
/// Everything here except [token] is public information. [hostDeviceId] is the
/// host's certificate fingerprint and is what makes a man-in-the-middle
/// impossible: the joiner pins it during the TLS handshake, so an impostor
/// would have to produce a certificate it does not have the private key for.
///
/// [hostName] and [hostPlatform] are **display only** and must never influence a
/// security decision — a QR can say anything.
final class PairingInvitation {
  const PairingInvitation({
    required this.version,
    required this.hostDeviceId,
    required this.hostName,
    required this.hostPlatform,
    required this.addresses,
    required this.port,
    required this.token,
    required this.expiresAt,
  });

  /// Payload version. A joiner that does not recognise it refuses and says why,
  /// rather than guessing at fields it does not understand.
  static const currentVersion = 1;

  final int version;
  final String hostDeviceId;
  final String hostName;
  final DevicePlatform hostPlatform;

  /// Connection hints only. Discovery can find the host without these, and a
  /// host behind a changed IP is a normal case rather than an error.
  final List<String> addresses;
  final int port;

  /// Single-use pairing token, base64url. Ephemeral and uncorrelated with any
  /// long-lived key — see the protocol's note on the PRD's "no secrets in the
  /// QR" rule.
  final String token;

  final DateTime expiresAt;

  bool isExpiredAt(DateTime now) => !now.isBefore(expiresAt);

  String encode() => base64Url.encode(
    utf8.encode(
      jsonEncode({
        'v': version,
        'fp': hostDeviceId,
        'name': hostName,
        'plat': hostPlatform.wire,
        'addr': addresses,
        'port': port,
        'tok': token,
        // Seconds, not milliseconds: a QR code's capacity is worth conserving
        // and 120-second expiry needs no finer resolution.
        'exp': expiresAt.millisecondsSinceEpoch ~/ 1000,
      }),
    ),
  );

  /// Parses a scanned QR payload.
  ///
  /// Every malformed-input path returns [FailureCode.pairingPayloadUnsupported]
  /// rather than throwing: a camera pointed at an arbitrary QR code is an
  /// expected outcome, not a programming error.
  static Result<PairingInvitation> decode(String payload) {
    Map<String, Object?> json;
    try {
      final decoded = jsonDecode(utf8.decode(base64Url.decode(payload)));
      if (decoded is! Map<String, Object?>) {
        return _unsupported('not an object');
      }
      json = decoded;
    } on Object {
      return _unsupported('not a Nexo pairing code');
    }

    final version = json['v'];
    if (version is! int) return _unsupported('missing version');
    if (version != currentVersion) {
      return _unsupported('payload version $version is not supported');
    }

    final fingerprint = json['fp'];
    final name = json['name'];
    final platform = json['plat'];
    final port = json['port'];
    final token = json['tok'];
    final expiry = json['exp'];
    final addresses = json['addr'];

    if (fingerprint is! String ||
        name is! String ||
        platform is! String ||
        port is! int ||
        token is! String ||
        expiry is! int ||
        addresses is! List) {
      return _unsupported('malformed payload');
    }

    return Ok(
      PairingInvitation(
        version: version,
        hostDeviceId: fingerprint,
        hostName: name,
        hostPlatform: DevicePlatform.fromWire(platform),
        addresses: addresses.whereType<String>().toList(growable: false),
        port: port,
        token: token,
        expiresAt: DateTime.fromMillisecondsSinceEpoch(
          expiry * 1000,
          isUtc: true,
        ),
      ),
    );
  }

  static Result<PairingInvitation> _unsupported(String why) => Err(
    NexoFailure(
      code: FailureCode.pairingPayloadUnsupported,
      message: 'Cannot read this pairing code: $why',
    ),
  );

  /// Deliberately omits [token] so a log line or crash report cannot leak it.
  @override
  String toString() =>
      'PairingInvitation(v$version, $hostDeviceId, $hostName, port $port)';
}
