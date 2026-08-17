import 'package:nexo_core/nexo_core.dart';

/// Turns a thrown database error into a typed [NexoFailure].
///
/// Nexo never swallows errors (PRD §27, CLAUDE.md rule 6). Every repository
/// method that touches SQLite goes through here, so a failure is always
/// logged once, always carries [FailureCode.storageFailure], and is always
/// returned as a value the caller is forced to handle.
Future<Result<T>> guardStorage<T>(
  String operation,
  Future<T> Function() body, {
  required NexoLogger logger,
  Map<String, Object?> context = const {},
}) async {
  try {
    return Ok(await body());
  } catch (error, stackTrace) {
    final failure = NexoFailure(
      code: FailureCode.storageFailure,
      message: 'Database operation failed: $operation',
      cause: error,
      stackTrace: stackTrace,
      // A local SQLite failure is a disk or corruption problem. Retrying it in
      // a loop would spin rather than recover.
      isRetryable: false,
      context: {'operation': operation, ...context},
    );
    logger.failure(LogCategory.database, failure);
    return Err(failure);
  }
}

/// Logs a stream error and rethrows it with its original stack.
///
/// [Stream.handleError] swallows by default, which would hide a broken watch
/// query behind a stream that simply stops emitting.
Stream<T> guardStream<T>(
  Stream<T> source,
  String operation, {
  required NexoLogger logger,
}) {
  return source.handleError((Object error, StackTrace stackTrace) {
    logger.failure(
      LogCategory.database,
      NexoFailure(
        code: FailureCode.storageFailure,
        message: 'Database stream failed: $operation',
        cause: error,
        stackTrace: stackTrace,
        context: {'operation': operation},
      ),
    );
    Error.throwWithStackTrace(error, stackTrace);
  });
}
