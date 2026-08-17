import Cocoa
import FlutterMacOS

/// Owns the one `FlutterEngine` for the whole process.
///
/// **This is the most important rule on this platform, and the Flutter template
/// gets it wrong for Nexo's shape.**
///
/// A `FlutterViewController()` created without an engine builds its own with
/// `allowHeadlessExecution: NO`. In that configuration, setting the view
/// controller from non-nil to nil *terminates the engine* — so for a menu-bar
/// app whose UI lives in an `NSPopover`, closing the popover kills the Dart VM
/// and every in-flight transfer with it. That is flutter/flutter#114239, open
/// since 2022.
///
/// The engine is created here, before any view exists, and views attach to it.
/// It is a lazy singleton rather than a property set in
/// `applicationDidFinishLaunching` because `MainFlutterWindow.awakeFromNib`
/// runs while the main nib is loading — that is, *before* the app delegate's
/// launch callbacks — so the engine has to be available on first access rather
/// than at a fixed point in the launch sequence.
///
/// See docs/architecture/macos-platform-architecture.md §1.
final class NexoFlutterEngine {
  static let shared = NexoFlutterEngine()

  let engine: FlutterEngine

  /// Retained for the process lifetime. If this token deallocates the activity
  /// ends, so it must be a stored property and not a local.
  private var activityToken: NSObjectProtocol?

  private init() {
    // allowHeadlessExecution: the engine must survive having no view at all.
    engine = FlutterEngine(name: "nexo", project: nil, allowHeadlessExecution: true)
    engine.run(withEntrypoint: nil)
    RegisterGeneratedPlugins(registry: engine)

    // App Nap throttles timers and I/O, which would stall discovery and
    // transfers while the app is idle in the background.
    //
    // `.userInitiatedAllowingIdleSystemSleep` already includes sudden- and
    // automatic-termination protection while excluding idle-system-sleep and
    // display-sleep prevention — one call buys App Nap immunity without keeping
    // the Mac awake. `.background` buys none of it.
    activityToken = ProcessInfo.processInfo.beginActivity(
      options: [.userInitiatedAllowingIdleSystemSleep],
      reason: "Clipboard sync and LAN transfer")
  }
}

@main
class AppDelegate: FlutterAppDelegate {
  /// The template returns `true`. Nexo must keep running with no window open:
  /// it is still advertising on the LAN and still able to accept a transfer.
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return false
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
