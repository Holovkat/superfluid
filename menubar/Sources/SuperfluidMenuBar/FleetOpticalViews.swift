import Foundation
import SuperfluidMenuBarCore
import SwiftUI

// MARK: - Abstract Machine Totems

enum FleetTotemKind: Equatable, Sendable {
    case standalone
    case fleetHead(connectedCount: Int)
    case joinedNode(activeLanes: Int, maxLanes: Int, isUp: Bool)
    case dialedNode(activeLanes: Int, maxLanes: Int, isUp: Bool)
}

struct FleetMachineTotemView: View {
    let kind: FleetTotemKind
    let palette: TactilePalette
    var size: CGFloat = 46
    var isHighlighted: Bool = false

    var body: some View {
        switch kind {
        case .standalone:
            standaloneTotem
        case .fleetHead(let connectedCount):
            fleetHeadTotem(connectedCount: connectedCount)
        case .joinedNode(let activeLanes, let maxLanes, let isUp):
            nodeTotem(activeLanes: activeLanes, maxLanes: maxLanes, isUp: isUp, isDialed: false)
        case .dialedNode(let activeLanes, let maxLanes, let isUp):
            nodeTotem(activeLanes: activeLanes, maxLanes: maxLanes, isUp: isUp, isDialed: true)
        }
    }

    private var standaloneTotem: some View {
        let wellInset = size * 0.16
        let coreSize = size * 0.48
        let pupilSize = max(5, size * 0.14)

        return ZStack {
            Circle()
                .fill(palette.raisedGradient)
                .overlay(
                    Circle().stroke(
                        isHighlighted ? AnyShapeStyle(palette.coral.opacity(0.85)) : AnyShapeStyle(palette.bevelGradient),
                        lineWidth: isHighlighted ? 1.4 : 1.0
                    )
                )
                .shadow(color: palette.outerHighlight, radius: 5, x: -3, y: -3)
                .shadow(color: palette.outerShadow, radius: 7, x: 4, y: 5)

            Circle()
                .fill(
                    palette.wellDeep
                        .shadow(.inner(color: palette.innerShadowDark, radius: 3.5, x: 2, y: 2))
                        .shadow(.inner(color: palette.innerShadowLight, radius: 3.5, x: -2, y: -2))
                )
                .padding(wellInset)

            Circle()
                .fill(palette.obsidianGradient)
                .frame(width: coreSize, height: coreSize)
                .shadow(color: palette.outerShadow.opacity(0.6), radius: 3, x: 0, y: 2)

            Circle()
                .fill(palette.opticalIce)
                .overlay(
                    Circle()
                        .fill(palette.opticalIceBright)
                        .padding(pupilSize * 0.25)
                )
                .frame(width: pupilSize, height: pupilSize)
                .shadow(color: palette.opticalIce.opacity(0.75), radius: 4)
        }
        .frame(width: size, height: size)
    }

    private func fleetHeadTotem(connectedCount: Int) -> some View {
        let wellInset = size * 0.15
        let ringSize = size * 0.48
        let ringStroke = max(3.2, size * 0.115)
        let ferruleDiameter = max(4.5, size * 0.13)
        let rimRadius = size * 0.48
        let angles: [Double] = [-0.46, 0.0, 0.46]

        return ZStack {
            Circle()
                .fill(palette.raisedGradient)
                .overlay(
                    Circle().stroke(
                        isHighlighted ? AnyShapeStyle(palette.coral.opacity(0.85)) : AnyShapeStyle(palette.bevelGradient),
                        lineWidth: isHighlighted ? 1.4 : 1.0
                    )
                )
                .shadow(color: palette.outerHighlight, radius: 5, x: -3, y: -3)
                .shadow(color: palette.outerShadow, radius: 7, x: 4, y: 5)

            Circle()
                .fill(
                    palette.wellDeep
                        .shadow(.inner(color: palette.innerShadowDark, radius: 3.5, x: 2, y: 2))
                        .shadow(.inner(color: palette.innerShadowLight, radius: 3.5, x: -2, y: -2))
                )
                .padding(wellInset)

            // Hollow Obsidian ring: open center expresses 0 GB local weights on Head
            Circle()
                .strokeBorder(palette.obsidianGradient, lineWidth: ringStroke)
                .frame(width: ringSize, height: ringSize)

            // 3 perimeter micro-ferrule optical sockets on the trailing rim
            ForEach(Array(angles.enumerated()), id: \.offset) { idx, angle in
                let active = idx < connectedCount
                Circle()
                    .fill(palette.wellDeep)
                    .overlay(
                        Circle()
                            .fill(palette.opticalIce.opacity(active ? 1.0 : 0.48))
                            .padding(ferruleDiameter * 0.24)
                    )
                    .overlay(
                        Circle()
                            .stroke(palette.bevelGradient, lineWidth: 0.6)
                    )
                    .frame(width: ferruleDiameter, height: ferruleDiameter)
                    .shadow(color: palette.opticalIce.opacity(active ? 0.85 : 0.25), radius: active ? 3.5 : 1.5)
                    .offset(
                        x: cos(angle) * rimRadius,
                        y: sin(angle) * rimRadius
                    )
            }
        }
        .frame(width: size, height: size)
    }

    private func nodeTotem(activeLanes: Int, maxLanes: Int, isUp: Bool, isDialed: Bool) -> some View {
        let outerCorner = size * 0.28
        let chamberInset = size * 0.16
        let chamberCorner = size * 0.16
        let safeMax = max(maxLanes, 1)
        let ratio = min(max(Double(activeLanes) / Double(safeMax), 0), 1)
        let filledUnits = ratio * 4.0
        let indicatorColor = isUp ? palette.opticalIce : palette.amber

        return ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: outerCorner, style: .continuous)
                .fill(palette.raisedGradient)
                .overlay(
                    RoundedRectangle(cornerRadius: outerCorner, style: .continuous)
                        .stroke(
                            isHighlighted ? AnyShapeStyle(palette.coral.opacity(0.9)) : AnyShapeStyle(palette.bevelGradient),
                            lineWidth: isHighlighted ? 1.5 : 1.0
                        )
                )
                .shadow(color: palette.outerHighlight, radius: 5, x: -3, y: -3)
                .shadow(color: palette.outerShadow, radius: 7, x: 4, y: 5)

            RoundedRectangle(cornerRadius: chamberCorner, style: .continuous)
                .fill(
                    palette.wellDeep
                        .shadow(.inner(color: palette.innerShadowDark, radius: 3.2, x: 2, y: 2))
                        .shadow(.inner(color: palette.innerShadowLight, radius: 3.2, x: -2, y: -2))
                )
                .padding(chamberInset)

            // 4 parallel vertical lane bars inside compute chamber
            HStack(spacing: max(2, size * 0.055)) {
                ForEach(0..<4, id: \.self) { index in
                    let rawFill = min(max(filledUnits - Double(index), 0), 1)
                    let effectiveFill = (activeLanes > 0 && index == 0) ? max(rawFill, 0.35) : rawFill
                    laneBar(fillFraction: effectiveFill, isActive: activeLanes > 0, isUp: isUp)
                }
            }
            .padding(chamberInset + max(4, size * 0.10))

