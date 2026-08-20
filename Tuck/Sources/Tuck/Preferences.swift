import Foundation

/// Everything Tuck remembers, stored in the app's UserDefaults.
final class Preferences {
    static let shared = Preferences()

    private enum Key {
        static let autoHideDelay = "autoHideDelay"
        static let alwaysHiddenSection = "alwaysHiddenSection"
        static let hotKeyID = "hotKeyID"
        static let collapseOnLaunch = "collapseOnLaunch"
        static let didSeedPositions = "didSeedPositions"
    }

    /// macOS stores where each status item sits under this key. The value is a
    /// distance from the right hand edge of the menu bar, so a small number
    /// means "as close to the clock as an ordinary app is allowed to get".
    private static func positionKey(_ autosaveName: String) -> String {
        "NSStatusItem Preferred Position \(autosaveName)"
    }

    private let defaults = UserDefaults.standard

    private init() {
        defaults.register(defaults: [
            Key.autoHideDelay: 0.0,
            Key.alwaysHiddenSection: false,
            Key.hotKeyID: HotKeyPreset.controlCommandB.rawValue,
            Key.collapseOnLaunch: true
        ])
    }

    /// Seconds to wait before collapsing again. 0 means "stay open until I say so".
    var autoHideDelay: TimeInterval {
        get { defaults.double(forKey: Key.autoHideDelay) }
        set { defaults.set(newValue, forKey: Key.autoHideDelay) }
    }

    /// Adds a second divider for icons you never want to see.
    var alwaysHiddenSection: Bool {
        get { defaults.bool(forKey: Key.alwaysHiddenSection) }
        set { defaults.set(newValue, forKey: Key.alwaysHiddenSection) }
    }

    var hotKey: HotKeyPreset {
        get { HotKeyPreset(rawValue: defaults.integer(forKey: Key.hotKeyID)) ?? .off }
        set { defaults.set(newValue.rawValue, forKey: Key.hotKeyID) }
    }

    var collapseOnLaunch: Bool {
        get { defaults.bool(forKey: Key.collapseOnLaunch) }
        set { defaults.set(newValue, forKey: Key.collapseOnLaunch) }
    }

    /// Left to itself macOS drops a brand new status item at the left hand end
    /// of the icons, which is the one place Tuck is useless: everything worth
    /// hiding ends up to its right. Claim positions near the clock instead, once,
    /// before the items are created. After that the user's own dragging wins.
    func seedStatusItemPositions(_ offsetsByAutosaveName: [(name: String, offset: Double)]) {
        guard !defaults.bool(forKey: Key.didSeedPositions) else { return }
        for entry in offsetsByAutosaveName {
            defaults.set(entry.offset, forKey: Preferences.positionKey(entry.name))
        }
        defaults.set(true, forKey: Key.didSeedPositions)
    }

    func forgetStatusItemPositions(autosaveNames: [String]) {
        for name in autosaveNames {
            defaults.removeObject(forKey: Preferences.positionKey(name))
        }
        defaults.removeObject(forKey: Key.didSeedPositions)
    }
}
