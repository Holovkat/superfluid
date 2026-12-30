import AppKit
import SuperfluidMenuBarCore
import SwiftUI

// MARK: - Appearance Helpers

extension AppearanceMode {
    var swiftUIColorScheme: ColorScheme? {
        switch self {
        case .light: .light
        case .dark: .dark
        case .system: nil
        }
    }

    var nsAppearance: NSAppearance? {
        switch self {
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        case .system: nil
        }
    }
}

// MARK: - Tactile Soft-Extruded Palette

struct TactilePalette: Equatable, Sendable {
    let isDark: Bool

    let canvas: Color
    let canvasAlt: Color
    let surface: Color
    let raisedTop: Color
    let raisedBottom: Color
    let well: Color
    let wellDeep: Color

    let ink: Color
    let inkSecondary: Color
    let inkMuted: Color

    let obsidianTop: Color
    let obsidianBottom: Color
    let obsidianFg: Color

    let coral: Color
    let coralBright: Color
    let emerald: Color
    let amber: Color
    let chartBlue: Color
    let chartCyan: Color
    let chartPurple: Color
    let opticalIce: Color
    let opticalIceBright: Color
    let pearlAqua: Color
    let pearlViolet: Color
    let pearlRose: Color

    let outerHighlight: Color
    let outerShadow: Color
    let innerShadowDark: Color
    let innerShadowLight: Color
    let bevelHighlight: Color
    let bevelShadow: Color
    let microTagBorder: Color
    let divider: Color

    static let porcelainLight = TactilePalette(
        isDark: false,
        canvas: Color(hex: 0xE6EAEE),
        canvasAlt: Color(hex: 0xECEEF1),
        surface: Color(hex: 0xE4E8EC),
        raisedTop: Color(hex: 0xF5F7FA),
        raisedBottom: Color(hex: 0xE2E7ED),
        well: Color(hex: 0xD8DDE4),
        wellDeep: Color(hex: 0xD0D6DF),
        ink: Color(hex: 0x181A1E),
        inkSecondary: Color(hex: 0x656D7A),
        inkMuted: Color(hex: 0x8A92A0),
        obsidianTop: Color(hex: 0x24272D),
        obsidianBottom: Color(hex: 0x0E0F12),
        obsidianFg: Color(hex: 0xF7F8FA),
        coral: Color(hex: 0xE5563D),
        coralBright: Color(hex: 0xEB6548),
        emerald: Color(hex: 0x289E6A),
        amber: Color(hex: 0xD9822B),
        chartBlue: Color(hex: 0x2D6CDF),
        chartCyan: Color(hex: 0x1792A4),
        chartPurple: Color(hex: 0x7A4DD8),
        opticalIce: Color(hex: 0x4A90E6),
        opticalIceBright: Color(hex: 0xFFFFFF),
        pearlAqua: Color(hex: 0x58BCEE),
        pearlViolet: Color(hex: 0xB890F8),
        pearlRose: Color(hex: 0xF4A6CA),
        outerHighlight: Color.white.opacity(0.90),
        outerShadow: Color(red: 168 / 255, green: 178 / 255, blue: 193 / 255).opacity(0.56),
        innerShadowDark: Color(red: 164 / 255, green: 174 / 255, blue: 189 / 255).opacity(0.68),
        innerShadowLight: Color.white.opacity(0.92),
        bevelHighlight: Color.white.opacity(0.86),
        bevelShadow: Color(red: 175 / 255, green: 184 / 255, blue: 197 / 255).opacity(0.32),
        microTagBorder: Color(hex: 0x181A1E).opacity(0.16),
        divider: Color(hex: 0x6E7683).opacity(0.15)
    )

