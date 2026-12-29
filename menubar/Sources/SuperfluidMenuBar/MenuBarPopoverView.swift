import AppKit
import SuperfluidMenuBarCore
import SwiftUI

private enum PopoverMode: String, CaseIterable, Identifiable, Hashable {
    case monitor = "Monitor"
    case params = "Params"
    var id: String { rawValue }
}

private enum MetricTileKey: String, CaseIterable, Identifiable {
    case ram = "RAM"
    case rss = "RSS"
    case kv = "KV"
    case warm = "WARM"
    case ttft = "TTFT"
    case press = "PRESS"
    var id: String { rawValue }
}

struct PopoverAnchorView: NSViewRepresentable {
    let controller: ServiceController
    let slot: MenuPopoverSlot

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        controller.setAnchor(view, for: slot)
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        controller.setAnchor(nsView, for: slot)
    }
}

struct MenuBarPopoverView: View {
    @ObservedObject var controller: ServiceController
    @Environment(\.colorScheme) private var systemColorScheme
    @State private var mode: PopoverMode = .monitor
    @State private var selectedTile: MetricTileKey = .kv

    private var palette: TactilePalette {
        TactilePalette.resolve(mode: controller.appearanceMode, systemScheme: systemColorScheme)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            topControlRow
            heroMetricHeader

            if mode == .monitor {
                recessedMetricStripTray
                telemetryWellsSection
            } else {
                inlineParametersSection
            }

            if let prompt = controller.pendingRuntimeInstallPrompt {
                HStack(spacing: 8) {
                    Circle().fill(palette.coral).frame(width: 6, height: 6)
                    Text("Install `\(prompt.runtimeID)` runtime?")
                        .font(.caption.weight(.semibold))
                    Spacer()
                    if controller.installingRuntimeID != nil {
                        ProgressView().controlSize(.mini)
                    } else {
                        Button("Install & Serve") {
                            controller.installRuntime(prompt.runtimeID, thenServeModel: prompt.modelSpecifier)
                        }
                        .buttonStyle(.plain)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(palette.coral)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .tactileWell(palette, cornerRadius: 12)
            } else if let err = controller.actionError {
                HStack(spacing: 6) {
                    Text(err)
                        .font(.caption2)
                        .foregroundStyle(palette.coral)
                        .lineLimit(2)
                    Spacer(minLength: 4)
                    Button("✕") {
                        controller.dismissErrorBanner()
                    }
                    .buttonStyle(.plain)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(palette.inkMuted)
                }
            }

            bottomActionRow
            compactFooterRow
        }
        .padding(18)
        .frame(width: 404)
        .background(palette.canvas)
        .foregroundStyle(palette.ink)
        .preferredColorScheme(controller.appearanceMode.swiftUIColorScheme)
    }

    // MARK: - Top Control Row (Screenshot 1)

    private var topControlRow: some View {
        HStack(spacing: 10) {
            TactileSegmentedControl(
                options: PopoverMode.allCases,
                selection: $mode,
                palette: palette,
                horizontalPadding: 15,
                verticalPadding: 6
            ) { $0.rawValue }

            Spacer()

            TactileCircularKnob(
                systemImage: controller.appearanceMode.iconName,
                palette: palette,
                size: 34,
                iconSize: 13,
                style: .standard,
                helpText: "Theme: \(controller.appearanceMode.displayName) (click to cycle)"
            ) {
                controller.cycleAppearanceMode()
            }

            TactileCircularKnob(
                systemImage: "slider.horizontal.3",
                palette: palette,
                size: 34,
                iconSize: 13,
                style: .standard,
                helpText: "Open Superfluid Studio"
            ) {
                controller.openStudio(tab: .overview)
            }
        }
    }

    // MARK: - Oversized Tabular Hero + Model Switcher (Screenshot 1)

    private var heroMetricHeader: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(heroReadoutValue)
                        .font(.system(size: 46, weight: .light, design: .rounded).monospacedDigit())
                        .tracking(-1.8)
                        .foregroundStyle(palette.ink)
                        .lineLimit(1)
                    if !heroReadoutUnit.isEmpty {
                        Text(heroReadoutUnit)
                            .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(palette.inkSecondary)
                    }
                }
                Text(heroReadoutCaption)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(palette.inkMuted)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 5) {
                HStack(spacing: 6) {
                    TactileCopyableModelName(
                        displayText: shortModelTitle,
                        copyValue: controller.activeModelCopyName,
                        palette: palette,
                        font: .system(size: 14, weight: .semibold)
                    ) { copied in
                        controller.copyModelName(copied)
                    }

                    Button {
                        controller.toggleOverlay(.modelPicker)
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(palette.coral)
                            .frame(width: 22, height: 22)
                            .tactileRaised(palette, cornerRadius: 11)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help("Switch model")
                }
                .background(PopoverAnchorView(controller: controller, slot: .modelPicker))

                Text(controller.activeRuntimeSummary)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(palette.inkSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)

                TactileMicroTag(
                    text: statusBadgeText,
                    palette: palette,
                    isObsidian: false,
                    dotColor: statusDotColor
                )
            }
        }
        .padding(.horizontal, 2)
    }

    // MARK: - Recessed 6-Tile Metric Strip Tray (Screenshot 1)

    private var recessedMetricStripTray: some View {
        let slot = controller.primarySlot
        let tiles: [(key: MetricTileKey, value: String, hasDot: Bool, highlightCoral: Bool)] = [
            (.ram, String(format: "%.0f%%", controller.systemMemory.usedPercent), controller.systemMemory.usedPercent >= 80, false),
            (.rss, String(format: "%.0fG", controller.workerRSSGB), controller.workerRSSGB > 0, false),
            (.kv, String(format: "%.0f%%", slot?.kvOccupancyPercent ?? 0), (slot?.kvOccupancyPercent ?? 0) > 0, (slot?.kvOccupancyPercent ?? 0) >= Double(controller.activeConfig.pressureHigh) * 0.85),
            (.warm, String(format: "%.0f%%", controller.metrics.warmPrefixHitPercent), controller.metrics.warmPrefixTokensTotal > 0, false),
            (.ttft, compactTTFT(slot?.ttftLastMs ?? 0), (slot?.ttftLastMs ?? 0) > 0, false),
            (.press, "\(Int(controller.metrics.osPressureEventsTotal))", controller.metrics.osPressureEventsTotal > 0, controller.systemMemory.pressureLevel != .normal)
        ]

        return HStack(spacing: 3) {
            ForEach(tiles, id: \.key) { tile in
                let isSelected = selectedTile == tile.key
                Button {
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.86)) {
                        selectedTile = tile.key
                    }
                } label: {
                    VStack(spacing: 4) {
                        Text(tile.key.rawValue)
                            .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(tile.highlightCoral || isSelected ? palette.coral : palette.inkMuted)
                        Text(tile.value)
                            .font(.system(size: 13, weight: isSelected ? .bold : .medium, design: .rounded).monospacedDigit())
                            .foregroundStyle(isSelected ? palette.coral : palette.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Circle()
                            .fill(tile.hasDot ? palette.coral : Color.clear)
                            .frame(width: 3.5, height: 3.5)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(palette.raisedGradient)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(palette.bevelGradient, lineWidth: 0.8)
                                )
                                .shadow(color: palette.outerHighlight, radius: 4, x: -2, y: -2)
                                .shadow(color: palette.outerShadow, radius: 5, x: 2.5, y: 3)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(7)
        .tactileWell(palette, cornerRadius: 18)
    }

    // MARK: - Telemetry Wells (Sparkline + KV Cliff + 12h Token Pulse)

    private var telemetryWellsSection: some View {
        let slot = controller.primarySlot
        let kvFrac = slot?.kvOccupancyFraction ?? 0
        let cliffFrac = Double(min(max(controller.activeConfig.pressureHigh, 10), 99)) / 100.0

        return VStack(spacing: 10) {
            // Sparkline + KV Eviction Cliff Tray
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text(selectedDetailTitle)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(palette.inkSecondary)
                    Spacer()
                    Text(selectedDetailSummary)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(palette.ink)
                }

                MemorySparklineCanvas(samples: controller.liveSamples, palette: palette)
                    .frame(height: 34)

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("KV POOL vs \(controller.activeConfig.pressureHigh)% CLIFF")
                            .font(.system(size: 9, weight: .semibold, design: .monospaced))
                            .foregroundStyle(palette.inkMuted)
                        Spacer()
                        if let used = slot?.kvPoolUsed, let total = slot?.kvPoolTotal, total > 0 {
                            Text("\(Formatters.integerWithCommas(used)) / \(Formatters.integerWithCommas(total))")
                                .font(.system(size: 9.5, design: .monospaced))
                                .foregroundStyle(palette.inkSecondary)
                        } else {
                            Text("Idle")
                                .font(.system(size: 9.5, design: .monospaced))
                                .foregroundStyle(palette.inkMuted)
                        }
                    }
                    TactileProgressGroove(
                        fraction: kvFrac,
                        palette: palette,
                        cliffFraction: cliffFrac,
                        useCoralFill: kvFrac >= cliffFrac * 0.88
                    )
                }
            }
            .padding(11)
            .tactileWell(palette, cornerRadius: 16)

            // 12-Hour Token Pulse Tray
            VStack(alignment: .leading, spacing: 4) {
                TokenPulseView(snapshot: controller.pulseSnapshot, palette: palette)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .tactileWell(palette, cornerRadius: 16)
        }
    }

    // MARK: - Inline Parameters Section (`Params` Tab)

    private var inlineParametersSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Presets
            HStack(spacing: 7) {
                ForEach(ServerPreset.allCases) { preset in
                    Button {
                        controller.applyPreset(preset)
                    } label: {
                        VStack(spacing: 2) {
                            Text(preset.title)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(palette.ink)
                            Text(preset.subtitle)
                                .font(.system(size: 8.5))
                                .foregroundStyle(palette.inkSecondary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .tactileRaised(palette, cornerRadius: 12)
                    }
                    .buttonStyle(.plain)
                }
            }

            VStack(spacing: 8) {
                paramRow("Lanes (--max-batch)") {
                    Stepper("\(controller.draftConfig.maxBatch)", value: $controller.draftConfig.maxBatch, in: 1...32)
                        .font(.caption.monospacedDigit())
                        .onChange(of: controller.draftConfig.maxBatch) { _, _ in controller.saveSettings() }
                }

                paramRow("Context (--max-context)") {
                    TextField("auto", text: $controller.draftConfig.maxContext)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 92)
                        .font(.caption.monospacedDigit())
                        .onChange(of: controller.draftConfig.maxContext) { _, _ in controller.saveSettings() }
                }

                paramRow("Speculation") {
                    Picker("Spec", selection: $controller.draftConfig.speculate) {
                        ForEach(SpeculateOption.allCases) { opt in
                            Text(opt.displayName).tag(opt)
                        }
                    }
                    .labelsHidden()
                    .controlSize(.small)
                    .frame(width: 122)
                    .onChange(of: controller.draftConfig.speculate) { _, _ in controller.saveSettings() }
                }

                paramRow("KV Cache Bits") {
                    HStack(spacing: 6) {
                        Picker("KV", selection: $controller.draftConfig.kvBits) {
                            ForEach(KVBitsOption.allCases) { opt in
                                Text(opt.displayName).tag(opt)
                            }
                        }
                        .labelsHidden()
                        .controlSize(.small)
                        .frame(width: 96)
                        .onChange(of: controller.draftConfig.kvBits) { _, _ in controller.saveSettings() }

                        if let eff = controller.props?.effectiveKVPool {
                            TactileMicroTag(text: "eff \(eff)", palette: palette)
                        }
                    }
                }

                paramRow("Port & Parking") {
                    HStack(spacing: 10) {
                        TextField("8453", value: $controller.draftConfig.port, format: .number.grouping(.never))
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 62)
                            .font(.caption.monospacedDigit())
                            .onChange(of: controller.draftConfig.port) { _, _ in controller.saveSettings() }

                        Toggle("Park", isOn: $controller.draftConfig.park)
                            .toggleStyle(.checkbox)
                            .font(.caption)
                            .onChange(of: controller.draftConfig.park) { _, _ in controller.saveSettings() }
                    }
                }
            }
            .padding(11)
            .tactileWell(palette, cornerRadius: 16)
        }
    }

    private func paramRow<Control: View>(_ label: String, @ViewBuilder control: () -> Control) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(palette.inkSecondary)
            Spacer()
            control()
        }
    }

    // MARK: - Bottom Recessed Capsule + Raised Circular Action Knobs (Screenshot 1)

    private var bottomActionRow: some View {
        HStack(spacing: 10) {
            bottomRecessedCapsule

            if case .pulling = controller.state {
                TactileCircularKnob(
                    systemImage: "xmark",
                    palette: palette,
                    size: 40,
                    iconSize: 14,
                    style: .coral,
                    helpText: "Cancel Pull"
                ) {
                    controller.cancelPull()
                }
            } else {
                TactileCircularKnob(
                    systemImage: controller.state.isRunning ? "stop.fill" : "play.fill",
                    palette: palette,
                    size: 40,
                    iconSize: 13,
                    style: .obsidian,
                    helpText: controller.state.isRunning ? "Stop Server (Drain)" : "Start Server"
                ) {
                    if controller.state.isRunning {
                        controller.stopServer(drain: true)
                    } else {
                        controller.startServer()
                    }
                }

                TactileCircularKnob(
                    systemImage: "arrow.clockwise",
                    palette: palette,
                    size: 40,
                    iconSize: 14,
                    style: controller.hasPendingChanges ? .coral : .standard,
                    helpText: "Restart Server"
                ) {
                    controller.restartServer()
                }
            }
        }
    }

    @ViewBuilder
    private var bottomRecessedCapsule: some View {
        switch controller.state {
        case .pulling(let progress):
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("Pulling model…")
                        .font(.system(size: 11, weight: .semibold))
                    Spacer()
                    Text(progress.summaryText)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(palette.coral)
                        .lineLimit(1)
                }
                TactileProgressGroove(
                    fraction: (progress.percent ?? 0) / 100.0,
                    palette: palette,
                    useCoralFill: true
                )
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 42)
            .tactileWell(palette, cornerRadius: 15)

        case .draining:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Draining active requests…")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(palette.amber)
                Spacer()
                Button("Force") {
                    controller.stopServer(drain: false)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(palette.coral)
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 42)
            .tactileWell(palette, cornerRadius: 15)

        default:
            if controller.hasPendingChanges {
                HStack(spacing: 8) {
                    Circle().fill(palette.amber).frame(width: 6, height: 6)
                    Text("Pending changes — Restart to apply")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.amber)
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: 42)
                .tactileWell(palette, cornerRadius: 15)
            } else {
                Button {
                    controller.copyOpenAIBaseURL()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: controller.copiedEndpointFeedback ? "checkmark.circle.fill" : "link")
                            .font(.system(size: 11.5))
                            .foregroundStyle(controller.copiedEndpointFeedback ? palette.emerald : palette.inkMuted)
                        Text(controller.copiedEndpointFeedback ? "Copied \(controller.activeConfig.openAIBaseURLString)" : "\(controller.activeConfig.httpAddress)/v1")
                            .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(controller.copiedEndpointFeedback ? palette.emerald : palette.inkSecondary)
                            .lineLimit(1)
                        Spacer()
                        Text("COPY")
                            .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(palette.inkMuted)
                    }
                    .padding(.horizontal, 14)
                    .frame(maxWidth: .infinity, minHeight: 42)
                    .tactileWell(palette, cornerRadius: 15)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Click to copy OpenAI-compatible base URL")
            }
        }
    }

    // MARK: - Compact Footer Row

    private var compactFooterRow: some View {
        HStack(spacing: 10) {
            Button("Studio") {
                controller.openStudio(tab: .overview)
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(palette.ink)

            Text("·").foregroundStyle(palette.inkMuted)

            Toggle("Login", isOn: Binding(
                get: { controller.launchAtLogin },
                set: { _ in controller.toggleLoginItem() }
            ))
            .toggleStyle(.checkbox)
            .font(.system(size: 11))
            .foregroundStyle(palette.inkSecondary)

            Spacer()

            Button {
                controller.toggleOverlay(.logs)
            } label: {
                HStack(spacing: 3) {
                    Text("Logs")
                    Image(systemName: "chevron.down")
                        .font(.system(size: 7.5, weight: .bold))
                        .foregroundStyle(palette.coral)
                }
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(palette.inkSecondary)
                .background(PopoverAnchorView(controller: controller, slot: .logs))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Text("·").foregroundStyle(palette.inkMuted)

            Button("Quit") {
                controller.quitMenuBarOnly()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(palette.inkSecondary)
            .help("Quit menu bar UI (keeps superfluid serve running)")

            if controller.state.isRunning {
                Button("Stop & Quit") {
                    controller.stopServerAndQuit()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(palette.coral)
            }
        }
        .padding(.horizontal, 2)
        .padding(.top, 2)
    }

    // MARK: - Formatting & Derived Labels

    private var heroReadoutValue: String {
        switch controller.state {
        case .pulling(let p):
            return p.percent.map { String(format: "%.0f%%", $0) } ?? "PULL"
        case .starting:
            return "LOAD"
        case .draining:
            return "DRAIN"
        case .stopped, .failed:
            return "IDLE"
        case .running:
            if let tok = controller.primarySlot?.decodeTokS, tok > 0 {
                return String(format: "%.1f", tok)
            }
            if let kv = controller.primarySlot?.kvOccupancyPercent, kv > 0 {
                return String(format: "%.0f%%", kv)
            }
            return "0.0"
        }
    }

    private var heroReadoutUnit: String {
        if case .running = controller.state {
            if let tok = controller.primarySlot?.decodeTokS, tok > 0 {
                return "tok/s"
            }
            if let kv = controller.primarySlot?.kvOccupancyPercent, kv > 0 {
                return "KV"
            }
            return "tok/s"
        }
        return ""
    }

    private var heroReadoutCaption: String {
        switch controller.state {
        case .running(let adopted, let pid):
            if let pid {
                return adopted ? "DECODE RATE · ADOPTED PID \(pid)" : "DECODE RATE · PID \(pid)"
            }
            return "SERVER RUNNING"
        case .pulling:
            return "DOWNLOADING WEIGHTS"
        case .starting:
            return "LOADING INTO METAL"
        case .draining:
            return "DRAINING REQUESTS"
        case .failed:
            return "LAUNCH FAILED"
        case .stopped:
            return "SERVER STOPPED"
        }
    }

    private var shortModelTitle: String {
        let name = controller.activeModelCopyName.isEmpty
            ? controller.activeModelDisplayName
            : controller.activeModelCopyName
        if let slash = name.lastIndex(of: "/") {
            return String(name[name.index(after: slash)...])
        }
        return name
    }

    private var statusBadgeText: String {
        switch controller.state {
        case .running: "RUNNING"
        case .pulling(let p): p.percent.map { String(format: "PULLING %.0f%%", $0) } ?? "PULLING"
        case .starting: "STARTING"
        case .draining: "DRAINING"
        case .failed: "FAILED"
        case .stopped: "STOPPED"
        }
    }

    private var statusDotColor: Color {
        switch controller.state {
        case .running: palette.emerald
        case .starting, .pulling, .draining: palette.amber
        case .failed: palette.coral
        case .stopped: palette.inkMuted
        }
    }

    private var selectedDetailTitle: String {
        switch selectedTile {
        case .ram: "UNIFIED MEMORY"
        case .rss: "WORKER RSS vs METAL BUDGET"
        case .kv: "KV OCCUPANCY & CACHE POSITION"
        case .warm: "PREFIX CACHE HIT RATIO"
        case .ttft: "PREFILL & LAST TTFT"
        case .press: "OS MEMORY PRESSURE"
        }
    }

    private var selectedDetailSummary: String {
        let slot = controller.primarySlot
        switch selectedTile {
        case .ram:
            return String(format: "%.1f / %.0f GB", controller.systemMemory.usedGB, controller.systemMemory.totalGB)
        case .rss:
            return String(format: "%.1f / %.1f GB", controller.workerRSSGB, controller.metalMemoryBudgetGB)
        case .kv:
            let pos = slot?.cachePosition ?? 0
            let maxCtx = controller.props?.maxContext ?? 0
            return maxCtx > 0
                ? "\(Formatters.compactTokens(Double(pos))) / \(Formatters.compactTokens(Double(maxCtx))) ctx"
                : String(format: "%.1f%% used", slot?.kvOccupancyPercent ?? 0)
        case .warm:
            return String(format: "%.1f%% (%@ warm)", controller.metrics.warmPrefixHitPercent, Formatters.compactTokens(controller.metrics.warmPrefixTokensTotal))
        case .ttft:
            return String(format: "Pre %.0f/s · %@", slot?.prefillTokS ?? 0, compactTTFT(slot?.ttftLastMs ?? 0))
        case .press:
            return "\(controller.systemMemory.pressureLevel.label) · \(Int(controller.metrics.osPressureEventsTotal)) events"
        }
    }

    private func compactTTFT(_ ms: Double) -> String {
        if ms <= 0 { return "—" }
        if ms >= 1000 { return String(format: "%.1fs", ms / 1000.0) }
        return String(format: "%.0fms", ms)
    }
}

// MARK: - Compact Memory Sparkline Canvas

struct MemorySparklineCanvas: View {
    let samples: [TelemetrySample]
    let palette: TactilePalette

    var body: some View {
        Canvas { context, size in
            guard size.width > 4, size.height > 4 else { return }

            let warnY = size.height * 0.2
            var grid = Path()
            grid.move(to: CGPoint(x: 0, y: warnY))
            grid.addLine(to: CGPoint(x: size.width, y: warnY))
            context.stroke(grid, with: .color(palette.coral.opacity(0.28)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))

            guard samples.count >= 2 else {
                let pct = samples.first?.systemUsedPercent ?? 0
                let y = size.height * (1.0 - CGFloat(min(max(pct, 0), 100)) / 100.0)
                var line = Path()
                line.move(to: CGPoint(x: 0, y: y))
                line.addLine(to: CGPoint(x: size.width, y: y))
                context.stroke(line, with: .color(palette.ink), lineWidth: 1.5)
                return
            }

            let stepX = size.width / CGFloat(samples.count - 1)
            let totalGB = max(samples.last?.systemTotalGB ?? 64.0, 1.0)

            var sysLine = Path()
            var sysArea = Path()
            for (idx, s) in samples.enumerated() {
                let x = CGFloat(idx) * stepX
                let y = size.height * (1.0 - CGFloat(min(max(s.systemUsedPercent, 0), 100)) / 100.0)
                if idx == 0 {
                    sysLine.move(to: CGPoint(x: x, y: y))
                    sysArea.move(to: CGPoint(x: x, y: size.height))
                    sysArea.addLine(to: CGPoint(x: x, y: y))
                } else {
                    sysLine.addLine(to: CGPoint(x: x, y: y))
                    sysArea.addLine(to: CGPoint(x: x, y: y))
                }
            }
            sysArea.addLine(to: CGPoint(x: size.width, y: size.height))
            sysArea.closeSubpath()

            context.fill(sysArea, with: .color(palette.ink.opacity(palette.isDark ? 0.14 : 0.08)))
            context.stroke(sysLine, with: .color(palette.ink.opacity(0.85)), lineWidth: 1.5)

            var rssLine = Path()
            for (idx, s) in samples.enumerated() {
                let x = CGFloat(idx) * stepX
                let frac = min(max(s.workerRSSGB / totalGB, 0), 1.0)
                let y = size.height * (1.0 - CGFloat(frac))
                if idx == 0 {
                    rssLine.move(to: CGPoint(x: x, y: y))
                } else {
                    rssLine.addLine(to: CGPoint(x: x, y: y))
                }
            }
            context.stroke(rssLine, with: .color(palette.coral), lineWidth: 1.5)
        }
    }
}

// MARK: - 12-Hour Token Activity Pulse Strip

struct TokenPulseView: View {
    let snapshot: TokenPulseSnapshot?
    let palette: TactilePalette

    private let stripHeight: CGFloat = 28
    private let axisHeight: CGFloat = 13

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Canvas { context, size in
                let baselineY = size.height - axisHeight - 0.5
                var baseline = Path()
                baseline.move(to: CGPoint(x: 0, y: baselineY))
                baseline.addLine(to: CGPoint(x: size.width, y: baselineY))
                context.stroke(baseline, with: .color(palette.divider), lineWidth: 1)

                drawHourAxis(in: context, width: size.width, baselineY: baselineY)

                guard let snapshot else { return }
                let peak = snapshot.buckets.map(\.totalTokens).max() ?? 0
                guard peak > 0 else { return }

                let slotWidth = size.width / CGFloat(snapshot.buckets.count)
                let barWidth = max(1.2, slotWidth - 1)

                for (i, bucket) in snapshot.buckets.enumerated() {
                    let segments: [(Double, Color)] = [
                        (bucket.coldPrefillTokens, palette.chartBlue),
                        (bucket.warmPrefixTokens, palette.emerald),
                        (bucket.decodedTokens, palette.coral)
                    ]
                    var top = baselineY
                    for (value, color) in segments where value > 0 {
                        let height = 1.5 + (baselineY - 4) * CGFloat(value / peak)
                        top -= height
                        let rect = CGRect(x: CGFloat(i) * slotWidth, y: max(0, top), width: barWidth, height: max(1, height))
                        context.fill(Path(rect), with: .color(color))
                    }
                }
            }
            .frame(height: stripHeight + axisHeight)

            HStack {
                Text("12H TOKEN PULSE")
                    .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(palette.inkMuted)
                Spacer()
                if let snapshot {
                    HStack(spacing: 8) {
                        legendItem(palette.emerald, "Warm \(Formatters.compactTokens(snapshot.totalWarmTokens))")
                        legendItem(palette.chartBlue, "Cold \(Formatters.compactTokens(snapshot.totalColdPrefillTokens))")
                        legendItem(palette.coral, "Dec \(Formatters.compactTokens(snapshot.totalDecodedTokens))")
                    }
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundStyle(palette.inkSecondary)
                } else {
                    Text("recording…")
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundStyle(palette.inkMuted)
                }
            }
        }
    }

    private func drawHourAxis(in context: GraphicsContext, width: CGFloat, baselineY: CGFloat) {
        guard let snapshot else { return }
        let calendar = Calendar.current
        let windowStart = snapshot.windowEnd.addingTimeInterval(-snapshot.windowSeconds)
        guard var hour = calendar.nextDate(
            after: windowStart,
            matching: DateComponents(minute: 0, second: 0),
            matchingPolicy: .nextTime
        ) else { return }

        while hour <= snapshot.windowEnd {
            let fraction = hour.timeIntervalSince(windowStart) / snapshot.windowSeconds
            let x = min(max(CGFloat(fraction) * width, 0.5), width - 0.5)
            var tick = Path()
            tick.move(to: CGPoint(x: x, y: baselineY + 1))
            tick.addLine(to: CGPoint(x: x, y: baselineY + 3.5))
            context.stroke(tick, with: .color(palette.divider), lineWidth: 1)

            let value = calendar.component(.hour, from: hour)
            if value % 4 == 0 {
                let label = Text(String(format: "%02d", value))
                    .font(.system(size: 8.5, design: .monospaced))
                    .foregroundColor(palette.inkMuted)
                context.draw(label, at: CGPoint(x: min(max(x, 8), width - 8), y: baselineY + axisHeight / 2))
            }
            guard let next = calendar.date(byAdding: .hour, value: 1, to: hour) else { break }
            hour = next
        }
    }

    private func legendItem(_ color: Color, _ label: String) -> some View {
        HStack(spacing: 3) {
            Circle().fill(color).frame(width: 5, height: 5)
            Text(label)
        }
    }
}

// MARK: - Anchored Popovers (Model Switcher & Logs)

struct ModelPickerPopover: View {
    @ObservedObject var controller: ServiceController
    @Environment(\.colorScheme) private var systemColorScheme

    private var palette: TactilePalette {
        TactilePalette.resolve(mode: controller.appearanceMode, systemScheme: systemColorScheme)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    if !controller.catalogResponse.downloaded.isEmpty {
                        sectionHeader("DOWNLOADED HUB MODELS")
                        ForEach(controller.catalogResponse.downloaded) { model in
                            modelRow(
                                specifier: model.id,
                                title: model.displayName,
                                detail: "\(model.runtime) · \(Formatters.byteSize(model.size))"
                            )
                        }
                    }

                    if !controller.localModels.isEmpty {
                        sectionHeader("LOCAL FOLDER MODELS")
                        ForEach(controller.localModels) { model in
                            modelRow(
                                specifier: model.path,
                                title: model.displayName,
                                detail: "\(model.runtime) · \(Formatters.byteSize(model.sizeBytes))"
                            )
                        }
                    }

                    if controller.catalogResponse.downloaded.isEmpty && controller.localModels.isEmpty {
                        Text("No local or downloaded models found.")
                            .font(.caption)
                            .foregroundStyle(palette.inkSecondary)
                            .padding(.vertical, 8)
                    }
                }
                .padding(10)
            }
            .frame(maxHeight: 280)

            Divider().overlay(palette.divider)

            Button {
                controller.closeOverlay(.modelPicker)
                controller.openStudio(tab: .catalog)
            } label: {
                HStack {
                    Image(systemName: "square.stack.3d.down.right")
                    Text("Browse Hub Catalog & Folders…")
                    Spacer()
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.coral)
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
            }
            .buttonStyle(.plain)
        }
        .frame(width: 332)
        .background(palette.surface)
        .preferredColorScheme(controller.appearanceMode.swiftUIColorScheme)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 9, weight: .semibold, design: .monospaced))
            .foregroundStyle(palette.inkMuted)
            .padding(.top, 4)
    }

    private func modelRow(specifier: String, title: String, detail: String) -> some View {
        let isLive = controller.state.isRunning
            && (controller.activeConfig.model == specifier || controller.props?.activeModelName == title)
        let isSelected = controller.state.isRunning
            ? isLive
            : (controller.draftConfig.model == specifier || controller.draftConfig.model.split(separator: ":").first.map(String.init) == title)
        return HStack(spacing: 8) {
            Button {
                controller.closeOverlay(.modelPicker)
                controller.selectModel(specifier, runtimeOverride: .auto, autoStartOrRestart: true)
            } label: {
                HStack(spacing: 8) {
                    Circle()
                        .fill(isSelected ? AnyShapeStyle(palette.obsidianGradient) : AnyShapeStyle(palette.well))
                        .frame(width: 18, height: 18)
                        .overlay {
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(palette.obsidianFg)
                            }
                        }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(title)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(palette.ink)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text(detail)
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundStyle(palette.inkSecondary)
                    }
                    Spacer(minLength: 4)
                    if isSelected {
                        Circle().fill(palette.coral).frame(width: 5.5, height: 5.5)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                controller.copyModelName(title)
            } label: {
                let isCopied = controller.copiedModelName == title
                Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(isCopied ? palette.emerald : palette.inkMuted)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Copy \(title)")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .tactileRaised(palette, cornerRadius: 12)
    }
}

struct LogsPopover: View {
    @ObservedObject var controller: ServiceController
    @Environment(\.colorScheme) private var systemColorScheme

    private var palette: TactilePalette {
        TactilePalette.resolve(mode: controller.appearanceMode, systemScheme: systemColorScheme)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            actionRow("Serve Log", icon: "doc.text") {
                controller.openInFinder(controller.serveLogURL)
            }
            actionRow("Superfluid Sessions Folder", icon: "folder") {
                controller.openInFinder(controller.superfluidSessionsURL)
            }
            actionRow("BaseRT Models Folder", icon: "externaldrive") {
                controller.openInFinder(controller.baseRTCacheURL)
            }
            actionRow("Design System Showcase", icon: "swatchpalette") {
                controller.openDesignShowcase()
            }
            Divider().overlay(palette.divider).padding(.vertical, 3)
            actionRow("Copy Model Name", icon: "text.badge.checkmark") {
                controller.copyModelName(controller.activeModelCopyName)
            }
            actionRow("Copy OpenAI Base URL (/v1)", icon: "doc.on.doc") {
                controller.copyOpenAIBaseURL()
            }
            actionRow("Copy Launch Command", icon: "terminal") {
                controller.copyCLICommand()
            }
        }
        .padding(12)
        .frame(width: 235, alignment: .leading)
        .background(palette.surface)
        .preferredColorScheme(controller.appearanceMode.swiftUIColorScheme)
    }

    private func actionRow(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button {
            controller.closeOverlay(.logs)
            action()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 11))
                    .foregroundStyle(palette.inkSecondary)
                    .frame(width: 14)
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(palette.ink)
                Spacer()
            }
            .padding(.vertical, 5)
            .padding(.horizontal, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
