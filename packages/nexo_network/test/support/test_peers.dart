import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_domain/nexo_domain.dart';
import 'package:nexo_network/nexo_network.dart';
import 'package:nexo_security/nexo_security.dart';

/// A real in-memory trust provider.
///
/// Not a mock: it is the same shape the Data Agent's repository-backed
/// implementation will have, and the transport genuinely rebuilds its listener
/// when [update] fires — which is the behaviour under test.
final class MutableTrustProvider implements PeerTrustProvider {
  MutableTrustProvider([List<PairedDevice> peers = const []]) : _peers = peers;

  List<PairedDevice> _peers;
  final StreamController<void> _changes = StreamController<void>.broadcast();

  @override
  Future<List<PairedDevice>> trustedPeers() async => _peers;

  @override
  Stream<void> get changes => _changes.stream;

  void update(List<PairedDevice> peers) {
    _peers = peers;
    _changes.add(null);
  }

  Future<void> close() => _changes.close();
}

/// Resolves peers to a fixed loopback address, standing in for discovery.
///
/// The production wiring is the same shape: discovery is only ever an address
/// hint, and the transport must work when it is replaced by a manual address.
final class FixedAddressResolver implements PeerAddressResolver {
  FixedAddressResolver(this._port, {String address = '127.0.0.1'})
    : _address = address;

  final int _port;
  final String _address;

  @override
  Future<Result<DiscoveredDevice>> resolve(
    String deviceId, {
    Duration timeout = const Duration(seconds: 5),
  }) async => Ok(
    DiscoveredDevice(
      deviceId: deviceId,
      addresses: [_address],
      port: _port,
      seenAt: DateTime.now().toUtc(),
    ),
  );
}

PairedDevice pairedDeviceFor(
  DeviceIdentity identity, {
  String name = 'peer',
  DevicePlatform platform = DevicePlatform.android,
  DateTime? revokedAt,
}) => PairedDevice(
  deviceId: identity.deviceId,
  name: name,
  platform: platform,
  certificatePem: identity.certificatePem,
  pairedAt: DateTime.utc(2026, 8, 17),
  revokedAt: revokedAt,
);

Transfer textTransfer({
  required String id,
  required String senderDeviceId,
  required String receiverDeviceId,
  required List<int> payload,
  TransferType type = TransferType.file,
  bool declareSize = true,
  bool declareChecksum = true,
  String fileName = 'notes.txt',
}) => Transfer(
  id: id,
  senderDeviceId: senderDeviceId,
  receiverDeviceId: receiverDeviceId,
  type: type,
  status: TransferStatus.connecting,
  transport: TransportType.localP2p,
  sizeBytes: declareSize ? payload.length : -1,
  checksum: declareChecksum
      ? Checksum.sha256(sha256.convert(payload).toString())
      : null,
  metadata: TransferMetadata(fileName: fileName, mimeType: 'text/plain'),
  createdAt: DateTime.utc(2026, 8, 17),
);

/// An HTTPS client that presents [identity] as its client certificate, or none
/// at all when [identity] is null.
///
/// The null case is the whole reason this helper exists: Dart cannot refuse a
/// certificate-less client during the handshake, so the only way to prove the
/// application gate works is to actually be that client.
HttpClient clientFor(DeviceIdentity? identity, {String? pinnedFingerprint}) {
  final context = SecurityContext(withTrustedRoots: false)
    ..minimumTlsProtocolVersion = TlsProtocolVersion.tls1_3;
  if (identity != null) {
    context
      ..useCertificateChainBytes(utf8.encode(identity.certificatePem))
      ..usePrivateKeyBytes(utf8.encode(identity.privateKeyPem));
  }

  return HttpClient(context: context)
    ..connectionTimeout = const Duration(seconds: 5)
    ..badCertificateCallback = (certificate, host, port) {
      if (pinnedFingerprint == null) return true;
      return DeviceFingerprint.fromCertificateDer(certificate.der) ==
          pinnedFingerprint;
    };
}
