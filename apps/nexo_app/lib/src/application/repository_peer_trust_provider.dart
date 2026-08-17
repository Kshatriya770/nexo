import 'dart:async';

import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_data/nexo_data.dart';
import 'package:nexo_domain/nexo_domain.dart';
import 'package:nexo_security/nexo_security.dart';

/// Bridges the paired-device repository to the transport's trust source.
///
/// `nexo_network` must not depend on a database, and `nexo_data` must not know
/// what TLS is. This adapter is the only place the two meet for trust, and it
/// lives in the app layer for the same reason [PairingService] does.
///
/// The stream it exposes drives listener rebuilds, so it must fire **only** on
/// changes that actually alter trust. `watchActive()` is already filtered on
/// the trust projection — the ordered `(deviceId, certificatePem)` list — so a
/// `lastSeenAt` heartbeat does not reach it. That filtering is load-bearing:
/// without it every heartbeat would rebuild the `SecurityContext` and drop
/// every in-flight transfer with it.
final class RepositoryPeerTrustProvider implements PeerTrustProvider {
  RepositoryPeerTrustProvider(this._devices);

  final PairedDeviceRepository _devices;

  @override
  Future<List<PairedDevice>> trustedPeers() async {
    final result = await _devices.listActive();
    // A failure to read trust must not be reported as "nobody is trusted" —
    // that would silently turn a database error into a total connectivity
    // outage that looks like every peer having been revoked.
    return switch (result) {
      Ok(:final value) => value,
      Err(:final failure) => throw failure,
    };
  }

  @override
  Stream<void> get changes => _devices.watchActive().map((_) {});
}
