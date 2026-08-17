import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_domain/nexo_domain.dart';

/// Answers "where is device `<fingerprint>` right now?".
///
/// Deliberately narrower than `DeviceDiscovery`, which implements this. The
/// transport must not depend on mDNS: discovery is an optimisation, and every
/// path that uses it has to degrade to a manually supplied or QR-carried address
/// (ADR-007). Depending on the small interface is what makes that degradation
/// a configuration choice rather than a rewrite.
abstract interface class PeerAddressResolver {
  Future<Result<DiscoveredDevice>> resolve(String deviceId, {Duration timeout});
}

/// Addresses the user or a QR code supplied, with no network lookup.
///
/// This is the fallback that makes Nexo work on a network where multicast is
/// filtered, on a guest VLAN, or where local-network permission was denied.
final class StaticPeerAddressResolver implements PeerAddressResolver {
  StaticPeerAddressResolver(this._known);

  /// deviceId -> (addresses, port)
  final Map<String, ({List<String> addresses, int port})> _known;

  void remember(String deviceId, List<String> addresses, int port) {
    _known[deviceId] = (addresses: addresses, port: port);
  }

  void forget(String deviceId) => _known.remove(deviceId);

  @override
  Future<Result<DiscoveredDevice>> resolve(
    String deviceId, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final known = _known[deviceId];
    if (known == null) {
      return Err(
        NexoFailure(
          code: FailureCode.peerUnreachable,
          message: 'No address is known for this device',
          isRetryable: true,
          context: {'deviceId': deviceId},
        ),
      );
    }
    return Ok(
      DiscoveredDevice(
        deviceId: deviceId,
        addresses: known.addresses,
        port: known.port,
        seenAt: DateTime.now().toUtc(),
      ),
    );
  }
}

/// Tries each resolver in order and takes the first answer.
///
/// The intended production order is *last known address first, then discovery*:
/// a peer that has not moved is reachable immediately, and mDNS only pays for
/// itself when it has.
final class CompositePeerAddressResolver implements PeerAddressResolver {
  CompositePeerAddressResolver(this._resolvers);

  final List<PeerAddressResolver> _resolvers;

  @override
  Future<Result<DiscoveredDevice>> resolve(
    String deviceId, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    NexoFailure? last;
    for (final resolver in _resolvers) {
      final result = await resolver.resolve(deviceId, timeout: timeout);
      if (result case Ok()) return result;
      last = result.failureOrNull;
    }
    return Err(
      last ??
          NexoFailure(
            code: FailureCode.peerUnreachable,
            message: 'No resolver could locate this device',
            isRetryable: true,
            context: {'deviceId': deviceId},
          ),
    );
  }
}
