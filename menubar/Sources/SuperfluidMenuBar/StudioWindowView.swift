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
                        } else if tab == .models, case .externalOwner = controller.jevGatewayState {
                            Circle()
                                .fill(palette.amber)
                                .frame(width: 6.5, height: 6.5)
                                .shadow(color: palette.amber.opacity(0.75), radius: 3)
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
                helpText: "Refresh Catalog, Runtimes, Local Folders & Gateway"
            ) {
                controller.refreshCatalog(forceRefresh: false)
                controller.refreshRuntimes()
                controller.scanLocalFolders()
                controller.refreshJevData()
                if controller.selectedStudioTab == .models
                    && controller.modelsSubTab == .library
                    && controller.librarySource == .hubCatalog
                    && controller.catalogSourceMode == .huggingFaceHub {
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
            withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                controller.selectedStudioTab = .models
                controller.modelsSubTab = .library
                controller.librarySource = .hubCatalog
            }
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
        case .models:
            ModelsWorkspaceView(controller: controller, palette: palette)
        case .fleet:
            StudioFleetTab(controller: controller, palette: palette)
        case .charts:
            MonitorChartsTab(controller: controller, palette: palette)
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

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            engineColumn
            activeRolesAndGatewayColumn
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

    // MARK: Column 2 — Active Roles Strip, Gateway :8096 & Compact Metal Headroom

    private var activeRolesAndGatewayColumn: some View {
        let assignedCount = ModelRole.allCases.filter { (controller.draftConfig.roleSlots[$0] ?? .unassigned).isAssigned }.count

        return VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text("Active Roles")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(palette.inkSecondary)
                Spacer()
                Button {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        controller.selectedStudioTab = .models
                        controller.modelsSubTab = .roleSlots
                    }
                } label: {
                    TactileMicroTag(text: "\(assignedCount)/\(ModelRole.allCases.count) SLOTS →", palette: palette)
                }
                .buttonStyle(.plain)
                .help("Open Models & Role Slots")
            }

            // Compact Active Roles Strip (click any role pill to jump to Models -> Role Slots with that slot expanded)
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 8) {
                    ForEach(ModelRole.allCases) { role in
                        overviewRolePill(role: role)
                    }
                }
                .padding(.vertical, 2)
                .padding(.horizontal, 1)
            }
            .frame(maxHeight: .infinity)

            // Gateway :8096 Live Health / Takeover Pill
            GatewayStatusPillView(
                controller: controller,
                palette: palette,
                compact: false
            ) {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                    controller.selectedStudioTab = .models
                    controller.modelsSubTab = .roleSlots
                    controller.expandedRoleSlot = .decisions
                }
            }

            // Quick Parameter Capsule Strip
            HStack(spacing: 8) {
                quickParamPill(label: "LANES", value: "\(controller.draftConfig.maxBatch)")
                quickParamPill(label: "SPEC", value: controller.draftConfig.speculate.rawValue.uppercased())
                quickParamPill(label: "KV", value: ((controller.state.isRunning ? controller.props?.effectiveKVPool : nil) ?? controller.draftConfig.kvBits.rawValue).uppercased())
            }

            // Compact Metal Memory Headroom Bar
            MetalHeadroomStripView(controller: controller, palette: palette, compact: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .tactileCard(palette, cornerRadius: 24)
    }

    private func overviewRolePill(role: ModelRole) -> some View {
        let assignment = controller.draftConfig.roleSlots[role] ?? .unassigned
        let isLocalLoaded: Bool = {
            guard controller.state.isRunning, let spec = assignment.localModelSpecifier else { return false }
            return controller.isModelLoaded(spec)
        }()

        let targetLabel: String = {
            if !role.isPhase1Native && !assignment.isAssigned {
                return "Sidecar Contract Ready"
            }
            switch assignment {
            case .remoteAPI(let profileID):
                return controller.remoteAPIProfiles.first(where: { $0.id == profileID })?.name ?? profileID
            case .localSuperfluid(let model, _, _):
                if let slash = model.lastIndex(of: "/") {
                    return String(model[model.index(after: slash)...])
                }
                return model
            case .unassigned:
                return "Unassigned"
            default:
                return assignment.displayModelName
            }
        }()

        let trailingTag: (text: String, dot: Color?) = {
            if !role.isPhase1Native {
                return ("PHASE 2", nil)
            }
            switch assignment {
            case .localSuperfluid(_, _, let residency):
                if isLocalLoaded {
                    return ("LOADED", palette.emerald)
                }
                return (residency == .pinned ? "PINNED" : "ON-DEMAND", residency == .pinned ? palette.chartCyan : palette.inkMuted)
            case .remoteAPI:
                return ("REMOTE", palette.chartPurple)
            case .legacyJev:
                return ("LEGACY", palette.amber)
            case .sidecarAdapter:
                return ("SIDECAR", palette.inkMuted)
            case .unassigned:
                return ("EMPTY", nil)
            }
        }()

        return Button {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                controller.selectedStudioTab = .models
                controller.modelsSubTab = .roleSlots
                controller.expandedRoleSlot = role
            }
        } label: {
            HStack(spacing: 10) {
                RoleSignatureGlyph(role: role, assignment: assignment, palette: palette, size: 28)

                VStack(alignment: .leading, spacing: 1.5) {
                    Text(role.shortTitle)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(role.isPhase1Native ? palette.ink : palette.inkSecondary)
                    Text(targetLabel)
                        .font(.system(size: 10.5, weight: .medium, design: assignment.isAssigned ? .monospaced : .default))
                        .foregroundStyle(assignment.isAssigned ? palette.inkSecondary : palette.inkMuted)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer(minLength: 4)

                TactileMicroTag(text: trailingTag.text, palette: palette, dotColor: trailingTag.dot)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 7.5)
            .background {
                if role.isPhase1Native {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(palette.raisedGradient)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(palette.bevelGradient, lineWidth: 0.9)
                        )
                        .shadow(color: palette.outerHighlight, radius: 4, x: -2, y: -2)
                        .shadow(color: palette.outerShadow, radius: 6, x: 3, y: 4)
                } else {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(palette.wellDeep)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(palette.microTagBorder, style: StrokeStyle(lineWidth: 0.9, dash: [3, 2.5]))
                        )
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .help("Open \(role.title) slot in Models")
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

                quickActionLink(icon: "doc.text", title: "Open superfluid-serve.log") {
                    controller.openInFinder(controller.serveLogURL)
                }
                quickActionLink(icon: "bolt.horizontal.circle", title: "Open jev-gateway.log") {
                    controller.openInFinder(controller.jevGatewayLogURL)
                }
                quickActionLink(icon: "externaldrive", title: "Browse Model Library & Folders") {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        controller.selectedStudioTab = .models
                        controller.modelsSubTab = .library
                        controller.librarySource = .localFolders
                    }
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

// MARK: - Tab 4: Charts (Inference Telemetry & Decisions Replay Cache)

private struct MonitorChartsTab: View {
    @ObservedObject var controller: ServiceController
    let palette: TactilePalette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    TactileSegmentedControl(
                        options: ChartsSubTab.allCases,
                        selection: $controller.chartsSubTab,
                        palette: palette,
                        horizontalPadding: 14,
                        verticalPadding: 6
                    ) { $0.rawValue }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(controller.chartsSubTab == .inference
                             ? "Inference Telemetry"
                             : "Decisions & Replay Cache")
                            .font(.subheadline.weight(.bold))
                        Text(controller.chartsSubTab == .inference
                             ? "Mach VM stats, ps worker RSS, and Superfluid /slots & /metrics"
                             : "JEV :8096 SHA-256 replay cache hit ratio, avoided spend, and decision outcomes")
                            .font(.caption2)
                            .foregroundStyle(palette.inkSecondary)
                            .lineLimit(1)
                    }

                    Spacer()

                    if controller.chartsSubTab == .inference {
                        TactileSegmentedControl(
                            options: ChartTimeRange.allCases,
                            selection: $controller.selectedChartRange,
                            palette: palette,
                            horizontalPadding: 12,
                            verticalPadding: 5
                        ) { $0.rawValue }
                    } else {
                        Button {
                            controller.refreshJevData()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 10.5))
                                Text("Refresh")
                                    .font(.caption.weight(.semibold))
                            }
                            .foregroundStyle(palette.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .tactileRaised(palette, cornerRadius: 999)
                        }
                        .buttonStyle(.plain)
                    }
                }

                if controller.chartsSubTab == .inference {
                    kpiStrip

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                        memoryChartCard
                        kvOccupancyChartCard
                        throughputChartCard
                        tokenActivityChartCard
                    }
                } else {
                    DecisionsChartsView(controller: controller, palette: palette)
                }
            }
            .padding(6)
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.85), value: controller.chartsSubTab)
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

// MARK: - Tab 5: Parameters & Runtimes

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
