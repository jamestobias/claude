import AppKit

/// Tuck hides icons the same way the menu bar itself does when it runs out of room:
/// an empty status item is made absurdly wide, which shoves everything to its left
/// past the edge of the screen. Nothing is faked, nothing is redrawn, and macOS
/// never asks for a permission.
final class MenuBarController: NSObject {

    private enum Metrics {
        /// Width of the grab handle shown while a section is open.
        static let handle: CGFloat = 10

        /// Just wide enough to shove everything to its left past the edge of the
        /// widest attached display. Deliberately not an absurd number like
        /// 10,000: macOS can decline to lay out an item that cannot fit at all.
        static var push: CGFloat {
            let widest = NSScreen.screens.map { $0.frame.width }.max() ?? 1_920
            return widest + 200
        }
    }

    private enum Autosave {
        static let toggle = "Tuck.toggle"
        static let handle = "Tuck.handle"
        static let alwaysHidden = "Tuck.alwaysHidden"
        static let all = [toggle, handle, alwaysHidden]
    }

    private let toggleItem: NSStatusItem
    private let handleItem: NSStatusItem
    private var alwaysHiddenItem: NSStatusItem?

    private let prefs = Preferences.shared
    private var autoHideTimer: Timer?

    private var hiddenSectionOpen = false
    private var alwaysHiddenSectionOpen = false
    private var warnedAboutSpace = false

    /// Must run before any status item exists: macOS reads an item's stored
    /// position at the moment it is created, not afterwards.
    private static func prepareLayout() {
        Preferences.shared.seedStatusItemPositions([
            (name: Autosave.toggle, offset: 0),
            (name: Autosave.handle, offset: 40),
            (name: Autosave.alwaysHidden, offset: 80)
        ])
    }

    override init() {
        MenuBarController.prepareLayout()
        toggleItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        handleItem = NSStatusBar.system.statusItem(withLength: Metrics.push)
        super.init()

        toggleItem.autosaveName = Autosave.toggle
        if let button = toggleItem.button {
            button.target = self
            button.action = #selector(toggleClicked(_:))
            _ = button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.toolTip = "Tuck — click to show or hide menu bar icons"
        }

        handleItem.autosaveName = Autosave.handle
        handleItem.button?.toolTip = "Icons to the left of this handle get tucked away"

        if prefs.alwaysHiddenSection {
            makeAlwaysHiddenItem()
        }

        HotKeyCenter.shared.onPressed = { [weak self] in
            self?.toggleHiddenSection()
        }
        HotKeyCenter.shared.apply(prefs.hotKey)

        NSLog("Tuck: created status items (alwaysHidden=\(prefs.alwaysHiddenSection), startCollapsed=\(prefs.collapseOnLaunch))")
        apply(hidden: !prefs.collapseOnLaunch, alwaysHidden: false)
        verifyPlacement()
    }

    /// macOS silently drops status items when the menu bar has no room left,
    /// which on a notched Mac happens sooner than you would think. Without this
    /// check Tuck would just look broken: running, but nowhere to be seen.
    private func verifyPlacement() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            guard let self else { return }
            let frame = self.toggleItem.button?.window?.frame ?? .zero
            let placed = frame.width > 1 && NSScreen.screens.contains { $0.frame.intersects(frame) }
            NSLog("Tuck: chevron frame \(frame) placed=\(placed) visible=\(self.toggleItem.isVisible) push=\(Metrics.push) screens=\(NSScreen.screens.map { $0.frame })")

