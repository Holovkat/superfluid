import AppKit
import Charts
import SuperfluidMenuBarCore
import SwiftUI

struct StudioWindowView: View {
    @ObservedObject var controller: ServiceController
    @Environment(\.colorScheme) private var systemColorScheme
    @Namespace private var railNamespace

    private var palette: TactilePalette {
        TactilePalette.resolve(mode: controller.appearanceMode, systemScheme: systemColorScheme)
    }

    var body: some View {
        HStack(spacing: 16) {
            leftIconRail
            VStack(spacing: 12) {
                topStudioHeaderBar
                studioActivityAndErrorBanner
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
            // Top Superfluid Wave Mark (background-free: charcoal-black in Light mode, crisp light-white in Dark mode)
            Button {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                    controller.selectedStudioTab = .overview
                }
            } label: {
                SuperfluidWaveShape()
                    .fill(palette.ink)
                    .frame(width: 28, height: 16)
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Superfluid Studio Overview")

            Spacer().frame(height: 6)

            ForEach(StudioTab.allCases) { tab in
                let active = controller.selectedStudioTab == tab
                Button {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        controller.selectedStudioTab = tab
                    }
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 14.5, weight: active ? .semibold : .regular))
                            .foregroundStyle(active ? palette.ink : palette.inkSecondary)
                            .opacity(active ? 1.0 : 0.68)
                            .scaleEffect(active ? 1.04 : 0.96)
                            .frame(width: 38, height: 38)
                            .background {
                                if active {
                                    Circle()
                                        .fill(palette.raisedGradient)
                                        .overlay(Circle().stroke(palette.bevelGradient, lineWidth: 1))
                                        .shadow(color: palette.outerHighlight, radius: 4, x: -2, y: -2)
                                        .shadow(color: palette.outerShadow, radius: 6, x: 3, y: 4)
                                        .matchedGeometryEffect(id: "studioRailActiveOrb", in: railNamespace)
                                }
                            }
                        if tab == .parameters && controller.hasPendingChanges {
                            Circle()
                                .fill(palette.coral)
                                .frame(width: 6.5, height: 6.5)
                                .offset(x: -5, y: 5)
                        } else if tab == .fleet && (controller.isFleetHeadActive || controller.effectiveRole != .standalone) {
                            Circle()
                                .fill(palette.opticalIce)
                                .frame(width: 6.5, height: 6.5)
                                .shadow(color: palette.opticalIce.opacity(0.75), radius: 3)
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
                if controller.selectedStudioTab == .catalog && controller.catalogSourceMode == .huggingFaceHub {
                    controller.searchHuggingFace()
                }
            }

            Spacer(minLength: 8)

            // Recessed Quick-Pull / Search Well (live-filters Overview/Catalog/Folders; pulls org/model[:tag] on ↵)
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.inkMuted)
                TextField("Filter models, or type org/model[:tag] and press ↵ to pull…", text: $controller.studioSearchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(palette.ink)
                    .onSubmit {
                        handleHeaderSearchSubmit()
                    }
                if !controller.studioSearchQuery.isEmpty {
                    Button {
                        controller.studioSearchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11.5))
                            .foregroundStyle(palette.inkMuted)
                    }
                    .buttonStyle(.plain)
                    .help("Clear")

                    if looksLikeModelSpecifier(controller.studioSearchQuery) {
                        Button {
                            handleHeaderSearchSubmit()
                        } label: {
                            Image(systemName: "arrow.down.circle.fill")
                                .foregroundStyle(palette.coral)
                        }
                        .buttonStyle(.plain)
                        .help("Pull & Serve \(controller.studioSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines))")
                    }
                }
            }
            .padding(.horizontal, 14)
            .frame(minWidth: 300, idealWidth: 390, maxWidth: 440)
            .frame(height: 34)
            .tactileWellPill(palette)

            // High-Contrast Primary Pill CTA
            if case .pulling = controller.state {
                TactileObsidianPillButton(
                    title: "Cancel Pull",
                    systemImage: "xmark",
                    palette: palette
                ) {
                    controller.cancelPull()
                }
            } else {
                TactileObsidianPillButton(
                    title: primaryCTATitle,
                    systemImage: primaryCTAIcon,
                    palette: palette,
                    isDisabled: controller.state.isBusyTransition
                ) {
                    if controller.hasPendingChanges || controller.state.isRunning {
                        controller.restartServer()
                    } else {
                        controller.startServer()
                    }
                }
            }
        }
        .padding(.horizontal, 4)
    }

    private func looksLikeModelSpecifier(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.contains("/") || trimmed.hasSuffix(".base") || trimmed.hasSuffix(".gguf")
    }

    private func handleHeaderSearchSubmit() {
        let trimmed = controller.studioSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if looksLikeModelSpecifier(trimmed) {
            controller.selectModel(trimmed, runtimeOverride: .auto, autoStartOrRestart: true)
            controller.studioSearchQuery = ""
        } else {
            controller.selectedStudioTab = .catalog
        }
    }

    @ViewBuilder
    private var studioActivityAndErrorBanner: some View {
        if let prompt = controller.pendingRuntimeInstallPrompt {
            HStack(spacing: 10) {
                Circle().fill(palette.coral).frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Runtime `\(prompt.runtimeID)` is not installed yet")
                        .font(.system(size: 12, weight: .bold))
                    Text("Required to pull/serve \(prompt.modelSpecifier). Install `\(prompt.runtimeID)` now and start automatically?")
                        .font(.system(size: 11))
                        .foregroundStyle(palette.inkSecondary)
                }
                Spacer()
                if controller.installingRuntimeID != nil {
                    ProgressView().controlSize(.small)
                    Text(controller.runtimeInstallLog.last ?? "Installing…")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(palette.inkSecondary)
                        .lineLimit(1)
                } else {
                    Button("Dismiss") {
                        controller.pendingRuntimeInstallPrompt = nil
                        controller.dismissErrorBanner()
                    }
                    .buttonStyle(.plain)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(palette.inkSecondary)

                    TactileObsidianPillButton(title: "Install & Serve", systemImage: "arrow.down.circle", palette: palette) {
                        controller.installRuntime(prompt.runtimeID, thenServeModel: prompt.modelSpecifier)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .tactileCard(palette, cornerRadius: 16)
        } else if case .pulling(let progress) = controller.state {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Pulling \(controller.activeConfig.model)…")
                        .font(.system(size: 12, weight: .bold))
                    Spacer()
                    Text(progress.summaryText)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(palette.coral)
                    Button("Cancel") {
                        controller.cancelPull()
                    }
                    .buttonStyle(.plain)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.coral)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .tactileRaised(palette, cornerRadius: 999)
                }
                TactileProgressGroove(
                    fraction: (progress.percent ?? 2) / 100.0,
                    palette: palette,
                    useCoralFill: true
                )
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .tactileCard(palette, cornerRadius: 16)
        } else if case .starting = controller.state {
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Starting \(controller.activeConfig.model.isEmpty ? controller.draftConfig.model : controller.activeConfig.model)…")
                        .font(.system(size: 12, weight: .bold))
                    if !controller.lastServeLogTail.isEmpty {
                        Text(controller.lastServeLogTail)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(palette.inkSecondary)
                            .lineLimit(1)
                    }
                }
                Spacer()
                Button("Cancel") {
                    controller.cancelPull()
                }
                .buttonStyle(.plain)
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.coral)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .tactileRaised(palette, cornerRadius: 999)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .tactileCard(palette, cornerRadius: 16)
        } else if case .draining = controller.state {
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text("Draining active requests before stopping…")
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Button("Force Stop") {
                    controller.stopServer(drain: false)
                }
                .buttonStyle(.plain)
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.coral)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .tactileRaised(palette, cornerRadius: 999)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .tactileCard(palette, cornerRadius: 16)
        } else if let err = studioVisibleError {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(palette.coral)
                Text(err)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(palette.ink)
                    .lineLimit(2)
                    .textSelection(.enabled)
                Spacer()
                Button("Serve Log") {
                    controller.openInFinder(controller.serveLogURL)
                }
                .buttonStyle(.plain)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .tactileRaised(palette, cornerRadius: 999)

                Button("Dismiss") {
                    controller.dismissErrorBanner()
                }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundStyle(palette.inkSecondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .tactileCard(palette, cornerRadius: 16)
        }
    }

    private var studioVisibleError: String? {
        if let err = controller.actionError, !err.isEmpty { return err }
        if case .failed(let msg) = controller.state { return msg }
        return nil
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
        case .fleet:
            StudioFleetTab(controller: controller, palette: palette)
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
        let ctxText = controller.props?.maxContext.map { Formatters.compactTokens(Double($0)) } ?? controller.draftConfig.maxContext.uppercased()
        let decodeText = String(format: "%.1f tok/s", controller.effectiveDecodeTokS)
        let versionTag = controller.props?.build?.version.map { "v\($0)" } ?? "LOCAL"
        let totemKind: FleetTotemKind = {
            switch controller.effectiveRole {
            case .standalone:
                .standalone
            case .fleetHead:
                .fleetHead(connectedCount: controller.fleetNodes.filter(\.up).count)
            case .nodeJoin:
                .joinedNode(
                    activeLanes: controller.fleetActiveLanes,
                    maxLanes: max(controller.fleetTotalLanes, 1),
                    isUp: controller.state.isRunning
                )
            }
        }()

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
                HStack(alignment: .center, spacing: 8) {
                    Text(decodeText)
                        .font(.system(size: 19, weight: .regular, design: .rounded).monospacedDigit())
                        .foregroundStyle(palette.inkSecondary)
                    Spacer()
                    Button {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                            controller.selectedStudioTab = .fleet
                        }
                    } label: {
                        HStack(spacing: 5) {
                            FleetMachineTotemView(kind: totemKind, palette: palette, size: 20)
                            TactileMicroTag(
                                text: controller.isFleetHeadActive
                                    ? "HEAD · \(controller.fleetNodes.count)N"
                                    : controller.effectiveRole.shortTitle,
                                palette: palette,
                                dotColor: (controller.isFleetHeadActive || controller.effectiveRole != .standalone) ? palette.opticalIce : nil
                            )
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Open Fleet in Superfluid Studio")
                }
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
                    Text(String(format: "%.0f/s", controller.primarySlot?.prefillTokS ?? 0))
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

            // Tactile Capsule Rows for Models (all discovered & installed models, scrollable + live-filtered)
            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: 9) {
                    if combinedModels.isEmpty {
                        Text(controller.studioSearchQuery.isEmpty
                             ? "No downloaded or local models yet — pull one above or browse Catalog."
                             : "No installed models match '\(controller.studioSearchQuery)'.")
                            .font(.caption)
                            .foregroundStyle(palette.inkSecondary)
                            .padding(.vertical, 8)
                    } else {
                        ForEach(combinedModels, id: \.specifier) { item in
                            modelCapsuleRow(item: item)
                        }
                    }

                    // Quick Parameter Capsule Strip
                    HStack(spacing: 8) {
                        quickParamPill(label: "LANES", value: "\(controller.draftConfig.maxBatch)")
                        quickParamPill(label: "SPEC", value: controller.draftConfig.speculate.rawValue.uppercased())
                        quickParamPill(label: "KV", value: ((controller.state.isRunning ? controller.props?.effectiveKVPool : nil) ?? controller.draftConfig.kvBits.rawValue).uppercased())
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
        let isSelected: Bool
        let isLiveRunning: Bool
        let isBusyTarget: Bool
    }

    private func isModelMatching(_ target: String, idOrPath: String, displayName: String) -> Bool {
        guard !target.isEmpty else { return false }
        if target == idOrPath || target == displayName { return true }
        let baseTarget = target.split(separator: ":").first.map(String.init) ?? target
        let baseID = idOrPath.split(separator: ":").first.map(String.init) ?? idOrPath
        if baseTarget == displayName || baseTarget == baseID { return true }
        return false
    }

    private func overviewModelEntries() -> [OverviewModelItem] {
        var seen = Set<String>()
        var items: [OverviewModelItem] = []
        let filterQuery = controller.studioSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        let liveModel = controller.state.isRunning ? (controller.props?.activeModelName ?? controller.activeConfig.model) : ""
        let busyModel = controller.state.isBusyTransition ? controller.activeConfig.model : ""

        for dl in controller.catalogResponse.downloaded {
            if !filterQuery.isEmpty {
                let hay = "\(dl.id) \(dl.displayName) \(dl.runtime)".lowercased()
                if !hay.contains(filterQuery) { continue }
            }
            let selected = isModelMatching(controller.draftConfig.model, idOrPath: dl.id, displayName: dl.displayName)
            let live = isModelMatching(liveModel, idOrPath: dl.id, displayName: dl.displayName)
            let busy = isModelMatching(busyModel, idOrPath: dl.id, displayName: dl.displayName)
            if seen.insert(dl.displayName).inserted {
                items.append(OverviewModelItem(
                    specifier: dl.id,
                    title: dl.displayName,
                    sizeTag: Formatters.byteSize(dl.size),
                    runtime: dl.runtime,
                    isSelected: selected,
                    isLiveRunning: live,
                    isBusyTarget: busy
                ))
            }
        }
        for local in controller.localModels {
            if !filterQuery.isEmpty {
                let hay = "\(local.displayName) \(local.path) \(local.runtime)".lowercased()
                if !hay.contains(filterQuery) { continue }
            }
            let selected = controller.draftConfig.model == local.path
                || isModelMatching(controller.draftConfig.model, idOrPath: local.path, displayName: local.displayName)
            let live = controller.state.isRunning && (controller.activeConfig.model == local.path || liveModel == local.displayName)
            let busy = controller.state.isBusyTransition && controller.activeConfig.model == local.path
            if seen.insert(local.displayName).inserted {
                items.append(OverviewModelItem(
                    specifier: local.path,
                    title: local.displayName,
                    sizeTag: Formatters.byteSize(local.sizeBytes),
                    runtime: local.runtime,
                    isSelected: selected,
                    isLiveRunning: live,
                    isBusyTarget: busy
                ))
            }
        }
        return items
    }

    private func modelCapsuleRow(item: OverviewModelItem) -> some View {
        HStack(spacing: 8) {
            Button {
                controller.selectModel(item.specifier, runtimeOverride: .auto, autoStartOrRestart: false)
            } label: {
                HStack(spacing: 8) {
                    Circle()
                        .fill(item.isSelected ? AnyShapeStyle(palette.obsidianGradient) : AnyShapeStyle(palette.raisedGradient))
                        .overlay(Circle().stroke(palette.bevelGradient, lineWidth: item.isSelected ? 0 : 0.8))
                        .frame(width: 22, height: 22)
                        .overlay {
                            Image(systemName: "checkmark")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(item.isSelected ? palette.obsidianFg : palette.inkMuted.opacity(0.45))
                        }

                    TactileMicroTag(text: item.sizeTag, palette: palette)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Select \(item.title)")

            TactileCopyableModelName(
                displayText: item.title,
                copyValue: item.title,
                palette: palette,
                font: .system(size: 11.5, weight: item.isSelected ? .semibold : .medium)
            ) { copied in
                controller.copyModelName(copied)
            }

            Spacer(minLength: 2)

            if item.isLiveRunning {
                HStack(spacing: 4) {
                    Circle()
                        .fill(palette.emerald)
                        .frame(width: 5.5, height: 5.5)
                    Text("LIVE")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(palette.emerald)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
            } else if item.isBusyTarget {
                ProgressView().controlSize(.mini)
                    .padding(.horizontal, 6)
            } else {
                Button("Serve") {
                    controller.selectModel(item.specifier, runtimeOverride: .auto, autoStartOrRestart: true)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(item.isSelected ? palette.obsidianFg : palette.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background {
                    if item.isSelected {
                        Capsule().fill(palette.obsidianGradient)
                    } else {
                        Capsule()
                            .fill(palette.raisedGradient)
                            .overlay(Capsule().stroke(palette.bevelGradient, lineWidth: 0.8))
                    }
                }
                .disabled(controller.state.isBusyTransition)
            }
        }
        .padding(.leading, 9)
        .padding(.trailing, 8)
        .padding(.vertical, 7)
        .tactileRaised(palette, cornerRadius: 999)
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
        let kvFrac = controller.effectiveKVOccupancyFraction
        let kvPercent = controller.effectiveKVOccupancyPercent
        let ramFrac = controller.systemMemory.usedPercent / 100.0
        let dialProgress = dialShowsRAM ? ramFrac : kvFrac
        let dialReadout = dialShowsRAM
            ? String(format: "%.0f%%", controller.systemMemory.usedPercent)
            : String(format: "%.0f%%", kvPercent)
        let kvCliffPercent = controller.isFleetHeadActive ? controller.activeConfig.fleetPoolHigh : controller.activeConfig.pressureHigh
        let dialSubtitle = dialShowsRAM
            ? String(format: "RAM · %.1f / %.0f GB", controller.systemMemory.usedGB, controller.systemMemory.totalGB)
            : (controller.isFleetHeadActive ? "FLEET KV · \(kvCliffPercent)% CLIFF" : "KV POOL · \(kvCliffPercent)% CLIFF")
        let dialCliff: Double? = dialShowsRAM
            ? (controller.metalMemoryBudgetGB / max(controller.systemMemory.totalGB, 1))
            : (Double(kvCliffPercent) / 100.0)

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

// MARK: - Tab 2: Fleet (Pearlescent Glass Capillary & Mesh Controls)

private struct StudioFleetTab: View {
    @ObservedObject var controller: ServiceController
    let palette: TactilePalette

    @State private var tokenDraft: String = ""
    @State private var copiedJoinCommand: Bool = false
    @Namespace private var fleetNodeSledNS
    @Namespace private var discoveredSledNS

    var body: some View {
        VStack(spacing: 14) {
            topFleetControlBar

            HStack(alignment: .top, spacing: 16) {
                leftOpticalColumn
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                rightRoleColumn
                    .frame(width: 390)
                    .frame(maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            tokenDraft = controller.fleetToken
        }
        .onChange(of: controller.fleetToken) { _, newValue in
            if tokenDraft.isEmpty && !newValue.isEmpty {
                tokenDraft = newValue
            }
        }
    }

    // MARK: Top Fleet Control Bar

    private var topFleetControlBar: some View {
        HStack(spacing: 12) {
            TactileSegmentedControl(
                options: MachineRole.allCases,
                selection: Binding(
                    get: { controller.draftConfig.role },
                    set: { controller.setMachineRole($0) }
                ),
                palette: palette
            ) { $0.title }

            Spacer(minLength: 8)

            HStack(spacing: 8) {
                Circle()
                    .fill(controller.fleetNetworkID.isEmpty ? palette.inkMuted : palette.emerald)
                    .frame(width: 6.5, height: 6.5)
                    .shadow(
                        color: (controller.fleetNetworkID.isEmpty ? palette.inkMuted : palette.emerald).opacity(0.6),
                        radius: 3
                    )

                Text("_superfluid-fleet._tcp")
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(palette.inkSecondary)
                    .lineLimit(1)

                Text(controller.fleetNetworkID.isEmpty ? "net:uninitialized" : "net:\(controller.fleetNetworkID.prefix(12))")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(palette.ink)
                    .lineLimit(1)

                Button {
                    controller.copyFleetToken()
                } label: {
                    Text(controller.copiedFleetTokenFeedback ? "Copied Token ✓" : "Copy Join Key")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(controller.copiedFleetTokenFeedback ? palette.emerald : palette.ink)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4.5)
                        .tactileRaised(palette, cornerRadius: 999)
                }
                .buttonStyle(.plain)
                .help("Copy the shared Noise NNpsk0 join key")
            }
            .padding(.leading, 11)
            .padding(.trailing, 5)
            .padding(.vertical, 4)
            .tactileWellPill(palette)
        }
    }

    // MARK: Left Column — Optical Stage & Summary Cards

    private var leftOpticalColumn: some View {
        let roleBadgeText: String = {
            switch controller.effectiveRole {
            case .standalone: "STANDALONE"
            case .fleetHead: "FLEET HEAD"
            case .nodeJoin: "JOINED NODE"
            }
        }()

        return VStack(spacing: 14) {
            ZStack {
                PearlescentGlassCapillaryStage(
                    role: controller.effectiveRole,
                    nodes: controller.fleetNodes,
                    selectedNodeIndex: controller.selectedFleetNodeIndex,
                    headTitle: controller.effectiveRole == .standalone ? "local (SOLO)" : "head (\(controller.draftConfig.fleetListenAddress))",
                    isRunning: controller.state.isRunning,
                    waveTrigger: controller.opticalWaveTrigger,
                    palette: palette
                ) { idx in
                    controller.selectFleetNode(index: idx)
                }
                .padding(.vertical, 28)

                VStack {
                    HStack(spacing: 6) {
                        TactileMicroTag(
                            text: roleBadgeText,
                            palette: palette,
                            dotColor: controller.state.isRunning ? palette.opticalIce : palette.inkMuted
                        )
                        TactileMicroTag(text: "NOISE NNpsk0", palette: palette)
                        Spacer(minLength: 8)
                        TactileMicroTag(
                            text: controller.activeModelDisplayName,
                            palette: palette,
                            isObsidian: controller.state.isRunning
                        )
                        .lineLimit(1)
                    }

                    Spacer()

                    HStack {
                        Text(controller.effectiveRole == .standalone
                             ? "Local Engine"
                             : "Link F · \(controller.fleetNodes.filter(\.up).count)/\(controller.fleetNodes.count) nodes up")
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(palette.inkSecondary)
                        Spacer()
                        Text(String(
                            format: "Σ %.1f tok/s · %d/%d lanes",
                            controller.effectiveDecodeTokS,
                            controller.fleetActiveLanes,
                            controller.fleetTotalLanes
                        ))
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced).monospacedDigit())
                        .foregroundStyle(palette.ink)
                    }
                }
                .padding(14)
                .allowsHitTesting(false)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .tactileWellDeep(palette, cornerRadius: 22)

            HStack(spacing: 12) {
                fleetSummaryCard(
                    title: "FLEET THROUGHPUT",
                    value: String(format: "%.1f", controller.effectiveDecodeTokS),
                    unit: "tok/s",
                    valueColor: palette.ink
                )
                fleetSummaryCard(
                    title: "WARM PREFIX HITS",
                    value: String(format: "%.1f%%", controller.metrics.warmPrefixHitPercent),
                    unit: nil,
                    valueColor: palette.emerald
                )
                fleetSummaryCard(
                    title: "POOL HIGH CLIFF",
                    value: "\(controller.draftConfig.fleetPoolHigh)% max",
                    unit: nil,
                    valueColor: palette.coral
                )
            }
        }
        .padding(16)
        .tactileCard(palette, cornerRadius: 24)
    }

    private func fleetSummaryCard(
        title: String,
        value: String,
        unit: String?,
        valueColor: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                .tracking(0.5)
                .foregroundStyle(palette.inkMuted)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.system(size: 20, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(valueColor)
                if let unit {
                    Text(unit)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.inkSecondary)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tactileRaised(palette, cornerRadius: 18)
    }

    // MARK: Right Column — Role-Adaptive Fleet Controls

    private var rightRoleColumn: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                if controller.draftConfig.role == .fleetHead || (controller.draftConfig.role == .standalone && !controller.fleetNodes.isEmpty) {
                    fleetHeadRightColumn
                } else if controller.draftConfig.role == .nodeJoin {
                    nodeJoinRightColumn
                } else {
                    standaloneRightColumn
                }
            }
            .padding(2)
        }
        .padding(16)
        .tactileCard(palette, cornerRadius: 24)
    }

    private var fleetHeadRightColumn: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Placement Policy Raised Card
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Placement Policy")
                        .font(.system(size: 12, weight: .bold))
                    Spacer()
                    TactileMicroTag(text: "HEAD ROUTER", palette: palette)
                }

                TactileSegmentedControl(
                    options: FleetPlacementPolicy.allCases,
                    selection: $controller.draftConfig.fleetPolicy,
                    palette: palette,
                    horizontalPadding: 8,
                    verticalPadding: 5,
                    expandEqually: true
                ) { $0.displayName }
                .onChange(of: controller.draftConfig.fleetPolicy) { _, _ in
                    controller.saveSettings()
                }

                Text(controller.draftConfig.fleetPolicy.subtitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(palette.inkSecondary)
            }
            .padding(12)
            .tactileRaised(palette, cornerRadius: 18)

            // Stepped KV Avoidance Cliff & Listen Address
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("KV Avoidance Cliff")
                            .font(.system(size: 11.5, weight: .semibold))
                        Text("--fleet-pool-high")
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundStyle(palette.inkMuted)
                    }
                    Spacer()
                    TactileStepperPill(
                        value: $controller.draftConfig.fleetPoolHigh,
                        range: 60...98,
                        step: 5,
                        suffix: "%",
                        palette: palette
                    )
                    .onChange(of: controller.draftConfig.fleetPoolHigh) { _, _ in
                        controller.saveSettings()
                    }
                }

                TactileRecessedField(
                    placeholder: "0.0.0.0:8454",
                    text: $controller.draftConfig.fleetListenAddress,
                    palette: palette,
                    trailingTag: "LISTEN"
                )
                .onChange(of: controller.draftConfig.fleetListenAddress) { _, _ in
                    controller.saveSettings()
                }
            }
            .padding(12)
            .tactileRaised(palette, cornerRadius: 18)

            // Vertical Sliding Node Selection Sled
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Fleet Worker Nodes")
                        .font(.system(size: 11.5, weight: .semibold))
                    Spacer()
                    TactileMicroTag(text: "\(controller.fleetNodes.count) ONLINE", palette: palette)
                }

                VStack(spacing: 8) {
                    if controller.fleetNodes.isEmpty {
                        waitingForNodesCard
                    } else {
                        ForEach(Array(controller.fleetNodes.enumerated()), id: \.element.id) { idx, node in
                            let selected = idx == controller.selectedFleetNodeIndex
                            TactileSledRow(
                                isSelected: selected,
                                namespace: fleetNodeSledNS,
                                sledID: "studioFleetNodeSled",
                                palette: palette
                            ) {
                                controller.selectFleetNode(index: idx)
                            } content: {
                                HStack(spacing: 10) {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(selected ? AnyShapeStyle(palette.obsidianGradient) : AnyShapeStyle(palette.wellDeep))
                                        .frame(width: 28, height: 28)
                                        .overlay {
                                            Circle()
                                                .fill(node.up ? palette.opticalIce : palette.amber)
                                                .frame(width: 7, height: 7)
                                                .shadow(
                                                    color: (node.up ? palette.opticalIce : palette.amber).opacity(0.75),
                                                    radius: 3
                                                )
                                        }

                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(node.name)
                                                .font(.system(size: 12, weight: .semibold))
                                                .foregroundStyle(palette.ink)
                                                .lineLimit(1)
                                            TactileMicroTag(
                                                text: node.connection.uppercased(),
                                                palette: palette,
                                                dotColor: node.up ? palette.opticalIce : palette.amber
                                            )
                                        }
                                        Text("\(node.addr) · \(node.lanesActive)/\(node.effectiveMaxLanes) lanes · KV \(Int(node.kvOccupancyPercent))%")
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundStyle(palette.inkSecondary)
                                            .lineLimit(1)
                                    }

                                    Spacer(minLength: 4)

                                    Text(String(format: "%.0f t/s", node.liveDecodeTokS))
                                        .font(.system(size: 11.5, weight: .bold, design: .rounded).monospacedDigit())
                                        .foregroundStyle(palette.ink)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                            }
                        }
                    }
                }
                .padding(8)
                .tactileWell(palette, cornerRadius: 18)
            }

            if let focused = controller.focusedFleetNode {
                focusedNodeInspectorStrip(focused)
            }
        }
    }

    private var waitingForNodesCard: some View {
        let tokenDisplay = controller.fleetToken.isEmpty ? "<key>" : controller.fleetToken
        let joinCommand = "superfluid node join --token \(tokenDisplay)"

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle()
                    .fill(palette.opticalIce)
                    .frame(width: 7, height: 7)
                    .shadow(color: palette.opticalIce.opacity(0.75), radius: 3)
                Text("Waiting for worker nodes on LAN…")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(palette.ink)
            }

            Text("Run this command on any Mac on the same network to join via Noise NNpsk0:")
                .font(.system(size: 10.5))
                .foregroundStyle(palette.inkSecondary)

            Text(joinCommand)
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(palette.ink)
                .textSelection(.enabled)
                .lineLimit(2)
                .padding(9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .tactileWellDeep(palette, cornerRadius: 12)

            HStack {
                Spacer()
                Button {
                    controller.ensureFleetToken()
                    let token = controller.fleetToken.isEmpty ? "<key>" : controller.fleetToken
                    let cmd = "superfluid node join --token \(token)"
                    let pasteboard = NSPasteboard.general
                    pasteboard.clearContents()
                    pasteboard.setString(cmd, forType: .string)
                    copiedJoinCommand = true
                    Task {
                        try? await Task.sleep(for: .seconds(1.5))
                        copiedJoinCommand = false
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: copiedJoinCommand ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 10))
                        Text(copiedJoinCommand ? "Copied Command ✓" : "Copy Join Command")
                            .font(.system(size: 10.5, weight: .semibold))
                    }
                    .foregroundStyle(copiedJoinCommand ? palette.emerald : palette.ink)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5.5)
                    .tactileRaised(palette, cornerRadius: 999)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
    }

    private func focusedNodeInspectorStrip(_ focused: FleetNodeInfo) -> some View {
        let ctxLabel = focused.maxContextTokens > 0
            ? Formatters.compactTokens(Double(focused.maxContextTokens))
            : "auto"
        let modelsText = focused.models.isEmpty
            ? "No loaded model"
            : focused.models.joined(separator: ", ")

        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(focused.shortName)
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(palette.ink)
                        .lineLimit(1)
                    TactileMicroTag(text: "CTX \(ctxLabel)", palette: palette)
                }
                Text(modelsText)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(palette.inkSecondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 6)

            TactileCircularKnob(
                systemImage: "rectangle.portrait.and.arrow.right",
                palette: palette,
                size: 32,
                iconSize: 12,
                style: .coral,
                helpText: "Remove / Evict Node from Fleet"
            ) {
                controller.evictFleetNode(focused)
            }
        }
        .padding(12)
        .tactileRaised(palette, cornerRadius: 18)
    }

    private var nodeJoinRightColumn: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Discovered LAN Fleet Heads Card
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Discovered LAN Fleet Heads")
                        .font(.system(size: 12, weight: .bold))
                    Spacer()
                    TactileMicroTag(text: "\(controller.discoveredHeads.count) FOUND", palette: palette)
                }

                VStack(spacing: 8) {
                    if controller.discoveredHeads.isEmpty {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 7) {
                                Circle()
                                    .fill(palette.opticalIce)
                                    .frame(width: 6.5, height: 6.5)
                                Text("Listening on _superfluid-fleet._tcp.local…")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(palette.ink)
                            }
                            Text("Or enter an explicit host:port below if mDNS multicast is segmented.")
                                .font(.system(size: 10.5))
                                .foregroundStyle(palette.inkSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                    } else {
                        ForEach(controller.discoveredHeads) { head in
                            let isSelected: Bool = {
                                if !controller.draftConfig.joinHeadAddress.isEmpty {
                                    return controller.draftConfig.joinHeadAddress.caseInsensitiveCompare(head.linkFEndpoint) == .orderedSame
                                }
                                return head.id == controller.discoveredHeads.first?.id
                            }()
                            let matchesNet = !controller.fleetNetworkID.isEmpty && head.networkID == controller.fleetNetworkID
                            let badgeText = matchesNet
                                ? "NET MATCH"
                                : (head.networkID.map { String($0.prefix(8)) } ?? "LAN")

                            TactileSledRow(
                                isSelected: isSelected,
                                namespace: discoveredSledNS,
                                sledID: "studioDiscoveredHeadSled",
                                palette: palette
                            ) {
                                controller.draftConfig.joinHeadAddress = head.linkFEndpoint
                                controller.saveSettings()
                            } content: {
                                HStack(spacing: 8) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 6) {
                                            Text(head.instanceName)
                                                .font(.system(size: 11.5, weight: .semibold))
                                                .foregroundStyle(palette.ink)
                                                .lineLimit(1)
                                            TactileMicroTag(
                                                text: badgeText,
                                                palette: palette,
                                                dotColor: matchesNet ? palette.emerald : palette.amber
                                            )
                                        }
                                        Text(head.linkFEndpoint)
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundStyle(palette.inkSecondary)
                                            .lineLimit(1)
                                        if !head.models.isEmpty {
                                            Text(head.models.joined(separator: ", "))
                                                .font(.system(size: 10))
                                                .foregroundStyle(palette.inkMuted)
                                                .lineLimit(1)
                                        }
                                    }

                                    Spacer(minLength: 4)

                                    TactileObsidianPillButton(title: "Join", palette: palette) {
                                        controller.joinDiscoveredHead(head, autoStart: true)
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                            }
                        }
                    }
                }
                .padding(8)
                .tactileWell(palette, cornerRadius: 16)
            }
            .padding(12)
            .tactileRaised(palette, cornerRadius: 18)

            // Node Join Controls Card
            VStack(alignment: .leading, spacing: 10) {
                Text("Node Join Controls")
                    .font(.system(size: 12, weight: .bold))

                TactileRecessedField(
                    placeholder: "Auto via mDNS or 10.0.0.5:8454",
                    text: $controller.draftConfig.joinHeadAddress,
                    palette: palette,
                    trailingTag: "HEAD"
                )
                .onChange(of: controller.draftConfig.joinHeadAddress) { _, _ in
                    controller.saveSettings()
                }

                HStack(spacing: 8) {
                    TactileRecessedField(
                        placeholder: "Paste Head Fleet Token…",
                        text: $tokenDraft,
                        palette: palette,
                        trailingTag: "TOKEN"
                    )
                    Button("Save Key") {
                        controller.updateFleetToken(tokenDraft)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.ink)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .tactileRaised(palette, cornerRadius: 999)
                }

                TactileRecessedField(
                    placeholder: "Hostname (default)",
                    text: $controller.draftConfig.nodeIdentity,
                    palette: palette,
                    trailingTag: "ID"
                )
                .onChange(of: controller.draftConfig.nodeIdentity) { _, _ in
                    controller.saveSettings()
                }

                TactileRockerSwitch(
                    isOn: $controller.draftConfig.followHeadModel,
                    palette: palette,
                    label: "Follow Head's Primary Model"
                )
                .onChange(of: controller.draftConfig.followHeadModel) { _, _ in
                    controller.saveSettings()
                }

                TactileRockerSwitch(
                    isOn: $controller.draftConfig.park,
                    palette: palette,
                    label: "Disk Prefix Parking (--park)"
                )
                .onChange(of: controller.draftConfig.park) { _, _ in
                    controller.saveSettings()
                }
            }
            .padding(12)
            .tactileRaised(palette, cornerRadius: 18)
        }
    }

    private var standaloneRightColumn: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                FleetMachineTotemView(kind: .standalone, palette: palette, size: 64)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Standalone Local Engine")
                        .font(.system(size: 14, weight: .bold))
                    Text("This Mac runs the OpenAI-compatible HTTP API and GPU inference worker locally without joining or hosting a LAN fleet.")
                        .font(.system(size: 11))
                        .foregroundStyle(palette.inkSecondary)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Local Process")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(palette.inkMuted)
                    Spacer()
                    TactileMicroTag(
                        text: controller.state.isRunning ? "LIVE" : "OFFLINE",
                        palette: palette,
                        dotColor: controller.state.isRunning ? palette.emerald : palette.inkMuted
                    )
                }
                Text(controller.activeModelDisplayName)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                Text("\(controller.activeConfig.openAIBaseURLString) · \(controller.activeConfig.maxBatch) lane(s)")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(palette.inkSecondary)
                    .lineLimit(1)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .tactileWell(palette, cornerRadius: 16)

            VStack(spacing: 9) {
                TactileObsidianPillButton(
                    title: "Promote to Fleet Head",
                    systemImage: "point.3.connected.trianglepath.dotted",
                    palette: palette
                ) {
                    controller.setMachineRole(.fleetHead)
                }

                Button {
                    controller.setMachineRole(.nodeJoin)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.triangle.merge")
                            .font(.system(size: 11, weight: .semibold))
                        Text("Join Existing LAN Fleet")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(palette.ink)
                    .padding(.horizontal, 14)
                    .frame(height: 32)
                    .tactileRaised(palette, cornerRadius: 999)
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .tactileRaised(palette, cornerRadius: 20)
    }
}

