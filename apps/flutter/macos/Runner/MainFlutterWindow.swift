import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.title = "Squirken"
    // The app draws its own chrome up to the top edge: the title bar is
    // transparent over the Flutter view (the sidebar leaves room for the
    // traffic lights, see `Sidebar`), and an empty unified toolbar gives it
    // the height of the app's toolbar so the lights line up with it.
    self.styleMask.insert(.fullSizeContentView)
    self.titlebarAppearsTransparent = true
    self.titleVisibility = .hidden
    let toolbar = NSToolbar(identifier: "main")
    toolbar.showsBaselineSeparator = false
    self.toolbar = toolbar
    self.toolbarStyle = .unified
    self.minSize = NSSize(width: 1000, height: 620)
    if windowFrame.width < 1280 {
      self.setContentSize(NSSize(width: 1280, height: 800))
      self.center()
    }

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
