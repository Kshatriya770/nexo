import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_security/nexo_security.dart';

/// Binds `nexo_security`'s [SecureKeyValueStore] to the platform keystore:
/// macOS Keychain, Android Keystore.
///
/// This adapter lives in the app layer so `nexo_security` stays free of Flutter
/// and its identity logic remains testable in plain Dart.
///
/// The options below are not defaults — each one prevents a specific, silent
/// failure documented in ADR-003.
final class FlutterSecureKeyValueStore implements SecureKeyValueStore {
  FlutterSecureKeyValueStore({NexoLogger logger = const NullLogger()})
    : _logger = logger;

  final NexoLogger _logger;

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      // The default is `true`, which WIPES THE ENTIRE STORE on any decrypt
      // error. For a device identity key that would silently unpair every
      // device the user owns. Fail loudly instead.
      resetOnError: false,
    ),
    mOptions: MacOsOptions(
      // A device identity must not roam to another machine, and must not be
      // readable before first unlock.
      accessibility: KeychainAccessibility.unlocked_this_device,
    ),
  );

  @override
  Future<Result<String?>> read(String key) =>
      _guard('read', key, () => _storage.read(key: key));

  @override
  Future<Result<void>> write(String key, String value) =>
      _guard('write', key, () => _storage.write(key: key, value: value));

  @override
  Future<Result<void>> delete(String key) =>
      _guard('delete', key, () => _storage.delete(key: key));

  @override
  Future<Result<bool>> containsKey(String key) =>
      _guard('containsKey', key, () => _storage.containsKey(key: key));

  /// Turns platform exceptions into typed failures.
  ///
  /// A keystore error is never swallowed: on macOS the usual cause is a missing
  /// `keychain-access-groups` entitlement, which otherwise presents as writes
  /// that appear to succeed and silently do not persist.
  Future<Result<T>> _guard<T>(
    String op,
    String key,
    Future<T> Function() body,
  ) async {
    try {
      return Ok(await body());
    } on Object catch (e, s) {
      _logger.log(
        LogCategory.security,
        LogLevel.error,
        'Secure storage $op failed',
        // The key name is safe to log; the value never is.
        context: {'key': key},
        error: e,
        stackTrace: s,
      );
      return Err(
        NexoFailure(
          code: FailureCode.storageFailure,
          message: 'Secure storage $op failed for "$key"',
          cause: e,
          stackTrace: s,
        ),
      );
    }
  }
}
