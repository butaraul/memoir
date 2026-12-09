// Draws the Mémoir app icon (1024 × 1024 PNG) with AppKit.
// Usage: swiftc -O Tools/make-icon.swift -o /tmp/make-icon && /tmp/make-icon out.png
import AppKit

let canvas: CGFloat = 1024
// macOS icon grid: 824 pt body, centred, continuous corner radius ~185.
let body = CGRect(x: 100, y: 100, width: 824, height: 824)
let radius: CGFloat = 185

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func radialGlow(center: CGPoint, radius: CGFloat, color: NSColor) {
    NSGradient(colors: [color, color.withAlphaComponent(0)])!
        .draw(fromCenter: center, radius: 0, toCenter: center, radius: radius, options: [])
}

/// A frosted glass card: translucent fill, top sheen, bright rim.
func glassCard(_ rect: CGRect, angle: CGFloat, fill: CGFloat, drawContent: ((CGRect) -> Void)? = nil) {
    NSGraphicsContext.saveGraphicsState()
    let t = NSAffineTransform()
    t.translateX(by: rect.midX, yBy: rect.midY)
    t.rotate(byDegrees: angle)
    t.translateX(by: -rect.midX, yBy: -rect.midY)
    t.concat()

    let path = NSBezierPath(roundedRect: rect, xRadius: 64, yRadius: 64)

    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = color(0x0A0820, 0.35)
    shadow.shadowBlurRadius = 40
    shadow.shadowOffset = NSSize(width: 0, height: -18)
    shadow.set()
    color(0xFFFFFF, fill).setFill()
    path.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGraphicsContext.saveGraphicsState()
    path.addClip()
    NSGradient(colors: [color(0xFFFFFF, 0.38), color(0xFFFFFF, 0.04)])!.draw(in: rect, angle: -90)
    drawContent?(rect)
    NSGraphicsContext.restoreGraphicsState()

    path.lineWidth = 5
    NSGradient(colors: [color(0xFFFFFF, 0.9), color(0xFFFFFF, 0.15)])!
        .draw(in: path.strokedPath(), angle: -70)
    NSGraphicsContext.restoreGraphicsState()
}

extension NSBezierPath {
    /// Outline of this path's stroke, so it can be filled with a gradient.
    func strokedPath() -> NSBezierPath {
        let cg = self.cgPath.copy(strokingWithWidth: lineWidth, lineCap: .round, lineJoin: .round, miterLimit: 10)
        return NSBezierPath(cgPath: cg)
    }
}

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(canvas), pixelsHigh: Int(canvas),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSGraphicsContext.current?.imageInterpolation = .high

let shape = NSBezierPath(roundedRect: body, xRadius: radius, yRadius: radius)

// Drop shadow under the whole icon.
NSGraphicsContext.saveGraphicsState()
let iconShadow = NSShadow()
iconShadow.shadowColor = color(0x000000, 0.3)
iconShadow.shadowBlurRadius = 24
iconShadow.shadowOffset = NSSize(width: 0, height: -10)
iconShadow.set()
color(0x1B1640).setFill()
shape.fill()
NSGraphicsContext.restoreGraphicsState()

NSGraphicsContext.saveGraphicsState()
shape.addClip()

// Background: deep indigo to teal, with soft colour glows.
NSGradient(colors: [color(0x2A1E6E), color(0x3B2C9E), color(0x137C8F)])!.draw(in: body, angle: -55)
radialGlow(center: CGPoint(x: 260, y: 820), radius: 460, color: color(0x8C6BFF, 0.75))
radialGlow(center: CGPoint(x: 820, y: 220), radius: 420, color: color(0x2EE6D6, 0.55))
radialGlow(center: CGPoint(x: 760, y: 860), radius: 300, color: color(0xFF7AC8, 0.30))

// History: three stacked glass cards, front one with a serif M.
let card = CGRect(x: 232, y: 212, width: 500, height: 560)
glassCard(card.offsetBy(dx: 60, dy: 56), angle: -9, fill: 0.10)
glassCard(card.offsetBy(dx: 30, dy: 28), angle: -4, fill: 0.14)
glassCard(card, angle: 2, fill: 0.20) { rect in
    let font = NSFont(name: "NewYork-Semibold", size: 340)
        ?? NSFont(name: "Georgia-Bold", size: 340)
        ?? NSFont.systemFont(ofSize: 340, weight: .semibold)
    let text = NSAttributedString(string: "M", attributes: [
        .font: font,
        .foregroundColor: NSColor.white.withAlphaComponent(0.95),
    ])
    let size = text.size()
    text.draw(at: CGPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2 + 40))

    // Two "snippet" lines under the letter.
    color(0xFFFFFF, 0.55).setFill()
    NSBezierPath(roundedRect: CGRect(x: rect.minX + 110, y: rect.minY + 120, width: 280, height: 22), xRadius: 11, yRadius: 11).fill()
    color(0xFFFFFF, 0.35).setFill()
    NSBezierPath(roundedRect: CGRect(x: rect.minX + 110, y: rect.minY + 78, width: 190, height: 22), xRadius: 11, yRadius: 11).fill()
}

// Glass rim and top sheen on the icon body.
NSGradient(colors: [color(0xFFFFFF, 0.18), color(0xFFFFFF, 0)])!
    .draw(in: CGRect(x: body.minX, y: body.midY, width: body.width, height: body.height / 2), angle: -90)
NSGraphicsContext.restoreGraphicsState()

shape.lineWidth = 6
NSGraphicsContext.saveGraphicsState()
shape.addClip()
NSGradient(colors: [color(0xFFFFFF, 0.55), color(0xFFFFFF, 0.08), color(0xFFFFFF, 0.25)])!
    .draw(in: shape.strokedPath(), angle: -60)
NSGraphicsContext.restoreGraphicsState()

NSGraphicsContext.current = nil
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png"
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
