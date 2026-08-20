import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var controller: MenuBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSLog("Tuck: launched, pid \(ProcessInfo.processInfo.processIdentifier), bundle \(Bundle.main.bundlePath)")

        if let other = anotherCopy() {
            NSLog("Tuck: pid \(other.processIdentifier) is already running — exiting")
            NSApp.terminate(nil)
            return
        }
        controller = MenuBarController()
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller?.tearDown()
        controller = nil
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }

    /// Two live copies would mean two chevrons fighting over the same slice of
    /// menu bar. Terminated copies do not count: LaunchServices keeps reporting
    /// one for a moment after it dies, and mistaking that for a duplicate would
    /// stop the new copy from ever starting.
    private func anotherCopy() -> NSRunningApplication? {
        guard let bundleID = Bundle.main.bundleIdentifier else { return nil }
        let myPID = NSRunningApplication.current.processIdentifier
        return NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            .first { $0.processIdentifier != myPID && !$0.isTerminated }
    }
}
