import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Derives and formats Nexo device identifiers.
///
/// A device id is `base32(SHA-256(certificate DER))` — the same construction
/// Syncthing uses. The certificate *is* the identity, so the id cannot drift
/// away from the key material it names.
///
/// Base32 (RFC 4648, uppercase, unpadded) rather than hex because it is ~20%
/// shorter for the same entropy and avoids the visually ambiguous lowercase
/// forms, which matters when a fingerprint is shown to a human for comparison.
abstract final class DeviceFingerprint {
  static const _alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

  /// Computes the device id from a DER-encoded certificate.
  static String fromCertificateDer(List<int> der) =>
      encodeBase32(sha256.convert(der).bytes);

  /// Computes the device id from a PEM-encoded certificate.
  ///
  /// Throws [FormatException] if [pem] does not contain a certificate block.
  static String fromCertificatePem(String pem) =>
      fromCertificateDer(pemToDer(pem));

  /// Extracts DER bytes from a PEM certificate block.
  static Uint8List pemToDer(String pem) {
    const begin = '-----BEGIN CERTIFICATE-----';
    const end = '-----END CERTIFICATE-----';

    final start = pem.indexOf(begin);
    final stop = pem.indexOf(end);
    if (start < 0 || stop < 0 || stop <= start) {
      throw const FormatException('Not a PEM certificate');
    }

    final body = pem
        .substring(start + begin.length, stop)
        .replaceAll(RegExp(r'\s'), '');
    return base64.decode(body);
  }

  /// RFC 4648 base32, uppercase, no padding.
  static String encodeBase32(List<int> bytes) {
    final out = StringBuffer();
    var buffer = 0;
    var bitsLeft = 0;

    for (final byte in bytes) {
      buffer = (buffer << 8) | (byte & 0xFF);
      bitsLeft += 8;
      while (bitsLeft >= 5) {
        out.write(_alphabet[(buffer >> (bitsLeft - 5)) & 0x1F]);
        bitsLeft -= 5;
      }
    }
    if (bitsLeft > 0) {
      out.write(_alphabet[(buffer << (5 - bitsLeft)) & 0x1F]);
    }
    return out.toString();
  }

  /// Groups a device id for display: `ABCDEFG-HIJKLMN-...`.
  ///
  /// Only ever used for presentation and human comparison. Never parse a
  /// grouped id — call [ungroup] first.
  static String group(String deviceId, {int groupSize = 7}) {
    final parts = <String>[];
    for (var i = 0; i < deviceId.length; i += groupSize) {
      parts.add(deviceId.substring(
          i, i + groupSize > deviceId.length ? deviceId.length : i + groupSize));
    }
    return parts.join('-');
  }

  static String ungroup(String grouped) => grouped.replaceAll('-', '');

  /// A short, human-comparable prefix for UI where the full id would be noise.
  ///
  /// **Never use this for an authentication decision.** A truncated fingerprint
  /// is not collision-resistant; compare full ids in code.
  static String shortForm(String deviceId) => deviceId.substring(0, 7);
}