            if isDialed {
                // Inset leading coupler socket notch
                RoundedRectangle(cornerRadius: max(2.5, size * 0.07), style: .continuous)
                    .fill(
                        palette.wellDeep
                            .shadow(.inner(color: palette.innerShadowDark, radius: 1.5, x: 1, y: 1))
                    )
                    .overlay(
                        Circle()
                            .fill(indicatorColor)
                            .frame(width: max(3.5, size * 0.095), height: max(3.5, size * 0.095))
                            .shadow(color: indicatorColor.opacity(0.75), radius: 2.5)
                    )
                    .frame(width: max(6, size * 0.14), height: max(9, size * 0.24))
                    .offset(x: -1)
            } else {
                // Outward-projecting micro-ferrule optical plug
                Capsule(style: .continuous)
                    .fill(palette.raisedGradient)
                    .overlay(Capsule(style: .continuous).stroke(palette.bevelGradient, lineWidth: 0.7))
                    .overlay(alignment: .leading) {
                        Circle()
                            .fill(indicatorColor)
                            .frame(width: max(3.5, size * 0.095), height: max(3.5, size * 0.095))
                            .padding(.leading, 1.5)
                            .shadow(color: indicatorColor.opacity(0.8), radius: 2.5)
                    }
                    .frame(width: max(7, size * 0.18), height: max(5.5, size * 0.15))
                    .offset(x: -max(4, size * 0.10))
            }
        }
        .frame(width: size, height: size)
    }

    private func laneBar(fillFraction: Double, isActive: Bool, isUp: Bool) -> some View {
        let activeColor: Color = {
            if !isUp { return palette.amber.opacity(0.75) }
            if !isActive { return palette.inkMuted.opacity(0.24) }
            return isHighlighted ? palette.coral : palette.ink
        }()

        return GeometryReader { geo in
            ZStack(alignment: .bottom) {
                Capsule(style: .continuous)
                    .fill(palette.inkMuted.opacity(0.22))

                if fillFraction > 0.01 {
                    Capsule(style: .continuous)
                        .fill(activeColor)
                        .frame(height: max(3, geo.size.height * CGFloat(fillFraction)))
                }
            }
        }
    }
}

// MARK: - Borosilicate Glass Capillary Optical Engine

private struct CapillarySample: Sendable {
    let t: CGFloat
    let point: CGPoint
    let tangent: CGVector
    /// Unit top-facing normal (`dy <= 0`).
    let normal: CGVector
    let bend: CGFloat
}

private struct CubicBezierCapillary: Sendable {
    let p0: CGPoint
    let p1: CGPoint
    let p2: CGPoint
    let p3: CGPoint

    init(from p0: CGPoint, to p3: CGPoint, horizontalInflection: CGFloat = 14) {
        self.p0 = p0
        self.p3 = p3
        let dx = max(abs(p3.x - p0.x), 36)
        let dir: CGFloat = p3.x >= p0.x ? 1 : -1
        var cp1 = CGPoint(x: p0.x + dir * dx * 0.46, y: p0.y)
        var cp2 = CGPoint(x: p3.x - dir * dx * 0.46, y: p3.y)
        if abs(p0.y - p3.y) < 8 {
            cp1.y -= horizontalInflection
            cp2.y += horizontalInflection
        }
        self.p1 = cp1
        self.p2 = cp2
    }

    func sample(at rawT: CGFloat) -> CapillarySample {
        let t = min(max(rawT, 0), 1)
        let u = 1 - t
        let uu = u * u
        let tt = t * t

        // Position C(t)
        let x = uu * u * p0.x
            + 3 * uu * t * p1.x
            + 3 * u * tt * p2.x
            + tt * t * p3.x
        let y = uu * u * p0.y
            + 3 * uu * t * p1.y
            + 3 * u * tt * p2.y
            + tt * t * p3.y

        // First derivative C'(t)
        let dx1 = 3 * uu * (p1.x - p0.x)
            + 6 * u * t * (p2.x - p1.x)
            + 3 * tt * (p3.x - p2.x)
        let dy1 = 3 * uu * (p1.y - p0.y)
            + 6 * u * t * (p2.y - p1.y)
            + 3 * tt * (p3.y - p2.y)

        // Second derivative C''(t)
        let dx2 = 6 * u * (p2.x - 2 * p1.x + p0.x)
            + 6 * t * (p3.x - 2 * p2.x + p1.x)
        let dy2 = 6 * u * (p2.y - 2 * p1.y + p0.y)
            + 6 * t * (p3.y - 2 * p2.y + p1.y)

        let speedSq = dx1 * dx1 + dy1 * dy1
        let speed = max(sqrt(speedSq), 1e-4)
        let tx = dx1 / speed
        let ty = dy1 / speed

        // Unit top-facing normal (ny <= 0)
        var nx = ty
        var ny = -tx
        if ny > 0 {
            nx = -nx
            ny = -ny
        }

        let curvatureNumerator = abs(dx1 * dy2 - dy1 * dx2)
        let curvatureDenominator = pow(max(speedSq, 1), 1.5)
        let bend = min(1.0, (curvatureNumerator / curvatureDenominator) * 175.0)

        return CapillarySample(
            t: t,
            point: CGPoint(x: x, y: y),
            tangent: CGVector(dx: tx, dy: ty),
            normal: CGVector(dx: nx, dy: ny),
            bend: bend
        )
    }

    func polylineSamples(steps: Int = 64) -> [CapillarySample] {
        let count = max(steps, 8)
        return (0...count).map { i in
            sample(at: CGFloat(i) / CGFloat(count))
        }
    }

    func offsetPath(
        samples: [CapillarySample],
        normalOffset: CGFloat,
        fromT: CGFloat = 0,
        toT: CGFloat = 1
    ) -> Path {
        var path = Path()
        guard toT > fromT else { return path }

        if fromT == 0 && toT == 1 {
            for (idx, s) in samples.enumerated() {
                let pt = CGPoint(
                    x: s.point.x + s.normal.dx * normalOffset,
                    y: s.point.y + s.normal.dy * normalOffset
                )
                if idx == 0 {
                    path.move(to: pt)
                } else {
                    path.addLine(to: pt)
                }
            }
            return path
        }

        let subSteps = 12
        for i in 0...subSteps {
            let frac = CGFloat(i) / CGFloat(subSteps)
            let t = fromT + (toT - fromT) * frac
            let s = sample(at: t)
            let pt = CGPoint(
                x: s.point.x + s.normal.dx * normalOffset,
                y: s.point.y + s.normal.dy * normalOffset
            )
            if i == 0 {
                path.move(to: pt)
            } else {
                path.addLine(to: pt)
            }
        }
        return path
    }

    func closedBorePath(samples: [CapillarySample], radius: CGFloat) -> Path {
        var path = Path()
        guard let first = samples.first else { return path }

        path.move(to: CGPoint(
            x: first.point.x + first.normal.dx * radius,
            y: first.point.y + first.normal.dy * radius
        ))
        for s in samples.dropFirst() {
            path.addLine(to: CGPoint(
                x: s.point.x + s.normal.dx * radius,
                y: s.point.y + s.normal.dy * radius
            ))
        }
        for s in samples.reversed() {
            path.addLine(to: CGPoint(
                x: s.point.x - s.normal.dx * radius,
                y: s.point.y - s.normal.dy * radius
            ))
        }
        path.closeSubpath()
        return path
    }
}

