import AppKit
import Charts
import SuperfluidMenuBarCore
import SwiftUI

struct StudioWindowView: View {
    @ObservedObject var controller: ServiceController
    @Environment(\.colorScheme) private var systemColorScheme
    @State private var quickPullInput = ""

    private var palette: TactilePalette {
        TactilePalette.resolve(mode: controller.appearanceMode, systemScheme: systemColorScheme)
    }

    var body: some View {
        HStack(spacing: 16) {
            leftIconRail
            VStack(spacing: 14) {
                topStudioHeaderBar
                contentArea
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(16)
        .frame(minWidth: 920, minHeight: 620)
        .background(palette.canvas)
        .foregroundStyle(palette.ink)
        .preferredColorScheme(controller.appearanceMode.swiftUIColorScheme)
    }

    // MARK: - Left Vertical Tactile Icon Rail (Screenshot 2)

    private var leftIconRail: some View {
        VStack(spacing: 12) {
            // Top Obsidian Squircle Badge
            Button {
                controller.selectedStudioTab = .overview
            } label: {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(palette.obsidianFg)
                    .frame(width: 40, height: 40)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(palette.obsidianGradient)
                            .shadow(color: palette.outerShadow, radius: 8, x: 0, y: 4)
                    )
            }
            .buttonStyle(.plain)
            .help("Superfluid Studio Overview")

            Spacer().frame(height: 6)

            ForEach(StudioTab.allCases) { tab in
                let active = controller.selectedStudioTab == tab
                Button {
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) {
                        controller.selectedStudioTab = tab
                    }
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 14.5, weight: active ? .semibold : .regular))
                            .foregroundStyle(active ? palette.ink : palette.inkSecondary)
                            .frame(width: 38, height: 38)
                            .background {
                                if active {
                                    Circle()
                                        .fill(palette.raisedGradient)
                                        .overlay(Circle().stroke(palette.bevelGradient, lineWidth: 1))
                                        .shadow(color: palette.outerHighlight, radius: 4, x: -2, y: -2)
                                        .shadow(color: palette.outerShadow, radius: 6, x: 3, y: 4)
                                }
                            }
                        if tab == .parameters && controller.hasPendingChanges {
                            Circle()
                                .fill(palette.coral)
                                .frame(width: 6.5, height: 6.5)
                                .offset(x: -5, y: 5)
                        }
                    }
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help(tab.rawValue)
            }

            Spacer()

            TactileCircularKnob(
                systemImage: controller.appearanceMode.iconName,
                palette: palette,
                size: 36,
                iconSize: 13,
                style: .standard,
                helpText: "Appearance: \(controller.appearanceMode.displayName)"
            ) {
                controller.cycleAppearanceMode()
            }

            Text("SF")
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .foregroundStyle(palette.ink)
                .frame(width: 36, height: 36)
                .tactileRaised(palette, cornerRadius: 18)
                .help(controller.props?.build?.version.map { "Superfluid v\($0)" } ?? "Superfluid")
        }
        .padding(.vertical, 12)
        .frame(width: 58)
        .tactileCard(palette, cornerRadius: 22)
    }

    // MARK: - Top Studio Header Bar (Screenshot 2)

    private var topStudioHeaderBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 5) {
                Text("Superfluid")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(palette.inkSecondary)
                Text("Studio")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(palette.ink)
            }

            TactileCircularKnob(
                systemImage: controller.copiedEndpointFeedback ? "checkmark" : "link",
                palette: palette,
                size: 32,
                iconSize: 12,
                style: controller.copiedEndpointFeedback ? .coral : .standard,
                helpText: "Copy \(controller.activeConfig.openAIBaseURLString)"
            ) {
                controller.copyOpenAIBaseURL()
            }

            TactileCircularKnob(
                systemImage: "arrow.clockwise",
                palette: palette,
                size: 32,
                iconSize: 12,
                style: .standard,
                helpText: "Refresh Catalog, Runtimes & Local Folders"
            ) {
                controller.refreshCatalog(forceRefresh: false)
                controller.refreshRuntimes()
                controller.scanLocalFolders()
            }

            Spacer(minLength: 8)

            // Recessed Quick-Pull / Filter Well
            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.inkMuted)
                TextField("Pull HF org/model[:tag] or press ↵…", text: $quickPullInput)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(palette.ink)
                    .onSubmit {
                        let trimmed = quickPullInput.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        controller.selectModel(trimmed, runtimeOverride: .auto, autoStartOrRestart: true)
                        quickPullInput = ""
                    }
                if !quickPullInput.isEmpty {
                    Button {
                        let trimmed = quickPullInput.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        controller.selectModel(trimmed, runtimeOverride: .auto, autoStartOrRestart: true)
                        quickPullInput = ""
                    } label: {
                        Image(systemName: "arrow.down.circle.fill")
                            .foregroundStyle(palette.coral)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .frame(width: 240, height: 34)
            .tactileWellPill(palette)

            // Recessed 3-Way Light / Dark / Auto Segmented Control
            TactileSegmentedControl(
                options: AppearanceMode.allCases,
                selection: Binding(
                    get: { controller.appearanceMode },
                    set: { controller.setAppearanceMode($0) }
                ),
                palette: palette,
                horizontalPadding: 10,
                verticalPadding: 5
            ) { $0.displayName }

            // High-Contrast Primary Pill CTA
            TactileObsidianPillButton(
                title: primaryCTATitle,
                systemImage: primaryCTAIcon,
                palette: palette
            ) {
                if controller.hasPendingChanges || controller.state.isRunning {
                    controller.restartServer()
                } else {
                    controller.startServer()
                }
            }
        }
        .padding(.horizontal, 4)
    }

    private var primaryCTATitle: String {
        if controller.hasPendingChanges { return "Restart & Apply" }
        if controller.state.isRunning { return "Restart Server" }
        return "Start Server"
    }

    private var primaryCTAIcon: String {
        controller.state.isRunning ? "arrow.clockwise" : "play.fill"
    }

    // MARK: - Main Content Area

    @ViewBuilder
    private var contentArea: some View {
        switch controller.selectedStudioTab {
        case .overview:
            StudioOverviewBentoTab(controller: controller, palette: palette)
        case .charts:
            MonitorChartsTab(controller: controller, palette: palette)
        case .catalog:
            HubModelsTab(controller: controller, palette: palette)
        case .folders:
            LocalFoldersTab(controller: controller, palette: palette)
        case .parameters:
            ParametersRuntimesTab(controller: controller, palette: palette)
        }
    }
}

