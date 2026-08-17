import 'package:nexo_domain/nexo_domain.dart';

/// Supplies the TLS trust anchors, and says when they change.
///
/// ## Why `changes` exists
///
/// Trust anchors are fixed when a `SecurityContext` is constructed (mTLS spike
/// finding F3). Pairing or revoking a device therefore cannot mutate trust in
/// place — the transport has to rebuild the context and restart its listener.
/// This stream is what tells it to.
///
/// Without it revocation would be cosmetic: the device would disappear from the
/// UI while its certificate still completed handshakes.
///
/// ## Why it lives here rather than in `nexo_data`
///
/// The transport needs trust anchors; it must not need a database to get them.
/// Keeping this interface in `nexo_security` lets `nexo_network` depend on the
/// *idea* of a trust source without depending on how it is stored — the
/// concrete adapter over a repository is wired in the app layer.
///
/// Implementations **must not** emit on changes that do not affect trust. A
/// `lastSeenAt` heartbeat firing this stream would rebuild the TLS listener
/// every few seconds and drop every in-flight connection with it.
abstract interface class PeerTrustProvider {
  /// The devices whose certificates belong in the trust bundle. Revoked
  /// devices must be excluded.
  Future<List<PairedDevice>> trustedPeers();

  /// Fires when [trustedPeers] would return a different set.
  Stream<void> get changes;
}
