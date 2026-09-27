//
// Golden Gate menu bar probe.
//
// macOS 27 rewrote the menu bar as a single window, so the one-window-per-status-item
// arrangement every organiser relied on is gone. The rebuild hinges on a single
// question this script answers: does the Accessibility API still hand out the
// individual menu bar items, and will it let us move them?
//
//   swift probe.swift
//
// Accessibility permission belongs to Terminal, not to this script:
// System Settings > Privacy & Security > Accessibility > enable Terminal.
//

import AppKit
import ApplicationServices

// Attribute names are spelled out rather than taken from the kAX… constants,
// so the probe keeps compiling whatever Apple exports to Swift this year.
private enum AX {
    static let children = "AXChildren"
    static let extrasMenuBar = "AXExtrasMenuBar"
    static let position = "AXPosition"
    static let size = "AXSize"
    static let title = "AXTitle"
    static let help = "AXHelp"
    static let description = "AXDescription"
    static let role = "AXRole"
    static let subrole = "AXSubrole"
    static let identifier = "AXIdentifier"
}

// MARK: - Thin wrappers

private func copyValue(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
    return value
}

private func stringValue(_ element: AXUIElement, _ attribute: String) -> String? {
    copyValue(element, attribute) as? String
}

private func elementValue(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
    guard let value = copyValue(element, attribute),
          CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
    return (value as! AXUIElement)
}

private func children(of element: AXUIElement) -> [AXUIElement] {
    guard let value = copyValue(element, AX.children) else { return [] }
    return value as? [AXUIElement] ?? []
}

private func frame(of element: AXUIElement) -> CGRect? {
    guard let positionValue = copyValue(element, AX.position),
          let sizeValue = copyValue(element, AX.size),
          CFGetTypeID(positionValue) == AXValueGetTypeID(),
          CFGetTypeID(sizeValue) == AXValueGetTypeID() else { return nil }
    var origin = CGPoint.zero
    var size = CGSize.zero
    guard AXValueGetValue((positionValue as! AXValue), .cgPoint, &origin),
          AXValueGetValue((sizeValue as! AXValue), .cgSize, &size) else { return nil }
    return CGRect(origin: origin, size: size)
}

private func actionNames(of element: AXUIElement) -> [String] {
    var names: CFArray?
    guard AXUIElementCopyActionNames(element, &names) == .success else { return [] }
    return (names as? [String]) ?? []
}

private func isSettable(_ element: AXUIElement, _ attribute: String) -> Bool {
    var settable: DarwinBoolean = false
    guard AXUIElementIsAttributeSettable(element, attribute as CFString, &settable) == .success else { return false }
    return settable.boolValue
}

private func attributeNames(of element: AXUIElement) -> [String] {
    var names: CFArray?
    guard AXUIElementCopyAttributeNames(element, &names) == .success else { return [] }
    return (names as? [String]) ?? []
}

// MARK: - Report

struct Item {
    let owner: String
    let bundleID: String
    let role: String
    let label: String
    let frame: CGRect?
    let actions: [String]
    let positionSettable: Bool
    let attributes: [String]
}

print("=== Golden Gate menu bar probe ===")
print("macOS:  \(ProcessInfo.processInfo.operatingSystemVersionString)")
print("screens:\(NSScreen.screens.map { $0.frame })")
print("")

guard AXIsProcessTrusted() else {
    print("Accessibility is NOT granted to this terminal.")
    print("")
    print("Open System Settings > Privacy & Security > Accessibility and switch on")
    print("Terminal (or iTerm), then run this again. The prompt below may also work.")
    let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
    _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
    exit(1)
}
print("Accessibility: granted")
print("")

var items: [Item] = []
var appsWithExtras = 0

for app in NSWorkspace.shared.runningApplications {
    let pid = app.processIdentifier
    guard pid > 0 else { continue }

    let appElement = AXUIElementCreateApplication(pid)
    guard let extras = elementValue(appElement, AX.extrasMenuBar) else { continue }
    appsWithExtras += 1

    for item in children(of: extras) {
        let label = stringValue(item, AX.title)
            ?? stringValue(item, AX.description)
            ?? stringValue(item, AX.help)
            ?? stringValue(item, AX.identifier)
            ?? "—"
        items.append(Item(owner: app.localizedName ?? "?",
                          bundleID: app.bundleIdentifier ?? "?",
                          role: stringValue(item, AX.role) ?? "?",
                          label: label,
                          frame: frame(of: item),
                          actions: actionNames(of: item),
                          positionSettable: isSettable(item, AX.position),
                          attributes: attributeNames(of: item)))
    }
}

print("apps exposing AXExtrasMenuBar: \(appsWithExtras)")
print("menu bar items found:          \(items.count)")
print("")

for item in items {
    let box = item.frame.map { "x=\(Int($0.minX)) y=\(Int($0.minY)) w=\(Int($0.width)) h=\(Int($0.height))" } ?? "no frame"
    print("• \(item.owner)  [\(item.bundleID)]")
    print("    label:    \(item.label)")
    print("    role:     \(item.role)")
    print("    frame:    \(box)")
    print("    actions:  \(item.actions.isEmpty ? "none" : item.actions.joined(separator: ", "))")
    print("    movable:  \(item.positionSettable ? "YES (AXPosition is settable)" : "no")")
    print("    attrs:    \(item.attributes.joined(separator: ", "))")
}

print("")
print("=== verdict ===")

let pressable = items.filter { $0.actions.contains("AXPress") }
let movable = items.filter { $0.positionSettable }
let framed = items.filter { $0.frame != nil }

print("addressable individually: \(items.count)")
print("expose AXPress:           \(pressable.count)")
print("report a frame:           \(framed.count)")
print("AXPosition settable:      \(movable.count)")
print("")

if items.isEmpty {
    print("DEAD END — the single-window menu bar hands out no individual items.")
    print("Nothing can enumerate, move or click them. Install Thaw instead.")
} else if movable.isEmpty {
    print("PARTIAL — items are visible and probably clickable, but none can be moved.")
    print("A panel listing them could still work; hiding them would need another route.")
} else {
    print("GREEN LIGHT — items are individually addressable and \(movable.count) can be moved.")
    print("The panel design in the plan is buildable.")
}
