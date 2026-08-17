import 'dart:async';

import 'package:bonsoir/bonsoir.dart';
import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_network/nexo_network.dart';

/// `bonsoir`-backed implementation of [MdnsBackend].
///
/// Deliberately thin. Everything that is actually easy to get wrong —
/// deduplication, expiry, link-local filtering, service-type normalisation, the
/// re-advertise watchdog — lives in `nexo_network`'s [MdnsDeviceDiscovery],
/// where it is tested in plain Dart. This class only translates.
///
/// **This code cannot be meaningfully tested off-device.** Android emulators do
/// not support NSD at all, and macOS gates every Bonjour operation behind local
/// network permission whose grant is keyed to the code signature. It compiles
/// and its shape follows the plugin's documented event model; it is not yet
/// verified against hardware.
final class BonsoirMdnsBackend implements MdnsBackend {
  BonsoirMdnsBackend({NexoLogger logger = const NullLogger()})
    : _logger = logger;

  final NexoLogger _logger;

  final StreamController<MdnsService> _resolved =
      StreamController<MdnsService>.broadcast();

  BonsoirBroadcast? _broadcast;
  BonsoirDiscovery? _discovery;
  StreamSubscription<BonsoirDiscoveryEvent>? _events;

  @override
  Stream<MdnsService> get resolved => _resolved.stream;

  @override
  Future<void> register({
    required String serviceType,
    required String name,
    required int port,
    required Map<String, String> txt,
  }) async {
    await unregister();

    final broadcast = BonsoirBroadcast(
      service: BonsoirService(
        name: name,
        type: serviceType,
        port: port,
        attributes: txt,
      ),
    );
    await broadcast.initialize();
    await broadcast.start();
    _broadcast = broadcast;

    // The registered instance name is NOT necessarily the one requested: mDNS
    // renames on conflict, and can do so after registration reports success.
    // Nexo never keys behaviour on it — identity is in the TXT record and in
    // the TLS certificate — so it is logged and otherwise ignored.
    _logger.info(
      LogCategory.discovery,
      'Advertising on the local network',
      context: {'requestedName': name, 'port': port},
    );
  }

  @override
  Future<void> unregister() async {
    final broadcast = _broadcast;
    _broadcast = null;
    if (broadcast == null) return;
    try {
      await broadcast.stop();
    } on Object catch (e) {
      // Older platform versions throw rather than no-op. Never let this fail a
      // caller: an unbalanced register is what eventually trips Android's
      // ten-request limit, and throwing here would guarantee the imbalance.
      _logger.debug(
        LogCategory.discovery,
        'Stopping the broadcast threw',
        context: {'error': '$e'},
      );
    }
  }

  @override
  Future<void> startBrowse(String serviceType) async {
    await stopBrowse();

    final discovery = BonsoirDiscovery(type: serviceType);
    await discovery.initialize();
    _discovery = discovery;

    _events = discovery.eventStream?.listen(
      (event) => _onEvent(discovery, event),
      onError: (Object e, StackTrace s) => _logger.log(
        LogCategory.discovery,
        LogLevel.warning,
        'Discovery event stream error',
        error: e,
        stackTrace: s,
      ),
      cancelOnError: false,
    );

    await discovery.start();
  }

  void _onEvent(BonsoirDiscovery discovery, BonsoirDiscoveryEvent event) {
    switch (event) {
      case BonsoirDiscoveryServiceFoundEvent():
        // A found service carries no addresses and, on Android, no TXT data at
        // all — both only arrive on resolution. Asking for it here is what turns
        // a name into something connectable.
        discovery.serviceResolver.resolveService(event.service);

      case BonsoirDiscoveryServiceResolvedEvent():
        _emit(event.service);

      case BonsoirDiscoveryServiceUpdatedEvent():
        _emit(event.service);

      case BonsoirDiscoveryServiceResolveFailedEvent():
        // Expected on a busy or hostile network. The peer simply stays unknown
        // and expires; the manual path remains available.
        _logger.debug(LogCategory.discovery, 'A service could not be resolved');

      case BonsoirDiscoveryServiceLostEvent():
        // Not forwarded: `MdnsDeviceDiscovery` expires peers on a timer, which
        // also covers the far more common case of a device that vanishes
        // without any "lost" event at all.
        _logger.debug(LogCategory.discovery, 'A service was reported lost');

      case BonsoirDiscoveryStartedEvent():
      case BonsoirDiscoveryStoppedEvent():
      case BonsoirDiscoveryUnknownEvent():
        break;
    }
  }

  void _emit(BonsoirService service) {
    if (_resolved.isClosed) return;
    _resolved.add(
      MdnsService(
        name: service.name,
        // Passed through as reported. Normalising is the consumer's job, and
        // doing it in two places is how the two drift apart.
        serviceType: service.type,
        addresses: service.hostAddresses,
        port: service.port,
        txt: service.attributes,
      ),
    );
  }

  @override
  Future<void> stopBrowse() async {
    await _events?.cancel();
    _events = null;

    final discovery = _discovery;
    _discovery = null;
    if (discovery == null) return;
    try {
      await discovery.stop();
    } on Object catch (e) {
      _logger.debug(
        LogCategory.discovery,
        'Stopping discovery threw',
        context: {'error': '$e'},
      );
    }
  }

  /// Releases everything. The backend cannot be reused afterwards.
  Future<void> dispose() async {
    await unregister();
    await stopBrowse();
    await _resolved.close();
  }
}
