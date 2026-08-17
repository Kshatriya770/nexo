import 'dart:convert';
import 'dart:typed_data';

import 'package:nexo_domain/nexo_domain.dart';

import 'device_fingerprint.dart';

/// The set of peers this device will complete a TLS handshake with.
///
/// Trust anchors are fixed when a `SecurityContext` is constructed (mTLS spike
/// finding F3), so this type is immutable. Pairing or revoking a device produces
/// a *new* bundle, and the transport must rebuild its listener. That constraint
/// is what makes revocation actually effective rather than cosmetic: a revoked
/// peer fails at the TLS layer, not merely in the UI.
final class PeerTrustBundle {
  PeerTrustBundle(List<PairedDevice> devices)
      : _byFingerprint = {
          for (final d in devices.where((d) => d.isTrusted)) d.deviceId: d,
        };

  final Map<String, PairedDevice> _byFingerprint;

  bool get isEmpty => _byFingerprint.isEmpty;
  int get length => _byFingerprint.length;
  Iterable<PairedDevice> get devices => _byFingerprint.values;

  /// Concatenated PEM of every trusted peer, for
  /// `SecurityContext.setTrustedCertificatesBytes` and
  /// `setClientAuthoritiesBytes`.
  ///
  /// Returns null when empty — a `SecurityContext` cannot be given an empty
  /// trust store, and callers must handle "no peers paired yet" explicitly
  /// rather than binding a listener nobody can connect to.
  Uint8List? toPemBundle() {
    if (isEmpty) return null;
    return Uint8List.fromList(
      utf8.encode(_byFingerprint.values.map((d) => d.certificatePem).join('\n')),
    );
  }

  /// Resolves a peer from the certificate presented during a handshake.
  ///
  /// Returns null when the certificate is unknown or revoked. Callers MUST
  /// treat null as "reject the connection" — see the authentication gate in the
  /// transfer protocol.
  PairedDevice? resolve(List<int> peerCertificateDer) =>
      _byFingerprint[DeviceFingerprint.fromCertificateDer(peerCertificateDer)];

  bool trusts(String deviceId) => _byFingerprint.containsKey(deviceId);
}
