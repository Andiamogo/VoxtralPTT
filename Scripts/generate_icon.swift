#!/usr/bin/swift
// generate_icon.swift — run from project root: xcrun swift generate_icon.swift
import AppKit
import Foundation

@discardableResult
func shell(_ args: String...) -> Int32 {
    let task = Process()
    task.launchPath = "/usr/bin/env"
    task.arguments = args
    task.launch()
    task.waitUntilExit()
    return task.terminationStatus
}

func renderIcon(size: Int) -> Data {
    let s = CGFloat(size)

    let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
    guard let ctx = CGContext(
        data: nil, width: size, height: size,
        bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: bitmapInfo.rawValue
    ) else { fatalError("Cannot create CGContext") }

    // Flip to top-down coordinates
    ctx.translateBy(x: 0, y: s)
    ctx.scaleBy(x: 1, y: -1)

    let rect = CGRect(x: 0, y: 0, width: s, height: s)

    // ── Background: rounded rect (macOS Big Sur squircle ~22.5%) ──────────────
    let cr = s * 0.225
    ctx.addPath(CGPath(roundedRect: rect, cornerWidth: cr, cornerHeight: cr, transform: nil))
    ctx.clip()

    // Gradient: deep purple top-left → vivid blue bottom-right
    let cs   = CGColorSpaceCreateDeviceRGB()
    let cols = [CGColor(red: 0.40, green: 0.10, blue: 0.78, alpha: 1),   // #6619C7
                CGColor(red: 0.10, green: 0.36, blue: 0.90, alpha: 1)]   // #1A5CE6
                as CFArray
    guard let grad = CGGradient(colorsSpace: cs, colors: cols, locations: [0, 1]) else { fatalError() }
    ctx.drawLinearGradient(grad,
        start: CGPoint(x: s * 0.12, y: s * 0.12),
        end:   CGPoint(x: s * 0.88, y: s * 0.88),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])

    // ── Microphone ─────────────────────────────────────────────────────────────
    let white = CGColor(red: 1, green: 1, blue: 1, alpha: 1)
    ctx.setFillColor(white)
    ctx.setStrokeColor(white)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    let sw   = max(s * 0.030, 1)   // stroke width
    ctx.setLineWidth(sw)

    // Mic capsule: centered at (0.50, 0.42), half-size (0.105, 0.155)
    let cx  = s * 0.500
    let cy  = s * 0.415
    let mhw = s * 0.105            // half-width
    let mhh = s * 0.155            // half-height

    let bodyRect = CGRect(x: cx - mhw, y: cy - mhh, width: mhw * 2, height: mhh * 2)
    ctx.addPath(CGPath(roundedRect: bodyRect, cornerWidth: mhw, cornerHeight: mhw, transform: nil))
    ctx.fillPath()

    // Stand arc: U-shape starting at bottom of capsule
    let arcY0  = cy + mhh           // top of arc (bottom of capsule)
    let arcHW  = s * 0.185          // horizontal reach
    let arcD   = s * 0.145          // depth of U

    let standPath = CGMutablePath()
    standPath.move(to:     CGPoint(x: cx - arcHW, y: arcY0))
    standPath.addCurve(to: CGPoint(x: cx + arcHW, y: arcY0),
        control1: CGPoint(x: cx - arcHW, y: arcY0 + arcD),
        control2: CGPoint(x: cx + arcHW, y: arcY0 + arcD))
    ctx.addPath(standPath)
    ctx.strokePath()

    // Vertical post: from arc bottom to base
    // Arc bottom ≈ arcY0 + 0.75*arcD (bezier midpoint formula)
    let postTop = arcY0 + arcD * 0.75
    let baseY   = postTop + s * 0.085

    let postPath = CGMutablePath()
    postPath.move(to:    CGPoint(x: cx, y: postTop))
    postPath.addLine(to: CGPoint(x: cx, y: baseY))
    ctx.addPath(postPath)
    ctx.strokePath()

    // Base: horizontal line
    let baseHW = s * 0.14
    let basePath = CGMutablePath()
    basePath.move(to:    CGPoint(x: cx - baseHW, y: baseY))
    basePath.addLine(to: CGPoint(x: cx + baseHW, y: baseY))
    ctx.addPath(basePath)
    ctx.strokePath()

    // ── Export to PNG ──────────────────────────────────────────────────────────
    guard let cgImg = ctx.makeImage() else { fatalError() }
    let nsImg = NSImage(cgImage: cgImg, size: NSSize(width: size, height: size))
    guard let tiff   = nsImg.tiffRepresentation,
          let bitmap = NSBitmapImageRep(data: tiff),
          let png    = bitmap.representation(using: .png, properties: [:]) else { fatalError() }
    return png
}

// ── Iconset ────────────────────────────────────────────────────────────────────
let iconsetDir = "Resources/VoxtralPTT.iconset"
try? FileManager.default.removeItem(atPath: iconsetDir)
try! FileManager.default.createDirectory(atPath: iconsetDir, withIntermediateDirectories: true)

let specs: [(Int, String)] = [
    (16,   "icon_16x16"),
    (32,   "icon_16x16@2x"),
    (32,   "icon_32x32"),
    (64,   "icon_32x32@2x"),
    (128,  "icon_128x128"),
    (256,  "icon_128x128@2x"),
    (256,  "icon_256x256"),
    (512,  "icon_256x256@2x"),
    (512,  "icon_512x512"),
    (1024, "icon_512x512@2x"),
]

for (size, name) in specs {
    let data = renderIcon(size: size)
    try! data.write(to: URL(fileURLWithPath: "\(iconsetDir)/\(name).png"))
    print("  ✓ \(name).png")
}

shell("iconutil", "-c", "icns", "-o", "Resources/AppIcon.icns", iconsetDir)
try? FileManager.default.removeItem(atPath: iconsetDir)
print("✓ Resources/AppIcon.icns ready")
