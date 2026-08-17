/// An injectable source of time.
///
/// Transfer timeouts, pairing-token expiry and retry backoff all depend on time.
/// Testing those against the real wall clock produces slow, flaky tests, so
/// nothing in Nexo calls [DateTime.now] directly — it takes a [Clock].
abstract interface class Clock {
  DateTime now();
}

final class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now().toUtc();
}

/// A clock under test control.
final class FakeClock implements Clock {
  FakeClock(this._now);

  DateTime _now;

  @override
  DateTime now() => _now;

  void advance(Duration d) => _now = _now.add(d);
  void set(DateTime t) => _now = t;
}
