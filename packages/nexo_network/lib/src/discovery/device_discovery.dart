import 'dart:async';

import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_domain/nexo_domain.dart';

import '../net/connection_candidates.dart';
import '../transport/peer_address_resolver.dart';
import 'mdns_backend.dart';
import 'service_type.dart';

/// What this device announces on the LAN.
///
/// Deliberately carries **no device name**: an mDNS announcement is visible to
/// everything on the network, including devices the user has never paired with.
/// Names are exchanged over the authenticated pairing channel instead.
final class DeviceAdvertisement {
  const DeviceAdvertisement({required this.deviceId, required this.port});

  /// The public certificate fingerprint. Safe to broadcast: it is not a
  /// credential, and an impostor advertising it cannot produce the private key
  /// the TLS handshake demands.
  final String deviceId;

  /// The transport listener's port.
  final int port;

  @override
  String toString() => 'DeviceAdvertisement($deviceId, port $port)';
}

/// What the UI needs to tell apart, so it never shows an endless spinner.
///
/// Router-level AP isolation, multicast filtering and guest VLANs are all
/// undetectable from inside the app, so "found nothing" and "still looking" have
/// to be different states with different copy and a manual fallback.
enum DiscoveryStatus { idle, searching, found, unavailable }

/// Finds paired devices on the local network.
abstract interface class DeviceDiscovery {
  /// Announce this device so paired peers can find it.
  Future<Result<void>> startAdvertising(DeviceAdvertisement advertisement);
  Future<void> stopAdvertising();

  /// Devices seen on the LAN. Emits repeatedly as peers appear, refresh and
  /// expire. Implementations must debounce duplicates and expire stale entries.
  Stream<DiscoveredDevice> get discovered;
  Future<Result<void>> startBrowsing();
  Future<void> stopBrowsing();

  /// Best-effort address resolution for a known peer, used before connecting.
  Future<Result<DiscoveredDevice>> resolve(String deviceId, {Duration timeout});
}