private struct CapillaryRenderConfig: Sendable {
    let tubeRadius: CGFloat
    let coreSpread: CGFloat
    let photonCount: Int
    let baseSpeed: Double
    let isLit: Bool
    let isFocused: Bool
    let isAmberFault: Bool
    let time: TimeInterval
    let waveAdvance: Double
    let wavePulseT: Double?
}

private enum BorosilicateCapillaryRenderer {
    static func draw(
        curve: CubicBezierCapillary,
        config: CapillaryRenderConfig,
        palette: TactilePalette,
        in context: inout GraphicsContext
    ) {
        let samples = curve.polylineSamples(steps: 64)
        let centerPath = curve.offsetPath(samples: samples, normalOffset: 0)

        // Pass 1: Glass capillary base, cast underside shadow, & ambient bend pearlescence
        let shadowPath = curve.offsetPath(samples: samples, normalOffset: -1.5)
        context.stroke(
            shadowPath,
            with: .color(palette.outerShadow.opacity(palette.isDark ? 0.56 : 0.42)),
            style: StrokeStyle(lineWidth: config.tubeRadius * 2.05, lineCap: .round, lineJoin: .round)
        )

        // Refractive outer glass cylinder wall
        let wallColor = palette.isDark
            ? Color.white.opacity(config.isFocused ? 0.14 : 0.09)
            : Color.white.opacity(config.isFocused ? 0.56 : 0.42)
        context.stroke(
            centerPath,
            with: .color(wallColor),
            style: StrokeStyle(lineWidth: config.tubeRadius * 2.0, lineCap: .round, lineJoin: .round)
        )

        let outerRimEdge = palette.isDark
            ? palette.opticalIce.opacity(config.isFocused ? 0.20 : 0.11)
            : palette.inkSecondary.opacity(config.isFocused ? 0.24 : 0.16)
        context.stroke(
            centerPath,
            with: .color(outerRimEdge),
            style: StrokeStyle(lineWidth: config.tubeRadius * 2.0, lineCap: .round, lineJoin: .round)
        )

        // Frosted quartz interior bore
        let boreColor = palette.isDark
            ? palette.opticalIce.opacity(config.isLit ? 0.13 : 0.07)
            : Color.white.opacity(config.isLit ? 0.58 : 0.36)
        context.stroke(
            centerPath,
            with: .color(boreColor),
            style: StrokeStyle(lineWidth: config.tubeRadius * 1.42, lineCap: .round, lineJoin: .round)
        )

        // Clipped bore for ambient thin-film pearlescence & 3 internal core filaments
        var boreCtx = context
        boreCtx.clip(to: curve.closedBorePath(samples: samples, radius: config.tubeRadius * 0.90))

        drawAmbientBendPearlescence(
            curve: curve,
            config: config,
            palette: palette,
            in: &boreCtx
        )

        let coreOffsets: [CGFloat] = [-config.coreSpread, 0, config.coreSpread]
        let coreOpacity: Double = config.isLit
            ? (config.isFocused ? 0.32 : 0.22)
            : 0.12
        let coreColor = (config.isAmberFault ? palette.amber : palette.opticalIce).opacity(coreOpacity)
        for offset in coreOffsets {
            let filamentPath = curve.offsetPath(samples: samples, normalOffset: offset)
            boreCtx.stroke(
                filamentPath,
                with: .color(coreColor),
                style: StrokeStyle(lineWidth: 0.65, lineCap: .round, lineJoin: .round)
            )
        }

        // Pass 2: Calm slow bluish-white photons + clipped internal bend flare
        if config.isLit {
            var photonCtx = context
            photonCtx.clip(to: curve.closedBorePath(samples: samples, radius: config.tubeRadius * 0.92))
            drawPhotons(curve: curve, config: config, palette: palette, in: &photonCtx)
        }

        // Pass 3: Top specular glass rim & bottom Fresnel reflection OVER photons
        let topSpecularPath = curve.offsetPath(samples: samples, normalOffset: config.tubeRadius * 0.66)
        context.stroke(
            topSpecularPath,
            with: .color(Color.white.opacity(palette.isDark ? (config.isFocused ? 0.58 : 0.44) : (config.isFocused ? 0.90 : 0.76))),
            style: StrokeStyle(lineWidth: 0.95, lineCap: .round, lineJoin: .round)
        )

        let bottomFresnelPath = curve.offsetPath(samples: samples, normalOffset: -config.tubeRadius * 0.74)
        context.stroke(
            bottomFresnelPath,
            with: .color(palette.opticalIce.opacity(palette.isDark ? 0.42 : 0.58)),
            style: StrokeStyle(lineWidth: 0.65, lineCap: .round, lineJoin: .round)
        )
    }

    private static func drawAmbientBendPearlescence(
        curve: CubicBezierCapillary,
        config: CapillaryRenderConfig,
        palette: TactilePalette,
        in boreCtx: inout GraphicsContext
    ) {
        let elbows: [(t: CGFloat, phase: Double)] = [(0.24, 0.0), (0.76, 1.9)]
        for (idx, elbow) in elbows.enumerated() {
            let s = curve.sample(at: elbow.t)
            let bendStrength = max(Double(s.bend), 0.14)
            let breathe = 0.76 + 0.24 * sin(config.time * 0.85 + elbow.phase)
            let waveBoost: Double = {
                guard let pulseT = config.wavePulseT else { return 0 }
                let dist = abs(Double(elbow.t) - pulseT)
                return max(0, 1.0 - dist * 3.8) * 0.35
            }()

            let radius = config.tubeRadius * (2.4 + s.bend * 2.2)
            let alpha = min(0.85, (0.28 + bendStrength * 0.34 + waveBoost) * breathe * (config.isLit ? 1.0 : 0.45))

            let colors: [Color] = idx == 0
                ? [
                    palette.pearlViolet.opacity(alpha),
                    palette.pearlAqua.opacity(alpha * 0.82),
                    palette.pearlRose.opacity(alpha * 0.55),
                    .clear
                ]
                : [
                    palette.pearlAqua.opacity(alpha),
                    palette.pearlRose.opacity(alpha * 0.78),
                    palette.pearlViolet.opacity(alpha * 0.58),
                    .clear
                ]

            let gradient = Gradient(colors: colors)
            let rect = CGRect(
                x: s.point.x - radius,
                y: s.point.y - radius,
                width: radius * 2,
                height: radius * 2
            )
            boreCtx.fill(
                Path(ellipseIn: rect),
                with: .radialGradient(
                    gradient,
                    center: s.point,
                    startRadius: 0,
                    endRadius: radius
                )
            )
        }
    }

