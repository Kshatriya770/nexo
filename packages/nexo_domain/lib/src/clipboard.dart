import 'package:nexo_core/nexo_core.dart';

import 'enums.dart';

/// How long clipboard history is kept (PRD §31).
///
/// The default is deliberately the *shortest* option. Clipboard content is the
/// most sensitive data Nexo holds — passwords, tokens and one-time codes pass
/// through it constantly — so retention defaults to privacy rather than to
/// convenience. A user who wants history opts in.
enum ClipboardRetention {
  oneHour(Duration(hours: 1)),
  oneDay(Duration(hours: 24)),
  sevenDays(Duration(days: 7)),

  /// No expiry. The stored `expiresAt` is null, not a far-future date, so
  /// "forever" cannot be accidentally reinterpreted by a later retention change.
  forever(null);

  const ClipboardRetention(this.duration);

  /// Null for [forever].
  final Duration? duration;

  /// PRD §31: "Default behavior should favor privacy."
  static const ClipboardRetention defaultRetention = ClipboardRetention.oneHour;

  /// The absolute expiry stamped onto an item created at [createdAt].
  ///
  /// Computed once, at write time. Expiry must never be derived from the
  /// *current* retention setting when reading, because lengthening the setting
  /// would then resurrect items the user believed were already gone.
  DateTime? expiryFor(DateTime createdAt) {
    final d = duration;
    return d == null ? null : createdAt.add(d);
  }
}

/// One entry in the local clipboard history (PRD §28–§31).
///
/// [contentType] deliberately reuses [TransferType] rather than introducing a
/// parallel enum: a clipboard item *is* a transferable payload, and two enums
/// describing the same concept is the duplication CLAUDE.md rule 7 forbids.
final class ClipboardItem {
  const ClipboardItem({
    required this.id,
    required this.content,
    required this.contentType,
    required this.sourceDeviceId,
    required this.createdAt,
    this.isSensitive = false,
    this.expiresAt,
  });

  /// ULID, so history sorts by creation time without a separate index.
  final String id;

  /// The clipboard payload. Never logged (PRD §43) — see [toString].
  final String content;

  final TransferType contentType;

  /// True when the source marked the content confidential (macOS concealed
  /// type / Android `EXTRA_IS_SENSITIVE`), or when Nexo's own conservative
  /// detection flagged it (PRD §30). Sensitive items are never auto-synced.
  final bool isSensitive;

  /// Which device put this on the clipboard. This is what breaks the sync loop
  /// in PRD §29: an item that came from a peer must not be echoed back to it.
  final String sourceDeviceId;

  final DateTime createdAt;

  /// Absolute expiry, stamped at write time from [ClipboardRetention].
  /// Null means [ClipboardRetention.forever].
  final DateTime? expiresAt;

  bool get expires => expiresAt != null;

  /// Expiry is inclusive: an item is gone the instant its deadline is reached.
  bool isExpiredAt(DateTime now) {
    final at = expiresAt;
    return at != null && !at.isAfter(now);
  }

  ClipboardItem copyWith({
    bool? isSensitive,
    DateTime? expiresAt,
    bool clearExpiry = false,
  }) {
    return ClipboardItem(
      id: id,
      content: content,
      contentType: contentType,
      sourceDeviceId: sourceDeviceId,
      createdAt: createdAt,
      isSensitive: isSensitive ?? this.isSensitive,
      expiresAt: clearExpiry ? null : (expiresAt ?? this.expiresAt),
    );
  }

  @override
  bool operator ==(Object other) => other is ClipboardItem && other.id == id;

  @override
  int get hashCode => id.hashCode;

  /// Redacts [content]. Clipboard plaintext must never reach a log, a crash
  /// report or an error message (PRD §43).
  @override
  String toString() =>
      'ClipboardItem($id, ${contentType.name}, ${redact(content)}'
      '${isSensitive ? ', sensitive' : ''})';
}
