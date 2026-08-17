import 'package:nexo_core/nexo_core.dart';

/// Whether the OS is currently keeping Nexo alive and reachable while the user
/// is looking at something else.
enum BackgroundServiceState {
  /// No service is running.
  ///
  /// On Android this is not a neutral state: once the app leaves the foreground
  /// the system releases the multicast lock it manages for `NsdManager`, and
  /// every NSD request — **including our own advertisement** — stops receiving
  /// traffic with no callback. Roughly ten seconds after the process becomes
  /// cached it is frozen and its TCP sockets are terminated. So "stopped" means
  /// "this device is about to become invisible and unreachable".
  stopped,

  /// A foreground service is running.
  running,

  /// This platform does not need one.
  ///
  /// macOS keeps the process alive with no service and no notification; the
  /// App Nap exemption in `NexoFlutterEngine` is the whole equivalent.
  unnecessary,
}

/// A point-in-time answer about background reachability.
///
/// [multicastLockHeld] and [processImportance] exist because the platform
/// documentation is ambiguous about whether a `connectedDevice` foreground
/// service is enough to keep NSD alive, and the failure mode is silent. Without
/// a way to read the real values off a real device, "discovery stopped working"
/// and "discovery never started" are indistinguishable from outside — which is
/// exactly how the bug this service exists to fix went undiagnosed.
final class BackgroundServiceStatus {
  const BackgroundServiceStatus({
    required this.state,
    this.multicastLockHeld = false,
    this.processImportance,
  });

  final BackgroundServiceState state;

  /// Whether Nexo's own `WifiManager.MulticastLock` is held right now.
  ///
  /// Nexo takes this lock explicitly rather than relying on the system-managed
  /// one, because the system's is tied to `IMPORTANCE_FOREGROUND` — which a
  /// foreground service does not by itself satisfy.
  final bool multicastLockHeld;

  /// Android's `ActivityManager.RunningAppProcessInfo` importance for this
  /// app's UID: 100 = `IMPORTANCE_FOREGROUND`, 125 = `IMPORTANCE_FOREGROUND_SERVICE`,
  /// 400 = `IMPORTANCE_CACHED`. Null on platforms that have no such notion.
  ///
  /// The number matters: if a running `connectedDevice` service reports 125
  /// rather than 100, then the system-managed multicast lock is *not* held and
  /// Nexo's explicit lock is load-bearing.
  final int? processImportance;

  bool get isRunning => state == BackgroundServiceState.running;

  @override
  String toString() =>
      'BackgroundServiceStatus(${state.name}, multicastLockHeld=$multicastLockHeld, '
      'importance=$processImportance)';
}

/// Keeps Nexo reachable while it is not in the foreground.
///
/// Deliberately narrow. This does **not** own the transport: sockets, TLS,
/// discovery control and transfer logic all live in Dart, because native code
/// cannot push events into a background isolate (flutter/flutter#119207). The
/// platform's only job is to stop the OS from freezing the process.
///
/// See `docs/architecture/android-platform-architecture.md` §1–§4.
abstract interface class BackgroundService {
  /// False where no service is needed or possible. Callers must degrade rather
  /// than fail: reachability is a property of the platform, not a feature the
  /// user can be blamed for lacking.
  bool get isSupported;

  /// Idempotent. Starting an already-running service is a no-op, not an error.
  Future<Result<void>> start();

  /// Idempotent.
  ///
  /// Assume sockets are gone within seconds of this returning, with no clean
  /// close — the process becomes freezable immediately.
  Future<Result<void>> stop();

  Future<Result<BackgroundServiceStatus>> status();

  /// Opens the OS screen where the user can exempt Nexo from battery
  /// optimisation.
  ///
  /// A deep link, never a permission request: Play prohibits declaring
  /// `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` for an app of this shape, and lists
  /// "periodic sync with a paired device" as an explicitly unacceptable
  /// justification. Returns `platform.unsupported` where there is no such
  /// screen.
  Future<Result<void>> openBatteryOptimisationSettings();
}

/// For platforms that keep the process alive without help, and for tests.
final class NoBackgroundServiceNeeded implements BackgroundService {
  const NoBackgroundServiceNeeded();

  @override
  bool get isSupported => false;

  @override
  Future<Result<void>> start() async => okVoid;

  @override
  Future<Result<void>> stop() async => okVoid;

  @override
  Future<Result<BackgroundServiceStatus>> status() async => const Ok(
        BackgroundServiceStatus(state: BackgroundServiceState.unnecessary),
      );

  @override
  Future<Result<void>> openBatteryOptimisationSettings() async => const Err(
        NexoFailure(
          code: FailureCode.platformUnsupported,
          message: 'This platform has no battery optimisation settings screen',
        ),
      );
}