// MARK: - Tab 3: Charts (Full Swift Charts Telemetry)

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
        let headerQ = controller.studioSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let localQ = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return controller.catalogResponse.catalog.filter { entry in
            if onlyMetalCompatible && entry.isCUDAOnly { return false }
            if hideSpeculators && entry.isSpeculator { return false }
            if selectedFamily != "All" && entry.family != selectedFamily { return false }
            let hay = "\(entry.modelID) \(entry.quant ?? "") \(entry.arch ?? "") \(entry.file ?? "")".lowercased()
            if !localQ.isEmpty && !hay.contains(localQ) { return false }
            if !headerQ.isEmpty && !looksLikeDirectPath(headerQ) && !hay.contains(headerQ) { return false }
            return true
        }
    }

    private var filteredHFModels: [HFHubModel] {
        let headerQ = controller.studioSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !headerQ.isEmpty, !looksLikeDirectPath(headerQ) else {
            return controller.hfModels
        }
        return controller.hfModels.filter { model in
            "\(model.id) \(model.tags.joined(separator: " "))".lowercased().contains(headerQ)
        }
    }

    private func looksLikeDirectPath(_ q: String) -> Bool {
        q.hasPrefix("/") || q.hasPrefix("~")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Direct Hugging Face / BaseRT Specifier Pull Card
            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.down.circle")
                        .foregroundStyle(palette.coral)
                    TextField("org/model[:tag] — e.g. unsloth/Qwen3.8-27B-GGUF:UD-Q4_K_M or mlx-community/gemma-4-12B-4bit", text: $customModelInput)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .onSubmit {
                            let id = customModelInput.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !id.isEmpty else { return }
                            controller.selectModel(id, runtimeOverride: .auto, autoStartOrRestart: true)
                        }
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

            // Installed Hub Models + Error Visibility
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

                if let catErr = controller.catalogError {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(palette.coral)
                        Text("Catalog error: \(catErr)")
                            .font(.caption)
                            .foregroundStyle(palette.ink)
                            .lineLimit(2)
                        Spacer()
                        Button("Retry") {
                            controller.refreshCatalog(forceRefresh: false)
                        }
                        .buttonStyle(.plain)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .tactileRaised(palette, cornerRadius: 999)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .tactileWell(palette, cornerRadius: 12)
                }

                ForEach(controller.catalogResponse.downloaded) { model in
                    HStack(spacing: 10) {
                        TactileMicroTag(text: model.runtime, palette: palette, isObsidian: true)
                        VStack(alignment: .leading, spacing: 2) {
                            TactileCopyableModelName(
                                displayText: model.id,
                                copyValue: model.id,
                                palette: palette,
                                font: .caption.weight(.semibold).monospaced()
                            ) { copied in
                                controller.copyModelName(copied)
                            }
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

                        let isThisLive = controller.state.isRunning
                            && (controller.activeConfig.model == model.id || controller.props?.activeModelName == model.displayName)
                        let isThisBusy = controller.state.isBusyTransition && controller.activeConfig.model == model.id

                        TactileObsidianPillButton(
                            title: isThisLive ? "Running" : (isThisBusy ? "Starting…" : "Serve"),
                            palette: palette,
                            isDisabled: isThisLive || controller.state.isBusyTransition
                        ) {
                            controller.selectModel(model.id, runtimeOverride: .auto, autoStartOrRestart: true)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .tactileRaised(palette, cornerRadius: 999)
                }
            }
            .padding(14)
            .tactileCard(palette, cornerRadius: 20)

            // Dual-Source Browser: Curated BaseRT Catalog vs Live Hugging Face Hub (MLX & GGUF)
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    TactileSegmentedControl(
                        options: CatalogSourceMode.allCases,
                        selection: $controller.catalogSourceMode,
                        palette: palette
                    ) { mode in
                        switch mode {
                        case .basertCatalog:
                            "BaseRT Catalog (\(controller.catalogResponse.catalog.count))"
                        case .huggingFaceHub:
                            "Hugging Face Hub (MLX & GGUF)"
                        }
                    }

                    Text(controller.catalogSourceMode == .basertCatalog
                         ? "Pre-converted Base Compute .base models for Metal"
                         : "Live Hugging Face search for Apple Silicon MLX & GGUF repos")
                        .font(.caption2)
                        .foregroundStyle(palette.inkSecondary)
                        .lineLimit(1)

                    Spacer()

                    if controller.catalogSourceMode == .basertCatalog {
                        TactileMicroTag(text: "\(filteredCatalog.count) MODELS", palette: palette)
                    } else {
                        TactileMicroTag(text: "\(filteredHFModels.count) REPOS", palette: palette)
                    }
                }

                if controller.catalogSourceMode == .basertCatalog {
                    baseRTCatalogBrowser
                } else {
                    huggingFaceHubBrowser
                }
            }
            .padding(14)
            .frame(maxHeight: .infinity)
            .tactileCard(palette, cornerRadius: 20)
        }
    }

    // MARK: BaseRT Curated Catalog View

    private var baseRTCatalogBrowser: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(palette.inkMuted)
                    TextField("Search BaseRT catalog (Qwen, Gemma, Llama, Q4…)", text: $searchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(palette.inkMuted)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .frame(width: 290, height: 32)
                .tactileWellPill(palette)

                Menu {
                    ForEach(families, id: \.self) { fam in
                        Button {
                            selectedFamily = fam
                        } label: {
                            if selectedFamily == fam {
                                Label(fam, systemImage: "checkmark")
                            } else {
                                Text(fam)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(selectedFamily)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(palette.ink)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(palette.coral)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .tactileRaised(palette, cornerRadius: 999)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                TactileRockerSwitch(isOn: $onlyMetalCompatible, palette: palette, label: "Metal-ready")
                TactileRockerSwitch(isOn: $hideSpeculators, palette: palette, label: "Hide drafters")

                Spacer()
            }

            ScrollView {
                LazyVStack(spacing: 8) {
                    if filteredCatalog.isEmpty {
                        Text(controller.isLoadingCatalog ? "Loading BaseRT catalog…" : "No BaseRT catalog entries match the current filters.")
                            .font(.caption)
                            .foregroundStyle(palette.inkSecondary)
                            .padding(.vertical, 20)
                    } else {
                        ForEach(filteredCatalog) { entry in
                            baseRTCatalogRow(entry)
                        }
                    }
                }
                .padding(8)
            }
            .tactileWell(palette, cornerRadius: 18)
        }
    }

    private func baseRTCatalogRow(_ entry: CatalogEntry) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    TactileCopyableModelName(
                        displayText: entry.modelID,
                        copyValue: entry.modelID,
                        palette: palette,
                        font: .caption.weight(.semibold)
                    ) { copied in
                        controller.copyModelName(copied)
                    }
                    if let quant = entry.quant {
                        Button {
                            controller.copyModelName(entry.serveSpecifier)
                        } label: {
                            TactileMicroTag(text: quant, palette: palette)
                        }
                        .buttonStyle(.plain)
                        .help("Click to copy \(entry.serveSpecifier)")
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

            let spec = entry.serveSpecifier
            let isEntryLive = controller.state.isRunning
                && (controller.activeConfig.model == spec || controller.props?.activeModelName == entry.modelID)
            let isEntryPulling: String? = {
                guard controller.activeConfig.model == spec else { return nil }
                if case .pulling(let p) = controller.state {
                    return p.percent.map { String(format: "Pulling %.0f%%", $0) } ?? "Pulling…"
                }
                if case .starting = controller.state { return "Loading…" }
                return nil
            }()

            Button(isEntryPulling ?? (isEntryLive ? "Running" : (entry.downloaded ? "Serve" : "Pull & Serve"))) {
                controller.selectModel(spec, runtimeOverride: .auto, autoStartOrRestart: true)
            }
            .buttonStyle(.plain)
            .font(.caption.weight(.semibold))
            .foregroundStyle((entry.downloaded || isEntryLive || isEntryPulling != nil) ? palette.obsidianFg : palette.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background {
                if isEntryPulling != nil {
                    Capsule().fill(palette.coral)
                } else if entry.downloaded || isEntryLive {
                    Capsule().fill(palette.obsidianGradient)
                } else {
                    Capsule()
                        .fill(palette.raisedGradient)
                        .overlay(Capsule().stroke(palette.bevelGradient, lineWidth: 0.8))
                }
            }
            .disabled(entry.isCUDAOnly || isEntryLive || controller.state.isBusyTransition)
            .opacity(entry.isCUDAOnly ? 0.4 : 1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .tactileRaised(palette, cornerRadius: 16)
    }

    // MARK: Live Hugging Face Hub Browser (MLX & GGUF)

    private var huggingFaceHubBrowser: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(palette.inkMuted)
                    TextField("Search Hugging Face (Qwen3, Gemma 4, Llama, DeepSeek, Unsloth…)", text: $controller.hfSearchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .onSubmit {
                            controller.searchHuggingFace(debounceMilliseconds: 0)
                        }
                        .onChange(of: controller.hfSearchQuery) { _, _ in
                            controller.searchHuggingFace(debounceMilliseconds: 320)
                        }
                    if !controller.hfSearchQuery.isEmpty {
                        Button {
                            controller.searchHuggingFace(query: "", debounceMilliseconds: 0)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(palette.inkMuted)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .frame(minWidth: 280, maxWidth: 380)
                .frame(height: 32)
                .tactileWellPill(palette)

                TactileSegmentedControl(
                    options: HFRuntimeFilter.allCases,
                    selection: Binding(
                        get: { controller.hfFilter },
                        set: { controller.searchHuggingFace(filter: $0, debounceMilliseconds: 0) }
                    ),
                    palette: palette,
                    horizontalPadding: 10,
                    verticalPadding: 4
                ) { $0.rawValue }

                Button {
                    controller.searchHuggingFace(debounceMilliseconds: 0)
                } label: {
                    HStack(spacing: 4) {
                        if controller.isSearchingHF {
                            ProgressView().controlSize(.mini)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                        Text("Search")
                    }
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .tactileRaised(palette, cornerRadius: 999)
                }
                .buttonStyle(.plain)
                .disabled(controller.isSearchingHF)

                Spacer()
            }

            if let hfErr = controller.hfSearchError {
                HStack(spacing: 8) {
                    Image(systemName: "wifi.exclamationmark")
                        .foregroundStyle(palette.coral)
                    Text(hfErr)
                        .font(.caption)
                    Spacer()
                    Button("Retry") {
                        controller.searchHuggingFace(debounceMilliseconds: 0)
                    }
                    .buttonStyle(.plain)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .tactileRaised(palette, cornerRadius: 999)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .tactileWell(palette, cornerRadius: 12)
            }

            ScrollView {
                LazyVStack(spacing: 8) {
                    if filteredHFModels.isEmpty {
                        Text(controller.isSearchingHF
                             ? "Searching Hugging Face Hub…"
                             : "No MLX or GGUF models matched '\(controller.hfSearchQuery)'.")
                            .font(.caption)
                            .foregroundStyle(palette.inkSecondary)
                            .padding(.vertical, 20)
                    } else {
                        ForEach(filteredHFModels) { model in
                            hfModelRow(model)
                        }
                    }
                }
                .padding(8)
            }
            .tactileWell(palette, cornerRadius: 18)
        }
        .onAppear {
            if controller.hfModels.isEmpty && !controller.isSearchingHF {
                controller.searchHuggingFace(debounceMilliseconds: 0)
            }
        }
    }

    private func hfModelRow(_ model: HFHubModel) -> some View {
        let detail = controller.hfRepoDetails[model.id]
        let isLoadingDetail = controller.loadingHFRepoIDs.contains(model.id)
        let selectedQuant = controller.selectedHFQuantByRepo[model.id] ?? detail?.recommendedQuantTag
        let selectedVariant = detail?.ggufVariants.first(where: { $0.quantTag == selectedQuant })
        let effectiveBytes: Int64? = {
            if model.isGGUF {
                return selectedVariant?.totalBytes
            }
            if let total = detail?.totalWeightBytes, total > 0 {
                return total
            }
            return nil
        }()
        let spec = controller.resolvedHFServeSpecifier(for: model)
        let isLive = controller.state.isRunning
            && (controller.activeConfig.model == spec || controller.activeConfig.model == model.id || controller.props?.activeModelName == model.id)
        let pullingStatus: String? = {
            guard controller.activeConfig.model == spec || controller.activeConfig.model == model.id else { return nil }
            if case .pulling(let p) = controller.state {
                return p.percent.map { String(format: "Pulling %.0f%%", $0) } ?? "Pulling…"
            }
            if case .starting = controller.state { return "Loading…" }
            return nil
        }()

        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    TactileCopyableModelName(
                        displayText: model.id,
                        copyValue: model.id,
                        palette: palette,
                        font: .caption.weight(.semibold)
                    ) { copied in
                        controller.copyModelName(copied)
                    }
                    TactileMicroTag(
                        text: model.runtimeBadge,
                        palette: palette,
                        dotColor: model.inferredRuntime == .mlx ? palette.emerald : palette.chartBlue
                    )
                    if model.isGated {
                        TactileMicroTag(text: "GATED", palette: palette, dotColor: palette.amber)
                    }
                }
                HStack(spacing: 8) {
                    Text("↓ \(Formatters.compactCount(model.downloads)) downloads · ♥ \(Formatters.compactCount(model.likes))")
                        .font(.caption2)
                        .foregroundStyle(palette.inkSecondary)
                    if let pipe = model.pipelineTag, !pipe.isEmpty {
                        Text("· \(pipe)")
                            .font(.caption2)
                            .foregroundStyle(palette.inkMuted)
                    }
                }
            }

            Spacer(minLength: 6)

            // GGUF Quantization Tactile Selector (or lazy loader button)
            if model.isGGUF {
                if let variants = detail?.ggufVariants, !variants.isEmpty {
                    let activeTag = selectedQuant ?? variants[0].quantTag
                    let activeVariant = variants.first(where: { $0.quantTag == activeTag }) ?? variants[0]
                    Menu {
                        ForEach(variants) { v in
                            Button {
                                controller.selectedHFQuantByRepo[model.id] = v.quantTag
                            } label: {
                                if v.quantTag == activeTag {
                                    Label(v.menuLabel, systemImage: "checkmark")
                                } else {
                                    Text(v.menuLabel)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(activeVariant.menuLabel)
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(palette.ink)
                                .lineLimit(1)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(palette.coral)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .tactileRaised(palette, cornerRadius: 999)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                } else if isLoadingDetail {
                    ProgressView().controlSize(.mini)
                        .frame(width: 24)
                } else {
                    Button("Quants…") {
                        controller.loadHFRepoDetailIfNeeded(for: model)
                    }
                    .buttonStyle(.plain)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(palette.inkSecondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .tactileRaised(palette, cornerRadius: 999)
                }
            } else if detail == nil && !isLoadingDetail {
                Button("Size") {
                    controller.loadHFRepoDetailIfNeeded(for: model)
                }
                .buttonStyle(.plain)
                .font(.caption2)
                .foregroundStyle(palette.inkMuted)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .tactileRaised(palette, cornerRadius: 999)
            }

            if let bytes = effectiveBytes, bytes > 0 {
                fitTag(sizeGB: Double(bytes) / 1_073_741_824.0)
                Text(Formatters.byteSize(bytes))
                    .font(.caption.monospacedDigit())
                    .frame(width: 60, alignment: .trailing)
            }

            Button {
                if let url = URL(string: "https://huggingface.co/\(model.id)") {
                    NSWorkspace.shared.open(url)
                }
            } label: {
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(palette.inkSecondary)
                    .frame(width: 26, height: 26)
                    .tactileRaised(palette, cornerRadius: 13)
            }
            .buttonStyle(.plain)
            .help("Open \(model.id) on huggingface.co")

            Button(pullingStatus ?? (isLive ? "Running" : "Pull & Serve")) {
                controller.pullAndServeHFModel(model)
            }
            .buttonStyle(.plain)
            .font(.caption.weight(.semibold))
            .foregroundStyle((isLive || pullingStatus != nil) ? palette.obsidianFg : palette.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background {
                if pullingStatus != nil {
                    Capsule().fill(palette.coral)
                } else if isLive {
                    Capsule().fill(palette.obsidianGradient)
                } else {
                    Capsule()
                        .fill(palette.raisedGradient)
                        .overlay(Capsule().stroke(palette.bevelGradient, lineWidth: 0.8))
                }
            }
            .disabled(isLive || controller.state.isBusyTransition)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .tactileRaised(palette, cornerRadius: 16)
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
                let q = controller.studioSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                let visibleLocalModels = controller.localModels.filter { m in
                    q.isEmpty || "\(m.displayName) \(m.path) \(m.runtime)".lowercased().contains(q)
                }

                HStack {
                    Text("Discovered Local Models (\(visibleLocalModels.count))")
                        .font(.subheadline.weight(.bold))
                    Spacer()
                }

                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(visibleLocalModels) { model in
                            let isLive = controller.state.isRunning && controller.activeConfig.model == model.path
                            let isBusy = controller.state.isBusyTransition && controller.activeConfig.model == model.path

                            HStack(spacing: 10) {
                                TactileMicroTag(text: model.runtime, palette: palette, isObsidian: model.runtime == "basert")
                                VStack(alignment: .leading, spacing: 2) {
                                    TactileCopyableModelName(
                                        displayText: model.displayName,
                                        copyValue: model.displayName,
                                        palette: palette,
                                        font: .caption.weight(.semibold)
                                    ) { copied in
                                        controller.copyModelName(copied)
                                    }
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
                                TactileObsidianPillButton(
                                    title: isLive ? "Running" : (isBusy ? "Starting…" : "Serve"),
                                    palette: palette,
                                    isDisabled: isLive || controller.state.isBusyTransition
                                ) {
                                    controller.selectModel(model.path, runtimeOverride: .auto, autoStartOrRestart: true)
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

// MARK: - Tab 6: Parameters & Runtimes

private struct ParametersRuntimesTab: View {
    @ObservedObject var controller: ServiceController
    let palette: TactilePalette

    @State private var portText: String = ""
    @Namespace private var presetSledNamespace

    private var matchingPreset: ServerPreset? {
        let c = controller.draftConfig
        if c.maxBatch == 1 && c.speculate == .off && c.kvBits == .auto && c.pressureHigh == 85 {
            return .codingAgent
        } else if c.maxBatch == 4 && c.speculate == .auto && c.kvBits == .auto && c.pressureHigh == 85 {
            return .balanced
        } else if c.maxBatch == 8 && c.speculate == .auto && c.kvBits == .auto && c.pressureHigh == 85 {
            return .clusterBatch
        }
        return nil
    }

    private var portStringBinding: Binding<String> {
        Binding(
            get: { portText },
            set: { raw in
                let digits = raw.filter(\.isNumber)
                portText = digits
                if let parsed = Int(digits), (1...65535).contains(parsed) {
                    controller.draftConfig.port = parsed
                    controller.saveSettings()
                }
            }
        )
    }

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

                // Parameters Card (100% Soft-Extruded Tactile Controls)
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .center, spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Server Launch Parameters")
                                .font(.subheadline.weight(.bold))
                            Text("Soft-extruded hardware controls for `superfluid serve`")
                                .font(.caption2)
                                .foregroundStyle(palette.inkSecondary)
                        }
                        Spacer()
                        HStack(spacing: 6) {
                            ForEach(ServerPreset.allCases) { preset in
                                TactileSledRow(
                                    isSelected: matchingPreset == preset,
                                    namespace: presetSledNamespace,
                                    sledID: "paramsPresetSled",
                                    palette: palette,
                                    cornerRadius: 12
                                ) {
                                    controller.applyPreset(preset)
                                } content: {
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(preset.title)
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(palette.ink)
                                        Text(preset.subtitle)
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(palette.inkSecondary)
                                    }
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6)
                                }
                            }
                        }
                        .padding(4)
                        .tactileWell(palette, cornerRadius: 16)
                    }

                    Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 12) {
                        GridRow {
                            paramFieldBlock("MODEL / PATH") {
                                TactileRecessedField(
                                    placeholder: "basecompute/Qwen4-35B-A3B:default-q4",
                                    text: $controller.draftConfig.model,
                                    palette: palette
                                )
                                .onChange(of: controller.draftConfig.model) { _, _ in controller.saveSettings() }
                            }
                            paramFieldBlock("RUNTIME") {
                                TactileSegmentedControl(
                                    options: RuntimeChoice.allCases,
                                    selection: $controller.draftConfig.runtime,
                                    palette: palette,
                                    horizontalPadding: 10,
                                    verticalPadding: 5,
                                    expandEqually: true
                                ) { $0.displayName }
                                .onChange(of: controller.draftConfig.runtime) { _, _ in controller.saveSettings() }
                            }
                        }

                        GridRow {
                            paramFieldBlock("HTTP HOST & PORT") {
                                HStack(spacing: 8) {
                                    TactileRecessedField(
                                        placeholder: "127.0.0.1",
                                        text: $controller.draftConfig.host,
                                        palette: palette,
                                        trailingTag: "HOST"
                                    )
                                    .onChange(of: controller.draftConfig.host) { _, _ in controller.saveSettings() }

                                    TactileRecessedField(
                                        placeholder: "8453",
                                        text: portStringBinding,
                                        palette: palette,
                                        width: 124,
                                        trailingTag: "PORT"
                                    )
                                }
                            }
                            paramFieldBlock("CONTEXT (--MAX-CONTEXT)") {
                                TactileRecessedField(
                                    placeholder: "auto",
                                    text: $controller.draftConfig.maxContext,
                                    palette: palette,
                                    trailingTag: "CTX"
                                )
                                .onChange(of: controller.draftConfig.maxContext) { _, _ in controller.saveSettings() }
                            }
                        }

                        GridRow {
                            paramFieldBlock("SPECULATION (--SPECULATE)") {
                                TactileSegmentedControl(
                                    options: SpeculateOption.allCases,
                                    selection: $controller.draftConfig.speculate,
                                    palette: palette,
                                    horizontalPadding: 8,
                                    verticalPadding: 5,
                                    expandEqually: true
                                ) { $0.displayName }
                                .onChange(of: controller.draftConfig.speculate) { _, _ in controller.saveSettings() }
                            }
                            paramFieldBlock("KV BITS (--KV-BITS)") {
                                HStack(spacing: 8) {
                                    TactileSegmentedControl(
                                        options: KVBitsOption.allCases,
                                        selection: $controller.draftConfig.kvBits,
                                        palette: palette,
                                        horizontalPadding: 8,
                                        verticalPadding: 5
                                    ) { $0.displayName }
                                    .onChange(of: controller.draftConfig.kvBits) { _, _ in controller.saveSettings() }

                                    if let eff = controller.props?.effectiveKVPool {
                                        TactileMicroTag(text: "eff \(eff)", palette: palette)
                                    }
                                }
                            }
                        }

                        GridRow {
                            paramFieldBlock("LANES & EVICTION CLIFF") {
                                HStack(spacing: 12) {
                                    HStack(spacing: 6) {
                                        Text("Lanes")
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(palette.inkSecondary)
                                        TactileStepperPill(
                                            value: $controller.draftConfig.maxBatch,
                                            range: 1...64,
                                            palette: palette
                                        )
                                        .onChange(of: controller.draftConfig.maxBatch) { _, _ in controller.saveSettings() }
                                    }

                                    HStack(spacing: 6) {
                                        Text("Cliff")
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(palette.inkSecondary)
                                        TactileStepperPill(
                                            value: $controller.draftConfig.pressureHigh,
                                            range: 50...98,
                                            suffix: "%",
                                            palette: palette
                                        )
                                        .onChange(of: controller.draftConfig.pressureHigh) { _, _ in controller.saveSettings() }
                                    }
                                }
                            }
                            paramFieldBlock("MEMORY & PREFIX PARKING") {
                                HStack(spacing: 14) {
                                    TactileRockerSwitch(
                                        isOn: $controller.draftConfig.osPressure,
                                        palette: palette,
                                        label: "--os-pressure"
                                    )
                                    .onChange(of: controller.draftConfig.osPressure) { _, _ in controller.saveSettings() }

                                    TactileRockerSwitch(
                                        isOn: $controller.draftConfig.park,
                                        palette: palette,
                                        label: "--park"
                                    )
                                    .onChange(of: controller.draftConfig.park) { _, _ in controller.saveSettings() }

                                    TactileRockerSwitch(
                                        isOn: $controller.draftConfig.parkLossy,
                                        palette: palette,
                                        label: "--park-lossy"
                                    )
                                    .onChange(of: controller.draftConfig.parkLossy) { _, _ in controller.saveSettings() }
                                }
                            }
                        }

                        GridRow {
                            paramFieldBlock("MACHINE ROLE") {
                                TactileSegmentedControl(
                                    options: MachineRole.allCases,
                                    selection: Binding(
                                        get: { controller.draftConfig.role },
                                        set: { controller.setMachineRole($0) }
                                    ),
                                    palette: palette,
                                    horizontalPadding: 10,
                                    verticalPadding: 5,
                                    expandEqually: true
                                ) { $0.title }
                            }
                            paramFieldBlock("FLEET LISTEN & DIAL PEERS") {
                                HStack(spacing: 8) {
                                    TactileRecessedField(
                                        placeholder: "0.0.0.0:8454",
                                        text: $controller.draftConfig.fleetListenAddress,
                                        palette: palette,
                                        trailingTag: "LISTEN"
                                    )
                                    .onChange(of: controller.draftConfig.fleetListenAddress) { _, _ in controller.saveSettings() }

                                    TactileRecessedField(
                                        placeholder: "10.0.0.8:8454, …",
                                        text: $controller.draftConfig.fleetDialPeers,
                                        palette: palette,
                                        trailingTag: "PEERS"
                                    )
                                    .onChange(of: controller.draftConfig.fleetDialPeers) { _, _ in controller.saveSettings() }
                                }
                            }
                        }

                        GridRow {
                            paramFieldBlock("API KEY FILE") {
                                TactileRecessedField(
                                    placeholder: "optional path",
                                    text: $controller.draftConfig.apiKeyFile,
                                    palette: palette,
                                    trailingTag: "KEY"
                                )
                                .onChange(of: controller.draftConfig.apiKeyFile) { _, _ in controller.saveSettings() }
                            }
                            paramFieldBlock("EXTRA FLAGS") {
                                TactileRecessedField(
                                    placeholder: "e.g. --drain-timeout 30",
                                    text: $controller.draftConfig.extraFlags,
                                    palette: palette,
                                    trailingTag: "FLAGS"
                                )
                                .onChange(of: controller.draftConfig.extraFlags) { _, _ in controller.saveSettings() }
                            }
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
        .onAppear {
            portText = String(controller.draftConfig.port)
        }
        .onChange(of: controller.draftConfig.port) { _, newValue in
            if Int(portText) != newValue {
                portText = String(newValue)
            }
        }
    }

    private func paramFieldBlock<Content: View>(
        _ label: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                .tracking(0.5)
                .foregroundStyle(palette.inkMuted)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