            guard !placed, !self.warnedAboutSpace else { return }
            self.warnedAboutSpace = true
            self.alert(title: "No room in the menu bar", body: """
            macOS could not find anywhere to put Tuck's chevron, which almost always means the menu bar is already full. Macs with a notch run out of room early, and items that do not fit are dropped without warning.

            Quit one menu bar app to free up a slot, then open Tuck again. Once its chevron is showing, Tuck can hide the rest for you.
            """)
        }
    }

    func tearDown() {
        autoHideTimer?.invalidate()
        HotKeyCenter.shared.tearDown()
        NSStatusBar.system.removeStatusItem(toggleItem)
        NSStatusBar.system.removeStatusItem(handleItem)
        if let alwaysHiddenItem {
            NSStatusBar.system.removeStatusItem(alwaysHiddenItem)
        }
    }

    // MARK: - Showing and hiding

    private func apply(hidden showHidden: Bool, alwaysHidden showAlwaysHidden: Bool) {
        hiddenSectionOpen = showHidden
        alwaysHiddenSectionOpen = showHidden && showAlwaysHidden

        handleItem.length = hiddenSectionOpen ? Metrics.handle : Metrics.push
        handleItem.button?.image = hiddenSectionOpen ? Icons.handle : nil

        if let alwaysHiddenItem {
            alwaysHiddenItem.length = alwaysHiddenSectionOpen ? Metrics.handle : Metrics.push
            alwaysHiddenItem.button?.image = alwaysHiddenSectionOpen ? Icons.alwaysHiddenHandle : nil
        }

        toggleItem.button?.image = Icons.chevron(collapsed: !hiddenSectionOpen)

        scheduleAutoHide()
    }

    private func toggleHiddenSection() {
        apply(hidden: !hiddenSectionOpen, alwaysHidden: false)
    }

    private func toggleEverything() {
        let reveal = !(hiddenSectionOpen && alwaysHiddenSectionOpen)
        apply(hidden: reveal, alwaysHidden: reveal)
    }

    private func scheduleAutoHide() {
        autoHideTimer?.invalidate()
        autoHideTimer = nil
        let delay = prefs.autoHideDelay
        guard hiddenSectionOpen, delay > 0 else { return }
        autoHideTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            self?.apply(hidden: false, alwaysHidden: false)
        }
    }

    private func makeAlwaysHiddenItem() {
        guard alwaysHiddenItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: Metrics.push)
        item.autosaveName = Autosave.alwaysHidden
        item.button?.toolTip = "Icons to the left of this handle stay hidden until you ⌥-click Tuck"
        alwaysHiddenItem = item
    }

    private func removeAlwaysHiddenItem() {
        guard let item = alwaysHiddenItem else { return }
        NSStatusBar.system.removeStatusItem(item)
        alwaysHiddenItem = nil
    }

    // MARK: - Clicks

    @objc private func toggleClicked(_ sender: Any?) {
        guard let event = NSApp.currentEvent else {
            toggleHiddenSection()
            return
        }

        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            showMenu()
        } else if event.modifierFlags.contains(.option), prefs.alwaysHiddenSection {
            toggleEverything()
        } else {
            toggleHiddenSection()
        }
    }

    private func showMenu() {
        let menu = buildMenu()
        toggleItem.menu = menu
        toggleItem.button?.performClick(nil)
        toggleItem.menu = nil
    }

    // MARK: - Menu

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()

        menu.addItem(item(hiddenSectionOpen ? "Hide Icons" : "Show Icons", #selector(menuToggle)))

        if prefs.alwaysHiddenSection {
            menu.addItem(item(alwaysHiddenSectionOpen ? "Hide Everything" : "Show Everything", #selector(menuToggleEverything)))
        }

        menu.addItem(.separator())

        let autoHide = NSMenuItem(title: "Hide Again After", action: nil, keyEquivalent: "")
        autoHide.submenu = autoHideSubmenu()
        menu.addItem(autoHide)

        let shortcut = NSMenuItem(title: "Shortcut", action: nil, keyEquivalent: "")
        shortcut.submenu = shortcutSubmenu()
        menu.addItem(shortcut)

        let alwaysHidden = item("Always-Hidden Section", #selector(menuToggleAlwaysHiddenSection))
        alwaysHidden.state = prefs.alwaysHiddenSection ? .on : .off
        menu.addItem(alwaysHidden)

        let collapseOnLaunch = item("Start Hidden", #selector(menuToggleCollapseOnLaunch))
        collapseOnLaunch.state = prefs.collapseOnLaunch ? .on : .off
        menu.addItem(collapseOnLaunch)

        let login = item("Open at Login", #selector(menuToggleLoginItem))
        login.state = LoginItem.isEnabled ? .on : .off
        menu.addItem(login)

        menu.addItem(.separator())
        menu.addItem(item("How to Arrange Icons…", #selector(menuShowHelp)))
        menu.addItem(item("Reset Icon Positions", #selector(menuResetPositions)))
        menu.addItem(.separator())
        menu.addItem(item("Quit Tuck", #selector(menuQuit)))

        return menu
    }

    private func autoHideSubmenu() -> NSMenu {
        let submenu = NSMenu()
        let options: [(String, TimeInterval)] = [
            ("Never", 0), ("5 seconds", 5), ("10 seconds", 10),
            ("30 seconds", 30), ("1 minute", 60)
        ]
        for (title, delay) in options {
            let entry = item(title, #selector(menuSetAutoHide(_:)))
            entry.tag = Int(delay)
            entry.state = prefs.autoHideDelay == delay ? .on : .off
            submenu.addItem(entry)
        }
        return submenu
    }

    private func shortcutSubmenu() -> NSMenu {
        let submenu = NSMenu()
        for preset in HotKeyPreset.allCases {
            let entry = item(preset.title, #selector(menuSetShortcut(_:)))
            entry.tag = preset.rawValue
            entry.state = prefs.hotKey == preset ? .on : .off
            submenu.addItem(entry)
        }
        return submenu
    }

    private func item(_ title: String, _ action: Selector) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: action, keyEquivalent: "")
        entry.target = self
        return entry
    }

    // MARK: - Menu actions

    @objc private func menuToggle() {
        toggleHiddenSection()
    }

    @objc private func menuToggleEverything() {
        toggleEverything()
    }

    @objc private func menuSetAutoHide(_ sender: NSMenuItem) {
        prefs.autoHideDelay = TimeInterval(sender.tag)
        scheduleAutoHide()
    }

    @objc private func menuSetShortcut(_ sender: NSMenuItem) {
        let preset = HotKeyPreset(rawValue: sender.tag) ?? .off
        prefs.hotKey = preset
        HotKeyCenter.shared.apply(preset)
    }

    @objc private func menuToggleAlwaysHiddenSection() {
        let enabled = !prefs.alwaysHiddenSection
        prefs.alwaysHiddenSection = enabled
        if enabled {
            makeAlwaysHiddenItem()
            apply(hidden: true, alwaysHidden: true)
            alert(title: "Always-hidden section added",
                  body: "A dotted handle appeared in your menu bar. ⌘-drag icons to the left of it and they will only show up when you ⌥-click Tuck.")
        } else {
            removeAlwaysHiddenItem()
            apply(hidden: hiddenSectionOpen, alwaysHidden: false)
        }
    }

    @objc private func menuToggleCollapseOnLaunch() {
        prefs.collapseOnLaunch.toggle()
    }

    @objc private func menuToggleLoginItem() {
        let enabled = !LoginItem.isEnabled
        if let message = LoginItem.set(enabled) {
            alert(title: "Could not update your login items", body: message)
        }
    }

    @objc private func menuShowHelp() {
        alert(title: "Arranging your menu bar", body: """
        Hold ⌘ and drag any menu bar icon to move it.

        • Icons LEFT of the ▏handle are tucked away when Tuck is collapsed.
        • Icons RIGHT of it stay visible all the time.
        • Keep the chevron itself furthest right, next to the clock.

        Click the chevron to show or hide, or press \(prefs.hotKey.title).
        Right-click the chevron for this menu.
        """)
    }

    @objc private func menuResetPositions() {
        prefs.forgetStatusItemPositions(autosaveNames: Autosave.all)
        alert(title: "Positions cleared",
              body: "Quit and reopen Tuck. Its chevron and handles will claim their default spots next to the clock again.")
    }

    @objc private func menuQuit() {
        NSApp.terminate(nil)
    }

    private func alert(title: String, body: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = body
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        _ = alert.runModal()
    }
}