// MARK: - Tab 1: Signature 3-Column Bento Overview (Screenshot 2)

private struct StudioOverviewBentoTab: View {
    @ObservedObject var controller: ServiceController
    let palette: TactilePalette

    @State private var dialShowsRAM = false
    @State private var inlineHFModel = ""

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            engineColumn
            modelsAndConfigColumn
            pressureAndControlColumn
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Column 1 — Engine ("Planner" analog)

    private var engineColumn: some View {
        let slot = controller.primarySlot
        let ctxText = controller.props?.maxContext.map { Formatters.compactTokens(Double($0)) } ?? controller.draftConfig.maxContext.uppercased()
        let decodeText = String(format: "%.1f tok/s", slot?.decodeTokS ?? 0)
        let versionTag = controller.props?.build?.version.map { "v\($0)" } ?? "LOCAL"

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Engine")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(palette.inkSecondary)
                Spacer()
                HStack(spacing: 5) {
                    TactileMicroTag(text: (controller.props?.backendName ?? "METAL"), palette: palette)
                    TactileMicroTag(text: "\(controller.activeConfig.maxBatch) LANE", palette: palette)
                    TactileMicroTag(text: versionTag, palette: palette)
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(ctxText)
                    .font(.system(size: 38, weight: .bold, design: .rounded).monospacedDigit())
                    .tracking(-1.4)
                    .foregroundStyle(palette.ink)
                Text(decodeText)
                    .font(.system(size: 19, weight: .regular, design: .rounded).monospacedDigit())
                    .foregroundStyle(palette.inkSecondary)
            }

            // Recessed Endpoint & PID Inbox Card
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(controller.activeConfig.openAIBaseURLString)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(palette.inkSecondary)
                        .lineLimit(1)
                    HStack(spacing: 7) {
                        Text(controller.currentRunningPID.map { "PID \($0)" } ?? "OFFLINE")
                            .font(.system(size: 16, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(palette.ink)
                        TactileMicroTag(
                            text: controller.state.isRunning ? "LIVE" : "IDLE",
                            palette: palette,
                            isObsidian: controller.state.isRunning
                        )
                    }
                }
                Spacer()
                TactileCircularKnob(
                    systemImage: controller.copiedEndpointFeedback ? "checkmark" : "doc.on.doc",
                    palette: palette,
                    size: 36,
                    iconSize: 13,
                    style: controller.copiedEndpointFeedback ? .coral : .standard,
                    helpText: "Copy /v1 Endpoint"
                ) {
                    controller.copyOpenAIBaseURL()
                }
            }
            .padding(12)
            .tactileWell(palette, cornerRadius: 18)

            // Twin Raised Stat Capsules
            HStack(spacing: 10) {
                HStack {
                    Text("Prefill")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.inkSecondary)
                    Spacer()
                    Text(String(format: "%.0f/s", slot?.prefillTokS ?? 0))
                        .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .tactileRaised(palette, cornerRadius: 999)

                HStack {
                    Text("Warm Hit")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.inkSecondary)
                    Spacer()
                    Text(String(format: "%.0f%%", controller.metrics.warmPrefixHitPercent))
                        .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(palette.emerald)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .tactileRaised(palette, cornerRadius: 999)
            }

            // Recessed Live Memory & Token Activity Mini-Panel
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Live Telemetry")
                        .font(.system(size: 12, weight: .semibold))
                    Spacer()
                    Button("Full Charts →") {
                        controller.selectedStudioTab = .charts
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(palette.coral)
                }

                MemorySparklineCanvas(samples: controller.liveSamples, palette: palette)
                    .frame(height: 62)

                TokenPulseView(snapshot: controller.pulseSnapshot, palette: palette)
            }
            .padding(14)
            .frame(maxHeight: .infinity, alignment: .top)
            .tactileWell(palette, cornerRadius: 20)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .tactileCard(palette, cornerRadius: 24)
    }

    // MARK: Column 2 — Models & Config ("Tasks" analog)

    private var modelsAndConfigColumn: some View {
        let storageTag = controller.baseRTCacheURL.path.contains("Extreme SSD") ? "EXTREME SSD" : "LOCAL CACHE"
        let combinedModels = overviewModelEntries()
        let ramFraction = min(max(controller.systemMemory.usedGB / max(controller.systemMemory.totalGB, 1), 0), 1)
        let metalBudgetFrac = min(max(controller.metalMemoryBudgetGB / max(controller.systemMemory.totalGB, 1), 0.1), 0.95)

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Models & Config")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(palette.inkSecondary)
                Spacer()
                TactileMicroTag(text: storageTag, palette: palette)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Active & Installed")
                    .font(.system(size: 22, weight: .bold))
                    .tracking(-0.5)
                Text("\(controller.catalogResponse.downloaded.count) hub · \(controller.localModels.count) local discovered")
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.inkSecondary)
            }

            // Recessed HF Pull Bar + Obsidian Circular `+` Knob
            HStack(spacing: 8) {
                TextField("Pull HuggingFace org/model[:tag]…", text: $inlineHFModel)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .onSubmit { triggerInlinePull() }

                TactileCircularKnob(
                    systemImage: "plus",
                    palette: palette,
                    size: 32,
                    iconSize: 13,
                    style: .obsidian,
                    helpText: "Pull & Serve Model"
                ) {
                    triggerInlinePull()
                }
            }
            .padding(.leading, 14)
            .padding(.trailing, 5)
            .padding(.vertical, 5)
            .tactileWellPill(palette)

            // Tactile Capsule Rows for Models
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 9) {
                    ForEach(combinedModels.prefix(4), id: \.specifier) { item in
                        modelCapsuleRow(item: item)
                    }

                    // Quick Parameter Capsule Strip
                    HStack(spacing: 8) {
                        quickParamPill(label: "LANES", value: "\(controller.draftConfig.maxBatch)")
                        quickParamPill(label: "SPEC", value: controller.draftConfig.speculate.rawValue.uppercased())
                        quickParamPill(label: "KV", value: (controller.props?.effectiveKVPool ?? controller.draftConfig.kvBits.rawValue).uppercased())
                    }
                    .padding(.top, 4)
                }
                .padding(.vertical, 2)
                .padding(.horizontal, 2)
            }
            .frame(maxHeight: .infinity)

            // Bottom Recessed Unified RAM / 47.3 GB Metal Budget Progress Groove
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(String(format: "Unified RAM (Metal %.1f GB pin)", controller.metalMemoryBudgetGB))
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(palette.inkSecondary)
                    Spacer()
                    Text(String(format: "%.1f / %.0f GB", controller.systemMemory.usedGB, controller.systemMemory.totalGB))
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                }
                TactileProgressGroove(
                    fraction: ramFraction,
                    palette: palette,
                    cliffFraction: metalBudgetFrac,
                    useCoralFill: controller.workerRSSGB >= controller.metalMemoryBudgetGB * 0.92
                )
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .tactileCard(palette, cornerRadius: 24)
    }

    private struct OverviewModelItem {
        let specifier: String
        let title: String
        let sizeTag: String
        let runtime: String
        let isActive: Bool
    }

    private func overviewModelEntries() -> [OverviewModelItem] {
        var seen = Set<String>()
        var items: [OverviewModelItem] = []

        for dl in controller.catalogResponse.downloaded {
            let active = controller.draftConfig.model == dl.id || controller.activeModelDisplayName == dl.displayName
            if seen.insert(dl.displayName).inserted {
                items.append(OverviewModelItem(
                    specifier: dl.id,
                    title: dl.displayName,
                    sizeTag: Formatters.byteSize(dl.size),
                    runtime: dl.runtime,
                    isActive: active
                ))
            }
        }
        for local in controller.localModels {
            let active = controller.draftConfig.model == local.path || controller.activeModelDisplayName == local.displayName
            if seen.insert(local.displayName).inserted {
                items.append(OverviewModelItem(
                    specifier: local.path,
                    title: local.displayName,
                    sizeTag: Formatters.byteSize(local.sizeBytes),
                    runtime: local.runtime,
                    isActive: active
                ))
            }
        }
        return items
    }

    private func modelCapsuleRow(item: OverviewModelItem) -> some View {
        Button {
            controller.selectModel(item.specifier, autoStartOrRestart: false)
        } label: {
            HStack(spacing: 9) {
                Circle()
                    .fill(item.isActive ? AnyShapeStyle(palette.obsidianGradient) : AnyShapeStyle(palette.raisedGradient))
                    .overlay(Circle().stroke(palette.bevelGradient, lineWidth: item.isActive ? 0 : 0.8))
                    .frame(width: 24, height: 24)
                    .overlay {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(item.isActive ? palette.obsidianFg : palette.inkMuted.opacity(0.6))
                    }

                TactileMicroTag(text: item.sizeTag, palette: palette)

                Text(item.title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.ink)
                    .lineLimit(1)
                    .truncationMode(.middle)

                Spacer(minLength: 4)

                if item.isActive {
                    Circle()
                        .fill(palette.coral)
                        .frame(width: 6, height: 6)
                        .shadow(color: palette.coral.opacity(0.6), radius: 3)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .tactileRaised(palette, cornerRadius: 999)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func quickParamPill(label: String, value: String) -> some View {
        Button {
            controller.selectedStudioTab = .parameters
        } label: {
            VStack(spacing: 2) {
                Text(label)
                    .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(palette.inkMuted)
                Text(value)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(palette.ink)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .tactileRaised(palette, cornerRadius: 14)
        }
        .buttonStyle(.plain)
    }

    private func triggerInlinePull() {
        let trimmed = inlineHFModel.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        controller.selectModel(trimmed, runtimeOverride: .auto, autoStartOrRestart: true)
        inlineHFModel = ""
    }

    // MARK: Column 3 — Pressure & Control ("Today" analog with Dial & Transport Bar)

    private var pressureAndControlColumn: some View {
        let slot = controller.primarySlot
        let kvFrac = slot?.kvOccupancyFraction ?? 0
        let ramFrac = controller.systemMemory.usedPercent / 100.0
        let dialProgress = dialShowsRAM ? ramFrac : kvFrac
        let dialReadout = dialShowsRAM
            ? String(format: "%.0f%%", controller.systemMemory.usedPercent)
            : String(format: "%.0f%%", slot?.kvOccupancyPercent ?? 0)
        let dialSubtitle = dialShowsRAM
            ? String(format: "RAM · %.1f / %.0f GB", controller.systemMemory.usedGB, controller.systemMemory.totalGB)
            : "KV POOL · \(controller.activeConfig.pressureHigh)% CLIFF"
        let dialCliff: Double? = dialShowsRAM
            ? (controller.metalMemoryBudgetGB / max(controller.systemMemory.totalGB, 1))
            : (Double(controller.activeConfig.pressureHigh) / 100.0)

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Pressure & Control")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(palette.inkSecondary)
                Spacer()
                TactileMicroTag(text: "TELEMETRY", palette: palette)
            }

            // Recessed Event Summary Well
            VStack(spacing: 7) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Memory Pressure: \(controller.systemMemory.pressureLevel.label)")
                            .font(.system(size: 12, weight: .semibold))
                        Text("OS Pressure Events: \(Int(controller.metrics.osPressureEventsTotal)) · Cliff \(controller.activeConfig.pressureHigh)%")
                            .font(.system(size: 10.5))
                            .foregroundStyle(palette.inkSecondary)
                    }
                    Spacer()
                    Circle()
                        .fill(controller.systemMemory.pressureLevel == .normal ? palette.emerald : palette.coral)
                        .frame(width: 7, height: 7)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .tactileRaised(palette, cornerRadius: 13)

                HStack {
                    Text("Worker RSS")
                        .font(.system(size: 11))
                        .foregroundStyle(palette.inkSecondary)
                    Spacer()
                    Text(String(format: "%.2f GB / %.1f GB Metal", controller.workerRSSGB, controller.metalMemoryBudgetGB))
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(palette.ink)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
            }
            .padding(8)
            .tactileWell(palette, cornerRadius: 18)

            // Signature Circular Tactile Bezel Arc Dial Gauge
            HStack {
                Spacer()
                TactileArcDial(
                    progress: dialProgress,
                    cliffFraction: dialCliff,
                    readout: dialReadout,
                    subtitle: dialSubtitle,
                    palette: palette
                ) {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                        dialShowsRAM.toggle()
                    }
                }
                Spacer()
            }

            // Tactile Transport Pill Bar
            HStack {
                TactileCircularKnob(
                    systemImage: "arrow.clockwise",
                    palette: palette,
                    size: 34,
                    iconSize: 13,
                    style: .standard,
                    helpText: "Restart Server"
                ) {
                    controller.restartServer()
                }

                Spacer()

                TactileCircularKnob(
                    systemImage: controller.state.isRunning ? "stop.fill" : "play.fill",
                    palette: palette,
                    size: 44,
                    iconSize: 15,
                    style: .obsidian,
                    helpText: controller.state.isRunning ? "Stop Server (Drain)" : "Start Server"
                ) {
                    if controller.state.isRunning {
                        controller.stopServer(drain: true)
                    } else {
                        controller.startServer()
                    }
                }

                Spacer()

                TactileCircularKnob(
                    systemImage: "folder",
                    palette: palette,
                    size: 34,
                    iconSize: 13,
                    style: .standard,
                    helpText: "Open BaseRT Models Directory"
                ) {
                    controller.openInFinder(controller.baseRTCacheURL)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .tactileRaised(palette, cornerRadius: 999)

            // Recessed Quick Actions Card
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Image(systemName: "checklist")
                        .font(.system(size: 11))
                        .foregroundStyle(palette.inkSecondary)
                    Text("Quick Actions")
                        .font(.system(size: 11.5, weight: .semibold))
                }

                quickActionLink(icon: "swatchpalette", title: "Open Design Showcase (HTML)") {
                    controller.openDesignShowcase()
                }
                quickActionLink(icon: "doc.text", title: "Open superfluid-serve.log") {
                    controller.openInFinder(controller.serveLogURL)
                }
                quickActionLink(icon: "externaldrive", title: "Browse Local Model Folders") {
                    controller.selectedStudioTab = .folders
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .tactileWell(palette, cornerRadius: 18)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .tactileCard(palette, cornerRadius: 24)
    }

    private func quickActionLink(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 11))
                    .foregroundStyle(palette.coral)
                    .frame(width: 14)
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(palette.ink)
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(palette.inkMuted)
            }
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Tab 2: Charts (Full Swift Charts Telemetry)

private struct MonitorChartsTab: View {
    @ObservedObject var controller: ServiceController
    let palette: TactilePalette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Telemetry & Performance Charts")
                            .font(.title3.weight(.bold))
                        Text("Sampled every 2s via Mach VM stats, ps worker RSS, and Superfluid /slots & /metrics")
                            .font(.caption)
                            .foregroundStyle(palette.inkSecondary)
                    }
                    Spacer()
                    TactileSegmentedControl(
                        options: ChartTimeRange.allCases,
                        selection: $controller.selectedChartRange,
                        palette: palette,
                        horizontalPadding: 12,
                        verticalPadding: 5
                    ) { $0.rawValue }
                }

                kpiStrip

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                    memoryChartCard
                    kvOccupancyChartCard
                    throughputChartCard
                    tokenActivityChartCard
                }
            }
            .padding(6)
        }
    }

    private var kpiStrip: some View {
        let slot = controller.primarySlot
        return HStack(spacing: 12) {
            kpiTile(
                title: "UNIFIED MEMORY",
                value: String(format: "%.1f / %.0f GB", controller.systemMemory.usedGB, controller.systemMemory.totalGB),
                subtitle: "Pressure: \(controller.systemMemory.pressureLevel.label) · \(Int(controller.metrics.osPressureEventsTotal)) OS events",
                accent: controller.systemMemory.pressureLevel == .normal ? palette.emerald : palette.coral
            )
            kpiTile(
                title: "WORKER RSS",
                value: String(format: "%.1f GB", controller.workerRSSGB),
                subtitle: String(format: "Metal pin budget: %.1f GB", controller.metalMemoryBudgetGB),
                accent: palette.chartCyan
            )
            kpiTile(
                title: "KV POOL",
                value: String(format: "%.1f%%", slot?.kvOccupancyPercent ?? 0),
                subtitle: "Cliff at \(controller.activeConfig.pressureHigh)% · \(Int(controller.metrics.pressureEvictionsTotal)) evictions",
                accent: (slot?.kvOccupancyPercent ?? 0) >= Double(controller.activeConfig.pressureHigh) ? palette.coral : palette.chartBlue
            )
            kpiTile(
                title: "PREFIX CACHE HIT",
                value: String(format: "%.1f%%", controller.metrics.warmPrefixHitPercent),
                subtitle: "Warm \(Formatters.compactTokens(controller.metrics.warmPrefixTokensTotal)) vs Cold \(Formatters.compactTokens(controller.metrics.prefillTokensTotal))",
                accent: palette.emerald
            )
        }
    }

    private func kpiTile(title: String, value: String, subtitle: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundStyle(palette.inkMuted)
            Text(value)
                .font(.title3.weight(.bold).monospacedDigit())
                .foregroundStyle(accent)
            Text(subtitle)
                .font(.caption2.monospacedDigit())
                .foregroundStyle(palette.inkSecondary)
                .lineLimit(1)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tactileCard(palette, cornerRadius: 18)
    }

    private var memoryChartCard: some View {
        let samples = controller.chartSamples
        let totalGB = max(controller.systemMemory.totalGB, 1)
        let metalBudget = controller.metalMemoryBudgetGB
        let pressureSpikes = pressureEventSamples(from: samples)

        return chartCard(
            title: "Unified Memory & Pressure",
            subtitle: String(format: "System Used GB vs Worker RSS GB · Metal budget %.1f GB", metalBudget)
        ) {
            Chart {
                ForEach(samples) { s in
                    AreaMark(x: .value("Time", s.timestamp), y: .value("System GB", s.systemUsedGB))
                        .foregroundStyle(palette.chartBlue.opacity(0.16))
                    LineMark(x: .value("Time", s.timestamp), y: .value("System GB", s.systemUsedGB), series: .value("Series", "System RAM"))
                        .foregroundStyle(palette.chartBlue)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                    LineMark(x: .value("Time", s.timestamp), y: .value("Worker GB", s.workerRSSGB), series: .value("Series", "Worker RSS"))
                        .foregroundStyle(palette.coral)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                }
                RuleMark(y: .value("Metal Budget", metalBudget))
                    .foregroundStyle(palette.amber.opacity(0.85))
                    .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [4, 4]))
                ForEach(pressureSpikes) { spike in
                    PointMark(x: .value("Time", spike.timestamp), y: .value("System GB", spike.systemUsedGB))
                        .foregroundStyle(palette.coral)
                        .symbolSize(36)
                }
            }
            .chartYScale(domain: 0...totalGB)
            .chartYAxisLabel("GB")
            .frame(height: 180)
        }
    }

    private var kvOccupancyChartCard: some View {
        let samples = controller.chartSamples
        let cliff = Double(controller.activeConfig.pressureHigh)

        return chartCard(
            title: "KV Pool Occupancy vs Eviction Cliff",
            subtitle: "Paged KV utilization (%) against --pressure-high (\(controller.activeConfig.pressureHigh)%)"
        ) {
            Chart {
                ForEach(samples) { s in
                    AreaMark(x: .value("Time", s.timestamp), y: .value("KV %", s.kvOccupancyPercent))
                        .foregroundStyle(palette.chartBlue.opacity(0.16))
                    LineMark(x: .value("Time", s.timestamp), y: .value("KV %", s.kvOccupancyPercent))
                        .foregroundStyle(palette.chartBlue)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                }
                RuleMark(y: .value("Eviction Cliff", cliff))
                    .foregroundStyle(palette.coral)
                    .lineStyle(StrokeStyle(lineWidth: 1.4, dash: [5, 3]))
            }
            .chartYScale(domain: 0...100)
            .chartYAxisLabel("%")
            .frame(height: 180)
        }
    }

    private var throughputChartCard: some View {
        let samples = controller.chartSamples

        return chartCard(
            title: "Throughput & TTFT",
            subtitle: "Prefill tok/s (blue), Decode tok/s (coral), Last TTFT (s×10 amber)"
        ) {
            Chart {
                ForEach(samples) { s in
                    LineMark(x: .value("Time", s.timestamp), y: .value("tok/s", s.prefillTokS), series: .value("Metric", "Prefill"))
                        .foregroundStyle(palette.chartBlue)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                    LineMark(x: .value("Time", s.timestamp), y: .value("tok/s", s.decodeTokS), series: .value("Metric", "Decode"))
                        .foregroundStyle(palette.coral)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                    LineMark(x: .value("Time", s.timestamp), y: .value("TTFT", s.ttftMs / 100.0), series: .value("Metric", "TTFT"))
                        .foregroundStyle(palette.amber)
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                }
            }
            .chartYAxisLabel("tok/s")
            .frame(height: 180)
        }
    }

    private var tokenActivityChartCard: some View {
        let buckets = controller.pulseSnapshot?.buckets ?? []
        let nonZero = buckets.filter { $0.totalTokens > 0 }
        let displayBuckets = nonZero.isEmpty ? Array(buckets.suffix(24)) : buckets

        return chartCard(
            title: "Token Activity & Prefix Cache Reuse",
            subtitle: String(format: "Warm Prefix (green) · Cold Prefill (blue) · Decoded (coral) — %.1f%% hit", controller.metrics.warmPrefixHitPercent)
        ) {
            Chart {
                ForEach(displayBuckets) { b in
                    if b.warmPrefixTokens > 0 {
                        BarMark(x: .value("Bucket", b.start), y: .value("Tokens", b.warmPrefixTokens))
                            .foregroundStyle(by: .value("Kind", "Warm Prefix"))
                    }
                    if b.coldPrefillTokens > 0 {
                        BarMark(x: .value("Bucket", b.start), y: .value("Tokens", b.coldPrefillTokens))
                            .foregroundStyle(by: .value("Kind", "Cold Prefill"))
                    }
                    if b.decodedTokens > 0 {
                        BarMark(x: .value("Bucket", b.start), y: .value("Tokens", b.decodedTokens))
                            .foregroundStyle(by: .value("Kind", "Decoded"))
                    }
                }
            }
            .chartForegroundStyleScale([
                "Warm Prefix": palette.emerald,
                "Cold Prefill": palette.chartBlue,
                "Decoded": palette.coral
            ])
            .chartYAxisLabel("Tokens")
            .frame(height: 180)
        }
    }

    private func pressureEventSamples(from samples: [TelemetrySample]) -> [TelemetrySample] {
        guard samples.count >= 2 else { return [] }
        return (1..<samples.count).compactMap { idx in
            samples[idx].osPressureEventsTotal > samples[idx - 1].osPressureEventsTotal ? samples[idx] : nil
        }
    }

    private func chartCard<Content: View>(title: String, subtitle: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.weight(.bold))
            Text(subtitle).font(.caption2).foregroundStyle(palette.inkSecondary).lineLimit(1)
            content()
                .padding(8)
                .tactileWell(palette, cornerRadius: 14)
        }
        .padding(14)
        .tactileCard(palette, cornerRadius: 20)
    }
}

