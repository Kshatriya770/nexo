/// Stable, machine-readable failure codes.
///
/// The UI maps these to a human sentence and a recovery action. Nexo does not
/// show "Something went wrong" when it can say "Android could not be reached"
/// (PRD §42), and it cannot do that unless failures carry a code rather than a
/// free-text message.
abstract final class FailureCode {
  // Discovery / connectivity
  static const peerUnreachable = 'peer.unreachable';
  static const peerOffline = 'peer.offline';
  static const discoveryUnavailable = 'discovery.unavailable';
  static const networkPermissionDenied = 'network.permission_denied';

  // Pairing
  static const pairingTokenExpired = 'pairing.token_expired';
  static const pairingTokenInvalid = 'pairing.token_invalid';
  static const pairingTokenAlreadyUsed = 'pairing.token_already_used';
  static const pairingFingerprintMismatch = 'pairing.fingerprint_mismatch';
  static const pairingCancelled = 'pairing.cancelled';
  static const pairingPayloadUnsupported = 'pairing.payload_unsupported';

  // Authentication / trust
  static const peerNotPaired = 'auth.peer_not_paired';
  static const peerRevoked = 'auth.peer_revoked';
  static const peerCertificateMissing = 'auth.peer_certificate_missing';

  // Transfer
  static const transferRejected = 'transfer.rejected';
  static const transferChecksumMismatch = 'transfer.checksum_mismatch';
  static const transferOffsetConflict = 'transfer.offset_conflict';
  static const transferInsufficientSpace = 'transfer.insufficient_space';
  static const transferCancelled = 'transfer.cancelled';
  static const transferTooLarge = 'transfer.too_large';
  static const transferUnsupportedType = 'transfer.unsupported_type';
  static const transferIllegalTransition = 'transfer.illegal_transition';

  // Storage / platform
  static const storageFailure = 'storage.failure';
  static const identityUnavailable = 'security.identity_unavailable';
  static const platformUnsupported = 'platform.unsupported';
  static const clipboardUnavailable = 'clipboard.unavailable';

  static const unknown = 'unknown';
}

/// A typed, actionable failure.
///
/// Nexo never swallows errors (PRD §27). Expected outcomes — a peer being
/// offline, a user declining a transfer — are represented as values rather than
/// thrown exceptions, so the type system forces callers to handle them.
final class NexoFailure implements Exception {
  const NexoFailure({
    required this.code,
    required this.message,
    this.isRetryable = false,
    this.cause,
    this.stackTrace,
    this.context = const {},
  });

  /// Stable identifier from [FailureCode]. Safe to switch on; safe to log.
  final String code;

  /// Developer-facing detail. Never rendered raw to users, and must never
  /// contain key material, tokens or clipboard plaintext (PRD §43).
  final String message;

  /// Whether retrying could plausibly succeed. A checksum mismatch is not
  /// retryable in a loop; an unreachable peer is.
  final bool isRetryable;

  final Object? cause;
  final StackTrace? stackTrace;

  /// Structured, non-sensitive detail for logs (transfer id, byte counts).
  final Map<String, Object?> context;

  NexoFailure copyWith({bool? isRetryable, Map<String, Object?>? context}) {
    return NexoFailure(
      code: code,
      message: message,
      isRetryable: isRetryable ?? this.isRetryable,
      cause: cause,
      stackTrace: stackTrace,
      context: context ?? this.context,
    );
  }

  @override
  String toString() => 'NexoFailure($code): $message';
}