    static let basaltDark = TactilePalette(
        isDark: true,
        canvas: Color(hex: 0x16181C),
        canvasAlt: Color(hex: 0x121418),
        surface: Color(hex: 0x1F2228),
        raisedTop: Color(hex: 0x2D323A),
        raisedBottom: Color(hex: 0x202329),
        well: Color(hex: 0x15171B),
        wellDeep: Color(hex: 0x101216),
        ink: Color(hex: 0xEFF2F6),
        inkSecondary: Color(hex: 0x9199A7),
        inkMuted: Color(hex: 0x69717F),
        obsidianTop: Color(hex: 0xF7F9FC),
        obsidianBottom: Color(hex: 0xDCE2EB),
        obsidianFg: Color(hex: 0x14161A),
        coral: Color(hex: 0xF06449),
        coralBright: Color(hex: 0xFF765B),
        emerald: Color(hex: 0x38C284),
        amber: Color(hex: 0xF0A04B),
        chartBlue: Color(hex: 0x5B9BFF),
        chartCyan: Color(hex: 0x3CCCE0),
        chartPurple: Color(hex: 0xA882FF),
        opticalIce: Color(hex: 0xA8D6FF),
        opticalIceBright: Color(hex: 0xF4FBFF),
        pearlAqua: Color(hex: 0x9BE8FF),
        pearlViolet: Color(hex: 0xE2BEFF),
        pearlRose: Color(hex: 0xFFCCE2),
        outerHighlight: Color.white.opacity(0.055),
        outerShadow: Color.black.opacity(0.66),
        innerShadowDark: Color.black.opacity(0.80),
        innerShadowLight: Color.white.opacity(0.055),
        bevelHighlight: Color.white.opacity(0.095),
        bevelShadow: Color.black.opacity(0.46),
        microTagBorder: Color(hex: 0xEFF2F6).opacity(0.18),
        divider: Color(hex: 0xEFF2F6).opacity(0.08)
    )

    static func resolve(mode: AppearanceMode, systemScheme: ColorScheme) -> TactilePalette {
        switch mode {
        case .light: .porcelainLight
        case .dark: .basaltDark
        case .system: systemScheme == .dark ? .basaltDark : .porcelainLight
        }
    }