    private static func drawPhotons(
        curve: CubicBezierCapillary,
        config: CapillaryRenderConfig,
        palette: TactilePalette,
        in photonCtx: inout GraphicsContext
    ) {
        let count = max(config.photonCount, 1)
        let tailSpan = 0.068

        for i in 0..<count {
            // Deterministic golden-angle jitter keeps photon spacing organic without randomness
            let baseSlot = Double(i) / Double(count)
            let jitter = sin(Double(i) * 2.39996) * 0.014
            let rawPhase = config.time * config.baseSpeed + baseSlot + jitter + config.waveAdvance
            let wrapped = rawPhase - floor(rawPhase)

            let laneOffset = CGFloat((i % 3) - 1) * config.coreSpread
            let ptEnd = curve.sample(at: CGFloat(wrapped))
            let headPt = CGPoint(
                x: ptEnd.point.x + ptEnd.normal.dx * laneOffset,
                y: ptEnd.point.y + ptEnd.normal.dy * laneOffset
            )

            let waveGlow: Double = {
                guard let pulseT = config.wavePulseT else { return 0 }
                let dist = abs(wrapped - pulseT)
                return max(0, 1.0 - dist * 4.5) * 0.35
            }()

            // Internal pearlescent bend flare strictly inside clipped glass bore
            if ptEnd.bend > 0.08 {
                let flareRadius = config.tubeRadius * (1.9 + ptEnd.bend * 2.7)
                let flareAlpha = min(0.95, 0.32 + Double(ptEnd.bend) * 0.50 + waveGlow)
                let flareGradient = Gradient(colors: [
                    Color.white.opacity(flareAlpha),
                    palette.pearlAqua.opacity(flareAlpha * 0.85),
                    palette.pearlViolet.opacity(flareAlpha * 0.68),
                    palette.pearlRose.opacity(flareAlpha * 0.45),
                    .clear
                ])
                let flareRect = CGRect(
                    x: headPt.x - flareRadius,
                    y: headPt.y - flareRadius,
                    width: flareRadius * 2,
                    height: flareRadius * 2
                )
                photonCtx.fill(
                    Path(ellipseIn: flareRect),
                    with: .radialGradient(
                        flareGradient,
                        center: headPt,
                        startRadius: 0,
                        endRadius: flareRadius
                    )
                )
            }

            // Tapered bluish-white photon filament
            let startT = max(0.0, wrapped - tailSpan)
            if wrapped > startT + 0.002 {
                let ptStart = curve.sample(at: CGFloat(startT))
                let tailPt = CGPoint(
                    x: ptStart.point.x + ptStart.normal.dx * laneOffset,
                    y: ptStart.point.y + ptStart.normal.dy * laneOffset
                )
                let filament = curve.offsetPath(
                    samples: [],
                    normalOffset: laneOffset,
                    fromT: CGFloat(startT),
                    toT: CGFloat(wrapped)
                )
                let focusBoost = config.isFocused ? 1.0 : 0.84
                let photonGradient = Gradient(colors: [
                    palette.opticalIce.opacity(0),
                    palette.opticalIce.opacity(0.88 * focusBoost),
                    palette.opticalIceBright.opacity(min(1.0, 0.96 * focusBoost + waveGlow))
                ])
                photonCtx.stroke(
                    filament,
                    with: .linearGradient(
                        photonGradient,
                        startPoint: tailPt,
                        endPoint: headPt
                    ),
                    style: StrokeStyle(lineWidth: 1.25 + ptEnd.bend * 0.85, lineCap: .round, lineJoin: .round)
                )
            }

            // Crisp luminous photon head point
            let sparkR: CGFloat = 1.15 + ptEnd.bend * 0.55
            let sparkRect = CGRect(
                x: headPt.x - sparkR,
                y: headPt.y - sparkR,
                width: sparkR * 2,
                height: sparkR * 2
            )
            photonCtx.fill(
                Path(ellipseIn: sparkRect),
                with: .color(palette.opticalIceBright.opacity(0.92))
            )
        }
    }
}

// MARK: - Studio Half-Height Pearlescent Borosilicate Glass Capillary Stage

struct PearlescentGlassCapillaryStage: View {
    let role: MachineRole
    let nodes: [FleetNodeInfo]
    let selectedNodeIndex: Int
    let headTitle: String
    let isRunning: Bool
    let waveTrigger: Int
    let palette: TactilePalette
    let onSelectNode: (Int) -> Void

    @State private var lastWaveDate: Date = .distantPast

    private let tubeRadius: CGFloat = 3.1
    private let coreSpread: CGFloat = 1.4
    private let headRadius: CGFloat = 35
    private let ferruleRadius: CGFloat = 4.2

    private struct StageNodeLayout {
        let center: CGPoint
        let size: CGSize
        let hitRect: CGRect
        let leftFerrulePoint: CGPoint
    }

    var body: some View {
        let minStageHeight: CGFloat = role == .standalone
            ? 196
            : CGFloat(max(216, nodes.count * 62 + 44))

        GeometryReader { geo in
            let size = geo.size
            let layouts = computeNodeLayouts(in: size)

            ZStack(alignment: .topLeading) {
                TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                    let now = timeline.date
                    let time = now.timeIntervalSinceReferenceDate
                    let waveAge = max(0, now.timeIntervalSince(lastWaveDate))
                    let waveAdvance = computeWaveAdvance(waveAge: waveAge)
                    let wavePulseT: Double? = waveAge < 4.5 ? (waveAge / 4.5) : nil

                    Canvas { context, canvasSize in
                        drawStage(
                            in: canvasSize,
                            time: time,
                            waveAdvance: waveAdvance,
                            wavePulseT: wavePulseT,
                            layouts: layouts,
                            context: &context
                        )
                    }
                }

                // Transparent accessible hit targets synced identically to drawn node totems
                if role != .standalone {
                    ForEach(Array(layouts.enumerated()), id: \.offset) { idx, layout in
                        let nodeName = idx < nodes.count ? nodes[idx].shortName : "Node \(idx + 1)"
                        Button {
                            onSelectNode(idx)
                        } label: {
                            Color.clear
                                .frame(width: layout.hitRect.width, height: layout.hitRect.height)
                                .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .position(x: layout.hitRect.midX, y: layout.hitRect.midY)
                        .accessibilityLabel("Select node \(nodeName)")
                    }
                }
            }
        }
        .frame(minHeight: minStageHeight)
        .onChange(of: waveTrigger) { _, _ in
            lastWaveDate = .now
        }
    }

    /// Monotonically advancing phase term so Gentle Wave never reverses photon travel.
    private func computeWaveAdvance(waveAge: TimeInterval) -> Double {
        guard waveTrigger > 0 else { return 0 }
        let settled = Double(max(waveTrigger - 1, 0)) * 0.16
        let current = 0.16 * (1.0 - exp(-waveAge * 0.75))
        return settled + current
    }

    private func headCenter(in size: CGSize) -> CGPoint {
        CGPoint(x: max(68, size.width * 0.16), y: size.height * 0.48)
    }

