// Renders the 1024×1024 app icon PNG. Usage: swift make_icon.swift out.png
import AppKit

let size = 1024
guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
    samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
    bytesPerRow: 0, bitsPerPixel: 0) else { fatalError("bitmap") }

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

// Rounded-square body on the standard macOS icon grid.
let body = NSRect(x: 100, y: 100, width: 824, height: 824)
let bodyPath = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)
let gradient = NSGradient(colors: [
    NSColor(red: 1.00, green: 0.62, blue: 0.25, alpha: 1),
    NSColor(red: 0.93, green: 0.29, blue: 0.45, alpha: 1),
    NSColor(red: 0.47, green: 0.27, blue: 0.85, alpha: 1),
])!
gradient.draw(in: bodyPath, angle: -60)

// White card.
let card = NSRect(x: 222, y: 240, width: 580, height: 540)
let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.25)
shadow.shadowBlurRadius = 30
shadow.shadowOffset = NSSize(width: 0, height: -12)
NSGraphicsContext.saveGraphicsState()
shadow.set()
NSColor.white.withAlphaComponent(0.96).setFill()
NSBezierPath(roundedRect: card, xRadius: 72, yRadius: 72).fill()
NSGraphicsContext.restoreGraphicsState()

// "Aa" in a serif face.
let font = NSFont(name: "Georgia-Bold", size: 290) ?? .boldSystemFont(ofSize: 290)
let text = NSAttributedString(string: "Aa", attributes: [
    .font: font,
    .foregroundColor: NSColor(red: 0.20, green: 0.15, blue: 0.35, alpha: 1),
])
let textSize = text.size()
text.draw(at: NSPoint(x: card.midX - textSize.width / 2, y: card.midY - textSize.height / 2 + 30))

// Accent underline.
NSColor(red: 0.93, green: 0.29, blue: 0.45, alpha: 1).setFill()
NSBezierPath(roundedRect: NSRect(x: card.midX - 120, y: 330, width: 240, height: 28),
             xRadius: 14, yRadius: 14).fill()

NSGraphicsContext.restoreGraphicsState()

let png = rep.representation(using: .png, properties: [:])!
try png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