    var raisedGradient: LinearGradient {
        LinearGradient(
            colors: [raisedTop, raisedBottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var obsidianGradient: LinearGradient {
        LinearGradient(
            colors: [obsidianTop, obsidianBottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var bevelGradient: LinearGradient {
        LinearGradient(
            colors: [bevelHighlight, bevelShadow],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

// MARK: - Surface ViewModifiers

extension View {
    /// Soft-extruded Bento column or floating card surface.
    func tactileCard(_ palette: TactilePalette, cornerRadius: CGFloat = 24) -> some View {
        background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(palette.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(palette.bevelGradient, lineWidth: 1)
                )
                .shadow(color: palette.outerHighlight, radius: 9, x: -5, y: -5)
                .shadow(color: palette.outerShadow, radius: 13, x: 7, y: 8)
        )
    }

    /// Tactile raised pill / button / active tile surface.
    func tactileRaised(_ palette: TactilePalette, cornerRadius: CGFloat = 14) -> some View {
        background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(palette.raisedGradient)
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(palette.bevelGradient, lineWidth: 1)
                )
                .shadow(color: palette.outerHighlight, radius: 6, x: -3, y: -3)
                .shadow(color: palette.outerShadow, radius: 8, x: 4, y: 5)
        )
    }

    /// Physical recessed inset well using SwiftUI inner shadows.
    func tactileWell(_ palette: TactilePalette, cornerRadius: CGFloat = 18) -> some View {
        background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(
                    palette.well
                        .shadow(.inner(color: palette.innerShadowDark, radius: 4.5, x: 2.5, y: 2.5))
                        .shadow(.inner(color: palette.innerShadowLight, radius: 4.5, x: -2.5, y: -2.5))
                )
        )
    }

    /// Deeper physical recessed inset well using SwiftUI inner shadows.
    func tactileWellDeep(_ palette: TactilePalette, cornerRadius: CGFloat = 20) -> some View {
        background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(
                    palette.wellDeep
                        .shadow(.inner(color: palette.innerShadowDark, radius: 5.5, x: 3, y: 3))
                        .shadow(.inner(color: palette.innerShadowLight, radius: 5.5, x: -3, y: -3))
                )
        )
    }

    /// Physical recessed capsule/pill groove.
    func tactileWellPill(_ palette: TactilePalette) -> some View {
        background(
            Capsule(style: .continuous)
                .fill(
                    palette.well
                        .shadow(.inner(color: palette.innerShadowDark, radius: 4, x: 2.5, y: 2.5))
                        .shadow(.inner(color: palette.innerShadowLight, radius: 4, x: -2.5, y: -2.5))
                )
        )
    }
}

// MARK: - Tactile Controls

struct TactileMicroTag: View {
    let text: String
    let palette: TactilePalette
    var isObsidian: Bool = false
    var dotColor: Color? = nil

    var body: some View {
        HStack(spacing: 4) {
            if let dotColor {
                Circle()
                    .fill(dotColor)
                    .frame(width: 5.5, height: 5.5)
                    .shadow(color: dotColor.opacity(0.6), radius: 3)
            }
            Text(text.uppercased())
                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                .tracking(0.6)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .foregroundStyle(isObsidian ? palette.obsidianFg : palette.inkSecondary)
        .background {
            if isObsidian {
                Capsule(style: .continuous)
                    .fill(palette.obsidianGradient)
            } else {
                Capsule(style: .continuous)
                    .stroke(palette.microTagBorder, lineWidth: 1)
            }
        }
    }
}

enum TactileKnobStyle {
    case standard
    case coral
    case obsidian
    case activeRaised
}

struct TactileCircularKnob: View {
    let systemImage: String
    let palette: TactilePalette
    var size: CGFloat = 34
    var iconSize: CGFloat = 13
    var style: TactileKnobStyle = .standard
    var helpText: String = ""
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: iconSize, weight: style == .coral ? .semibold : .medium))
                .foregroundStyle(foregroundColor)
                .frame(width: size, height: size)
                .background {
                    if style == .obsidian {
                        Circle()
                            .fill(palette.obsidianGradient)
                            .shadow(color: palette.outerShadow, radius: 8, x: 0, y: 4)
                    } else {
                        Circle()
                            .fill(palette.raisedGradient)
                            .overlay(Circle().stroke(palette.bevelGradient, lineWidth: 1))
                            .shadow(color: palette.outerHighlight, radius: 5, x: -3, y: -3)
                            .shadow(color: palette.outerShadow, radius: 7, x: 3.5, y: 4.5)
                    }
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(helpText)
    }

    private var foregroundColor: Color {
        switch style {
        case .standard: palette.inkSecondary
        case .activeRaised: palette.ink
        case .coral: palette.coral
        case .obsidian: palette.obsidianFg
        }
    }
}

struct TactileObsidianPillButton: View {
    let title: String
    var systemImage: String? = nil
    let palette: TactilePalette
    var isDisabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 11, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(palette.obsidianFg)
            .padding(.horizontal, 14)
            .frame(height: 32)
            .background(
                Capsule(style: .continuous)
                    .fill(palette.obsidianGradient)
                    .shadow(color: palette.outerShadow, radius: 8, x: 0, y: 4)
            )
            .opacity(isDisabled ? 0.45 : 1.0)
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
    }
}

struct TactileSegmentedControl<Option: Identifiable & Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let palette: TactilePalette
    var horizontalPadding: CGFloat = 12
    var verticalPadding: CGFloat = 5
    var expandEqually: Bool = false
    let label: (Option) -> String

    @Namespace private var segmentNamespace

    init(
        options: [Option],
        selection: Binding<Option>,
        palette: TactilePalette,
        horizontalPadding: CGFloat = 12,
        verticalPadding: CGFloat = 5,
        expandEqually: Bool = false,
        label: @escaping (Option) -> String
    ) {
        self.options = options
        self._selection = selection
        self.palette = palette
        self.horizontalPadding = horizontalPadding
        self.verticalPadding = verticalPadding
        self.expandEqually = expandEqually
        self.label = label
    }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                let isSelected = selection == option
                Button {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        selection = option
                    }
                } label: {
                    Text(label(option))
                        .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? palette.ink : palette.inkSecondary)
                        .scaleEffect(isSelected ? 1.0 : 0.965)
                        .opacity(isSelected ? 1.0 : 0.74)
                        .padding(.horizontal, horizontalPadding)
                        .padding(.vertical, verticalPadding)
                        .frame(maxWidth: expandEqually ? .infinity : nil)
                        .background {
                            if isSelected {
                                Capsule(style: .continuous)
                                    .fill(palette.raisedGradient)
                                    .overlay(Capsule().stroke(palette.bevelGradient, lineWidth: 0.8))
                                    .shadow(color: palette.outerHighlight, radius: 4, x: -2, y: -2)
                                    .shadow(color: palette.outerShadow, radius: 5, x: 2.5, y: 3)
                                    .matchedGeometryEffect(id: "tactileSegmentThumb", in: segmentNamespace)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3.5)
        .tactileWellPill(palette)
    }
}

