/// Platform bindings for Nexo's networking layer.
///
/// Everything here is a thin adapter over a Flutter plugin. The rule is that no
/// decision worth testing lives in this package: it belongs in `nexo_network`,
/// which has no Flutter dependency and is therefore testable against real
/// sockets in plain `dart test`.
///
/// [BackgroundServiceController] is the one deliberate exception — the rule for
/// when Android's foreground service runs is exactly the kind of decision worth
/// testing, and it is testable here against a fake service without a device.
library;

export 'src/background/background_service.dart';
export 'src/background/background_service_controller.dart';
export 'src/background/method_channel_background_service.dart';
export 'src/bonsoir_mdns_backend.dart';
export 'src/storage/platform_disk_space_probe.dart';
