import AppKit
import CoreGraphics
import SwiftUI

/// Exact 42-tile vector geometry of the official Superfluid mosaic wave (`docs/assets/logos/SF_white.svg`).
enum SuperfluidWaveLogo {
    struct WaveTile: Sendable {
        let x: CGFloat
        let y: CGFloat
        let w: CGFloat
        let h: CGFloat
        let r: CGFloat
    }

    static let intrinsicWidth: CGFloat = 2595.0
    static let intrinsicHeight: CGFloat = 1462.0
    static let aspectRatio: CGFloat = intrinsicWidth / intrinsicHeight

    static let tiles: [WaveTile] = [
        WaveTile(x: 1747.00, y: 0.00, w: 187.00, h: 175.00, r: 29.20),
        WaveTile(x: 1961.00, y: 3.00, w: 101.00, h: 102.00, r: 16.90),
        WaveTile(x: 1512.00, y: 45.00, w: 209.00, h: 207.00, r: 34.60),
        WaveTile(x: 2099.00, y: 81.00, w: 181.00, h: 187.00, r: 30.20),
        WaveTile(x: 1352.00, y: 154.00, w: 131.00, h: 106.00, r: 17.70),
        WaveTile(x: 2306.00, y: 169.00, w: 97.00, h: 99.00, r: 16.20),
        WaveTile(x: 1933.00, y: 183.00, w: 144.00, h: 151.00, r: 24.10),
        WaveTile(x: 1726.00, y: 203.00, w: 183.00, h: 184.00, r: 30.60),
        WaveTile(x: 1430.00, y: 280.00, w: 265.00, h: 230.00, r: 38.40),
        WaveTile(x: 1189.00, y: 292.00, w: 215.00, h: 210.00, r: 35.10),
        WaveTile(x: 2418.00, y: 293.00, w: 103.00, h: 104.00, r: 17.20),
        WaveTile(x: 2131.00, y: 359.00, w: 95.00, h: 97.00, r: 15.90),
        WaveTile(x: 1718.00, y: 434.00, w: 76.00, h: 76.00, r: 12.70),
        WaveTile(x: 2243.00, y: 465.00, w: 94.00, h: 97.00, r: 15.70),
        WaveTile(x: 1061.00, y: 473.00, w: 101.00, h: 101.00, r: 16.90),
        WaveTile(x: 2518.00, y: 530.00, w: 77.00, h: 76.00, r: 12.70),
        WaveTile(x: 1187.00, y: 531.00, w: 226.00, h: 222.00, r: 37.10),
        WaveTile(x: 1437.00, y: 538.00, w: 161.00, h: 184.00, r: 26.90),
        WaveTile(x: 933.00, y: 634.00, w: 228.00, h: 201.00, r: 33.60),
        WaveTile(x: 2418.00, y: 663.00, w: 72.00, h: 71.00, r: 11.90),
        WaveTile(x: 1437.00, y: 751.00, w: 99.00, h: 101.00, r: 16.50),
        WaveTile(x: 1185.00, y: 781.00, w: 230.00, h: 242.00, r: 38.40),
        WaveTile(x: 786.00, y: 852.00, w: 117.00, h: 115.00, r: 19.20),
        WaveTile(x: 929.00, y: 863.00, w: 232.00, h: 234.00, r: 38.70),
        WaveTile(x: 1445.00, y: 948.00, w: 172.00, h: 154.00, r: 25.70),
        WaveTile(x: 626.00, y: 995.00, w: 277.00, h: 222.00, r: 37.10),
        WaveTile(x: 1187.00, y: 1054.00, w: 227.00, h: 230.00, r: 37.90),
        WaveTile(x: 929.00, y: 1128.00, w: 233.00, h: 241.00, r: 38.90),
        WaveTile(x: 1442.00, y: 1128.00, w: 175.00, h: 156.00, r: 26.10),
        WaveTile(x: 481.00, y: 1130.00, w: 118.00, h: 102.00, r: 17.00),
        WaveTile(x: 1644.00, y: 1130.00, w: 124.00, h: 125.00, r: 20.70),
        WaveTile(x: 688.00, y: 1255.00, w: 215.00, h: 206.00, r: 34.40),
        WaveTile(x: 254.00, y: 1257.00, w: 188.00, h: 204.00, r: 31.40),
        WaveTile(x: 468.00, y: 1257.00, w: 194.00, h: 204.00, r: 32.40),
        WaveTile(x: 1817.00, y: 1258.00, w: 150.00, h: 152.00, r: 25.10),
        WaveTile(x: 1644.00, y: 1295.00, w: 149.00, h: 162.00, r: 24.90),
        WaveTile(x: 1190.00, y: 1313.00, w: 218.00, h: 148.00, r: 24.70),
        WaveTile(x: 1436.00, y: 1313.00, w: 181.00, h: 148.00, r: 24.70),
        WaveTile(x: 111.00, y: 1340.00, w: 116.00, h: 118.00, r: 19.40),
        WaveTile(x: 2007.00, y: 1352.00, w: 116.00, h: 107.00, r: 17.90),
        WaveTile(x: 0.00, y: 1393.00, w: 74.00, h: 69.00, r: 11.50),
        WaveTile(x: 2165.00, y: 1393.00, w: 74.00, h: 69.00, r: 11.50)
    ]