    private func computeNodeLayouts(in size: CGSize) -> [StageNodeLayout] {
        guard role != .standalone, !nodes.isEmpty else { return [] }
        let count = nodes.count
        let topPad: CGFloat = 28
        let bottomPad: CGFloat = 28
        let usableH = max(size.height - topPad - bottomPad, 60)
        let cellSide: CGFloat = count <= 2 ? 46 : (count == 3 ? 42 : 38)
        let nodeX = min(max(size.width * 0.65, headCenter(in: size).x + headRadius + 96), size.width - 116)

        return (0..<count).map { idx in
            let y: CGFloat
            if count == 1 {
                y = size.height * 0.48
            } else {
                let frac = CGFloat(idx) / CGFloat(count - 1)
                y = topPad + frac * usableH
            }
            let center = CGPoint(x: nodeX, y: y)
            let cellSize = CGSize(width: cellSide, height: cellSide)
            let hitWidth = cellSide + 108
            let hitHeight = max(cellSide + 14, 50)
            let hitRect = CGRect(
                x: center.x - cellSide * 0.5 - 10,
                y: center.y - hitHeight * 0.5,
                width: hitWidth,
                height: hitHeight
            )
            let leftFerrule = CGPoint(x: center.x - cellSide * 0.5 - 3, y: center.y)
            return StageNodeLayout(
                center: center,
                size: cellSize,
                hitRect: hitRect,
                leftFerrulePoint: leftFerrule
            )
        }
    }

    private func drawStage(
        in size: CGSize,
        time: TimeInterval,
        waveAdvance: Double,
        wavePulseT: Double?,
        layouts: [StageNodeLayout],
        context: inout GraphicsContext
    ) {
        if role == .standalone {
            drawStandaloneStage(in: size, time: time, context: &context)
            return
        }

        let headPt = headCenter(in: size)

        if nodes.isEmpty {
            // 1 ghost/dormant node slot with unlit glass capillary stub
            let ghostCenter = CGPoint(
                x: min(max(size.width * 0.66, headPt.x + headRadius + 100), size.width - 122),
                y: headPt.y
            )
            let p0 = CGPoint(x: headPt.x + headRadius + 2, y: headPt.y)
            let p3 = CGPoint(x: ghostCenter.x - 24, y: ghostCenter.y)
            let stubCurve = CubicBezierCapillary(from: p0, to: p3)
            let stubConfig = CapillaryRenderConfig(
                tubeRadius: tubeRadius,
                coreSpread: coreSpread,
                photonCount: 0,
                baseSpeed: 0.085,
                isLit: false,
                isFocused: false,
                isAmberFault: false,
                time: time,
                waveAdvance: 0,
                wavePulseT: nil
            )
            BorosilicateCapillaryRenderer.draw(curve: stubCurve, config: stubConfig, palette: palette, in: &context)

            drawHollowOpticalCrown(
                at: headPt,
                ferruleAngles: [0],
                time: time,
                context: &context
            )
            drawGhostNodeSlot(at: ghostCenter, context: &context)
            drawStageCaption(
                title: headTitle.isEmpty ? "Fleet Head" : headTitle,
                subtitle: "0 GB WEIGHTS · HEAD",
                below: CGPoint(x: headPt.x, y: headPt.y + headRadius + 16),
                alignCenter: true,
                context: &context
            )
            return
        }

        // Compute Head right-rim ferrule angles aligned top-to-bottom with nodes
        let count = nodes.count
        let maxSpread = min(0.56, Double(max(count - 1, 1)) * 0.22)
        let ferruleAngles: [Double] = (0..<count).map { idx in
            guard count > 1 else { return 0 }
            let frac = Double(idx) / Double(count - 1)
            return -maxSpread + frac * (maxSpread * 2)
        }

        // Passes 1–3: Draw all capillaries first so ferrules and totems seat cleanly over endpoints
        for (idx, layout) in layouts.enumerated() {
            let node = nodes[idx]
            let angle = ferruleAngles[idx]
            let p0 = CGPoint(
                x: headPt.x + cos(angle) * (headRadius + 2.0),
                y: headPt.y + sin(angle) * (headRadius + 2.0)
            )
            let curve = CubicBezierCapillary(from: p0, to: layout.leftFerrulePoint)

            let decodeBoost = node.liveDecodeTokS > 0 ? min(0.032, node.liveDecodeTokS / 600.0) : 0
            let laneBoost = Double(idx % 3) * 0.011
            let speed = 0.086 + laneBoost + decodeBoost

            let config = CapillaryRenderConfig(
                tubeRadius: tubeRadius,
                coreSpread: coreSpread,
                photonCount: 14,
                baseSpeed: speed,
                isLit: isRunning && node.up,
                isFocused: idx == selectedNodeIndex,
                isAmberFault: !node.up,
                time: time,
                waveAdvance: waveAdvance,
                wavePulseT: wavePulseT
            )
            BorosilicateCapillaryRenderer.draw(curve: curve, config: config, palette: palette, in: &context)
        }

        // Pass 4: Left Hollow Optical Crown totem & right Node Compute Cell totems
        drawHollowOpticalCrown(
            at: headPt,
            ferruleAngles: ferruleAngles,
            time: time,
            context: &context
        )
        drawStageCaption(
            title: headTitle.isEmpty ? "Fleet Head" : headTitle,
            subtitle: "0 GB WEIGHTS",
            below: CGPoint(x: headPt.x, y: headPt.y + headRadius + 16),
            alignCenter: true,
            context: &context
        )

        for (idx, layout) in layouts.enumerated() {
            drawNodeComputeCell(
                node: nodes[idx],
                layout: layout,
                isSelected: idx == selectedNodeIndex,
                context: &context
            )
        }
    }

    // MARK: Pass 4 Totems

    private func drawStandaloneStage(
        in size: CGSize,
        time: TimeInterval,
        context: inout GraphicsContext
    ) {
        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.44)
        let outerR: CGFloat = 38

        // Two slow breathing concentric opticalIce rings
        for ringIdx in 0..<2 {
            let phase = time * 0.75 + Double(ringIdx) * 1.4
            let breath = 0.5 + 0.5 * sin(phase)
            let ringR = outerR + 11 + CGFloat(ringIdx) * 12 + CGFloat(breath) * (isRunning ? 3.5 : 1.0)
            let ringOpacity = isRunning
                ? (0.28 - Double(ringIdx) * 0.09) * (0.65 + 0.35 * breath)
                : 0.10
            let ringRect = CGRect(x: center.x - ringR, y: center.y - ringR, width: ringR * 2, height: ringR * 2)
            context.stroke(
                Path(ellipseIn: ringRect),
                with: .color(palette.opticalIce.opacity(ringOpacity)),
                style: StrokeStyle(lineWidth: ringIdx == 0 ? 1.4 : 1.0)
            )
        }

        // Raised circular machined bezel
        let outerRect = CGRect(x: center.x - outerR, y: center.y - outerR, width: outerR * 2, height: outerR * 2)
        context.drawLayer { layer in
            layer.addFilter(.shadow(color: palette.outerShadow, radius: 10, x: 5, y: 6))
            layer.addFilter(.shadow(color: palette.outerHighlight, radius: 7, x: -4, y: -4))
            layer.fill(
                Path(ellipseIn: outerRect),
                with: .linearGradient(
                    Gradient(colors: [palette.raisedTop, palette.raisedBottom]),
                    startPoint: CGPoint(x: outerRect.minX, y: outerRect.minY),
                    endPoint: CGPoint(x: outerRect.maxX, y: outerRect.maxY)
                )
            )
        }
        context.stroke(
            Path(ellipseIn: outerRect),
            with: .linearGradient(
                Gradient(colors: [palette.bevelHighlight, palette.bevelShadow]),
                startPoint: CGPoint(x: outerRect.minX, y: outerRect.minY),
                endPoint: CGPoint(x: outerRect.maxX, y: outerRect.maxY)
            ),
            lineWidth: 1.1
        )

