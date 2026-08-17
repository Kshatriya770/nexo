import 'dart:io';

import 'package:nexo_domain/nexo_domain.dart';
import 'package:nexo_security/nexo_security.dart';

/// The single gate through which peer identity is established.
///
/// **Read this before changing anything here.**
///
/// Dart cannot enforce client certificates during the TLS handshake when
/// serving HTTP: `HttpServer.bindSecure` has no `requireClientCertificate`, and
/// `HttpServer.listenOn` will not accept a `SecureServerSocket` because it is
/// not a `ServerSocket`. Both were verified in the mTLS spike (findings F6, F7)
/// and re-verified against Dart 3.13 — `spikes/dart_mtls/bin/diag.dart` case D
/// shows an anonymous client completing the handshake and reaching the handler
/// with `certificate == null`, HTTP 200 and all.
///
/// So this class is the *only* thing standing between Nexo and an
/// unauthenticated open port. It fails **open** if the null check is removed,
/// and the happy path behaves identically either way, which is why the
/// regression test asserting that a certificate-less client is rejected is not
/// optional.
///
/// Every request must pass through here before any handler logic runs. There is
/// deliberately no second way to establish peer identity.
final class PeerAuthenticator {
  PeerAuthenticator(this.bundle);

  /// The current trust anchors.
  ///
  /// Replaced wholesale when pairing or revocation changes the paired set. It is
  /// mutable because the transport rebuilds it on `PeerTrustProvider.changes`;
  /// the bundle itself is immutable, so there is no half-updated state.
  PeerTrustBundle bundle;

  /// Establishes who is on the other end of [request], or null to reject.
  ///
  /// Callers MUST treat null as "respond 401 and close". Never "assume it is
  /// fine because we are on a trusted network" — a LAN is not a trust boundary.
  PairedDevice? authenticate(HttpRequest request) =>
      authenticateDer(request.certificate?.der);

  /// The same decision, expressed over raw DER so it can be tested without a
  /// live handshake — `X509Certificate` has no public constructor.
  PairedDevice? authenticateDer(List<int>? certificateDer) {
    // THE null check. Spike finding F6. Do not remove it, and do not move it
    // into a caller: an anonymous client really does get this far.
    if (certificateDer == null || certificateDer.isEmpty) return null;

    // Unknown or revoked both resolve to null: PeerTrustBundle only indexes
    // devices where `isTrusted`, so a revoked peer is indistinguishable from a
    // stranger here, which is exactly right.
    return bundle.resolve(certificateDer);
  }
}
