import AppKit

// Tuck is a background agent: no Dock icon, no main window, just menu bar items.
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
_ = app.setActivationPolicy(.accessory)
app.run()
