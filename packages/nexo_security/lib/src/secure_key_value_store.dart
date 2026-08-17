import 'package:nexo_core/nexo_core.dart';

/// Platform secure storage, abstracted.
///
/// `nexo_security` deliberately does not depend on Flutter. The real
/// implementation (macOS Keychain / Android Keystore via
/// `flutter_secure_storage`) lives in the app layer and is injected here, which
/// keeps identity logic testable in plain Dart.
///
/// Implementations MUST be configured with, on Android:
///   * `resetOnError: false` — the default `true` wipes the entire store on any
///     decrypt error, which would destroy the device identity.
///   * `android:allowBackup="false"` — Keystore keys are UID-bound, so a
///     restored backup yields an undecryptable store.
/// and on macOS:
///   * the `keychain-access-groups` entitlement, without which writes appear to
///     succeed and silently do not persist.
///   * `KeychainAccessibility.unlocked_this_device` — a device identity must
///     not roam to another machine.
///
/// See ADR-003.
abstract interface class SecureKeyValueStore {
  Future<Result<String?>> read(String key);
  Future<Result<void>> write(String key, String value);
  Future<Result<void>> delete(String key);
  Future<Result<bool>> containsKey(String key);
}

/// In-memory store for tests. Never use in production: it is not persistent and
/// not secure.
final class InMemorySecureKeyValueStore implements SecureKeyValueStore {
  final Map<String, String> _values = {};

  @override
  Future<Result<bool>> containsKey(String key) async =>
      Ok(_values.containsKey(key));

  @override
  Future<Result<void>> delete(String key) async {
    _values.remove(key);
    return okVoid;
  }

  @override
  Future<Result<String?>> read(String key) async => Ok(_values[key]);

  @override
  Future<Result<void>> write(String key, String value) async {
    _values[key] = value;
    return okVoid;
  }
}
