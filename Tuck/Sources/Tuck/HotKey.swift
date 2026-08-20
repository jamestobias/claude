import AppKit
import Carbon.HIToolbox

/// A small fixed set of shortcuts, so there is no key recorder UI to build or debug.
enum HotKeyPreset: Int, CaseIterable {
    case off = 0
    case controlCommandB = 1
    case optionCommandB = 2
    case controlOptionCommandH = 3

    var title: String {
        switch self {
        case .off: return "Off"
        case .controlCommandB: return "⌃⌘B"
        case .optionCommandB: return "⌥⌘B"
        case .controlOptionCommandH: return "⌃⌥⌘H"
        }
    }

    /// Virtual key code, or nil when the shortcut is disabled.
    var keyCode: UInt32? {
        switch self {
        case .off: return nil
        case .controlCommandB, .optionCommandB: return UInt32(kVK_ANSI_B)
        case .controlOptionCommandH: return UInt32(kVK_ANSI_H)
        }
    }

    var carbonModifiers: UInt32 {
        switch self {
        case .off: return 0
        case .controlCommandB: return UInt32(controlKey | cmdKey)
        case .optionCommandB: return UInt32(optionKey | cmdKey)
        case .controlOptionCommandH: return UInt32(controlKey | optionKey | cmdKey)
        }
    }
}

/// Carbon hot keys work system-wide without asking for Accessibility permission,
/// which keeps Tuck free of any permission prompts.
final class HotKeyCenter {
    static let shared = HotKeyCenter()

    var onPressed: (() -> Void)?

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?

    private init() {}

    func apply(_ preset: HotKeyPreset) {
        unregister()
        guard let keyCode = preset.keyCode else { return }
        installHandlerIfNeeded()

        let hotKeyID = EventHotKeyID(signature: OSType(0x5455434B), id: 1) // 'TUCK'
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(keyCode,
                                         preset.carbonModifiers,
                                         hotKeyID,
                                         GetApplicationEventTarget(),
                                         0,
                                         &ref)
        if status == noErr {
            hotKeyRef = ref
        } else {
            NSLog("Tuck: could not register \(preset.title) (OSStatus \(status)) — it is probably taken by another app.")
        }
    }

    func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
        hotKeyRef = nil
    }

    func tearDown() {
        unregister()
        if let handlerRef {
            RemoveEventHandler(handlerRef)
        }
        handlerRef = nil
    }

    fileprivate func fire() {
        onPressed?()
    }

    private func installHandlerIfNeeded() {
        guard handlerRef == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        var ref: EventHandlerRef?
        let status = InstallEventHandler(GetApplicationEventTarget(),
                                         tuckHotKeyHandler,
                                         1,
                                         &spec,
                                         nil,
                                         &ref)
        if status == noErr {
            handlerRef = ref
        }
    }
}

/// Free function so it can be used as a C callback (it may not capture context).
private func tuckHotKeyHandler(_ callRef: EventHandlerCallRef?,
                               _ event: EventRef?,
                               _ userData: UnsafeMutableRawPointer?) -> OSStatus {
    DispatchQueue.main.async {
        HotKeyCenter.shared.fire()
    }
    return noErr
}