struct TactileSledRow<Content: View>: View {
    let isSelected: Bool
    let namespace: Namespace.ID
    var sledID: String = "tactileSelectionSled"
    let palette: TactilePalette
    var cornerRadius: CGFloat = 16
    var showCoralEdge: Bool = true
    let action: () -> Void
    @ViewBuilder let content: () -> Content

    init(
        isSelected: Bool,
        namespace: Namespace.ID,
        sledID: String = "tactileSelectionSled",
        palette: TactilePalette,
        cornerRadius: CGFloat = 16,
        showCoralEdge: Bool = true,
        action: @escaping () -> Void,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.isSelected = isSelected
        self.namespace = namespace
        self.sledID = sledID
        self.palette = palette
        self.cornerRadius = cornerRadius
        self.showCoralEdge = showCoralEdge
        self.action = action
        self.content = content
    }

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                action()
            }
        } label: {
            content()
                .scaleEffect(isSelected ? 1.0 : 0.982)
                .opacity(isSelected ? 1.0 : 0.66)
                .offset(x: isSelected ? 1.5 : 0)
                .background {
                    if isSelected {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(palette.raisedGradient)
                            .overlay(
                                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                    .stroke(palette.bevelGradient, lineWidth: 1)
                            )
                            .overlay(alignment: .leading) {
                                if showCoralEdge {
                                    Capsule(style: .continuous)
                                        .fill(palette.coral)
                                        .frame(width: 3)
                                        .padding(.vertical, 8)
                                        .padding(.leading, 4)
                                        .shadow(color: palette.coral.opacity(0.55), radius: 4)
                                }
                            }
                            .shadow(color: palette.outerHighlight, radius: 6, x: -3, y: -3)
                            .shadow(color: palette.outerShadow, radius: 8, x: 4, y: 5)
                            .matchedGeometryEffect(id: sledID, in: namespace)
                    }
                }
                .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct TactileRockerSwitch: View {
    @Binding var isOn: Bool
    let palette: TactilePalette
    var label: String? = nil

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.80)) {
                isOn.toggle()
            }
        } label: {
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(palette.raisedGradient)
                        .overlay(Circle().stroke(palette.bevelGradient, lineWidth: 0.9))
                        .shadow(color: palette.outerHighlight, radius: 3, x: -1.5, y: -1.5)
                        .shadow(color: palette.outerShadow, radius: 4, x: 2, y: 2.5)
                        .overlay {
                            Circle()
                                .fill(isOn ? palette.coral : palette.inkMuted)
                                .frame(width: 5.5, height: 5.5)
                                .shadow(
                                    color: isOn ? palette.coral.opacity(0.65) : .clear,
                                    radius: isOn ? 3.5 : 0
                                )
                        }
                        .frame(width: 20, height: 20)
                        .offset(x: isOn ? 11 : -11)
                        .animation(.spring(response: 0.30, dampingFraction: 0.80), value: isOn)
                }
                .frame(width: 48, height: 26)
                .tactileWellPill(palette)

                if let label {
                    Text(label)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(palette.ink)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(isOn ? "On" : "Off")
    }
}

