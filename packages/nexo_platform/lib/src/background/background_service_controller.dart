import 'dart:async';

import 'package:nexo_core/nexo_core.dart';

import 'background_service.dart';

/// Decides when the background service should be running, and makes it so.
///
/// ## The rule
///
/// > The service runs **if and only if** the user has turned background
/// > availability on **and** at least one non-revoked device is paired.
///
/// Both halves earn their place:
///
///  - **At least one paired device.** The service costs a permanent
///    notification. Showing one to somebody who has just installed Nexo and
///    paired nothing is a bad first impression in exchange for keeping the app
///    reachable by nobody. Pairing is also the moment the cost becomes
///    explicable: "so your MacBook can reach this phone" is a sentence the
///    notification can justify itself with.
///  - **The user's switch.** A persistent notification and an app that is
///    deliberately exempt from being frozen is not something to impose. It is
///    also the only honest off switch: Nexo cannot be *made* unreachable by
///    Android, so the choice has to be ours to offer.
///
/// Unpairing the last device stops it, and so does turning the switch off.
///
/// ## Why this lives here rather than in the app
///
/// It is the one part of background availability worth testing, and it is
/// testable in plain `flutter test` against a fake [BackgroundService]. The app
/// layer supplies two streams and nothing else.
///
/// ## What it deliberately does not do
///
/// It does not retry a failed start on a timer. A start refused because the app
/// was in the background succeeds the next time the app is foregrounded, which
/// is a lifecycle event the app already reports; a retry loop against a refusal
/// that will not change is the unbounded-retry failure PRD §27 forbids.
final class BackgroundServiceController {
  BackgroundServiceController({
    required BackgroundService service,
    required Stream<bool> hasPairedDevices,
    required Stream<bool> userEnabled,
    NexoLogger logger = const NullLogger(),
  })  : _service = service,
        _hasPairedDevices = hasPairedDevices,
        _userEnabled = userEnabled,
        _logger = logger;

  final BackgroundService _service;
  final Stream<bool> _hasPairedDevices;
  final Stream<bool> _userEnabled;
  final NexoLogger _logger;

  final StreamController<BackgroundServiceStatus> _statuses =
      StreamController<BackgroundServiceStatus>.broadcast();

  StreamSubscription<bool>? _pairedSubscription;
  StreamSubscription<bool>? _enabledSubscription;

  bool? _paired;
  bool? _enabled;

  /// The last desired state that was applied without error. Null until the
  /// first successful reconciliation, so a failure is never mistaken for
  /// "already in the right state".
  bool? _applied;

  /// Reconciliations run one at a time. Two events arriving in the same turn
  /// would otherwise interleave `start` and `stop` on the platform.
  Future<void> _pending = Future<void>.value();

  BackgroundServiceStatus _status = const BackgroundServiceStatus(
    state: BackgroundServiceState.stopped,
  );

  NexoFailure? _lastFailure;

  bool _disposed = false;

  /// The last status observed. Cheap; does not touch the platform.
  BackgroundServiceStatus get status => _status;

  /// Emits whenever the status changes.
  Stream<BackgroundServiceStatus> get statuses => _statuses.stream;

  /// The most recent failure to apply the rule, or null.
  ///
  /// Surfaced rather than swallowed: an app that quietly failed to become
  /// reachable looks identical to one that is reachable and being ignored.
  NexoFailure? get lastFailure => _lastFailure;

  /// True once both inputs have reported and the rule says the service should
  /// run.
  bool get shouldRun => (_paired ?? false) && (_enabled ?? false);

  /// Begins watching the two inputs.
  void start() {
    if (!_service.isSupported) {
      _publish(
        const BackgroundServiceStatus(
          state: BackgroundServiceState.unnecessary,
        ),
      );
      return;
    }
    _pairedSubscription ??= _hasPairedDevices.listen((value) {
      _paired = value;
      _reconcile();
    });
    _enabledSubscription ??= _userEnabled.listen((value) {
      _enabled = value;
      _reconcile();
    });
  }

  /// Re-reads the platform's real state.
  ///
  /// Worth calling when the app returns to the foreground: the service can be
  /// killed underneath us, and the controller's belief about it is not
  /// evidence.
  Future<void> refresh() async {
    if (!_service.isSupported) return;
    final result = await _service.status();
    result.fold(
      _publish,
      (failure) {
        _lastFailure = failure;
        _logger.failure(LogCategory.platform, failure);
      },
    );
  }

  Future<void> dispose() async {
    _disposed = true;
    await _pairedSubscription?.cancel();
    await _enabledSubscription?.cancel();
    _pairedSubscription = null;
    _enabledSubscription = null;
    await _pending;
    await _statuses.close();
  }

  /// Completes when every queued reconciliation has finished. For tests.
  Future<void> get settled => _pending;

  void _reconcile() {
    // Nothing is decidable until both inputs have spoken. Acting on one alone
    // would stop the service for the moment between launch and the database
    // reporting its first row.
    if (_paired == null || _enabled == null) return;

    _pending = _pending.then((_) => _apply(shouldRun));
  }

  Future<void> _apply(bool desired) async {
    if (_disposed) return;
    if (_applied == desired) return;

    final result = desired ? await _service.start() : await _service.stop();

    if (result case Err(:final failure)) {
      _lastFailure = failure;
      // Left unapplied on purpose, so the next input change retries once.
      _applied = null;
      _logger.failure(LogCategory.platform, failure);
      await refresh();
      return;
    }

    _applied = desired;
    _lastFailure = null;
    _logger.info(
      LogCategory.platform,
      desired
          ? 'Background availability on: keeping this device reachable'
          : 'Background availability off: this device will stop being '
              'discoverable once Android freezes the process',
      context: {'pairedDevices': _paired, 'userEnabled': _enabled},
    );
    await refresh();
  }

  void _publish(BackgroundServiceStatus status) {
    _status = status;
    if (!_statuses.isClosed) _statuses.add(status);
  }
}
