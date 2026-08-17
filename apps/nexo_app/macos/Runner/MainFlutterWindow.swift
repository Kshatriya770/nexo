import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    // Attach to the engine the process already owns. NEVER `FlutterViewController()`:
    // that creates a second engine, with allowHeadlessExecution: NO, which dies
    // the moment its view controller goes away. See NexoFlutterEngine.
    let flutterViewController = FlutterViewController(
      engine: NexoFlutterEngine.shared.engine,
      nibName: nil,
      bundle: nil)

    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    // Plugins are registered once, against the engine, in NexoFlutterEngine.
    // Registering again here would install every plugin twice.

    super.awakeFromNib()
  }
}
