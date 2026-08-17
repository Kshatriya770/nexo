/// Nexo's LAN networking layer.
///
/// Three separable concerns live here, in the order the milestones build them:
///
///  * **Pairing** — an ephemeral TLS listener that deliberately does *not*
///    request a client certificate, because a device being paired for the first
///    time cannot possibly be in the trust bundle yet.
///  * **Discovery** — mDNS logic, kept free of any plugin binding so the parts
///    that are easy to get wrong (deduplication, expiry, link-local filtering)
///    are testable in plain Dart.
///  * **Transport** — HTTP over mutually-pinned TLS, with a single
///    authentication gate that every request passes through.
///
/// No Flutter dependency, by design: every socket path here is exercised
/// against real sockets in `dart test`.
library;

export 'src/discovery/device_discovery.dart';
export 'src/discovery/mdns_backend.dart';
export 'src/discovery/service_type.dart';
export 'src/net/connection_candidates.dart';
export 'src/pairing/pairing_channel.dart';
export 'src/pairing/pairing_invitation.dart';
export 'src/pairing/pairing_token.dart';
export 'src/pairing/short_auth_string.dart';
export 'src/transport/cancellation_token.dart';
export 'src/transport/lan_transfer_transport.dart';
export 'src/transport/peer_address_resolver.dart';
export 'src/transport/peer_authenticator.dart';
export 'src/transport/retry_policy.dart';
export 'src/transport/staging_store.dart';
export 'src/transport/transfer_transport.dart';
export 'src/transport/transfer_wire.dart';
