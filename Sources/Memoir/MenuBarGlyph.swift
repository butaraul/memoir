import AppKit

/// One-colour menu bar version of the app icon: a back card peeking out behind a
/// solid front card with a serif "M" cut out of it. Template image, so macOS tints
/// it for light/dark menu bars and highlights it when clicked. Vector, so it is sharp at any scale.
enum MenuBarGlyph {
    static func image() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current else { return false }

            let front = NSRect(x: 1.5, y: 1.5, width: 11.5, height: 13)
            let back = front.offsetBy(dx: 3.5, dy: 2.5)

            // Back card outline.
            let backPath = NSBezierPath(roundedRect: back.insetBy(dx: 0.6, dy: 0.6), xRadius: 2.6, yRadius: 2.6)
            backPath.lineWidth = 1.2
            NSColor.black.setStroke()
            backPath.stroke()

            // Gap around the front card so the two read as separate sheets.
            ctx.compositingOperation = .destinationOut
            NSBezierPath(roundedRect: front.insetBy(dx: -1.1, dy: -1.1), xRadius: 3.8, yRadius: 3.8).fill()

            // Solid front card.
            ctx.compositingOperation = .sourceOver
            NSColor.black.setFill()
            NSBezierPath(roundedRect: front, xRadius: 2.8, yRadius: 2.8).fill()

            // Serif M knocked out of the front card.
            let font = NSFont(name: "NewYork-Bold", size: 9.6)
                ?? NSFont(name: "Georgia-Bold", size: 9.6)
                ?? NSFont.systemFont(ofSize: 9.6, weight: .bold)
            let m = NSAttributedString(string: "M", attributes: [.font: font, .foregroundColor: NSColor.black])
            // draw(at:) puts the origin at the descender line; centre the cap height on the card.
            let origin = NSPoint(x: front.midX - m.size().width / 2,
                                 y: front.midY - font.capHeight / 2 + font.descender)
            ctx.compositingOperation = .destinationOut
            m.draw(at: origin)
            ctx.compositingOperation = .sourceOver
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Mémoir"
        return image
    }
}