/// mDNS/DNS-SD discovery (ADR-007).
///
/// **Discovery is an optimisation, never a dependency.** Every failure here is
/// reported as a typed failure so the caller can fall back to the manual or
/// QR-carried address, and nothing in the transport requires this class to work.
final class MdnsDeviceDiscovery
    implements DeviceDiscovery, PeerAddressResolver {
  MdnsDeviceDiscovery({
    required MdnsBackend backend,
    required Clock clock,
    Duration peerTtl = const Duration(seconds: 90),
    Duration sweepInterval = const Duration(seconds: 15),
    Duration readvertiseInterval = const Duration(minutes: 5),
    NexoLogger logger = const NullLogger(),
  }) : _backend = backend,
       _clock = clock,
       _peerTtl = peerTtl,
       _sweepInterval = sweepInterval,
       _readvertiseInterval = readvertiseInterval,
       _logger = logger;

  final MdnsBackend _backend;
  final Clock _clock;

  /// How long a peer stays in the list without being re-announced. mDNS is
  /// chatty enough that silence for this long means gone, and a device that
  /// lingers forever is worse than one that reappears a moment later.
  final Duration _peerTtl;

  final Duration _sweepInterval;
  final Duration _readvertiseInterval;
  final NexoLogger _logger;

  final StreamController<DiscoveredDevice> _discovered =
      StreamController<DiscoveredDevice>.broadcast();

  /// Keyed by fingerprint, never by instance name.
  final Map<String, DiscoveredDevice> _peers = {};

  StreamSubscription<MdnsService>? _resolvedSubscription;
  Timer? _sweepTimer;
  Timer? _readvertiseTimer;
  DeviceAdvertisement? _advertisement;
  DiscoveryStatus _status = DiscoveryStatus.idle;

  @override
  Stream<DiscoveredDevice> get discovered => _discovered.stream;

  DiscoveryStatus get status => _status;

  /// Peers currently believed to be present.
  List<DiscoveredDevice> get activePeers => List.unmodifiable(_peers.values);

  // ------------------------------------------------------------- advertising

  @override
  Future<Result<void>> startAdvertising(
    DeviceAdvertisement advertisement,
  ) async {
    _advertisement = advertisement;

    final registered = await _register(advertisement);
    if (registered case Err()) return registered;

    // Android's broadcast is known to go unresponsive after idle, with no
    // callback and the registration still nominally active. Re-registering
    // periodically is the only reliable way back.
    _readvertiseTimer?.cancel();
    _readvertiseTimer = Timer.periodic(_readvertiseInterval, (_) {
      unawaited(_readvertise());
    });
    return okVoid;
  }

  Future<Result<void>> _register(DeviceAdvertisement advertisement) async {
    try {
      await _backend.register(
        serviceType: nexoServiceType,
        name: instanceNameFor(advertisement.deviceId),
        port: advertisement.port,
        txt: {
          txtDeviceIdKey: advertisement.deviceId,
          txtVersionKey: nexoDiscoveryVersion,
        },
      );
      return okVoid;
    } on Object catch (e, s) {
      _logger.log(
        LogCategory.discovery,
        LogLevel.error,
        'Could not advertise on the local network',
        error: e,
        stackTrace: s,
      );
      return Err(
        NexoFailure(
          code: FailureCode.discoveryUnavailable,
          message: 'This device could not announce itself on the network',
          isRetryable: true,
          cause: e,
          stackTrace: s,
        ),
      );
    }
  }

  Future<void> _readvertise() async {
    final advertisement = _advertisement;
    if (advertisement == null) return;
    // Balanced: an unregister for every register. Android counts both toward a
    // ten-request limit, and a leak surfaces as a failure somewhere unrelated.
    await _safeUnregister();
    await _register(advertisement);
  }

  @override
  Future<void> stopAdvertising() async {
    _readvertiseTimer?.cancel();
    _readvertiseTimer = null;
    _advertisement = null;
    await _safeUnregister();
  }

  Future<void> _safeUnregister() async {
    try {
      await _backend.unregister();
    } on Object catch (e) {
      // Older extension versions throw rather than no-op when there is nothing
      // to unregister. That is not a condition worth failing anything over.
      _logger.debug(
        LogCategory.discovery,
        'Unregister threw',
        context: {'error': '$e'},
      );
    }
  }

  // ---------------------------------------------------------------- browsing

  @override
  Future<Result<void>> startBrowsing() async {
    if (_resolvedSubscription != null) return okVoid;

    try {
      await _backend.startBrowse(nexoServiceType);
    } on Object catch (e, s) {
      _status = DiscoveryStatus.unavailable;
      _logger.log(
        LogCategory.discovery,
        LogLevel.error,
        'Could not browse the local network',
        error: e,
        stackTrace: s,
      );
      return Err(
        NexoFailure(
          code: FailureCode.discoveryUnavailable,
          message: 'This device cannot search the local network',
          isRetryable: true,
          cause: e,
          stackTrace: s,
        ),
      );
    }

    _status = DiscoveryStatus.searching;
    _resolvedSubscription = _backend.resolved.listen(
      _onResolved,
      onError: (Object e, StackTrace s) => _logger.log(
        LogCategory.discovery,
        LogLevel.warning,
        'Discovery stream error',
        error: e,
        stackTrace: s,
      ),
      cancelOnError: false,
    );

    _sweepTimer?.cancel();
    _sweepTimer = Timer.periodic(_sweepInterval, (_) => _expireStale());
    return okVoid;
  }

  @override
  Future<void> stopBrowsing() async {
    _sweepTimer?.cancel();
    _sweepTimer = null;
    await _resolvedSubscription?.cancel();
    _resolvedSubscription = null;
    _peers.clear();
    _status = DiscoveryStatus.idle;
    try {
      await _backend.stopBrowse();
    } on Object catch (e) {
      _logger.debug(
        LogCategory.discovery,
        'stopBrowse threw',
        context: {'error': '$e'},
      );
    }
  }

  void _onResolved(MdnsService service) {
    if (normalizeServiceType(service.serviceType) != nexoServiceType) return;

    final deviceId = service.txt[txtDeviceIdKey];
    // A record that names nobody is useless: identity is the only thing
    // discovery exists to carry.
    if (deviceId == null || deviceId.isEmpty) return;

    final version = service.txt[txtVersionKey];
    // Forward compatibility: a peer speaking a version we predate is ignored
    // rather than guessed at.
    if (version != nexoDiscoveryVersion) return;

    final addresses = connectionCandidates(service.addresses);
    if (addresses.isEmpty) {
      _logger.debug(
        LogCategory.discovery,
        'Ignoring a peer with no reachable address',
        context: {'deviceId': deviceId},
      );
      return;
    }

    final device = DiscoveredDevice(
      deviceId: deviceId,
      addresses: addresses,
      port: service.port,
      seenAt: _clock.now(),
    );

    final existing = _peers[deviceId];
    _peers[deviceId] = device;
    _status = DiscoveryStatus.found;

    // onServiceFound fires repeatedly for the same service — reportedly three
    // times for services on the same machine. Refreshing the timestamp without
    // re-emitting keeps the UI still.
    if (existing != null && _sameEndpoint(existing, device)) return;

    _discovered.add(device);
  }

  static bool _sameEndpoint(DiscoveredDevice a, DiscoveredDevice b) =>
      a.port == b.port &&
      a.addresses.length == b.addresses.length &&
      List.generate(
        a.addresses.length,
        (i) => a.addresses[i] == b.addresses[i],
      ).every((same) => same);

  void _expireStale() {
    final cutoff = _clock.now().subtract(_peerTtl);
    final gone = _peers.entries
        .where((entry) => entry.value.seenAt.isBefore(cutoff))
        .map((entry) => entry.key)
        .toList(growable: false);

    for (final deviceId in gone) {
      _peers.remove(deviceId);
      _logger.debug(
        LogCategory.discovery,
        'Peer expired',
        context: {'deviceId': deviceId},
      );
    }

    if (_peers.isEmpty && _status == DiscoveryStatus.found) {
      _status = DiscoveryStatus.searching;
    }
  }

  // ---------------------------------------------------------------- resolving

  @override
  Future<Result<DiscoveredDevice>> resolve(
    String deviceId, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final known = _peers[deviceId];
    if (known != null) return Ok(known);

    if (_resolvedSubscription == null) {
      // Not "unreachable": we have not looked. The caller should fall back to a
      // manual address rather than telling the user the device is offline.
      return Err(
        NexoFailure(
          code: FailureCode.discoveryUnavailable,
          message: 'Discovery is not running, so this device cannot be located',
          isRetryable: true,
          context: {'deviceId': deviceId},
        ),
      );
    }

    try {
      final device = await _discovered.stream
          .firstWhere((device) => device.deviceId == deviceId)
          .timeout(timeout);
      return Ok(device);
    } on TimeoutException {
      return Err(
        NexoFailure(
          code: FailureCode.peerUnreachable,
          message: 'That device is not answering on this network',
          isRetryable: true,
          context: {'deviceId': deviceId},
        ),
      );
    }
  }

  /// Stops everything and releases the stream.
  Future<void> dispose() async {
    await stopAdvertising();
    await stopBrowsing();
    await _discovered.close();
  }
}
