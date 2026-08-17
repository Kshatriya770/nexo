import 'dart:developer' as developer;

import 'package:nexo_core/nexo_core.dart';

/// Structured logging to the Dart developer log.
///
/// Redaction is the caller's job via [redact]; this sink adds no filtering of
/// its own, so nothing here should ever be handed a secret. See PRD §43 for
/// what must never be logged.
final class ConsoleLogger implements NexoLogger {
  const ConsoleLogger({this.minimum = LogLevel.debug});

  final LogLevel minimum;

  @override
  void log(
    LogCategory category,
    LogLevel level,
    String message, {
    Map<String, Object?> context = const {},
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (level.index < minimum.index) return;

    final buffer = StringBuffer()
      ..write('[${category.name.toUpperCase()}] ')
      ..write(message);
    if (context.isNotEmpty) {
      buffer.write('  ');
      buffer.write(context.entries.map((e) => '${e.key}=${e.value}').join(' '));
    }

    developer.log(
      buffer.toString(),
      name: 'nexo',
      level: switch (level) {
        LogLevel.trace => 300,
        LogLevel.debug => 500,
        LogLevel.info => 800,
        LogLevel.warning => 900,
        LogLevel.error => 1000,
      },
      error: error,
      stackTrace: stackTrace,
    );

    // developer.log goes to the VM service, which means it is invisible in
    // `flutter run` output and in `adb logcat`. On a real device those are the
    // only windows available — app containers are unreadable from outside
    // (macOS TCC, and SELinux blocks `run-as` on some Android skins), so
    // without this there is no way to observe what the app is doing.
    //
    // Debug builds only: `assert` is stripped entirely in release.
    assert(() {
      // ignore: avoid_print
      print('nexo ${level.name.toUpperCase().padRight(7)} $buffer');
      if (error != null) {
        // ignore: avoid_print
        print('nexo         cause: $error');
      }
      return true;
    }());
  }
}
