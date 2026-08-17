import 'dart:async';

import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_domain/nexo_domain.dart';

import 'device_fingerprint.dart';
import 'identity_factory.dart';
import 'secure_key_value_store.dart';

/// Provides this device's identity, generating it once on first launch.
abstract interface class DeviceIdentityService {
  /// Returns the existing identity, or generates and persists one.
  ///
  /// Idempotent and safe to call concurrently — the first call wins and all
  /// callers observe the same identity.
  Future<Result<DeviceIdentity>> getOrCreate();

  /// Destroys the identity. The device becomes a stranger to every peer it was
  /// paired with and must re-pair. Used for "reset this device".
  Future<Result<void>> reset();
}

final class StoredDeviceIdentityService implements DeviceIdentityService {
  StoredDeviceIdentityService({
    required SecureKeyValueStore store,
    required String commonName,
    NexoLogger logger = const NullLogger(),
  })  : _store = store,
        _commonName = commonName,
        _logger = logger;

  static const _certKey = 'nexo.identity.certificate';
  static const _keyKey = 'nexo.identity.private_key';

  final SecureKeyValueStore _store;
  final String _commonName;
  final NexoLogger _logger;

  /// Guards against two concurrent callers each generating an identity and the
  /// second overwriting the first — which would silently invalidate every
  /// pairing established in between.
  Future<Result<DeviceIdentity>>? _inFlight;

  @override
  Future<Result<DeviceIdentity>> getOrCreate() {
    return _inFlight ??= _getOrCreate()
      ..whenComplete(() => _inFlight = null).ignore();
  }

  Future<Result<DeviceIdentity>> _getOrCreate() async {
    final existing = await _load();
    return existing.fold(
      (identity) async {
        if (identity != null) {
          _logger.info(LogCategory.security, 'Loaded existing device identity',
              context: {'deviceId': identity.deviceId});
          return Ok(identity);
        }
        return _generateAndPersist();
      },
      (failure) async => Err(failure),
    );
  }

  Future<Result<DeviceIdentity?>> _load() async {
    final certResult = await _store.read(_certKey);
    if (certResult case Err(:final failure)) return Err(failure);

    final keyResult = await _store.read(_keyKey);
    if (keyResult case Err(:final failure)) return Err(failure);

    final cert = certResult.valueOrNull;
    final key = keyResult.valueOrNull;

    if (cert == null && key == null) return const Ok(null);

    // Exactly one half present means the store was partially written or
    // partially wiped. Treat it as no identity rather than trying to repair it:
    // a certificate without its key is useless, and a key without its
    // certificate cannot be turned back into one.
    if (cert == null || key == null) {
      _logger.warn(
        LogCategory.security,
        'Device identity is incomplete; regenerating',
        context: {'hasCertificate': cert != null, 'hasKey': key != null},
      );
      return const Ok(null);
    }

    try {
      return Ok(DeviceIdentity(
        deviceId: DeviceFingerprint.fromCertificatePem(cert),
        certificatePem: cert,
        privateKeyPem: key,
      ));
    } on FormatException catch (e, s) {
      return Err(NexoFailure(
        code: FailureCode.identityUnavailable,
        message: 'Stored certificate is not valid PEM',
        cause: e,
        stackTrace: s,
      ));
    }
  }

  Future<Result<DeviceIdentity>> _generateAndPersist() async {
    final DeviceIdentity identity;
    try {
      identity = IdentityFactory.generate(commonName: _commonName);
    } on Object catch (e, s) {
      return Err(NexoFailure(
        code: FailureCode.identityUnavailable,
        message: 'Failed to generate a device identity',
        cause: e,
        stackTrace: s,
      ));
    }

    // Write the key first. If the process dies between the two writes, the next
    // launch sees a key with no certificate, which _load treats as "no
    // identity" and regenerates. The reverse order would leave a certificate
    // advertised to peers whose private key was never stored.
    final wroteKey = await _store.write(_keyKey, identity.privateKeyPem);
    if (wroteKey case Err(:final failure)) return Err(failure);

    final wroteCert = await _store.write(_certKey, identity.certificatePem);
    if (wroteCert case Err(:final failure)) return Err(failure);

    _logger.info(LogCategory.security, 'Generated new device identity',
        context: {'deviceId': identity.deviceId});
    return Ok(identity);
  }

  @override
  Future<Result<void>> reset() async {
    final a = await _store.delete(_certKey);
    if (a case Err(:final failure)) return Err(failure);
    final b = await _store.delete(_keyKey);
    if (b case Err(:final failure)) return Err(failure);
    _logger.warn(LogCategory.security, 'Device identity destroyed');
    return okVoid;
  }
}
