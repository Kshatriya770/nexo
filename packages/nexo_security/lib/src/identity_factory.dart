import 'package:basic_utils/basic_utils.dart';
import 'package:nexo_domain/nexo_domain.dart';
import 'package:pointycastle/export.dart' as pc;

import 'device_fingerprint.dart';

/// Mints a device's long-lived cryptographic identity.
///
/// The recipe here is not arbitrary — every element was verified against
/// BoringSSL in the X.509 generation spike. Changing any of it requires
/// re-running `spikes/dart_certgen`.
abstract final class IdentityFactory {
  /// P-256. **Not Ed25519**: `dart:io`'s TLS stack cannot use Ed25519
  /// certificates (dart-lang/sdk#51011), and Nexo needs both ends to verify the
  /// peer's certificate.
  static const curve = 'prime256v1';

  /// Ten years. A device identity is replaced by re-pairing, not by expiry, and
  /// a certificate that silently expires would break pairing in a way that
  /// looks like a network fault.
  static const validityDays = 3650;

  /// Creates a fresh identity. Pure computation; persistence is the caller's job.
  static DeviceIdentity generate({required String commonName}) {
    final pair = CryptoUtils.generateEcKeyPair(curve: curve);
    final privateKey = pair.privateKey as pc.ECPrivateKey;
    final publicKey = pair.publicKey as pc.ECPublicKey;

    final csr = X509Utils.generateEccCsrPem(
      {'CN': commonName},
      privateKey,
      publicKey,
    );

    final certificatePem = X509Utils.generateSelfSignedCertificate(
      privateKey,
      csr,
      validityDays,
      // REQUIRED. A self-signed certificate without CA:TRUE cannot act as a
      // trust anchor on the peer, and the failure surfaces as an unrelated
      // handshake error. See mTLS spike finding F4.
      cA: true,
      // The library default is '1' for every certificate ever generated.
      serialNumber: _serialNumber(),
    );

    return DeviceIdentity(
      deviceId: DeviceFingerprint.fromCertificatePem(certificatePem),
      certificatePem: certificatePem,
      // SEC1 '-----BEGIN EC PRIVATE KEY-----'. SecurityContext accepts this
      // directly; no PKCS#8 conversion is needed.
      privateKeyPem: CryptoUtils.encodeEcPrivateKeyToPem(privateKey),
    );
  }

  static String _serialNumber() =>
      DateTime.now().toUtc().microsecondsSinceEpoch.toString();
}
