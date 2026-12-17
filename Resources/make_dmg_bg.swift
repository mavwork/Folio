import AppKit
import Foundation

let outputURL = URL(fileURLWithPath: CommandLine.arguments[1])
// 2x Retina for 620x380 pt Finder window
let width: CGFloat = 1240
let height: CGFloat = 760

guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(width),
    pixelsHigh: Int(height),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
) else { exit(1) }

// Set 144 DPI (2x Retina) so Finder renders it at exact 620x380 pt
rep.size = NSSize(width: 620, height: 380)

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
guard let ctx = NSGraphicsContext.current?.cgContext else { exit(1) }
ctx.setAllowsAntialiasing(true)
ctx.setShouldAntialias(true)

let fullRect = NSRect(x: 0, y: 0, width: 620, height: 380)

// 1. Warm matte Braun stone background
let bgGrad = NSGradient(
    starting: NSColor(calibratedRed: 0.961, green: 0.953, blue: 0.929, alpha: 1.0), // #F5F3ED
    ending: NSColor(calibratedRed: 0.914, green: 0.902, blue: 0.871, alpha: 1.0)    // #E9E6DE
)!
bgGrad.draw(in: fullRect, angle: -90)

let charcoal     = NSColor(calibratedRed: 0.106, green: 0.102, blue: 0.090, alpha: 1.0) // #1B1A17
let muted        = NSColor(calibratedRed: 0.522, green: 0.502, blue: 0.459, alpha: 1.0) // #858075
let hairline     = NSColor(calibratedRed: 0.835, green: 0.816, blue: 0.773, alpha: 1.0) // #D5D0C5
let signalOrange = NSColor(calibratedRed: 0.910, green: 0.365, blue: 0.149, alpha: 1.0) // #E85D26

// 2. Top Braun Spec Header Bar
let headerRect = NSRect(x: 0, y: 326, width: 620, height: 54)
NSColor(calibratedRed: 0.918, green: 0.906, blue: 0.878, alpha: 1.0).setFill()
headerRect.fill()

hairline.setFill()
NSRect(x: 0, y: 325, width: 620, height: 1).fill()

// Orange dot + FOLIO title on top-left
signalOrange.setFill()
NSBezierPath(ovalIn: NSRect(x: 28, y: 348, width: 9, height: 9)).fill()

let titleAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 13, weight: .bold),
    .foregroundColor: charcoal,
    .kern: 1.6
]
NSAttributedString(string: "FOLIO", attributes: titleAttrs).draw(at: NSPoint(x: 45, y: 344))

let verAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.monospacedSystemFont(ofSize: 11, weight: .medium),
    .foregroundColor: muted
]
NSAttributedString(string: "v1.0.0  ·  macOS 14+", attributes: verAttrs).draw(at: NSPoint(x: 468, y: 345))

// 3. Subtle recessed landing zones behind icon positions (165, 195) and (455, 195) in Finder top-down -> y = 380 - 195 = 185
let leftZone = NSBezierPath(roundedRect: NSRect(x: 92, y: 112, width: 146, height: 146), xRadius: 24, yRadius: 24)
NSColor(calibratedRed: 0.980, green: 0.973, blue: 0.957, alpha: 0.65).setFill()
leftZone.fill()
hairline.setStroke()
leftZone.lineWidth = 1
leftZone.stroke()

let rightZone = NSBezierPath(roundedRect: NSRect(x: 382, y: 112, width: 146, height: 146), xRadius: 24, yRadius: 24)
NSColor(calibratedRed: 0.980, green: 0.973, blue: 0.957, alpha: 0.65).setFill()
rightZone.fill()
hairline.setStroke()
rightZone.lineWidth = 1
rightZone.setLineDash([4, 4], count: 2, phase: 0)
rightZone.stroke()

// 4. Crisp Braun Signal-Orange Arrow in center (from x=264 to x=356, y=185)
let arrowPath = NSBezierPath()
arrowPath.move(to: NSPoint(x: 266, y: 185))
arrowPath.line(to: NSPoint(x: 350, y: 185))
arrowPath.lineWidth = 2.5
arrowPath.lineCapStyle = .round
signalOrange.setStroke()
arrowPath.stroke()

let headPath = NSBezierPath()
headPath.move(to: NSPoint(x: 339, y: 194))
headPath.line(to: NSPoint(x: 352, y: 185))
headPath.line(to: NSPoint(x: 339, y: 176))
headPath.lineWidth = 2.5
headPath.lineCapStyle = .round
headPath.lineJoinStyle = .round
headPath.stroke()

// 5. Minimalist footer bar
hairline.setFill()
NSRect(x: 0, y: 46, width: 620, height: 1).fill()

let footerAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.monospacedSystemFont(ofSize: 11, weight: .regular),
    .foregroundColor: muted
]
let footerStr = NSAttributedString(string: "Drag Folio to Applications to install", attributes: footerAttrs)
let footerSize = footerStr.size()
footerStr.draw(at: NSPoint(x: (620 - footerSize.width) / 2, y: 17))

NSGraphicsContext.restoreGraphicsState()

guard let png = rep.representation(using: .png, properties: [:]) else { exit(1) }
try png.write(to: outputURL)
print("Rendered DMG background to \(outputURL.path)")