// MARK: - Tab 3: Hub Models & Downloads

private struct HubModelsTab: View {
    @ObservedObject var controller: ServiceController
    let palette: TactilePalette

    @State private var searchText = ""
    @State private var customModelInput = ""
    @State private var onlyMetalCompatible = true
    @State private var hideSpeculators = true
    @State private var selectedFamily = "All"

    private var families: [String] {
        let all = Set(controller.catalogResponse.catalog.map(\.family))
        return ["All"] + all.sorted()
    }

    private var filteredCatalog: [CatalogEntry] {
        controller.catalogResponse.catalog.filter { entry in
            if onlyMetalCompatible && entry.isCUDAOnly { return false }
            if hideSpeculators && entry.isSpeculator { return false }
            if selectedFamily != "All" && entry.family != selectedFamily { return false }
            if !searchText.isEmpty {
                let q = searchText.lowercased()
                let hay = "\(entry.modelID) \(entry.quant ?? "") \(entry.arch ?? "") \(entry.file ?? "")".lowercased()
                if !hay.contains(q) { return false }
            }
            return true
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Custom Hugging Face Pull Card
            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.down.circle")
                        .foregroundStyle(palette.coral)
                    TextField("org/model[:tag] — e.g. unsloth/Qwen3.8-27B-GGUF:UD-Q4_K_M or mlx-community/gemma-4-12B-4bit", text: $customModelInput)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                    let trimmed = customModelInput.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        TactileMicroTag(text: SuperfluidCLI.inferRuntime(for: trimmed), palette: palette)
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 36)
                .tactileWellPill(palette)

                TactileObsidianPillButton(
                    title: "Pull & Serve",
                    systemImage: "arrow.down.to.line",
                    palette: palette,
                    isDisabled: customModelInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ) {
                    let id = customModelInput.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !id.isEmpty else { return }
                    controller.selectModel(id, runtimeOverride: .auto, autoStartOrRestart: true)
                }
            }
            .padding(14)
            .tactileCard(palette, cornerRadius: 20)

