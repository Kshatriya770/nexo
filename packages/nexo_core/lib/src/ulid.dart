import 'dart:math';

/// ULID generation.
///
/// Transfer ids are chosen by the *sender* and must be unique across devices
/// with no coordination, while sorting by creation time so history queries and
/// database indexes behave well. A random UUIDv4 gives uniqueness but destroys
/// locality; an auto-increment gives locality but collides across devices.
///
/// A ULID is 48 bits of millisecond timestamp followed by 80 bits of randomness,
/// rendered as 26 Crockford base32 characters.
///
/// Implemented here rather than taken as a dependency because the correctness
/// property Nexo needs — **monotonicity within the same millisecond** — is the
/// exact thing most implementations get wrong. Two transfers created in the same
/// millisecond must still sort in creation order.
final class UlidGenerator {
  UlidGenerator({Random? random, DateTime Function()? now})
      : _random = random ?? Random.secure(),
        _now = now ?? DateTime.now;

  static const _crockford = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
  static const _randomLength = 16; // characters, = 80 bits
  static const _timeLength = 10; // characters, = 48 bits

  final Random _random;
  final DateTime Function() _now;

  int _lastMillis = -1;
  late List<int> _lastRandom;

  /// Returns a new ULID. Monotonic: called twice in the same millisecond, the
  /// second value sorts strictly after the first.
  String generate() {
    final millis = _now().millisecondsSinceEpoch;

    if (millis == _lastMillis) {
      _incrementLastRandom();
    } else {
      _lastMillis = millis;
      _lastRandom = List<int>.generate(_randomLength, (_) => _random.nextInt(32));
    }

    final buffer = StringBuffer();
    var remaining = millis;
    final timeChars = List<String>.filled(_timeLength, '0');
    for (var i = _timeLength - 1; i >= 0; i--) {
      timeChars[i] = _crockford[remaining & 0x1F];
      remaining >>= 5;
    }
    buffer.writeAll(timeChars);
    for (final v in _lastRandom) {
      buffer.write(_crockford[v]);
    }
    return buffer.toString();
  }

  /// Adds one to the random component, carrying across characters.
  ///
  /// If every character is at its maximum the value has wrapped, which would
  /// break monotonicity. That requires 2^80 ids inside one millisecond, so it
  /// is treated as impossible rather than handled — but it throws rather than
  /// silently emitting a non-monotonic id.
  void _incrementLastRandom() {
    for (var i = _randomLength - 1; i >= 0; i--) {
      if (_lastRandom[i] < 31) {
        _lastRandom[i]++;
        return;
      }
      _lastRandom[i] = 0;
    }
    throw StateError('ULID randomness exhausted within a single millisecond');
  }
}

/// Extracts the creation time encoded in a ULID.
///
/// Returns null if [ulid] is not a well-formed ULID.
DateTime? ulidTimestamp(String ulid) {
  if (ulid.length != 26) return null;
  var millis = 0;
  for (var i = 0; i < 10; i++) {
    final index = UlidGenerator._crockford.indexOf(ulid[i]);
    if (index < 0) return null;
    millis = (millis << 5) | index;
  }
  return DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
}
