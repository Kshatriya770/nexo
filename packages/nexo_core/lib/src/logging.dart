import 'failure.dart';

/// Log categories from PRD §43.
enum LogCategory {
  device,
  pairing,
  discovery,
  transfer,
  clipboard,
  sync,
  database,
  network,
  security,
  platform,
}

enum LogLevel { trace, debug, info, warning, error }

/// Structured logging.
///
/// Implementations MUST NOT emit passwords, tokens, private keys, certificates'
/// private halves, or clipboard plaintext (PRD §43). Use [redact] for anything
/// derived from user content or key material.
abstract interface class NexoLogger {
  void log(
    LogCategory category,
    LogLevel level,
    String message, {
    Map<String, Object?> context,
    Object? error,
    StackTrace? stackTrace,
  });
}

extension NexoLoggerConvenience on NexoLogger {
  void debug(LogCategory c, String m, {Map<String, Object?> context = const {}}) =>
      log(c, LogLevel.debug, m, context: context);

  void info(LogCategory c, String m, {Map<String, Object?> context = const {}}) =>
      log(c, LogLevel.info, m, context: context);

  void warn(LogCategory c, String m, {Map<String, Object?> context = const {}}) =>
      log(c, LogLevel.warning, m, context: context);

  /// Logs a typed failure with its code and non-sensitive context attached.
  void failure(LogCategory c, NexoFailure f) => log(
        c,
        LogLevel.error,
        f.message,
        context: {'code': f.code, 'retryable': f.isRetryable, ...f.context},
        error: f.cause,
        stackTrace: f.stackTrace,
      );
}

/// Renders a value safe to log.
///
/// Keeps a short prefix so entries remain correlatable, and discards the rest.
/// Anything that could be secret should pass through here rather than being
/// omitted entirely — an unlogged transfer is much harder to debug than a
/// partially redacted one.
String redact(String? value, {int keep = 6}) {
  if (value == null) return '<null>';
  if (value.isEmpty) return '<empty>';
  if (value.length <= keep) return '${'*' * value.length}(${value.length})';
  return '${value.substring(0, keep)}…(${value.length})';
}

/// A logger that discards everything. Useful in tests and as a safe default so
/// no code path has to null-check a logger.
final class NullLogger implements NexoLogger {
  const NullLogger();

  @override
  void log(
    LogCategory category,
    LogLevel level,
    String message, {
    Map<String, Object?> context = const {},
    Object? error,
    StackTrace? stackTrace,
  }) {}
}
