import AppKit
import CoreGraphics

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: swift scripts/render-icon.swift <output-1024.png>\n", stderr)
    exit(2)
}

let outPath = CommandLine.arguments[1]
let size: CGFloat = 1024

let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(size),
    pixelsHigh: Int(size),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!

NSGraphicsContext.saveGraphicsState()
let ctx = NSGraphicsContext(bitmapImageRep: rep)!
NSGraphicsContext.current = ctx
let cg = ctx.cgContext

// Transparent outer canvas (Apple HIG macOS icon padding: 100px margin around 824px squircle)
cg.clear(CGRect(x: 0, y: 0, width: size, height: size))

let inset: CGFloat = 100
let cardRect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
let cornerRadius: CGFloat = 186

func squirclePath(in rect: CGRect, radius: CGFloat) -> CGPath {
    NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).cgPath
}

let mainPath = squirclePath(in: cardRect, radius: cornerRadius)

// Soft outer drop shadow matching macOS HIG
cg.saveGState()
cg.setShadow(offset: CGSize(width: 0, height: -18), blur: 34, color: NSColor(white: 0, alpha: 0.45).cgColor)
cg.addPath(mainPath)
cg.setFillColor(NSColor(red: 0.04, green: 0.05, blue: 0.08, alpha: 1).cgColor)
cg.fillPath()
cg.restoreGState()

// Clip inside squircle
cg.saveGState()
cg.addPath(mainPath)
cg.clip()

let cs = CGColorSpaceCreateDeviceRGB()

// Deep obsidian metallic gradient
if let bgGrad = CGGradient(colorsSpace: cs, colors: [
    NSColor(red: 0.11, green: 0.13, blue: 0.19, alpha: 1).cgColor,
    NSColor(red: 0.055, green: 0.065, blue: 0.095, alpha: 1).cgColor,
    NSColor(red: 0.025, green: 0.03, blue: 0.048, alpha: 1).cgColor
] as CFArray, locations: [0.0, 0.55, 1.0]) {
    cg.drawLinearGradient(bgGrad, start: CGPoint(x: size / 2, y: cardRect.maxY), end: CGPoint(x: size / 2, y: cardRect.minY), options: [])
}

// Subtle atmospheric blue-cyan glow behind gauge
if let glow = CGGradient(colorsSpace: cs, colors: [
    NSColor(red: 0.23, green: 0.51, blue: 0.96, alpha: 0.34).cgColor,
    NSColor(red: 0.13, green: 0.83, blue: 0.93, alpha: 0.12).cgColor,
    NSColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 0.0).cgColor
] as CFArray, locations: [0.0, 0.45, 1.0]) {
    cg.drawRadialGradient(glow, startCenter: CGPoint(x: 512, y: 470), startRadius: 0, endCenter: CGPoint(x: 512, y: 470), endRadius: 370, options: [])
}

// Top Dynamic Island hardware notch accent integrated cleanly at top edge of squircle
let notchW: CGFloat = 310
let notchH: CGFloat = 76
let notchRect = CGRect(x: (size - notchW) / 2, y: cardRect.maxY - notchH + 14, width: notchW, height: notchH)
let notchPath = NSBezierPath(roundedRect: notchRect, xRadius: 34, yRadius: 34).cgPath
cg.addPath(notchPath)
cg.setFillColor(NSColor(red: 0.01, green: 0.012, blue: 0.018, alpha: 1).cgColor)
cg.fillPath()
cg.addPath(notchPath)
cg.setStrokeColor(NSColor(white: 1.0, alpha: 0.14).cgColor)
cg.setLineWidth(3)
cg.strokePath()

// Subtle blue status dot + green ROI dot inside the notch pill
cg.saveGState()
cg.setShadow(offset: .zero, blur: 14, color: NSColor(red: 0.23, green: 0.51, blue: 0.96, alpha: 0.9).cgColor)
cg.setFillColor(NSColor(red: 0.28, green: 0.58, blue: 1.0, alpha: 1).cgColor)
cg.fillEllipse(in: CGRect(x: notchRect.minX + 36, y: notchRect.minY + 23, width: 18, height: 18))
cg.restoreGState()

cg.setFillColor(NSColor(red: 0.12, green: 0.15, blue: 0.22, alpha: 1).cgColor)
cg.fillEllipse(in: CGRect(x: size / 2 - 9, y: notchRect.minY + 23, width: 18, height: 18))

cg.saveGState()
cg.setShadow(offset: .zero, blur: 14, color: NSColor(red: 0.13, green: 0.77, blue: 0.37, alpha: 0.85).cgColor)
cg.setFillColor(NSColor(red: 0.24, green: 0.86, blue: 0.48, alpha: 1).cgColor)
cg.fillEllipse(in: CGRect(x: notchRect.maxX - 54, y: notchRect.minY + 23, width: 18, height: 18))
cg.restoreGState()

// Precision Gauge Center
let center = CGPoint(x: 512, y: 438)
let radius: CGFloat = 232
let startAngle: CGFloat = 212 * .pi / 180   // lower-left
let endAngle: CGFloat = -32 * .pi / 180     // lower-right (clockwise sweep = 244 deg)