        // Recessed inner well
        let wellR: CGFloat = outerR - 8
        let wellRect = CGRect(x: center.x - wellR, y: center.y - wellR, width: wellR * 2, height: wellR * 2)
        context.fill(Path(ellipseIn: wellRect), with: .color(palette.wellDeep))
        context.stroke(Path(ellipseIn: wellRect), with: .color(palette.innerShadowDark.opacity(0.65)), lineWidth: 1.4)

        // Solid Obsidian core
        let coreR: CGFloat = 18.5
        let coreRect = CGRect(x: center.x - coreR, y: center.y - coreR, width: coreR * 2, height: coreR * 2)
        context.fill(
            Path(ellipseIn: coreRect),
            with: .linearGradient(
                Gradient(colors: [palette.obsidianTop, palette.obsidianBottom]),
                startPoint: CGPoint(x: coreRect.minX, y: coreRect.minY),
                endPoint: CGPoint(x: coreRect.maxX, y: coreRect.maxY)
            )
        )

        // Central opticalIce pupil dot
        let pupilPulse = isRunning ? (0.82 + 0.18 * sin(time * 1.4)) : 0.45
        let pupilGlowR: CGFloat = 8.5
        let pupilGlowRect = CGRect(x: center.x - pupilGlowR, y: center.y - pupilGlowR, width: pupilGlowR * 2, height: pupilGlowR * 2)
        context.fill(
            Path(ellipseIn: pupilGlowRect),
            with: .radialGradient(
                Gradient(colors: [palette.opticalIce.opacity(0.42 * pupilPulse), .clear]),
                center: center,
                startRadius: 0,
                endRadius: pupilGlowR
            )
        )
        let pupilR: CGFloat = 4.2
        let pupilRect = CGRect(x: center.x - pupilR, y: center.y - pupilR, width: pupilR * 2, height: pupilR * 2)
        context.fill(Path(ellipseIn: pupilRect), with: .color(palette.opticalIce.opacity(pupilPulse)))
        let brightR: CGFloat = 2.0
        context.fill(
            Path(ellipseIn: CGRect(x: center.x - brightR, y: center.y - brightR, width: brightR * 2, height: brightR * 2)),
            with: .color(palette.opticalIceBright.opacity(pupilPulse))
        )