struct TactileStepperPill: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    var step: Int = 1
    var suffix: String = ""
    let palette: TactilePalette

    private var canDecrement: Bool { value > range.lowerBound }
    private var canIncrement: Bool { value < range.upperBound }

    var body: some View {
        HStack(spacing: 8) {
            stepButton(systemImage: "minus", enabled: canDecrement) {
                value = max(range.lowerBound, value - step)
            }

            Text("\(value)\(suffix)")
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced).monospacedDigit())
                .foregroundStyle(palette.ink)
                .frame(minWidth: 36)
                .multilineTextAlignment(.center)

            stepButton(systemImage: "plus", enabled: canIncrement) {
                value = min(range.upperBound, value + step)
            }
        }
        .padding(3.5)
        .tactileWellPill(palette)
    }

    private func stepButton(systemImage: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(enabled ? palette.ink : palette.inkMuted)
                .frame(width: 22, height: 22)
                .background(
                    Circle()
                        .fill(palette.raisedGradient)
                        .overlay(Circle().stroke(palette.bevelGradient, lineWidth: 0.8))
                        .shadow(color: palette.outerHighlight, radius: 3, x: -1.5, y: -1.5)
                        .shadow(color: palette.outerShadow, radius: 4, x: 2, y: 2.5)
                )
                .contentShape(Circle())
                .opacity(enabled ? 1.0 : 0.48)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

struct TactileRecessedField: View {
    let placeholder: String
    @Binding var text: String
    let palette: TactilePalette
    var width: CGFloat? = nil
    var trailingTag: String? = nil
    var onSubmitAction: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 8) {
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                .foregroundStyle(palette.ink)
                .onSubmit {
                    onSubmitAction?()
                }

            if let trailingTag {
                TactileMicroTag(text: trailingTag, palette: palette)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .frame(width: width)
        .tactileWellPill(palette)
    }
}

struct TactileProgressGroove: View {
    let fraction: Double
    let palette: TactilePalette
    var cliffFraction: Double? = nil
    var useCoralFill: Bool = false

    var body: some View {
        let clamped = min(max(fraction, 0), 1)
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(
                        palette.well
                            .shadow(.inner(color: palette.innerShadowDark, radius: 2.5, x: 1.5, y: 1.5))
                            .shadow(.inner(color: palette.innerShadowLight, radius: 2.5, x: -1.5, y: -1.5))
                    )

                Capsule(style: .continuous)
                    .fill(useCoralFill ? AnyShapeStyle(palette.coral) : AnyShapeStyle(palette.obsidianGradient))
                    .frame(width: max(clamped > 0 ? 6 : 0, geo.size.width * clamped))

                if let cliff = cliffFraction {
                    Rectangle()
                        .fill(palette.coral)
                        .frame(width: 2)
                        .offset(x: geo.size.width * min(max(cliff, 0.05), 0.98) - 1)
                }
            }
        }
        .frame(height: 8)
    }
}

// MARK: - Signature Circular Tactile Bezel Arc Dial Gauge (Screenshot 2)

struct TactileArcDial: View {
    let progress: Double // 0...1
    let cliffFraction: Double? // e.g. 0.85
    let readout: String
    let subtitle: String
    let palette: TactilePalette
    let onTap: () -> Void