    /// Builds a SwiftUI `Path` aspect-fitted and centered inside `rect` (SVG Y-down coordinates).
    static func swiftUIPath(in rect: CGRect) -> Path {
        var path = Path()
        guard rect.width > 0, rect.height > 0 else { return path }
        let scale = min(rect.width / intrinsicWidth, rect.height / intrinsicHeight)
        let drawW = intrinsicWidth * scale
        let drawH = intrinsicHeight * scale
        let originX = rect.minX + (rect.width - drawW) * 0.5
        let originY = rect.minY + (rect.height - drawH) * 0.5

        for t in tiles {
            let tileRect = CGRect(
                x: originX + t.x * scale,
                y: originY + t.y * scale,
                width: t.w * scale,
                height: t.h * scale
            )
            let cr = min(t.r * scale, min(tileRect.width, tileRect.height) * 0.5)
            path.addRoundedRect(in: tileRect, cornerSize: CGSize(width: cr, height: cr), style: .circular)
        }
        return path
    }

    /// Renders a crisp Retina macOS menu bar template `NSImage` (`isTemplate = true`).
    static func menuBarTemplateImage(pointWidth: CGFloat = 21, pointHeight: CGFloat = 13, alpha: CGFloat = 1.0) -> NSImage {
        let size = NSSize(width: pointWidth, height: pointHeight)
        let image = NSImage(size: size, flipped: true) { bounds in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let insetBounds = bounds.insetBy(dx: 0.4, dy: 0.4)
            let scale = min(insetBounds.width / intrinsicWidth, insetBounds.height / intrinsicHeight)
            let drawW = intrinsicWidth * scale
            let drawH = intrinsicHeight * scale
            let originX = insetBounds.minX + (insetBounds.width - drawW) * 0.5
            let originY = insetBounds.minY + (insetBounds.height - drawH) * 0.5

            ctx.setFillColor(NSColor.black.withAlphaComponent(alpha).cgColor)
            for t in tiles {
                let r = CGRect(
                    x: originX + t.x * scale,
                    y: originY + t.y * scale,
                    width: t.w * scale,
                    height: t.h * scale
                )
                let cr = min(t.r * scale, min(r.width, r.height) * 0.5)
                ctx.addPath(CGPath(roundedRect: r, cornerWidth: cr, cornerHeight: cr, transform: nil))
            }
            ctx.fillPath()
            return true
        }
        image.isTemplate = true
        return image
    }
}

/// SwiftUI `Shape` for embedding the vector Superfluid mosaic wave anywhere in the UI.
struct SuperfluidWaveShape: Shape {
    func path(in rect: CGRect) -> Path {
        SuperfluidWaveLogo.swiftUIPath(in: rect)
    }
}
