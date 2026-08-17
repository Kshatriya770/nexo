import 'package:nexo_core/nexo_core.dart';
import 'package:nexo_domain/nexo_domain.dart';

/// A clipboard payload, independent of which platform produced it.
///
/// **Contract gap.** `shared-contracts.md` §"Platform contracts" names
/// `ClipboardContent` in [ClipboardMonitor]'s signature but never defines it —
/// the same gap the Lead recorded for `CancellationToken`, `ClipboardItem` and
/// `SyncQueueItem`. It is defined here, in the package the contract assigns it
/// to, rather than in `nexo_domain`, which this agent does not own. If the Lead
/// would rather it lived in the domain layer, moving it is a one-line import
/// change for every consumer.
///
/// Text only, deliberately. PRD §28 lists images as "where platform support
/// allows"; nothing in Nexo can yet stream an image payload out of a
/// pasteboard, and a `bytes` field that is always null would be a claim the
/// implementation does not honour (PRD §33).
final class ClipboardContent {
  const ClipboardContent({
    required this.text,
    required this.type,
    this.isSensitive = false,
  });

  /// The payload. Never logged (PRD §43) — see [toString].
  final String text;

  /// Reuses [TransferType] rather than adding a parallel enum, for the reason
  /// given on [ClipboardItem.contentType].
  final TransferType type;

  /// True when the *source* marked this confidential (macOS concealed type,
  /// Android `EXTRA_IS_SENSITIVE`) or Nexo's own conservative detection flagged
  /// it. Travels with the content so a password copied on the Mac stays
  /// concealed on Android (ADR-009).
  final bool isSensitive;

  ClipboardContent copyWith({TransferType? type, bool? isSensitive}) =>
      ClipboardContent(
        text: text,
        type: type ?? this.type,
        isSensitive: isSensitive ?? this.isSensitive,
      );

  @override
  bool operator ==(Object other) =>
      other is ClipboardContent &&
      other.text == text &&
      other.type == type &&
      other.isSensitive == isSensitive;

  @override
  int get hashCode => Object.hash(text, type, isSensitive);

  @override
  String toString() =>
      'ClipboardContent(${type.name}, ${redact(text)}'
      '${isSensitive ? ', sensitive' : ''})';
}

/// A genuine local clipboard change, as emitted by [ClipboardMonitor.changes].
final class ClipboardEvent {
  ClipboardEvent({required this.content, required this.at, bool? isSensitive})
    : isSensitive = isSensitive ?? content.isSensitive;

  final ClipboardContent content;
  final DateTime at;

  /// True if the source app marked it confidential (macOS concealed type /
  /// Android `EXTRA_IS_SENSITIVE`). Nexo must never auto-sync these.
  final bool isSensitive;

  @override
  String toString() =>
      'ClipboardEvent($content, at: ${at.toIso8601String()}'
      '${isSensitive ? ', sensitive' : ''})';
}
