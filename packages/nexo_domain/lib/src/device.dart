import 'enums.dart';

/// A device the user has paired with.
///
/// [certificatePem] is the source of truth for identity: [deviceId] is derived
/// from it. They are stored together and must never drift apart — see
/// [PairedDevice.new] for the invariant.
final class PairedDevice {
  const PairedDevice({
    required this.deviceId,
    required this.name,
    required this.platform,
    required this.certificatePem,
    required this.pairedAt,
    this.lastSeenAt,
    this.revokedAt,
  });

  /// Base32 of SHA-256 over the certificate DER. See the pairing protocol.
  final String deviceId;

  /// User-facing name, learned over the authenticated pairing channel — never
  /// from an unauthenticated LAN announcement.
  final String name;

  final DevicePlatform platform;

  /// The peer's self-signed certificate. This is what goes into the TLS trust
  /// bundle; without it the device cannot be authenticated at all.
  final String certificatePem;

  final DateTime pairedAt;
  final DateTime? lastSeenAt;
  final DateTime? revokedAt;

  bool get isRevoked => revokedAt != null;

  /// Only non-revoked devices belong in the TLS trust bundle. Revocation is
  /// enforced at the transport layer, not merely hidden in the UI (ADR-002).
  bool get isTrusted => !isRevoked;

  PairedDevice copyWith({
    String? name,
    DateTime? lastSeenAt,
    DateTime? revokedAt,
  }) {
    return PairedDevice(
      deviceId: deviceId,
      name: name ?? this.name,
      platform: platform,
      certificatePem: certificatePem,
      pairedAt: pairedAt,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
      revokedAt: revokedAt ?? this.revokedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PairedDevice && other.deviceId == deviceId;

  @override
  int get hashCode => deviceId.hashCode;

  @override
  String toString() => 'PairedDevice($deviceId, $name, ${platform.wire})';
}

/// A device observed on the local network right now.
///
/// Discovery is **unauthenticated** — anything on the LAN can claim any
/// [deviceId]. This type therefore carries no trust and no user-facing name; it
/// is only a hint about where to attempt a connection. Authentication happens
/// during the TLS handshake, where spoofing gains nothing.
final class DiscoveredDevice {
  const DiscoveredDevice({
    required this.deviceId,
    required this.addresses,
    required this.port,
    required this.seenAt,
  });

  final String deviceId;
  final List<String> addresses;
  final int port;
  final DateTime seenAt;

  @override
  String toString() =>
      'DiscoveredDevice($deviceId, ${addresses.join(",")}:$port)';
}

/// This device's own identity.
final class DeviceIdentity {
  const DeviceIdentity({
    required this.deviceId,
    required this.certificatePem,
    required this.privateKeyPem,
  });

  final String deviceId;
  final String certificatePem;

  /// PKCS#8 PEM. Must be exportable because `dart:io`'s `SecurityContext`
  /// requires raw bytes, which is why it cannot be hardware-backed (ADR-005).
  final String privateKeyPem;

  /// Deliberately omits the private key so an accidental log or crash report
  /// cannot leak it.
  @override
  String toString() => 'DeviceIdentity($deviceId)';
}
