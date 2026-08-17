/// The native side of the clipboard bridge, expressed as an interface so that
/// every decision worth testing can be tested in plain Dart against a fake.
///
/// This mirrors what `MdnsBackend` does for discovery: the plugin binding is
/// dumb and the logic sits above it. The rule for anything added here is that
/// it must be a *translation*, never a *decision*.
library;

/// Whether the platform will let Nexo see the clipboard at all.
///
/// macOS 15.4 shipped the machinery for an iOS-style pasteboard permission
/// (`NSPasteboard.accessBehavior`). It is still behind a developer-preview flag
/// on macOS 27, but enforcement is an OS-default decision that can land in a
/// point release with no new API. When it does, Nexo must degrade to
/// "clipboard sync paused", not break — so the state is modelled now rather
/// than discovered later.
enum ClipboardAccess {
  /// Reads succeed.
  granted,

  /// The platform will refuse content reads. The manual "Send clipboard now"
  /// path still works: user-originated, paste-related access is always allowed.
  denied,

  /// The platform exposes no way to ask in advance. This is macOS today, and
  /// Android always.
  unknown,
}

/// What the current platform can actually do, as reported by the native side.
///
/// Not on [ClipboardMonitor] because that interface is pinned by
/// `shared-contracts.md`. The Networking Agent hit the same wall with
/// `DiscoveryStatus` and correctly declined to widen a pinned interface; this
/// follows their precedent and is reported to the Lead rather than merged in.
final class ClipboardCapabilities {
  const ClipboardCapabilities({
    required this.canMonitorAutomatically,
    required this.canReadOnDemand,
    required this.canWrite,
    this.access = ClipboardAccess.unknown,
  });

  /// macOS: true (polled). Android: **false, permanently** — see ADR-009.
  final bool canMonitorAutomatically;

  /// macOS: true. Android: true only while an Activity of ours holds window
  /// focus, which is exactly what `ClipboardCaptureActivity` exists to arrange.
  final bool canReadOnDemand;

  /// True on both. Writing is not focus-gated on Android, which is what makes
  /// the Mac→Android direction automatic.
  final bool canWrite;

  final ClipboardAccess access;

  @override
  String toString() =>
      'ClipboardCapabilities(monitor: $canMonitorAutomatically, '
      'read: $canReadOnDemand, write: $canWrite, access: ${access.name})';
}

/// A change the platform noticed, **without its content**.
///
/// Content is deliberately absent. The native side reports *that* the
/// pasteboard changed and *which types* it now declares; Dart decides whether
/// the item may be read at all, and only then asks for it. That is what makes
/// the sensitive-type filter a real, testable decision instead of a list buried
/// in Swift, and it is what lets the blocked-type list be user-extensible.
///
/// The native side additionally enforces its own hard-coded copy of the list
/// and will never return content for an item it considers concealed, so a bug
/// up here cannot leak a password.
final class ClipboardChangeNotice {
  const ClipboardChangeNotice({
    required this.changeCount,
    required this.types,
  });

  /// The platform's monotonically increasing change counter
  /// (`NSPasteboard.changeCount`). Passed back to [ClipboardChannel.readText]
  /// so a read that races another app's copy returns null instead of the wrong
  /// content.
  final int changeCount;

  /// Type identifiers the pasteboard currently declares — UTIs on macOS. Used
  /// only for the concealed/transient filter; never for classification, which
  /// is done on the content.
  final List<String> types;

  @override
  String toString() =>
      'ClipboardChangeNotice($changeCount, ${types.length} types)';
}

/// Thin binding over the platform channel. One implementation per transport
/// mechanism; the real one is [MethodChannelClipboard].
abstract interface class ClipboardChannel {
  /// Change notices from the native poller. Never carries content.
  Stream<ClipboardChangeNotice> get notices;

  Future<ClipboardCapabilities> capabilities();

  /// Starts the native poller. A no-op on platforms that cannot monitor.
  Future<void> startMonitoring({required Duration pollInterval});
  Future<void> stopMonitoring();

  /// Reads the clipboard as text.
  ///
  /// Returns null when there is no text, when the platform refused the read, or
  /// when [expectedChangeCount] is supplied and the pasteboard has moved on
  /// since. Never throws for those cases — they are ordinary outcomes.
  Future<String?> readText({int? expectedChangeCount});

  /// Writes [text], marking it sensitive so the platform redacts it in previews
  /// (`ClipDescription.EXTRA_IS_SENSITIVE` on Android).
  ///
  /// Returns the platform change counter *after* the write, which is what
  /// echo suppression keys on, or null on platforms that have no such counter.
  Future<int?> writeText(String text, {required bool isSensitive});
}
