import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:nexo_core/nexo_core.dart';

import 'background_service.dart';

/// Failure codes this package raises.
///
/// These are *not* in [FailureCode] because `nexo_core` belongs to the Lead and
/// a specialist must not widen a shared contract unilaterally. They are stable
/// strings and safe to switch on; promoting them into [FailureCode] is a
/// one-line change for the Lead whenever the UI needs to map them.
abstract final class BackgroundFailureCode {
  /// Android refused to start the service because the app was in the background
  /// at the time (`ForegroundServiceStartNotAllowedException`, API 31+).
  static const startNotAllowed = 'background.start_not_allowed';

  /// The platform side is unreachable or returned something unusable.
  static const unavailable = 'background.unavailable';
}

/// The Android side of background reachability, over a `MethodChannel`.
///
/// A hand-written channel rather than Pigeon: the surface is four methods with
/// no payload richer than a bool, and adding a code-generation step to the build
/// for that would cost more than it saves. Pigeon is still the right answer for
/// the clipboard and transfer bridges, which are wide.
///
/// Every method returns a [Result]. A platform bridge that throws would surface
/// as an unhandled exception in whatever widget happened to be building, and
/// "Nexo is not reachable in the background" is an expected state with a real
/// recovery path, not a crash.
final class MethodChannelBackgroundService implements BackgroundService {
  MethodChannelBackgroundService({
    @visibleForTesting MethodChannel? channel,
    @visibleForTesting bool? supported,
    NexoLogger logger = const NullLogger(),
  })  : _channel = channel ?? const MethodChannel(channelName),
        _supported = supported ?? Platform.isAndroid,
        _logger = logger;

  static const channelName = 'dev.nexo/background';

  final MethodChannel _channel;
  final bool _supported;
  final NexoLogger _logger;

  @override
  bool get isSupported => _supported;

  @override
  Future<Result<void>> start() => _invokeVoid('start', 'start');

  @override
  Future<Result<void>> stop() => _invokeVoid('stop', 'stop');

  @override
  Future<Result<void>> openBatteryOptimisationSettings() =>
      _invokeVoid('openBatteryOptimisationSettings', 'open battery settings');

  @override
  Future<Result<BackgroundServiceStatus>> status() async {
    if (!_supported) {
      return const Ok(
        BackgroundServiceStatus(state: BackgroundServiceState.unnecessary),
      );
    }
    try {
      final raw = await _channel.invokeMapMethod<String, Object?>('status');
      if (raw == null) {
        return const Err(
          NexoFailure(
            code: BackgroundFailureCode.unavailable,
            message: 'The platform returned no background service status',
          ),
        );
      }
      return Ok(
        BackgroundServiceStatus(
          state: raw['running'] == true
              ? BackgroundServiceState.running
              : BackgroundServiceState.stopped,
          multicastLockHeld: raw['multicastLockHeld'] == true,
          processImportance: raw['importance'] as int?,
        ),
      );
    } on PlatformException catch (e, stack) {
      return Err(_failure(e, stack, 'read status'));
    } on MissingPluginException catch (e, stack) {
      return Err(_missingPlugin(e, stack, 'read status'));
    }
  }

  Future<Result<void>> _invokeVoid(String method, String description) async {
    if (!_supported) {
      // Not an error. macOS needs no service, and the caller should carry on
      // rather than showing the user a failure they cannot act on.
      return okVoid;
    }
    try {
      await _channel.invokeMethod<void>(method);
      // Logged on success, not only on failure: on a real device "never
      // started" and "started and did nothing" look identical from outside.
      _logger.info(LogCategory.platform, 'Background service: $description ok');
      return okVoid;
    } on PlatformException catch (e, stack) {
      final failure = _failure(e, stack, description);
      _logger.failure(LogCategory.platform, failure);
      return Err(failure);
    } on MissingPluginException catch (e, stack) {
      final failure = _missingPlugin(e, stack, description);
      _logger.failure(LogCategory.platform, failure);
      return Err(failure);
    }
  }

  NexoFailure _failure(PlatformException e, StackTrace stack, String what) {
    final isStartDenied = e.code == 'START_NOT_ALLOWED';
    return NexoFailure(
      code: isStartDenied
          ? BackgroundFailureCode.startNotAllowed
          : BackgroundFailureCode.unavailable,
      message: 'Could not $what the background service: ${e.message ?? e.code}',
      // A background-start refusal succeeds once the app is foregrounded again,
      // so it is worth retrying — but only on the next lifecycle event, never
      // in a loop (PRD §27).
      isRetryable: isStartDenied,
      cause: e,
      stackTrace: stack,
    );
  }

  NexoFailure _missingPlugin(Object e, StackTrace stack, String what) =>
      NexoFailure(
        code: BackgroundFailureCode.unavailable,
        message: 'No platform implementation is registered for '
            '$channelName, so Nexo cannot $what',
        cause: e,
        stackTrace: stack,
      );
}
