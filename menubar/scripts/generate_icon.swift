#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

/// Generates `Resources/AppIcon.icns` for Superfluid Menu Bar using CoreGraphics + iconutil.
let scriptURL = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
let rootURL = scriptURL.deletingLastPathComponent().deletingLastPathComponent()
let resourcesURL = rootURL.appendingPathComponent("Resources", isDirectory: true)
let iconsetURL = FileManager.default.temporaryDirectory
    .appendingPathComponent("SuperfluidAppIcon-\(UUID().uuidString).iconset", isDirectory: true)
let outputICNS = resourcesURL.appendingPathComponent("AppIcon.icns")

try FileManager.default.createDirectory(at: resourcesURL, withIntermediateDirectories: true)
try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: iconsetURL) }

func renderIcon(size: Int) -> Data? {
    let width = size
    let height = size
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    let s = CGFloat(size)
    let rect = CGRect(x: 0, y: 0, width: s, height: s)
    let inset = s * 0.06
    let cardRect = rect.insetBy(dx: inset, dy: inset)
    let radius = s * 0.22

    // Rounded squircle clipping path
    let cardPath = CGPath(roundedRect: cardRect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.saveGState()
    ctx.addPath(cardPath)
    ctx.clip()

    // Deep obsidian-to-indigo background gradient
    let bgColors = [
        CGColor(red: 0.05, green: 0.08, blue: 0.16, alpha: 1.0),
        CGColor(red: 0.09, green: 0.16, blue: 0.30, alpha: 1.0),
        CGColor(red: 0.04, green: 0.19, blue: 0.27, alpha: 1.0)
    ] as CFArray
    if let bgGradient = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 0.55, 1.0]) {
        ctx.drawLinearGradient(
            bgGradient,
            start: CGPoint(x: 0, y: s),
            end: CGPoint(x: s, y: 0),
            options: []
        )
    }

    // Soft radial cyan glow behind the wave
    let glowColors = [
        CGColor(red: 0.15, green: 0.85, blue: 0.95, alpha: 0.34),
        CGColor(red: 0.15, green: 0.85, blue: 0.95, alpha: 0.0)
    ] as CFArray
    if let glow = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(
            glow,
            startCenter: CGPoint(x: s * 0.5, y: s * 0.52),
            startRadius: 0,
            endCenter: CGPoint(x: s * 0.5, y: s * 0.52),
            endRadius: s * 0.42,
            options: []
        )
    }

    // Draw triple luminous superfluid flow ribbons
    let ribbons: [(offsetY: CGFloat, alpha: CGFloat, lineWidth: CGFloat, color: CGColor)] = [
        (-s * 0.11, 0.55, s * 0.032, CGColor(red: 0.38, green: 0.72, blue: 1.0, alpha: 0.65)),
        (0, 1.0, s * 0.052, CGColor(red: 0.28, green: 0.96, blue: 0.96, alpha: 1.0)),
        (s * 0.11, 0.65, s * 0.032, CGColor(red: 0.55, green: 0.96, blue: 0.74, alpha: 0.75))
    ]

    for ribbon in ribbons {
        let wave = CGMutablePath()
        let startX = s * 0.16
        let endX = s * 0.84
        let midY = s * 0.50 + ribbon.offsetY
        let amp = s * 0.14

        wave.move(to: CGPoint(x: startX, y: midY))
        wave.addCurve(
            to: CGPoint(x: s * 0.50, y: midY),
            control1: CGPoint(x: s * 0.28, y: midY + amp),
            control2: CGPoint(x: s * 0.38, y: midY - amp)
        )
        wave.addCurve(
            to: CGPoint(x: endX, y: midY),
            control1: CGPoint(x: s * 0.62, y: midY + amp),
            control2: CGPoint(x: s * 0.72, y: midY - amp)
        )

        ctx.setStrokeColor(ribbon.color)
        ctx.setLineWidth(ribbon.lineWidth)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.addPath(wave)
        ctx.strokePath()
    }

    // Subtle glass rim highlight
    ctx.restoreGState()
    ctx.addPath(cardPath)
    ctx.setStrokeColor(CGColor(red: 0.55, green: 0.92, blue: 1.0, alpha: 0.28))
    ctx.setLineWidth(max(1.0, s * 0.012))
    ctx.strokePath()

    guard let cgImage = ctx.makeImage() else { return nil }
    let rep = NSBitmapImageRep(cgImage: cgImage)
    return rep.representation(using: .png, properties: [:])
}

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (filename, px) in specs {
    guard let data = renderIcon(size: px) else {
        fputs("Failed to render \(filename)\n", stderr)
        exit(1)
    }
    try data.write(to: iconsetURL.appendingPathComponent(filename))
}

let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconsetURL.path, "-o", outputICNS.path]
try task.run()
task.waitUntilExit()
if task.terminationStatus != 0 {
    fputs("iconutil failed with status \(task.terminationStatus)\n", stderr)
    exit(task.terminationStatus)
}
print("Generated \(outputICNS.path)")
