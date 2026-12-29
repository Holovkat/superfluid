import AppKit
import Charts
import SuperfluidMenuBarCore
import SwiftUI

struct StudioWindowView: View {
    @ObservedObject var controller: ServiceController
    @Environment(\.colorScheme) private var systemColorScheme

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
                controller.selectedStudioTab = .overview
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

                Picker("Family", selection: $selectedFamily) {
                    ForEach(families, id: \.self) { fam in Text(fam).tag(fam) }
                }
                .labelsHidden()
                .frame(width: 118)

                Toggle("Metal-ready", isOn: $onlyMetalCompatible).toggleStyle(.checkbox).font(.caption)
                Toggle("Hide drafters", isOn: $hideSpeculators).toggleStyle(.checkbox).font(.caption)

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

            // GGUF Quantization Picker (or lazy loader button)
            if model.isGGUF {
                if let variants = detail?.ggufVariants, !variants.isEmpty {
                    Picker(
                        "Quant",
                        selection: Binding(
                            get: { selectedQuant ?? variants[0].quantTag },
                            set: { controller.selectedHFQuantByRepo[model.id] = $0 }
                        )
                    ) {
                        ForEach(variants) { v in
                            Text(v.menuLabel).tag(v.quantTag)
                        }
                    }
                    .labelsHidden()
                    .controlSize(.small)
                    .frame(width: 172)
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
