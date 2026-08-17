import 'package:nexo_core/nexo_core.dart';

import 'clipboard_content.dart';

/// The pinned contract from `docs/architecture/shared-contracts.md`.
///
/// **Do not change these signatures.** If an implementation cannot satisfy
/// them, report the conflict to the Lead Agent.
abstract interface class ClipboardMonitor {
  /// Emits only genuine local changes. Implementations MUST suppress echoes of
  /// content Nexo itself wrote, or clipboard sync will loop (PRD §29).
  ///
  /// On Android this stream is silent by construction: the platform forbids
  /// background clipboard reads and a `Service` can never satisfy the focus
  /// gate (ADR-009). Android→Mac arrives through the share sheet, the quick
  /// settings tile or the notification action instead — see `ShareInbox`.
  Stream<ClipboardEvent> get changes;

  Future<Result<void>> start();
  Future<void> stop();

  Future<Result<ClipboardContent?>> read();

  /// `markAsNexoOrigin` tags the write so our own monitor ignores it.
  Future<Result<void>> write(
    ClipboardContent content, {
    bool markAsNexoOrigin = true,
  });
}