        drawStageCaption(
            title: headTitle.isEmpty ? "Local Host" : headTitle,
            subtitle: isRunning ? "LOCAL ENGINE · ACTIVE" : "LOCAL ENGINE · STANDBY",
            below: CGPoint(x: center.x, y: center.y + outerR + 20),
            alignCenter: true,
            context: &context
        )
    }

    private func drawHollowOpticalCrown(
        at center: CGPoint,
        ferruleAngles: [Double],
        time: TimeInterval,
        context: inout GraphicsContext
    ) {
        let outerRect = CGRect(
            x: center.x - headRadius,
            y: center.y - headRadius,
            width: headRadius * 2,
            height: headRadius * 2
        )

        // Subtle optical breathing halo when running
        if isRunning {
            let breath = 0.5 + 0.5 * sin(time * 0.9)
            let haloR = headRadius + 7 + CGFloat(breath) * 2
            let haloRect = CGRect(x: center.x - haloR, y: center.y - haloR, width: haloR * 2, height: haloR * 2)
            context.stroke(
                Path(ellipseIn: haloRect),
                with: .color(palette.opticalIce.opacity(0.14 + 0.10 * breath)),
                lineWidth: 1.2
            )
        }

        // Raised outer machined bezel
        context.drawLayer { layer in
            layer.addFilter(.shadow(color: palette.outerShadow, radius: 9, x: 4, y: 5))
            layer.addFilter(.shadow(color: palette.outerHighlight, radius: 6, x: -3, y: -3))
            layer.fill(
                Path(ellipseIn: outerRect),
                with: .linearGradient(
                    Gradient(colors: [palette.raisedTop, palette.raisedBottom]),
                    startPoint: CGPoint(x: outerRect.minX, y: outerRect.minY),
                    endPoint: CGPoint(x: outerRect.maxX, y: outerRect.maxY)
                )
            )
        }
        context.stroke(
            Path(ellipseIn: outerRect),
            with: .linearGradient(
                Gradient(colors: [palette.bevelHighlight, palette.bevelShadow]),
                startPoint: CGPoint(x: outerRect.minX, y: outerRect.minY),
                endPoint: CGPoint(x: outerRect.maxX, y: outerRect.maxY)
            ),
            lineWidth: 1.1
        )

        // Deeply recessed inner well
        let wellR = headRadius - 8
        let wellRect = CGRect(x: center.x - wellR, y: center.y - wellR, width: wellR * 2, height: wellR * 2)
        context.fill(Path(ellipseIn: wellRect), with: .color(palette.wellDeep))
        context.stroke(Path(ellipseIn: wellRect), with: .color(palette.innerShadowDark.opacity(0.6)), lineWidth: 1.2)

        // Hollow Obsidian crown ring (open center = 0 GB local weights)
        let ringR: CGFloat = 15.5
        let ringRect = CGRect(x: center.x - ringR, y: center.y - ringR, width: ringR * 2, height: ringR * 2)
        context.stroke(
            Path(ellipseIn: ringRect),
            with: .linearGradient(
                Gradient(colors: [palette.obsidianTop, palette.obsidianBottom]),
                startPoint: CGPoint(x: ringRect.minX, y: ringRect.minY),
                endPoint: CGPoint(x: ringRect.maxX, y: ringRect.maxY)
            ),
            style: StrokeStyle(lineWidth: 5.5)
        )

        // Machined micro-ferrules on trailing rim (r = 4.2pt)
        for angle in ferruleAngles {
            let fCenter = CGPoint(
                x: center.x + cos(angle) * headRadius,
                y: center.y + sin(angle) * headRadius
            )
            drawMicroFerrule(
                at: fCenter,
                radius: ferruleRadius,
                isActive: isRunning && !nodes.isEmpty,
                isAmber: false,
                context: &context
            )
        }
    }

    private func drawGhostNodeSlot(at center: CGPoint, context: inout GraphicsContext) {
        let side: CGFloat = 44
        let rect = CGRect(x: center.x - side * 0.5, y: center.y - side * 0.5, width: side, height: side)
        let path = RoundedRectangle(cornerRadius: side * 0.28, style: .continuous).path(in: rect)

        context.fill(path, with: .color(palette.wellDeep.opacity(0.55)))
        context.stroke(
            path,
            with: .color(palette.inkMuted.opacity(0.40)),
            style: StrokeStyle(lineWidth: 1.2, dash: [4, 3])
        )

        let leftFerrule = CGPoint(x: rect.minX, y: center.y)
        drawMicroFerrule(at: leftFerrule, radius: 3.6, isActive: false, isAmber: false, context: &context)

        let textPt = CGPoint(x: rect.maxX + 12, y: center.y)
        let label = Text("awaiting node join…")
            .font(.system(size: 11, weight: .medium, design: .monospaced))
            .foregroundStyle(palette.inkMuted)
        context.draw(label, at: textPt, anchor: .leading)
    }

    private func drawNodeComputeCell(
        node: FleetNodeInfo,
        layout: StageNodeLayout,
        isSelected: Bool,
        context: inout GraphicsContext
    ) {
        let w = layout.size.width
        let h = layout.size.height
        let rect = CGRect(x: layout.center.x - w * 0.5, y: layout.center.y - h * 0.5, width: w, height: h)
        let outerPath = RoundedRectangle(cornerRadius: w * 0.28, style: .continuous).path(in: rect)

        // Soft-extruded squircle housing
        context.drawLayer { layer in
            layer.addFilter(.shadow(color: palette.outerShadow, radius: 7, x: 3.5, y: 4.5))
            layer.addFilter(.shadow(color: palette.outerHighlight, radius: 5, x: -2.5, y: -2.5))
            layer.fill(
                outerPath,
                with: .linearGradient(
                    Gradient(colors: [palette.raisedTop, palette.raisedBottom]),
                    startPoint: CGPoint(x: rect.minX, y: rect.minY),
                    endPoint: CGPoint(x: rect.maxX, y: rect.maxY)
                )
            )
        }

        if isSelected {
            context.stroke(outerPath, with: .color(palette.coral.opacity(0.92)), lineWidth: 1.5)
        } else {
            context.stroke(
                outerPath,
                with: .linearGradient(
                    Gradient(colors: [palette.bevelHighlight, palette.bevelShadow]),
                    startPoint: CGPoint(x: rect.minX, y: rect.minY),
                    endPoint: CGPoint(x: rect.maxX, y: rect.maxY)
                ),
                lineWidth: 1.0
            )
        }

        // Recessed compute chamber
        let inset = w * 0.17
        let chamberRect = rect.insetBy(dx: inset, dy: inset)
        let chamberPath = RoundedRectangle(cornerRadius: w * 0.15, style: .continuous).path(in: chamberRect)
        context.fill(chamberPath, with: .color(palette.wellDeep))
        context.stroke(chamberPath, with: .color(palette.innerShadowDark.opacity(0.55)), lineWidth: 1.0)

        // 4 parallel vertical lane bars proportional to lanesActive / effectiveMaxLanes
        let safeMax = max(node.effectiveMaxLanes, 1)
        let ratio = min(max(Double(node.lanesActive) / Double(safeMax), 0), 1)
        let filledUnits = ratio * 4.0
        let barArea = chamberRect.insetBy(dx: 4, dy: 4.5)
        let gap: CGFloat = 2.5
        let barW = max(2.2, (barArea.width - gap * 3) / 4.0)

        for i in 0..<4 {
            let x = barArea.minX + CGFloat(i) * (barW + gap)
            let trackRect = CGRect(x: x, y: barArea.minY, width: barW, height: barArea.height)
            let trackPath = Capsule(style: .continuous).path(in: trackRect)
            context.fill(trackPath, with: .color(palette.inkMuted.opacity(0.22)))

            let rawFill = min(max(filledUnits - Double(i), 0), 1)
            let effectiveFill = (node.lanesActive > 0 && i == 0) ? max(rawFill, 0.35) : rawFill
            if effectiveFill > 0.01 {
                let fillH = max(3, barArea.height * CGFloat(effectiveFill))
                let fillRect = CGRect(
                    x: x,
                    y: barArea.maxY - fillH,
                    width: barW,
                    height: fillH
                )
                let fillColor: Color = {
                    if !node.up { return palette.amber.opacity(0.75) }
                    return isSelected ? palette.coral : palette.ink
                }()
                context.fill(Capsule(style: .continuous).path(in: fillRect), with: .color(fillColor))
            }
        }

        // Leading coupler: outward plug for joined nodes, inset notch for dialed nodes
        if node.isDialed {
            let notchRect = CGRect(x: rect.minX - 1.5, y: layout.center.y - 5.5, width: 6, height: 11)
            let notchPath = RoundedRectangle(cornerRadius: 2.5, style: .continuous).path(in: notchRect)
            context.fill(notchPath, with: .color(palette.wellDeep))
            let jewelColor = node.up ? palette.opticalIce : palette.amber
            let jewelRect = CGRect(x: rect.minX + 0.5, y: layout.center.y - 2, width: 4, height: 4)
            context.fill(Path(ellipseIn: jewelRect), with: .color(jewelColor))
        } else {
            drawMicroFerrule(
                at: CGPoint(x: rect.minX - 1.5, y: layout.center.y),
                radius: ferruleRadius,
                isActive: isRunning && node.up,
                isAmber: !node.up,
                context: &context
            )
        }

        // Right-side node telemetry label
        let labelX = rect.maxX + 10
        let nameText = Text(node.shortName)
            .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
            .foregroundStyle(isSelected ? palette.ink : palette.inkSecondary)
        context.draw(nameText, at: CGPoint(x: labelX, y: layout.center.y - 6.5), anchor: .leading)

        let detailString: String = {
            if !node.up {
                return node.isDialed ? "dialed · down" : "offline"
            }
            if node.liveDecodeTokS > 0.5 {
                return String(format: "%d/%d · %.0f t/s", node.lanesActive, safeMax, node.liveDecodeTokS)
            }
            return "\(node.lanesActive)/\(safeMax) lanes"
        }()

        let detailColor: Color = {
            if !node.up { return palette.amber }
            if node.liveDecodeTokS > 0.5 { return palette.opticalIce }
            return palette.inkMuted
        }()

        let detailText = Text(detailString)
            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
            .foregroundStyle(detailColor)
        context.draw(detailText, at: CGPoint(x: labelX, y: layout.center.y + 7.5), anchor: .leading)
    }

    private func drawMicroFerrule(
        at center: CGPoint,
        radius: CGFloat,
        isActive: Bool,
        isAmber: Bool,
        context: inout GraphicsContext
    ) {
        let outerRect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        context.fill(
            Path(ellipseIn: outerRect),
            with: .linearGradient(
                Gradient(colors: [palette.raisedTop, palette.raisedBottom]),
                startPoint: CGPoint(x: outerRect.minX, y: outerRect.minY),
                endPoint: CGPoint(x: outerRect.maxX, y: outerRect.maxY)
            )
        )
        context.stroke(Path(ellipseIn: outerRect), with: .color(palette.bevelShadow), lineWidth: 0.8)

        let coreColor: Color = isAmber
            ? palette.amber
            : (isActive ? palette.opticalIce : palette.opticalIce.opacity(0.35))
        let innerR = radius * 0.56
        let innerRect = CGRect(x: center.x - innerR, y: center.y - innerR, width: innerR * 2, height: innerR * 2)
        context.fill(Path(ellipseIn: innerRect), with: .color(coreColor))

        if isActive || isAmber {
            let glowR = radius * 1.6
            let glowRect = CGRect(x: center.x - glowR, y: center.y - glowR, width: glowR * 2, height: glowR * 2)
            context.fill(
                Path(ellipseIn: glowRect),
                with: .radialGradient(
                    Gradient(colors: [coreColor.opacity(0.45), .clear]),
                    center: center,
                    startRadius: 0,
                    endRadius: glowR
                )
            )
        }
    }

    private func drawStageCaption(
        title: String,
        subtitle: String,
        below anchor: CGPoint,
        alignCenter: Bool,
        context: inout GraphicsContext
    ) {
        let titleText = Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(palette.ink)
        let subtitleText = Text(subtitle)
            .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
            .foregroundStyle(palette.inkSecondary)

        let textAnchor: UnitPoint = alignCenter ? .center : .leading
        context.draw(titleText, at: anchor, anchor: textAnchor)
        context.draw(subtitleText, at: CGPoint(x: anchor.x, y: anchor.y + 13), anchor: textAnchor)
    }
}