            // Installed Hub Models
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Installed Hub Models (\(controller.catalogResponse.downloaded.count))")
                        .font(.subheadline.weight(.bold))
                    Spacer()
                    if let updated = controller.catalogResponse.catalogUpdated {
                        TactileMicroTag(text: "UPDATED \(updated)", palette: palette)
                    }
                    Button {
                        controller.refreshCatalog(forceRefresh: true)
                    } label: {
                        HStack(spacing: 5) {
                            if controller.isLoadingCatalog {
                                ProgressView().controlSize(.small)
                            } else {
                                Image(systemName: "arrow.clockwise")
                            }
                            Text("Refresh Catalog")
                        }
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .tactileRaised(palette, cornerRadius: 999)
                    }
                    .buttonStyle(.plain)
                    .disabled(controller.isLoadingCatalog)
                }

                ForEach(controller.catalogResponse.downloaded) { model in
                    HStack(spacing: 10) {
                        TactileMicroTag(text: model.runtime, palette: palette, isObsidian: true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(model.id)
                                .font(.caption.weight(.semibold).monospaced())
                            Text("\(Formatters.byteSize(model.size)) · \(model.path)")
                                .font(.caption2)
                                .foregroundStyle(palette.inkSecondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        Spacer()
                        Button("Reveal") {
                            controller.revealInFinder(path: model.path)
                        }
                        .buttonStyle(.plain)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(palette.inkSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .tactileRaised(palette, cornerRadius: 999)

                        TactileObsidianPillButton(title: "Serve", palette: palette) {
                            controller.selectModel(model.id, autoStartOrRestart: true)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .tactileRaised(palette, cornerRadius: 999)
                }
            }
            .padding(14)
            .tactileCard(palette, cornerRadius: 20)

            // Searchable Catalog
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass").foregroundStyle(palette.inkMuted)
                        TextField("Search catalog (Qwen, Gemma, Llama, Q4…)", text: $searchText)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12))
                    }
                    .padding(.horizontal, 12)
                    .frame(width: 260, height: 32)
                    .tactileWellPill(palette)

                    Picker("Family", selection: $selectedFamily) {
                        ForEach(families, id: \.self) { fam in Text(fam).tag(fam) }
                    }
                    .labelsHidden()
                    .frame(width: 118)

                    Toggle("Metal-ready", isOn: $onlyMetalCompatible).toggleStyle(.checkbox).font(.caption)
                    Toggle("Hide drafters", isOn: $hideSpeculators).toggleStyle(.checkbox).font(.caption)

                    Spacer()

                    TactileMicroTag(text: "\(filteredCatalog.count) MODELS", palette: palette)
                }

                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(filteredCatalog) { entry in
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(entry.modelID).font(.caption.weight(.semibold))
                                        if let quant = entry.quant {
                                            TactileMicroTag(text: quant, palette: palette)
                                        }
                                        if entry.isCUDAOnly {
                                            TactileMicroTag(text: "CUDA ONLY", palette: palette, dotColor: palette.coral)
                                        }
                                        if entry.downloaded {
                                            TactileMicroTag(text: "INSTALLED", palette: palette, dotColor: palette.emerald)
                                        }
                                    }
                                    Text("\(entry.inferredRuntime) · \(entry.arch ?? "unknown") · \(entry.file ?? "")")
                                        .font(.caption2)
                                        .foregroundStyle(palette.inkSecondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                fitTag(sizeGB: entry.sizeGigabytes)
                                Text(Formatters.byteSize(entry.size))
                                    .font(.caption.monospacedDigit())
                                    .frame(width: 64, alignment: .trailing)

                                Button(entry.downloaded ? "Serve" : "Pull & Serve") {
                                    controller.selectModel(entry.serveSpecifier, autoStartOrRestart: true)
                                }
                                .buttonStyle(.plain)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(entry.downloaded ? palette.obsidianFg : palette.ink)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background {
                                    if entry.downloaded {
                                        Capsule().fill(palette.obsidianGradient)
                                    } else {
                                        Capsule()
                                            .fill(palette.raisedGradient)
                                            .overlay(Capsule().stroke(palette.bevelGradient, lineWidth: 0.8))
                                    }
                                }
                                .disabled(entry.isCUDAOnly)
                                .opacity(entry.isCUDAOnly ? 0.4 : 1)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .tactileRaised(palette, cornerRadius: 16)
                        }
                    }
                    .padding(8)
                }
                .tactileWell(palette, cornerRadius: 18)
            }
            .padding(14)
            .frame(maxHeight: .infinity)
            .tactileCard(palette, cornerRadius: 20)
        }
    }

    private func fitTag(sizeGB: Double) -> some View {
        let budget = controller.metalMemoryBudgetGB
        let (label, dot): (String, Color) = if sizeGB <= budget * 0.78 {
            ("FITS METAL", palette.emerald)
        } else if sizeGB <= budget {
            ("TIGHT FIT", palette.amber)
        } else {
            ("> \(Int(budget))GB", palette.coral)
        }
        return TactileMicroTag(text: label, palette: palette, dotColor: dot)
    }
}

