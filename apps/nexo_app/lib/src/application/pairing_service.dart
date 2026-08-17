import 'dart:async';

import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_data/nexo_data.dart';
import 'package:nexo_network/nexo_network.dart';

/// Where pairing actually completes.
///
/// `nexo_network` knows how to establish trust over a socket but nothing about
/// storage. `nexo_data` knows how to persist a paired device but nothing about
/// sockets. Neither depends on the other — by design — so something has to join
/// them, and that is this service.
///
/// It owns one rule that neither layer could enforce alone:
///
/// > **A pairing is not complete until the peer is durably stored.**
///
/// If the write fails, the pairing is reported as failed even though the
/// handshake succeeded. Reporting success for a peer that will be gone on the
/// next launch would be worse than failing: the user would believe two devices
/// are paired when only one of them thinks so.
final class PairingService {
  PairingService({
    required PairingChannel channel,
    required PairedDeviceRepository devices,
    required Clock clock,
    NexoLogger logger = const NullLogger(),
  }) : _channel = channel,
       _devices = devices,
       _clock = clock,
       _logger = logger {
    _subscription = _channel.completions.listen(_onCompletion);
  }

  final PairingChannel _channel;
  final PairedDeviceRepository _devices;
  final Clock _clock;
  final NexoLogger _logger;

  late final StreamSubscription<PairingResult> _subscription;
  final _outcomes = StreamController<Result<PairingResult>>.broadcast();

  /// Completed pairings, after persistence has succeeded.
  ///
  /// Emits `Err` when the handshake succeeded but the peer could not be stored,
  /// so the UI can say what actually happened rather than showing success.
  Stream<Result<PairingResult>> get outcomes => _outcomes.stream;

  /// Opens the pairing window and returns the invitation to encode into a QR.
  Future<Result<PairingInvitation>> startHosting({
    Duration validity = const Duration(seconds: 120),
  }) {
    _logger.info(
      LogCategory.pairing,
      'Opening pairing window',
      context: {'validitySeconds': validity.inSeconds},
    );
    return _channel.host(validity: validity);
  }

  Future<void> cancelHosting() => _channel.cancelHosting();

  /// Joiner side: redeem a scanned invitation, then persist the host.
  Future<Result<PairingResult>> join(PairingInvitation invitation) async {
    final joined = await _channel.join(invitation);
    return switch (joined) {
      Err(:final failure) => Err(failure),
      Ok(:final value) => _persist(value),
    };
  }

  Future<void> _onCompletion(PairingResult result) async {
    _outcomes.add(await _persist(result));
  }

  Future<Result<PairingResult>> _persist(PairingResult result) async {
    final peer = result.peer.copyWith(lastSeenAt: _clock.now());
    final stored = await _devices.upsert(peer);

    return switch (stored) {
      Err(:final failure) => () {
        // Deliberately loud. A silent failure here produces two devices that
        // disagree about whether they are paired, which is very hard to
        // diagnose later.
        _logger.failure(LogCategory.pairing, failure);
        return Err<PairingResult>(failure);
      }(),
      Ok() => () {
        _logger.info(
          LogCategory.pairing,
          'Paired and stored peer',
          context: {'deviceId': peer.deviceId, 'platform': peer.platform.wire},
        );
        return Ok(result);
      }(),
    };
  }

  Future<void> dispose() async {
    await _subscription.cancel();
    await _channel.cancelHosting();
    await _outcomes.close();
  }
}