// MARK: - Calm Menu Bar Popover Micro-Capillary

struct CompactOpticalRibbonView: View {
    let nodeCount: Int
    let focusedIndex: Int
    let isActive: Bool
    let palette: TactilePalette

    private let tubeRadius: CGFloat = 2.35
    private let coreSpread: CGFloat = 1.05

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                drawCompactRibbon(in: size, time: time, context: &context)
            }
        }
        .frame(height: 52)
    }

    private func drawCompactRibbon(
        in size: CGSize,
        time: TimeInterval,
        context: inout GraphicsContext
    ) {
        let slots = max(nodeCount, 1)
        let clampedFocus = min(max(focusedIndex, 0), slots - 1)

        // Left Head hollow Obsidian ring
        let headCenter = CGPoint(x: 24, y: 17)
        let headR: CGFloat = 10.5
        let ferruleCenter = CGPoint(x: headCenter.x + headR + 1.5, y: headCenter.y)

        // Mini-node slots along lower-right horizontal lane
        let slotAreaStartX = max(size.width * 0.50, 128)
        let slotAreaEndX = max(slotAreaStartX + 24, size.width - 22)
        let slotSpacing = slots > 1 ? (slotAreaEndX - slotAreaStartX) / CGFloat(slots - 1) : 0
        let slotCenters: [CGPoint] = (0..<slots).map { idx in
            let x = slots == 1 ? slotAreaEndX : (slotAreaStartX + CGFloat(idx) * slotSpacing)
            return CGPoint(x: x, y: 35)
        }

        let targetCenter = slotCenters[clampedFocus]
        let targetFerrule = CGPoint(x: targetCenter.x - 10.5, y: targetCenter.y)

        // Draw faint dormant hairline branches to unfocused slots
        for (idx, center) in slotCenters.enumerated() where idx != clampedFocus {
            let dormantEnd = CGPoint(x: center.x - 9.5, y: center.y)
            let dormantCurve = CubicBezierCapillary(from: ferruleCenter, to: dormantEnd, horizontalInflection: 6)
            let dormantPath = dormantCurve.offsetPath(samples: dormantCurve.polylineSamples(steps: 36), normalOffset: 0)
            context.stroke(
                dormantPath,
                with: .color(palette.inkMuted.opacity(0.18)),
                style: StrokeStyle(lineWidth: 1.0, lineCap: .round)
            )
        }

        // Single slender half-height (4.7pt outer diameter) pearlescent glass micro-capillary to focused mini-node
        let activeCurve = CubicBezierCapillary(from: ferruleCenter, to: targetFerrule, horizontalInflection: 8)
        let config = CapillaryRenderConfig(
            tubeRadius: tubeRadius,
            coreSpread: coreSpread,
            photonCount: 10,
            baseSpeed: 0.095,
            isLit: isActive && nodeCount > 0,
            isFocused: true,
            isAmberFault: false,
            time: time,
            waveAdvance: 0,
            wavePulseT: nil
        )
        BorosilicateCapillaryRenderer.draw(curve: activeCurve, config: config, palette: palette, in: &context)

        // Mini Head hollow ring
        let headRect = CGRect(x: headCenter.x - headR, y: headCenter.y - headR, width: headR * 2, height: headR * 2)
        context.fill(
            Path(ellipseIn: headRect),
            with: .linearGradient(
                Gradient(colors: [palette.raisedTop, palette.raisedBottom]),
                startPoint: CGPoint(x: headRect.minX, y: headRect.minY),
                endPoint: CGPoint(x: headRect.maxX, y: headRect.maxY)
            )
        )
        context.stroke(Path(ellipseIn: headRect), with: .color(palette.bevelShadow), lineWidth: 0.8)

        let ringR: CGFloat = 5.4
        let ringRect = CGRect(x: headCenter.x - ringR, y: headCenter.y - ringR, width: ringR * 2, height: ringR * 2)
        context.fill(Path(ellipseIn: ringRect.insetBy(dx: -2, dy: -2)), with: .color(palette.wellDeep))
        context.stroke(
            Path(ellipseIn: ringRect),
            with: .linearGradient(
                Gradient(colors: [palette.obsidianTop, palette.obsidianBottom]),
                startPoint: CGPoint(x: ringRect.minX, y: ringRect.minY),
                endPoint: CGPoint(x: ringRect.maxX, y: ringRect.maxY)
            ),
            lineWidth: 2.3
        )

        // Right-rim mini ferrule on Head
        let fDot = CGRect(x: ferruleCenter.x - 2.4, y: ferruleCenter.y - 2.4, width: 4.8, height: 4.8)
        context.fill(
            Path(ellipseIn: fDot),
            with: .color(isActive && nodeCount > 0 ? palette.opticalIce : palette.opticalIce.opacity(0.45))
        )

        // Mini-node slots
        for (idx, center) in slotCenters.enumerated() {
            let isFocus = idx == clampedFocus
            let slotSide: CGFloat = isFocus ? 17 : 13
            let slotRect = CGRect(
                x: center.x - slotSide * 0.5,
                y: center.y - slotSide * 0.5,
                width: slotSide,
                height: slotSide
            )
            let slotPath = RoundedRectangle(cornerRadius: slotSide * 0.30, style: .continuous).path(in: slotRect)
            context.fill(
                slotPath,
                with: .linearGradient(
                    Gradient(colors: [palette.raisedTop, palette.raisedBottom]),
                    startPoint: CGPoint(x: slotRect.minX, y: slotRect.minY),
                    endPoint: CGPoint(x: slotRect.maxX, y: slotRect.maxY)
                )
            )
            context.stroke(
                slotPath,
                with: .color(isFocus && nodeCount > 0 ? palette.coral.opacity(0.85) : palette.bevelShadow),
                lineWidth: isFocus ? 1.15 : 0.7
            )

            let innerRect = slotRect.insetBy(dx: 3.4, dy: 3.4)
            let innerPath = RoundedRectangle(cornerRadius: slotSide * 0.14, style: .continuous).path(in: innerRect)
            context.fill(innerPath, with: .color(palette.wellDeep))

            if isFocus && nodeCount > 0 {
                let coreDot = CGRect(x: center.x - 2.1, y: center.y - 2.1, width: 4.2, height: 4.2)
                context.fill(
                    Path(ellipseIn: coreDot),
                    with: .color(isActive ? palette.opticalIce : palette.inkMuted)
                )
            }
        }
    }
}
