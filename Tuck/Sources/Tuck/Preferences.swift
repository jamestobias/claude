import Foundation

/// Everything Tuck remembers, stored in the app's UserDefaults.
final class Preferences {
    static let shared = Preferences()

    private enum Key {
        static let autoHideDelay = "autoHideDelay"
        static let alwaysHiddenSection = "alwaysHiddenSection"
        static let hotKeyID = "hotKeyID"
        static let collapseOnLaunch = "collapseOnLaunch"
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

    /// macOS stores dragged status item positions under this key prefix.
    func forgetStatusItemPositions(autosaveNames: [String]) {
        for name in autosaveNames {
            defaults.removeObject(forKey: "NSStatusItem Preferred Position \(name)")
        }
    }
}
