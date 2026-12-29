#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

/// Generates `Resources/AppIcon.icns` directly from the vector tiles in `Resources/SuperfluidWave.svg`.
let scriptURL = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
let rootURL = scriptURL.deletingLastPathComponent().deletingLastPathComponent()
let resourcesURL = rootURL.appendingPathComponent("Resources", isDirectory: true)
let svgURL = resourcesURL.appendingPathComponent("SuperfluidWave.svg")
let iconsetURL = FileManager.default.temporaryDirectory
    .appendingPathComponent("SuperfluidAppIcon-\(UUID().uuidString).iconset", isDirectory: true)
let outputICNS = resourcesURL.appendingPathComponent("AppIcon.icns")

struct SVGRectTile {
    let x: CGFloat
    let y: CGFloat
    let w: CGFloat
    let h: CGFloat
    let r: CGFloat
}

final class WaveSVGParser: NSObject, XMLParserDelegate {
    var viewBoxWidth: CGFloat = 2643
    var viewBoxHeight: CGFloat = 1510
    var tiles: [SVGRectTile] = []

    func parser(_ parser: XMLParser, didStartElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?,
                attributes attributeDict: [String: String] = [:]) {
        if elementName == "svg", let vb = attributeDict["viewBox"] {
            let nums = vb.split(whereSeparator: { $0 == " " || $0 == "," }).compactMap { Double($0) }
            if nums.count == 4 {
                viewBoxWidth = CGFloat(nums[2])
                viewBoxHeight = CGFloat(nums[3])
            }
        } else if elementName == "rect" {
            let x = CGFloat(Double(attributeDict["x"] ?? "0") ?? 0)
            let y = CGFloat(Double(attributeDict["y"] ?? "0") ?? 0)
            let w = CGFloat(Double(attributeDict["width"] ?? "0") ?? 0)
            let h = CGFloat(Double(attributeDict["height"] ?? "0") ?? 0)
            let r = CGFloat(Double(attributeDict["rx"] ?? attributeDict["ry"] ?? "0") ?? 0)
            if w > 0, h > 0 {
                tiles.append(SVGRectTile(x: x, y: y, w: w, h: h, r: r))
            }
        }
    }
}

let svgData = try Data(contentsOf: svgURL)
let svgParser = WaveSVGParser()
let xml = XMLParser(data: svgData)
xml.delegate = svgParser
guard xml.parse(), !svgParser.tiles.isEmpty else {
    fputs("Failed to parse vector wave tiles from \(svgURL.path)\n", stderr)
    exit(1)
}

try FileManager.default.createDirectory(at: resourcesURL, withIntermediateDirectories: true)
try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: iconsetURL) }

func renderIcon(size: Int) -> Data? {
    let s = CGFloat(size)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    let rect = CGRect(x: 0, y: 0, width: s, height: s)
    let inset = s * 0.06
    let cardRect = rect.insetBy(dx: inset, dy: inset)
    let radius = s * 0.225

    let cardPath = CGPath(roundedRect: cardRect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.saveGState()
    ctx.addPath(cardPath)
    ctx.clip()

    // Deep midnight navy gradient matching the official Superfluid wave backdrop (#041322 -> #091E32)
    let bgColors = [
        CGColor(red: 0.031, green: 0.098, blue: 0.169, alpha: 1.0),
        CGColor(red: 0.020, green: 0.075, blue: 0.133, alpha: 1.0),
        CGColor(red: 0.043, green: 0.129, blue: 0.212, alpha: 1.0)
    ] as CFArray
    if let bgGradient = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 0.55, 1.0]) {
        ctx.drawLinearGradient(
            bgGradient,
            start: CGPoint(x: 0, y: s),
            end: CGPoint(x: s, y: 0),
            options: []
        )
    }

    // Draw the 42 vector rounded-rectangle wave tiles (flipping SVG Y-down into CoreGraphics Y-up)
    let targetW = cardRect.width * 0.76
    let scale = targetW / svgParser.viewBoxWidth
    let drawW = svgParser.viewBoxWidth * scale
    let drawH = svgParser.viewBoxHeight * scale
    let originX = cardRect.midX - drawW * 0.5
    let topY = cardRect.midY + drawH * 0.50

    ctx.setFillColor(CGColor(red: 0.985, green: 0.992, blue: 1.0, alpha: 1.0))
    for t in svgParser.tiles {
        let rx = originX + t.x * scale
        let ry = topY - (t.y + t.h) * scale
        let rw = t.w * scale
        let rh = t.h * scale
        let cr = min(t.r * scale, min(rw, rh) * 0.5)
        ctx.addPath(CGPath(roundedRect: CGRect(x: rx, y: ry, width: rw, height: rh),
                           cornerWidth: cr, cornerHeight: cr, transform: nil))
    }
    ctx.fillPath()

    ctx.restoreGState()

    // Subtle tactile top-left specular rim highlight
    ctx.addPath(cardPath)
    ctx.setStrokeColor(CGColor(red: 0.72, green: 0.86, blue: 1.0, alpha: 0.18))
    ctx.setLineWidth(max(1.0, s * 0.011))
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
print("Generated \(outputICNS.path) from \(svgParser.tiles.count) SVG tiles")