// MARK: - Tab 4: Local Folders & Files

private struct LocalFoldersTab: View {
    @ObservedObject var controller: ServiceController
    let palette: TactilePalette

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Watched Local Folders")
                            .font(.subheadline.weight(.bold))
                        Text("Scans .base (BaseRT), .gguf (llama.cpp), and MLX directories including HF symlinked snapshots")
                            .font(.caption2)
                            .foregroundStyle(palette.inkSecondary)
                    }
                    Spacer()
                    actionPill("Add Folder…", icon: "folder.badge.plus") { controller.addWatchedFolderViaPanel() }
                    actionPill("Pick File / Dir…", icon: "doc.badge.plus") { controller.pickSingleModelViaPanel() }
                    actionPill("Rescan", icon: "arrow.clockwise") { controller.scanLocalFolders() }
                }

                VStack(spacing: 8) {
                    ForEach(controller.watchedFolders, id: \.self) { folder in
                        HStack(spacing: 10) {
                            Image(systemName: folder.contains("/Volumes/") ? "externaldrive.fill" : "folder.fill")
                                .foregroundStyle(palette.coral)
                            Text(folder)
                                .font(.caption.monospaced())
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer()
                            actionPill("Serve Folder (--model-dir)", icon: "play") {
                                controller.serveModelDirectory(folder)
                            }
                            actionPill("Open", icon: "arrow.up.right") {
                                controller.openInFinder(URL(fileURLWithPath: (folder as NSString).expandingTildeInPath))
                            }
                            TactileCircularKnob(
                                systemImage: "trash",
                                palette: palette,
                                size: 28,
                                iconSize: 11,
                                style: .standard,
                                helpText: "Remove folder"
                            ) {
                                controller.removeWatchedFolder(folder)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .tactileRaised(palette, cornerRadius: 999)
                    }
                }
            }
            .padding(14)
            .tactileCard(palette, cornerRadius: 20)

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Discovered Local Models (\(controller.localModels.count))")
                        .font(.subheadline.weight(.bold))
                    Spacer()
                }

                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(controller.localModels) { model in
                            HStack(spacing: 10) {
                                TactileMicroTag(text: model.runtime, palette: palette, isObsidian: model.runtime == "basert")
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(model.displayName).font(.caption.weight(.semibold))
                                    Text(model.path)
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(palette.inkSecondary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                }
                                Spacer()
                                Text(Formatters.byteSize(model.sizeBytes))
                                    .font(.caption.monospacedDigit())
                                    .frame(width: 68, alignment: .trailing)
                                actionPill("Reveal", icon: "finder") {
                                    controller.revealInFinder(path: model.path)
                                }
                                TactileObsidianPillButton(title: "Serve", palette: palette) {
                                    let rt = RuntimeChoice(rawValue: model.runtime) ?? .auto
                                    controller.selectModel(model.path, runtimeOverride: rt, autoStartOrRestart: true)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .tactileRaised(palette, cornerRadius: 16)
                        }
                    }
                    .padding(8)
                }
                .tactileWell(palette, cornerRadius: 18)
            }
            .padding(14)
            .frame(maxHeight: .infinity)
            .tactileCard(palette, cornerRadius: 20)
        }
    }

    private func actionPill(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 10.5))
                Text(title).font(.caption.weight(.medium))
            }
            .foregroundStyle(palette.ink)
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .tactileRaised(palette, cornerRadius: 999)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Tab 5: Parameters & Runtimes

