/// Device identity and peer trust for Nexo.
///
/// Deliberately free of Flutter and of `dart:io` TLS types: identity logic must
/// be testable in plain Dart. Platform secure storage is injected via
/// [SecureKeyValueStore].
library;

export 'src/device_fingerprint.dart';
export 'src/device_identity_service.dart';
export 'src/identity_factory.dart';
export 'src/peer_trust.dart';
export 'src/peer_trust_provider.dart';
export 'src/secure_key_value_store.dart';