    var body: some View {
        let clamped = min(max(progress, 0.01), 1.0)
        Button(action: onTap) {
            ZStack {
                // Raised outer machined bezel
                Circle()
                    .fill(palette.raisedGradient)
                    .overlay(Circle().stroke(palette.bevelGradient, lineWidth: 1.2))
                    .shadow(color: palette.outerHighlight, radius: 10, x: -6, y: -6)
                    .shadow(color: palette.outerShadow, radius: 14, x: 8, y: 9)

                // Deeply recessed inner dial face
                Circle()
                    .fill(
                        palette.well
                            .shadow(.inner(color: palette.innerShadowDark, radius: 6, x: 3.5, y: 3.5))
                            .shadow(.inner(color: palette.innerShadowLight, radius: 6, x: -3.5, y: -3.5))
                    )
                    .padding(14)

                // Radial ticks + arc + glowing coral tip dot
                Canvas { ctx, size in
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    let dialRadius = (min(size.width, size.height) / 2) - 22

                    // 12 radial tick marks (4 cardinal major ticks)
                    for i in 0..<12 {
                        let angle = Double(i) * (.pi / 6.0) - (.pi / 2.0)
                        let isMajor = i % 3 == 0
                        let outerR = dialRadius - 5
                        let innerR = outerR - (isMajor ? 7 : 4)
                        var tick = Path()
                        tick.move(to: CGPoint(x: center.x + cos(angle) * innerR, y: center.y + sin(angle) * innerR))
                        tick.addLine(to: CGPoint(x: center.x + cos(angle) * outerR, y: center.y + sin(angle) * outerR))
                        ctx.stroke(
                            tick,
                            with: .color(palette.inkSecondary.opacity(isMajor ? 0.42 : 0.20)),
                            style: StrokeStyle(lineWidth: isMajor ? 1.6 : 1.1, lineCap: .round)
                        )
                    }

                    // Faint circular track
                    let trackRect = CGRect(x: center.x - dialRadius, y: center.y - dialRadius, width: dialRadius * 2, height: dialRadius * 2)
                    ctx.stroke(Path(ellipseIn: trackRect), with: .color(palette.inkSecondary.opacity(0.10)), lineWidth: 4.5)

                    // Optional eviction cliff tick mark on the perimeter
                    if let cliff = cliffFraction {
                        let cliffAngle = cliff * 2.0 * .pi - (.pi / 2.0)
                        var cTick = Path()
                        cTick.move(to: CGPoint(x: center.x + cos(cliffAngle) * (dialRadius - 6), y: center.y + sin(cliffAngle) * (dialRadius - 6)))
                        cTick.addLine(to: CGPoint(x: center.x + cos(cliffAngle) * (dialRadius + 4), y: center.y + sin(cliffAngle) * (dialRadius + 4)))
                        ctx.stroke(cTick, with: .color(palette.amber.opacity(0.85)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    }

                    // Signal coral progress arc from 12 o'clock clockwise
                    let startAngle = Angle.degrees(-90)
                    let endAngle = Angle.degrees(-90 + clamped * 360.0)
                    var arc = Path()
                    arc.addArc(center: center, radius: dialRadius, startAngle: startAngle, endAngle: endAngle, clockwise: false)
                    ctx.stroke(
                        arc,
                        with: .color(palette.coral),
                        style: StrokeStyle(lineWidth: 4.5, lineCap: .round)
                    )

                    // Glowing circular end tip dot
                    let tipRad = (clamped * 2.0 * .pi) - (.pi / 2.0)
                    let tip = CGPoint(x: center.x + cos(tipRad) * dialRadius, y: center.y + sin(tipRad) * dialRadius)
                    let glowRect = CGRect(x: tip.x - 6, y: tip.y - 6, width: 12, height: 12)
                    ctx.fill(Path(ellipseIn: glowRect), with: .color(palette.coral.opacity(0.28)))
                    let dotRect = CGRect(x: tip.x - 3.8, y: tip.y - 3.8, width: 7.6, height: 7.6)
                    ctx.fill(Path(ellipseIn: dotRect), with: .color(palette.coralBright))
                }

                // Center tabular readout
                VStack(spacing: 3) {
                    Text(readout)
                        .font(.system(size: 27, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(palette.ink)
                    Text(subtitle.uppercased())
                        .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(palette.inkSecondary)
                }
            }
            .frame(width: 176, height: 176)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help("Click to toggle between KV Pool Occupancy and Unified Memory")
    }
}

// MARK: - Click-to-Copy Model Name

struct TactileCopyableModelName: View {
    let displayText: String
    let copyValue: String
    let palette: TactilePalette
    var font: Font = .caption.weight(.semibold)
    var truncationMode: Text.TruncationMode = .middle
    let onCopy: (String) -> Void

    @State private var isHovered = false
    @State private var justCopied = false
    @State private var resetTask: Task<Void, Never>?

    var body: some View {
        Button {
            guard !copyValue.isEmpty else { return }
            onCopy(copyValue)
            resetTask?.cancel()
            withAnimation(.easeOut(duration: 0.15)) {
                justCopied = true
            }
            resetTask = Task {
                try? await Task.sleep(for: .seconds(1.5))
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    withAnimation(.easeOut(duration: 0.2)) {
                        justCopied = false
                    }
                }
            }
        } label: {
            HStack(spacing: 5) {
                Text(displayText)
                    .font(font)
                    .foregroundStyle(justCopied ? palette.emerald : (isHovered ? palette.coral : palette.ink))
                    .lineLimit(1)
                    .truncationMode(truncationMode)

                if justCopied {
                    HStack(spacing: 3) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 8.5, weight: .bold))
                        Text("COPIED")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    }
                    .foregroundStyle(palette.emerald)
                    .transition(.opacity)
                } else if isHovered {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(palette.inkSecondary)
                        .transition(.opacity)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.12)) {
                isHovered = hovering
            }
        }
        .onDisappear {
            resetTask?.cancel()
        }
        .help(copyValue.isEmpty ? "" : "Click to copy \(copyValue)")
    }
}
