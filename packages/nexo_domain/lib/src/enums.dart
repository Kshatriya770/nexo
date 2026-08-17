/// Platforms Nexo can run on. Only [macos] and [android] are supported today,
/// but the domain layer carries the full set so persisted data does not need
/// migrating when a platform is added (PRD §15).
enum DevicePlatform {
  macos,
  android,
  windows,
  linux,
  ios,
  unknown;

  static DevicePlatform fromWire(String value) => switch (value.toUpperCase()) {
    'MACOS' => DevicePlatform.macos,
    'ANDROID' => DevicePlatform.android,
    'WINDOWS' => DevicePlatform.windows,
    'LINUX' => DevicePlatform.linux,
    'IOS' => DevicePlatform.ios,
    // An unrecognised platform is a forward-compatibility event, not an
    // error: a newer peer may legitimately report something we predate.
    _ => DevicePlatform.unknown,
  };

  String get wire => switch (this) {
    DevicePlatform.macos => 'MACOS',
    DevicePlatform.android => 'ANDROID',
    DevicePlatform.windows => 'WINDOWS',
    DevicePlatform.linux => 'LINUX',
    DevicePlatform.ios => 'IOS',
    DevicePlatform.unknown => 'UNKNOWN',
  };
}

enum TransferType {
  text,
  url,
  image,
  screenshot,
  file,
  folder,
  code,
  json;

  /// Whether payloads of this type are held in memory rather than streamed from
  /// disk. Used to pick the payload source; anything false MUST stream.
  bool get isInlineCandidate => switch (this) {
    TransferType.text ||
    TransferType.url ||
    TransferType.code ||
    TransferType.json => true,
    TransferType.image ||
    TransferType.screenshot ||
    TransferType.file ||
    TransferType.folder => false,
  };
}

enum TransportType { localP2p, cloudRelay }

/// Transfer lifecycle states (PRD §17).
enum TransferStatus {
  created,
  queued,
  discovering,
  connecting,
  transferring,
  verifying,
  completed,
  paused,
  failed,
  cancelled;

  /// Terminal states never transition again.
  bool get isTerminal => switch (this) {
    TransferStatus.completed ||
    TransferStatus.failed ||
    TransferStatus.cancelled => true,
    _ => false,
  };

  /// Whether the transfer is occupying network resources right now.
  bool get isActive => switch (this) {
    TransferStatus.discovering ||
    TransferStatus.connecting ||
    TransferStatus.transferring ||
    TransferStatus.verifying => true,
    _ => false,
  };
}

enum SyncStatus { pending, inFlight, succeeded, failed }