private struct ParametersRuntimesTab: View {
    @ObservedObject var controller: ServiceController
    let palette: TactilePalette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let prompt = controller.pendingRuntimeInstallPrompt {
                    HStack(spacing: 10) {
                        Circle().fill(palette.coral).frame(width: 8, height: 8)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Runtime `\(prompt.runtimeID)` is not installed yet").font(.caption.weight(.bold))
                            Text("Required to serve \(prompt.modelSpecifier). Install now and launch?")
                                .font(.caption2)
                                .foregroundStyle(palette.inkSecondary)
                        }
                        Spacer()
                        Button("Dismiss") { controller.pendingRuntimeInstallPrompt = nil }
                            .buttonStyle(.plain)
                            .font(.caption)
                            .foregroundStyle(palette.inkSecondary)
                        TactileObsidianPillButton(title: "Install & Serve", palette: palette) {
                            controller.installRuntime(prompt.runtimeID, thenServeModel: prompt.modelSpecifier)
                        }
                    }
                    .padding(12)
                    .tactileRaised(palette, cornerRadius: 16)
                }

                // Parameters Card
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Server Launch Parameters").font(.subheadline.weight(.bold))
                        Spacer()
                        ForEach(ServerPreset.allCases) { preset in
                            Button(preset.title) { controller.applyPreset(preset) }
                                .buttonStyle(.plain)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .tactileRaised(palette, cornerRadius: 999)
                        }
                    }

                    Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 10) {
                        GridRow {
                            Text("Model / Path").font(.caption).foregroundStyle(palette.inkSecondary)
                            TextField("basecompute/Qwen4-35B-A3B:default-q4", text: $controller.draftConfig.model)
                                .textFieldStyle(.roundedBorder)
                                .font(.caption.monospaced())
                                .onChange(of: controller.draftConfig.model) { _, _ in controller.saveSettings() }
                            Text("Runtime").font(.caption).foregroundStyle(palette.inkSecondary)
                            Picker("Runtime", selection: $controller.draftConfig.runtime) {
                                ForEach(RuntimeChoice.allCases) { rt in Text(rt.displayName).tag(rt) }
                            }
                            .labelsHidden()
                            .frame(width: 140)
                            .onChange(of: controller.draftConfig.runtime) { _, _ in controller.saveSettings() }
                        }

                        GridRow {
                            Text("HTTP Host").font(.caption).foregroundStyle(palette.inkSecondary)
                            TextField("127.0.0.1", text: $controller.draftConfig.host)
                                .textFieldStyle(.roundedBorder)
                                .font(.caption.monospaced())
                                .onChange(of: controller.draftConfig.host) { _, _ in controller.saveSettings() }
                            Text("HTTP Port").font(.caption).foregroundStyle(palette.inkSecondary)
                            TextField("8453", value: $controller.draftConfig.port, format: .number.grouping(.never))
                                .textFieldStyle(.roundedBorder)
                                .font(.caption.monospacedDigit())
                                .frame(width: 140)
                                .onChange(of: controller.draftConfig.port) { _, _ in controller.saveSettings() }
                        }

                        GridRow {
                            Text("Lanes (--max-batch)").font(.caption).foregroundStyle(palette.inkSecondary)
                            Stepper("\(controller.draftConfig.maxBatch) lane\(controller.draftConfig.maxBatch == 1 ? "" : "s")",
                                    value: $controller.draftConfig.maxBatch, in: 1...64)
                                .font(.caption.monospacedDigit())
                                .onChange(of: controller.draftConfig.maxBatch) { _, _ in controller.saveSettings() }
                            Text("Context (--max-context)").font(.caption).foregroundStyle(palette.inkSecondary)
                            TextField("auto", text: $controller.draftConfig.maxContext)
                                .textFieldStyle(.roundedBorder)
                                .font(.caption.monospacedDigit())
                                .frame(width: 140)
                                .onChange(of: controller.draftConfig.maxContext) { _, _ in controller.saveSettings() }
                        }

                        GridRow {
                            Text("Speculation (--speculate)").font(.caption).foregroundStyle(palette.inkSecondary)
                            Picker("Speculate", selection: $controller.draftConfig.speculate) {
                                ForEach(SpeculateOption.allCases) { opt in Text(opt.displayName).tag(opt) }
                            }
                            .labelsHidden()
                            .onChange(of: controller.draftConfig.speculate) { _, _ in controller.saveSettings() }

                            Text("KV Bits (--kv-bits)").font(.caption).foregroundStyle(palette.inkSecondary)
                            HStack(spacing: 6) {
                                Picker("KV Bits", selection: $controller.draftConfig.kvBits) {
                                    ForEach(KVBitsOption.allCases) { opt in Text(opt.displayName).tag(opt) }
                                }
                                .labelsHidden()
                                .frame(width: 108)
                                .onChange(of: controller.draftConfig.kvBits) { _, _ in controller.saveSettings() }
                                if let eff = controller.props?.effectiveKVPool {
                                    TactileMicroTag(text: "eff \(eff)", palette: palette)
                                }
                            }
                        }

                        GridRow {
                            Text("Eviction Cliff (--pressure-high)").font(.caption).foregroundStyle(palette.inkSecondary)
                            Stepper("\(controller.draftConfig.pressureHigh)%",
                                    value: $controller.draftConfig.pressureHigh, in: 50...98)
                                .font(.caption.monospacedDigit())
                                .onChange(of: controller.draftConfig.pressureHigh) { _, _ in controller.saveSettings() }

                            Text("Memory & Parking").font(.caption).foregroundStyle(palette.inkSecondary)
                            HStack(spacing: 12) {
                                Toggle("--os-pressure", isOn: $controller.draftConfig.osPressure)
                                    .toggleStyle(.checkbox).font(.caption)
                                    .onChange(of: controller.draftConfig.osPressure) { _, _ in controller.saveSettings() }
                                Toggle("--park", isOn: $controller.draftConfig.park)
                                    .toggleStyle(.checkbox).font(.caption)
                                    .onChange(of: controller.draftConfig.park) { _, _ in controller.saveSettings() }
                                Toggle("--park-lossy", isOn: $controller.draftConfig.parkLossy)
                                    .toggleStyle(.checkbox).font(.caption)
                                    .onChange(of: controller.draftConfig.parkLossy) { _, _ in controller.saveSettings() }
                            }
                        }

                        GridRow {
                            Text("API Key File").font(.caption).foregroundStyle(palette.inkSecondary)
                            TextField("optional path", text: $controller.draftConfig.apiKeyFile)
                                .textFieldStyle(.roundedBorder)
                                .font(.caption.monospaced())
                                .onChange(of: controller.draftConfig.apiKeyFile) { _, _ in controller.saveSettings() }

                            Text("Extra Flags").font(.caption).foregroundStyle(palette.inkSecondary)
                            TextField("e.g. --drain-timeout 30", text: $controller.draftConfig.extraFlags)
                                .textFieldStyle(.roundedBorder)
                                .font(.caption.monospaced())
                                .onChange(of: controller.draftConfig.extraFlags) { _, _ in controller.saveSettings() }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("CLI PREVIEW")
                                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(palette.inkMuted)
                            Spacer()
                            Button("Copy Command") { controller.copyCLICommand() }
                                .buttonStyle(.plain)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .tactileRaised(palette, cornerRadius: 999)

                            TactileObsidianPillButton(
                                title: controller.state.isRunning ? "Apply & Restart" : "Start with Config",
                                palette: palette
                            ) {
                                controller.restartServer()
                            }
                        }

                        Text(CLIArgumentBuilder.shellPreview(config: controller.draftConfig))
                            .font(.system(size: 11, design: .monospaced))
                            .textSelection(.enabled)
                            .padding(11)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .tactileWell(palette, cornerRadius: 14)
                    }
                }
                .padding(16)
                .tactileCard(palette, cornerRadius: 22)

                // Runtimes Manager Card
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Runtimes Manager").font(.subheadline.weight(.bold))
                        Spacer()
                        Button {
                            controller.refreshRuntimes()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "arrow.clockwise")
                                Text("Refresh")
                            }
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .tactileRaised(palette, cornerRadius: 999)
                        }
                        .buttonStyle(.plain)
                    }

                    ForEach(controller.runtimes.filter(\.isBaseRuntime)) { rt in
                        HStack(spacing: 12) {
                            Circle()
                                .fill(rt.isReady ? palette.emerald : palette.amber)
                                .frame(width: 8, height: 8)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(rt.id).font(.caption.weight(.bold).monospaced())
                                    TactileMicroTag(text: rt.state, palette: palette, dotColor: rt.isReady ? palette.emerald : palette.amber)
                                    TactileMicroTag(text: "READS \(rt.reads)", palette: palette)
                                }
                                Text("Version: \(rt.version) · Installable: \(rt.installable) · \(rt.deviceMemoryBudget)")
                                    .font(.caption2)
                                    .foregroundStyle(palette.inkSecondary)
                            }
                            Spacer()
                            if controller.installingRuntimeID == rt.id {
                                ProgressView().controlSize(.small)
                            } else {
                                Button(rt.isReady ? "Update" : "Install") {
                                    controller.installRuntime(rt.id)
                                }
                                .buttonStyle(.plain)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .tactileRaised(palette, cornerRadius: 999)
                                .disabled(controller.installingRuntimeID != nil)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .tactileRaised(palette, cornerRadius: 16)
                    }

                    if !controller.runtimeInstallLog.isEmpty {
                        ScrollView {
                            Text(controller.runtimeInstallLog.joined(separator: "\n"))
                                .font(.system(size: 10.5, design: .monospaced))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                        }
                        .frame(height: 110)
                        .tactileWell(palette, cornerRadius: 14)
                    }
                }
                .padding(16)
                .tactileCard(palette, cornerRadius: 22)
            }
            .padding(6)
        }
    }
}
