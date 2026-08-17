import 'failure.dart';

/// Explicit success or failure.
///
/// Used for *expected* outcomes — peer offline, transfer declined, token
/// expired. Programming errors still throw; this type is not a substitute for
/// assertions.
sealed class Result<T> {
  const Result();

  /// Whether this is [Ok].
  bool get isOk => this is Ok<T>;

  /// The value, or null when this is [Err].
  T? get valueOrNull => switch (this) {
        Ok<T>(:final value) => value,
        Err<T>() => null,
      };

  /// The failure, or null when this is [Ok].
  NexoFailure? get failureOrNull => switch (this) {
        Ok<T>() => null,
        Err<T>(:final failure) => failure,
      };

  /// Transforms the success value, leaving a failure untouched.
  Result<R> map<R>(R Function(T value) transform) => switch (this) {
        Ok<T>(:final value) => Ok(transform(value)),
        Err<T>(:final failure) => Err(failure),
      };

  /// Chains another fallible operation.
  Result<R> flatMap<R>(Result<R> Function(T value) transform) => switch (this) {
        Ok<T>(:final value) => transform(value),
        Err<T>(:final failure) => Err(failure),
      };

  /// Collapses both branches into a single value.
  R fold<R>(R Function(T value) onOk, R Function(NexoFailure failure) onErr) =>
      switch (this) {
        Ok<T>(:final value) => onOk(value),
        Err<T>(:final failure) => onErr(failure),
      };
}

final class Ok<T> extends Result<T> {
  const Ok(this.value);
  final T value;

  @override
  String toString() => 'Ok($value)';

  @override
  bool operator ==(Object other) => other is Ok<T> && other.value == value;

  @override
  int get hashCode => Object.hash(Ok<T>, value);
}

final class Err<T> extends Result<T> {
  const Err(this.failure);
  final NexoFailure failure;

  @override
  String toString() => 'Err($failure)';

  @override
  bool operator ==(Object other) =>
      other is Err<T> && other.failure.code == failure.code;

  @override
  int get hashCode => Object.hash(Err<T>, failure.code);
}

/// Convenience for the very common `Result<void>` success case.
const Result<void> okVoid = Ok<void>(null);
