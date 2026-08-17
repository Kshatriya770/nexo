import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_network/nexo_network.dart';

import '../../application/pairing_service.dart';
import '../../providers/app_providers.dart';

/// The pairing flow, as explicit states.
///
/// Modelled as a sealed type rather than a bag of nullable fields so the UI
/// cannot render a combination that does not exist — showing a QR code and a
/// success message at once, for instance.
sealed class PairingState {
  const PairingState();
}

final class PairingIdle extends PairingState {
  const PairingIdle();
}

final class PairingOpening extends PairingState {
  const PairingOpening();
}

/// The window is open and the QR is displayed.
final class PairingHosting extends PairingState {
  const PairingHosting(this.invitation);
  final PairingInvitation invitation;
}

/// Joiner side: the camera is open, waiting for a code.
final class PairingScanning extends PairingState {
  const PairingScanning();
}

/// Joiner side: a code was read and is being redeemed.
final class PairingJoining extends PairingState {
  const PairingJoining();
}

final class PairingSucceeded extends PairingState {
  const PairingSucceeded(this.result);
  final PairingResult result;
}

final class PairingFailed extends PairingState {
  const PairingFailed(this.failure);
  final NexoFailure failure;
}

/// Drives the host side of pairing.
///
/// The window is deliberately short-lived, so this also closes it when the
/// controller goes away — an invitation that outlives the screen showing it
/// would be a token accepting connections nobody is watching for.
final class PairingController extends Notifier<PairingState> {
  StreamSubscription<Result<PairingResult>>? _outcomes;
  Timer? _expiry;

  /// Held directly rather than re-read on teardown.
  ///
  /// Riverpod forbids `ref.read` inside a lifecycle callback, so reading the
  /// service in `onDispose` throws — which would fire every time this
  /// controller went away, closing nothing and leaving the pairing window open.
  PairingService? _service;

  @override
  PairingState build() {
    ref.onDispose(() {
      _outcomes?.cancel();
      _expiry?.cancel();
      unawaited(_service?.cancelHosting());
    });
    return const PairingIdle();
  }

  Future<void> startHosting() async {
    if (state is PairingOpening || state is PairingHosting) return;
    state = const PairingOpening();

    final PairingService service;
    try {
      service = await ref.read(pairingServiceProvider.future);
      _service = service;
    } on Object catch (e) {
      state = PairingFailed(
        NexoFailure(
          code: FailureCode.identityUnavailable,
          message:
              'Pairing needs this device’s identity, which is unavailable.',
          cause: e,
        ),
      );
      return;
    }

    await _outcomes?.cancel();
    _outcomes = service.outcomes.listen((outcome) {
      _expiry?.cancel();
      state = switch (outcome) {
        Ok(:final value) => PairingSucceeded(value),
        Err(:final failure) => PairingFailed(failure),
      };
    });

    final hosted = await service.startHosting();
    state = switch (hosted) {
      Err(:final failure) => PairingFailed(failure),
      Ok(:final value) => () {
        _armExpiry(value);
        return PairingHosting(value);
      }(),
    };
  }

  /// Moves the UI out of "hosting" the moment the token stops being valid, so
  /// the screen can never show a QR that would be rejected if scanned.
  void _armExpiry(PairingInvitation invitation) {
    _expiry?.cancel();
    final remaining = invitation.expiresAt.difference(
      ref.read(clockProvider).now(),
    );
    if (remaining.isNegative) return;
    _expiry = Timer(remaining, () {
      if (state is PairingHosting) {
        state = PairingFailed(
          const NexoFailure(
            code: FailureCode.pairingTokenExpired,
            message:
                'The pairing code expired before the other device scanned it.',
          ),
        );
      }
    });
  }

  // -------------------------------------------------------------------------
  // Joiner side
  // -------------------------------------------------------------------------

  void startScanning() => state = const PairingScanning();

  /// Redeems a scanned QR payload.
  ///
  /// The scanner fires continuously while a code is in frame, so this guards
  /// against re-entry: redeeming twice would spend the single-use token and
  /// make the second attempt fail with "already used" on a pairing that in fact
  /// succeeded.
  Future<void> submitScannedPayload(String payload) async {
    if (state is! PairingScanning) return;
    state = const PairingJoining();

    final decoded = PairingInvitation.decode(payload);
    if (decoded case Err(:final failure)) {
      state = PairingFailed(failure);
      return;
    }
    final invitation = decoded.valueOrNull!;

    // Check locally before opening a socket. An expired code cannot succeed,
    // and "this code has expired" is a far better message than a timeout.
    if (invitation.isExpiredAt(ref.read(clockProvider).now())) {
      state = PairingFailed(
        const NexoFailure(
          code: FailureCode.pairingTokenExpired,
          message: 'That code has expired. Ask the other device for a new one.',
        ),
      );
      return;
    }

    final PairingService service;
    try {
      service = await ref.read(pairingServiceProvider.future);
      _service = service;
    } on Object catch (e) {
      state = PairingFailed(
        NexoFailure(
          code: FailureCode.identityUnavailable,
          message:
              'Pairing needs this device’s identity, which is unavailable.',
          cause: e,
        ),
      );
      return;
    }

    final joined = await service.join(invitation);
    state = switch (joined) {
      Ok(:final value) => PairingSucceeded(value),
      Err(:final failure) => PairingFailed(failure),
    };
  }

  Future<void> cancel() async {
    _expiry?.cancel();
    await _cancelHosting();
    state = const PairingIdle();
  }

  Future<void> _cancelHosting() async {
    final service = _service;
    if (service != null) await service.cancelHosting();
  }
}

final pairingControllerProvider =
    NotifierProvider<PairingController, PairingState>(PairingController.new);
