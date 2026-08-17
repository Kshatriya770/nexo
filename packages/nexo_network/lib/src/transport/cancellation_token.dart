import 'dart:async';

import 'package:nexo_core/nexo_core.dart';

/// Thrown to unwind a transfer that the user cancelled.
///
/// Cancellation is the one place Nexo uses an exception for an expected outcome:
/// it has to interrupt a stream that is several frames deep in `addStream`, and
/// a `Result` cannot travel back up through that. It is caught at the transfer
/// boundary and converted to [FailureCode.transferCancelled] immediately, so it
/// never escapes into caller code.
final class TransferCancelledException implements Exception {
  const TransferCancelledException();

  @override
  String toString() => 'TransferCancelledException';
}

/// Cooperative cancellation for a transfer in flight.
///
/// Cooperative rather than pre-emptive because a transfer must be able to stop
/// *cleanly* — leaving the staged bytes intact so the user can resume — and a
/// hard socket kill cannot promise that.
final class CancellationToken {
  final Completer<void> _completer = Completer<void>();

  bool get isCancelled => _completer.isCompleted;

  /// Completes when cancellation is requested. Safe to await after the fact.
  Future<void> get whenCancelled => _completer.future;

  void cancel() {
    if (_completer.isCompleted) return;
    _completer.complete();
  }

  /// Bails out at a checkpoint. Called between chunks, never mid-write.
  void throwIfCancelled() {
    if (isCancelled) throw const TransferCancelledException();
  }

  /// The failure a cancelled transfer reports.
  static const NexoFailure failure = NexoFailure(
    code: FailureCode.transferCancelled,
    message: 'The transfer was cancelled',
  );
}
