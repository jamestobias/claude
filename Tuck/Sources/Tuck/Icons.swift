import AppKit

/// All artwork is drawn in code, so there are no asset catalogs to build or ship.
enum Icons {

    /// The chevron on the item you click. Points left when things are tucked away.
    static func chevron(collapsed: Bool) -> NSImage {
        let name = collapsed ? "chevron.left" : "chevron.right"
        if let symbol = NSImage(systemSymbolName: name, accessibilityDescription: collapsed ? "Show hidden menu bar icons" : "Hide menu bar icons") {
            symbol.isTemplate = true
            return symbol
        }
        return drawn(width: 8) { rect in
            let path = NSBezierPath()
            let inset: CGFloat = 2
            let top = NSPoint(x: collapsed ? rect.maxX - inset : rect.minX + inset, y: rect.maxY - 4)
            let mid = NSPoint(x: collapsed ? rect.minX + inset : rect.maxX - inset, y: rect.midY)
            let bottom = NSPoint(x: top.x, y: rect.minY + 4)
            path.move(to: top)
            path.line(to: mid)
            path.line(to: bottom)
            path.lineWidth = 1.5
            path.stroke()
        }
    }

    /// Grab handle marking the start of the hideable section.
    static let handle: NSImage = drawn(width: 6) { rect in
        NSBezierPath(roundedRect: NSRect(x: rect.midX - 1, y: rect.midY - 6, width: 2, height: 12),
                     xRadius: 1, yRadius: 1).fill()
    }

    /// Grab handle marking the start of the always-hidden section: same idea, dotted.
    static let alwaysHiddenHandle: NSImage = drawn(width: 6) { rect in
        for offset in stride(from: CGFloat(-6), through: 4, by: 4) {
            NSBezierPath(ovalIn: NSRect(x: rect.midX - 1, y: rect.midY + offset, width: 2, height: 2)).fill()
        }
    }

    private static func drawn(width: CGFloat, _ body: @escaping (NSRect) -> Void) -> NSImage {
        let image = NSImage(size: NSSize(width: width, height: 16), flipped: false) { rect in
            NSColor.black.setFill()
            NSColor.black.setStroke()
            body(rect)
            return true
        }
        image.isTemplate = true
        return image
    }
}
