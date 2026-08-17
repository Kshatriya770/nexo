import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:nexo_core/nexo_core.dart';

/// Compares two byte sequences without leaking, through timing, *where* they
/// first differ.
///
/// A naive `==` returns as soon as it finds a mismatched byte, so an attacker
/// who can time the pairing endpoint can recover a token one byte at a time.
/// This accumulates the difference over every byte instead and only inspects the
/// accumulator at the end.
///
/// Length is compared up front. That is safe here because the token length is
/// fixed and public — 32 bytes — so it is not the secret being protected.
bool constantTimeEquals(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var difference = 0;
  for (var i = 0; i < a.length; i++) {
    difference |= a[i] ^ b[i];
  }
  return difference == 0;
}

/// Holds the one pairing token that may be outstanding at any moment.
///
/// The protocol's guarantees live here rather than in the HTTP handler, so they
/// hold no matter which transport redeems them:
///
///  * **single use** — redeeming destroys the token, so one QR cannot pair two
///    devices;
///  * **expiry** — 120 seconds by default, checked against an injected [Clock];
///  * **constant-time comparison** — see [constantTimeEquals].
final class PairingTokenVault {
  PairingTokenVault({required Clock clock, Random? random})
    : _clock = clock,
      _random = random ?? Random.secure();

  /// 256 bits, matching the protocol. Well beyond brute force inside a
  /// two-minute window, and the token never has to be typed by a human.
  static const tokenBytes = 32;

  final Clock _clock;
  final Random _random;

  Uint8List? _token;
  DateTime? _expiresAt;

  bool get hasOutstandingToken => _token != null;

  /// Mints a fresh token, discarding any token already outstanding.
  ///
  /// Discarding rather than reusing matters: opening a second pairing window
  /// must invalidate the QR code shown by the first, or a stale screenshot
  /// would stay redeemable.
  String issue({Duration validity = const Duration(seconds: 120)}) {
    final bytes = Uint8List.fromList(
      List<int>.generate(tokenBytes, (_) => _random.nextInt(256)),
    );
    _token = bytes;
    _expiresAt = _clock.now().add(validity);
    return base64Url.encode(bytes);
  }

  /// Verifies and burns the token.
  ///
  /// Returns [FailureCode.pairingTokenAlreadyUsed] when nothing is outstanding,
  /// which covers both "already redeemed" and "the window was never opened" —
  /// the joiner cannot tell them apart, and neither should it.
  Result<void> redeem(String presented) {
    final expected = _token;
    final expiresAt = _expiresAt;
    if (expected == null || expiresAt == null) {
      return const Err(
        NexoFailure(
          code: FailureCode.pairingTokenAlreadyUsed,
          message: 'No pairing token is outstanding',
        ),
      );
    }

    if (!_clock.now().isBefore(expiresAt)) {
      // Destroy it here too. Otherwise winding the device clock backwards —
      // which a user can do, and an attacker with the device can do
      // deliberately — would bring an expired token back to life.
      clear();
      return const Err(
        NexoFailure(
          code: FailureCode.pairingTokenExpired,
          message: 'The pairing code has expired',
        ),
      );
    }

    final Uint8List candidate;
    try {
      candidate = base64Url.decode(presented);
    } on FormatException {
      return const Err(
        NexoFailure(
          code: FailureCode.pairingTokenInvalid,
          message: 'The pairing token is not valid base64url',
        ),
      );
    }

    if (!constantTimeEquals(expected, candidate)) {
      return const Err(
        NexoFailure(
          code: FailureCode.pairingTokenInvalid,
          message: 'The pairing token does not match',
        ),
      );
    }

    clear();
    return okVoid;
  }

  /// Destroys the outstanding token. Called on success, on cancellation and on
  /// expiry — after this the pairing window is closed for good.
  void clear() {
    // Zero the bytes before dropping the reference so the token does not linger
    // in the heap waiting to appear in a crash dump.
    _token?.fillRange(0, _token!.length, 0);
    _token = null;
    _expiresAt = null;
  }
}