// Subtle radial tick marks inside gauge
for i in 0...16 {
    let t = CGFloat(i) / 16.0
    let deg = 212.0 - t * 244.0
    let rad = deg * .pi / 180.0
    let isMajor = (i % 4 == 0)
    let rOuter = radius - 38
    let rInner = rOuter - (isMajor ? 24 : 13)
    let p1 = CGPoint(x: center.x + cos(rad) * rInner, y: center.y + sin(rad) * rInner)
    let p2 = CGPoint(x: center.x + cos(rad) * rOuter, y: center.y + sin(rad) * rOuter)
    cg.beginPath()
    cg.move(to: p1)
    cg.addLine(to: p2)
    cg.setStrokeColor(NSColor(white: 1.0, alpha: isMajor ? 0.36 : 0.15).cgColor)
    cg.setLineWidth(isMajor ? 5.5 : 3.5)
    cg.setLineCap(.round)
    cg.strokePath()
}

// Background gauge track
cg.beginPath()
cg.addArc(center: center, radius: radius, startAngle: startAngle, endAngle: endAngle, clockwise: true)
cg.setStrokeColor(NSColor(white: 1.0, alpha: 0.11).cgColor)
cg.setLineWidth(44)
cg.setLineCap(.round)
cg.strokePath()

// Active gradient gauge arc (~76% filled, Blue -> Cyan -> Emerald)
let activeEnd: CGFloat = (212.0 - 0.78 * 244.0) * .pi / 180.0
cg.saveGState()
let arcPath = CGMutablePath()
arcPath.addArc(center: center, radius: radius, startAngle: startAngle, endAngle: activeEnd, clockwise: true)
let strokedArc = arcPath.copy(strokingWithWidth: 44, lineCap: .round, lineJoin: .round, miterLimit: 10)
cg.setShadow(offset: .zero, blur: 26, color: NSColor(red: 0.18, green: 0.65, blue: 0.96, alpha: 0.45).cgColor)
cg.addPath(strokedArc)
cg.clip()
if let arcGrad = CGGradient(colorsSpace: cs, colors: [
    NSColor(red: 0.23, green: 0.51, blue: 0.98, alpha: 1).cgColor,
    NSColor(red: 0.13, green: 0.83, blue: 0.93, alpha: 1).cgColor,
    NSColor(red: 0.22, green: 0.86, blue: 0.50, alpha: 1).cgColor
] as CFArray, locations: [0.0, 0.52, 1.0]) {
    cg.drawLinearGradient(
        arcGrad,
        start: CGPoint(x: center.x - radius - 20, y: center.y - 60),
        end: CGPoint(x: center.x + radius + 20, y: center.y + 120),
        options: []
    )
}
cg.restoreGState()

// Crisp luminous gauge needle pointing to activeEnd
let needleLen: CGFloat = 176
let needleTip = CGPoint(x: center.x + cos(activeEnd) * needleLen, y: center.y + sin(activeEnd) * needleLen)
let needleTail = CGPoint(x: center.x - cos(activeEnd) * 34, y: center.y - sin(activeEnd) * 34)

cg.saveGState()
cg.setShadow(offset: CGSize(width: 0, height: -6), blur: 18, color: NSColor(white: 0, alpha: 0.65).cgColor)
cg.beginPath()
cg.move(to: needleTail)
cg.addLine(to: needleTip)
cg.setStrokeColor(NSColor.white.cgColor)
cg.setLineWidth(24)
cg.setLineCap(.round)
cg.strokePath()
cg.restoreGState()

// Center metallic hub with luminous blue core
cg.setFillColor(NSColor(red: 0.96, green: 0.98, blue: 1.0, alpha: 1).cgColor)
cg.fillEllipse(in: CGRect(x: center.x - 36, y: center.y - 36, width: 72, height: 72))
cg.setFillColor(NSColor(red: 0.22, green: 0.51, blue: 0.96, alpha: 1).cgColor)
cg.fillEllipse(in: CGRect(x: center.x - 19, y: center.y - 19, width: 38, height: 38))

// Subtle bottom pill badge "$ · ROI" accent bar
let pillRect = CGRect(x: size / 2 - 96, y: 188, width: 192, height: 52)
let pillPath = NSBezierPath(roundedRect: pillRect, xRadius: 26, yRadius: 26).cgPath
cg.addPath(pillPath)
cg.setFillColor(NSColor(white: 1.0, alpha: 0.08).cgColor)
cg.fillPath()
cg.addPath(pillPath)
cg.setStrokeColor(NSColor(white: 1.0, alpha: 0.14).cgColor)
cg.setLineWidth(2)
cg.strokePath()

let badgeText = NSAttributedString(string: "$ API", attributes: [
    .font: NSFont.monospacedDigitSystemFont(ofSize: 27, weight: .bold),
    .foregroundColor: NSColor(white: 0.94, alpha: 1),
    .kern: 1.2
])
let btSize = badgeText.size()
badgeText.draw(at: CGPoint(x: size / 2 - btSize.width / 2, y: pillRect.minY + (pillRect.height - btSize.height) / 2 - 1))

// Inner glass specular highlight rim
cg.restoreGState()
cg.addPath(squirclePath(in: cardRect.insetBy(dx: 2, dy: 2), radius: cornerRadius - 2))
cg.setStrokeColor(NSColor(white: 1.0, alpha: 0.16).cgColor)
cg.setLineWidth(4)
cg.strokePath()

NSGraphicsContext.restoreGraphicsState()

let pngData = rep.representation(using: .png, properties: [:])!
try pngData.write(to: URL(fileURLWithPath: outPath))
print("Rendered 1024x1024 icon at \(outPath) (\(pngData.count) bytes)")
