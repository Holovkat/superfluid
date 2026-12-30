import AppKit
import Charts
import SuperfluidMenuBarCore
import SwiftUI

// MARK: - Distinct Role & Backend Tactile Visual Signatures

/// Tactile visual glyph that makes every role & backend mode unmistakably legible at a glance:
/// - Local Inference: solid cyan/indigo core pip
/// - Local Decision (Superfluid): warm amber/emerald split signal pip
/// - Remote Decision API: hollow orbital/cloud ring glyph
/// - Vision / STT (BaseRT): local modality badge pip
/// - TTS / Image (Phase 2): machined recessed slot icon
struct RoleSignatureGlyph: View {
    let role: ModelRole
    let assignment: RoleAssignment
    let palette: TactilePalette
    var size: CGFloat = 28

    var body: some View {
        ZStack {
            switch role {
            case .inference:
                localInferenceGlyph
            case .decisions:
                decisionGlyph
            case .vision, .stt:
                localModalityGlyph
            case .tts, .image:
                phase2ContractGlyph
            }
        }
        .frame(width: size, height: size)
    }

    private var localInferenceGlyph: some View {
        ZStack {
            Circle()
                .fill(palette.raisedGradient)
                .overlay(Circle().stroke(palette.bevelGradient, lineWidth: 0.9))
                .shadow(color: palette.outerHighlight, radius: 3, x: -1.5, y: -1.5)
                .shadow(color: palette.outerShadow, radius: 4, x: 2, y: 2.5)

            Circle()
                .fill(
                    LinearGradient(
                        colors: [palette.chartCyan, palette.chartBlue],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size * 0.46, height: size * 0.46)
                .shadow(color: palette.chartCyan.opacity(0.55), radius: 3.5)

            Circle()
                .fill(Color.white.opacity(0.45))
                .frame(width: size * 0.14, height: size * 0.14)
                .offset(x: -size * 0.09, y: -size * 0.09)
        }
    }

    @ViewBuilder
    private var decisionGlyph: some View {
        if assignment.isRemoteAPI {
            // Hollow orbital/cloud ring glyph — completely distinct from solid local pips
            ZStack {
                Circle()
                    .fill(palette.well)
                    .overlay(
                        Circle()
                            .stroke(palette.chartPurple.opacity(0.28), lineWidth: 1)
                    )

                Circle()
                    .stroke(
                        LinearGradient(
                            colors: [palette.chartPurple, palette.opticalIce],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        style: StrokeStyle(lineWidth: 2.0, lineCap: .round)
                    )
                    .frame(width: size * 0.56, height: size * 0.56)

                // Orbital satellite pip on perimeter
                Circle()
                    .fill(palette.opticalIce)
                    .frame(width: size * 0.18, height: size * 0.18)
                    .shadow(color: palette.opticalIce.opacity(0.7), radius: 2.5)
                    .offset(x: size * 0.24, y: -size * 0.18)
            }
        } else if assignment.isLocal {
            // Warm amber/emerald split signal pip
            ZStack {
                Circle()
                    .fill(palette.raisedGradient)
                    .overlay(Circle().stroke(palette.bevelGradient, lineWidth: 0.9))
                    .shadow(color: palette.outerHighlight, radius: 3, x: -1.5, y: -1.5)
                    .shadow(color: palette.outerShadow, radius: 4, x: 2, y: 2.5)

                HStack(spacing: 0) {
                    Rectangle().fill(palette.amber)
                    Rectangle().fill(palette.emerald)
                }
                .frame(width: size * 0.48, height: size * 0.48)
                .clipShape(Circle())
                .overlay(
                    Rectangle()
                        .fill(palette.surface.opacity(0.85))
                        .frame(width: 1.2)
                )
                .shadow(color: palette.emerald.opacity(0.45), radius: 3)
            }
        } else if assignment.isLegacyJev {
            ZStack {
                Circle()
                    .fill(palette.raisedGradient)
                    .overlay(Circle().stroke(palette.amber.opacity(0.45), lineWidth: 1))
                Image(systemName: "bolt.horizontal")
                    .font(.system(size: size * 0.36, weight: .semibold))
                    .foregroundStyle(palette.amber)
            }
        } else {
            ZStack {
                Circle()
                    .fill(palette.well)
                    .overlay(Circle().stroke(palette.microTagBorder, style: StrokeStyle(lineWidth: 1, dash: [3, 2.5])))
                Image(systemName: role.icon)
                    .font(.system(size: size * 0.36, weight: .medium))
                    .foregroundStyle(palette.inkMuted)
            }
        }
    }

    private var localModalityGlyph: some View {
        let accent = role == .vision ? palette.chartCyan : palette.emerald
        return ZStack {
            RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                .fill(assignment.isAssigned ? AnyShapeStyle(palette.raisedGradient) : AnyShapeStyle(palette.well))
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                        .stroke(assignment.isAssigned ? palette.bevelGradient : LinearGradient(colors: [palette.microTagBorder], startPoint: .top, endPoint: .bottom), lineWidth: 0.9)
                )
            Image(systemName: role.icon)
                .font(.system(size: size * 0.40, weight: .semibold))
                .foregroundStyle(assignment.isAssigned ? accent : palette.inkMuted)
        }
    }

    private var phase2ContractGlyph: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                .fill(palette.wellDeep)
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                        .stroke(palette.microTagBorder, style: StrokeStyle(lineWidth: 1, dash: [3, 2.5]))
                )
            Image(systemName: role.icon)
                .font(.system(size: size * 0.38, weight: .medium))
                .foregroundStyle(palette.inkMuted)
        }
    }
}

/// Compact inline Decision backend pip for tight strips (Overview & MenuBar Popover).
struct DecisionBackendPip: View {
    let isRemoteAPI: Bool
    let isAssigned: Bool
    let palette: TactilePalette
    var size: CGFloat = 12

    var body: some View {
        if !isAssigned {
            Circle()
                .stroke(palette.inkMuted.opacity(0.6), style: StrokeStyle(lineWidth: 1.2, dash: [2, 2]))
                .frame(width: size, height: size)
        } else if isRemoteAPI {
            ZStack {
                Circle()
                    .stroke(
                        LinearGradient(
                            colors: [palette.chartPurple, palette.opticalIce],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.8
                    )
                    .frame(width: size, height: size)
                Circle()
                    .fill(palette.opticalIce)
                    .frame(width: size * 0.32, height: size * 0.32)
                    .offset(x: size * 0.34, y: -size * 0.28)
            }
        } else {
            HStack(spacing: 0) {
                Rectangle().fill(palette.amber)
                Rectangle().fill(palette.emerald)
            }
            .frame(width: size, height: size)
            .clipShape(Circle())
            .shadow(color: palette.emerald.opacity(0.45), radius: 2.5)
        }
    }
}

// MARK: - Gateway :8096 Live Health & Takeover Pill (Reusable)

struct GatewayStatusPillView: View {
    @ObservedObject var controller: ServiceController
    let palette: TactilePalette
    var compact: Bool = false
    var onTapOpenDecisions: (() -> Void)? = nil

    var body: some View {
        let state = controller.jevGatewayState
        let dotColor: Color = {
            switch state {
            case .runningManaged: palette.emerald
            case .externalOwner: palette.amber
            case .starting: palette.amber
            case .failed: palette.coral
            case .stopped: palette.inkMuted
            }
        }()

        HStack(spacing: 8) {
            Button {
                onTapOpenDecisions?()
            } label: {
                HStack(spacing: 7) {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 7, height: 7)
                        .shadow(color: dotColor.opacity(0.65), radius: 3)

                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 5) {
                            Text("GATEWAY :8096")
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(palette.ink)
                            Text(stateLabel(state))
                                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(dotColor)
                        }
                        if !compact {
                            Text(subtitleText)
                                .font(.system(size: 10))
                                .foregroundStyle(palette.inkSecondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer(minLength: 4)

            if let stats = controller.decisionCacheStats, stats.totalRequests > 0 {
                TactileMicroTag(
                    text: String(format: "%.0f%% HIT", stats.hitRatePercent),
                    palette: palette,
                    dotColor: palette.emerald
                )
            }

            if case .externalOwner = state {
                Button("Take Over") {
                    controller.takeOverJevGateway()
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(palette.obsidianFg)
                .padding(.horizontal, 10)
                .padding(.vertical, 4.5)
                .background(
                    Capsule(style: .continuous)
                        .fill(palette.obsidianGradient)
                )
            } else if case .stopped = state {
                Button("Start") {
                    controller.startJevGateway()
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(palette.ink)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .tactileRaised(palette, cornerRadius: 999)
            } else if case .failed = state {
                Button("Retry") {
                    controller.restartJevGateway()
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(palette.coral)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .tactileRaised(palette, cornerRadius: 999)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, compact ? 7 : 9)
        .tactileWell(palette, cornerRadius: 15)
    }

    private func stateLabel(_ state: DecisionGatewayOwnerState) -> String {
        switch state {
        case .runningManaged(let pid): "MANAGED · \(pid)"
        case .externalOwner(let pid): pid.map { "EXTERNAL · \($0)" } ?? "EXTERNAL"
        case .starting: "STARTING"
        case .stopped: "STOPPED"
        case .failed: "ERROR"
        }
    }

    private var subtitleText: String {
        let backend = controller.activeDecisionSummary
        if controller.isDecisionUsingRemoteAPI {
            return "Remote API · \(backend)"
        }
        return "Local · \(backend)"
    }
}

// MARK: - Live Metal Memory Headroom Strip (Full & Compact)

struct MetalHeadroomStripView: View {
    @ObservedObject var controller: ServiceController
    let palette: TactilePalette
    var compact: Bool = false

    var body: some View {
        let headroom = controller.metalHeadroom
        let pinnedFrac = min(max(headroom.pinnedFraction, 0), 1.0)
        let budgetFracOfRAM = min(max(headroom.gpuBudgetGB / max(headroom.physicalMemoryGB, 1), 0.1), 0.95)
        let sysFrac = min(max(headroom.systemUsedFraction, 0), 1.0)

        VStack(alignment: .leading, spacing: compact ? 6 : 10) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(compact ? "METAL HEADROOM" : "Metal Memory Headroom")
                            .font(compact
                                ? .system(size: 9.5, weight: .bold, design: .monospaced)
                                : .system(size: 12.5, weight: .bold))
                            .foregroundStyle(compact ? palette.inkSecondary : palette.ink)

                        TactileMicroTag(
                            text: headroom.isOverBudget ? "OVER BUDGET" : String(format: "%.1f GB FREE", headroom.availableHeadroomGB),
                            palette: palette,
                            dotColor: headroom.isOverBudget ? palette.coral : palette.emerald
                        )
                    }
                    if !compact {
                        Text(String(
                            format: "Pinned slots ~%.1f GB of %.1f GB Metal GPU budget · System RAM %.1f / %.0f GB",
                            headroom.estimatedPinnedModelsGB,
                            headroom.gpuBudgetGB,
                            headroom.systemUsedGB,
                            headroom.physicalMemoryGB
                        ))
                        .font(.system(size: 10.5))
                        .foregroundStyle(palette.inkSecondary)
                    }
                }

                Spacer(minLength: 8)

                if compact {
                    Text(String(format: "%.1f / %.1f GB", headroom.estimatedPinnedModelsGB, headroom.gpuBudgetGB))
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced).monospacedDigit())
                        .foregroundStyle(headroom.isOverBudget ? palette.coral : palette.ink)
                } else {
                    HStack(spacing: 8) {
                        VStack(alignment: .trailing, spacing: 1) {
                            Text("IDLE TIMEOUT")
                                .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(palette.inkMuted)
                            Text("On-Demand auto-unload")
                                .font(.system(size: 9.5))
                                .foregroundStyle(palette.inkSecondary)
                        }

                        TactileStepperPill(
                            value: Binding(
                                get: { controller.draftConfig.idleTimeoutSeconds },
                                set: { controller.setIdleTimeoutSeconds($0) }
                            ),
                            range: 0...3600,
                            step: 60,
                            suffix: "s",
                            palette: palette
                        )
                    }
                }
            }

            // Dual-layer recessed headroom groove: pinned budget fill + system RAM cliff marker
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(
                            palette.well
                                .shadow(.inner(color: palette.innerShadowDark, radius: 2.5, x: 1.5, y: 1.5))
                                .shadow(.inner(color: palette.innerShadowLight, radius: 2.5, x: -1.5, y: -1.5))
                        )

                    // Subtle system RAM footprint backdrop
                    Capsule(style: .continuous)
                        .fill(palette.inkSecondary.opacity(palette.isDark ? 0.16 : 0.12))
                        .frame(width: max(sysFrac > 0 ? 6 : 0, geo.size.width * sysFrac))

                    // Pinned local models footprint relative to GPU budget
                    Capsule(style: .continuous)
                        .fill(
                            headroom.isOverBudget
                                ? AnyShapeStyle(palette.coral)
                                : AnyShapeStyle(
                                    LinearGradient(
                                        colors: [palette.chartCyan, palette.chartBlue],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                        )
                        .frame(width: max(pinnedFrac > 0 ? 8 : 0, geo.size.width * min(pinnedFrac * budgetFracOfRAM, 1.0)))

                    // Metal GPU budget cliff indicator
                    Rectangle()
                        .fill(palette.amber)
                        .frame(width: 2)
                        .offset(x: geo.size.width * budgetFracOfRAM - 1)
                }
            }
            .frame(height: compact ? 8 : 10)

            if !compact {
                // Per-slot footprint pills + read-only Fleet node placement chips
                let localSlots = assignedLocalRoleFootprints()
                if !localSlots.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(localSlots, id: \.role) { item in
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(item.residency == .pinned ? palette.chartCyan : palette.inkMuted)
                                        .frame(width: 6, height: 6)
                                    Text(item.role.shortTitle.uppercased())
                                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                                        .foregroundStyle(palette.inkSecondary)
                                    Text(shortSpecifierName(item.model))
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundStyle(palette.ink)
                                        .lineLimit(1)
                                    Text(String(format: "~%.1fG", item.estimatedGB))
                                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced).monospacedDigit())
                                        .foregroundStyle(item.residency == .pinned ? palette.chartBlue : palette.inkMuted)
                                    if !item.fleetNodes.isEmpty {
                                        TactileMicroTag(
                                            text: "FLEET: \(item.fleetNodes.joined(separator: ", "))",
                                            palette: palette,
                                            dotColor: palette.opticalIce
                                        )
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .tactileRaised(palette, cornerRadius: 999)
                            }
                        }
                        .padding(.vertical, 2)
                        .padding(.horizontal, 1)
                    }
                }
            }
        }
        .padding(compact ? 10 : 14)
        .background {
            if compact {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(palette.well)
            }
        }
        .modifier(OptionalTactileCardModifier(enabled: !compact, palette: palette, cornerRadius: 20))
    }

    private struct LocalSlotFootprint {
        let role: ModelRole
        let model: String
        let residency: SlotResidency
        let estimatedGB: Double
        let fleetNodes: [String]
    }

    private func assignedLocalRoleFootprints() -> [LocalSlotFootprint] {
        var knownSizes: [String: UInt64] = [:]
        for item in controller.catalogResponse.downloaded where item.size > 0 {
            knownSizes[item.id] = UInt64(item.size)
        }
        for local in controller.localModels where local.sizeBytes > 0 {
            knownSizes[local.path] = UInt64(local.sizeBytes)
        }

        return ModelRole.allCases.compactMap { role in
            guard case .localSuperfluid(let model, _, let residency) = controller.draftConfig.roleSlots[role],
                  !model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return nil
            }
            let bytes = MetalMemoryHeadroom.estimatedModelFootprintBytes(
                for: model,
                knownSizeBytes: knownSizes[model]
            )
            let gb = Double(bytes) / (1024.0 * 1024.0 * 1024.0)
            return LocalSlotFootprint(
                role: role,
                model: model,
                residency: residency,
                estimatedGB: gb,
                fleetNodes: controller.fleetNodeNames(serving: model)
            )
        }
    }
}

private struct OptionalTactileCardModifier: ViewModifier {
    let enabled: Bool
    let palette: TactilePalette
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        if enabled {
            content.tactileCard(palette, cornerRadius: cornerRadius)
        } else {
            content
        }
    }
}

// MARK: - Models Tab Workspace (Role Slots | Library)

struct ModelsWorkspaceView: View {
    @ObservedObject var controller: ServiceController
    let palette: TactilePalette

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Top Sliding Selector: Role Slots | Library
            HStack(spacing: 12) {
                TactileSegmentedControl(
                    options: ModelsSubTab.allCases,
                    selection: $controller.modelsSubTab,
                    palette: palette,
                    horizontalPadding: 14,
                    verticalPadding: 6
                ) { $0.rawValue }

                if controller.modelsSubTab == .library {
                    TactileSegmentedControl(
                        options: LibrarySource.allCases,
                        selection: $controller.librarySource,
                        palette: palette,
                        horizontalPadding: 11,
                        verticalPadding: 5.5
                    ) { $0.rawValue }
                    .transition(.opacity.combined(with: .move(edge: .leading)))
                }

                Spacer(minLength: 8)

                GatewayStatusPillView(
                    controller: controller,
                    palette: palette,
                    compact: true
                ) {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        controller.modelsSubTab = .roleSlots
                        controller.expandedRoleSlot = .decisions
                    }
                }
                .fixedSize(horizontal: true, vertical: false)
            }
            .animation(.spring(response: 0.34, dampingFraction: 0.84), value: controller.modelsSubTab)

            if controller.modelsSubTab == .roleSlots {
                RoleSlotsBoardView(controller: controller, palette: palette)
                    .transition(.opacity)
            } else {
                ModelsLibraryView(controller: controller, palette: palette)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .animation(.spring(response: 0.32, dampingFraction: 0.85), value: controller.modelsSubTab)
        .animation(.spring(response: 0.32, dampingFraction: 0.85), value: controller.librarySource)
    }
}

// MARK: - Role Slots Board (6 Tactile Role Cards + Inline Decisions Bay)

private enum DecisionBackendMode: String, CaseIterable, Identifiable, Hashable {
    case superfluidLocal = "Superfluid Local"
    case remoteAPI = "Remote API"
    case legacy = "Legacy"

    var id: String { rawValue }
}

private struct RoleSlotsBoardView: View {
    @ObservedObject var controller: ServiceController
    let palette: TactilePalette

    @State private var decisionMode: DecisionBackendMode = .superfluidLocal
    @State private var customDecisionLocalInput: String = ""
    @State private var customLegacyInput: String = ""

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 14) {
                MetalHeadroomStripView(controller: controller, palette: palette, compact: false)

                VStack(spacing: 12) {
                    ForEach(ModelRole.allCases) { role in
                        roleSlotCard(for: role)
                    }
                }
            }
            .padding(4)
        }
        .onAppear {
            syncDecisionModeFromController()
        }
        .onChange(of: controller.draftConfig.roleSlots[.decisions]) { _, _ in
            syncDecisionModeFromController()
        }
    }

    private func syncDecisionModeFromController() {
        let slot = controller.draftConfig.roleSlots[.decisions] ?? .unassigned
        switch slot {
        case .localSuperfluid:
            decisionMode = .superfluidLocal
        case .remoteAPI:
            decisionMode = .remoteAPI
        case .legacyJev:
            decisionMode = .legacy
        case .unassigned, .sidecarAdapter:
            if controller.isDecisionUsingRemoteAPI {
                decisionMode = .remoteAPI
            } else if !controller.jevSettings.selectedBackend.isEmpty && !controller.jevSettings.selectedBackend.hasPrefix("superfluid:") {
                decisionMode = .legacy
            } else {
                decisionMode = .superfluidLocal
            }
        }
    }

    @ViewBuilder
    private func roleSlotCard(for role: ModelRole) -> some View {
        let assignment = controller.draftConfig.roleSlots[role] ?? .unassigned
        let isExpanded = controller.expandedRoleSlot == role

        if !role.isPhase1Native {
            phase2RecessedSlotCard(role: role, assignment: assignment)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                // Header Row
                HStack(spacing: 12) {
                    Button {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                            controller.expandedRoleSlot = isExpanded ? nil : role
                        }
                    } label: {
                        HStack(spacing: 11) {
                            RoleSignatureGlyph(role: role, assignment: assignment, palette: palette, size: 34)

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 7) {
                                    Text(role.title)
                                        .font(.system(size: 13.5, weight: .bold))
                                        .foregroundStyle(palette.ink)

                                    roleOriginBadges(role: role, assignment: assignment)
                                }

                                HStack(spacing: 6) {
                                    if case .localSuperfluid(let model, _, _) = assignment, !model.isEmpty {
                                        TactileCopyableModelName(
                                            displayText: model,
                                            copyValue: model,
                                            palette: palette,
                                            font: .system(size: 11.5, weight: .medium, design: .monospaced)
                                        ) { copied in
                                            controller.copyModelName(copied)
                                        }
                                    } else {
                                        Text(resolvedAssignmentDisplayTitle(role: role, assignment: assignment))
                                            .font(.system(size: 11.5, weight: .medium, design: assignment.isAssigned ? .monospaced : .default))
                                            .foregroundStyle(assignment.isAssigned ? palette.ink : palette.inkMuted)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                    }

                                    // Read-only Fleet node placement badges
                                    if let localSpec = assignment.localModelSpecifier {
                                        let nodes = controller.fleetNodeNames(serving: localSpec)
                                        if !nodes.isEmpty {
                                            ForEach(nodes, id: \.self) { nodeName in
                                                TactileMicroTag(text: "NODE \(nodeName)", palette: palette, dotColor: palette.opticalIce)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Spacer(minLength: 8)

                    // Trailing slot controls: residency sliding pill, live Load/Unload, clear, expand chevron
                    HStack(spacing: 8) {
                        if case .localSuperfluid(let model, _, let residency) = assignment, !model.isEmpty {
                            TactileSegmentedControl(
                                options: SlotResidency.allCases,
                                selection: Binding(
                                    get: { residency },
                                    set: { controller.setSlotResidency($0, for: role) }
                                ),
                                palette: palette,
                                horizontalPadding: 9,
                                verticalPadding: 4
                            ) { $0.displayName }

                            if controller.state.isRunning {
                                let loaded = controller.isModelLoaded(model)
                                Button {
                                    if loaded {
                                        controller.unloadLocalSlot(role)
                                    } else {
                                        controller.loadLocalSlot(role)
                                    }
                                } label: {
                                    HStack(spacing: 4) {
                                        Circle()
                                            .fill(loaded ? palette.emerald : palette.inkMuted)
                                            .frame(width: 5.5, height: 5.5)
                                        Text(loaded ? "Unload" : "Load")
                                            .font(.system(size: 10.5, weight: .semibold))
                                            .foregroundStyle(loaded ? palette.inkSecondary : palette.ink)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .tactileRaised(palette, cornerRadius: 999)
                                }
                                .buttonStyle(.plain)
                                .help(loaded ? "Unload \(model) from Metal GPU memory" : "Load \(model) into Metal GPU memory")
                            }
                        }

                        if role != .inference && assignment.isAssigned {
                            TactileCircularKnob(
                                systemImage: "xmark",
                                palette: palette,
                                size: 26,
                                iconSize: 9.5,
                                style: .standard,
                                helpText: "Clear \(role.title) slot"
                            ) {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.84)) {
                                    controller.clearRoleSlot(role)
                                }
                            }
                        }

                        Button {
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                                controller.expandedRoleSlot = isExpanded ? nil : role
                            }
                        } label: {
                            Image(systemName: "chevron.down")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(isExpanded ? palette.coral : palette.inkSecondary)
                                .rotationEffect(.degrees(isExpanded ? 180 : 0))
                                .frame(width: 28, height: 28)
                                .tactileRaised(palette, cornerRadius: 14)
                        }
                        .buttonStyle(.plain)
                        .help(isExpanded ? "Collapse \(role.title)" : "Configure \(role.title)")
                    }
                }
                .padding(.horizontal, 15)
                .padding(.vertical, 12)

                if isExpanded {
                    Divider()
                        .overlay(palette.divider)
                        .padding(.horizontal, 14)

                    if role == .decisions {
                        decisionsInlineConfigBay
                            .padding(14)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    } else {
                        localSlotQuickAssignBay(role: role, assignment: assignment)
                            .padding(14)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
            }
            .tactileCard(palette, cornerRadius: 20)
        }
    }

    @ViewBuilder
    private func roleOriginBadges(role: ModelRole, assignment: RoleAssignment) -> some View {
        switch assignment {
        case .localSuperfluid(let model, let runtime, _):
            let inferredRT = runtime == .auto ? SuperfluidCLI.inferRuntime(for: model) : runtime.rawValue
            let loaded = controller.state.isRunning && controller.isModelLoaded(model)

            if role == .decisions {
                TactileMicroTag(text: "LOCAL · SUPERFLUID", palette: palette, dotColor: palette.amber)
                TactileMicroTag(
                    text: loaded ? "LOADED" : "IDLE",
                    palette: palette,
                    dotColor: loaded ? palette.emerald : palette.inkMuted
                )
            } else if role == .vision || role == .stt {
                TactileMicroTag(text: "\(role.shortTitle.uppercased()) · \(inferredRT.uppercased())", palette: palette, dotColor: palette.chartCyan)
                if controller.state.isRunning {
                    TactileMicroTag(text: loaded ? "LOADED" : "IDLE", palette: palette, dotColor: loaded ? palette.emerald : palette.inkMuted)
                }
            } else {
                TactileMicroTag(text: inferredRT.uppercased(), palette: palette, isObsidian: loaded)
                if controller.state.isRunning {
                    TactileMicroTag(text: loaded ? "LOADED" : "IDLE", palette: palette, dotColor: loaded ? palette.emerald : palette.inkMuted)
                }
            }

        case .remoteAPI(let profileID):
            let profile = controller.remoteAPIProfiles.first(where: { $0.id == profileID })
            TactileMicroTag(text: "REMOTE API", palette: palette, dotColor: palette.chartPurple)
            if let host = profile?.hostDisplay, !host.isEmpty {
                TactileMicroTag(text: host, palette: palette)
            }
            if let rateText = rateCardBadgeText(for: profile) {
                TactileMicroTag(text: rateText, palette: palette, dotColor: palette.opticalIce)
            }

        case .legacyJev(let backendID):
            TactileMicroTag(text: "LEGACY · \(backendID)", palette: palette, dotColor: palette.amber)

        case .sidecarAdapter(let name, _):
            TactileMicroTag(text: name.isEmpty ? "SIDECAR" : name, palette: palette, dotColor: palette.inkMuted)

        case .unassigned:
            TactileMicroTag(text: "UNASSIGNED", palette: palette)
        }
    }

    private func resolvedAssignmentDisplayTitle(role: ModelRole, assignment: RoleAssignment) -> String {
        switch assignment {
        case .remoteAPI(let profileID):
            if let profile = controller.remoteAPIProfiles.first(where: { $0.id == profileID }) {
                return profile.model.isEmpty ? profile.name : "\(profile.name) · \(profile.model)"
            }
            return profileID
        case .unassigned:
            return role.suggestedRuntimeHint
        default:
            return assignment.displayModelName
        }
    }

    private func rateCardBadgeText(for profile: RemoteAPIProfile?) -> String? {
        guard let profile else { return nil }
        let card = controller.modelRateCards[profile.model]
            ?? controller.modelRateCards[profile.id]
            ?? controller.modelRateCards[profile.name]
        guard let card, (card.inputPerMillion > 0 || card.outputPerMillion > 0) else {
            return nil
        }
        return String(format: "$%.2f / $%.2f per 1M", card.inputPerMillion, card.outputPerMillion)
    }

    // MARK: Phase 2 Machined Recessed Slot Card (TTS / Image)

    private func phase2RecessedSlotCard(role: ModelRole, assignment: RoleAssignment) -> some View {
        HStack(spacing: 12) {
            RoleSignatureGlyph(role: role, assignment: assignment, palette: palette, size: 32)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 7) {
                    Text(role.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.inkSecondary)
                    TactileMicroTag(text: "PHASE 2", palette: palette)
                }

                if case .sidecarAdapter(let name, let endpoint) = assignment, assignment.isAssigned {
                    Text("\(name.isEmpty ? "Sidecar" : name) · \(endpoint)")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(palette.inkSecondary)
                        .lineLimit(1)
                } else {
                    Text("Sidecar / Adapter Contract Ready — \(role.suggestedRuntimeHint)")
                        .font(.system(size: 11))
                        .foregroundStyle(palette.inkMuted)
                }
            }

            Spacer()

            HStack(spacing: 5) {
                Circle()
                    .stroke(palette.inkMuted.opacity(0.6), style: StrokeStyle(lineWidth: 1.1, dash: [2, 2]))
                    .frame(width: 7, height: 7)
                Text("SIDECAR / ADAPTER CONTRACT READY")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundStyle(palette.inkMuted)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule(style: .continuous)
                    .stroke(palette.microTagBorder, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            )
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 12)
        .tactileWellDeep(palette, cornerRadius: 18)
    }

    // MARK: Local Slot Quick-Assign Bay (Inference, Vision, STT)

    private func localSlotQuickAssignBay(role: ModelRole, assignment: RoleAssignment) -> some View {
        let candidates = availableLocalModelChoices()
        let activeSpec = assignment.localModelSpecifier ?? ""

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Assign an installed model to \(role.title)")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(palette.inkSecondary)
                Spacer()
                Button("Open Library →") {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                        controller.modelsSubTab = .library
                    }
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(palette.coral)
            }

            if candidates.isEmpty {
                Text("No local or downloaded models found yet. Switch to Library to pull from Hub Catalog or add local folders.")
                    .font(.caption)
                    .foregroundStyle(palette.inkMuted)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .tactileWell(palette, cornerRadius: 14)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 8)], spacing: 8) {
                    ForEach(candidates, id: \.specifier) { item in
                        let isAssigned = !activeSpec.isEmpty && (activeSpec == item.specifier || activeSpec == item.title)
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.84)) {
                                controller.assignLocalModel(item.specifier, to: role, runtime: .auto)
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(isAssigned ? AnyShapeStyle(palette.obsidianGradient) : AnyShapeStyle(palette.well))
                                    .frame(width: 16, height: 16)
                                    .overlay {
                                        if isAssigned {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 8.5, weight: .bold))
                                                .foregroundStyle(palette.obsidianFg)
                                        }
                                    }

                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.title)
                                        .font(.system(size: 11, weight: isAssigned ? .bold : .medium))
                                        .foregroundStyle(palette.ink)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Text("\(item.runtime) · \(item.sizeText)")
                                        .font(.system(size: 9.5, design: .monospaced))
                                        .foregroundStyle(palette.inkSecondary)
                                }
                                Spacer(minLength: 4)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .tactileRaised(palette, cornerRadius: 13)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(8)
                .tactileWell(palette, cornerRadius: 16)
            }
        }
    }

    // MARK: Inline Decisions Configuration Bay

    private var decisionsInlineConfigBay: some View {
        VStack(alignment: .leading, spacing: 14) {
            // 1. Single-Owner :8096 Banner if External Owner (or Gateway Controls)
            if case .externalOwner(let extPID) = controller.jevGatewayState {
                HStack(spacing: 12) {
                    Image(systemName: "exclamationmark.shield.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(palette.amber)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("External process owns Decision Gateway :8096\(extPID.map { " (PID \($0))" } ?? "")")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(palette.ink)
                        Text("Superfluid did not spawn a conflicting gateway so SQLite and :8096 stay safe. Take over to manage lifecycle directly from Studio.")
                            .font(.system(size: 10.5))
                            .foregroundStyle(palette.inkSecondary)
                    }

                    Spacer()

                    TactileObsidianPillButton(
                        title: "Take Over Gateway",
                        systemImage: "arrow.triangle.2.circlepath",
                        palette: palette
                    ) {
                        controller.takeOverJevGateway()
                    }
                }
                .padding(12)
                .tactileWell(palette, cornerRadius: 16)
            }

            if let err = controller.decisionError, !err.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(palette.coral)
                    Text(err)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.ink)
                        .lineLimit(2)
                    Spacer()
                    Button("Dismiss") {
                        controller.decisionError = nil
                    }
                    .buttonStyle(.plain)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.inkSecondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .tactileWell(palette, cornerRadius: 12)
            }

            // 2. Sliding Backend Mode Selector + Target Picker Pills
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Text("DECISION BACKEND")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(palette.inkMuted)

                    TactileSegmentedControl(
                        options: DecisionBackendMode.allCases,
                        selection: $decisionMode,
                        palette: palette,
                        horizontalPadding: 11,
                        verticalPadding: 4.5
                    ) { $0.rawValue }

                    Spacer()

                    Button {
                        controller.openInFinder(controller.jevGatewayLogURL)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "doc.text")
                                .font(.system(size: 10))
                            Text("Gateway Log")
                                .font(.system(size: 10.5, weight: .medium))
                        }
                        .foregroundStyle(palette.inkSecondary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .tactileRaised(palette, cornerRadius: 999)
                    }
                    .buttonStyle(.plain)
                }

                decisionTargetPickerPills
            }
            .padding(12)
            .tactileWell(palette, cornerRadius: 16)

            // 3. Fallback to Remote API + Replay Cache Controls (Side by Side)
            HStack(alignment: .top, spacing: 12) {
                // Fallback Card
                VStack(alignment: .leading, spacing: 10) {
                    Text("RESILIENCE & FALLBACK")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(palette.inkMuted)

                    TactileRockerSwitch(
                        isOn: Binding(
                            get: { controller.jevSettings.fallbackToRemoteAPI },
                            set: { enabled in
                                let fallbackID = controller.jevSettings.fallbackRemoteProfileID.isEmpty
                                    ? controller.remoteAPIProfiles.first?.id
                                    : controller.jevSettings.fallbackRemoteProfileID
                                controller.setDecisionFallback(enabled: enabled, profileID: fallbackID)
                            }
                        ),
                        palette: palette,
                        label: "Fallback to Remote API if local is stopped"
                    )

                    if controller.jevSettings.fallbackToRemoteAPI {
                        if controller.remoteAPIProfiles.isEmpty {
                            HStack(spacing: 8) {
                                Text("No Remote API profiles saved yet.")
                                    .font(.caption2)
                                    .foregroundStyle(palette.inkMuted)
                                Button("Add Remote API →") {
                                    controller.modelsSubTab = .library
                                    controller.librarySource = .remoteAPIs
                                }
                                .buttonStyle(.plain)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(palette.coral)
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("FALLBACK PROFILE")
                                    .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(palette.inkMuted)

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 6) {
                                        ForEach(controller.remoteAPIProfiles) { profile in
                                            let isChosen = controller.jevSettings.fallbackRemoteProfileID == profile.id
                                            Button {
                                                controller.setDecisionFallback(enabled: true, profileID: profile.id)
                                            } label: {
                                                HStack(spacing: 5) {
                                                    DecisionBackendPip(isRemoteAPI: true, isAssigned: true, palette: palette, size: 10)
                                                    Text(profile.name)
                                                        .font(.system(size: 10.5, weight: isChosen ? .bold : .medium))
                                                        .foregroundStyle(isChosen ? palette.obsidianFg : palette.ink)
                                                }
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 5)
                                                .background {
                                                    if isChosen {
                                                        Capsule().fill(palette.obsidianGradient)
                                                    } else {
                                                        Capsule()
                                                            .fill(palette.raisedGradient)
                                                            .overlay(Capsule().stroke(palette.bevelGradient, lineWidth: 0.8))
                                                    }
                                                }
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                    .padding(.vertical, 2)
                                }
                            }
                        }
                    }

                    Divider().overlay(palette.divider)

                    // Live Probe Bay
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("LIVE CONTRACT PROBE")
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(palette.inkMuted)
                            Spacer()
                            TactileObsidianPillButton(
                                title: controller.isRunningDecisionProbe ? "Probing…" : "Probe",
                                systemImage: controller.isRunningDecisionProbe ? "hourglass" : "bolt.fill",
                                palette: palette,
                                isDisabled: controller.isRunningDecisionProbe
                            ) {
                                controller.runDecisionProbe()
                            }
                        }

                        if let probe = controller.lastDecisionProbe {
                            HStack(spacing: 7) {
                                Circle()
                                    .fill(probe.success ? palette.emerald : palette.coral)
                                    .frame(width: 6.5, height: 6.5)

                                if probe.success {
                                    Text(String(format: "%.0f ms", probe.latencyMS))
                                        .font(.system(size: 11, weight: .bold, design: .monospaced).monospacedDigit())
                                        .foregroundStyle(palette.ink)

                                    if let chosen = probe.chosenValue, !chosen.isEmpty {
                                        TactileMicroTag(text: "ANS: \(chosen)", palette: palette)
                                    }

                                    if let backend = probe.backendID, !backend.isEmpty {
                                        Text(backend)
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundStyle(palette.inkSecondary)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                    }

                                    Spacer(minLength: 4)

                                    TactileMicroTag(
                                        text: probe.cached ? "CACHED" : "LIVE",
                                        palette: palette,
                                        isObsidian: false,
                                        dotColor: probe.cached ? palette.emerald : palette.chartCyan
                                    )
                                } else {
                                    Text(probe.errorMessage ?? "Probe failed")
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(palette.coral)
                                        .lineLimit(2)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .tactileRaised(palette, cornerRadius: 12)
                        } else {
                            Text("Sends a red/blue contract probe to POST /v1/decision to verify latency, chosen answer, backend ID & cache state.")
                                .font(.system(size: 10))
                                .foregroundStyle(palette.inkMuted)
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .tactileWell(palette, cornerRadius: 16)

                // Replay Cache Controls Card
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("SQLITE REPLAY CACHE")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(palette.inkMuted)
                        Spacer()
                        Button {
                            controller.clearDecisionCache()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "trash")
                                    .font(.system(size: 9.5, weight: .semibold))
                                Text("Clear Cache")
                                    .font(.system(size: 10.5, weight: .semibold))
                            }
                            .foregroundStyle(palette.coral)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4.5)
                            .tactileRaised(palette, cornerRadius: 999)
                        }
                        .buttonStyle(.plain)
                    }

                    HStack(spacing: 12) {
                        TactileRockerSwitch(
                            isOn: Binding(
                                get: { controller.jevSettings.decisionCacheEnabled },
                                set: { enabled in
                                    controller.setDecisionCache(
                                        enabled: enabled,
                                        ttlDays: controller.jevSettings.decisionCacheTTLDays
                                    )
                                }
                            ),
                            palette: palette,
                            label: controller.jevSettings.decisionCacheEnabled ? "Cache On" : "Cache Off"
                        )

                        Spacer()

                        HStack(spacing: 6) {
                            Text("TTL")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(palette.inkSecondary)
                            TactileStepperPill(
                                value: Binding(
                                    get: { controller.jevSettings.decisionCacheTTLDays },
                                    set: { days in
                                        controller.setDecisionCache(
                                            enabled: controller.jevSettings.decisionCacheEnabled,
                                            ttlDays: days
                                        )
                                    }
                                ),
                                range: 1...365,
                                step: 1,
                                suffix: "d",
                                palette: palette
                            )
                        }
                    }

                    let stats = controller.decisionCacheStats ?? DecisionCacheStats(
                        enabled: controller.jevSettings.decisionCacheEnabled,
                        ttlDays: controller.jevSettings.decisionCacheTTLDays
                    )

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        cacheReadoutPill(
                            label: "CACHED ROWS",
                            value: "\(Formatters.integerWithCommas(stats.entryCount))",
                            detail: "max \(Formatters.compactCount(stats.maxRows))",
                            accent: palette.ink
                        )
                        cacheReadoutPill(
                            label: "HIT RATE",
                            value: String(format: "%.1f%%", stats.hitRatePercent),
                            detail: "\(stats.cacheHits) / \(stats.totalRequests) reqs",
                            accent: palette.emerald
                        )
                        cacheReadoutPill(
                            label: "AVOIDED SPEND",
                            value: formatUSD(stats.avoidedCostUSD),
                            detail: "\(Formatters.compactTokens(Double(stats.avoidedInputTokens + stats.avoidedOutputTokens))) tok",
                            accent: palette.chartPurple
                        )
                        cacheReadoutPill(
                            label: "AVOIDED LATENCY",
                            value: formatDurationMS(stats.avoidedLatencyMS),
                            detail: "instant replay",
                            accent: palette.chartCyan
                        )
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .tactileWell(palette, cornerRadius: 16)
            }
        }
    }

    @ViewBuilder
    private var decisionTargetPickerPills: some View {
        let currentSlot = controller.draftConfig.roleSlots[.decisions] ?? .unassigned

        switch decisionMode {
        case .superfluidLocal:
            let activeLocal = currentSlot.localModelSpecifier ?? ""
            let candidates = availableLocalModelChoices()

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    if let infModel = controller.draftConfig.roleSlots[.inference]?.localModelSpecifier, !infModel.isEmpty {
                        Button {
                            controller.assignLocalModel(infModel, to: .decisions, runtime: .auto)
                        } label: {
                            HStack(spacing: 5) {
                                DecisionBackendPip(isRemoteAPI: false, isAssigned: true, palette: palette, size: 10)
                                Text("Share Inference Model (\(shortSpecifierName(infModel)))")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(activeLocal == infModel ? palette.obsidianFg : palette.ink)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5.5)
                            .background {
                                if activeLocal == infModel {
                                    Capsule().fill(palette.obsidianGradient)
                                } else {
                                    Capsule()
                                        .fill(palette.raisedGradient)
                                        .overlay(Capsule().stroke(palette.bevelGradient, lineWidth: 0.8))
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }

                    TactileRecessedField(
                        placeholder: "Or type superfluid model id…",
                        text: $customDecisionLocalInput,
                        palette: palette,
                        trailingTag: "LOCAL"
                    ) {
                        let trimmed = customDecisionLocalInput.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        controller.assignLocalModel(trimmed, to: .decisions, runtime: .auto)
                        customDecisionLocalInput = ""
                    }
                }

                if !candidates.isEmpty {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 205), spacing: 7)], spacing: 7) {
                        ForEach(candidates, id: \.specifier) { item in
                            let selected = !activeLocal.isEmpty && (activeLocal == item.specifier || activeLocal == item.title)
                            Button {
                                controller.assignLocalModel(item.specifier, to: .decisions, runtime: .auto)
                            } label: {
                                HStack(spacing: 7) {
                                    DecisionBackendPip(isRemoteAPI: false, isAssigned: selected, palette: palette, size: 10)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(item.title)
                                            .font(.system(size: 10.5, weight: selected ? .bold : .medium))
                                            .foregroundStyle(selected ? palette.obsidianFg : palette.ink)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                        Text("\(item.runtime) · \(item.sizeText)")
                                            .font(.system(size: 9, design: .monospaced))
                                            .foregroundStyle(selected ? palette.obsidianFg.opacity(0.75) : palette.inkSecondary)
                                    }
                                    Spacer(minLength: 2)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background {
                                    if selected {
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(palette.obsidianGradient)
                                    } else {
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(palette.raisedGradient)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                    .stroke(palette.bevelGradient, lineWidth: 0.8)
                                            )
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

        case .remoteAPI:
            let activeProfileID = currentSlot.remoteProfileID ?? ""
            VStack(alignment: .leading, spacing: 8) {
                if controller.remoteAPIProfiles.isEmpty {
                    HStack {
                        Text("No remote API profiles configured in .secure/typesafe.json.")
                            .font(.caption)
                            .foregroundStyle(palette.inkSecondary)
                        Spacer()
                        TactileObsidianPillButton(title: "Add Remote API", systemImage: "plus", palette: palette) {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                                controller.modelsSubTab = .library
                                controller.librarySource = .remoteAPIs
                            }
                        }
                    }
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 225), spacing: 8)], spacing: 8) {
                        ForEach(controller.remoteAPIProfiles) { profile in
                            let selected = activeProfileID == profile.id
                            Button {
                                controller.assignRemoteProfileToDecisions(profile.id)
                            } label: {
                                HStack(spacing: 8) {
                                    DecisionBackendPip(isRemoteAPI: true, isAssigned: true, palette: palette, size: 12)
                                    VStack(alignment: .leading, spacing: 1.5) {
                                        Text(profile.name)
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(selected ? palette.obsidianFg : palette.ink)
                                            .lineLimit(1)
                                        Text("\(profile.hostDisplay) · \(profile.model.isEmpty ? profile.protocolType : profile.model)")
                                            .font(.system(size: 9.5, design: .monospaced))
                                            .foregroundStyle(selected ? palette.obsidianFg.opacity(0.75) : palette.inkSecondary)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                    }
                                    Spacer(minLength: 4)
                                    if let rate = rateCardBadgeText(for: profile) {
                                        Text(rate.replacingOccurrences(of: " per 1M", with: ""))
                                            .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                                            .foregroundStyle(selected ? palette.obsidianFg.opacity(0.9) : palette.opticalIce)
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background {
                                    if selected {
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(palette.obsidianGradient)
                                    } else {
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(palette.raisedGradient)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                    .stroke(palette.bevelGradient, lineWidth: 0.8)
                                            )
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    HStack {
                        Spacer()
                        Button("Manage Remote APIs & Rate Cards →") {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                                controller.modelsSubTab = .library
                                controller.librarySource = .remoteAPIs
                            }
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(palette.coral)
                    }
                }
            }

        case .legacy:
            let legacyProviders = controller.jevProviders.filter { p in
                p.kind != "superfluid"
                    && p.kind != "remote"
                    && !p.id.hasPrefix("superfluid:")
                    && !p.id.hasPrefix("remote:")
            }
            let activeLegacy: String = {
                if case .legacyJev(let id) = currentSlot { return id }
                return controller.jevSettings.selectedBackend
            }()

            VStack(alignment: .leading, spacing: 8) {
                if !legacyProviders.isEmpty {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 185), spacing: 7)], spacing: 7) {
                        ForEach(legacyProviders) { provider in
                            let selected = activeLegacy == provider.id
                            Button {
                                controller.assignLegacyBackendToDecisions(provider.id)
                            } label: {
                                HStack(spacing: 7) {
                                    Circle()
                                        .fill(provider.available ? palette.amber : palette.inkMuted)
                                        .frame(width: 6, height: 6)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(provider.name)
                                            .font(.system(size: 10.5, weight: .semibold))
                                            .foregroundStyle(selected ? palette.obsidianFg : palette.ink)
                                            .lineLimit(1)
                                        Text(provider.id)
                                            .font(.system(size: 9, design: .monospaced))
                                            .foregroundStyle(selected ? palette.obsidianFg.opacity(0.75) : palette.inkSecondary)
                                            .lineLimit(1)
                                    }
                                    Spacer(minLength: 2)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background {
                                    if selected {
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(palette.obsidianGradient)
                                    } else {
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(palette.raisedGradient)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                    .stroke(palette.bevelGradient, lineWidth: 0.8)
                                            )
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                HStack(spacing: 8) {
                    TactileRecessedField(
                        placeholder: "Legacy backend ID (e.g. ollama:qwen3, apple:foundation, clm:default)",
                        text: $customLegacyInput,
                        palette: palette,
                        trailingTag: "LEGACY"
                    ) {
                        let trimmed = customLegacyInput.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        controller.assignLegacyBackendToDecisions(trimmed)
                        customLegacyInput = ""
                    }

                    Button("Assign") {
                        let trimmed = customLegacyInput.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        controller.assignLegacyBackendToDecisions(trimmed)
                        customLegacyInput = ""
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .tactileRaised(palette, cornerRadius: 999)
                    .disabled(customLegacyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func cacheReadoutPill(label: String, value: String, detail: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(palette.inkMuted)
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(accent)
            Text(detail)
                .font(.system(size: 9.5, design: .monospaced))
                .foregroundStyle(palette.inkSecondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tactileRaised(palette, cornerRadius: 13)
    }

    private struct LocalModelChoice {
        let specifier: String
        let title: String
        let runtime: String
        let sizeText: String
    }

    private func availableLocalModelChoices() -> [LocalModelChoice] {
        var seen = Set<String>()
        var choices: [LocalModelChoice] = []

        for dl in controller.catalogResponse.downloaded {
            if seen.insert(dl.id).inserted {
                choices.append(LocalModelChoice(
                    specifier: dl.id,
                    title: dl.displayName,
                    runtime: dl.runtime,
                    sizeText: Formatters.byteSize(dl.size)
                ))
            }
        }
        for local in controller.localModels {
            if seen.insert(local.path).inserted {
                choices.append(LocalModelChoice(
                    specifier: local.path,
                    title: local.displayName,
                    runtime: local.runtime,
                    sizeText: Formatters.byteSize(local.sizeBytes)
                ))
            }
        }
        return choices
    }
}

// MARK: - Models Library View (Local Folders | Hub Catalog | Remote APIs)

private struct ModelsLibraryView: View {
    @ObservedObject var controller: ServiceController
    let palette: TactilePalette

    var body: some View {
        switch controller.librarySource {
        case .localFolders:
            LibraryLocalFoldersView(controller: controller, palette: palette)
        case .hubCatalog:
            LibraryHubCatalogView(controller: controller, palette: palette)
        case .remoteAPIs:
            LibraryRemoteAPIsView(controller: controller, palette: palette)
        }
    }
}

// MARK: Role Assignment Tactile Chip Bar (Replaces single blind "Serve")

private struct RoleAssignmentChipsBar: View {
    @ObservedObject var controller: ServiceController
    let specifier: String
    let displayName: String
    let runtimeOverride: RuntimeChoice
    var needsPullIfInference: Bool = false
    var isDisabled: Bool = false
    let palette: TactilePalette

    private static let assignableRoles: [ModelRole] = [.inference, .decisions, .vision, .stt]

    var body: some View {
        HStack(spacing: 5) {
            Text("ASSIGN")
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .foregroundStyle(palette.inkMuted)
                .padding(.trailing, 2)

            ForEach(Self.assignableRoles) { role in
                let isAssigned = isModelAssigned(to: role)
                Button {
                    assign(to: role)
                } label: {
                    HStack(spacing: 4) {
                        if isAssigned {
                            Image(systemName: "checkmark")
                                .font(.system(size: 8, weight: .bold))
                        }
                        Text(role.shortTitle)
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(isAssigned ? palette.obsidianFg : palette.ink)
                    .padding(.horizontal, 8.5)
                    .padding(.vertical, 4.5)
                    .background {
                        if isAssigned {
                            Capsule(style: .continuous)
                                .fill(palette.obsidianGradient)
                        } else {
                            Capsule(style: .continuous)
                                .fill(palette.raisedGradient)
                                .overlay(Capsule().stroke(palette.bevelGradient, lineWidth: 0.7))
                        }
                    }
                }
                .buttonStyle(.plain)
                .disabled(isDisabled)
                .help("Assign \(displayName) to \(role.title) slot")
            }
        }
        .opacity(isDisabled ? 0.45 : 1.0)
    }

    private func isModelAssigned(to role: ModelRole) -> Bool {
        guard let assigned = controller.draftConfig.roleSlots[role]?.localModelSpecifier else {
            return false
        }
        if assigned == specifier || assigned == displayName { return true }
        let baseAssigned = assigned.split(separator: ":").first.map(String.init) ?? assigned
        let baseSpec = specifier.split(separator: ":").first.map(String.init) ?? specifier
        return baseAssigned == displayName || baseAssigned == baseSpec
    }

    private func assign(to role: ModelRole) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.84)) {
            if role == .inference && needsPullIfInference {
                controller.selectModel(specifier, runtimeOverride: runtimeOverride, autoStartOrRestart: true)
            } else {
                controller.assignLocalModel(specifier, to: role, runtime: runtimeOverride)
            }
        }
    }
}

// MARK: Library Source 1 — Local Folders

private struct LibraryLocalFoldersView: View {
    @ObservedObject var controller: ServiceController
    let palette: TactilePalette

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Watched Folders Card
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

            // Discovered Local Models with Assign-to-Role chips
            VStack(alignment: .leading, spacing: 10) {
                let q = controller.studioSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                let visibleLocalModels = controller.localModels.filter { m in
                    q.isEmpty || "\(m.displayName) \(m.path) \(m.runtime)".lowercased().contains(q)
                }

                HStack {
                    Text("Discovered Local Models (\(visibleLocalModels.count))")
                        .font(.subheadline.weight(.bold))
                    Spacer()
                    if controller.isScanningFolders {
                        ProgressView().controlSize(.small)
                    }
                }

                ScrollView {
                    LazyVStack(spacing: 8) {
                        if visibleLocalModels.isEmpty {
                            Text(q.isEmpty ? "No local models discovered in watched folders." : "No local models match '\(controller.studioSearchQuery)'.")
                                .font(.caption)
                                .foregroundStyle(palette.inkSecondary)
                                .padding(.vertical, 20)
                        } else {
                            ForEach(visibleLocalModels) { model in
                                VStack(alignment: .leading, spacing: 7) {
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
                                            .foregroundStyle(palette.inkSecondary)
                                            .frame(width: 68, alignment: .trailing)
                                        actionPill("Reveal", icon: "finder") {
                                            controller.revealInFinder(path: model.path)
                                        }
                                    }

                                    HStack {
                                        RoleAssignmentChipsBar(
                                            controller: controller,
                                            specifier: model.path,
                                            displayName: model.displayName,
                                            runtimeOverride: .auto,
                                            palette: palette
                                        )
                                        Spacer()
                                    }
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .tactileRaised(palette, cornerRadius: 16)
                            }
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

// MARK: Library Source 2 — Hub Catalog (BaseRT Curated + Live Hugging Face Hub)

private struct LibraryHubCatalogView: View {
    @ObservedObject var controller: ServiceController
    let palette: TactilePalette

    @State private var searchText = ""
    @State private var customModelInput = ""
    @State private var pullTargetRole: ModelRole = .inference
    @State private var onlyMetalCompatible = true
    @State private var hideSpeculators = true
    @State private var selectedFamily = "All"

    private static let pullRoles: [ModelRole] = [.inference, .decisions, .vision, .stt]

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
            // Direct Pull & Assign Bar
            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.down.circle")
                        .foregroundStyle(palette.coral)
                    TextField("org/model[:tag] — e.g. unsloth/Qwen3.8-27B-GGUF:UD-Q4_K_M or mlx-community/gemma-4-12B-4bit", text: $customModelInput)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .onSubmit { triggerDirectPullAssign() }
                    let trimmed = customModelInput.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        TactileMicroTag(text: SuperfluidCLI.inferRuntime(for: trimmed), palette: palette)
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 36)
                .tactileWellPill(palette)

                TactileSegmentedControl(
                    options: Self.pullRoles,
                    selection: $pullTargetRole,
                    palette: palette,
                    horizontalPadding: 8,
                    verticalPadding: 4.5
                ) { $0.shortTitle }

                TactileObsidianPillButton(
                    title: pullTargetRole == .inference ? "Pull & Assign" : "Assign Slot",
                    systemImage: "arrow.down.to.line",
                    palette: palette,
                    isDisabled: customModelInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ) {
                    triggerDirectPullAssign()
                }
            }
            .padding(14)
            .tactileCard(palette, cornerRadius: 20)

            // Installed Hub Models
            if !controller.catalogResponse.downloaded.isEmpty || controller.catalogError != nil {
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
                        VStack(alignment: .leading, spacing: 7) {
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
                            }

                            RoleAssignmentChipsBar(
                                controller: controller,
                                specifier: model.id,
                                displayName: model.displayName,
                                runtimeOverride: .auto,
                                palette: palette
                            )
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .tactileRaised(palette, cornerRadius: 16)
                    }
                }
                .padding(14)
                .tactileCard(palette, cornerRadius: 20)
            }

            // Dual-Source Browser: Curated BaseRT Catalog vs Live Hugging Face Hub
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

    private func triggerDirectPullAssign() {
        let id = customModelInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty else { return }
        if pullTargetRole == .inference {
            controller.selectModel(id, runtimeOverride: .auto, autoStartOrRestart: true)
        } else {
            controller.assignLocalModel(id, to: pullTargetRole, runtime: .auto)
        }
        customModelInput = ""
    }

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
                .frame(width: 280, height: 32)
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
        let spec = entry.serveSpecifier
        return VStack(alignment: .leading, spacing: 7) {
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
                                controller.copyModelName(spec)
                            } label: {
                                TactileMicroTag(text: quant, palette: palette)
                            }
                            .buttonStyle(.plain)
                            .help("Click to copy \(spec)")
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
            }

            HStack {
                RoleAssignmentChipsBar(
                    controller: controller,
                    specifier: spec,
                    displayName: entry.modelID,
                    runtimeOverride: .auto,
                    needsPullIfInference: !entry.downloaded,
                    isDisabled: entry.isCUDAOnly,
                    palette: palette
                )
                Spacer()
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .tactileRaised(palette, cornerRadius: 16)
    }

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
            if model.isGGUF { return selectedVariant?.totalBytes }
            if let total = detail?.totalWeightBytes, total > 0 { return total }
            return nil
        }()
        let spec = controller.resolvedHFServeSpecifier(for: model)
        let cliInferred = SuperfluidCLI.inferRuntime(for: spec)
        let rtOverride: RuntimeChoice = (model.inferredRuntime != .auto && cliInferred != model.inferredRuntime.rawValue)
            ? model.inferredRuntime
            : .auto

        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 10) {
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
                        ProgressView().controlSize(.mini).frame(width: 24)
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
            }

            HStack {
                RoleAssignmentChipsBar(
                    controller: controller,
                    specifier: spec,
                    displayName: model.id,
                    runtimeOverride: rtOverride,
                    needsPullIfInference: true,
                    palette: palette
                )
                Spacer()
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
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

// MARK: Library Source 3 — Remote APIs (.secure/typesafe.json + rates.json)

private enum RemoteProtocolOption: String, CaseIterable, Identifiable, Hashable {
    case typesafe
    case openai = "openai_decisions"

    var id: String { rawValue }
    var title: String {
        switch self {
        case .typesafe: "TypeSafe"
        case .openai: "OpenAI Decisions"
        }
    }
}

private struct LibraryRemoteAPIsView: View {
    @ObservedObject var controller: ServiceController
    let palette: TactilePalette

    @State private var isDrawerOpen = false
    @State private var editingProfileID: String? = nil
    @State private var draftName = ""
    @State private var draftBaseURL = ""
    @State private var draftModel = ""
    @State private var draftAPIKey = ""
    @State private var showAPIKey = false
    @State private var draftProtocol: RemoteProtocolOption = .typesafe
    @State private var draftInputRate = ""
    @State private var draftOutputRate = ""

    @State private var rateEditorProfileID: String? = nil
    @State private var inlineInputRate = ""
    @State private var inlineOutputRate = ""

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 14) {
                // Header & Add Profile Trigger
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Remote Decision API Profiles")
                                .font(.subheadline.weight(.bold))
                            Text("Synced directly with ~/Library/Application Support/JEV Menu Bar/.secure/typesafe.json (0600) & rates.json")
                                .font(.caption2)
                                .foregroundStyle(palette.inkSecondary)
                        }
                        Spacer()
                        TactileObsidianPillButton(
                            title: isDrawerOpen ? "Close Editor" : "Add API Profile",
                            systemImage: isDrawerOpen ? "xmark" : "plus",
                            palette: palette
                        ) {
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                                if isDrawerOpen {
                                    resetDrawer()
                                } else {
                                    resetDrawer()
                                    isDrawerOpen = true
                                }
                            }
                        }
                    }

                    if isDrawerOpen {
                        addOrEditProfileDrawer
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                .padding(14)
                .tactileCard(palette, cornerRadius: 20)

                // Profile List Card
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Configured Profiles (\(controller.remoteAPIProfiles.count))")
                            .font(.subheadline.weight(.bold))
                        Spacer()
                        Button {
                            controller.refreshJevData()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 10))
                                Text("Reload")
                                    .font(.caption.weight(.semibold))
                            }
                            .foregroundStyle(palette.inkSecondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .tactileRaised(palette, cornerRadius: 999)
                        }
                        .buttonStyle(.plain)
                    }

                    if controller.remoteAPIProfiles.isEmpty {
                        Text("No remote API profiles configured yet. Click \"Add API Profile\" above to connect a TypeSafe or OpenAI-compatible decision endpoint.")
                            .font(.caption)
                            .foregroundStyle(palette.inkSecondary)
                            .padding(16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .tactileWell(palette, cornerRadius: 16)
                    } else {
                        VStack(spacing: 10) {
                            ForEach(controller.remoteAPIProfiles) { profile in
                                remoteProfileCard(profile)
                            }
                        }
                        .padding(8)
                        .tactileWell(palette, cornerRadius: 18)
                    }
                }
                .padding(14)
                .tactileCard(palette, cornerRadius: 20)
            }
            .padding(4)
        }
    }

    private var addOrEditProfileDrawer: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(editingProfileID == nil ? "NEW REMOTE API PROFILE" : "EDIT PROFILE · \(editingProfileID ?? "")")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(palette.coral)
                Spacer()
                TactileSegmentedControl(
                    options: RemoteProtocolOption.allCases,
                    selection: $draftProtocol,
                    palette: palette,
                    horizontalPadding: 10,
                    verticalPadding: 4
                ) { $0.title }
            }

            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                GridRow {
                    labeledRecessed("PROFILE NAME") {
                        TactileRecessedField(placeholder: "e.g. OpenAI GPT-4.1 Mini", text: $draftName, palette: palette)
                    }
                    labeledRecessed("MODEL ID") {
                        TactileRecessedField(placeholder: "e.g. gpt-4.1-mini", text: $draftModel, palette: palette)
                    }
                }
                GridRow {
                    labeledRecessed("BASE URL") {
                        TactileRecessedField(
                            placeholder: draftProtocol == .openai ? "https://api.openai.com/v1/decisions" : "https://api.typesafe.ai/v1/systemone",
                            text: $draftBaseURL,
                            palette: palette,
                            trailingTag: "HTTPS"
                        )
                    }
                    labeledRecessed("API KEY (.SECURE 0600)") {
                        HStack(spacing: 6) {
                            if showAPIKey {
                                TextField("sk-…", text: $draftAPIKey)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                                    .foregroundStyle(palette.ink)
                            } else {
                                SecureField("sk-…", text: $draftAPIKey)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                                    .foregroundStyle(palette.ink)
                            }
                            Button {
                                showAPIKey.toggle()
                            } label: {
                                Image(systemName: showAPIKey ? "eye.slash" : "eye")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(palette.inkSecondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .tactileWellPill(palette)
                    }
                }
                GridRow {
                    labeledRecessed("INPUT RATE ($ / 1M TOKENS)") {
                        TactileRecessedField(placeholder: "0.40", text: $draftInputRate, palette: palette, trailingTag: "IN $/1M")
                    }
                    labeledRecessed("OUTPUT RATE ($ / 1M TOKENS)") {
                        TactileRecessedField(placeholder: "1.60", text: $draftOutputRate, palette: palette, trailingTag: "OUT $/1M")
                    }
                }
            }

            HStack {
                Spacer()
                Button("Cancel") {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.84)) {
                        resetDrawer()
                    }
                }
                .buttonStyle(.plain)
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.inkSecondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .tactileRaised(palette, cornerRadius: 999)

                TactileObsidianPillButton(
                    title: editingProfileID == nil ? "Save API Profile" : "Update Profile",
                    systemImage: "checkmark",
                    palette: palette,
                    isDisabled: draftName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        || draftBaseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ) {
                    saveProfileFromDrawer()
                }
            }
        }
        .padding(12)
        .tactileWell(palette, cornerRadius: 16)
    }

    private func remoteProfileCard(_ profile: RemoteAPIProfile) -> some View {
        let isAssigned = controller.draftConfig.roleSlots[.decisions]?.remoteProfileID == profile.id
        let rateKey = !profile.model.isEmpty ? profile.model : profile.id
        let existingRate = controller.modelRateCards[profile.model]
            ?? controller.modelRateCards[profile.id]
            ?? controller.modelRateCards[profile.name]
        let isEditingRates = rateEditorProfileID == profile.id

        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                RoleSignatureGlyph(
                    role: .decisions,
                    assignment: .remoteAPI(profileID: profile.id),
                    palette: palette,
                    size: 32
                )

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(profile.name)
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(palette.ink)
                        TactileMicroTag(text: profile.hostDisplay, palette: palette)
                        TactileMicroTag(text: profile.protocolType.uppercased(), palette: palette, dotColor: palette.chartPurple)
                        if let rate = existingRate, (rate.inputPerMillion > 0 || rate.outputPerMillion > 0) {
                            TactileMicroTag(
                                text: String(format: "$%.2f / $%.2f per 1M", rate.inputPerMillion, rate.outputPerMillion),
                                palette: palette,
                                dotColor: palette.opticalIce
                            )
                        }
                    }

                    Text("\(profile.baseURL)\(profile.model.isEmpty ? "" : " · model: \(profile.model)")")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(palette.inkSecondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer(minLength: 8)

                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.84)) {
                        if isEditingRates {
                            rateEditorProfileID = nil
                        } else {
                            rateEditorProfileID = profile.id
                            inlineInputRate = existingRate.map { String(format: "%.2f", $0.inputPerMillion) } ?? ""
                            inlineOutputRate = existingRate.map { String(format: "%.2f", $0.outputPerMillion) } ?? ""
                        }
                    }
                } label: {
                    Text(isEditingRates ? "Close Rates" : "Rate Card")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(isEditingRates ? palette.coral : palette.inkSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .tactileRaised(palette, cornerRadius: 999)
                }
                .buttonStyle(.plain)

                Button {
                    openDrawer(editing: profile)
                } label: {
                    Text("Edit")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(palette.ink)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .tactileRaised(palette, cornerRadius: 999)
                }
                .buttonStyle(.plain)

                TactileObsidianPillButton(
                    title: isAssigned ? "Assigned" : "Assign to Decisions",
                    systemImage: isAssigned ? "checkmark" : "bolt.horizontal.circle",
                    palette: palette,
                    isDisabled: isAssigned
                ) {
                    controller.assignRemoteProfileToDecisions(profile.id)
                }

                TactileCircularKnob(
                    systemImage: "trash",
                    palette: palette,
                    size: 28,
                    iconSize: 11,
                    style: .coral,
                    helpText: "Delete \(profile.name)"
                ) {
                    controller.deleteRemoteAPIProfile(id: profile.id)
                }
            }

            if isEditingRates {
                HStack(spacing: 10) {
                    Text("RATE CARD (\(rateKey))")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(palette.inkMuted)

                    TactileRecessedField(
                        placeholder: "0.40",
                        text: $inlineInputRate,
                        palette: palette,
                        width: 120,
                        trailingTag: "IN $/1M"
                    )

                    TactileRecessedField(
                        placeholder: "1.60",
                        text: $inlineOutputRate,
                        palette: palette,
                        width: 128,
                        trailingTag: "OUT $/1M"
                    )

                    Spacer()

                    TactileObsidianPillButton(title: "Save Rates", systemImage: "checkmark", palette: palette) {
                        let inVal = Double(inlineInputRate.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
                        let outVal = Double(inlineOutputRate.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
                        controller.updateRateCard(
                            ModelRateCard(inputPerMillion: max(0, inVal), outputPerMillion: max(0, outVal)),
                            for: rateKey
                        )
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.84)) {
                            rateEditorProfileID = nil
                        }
                    }
                }
                .padding(10)
                .tactileWell(palette, cornerRadius: 13)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .tactileRaised(palette, cornerRadius: 16)
    }

    private func openDrawer(editing profile: RemoteAPIProfile) {
        editingProfileID = profile.id
        draftName = profile.name
        draftBaseURL = profile.baseURL
        draftModel = profile.model
        draftAPIKey = profile.apiKey
        draftProtocol = profile.protocolType.lowercased().contains("openai") ? .openai : .typesafe
        let rate = controller.modelRateCards[profile.model] ?? controller.modelRateCards[profile.id]
        draftInputRate = rate.map { String(format: "%.2f", $0.inputPerMillion) } ?? ""
        draftOutputRate = rate.map { String(format: "%.2f", $0.outputPerMillion) } ?? ""
        withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
            isDrawerOpen = true
        }
    }

    private func saveProfileFromDrawer() {
        let name = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
        let baseURL = draftBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let model = draftModel.trimmingCharacters(in: .whitespacesAndNewlines)
        let apiKey = draftAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !baseURL.isEmpty else { return }

        let generatedID = editingProfileID ?? slugifyProfileID(name)
        let profile = RemoteAPIProfile(
            id: generatedID,
            name: name,
            baseURL: baseURL,
            apiKey: apiKey,
            model: model,
            protocolType: draftProtocol.rawValue,
            enabled: true
        )

        var rateCard: ModelRateCard? = nil
        let inVal = Double(draftInputRate.trimmingCharacters(in: .whitespacesAndNewlines))
        let outVal = Double(draftOutputRate.trimmingCharacters(in: .whitespacesAndNewlines))
        if let inVal, let outVal {
            rateCard = ModelRateCard(inputPerMillion: max(0, inVal), outputPerMillion: max(0, outVal))
        } else if let inVal {
            rateCard = ModelRateCard(inputPerMillion: max(0, inVal), outputPerMillion: 0)
        } else if let outVal {
            rateCard = ModelRateCard(inputPerMillion: 0, outputPerMillion: max(0, outVal))
        }

        controller.upsertRemoteAPIProfile(profile, rateCard: rateCard)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.84)) {
            resetDrawer()
        }
    }

    private func resetDrawer() {
        isDrawerOpen = false
        editingProfileID = nil
        draftName = ""
        draftBaseURL = ""
        draftModel = ""
        draftAPIKey = ""
        showAPIKey = false
        draftProtocol = .typesafe
        draftInputRate = ""
        draftOutputRate = ""
    }

    private func slugifyProfileID(_ raw: String) -> String {
        let cleaned = raw.lowercased().map { ch -> Character in
            (ch.isLetter || ch.isNumber) ? ch : "-"
        }
        let collapsed = String(cleaned).split(separator: "-").joined(separator: "-")
        return collapsed.isEmpty ? "remote-\(Int(Date().timeIntervalSince1970))" : collapsed
    }

    private func labeledRecessed<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(palette.inkMuted)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Charts Sub-View: Decisions & Cache Analytics

struct DecisionsChartsView: View {
    @ObservedObject var controller: ServiceController
    let palette: TactilePalette

    var body: some View {
        let stats = controller.decisionCacheStats ?? DecisionCacheStats(
            enabled: controller.jevSettings.decisionCacheEnabled,
            ttlDays: controller.jevSettings.decisionCacheTTLDays
        )
        let analytics = controller.decisionAnalytics ?? DecisionAnalyticsSummary()
        let effectiveTotal = max(analytics.totalRequests, stats.totalRequests)
        let effectiveHits = max(analytics.cacheHits, stats.cacheHits)
        let hitRate = effectiveTotal > 0 ? Double(effectiveHits) / Double(effectiveTotal) : stats.hitRate
        let avoidedUSD = max(stats.avoidedCostUSD, analytics.avoidedCostUSD)

        VStack(alignment: .leading, spacing: 14) {
            // KPI Strip
            HStack(spacing: 12) {
                decisionKPITile(
                    title: "REPLAY CACHE HIT RATIO",
                    value: String(format: "%.1f%%", hitRate * 100.0),
                    subtitle: "\(effectiveHits) hits of \(effectiveTotal) requests · \(stats.entryCount) cached rows",
                    accent: palette.emerald
                )
                decisionKPITile(
                    title: "AVOIDED USD SPEND",
                    value: formatUSD(avoidedUSD),
                    subtitle: "\(Formatters.compactTokens(Double(stats.avoidedInputTokens))) in · \(Formatters.compactTokens(Double(stats.avoidedOutputTokens))) out saved",
                    accent: palette.chartPurple
                )
                decisionKPITile(
                    title: "AVOIDED LATENCY",
                    value: formatDurationMS(stats.avoidedLatencyMS),
                    subtitle: stats.enabled ? "TTL \(stats.ttlDays)d · SHA-256 replay" : "Replay cache paused",
                    accent: palette.chartCyan
                )
                decisionKPITile(
                    title: "MEDIAN LIVE vs CACHED",
                    value: "\(formatLatencyMS(analytics.medianLiveLatencyMS)) / \(formatLatencyMS(analytics.medianCachedLatencyMS))",
                    subtitle: "Live complete vs instant SQLite replay",
                    accent: palette.amber
                )
            }

            // Middle Row: Hit Ratio Ring/Bar Card + Outcome Breakdown Chart
            HStack(alignment: .top, spacing: 14) {
                hitRatioRingCard(hitRate: hitRate, stats: stats)
                    .frame(width: 310)

                outcomeBreakdownCard(analytics: analytics, fallbackHits: effectiveHits)
                    .frame(maxWidth: .infinity)
            }

            // Recent Decision Outcomes Table
            recentOutcomesCard(outcomes: analytics.recentOutcomes)
        }
    }

    private func decisionKPITile(title: String, value: String, subtitle: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundStyle(palette.inkMuted)
            Text(value)
                .font(.title3.weight(.bold).monospacedDigit())
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(subtitle)
                .font(.caption2.monospacedDigit())
                .foregroundStyle(palette.inkSecondary)
                .lineLimit(1)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tactileCard(palette, cornerRadius: 18)
    }

    private func hitRatioRingCard(hitRate: Double, stats: DecisionCacheStats) -> some View {
        let clamped = min(max(hitRate, 0), 1)
        let capacityFrac = stats.maxRows > 0 ? min(max(Double(stats.entryCount) / Double(stats.maxRows), 0), 1) : 0

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Replay Cache Efficiency")
                        .font(.subheadline.weight(.bold))
                    Text("Content-addressed SHA-256 SQLite store")
                        .font(.caption2)
                        .foregroundStyle(palette.inkSecondary)
                }
                Spacer()
                TactileMicroTag(
                    text: stats.enabled ? "ACTIVE" : "OFF",
                    palette: palette,
                    dotColor: stats.enabled ? palette.emerald : palette.inkMuted
                )
            }

            HStack {
                Spacer()
                ZStack {
                    Circle()
                        .fill(palette.raisedGradient)
                        .overlay(Circle().stroke(palette.bevelGradient, lineWidth: 1))
                        .shadow(color: palette.outerHighlight, radius: 6, x: -4, y: -4)
                        .shadow(color: palette.outerShadow, radius: 9, x: 5, y: 6)

                    Circle()
                        .fill(
                            palette.well
                                .shadow(.inner(color: palette.innerShadowDark, radius: 4, x: 2.5, y: 2.5))
                                .shadow(.inner(color: palette.innerShadowLight, radius: 4, x: -2.5, y: -2.5))
                        )
                        .padding(10)

                    Circle()
                        .stroke(palette.inkSecondary.opacity(0.12), lineWidth: 7)
                        .padding(20)

                    Circle()
                        .trim(from: 0, to: max(clamped, 0.008))
                        .stroke(
                            LinearGradient(
                                colors: [palette.emerald, palette.chartCyan],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            style: StrokeStyle(lineWidth: 7, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .padding(20)

                    VStack(spacing: 2) {
                        Text(String(format: "%.0f%%", clamped * 100))
                            .font(.system(size: 24, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(palette.ink)
                        Text("CACHE HIT")
                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                            .foregroundStyle(palette.inkSecondary)
                    }
                }
                .frame(width: 132, height: 132)
                Spacer()
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("STORE CAPACITY")
                        .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(palette.inkMuted)
                    Spacer()
                    Text("\(Formatters.integerWithCommas(stats.entryCount)) / \(Formatters.integerWithCommas(stats.maxRows))")
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(palette.inkSecondary)
                }
                TactileProgressGroove(fraction: capacityFrac, palette: palette)
            }
            .padding(10)
            .tactileWell(palette, cornerRadius: 14)
        }
        .padding(14)
        .tactileCard(palette, cornerRadius: 20)
    }

    private func outcomeBreakdownCard(analytics: DecisionAnalyticsSummary, fallbackHits: Int) -> some View {
        struct OutcomeBarItem: Identifiable {
            let id: String
            let label: String
            let count: Int
            let color: Color
        }

        let items: [OutcomeBarItem] = [
            OutcomeBarItem(id: "cache_hit", label: "cache_hit", count: max(analytics.cacheHits, fallbackHits), color: palette.emerald),
            OutcomeBarItem(id: "complete", label: "complete", count: analytics.liveComplete, color: palette.chartBlue),
            OutcomeBarItem(id: "failed", label: "failed", count: analytics.failed, color: palette.coral)
        ]

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Decision Outcome Breakdown")
                        .font(.subheadline.weight(.bold))
                    Text("Volume across cache_hit, live complete, and failed outcomes")
                        .font(.caption2)
                        .foregroundStyle(palette.inkSecondary)
                }
                Spacer()
                TactileObsidianPillButton(
                    title: controller.isRunningDecisionProbe ? "Probing…" : "Run Probe",
                    systemImage: "bolt.fill",
                    palette: palette,
                    isDisabled: controller.isRunningDecisionProbe
                ) {
                    controller.runDecisionProbe()
                }
            }

            Chart(items) { item in
                BarMark(
                    x: .value("Outcome", item.label),
                    y: .value("Count", item.count)
                )
                .foregroundStyle(item.color)
                .cornerRadius(6)
            }
            .chartYAxisLabel("Requests")
            .frame(height: 152)
            .padding(10)
            .tactileWell(palette, cornerRadius: 14)

            HStack(spacing: 10) {
                ForEach(items) { item in
                    HStack(spacing: 6) {
                        Circle().fill(item.color).frame(width: 6.5, height: 6.5)
                        Text(item.label)
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(palette.inkSecondary)
                        Spacer()
                        Text("\(item.count)")
                            .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(palette.ink)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .tactileRaised(palette, cornerRadius: 12)
                }
            }
        }
        .padding(14)
        .tactileCard(palette, cornerRadius: 20)
    }

    private func recentOutcomesCard(outcomes: [DecisionOutcomeEntry]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Recent Decision Outcomes")
                        .font(.subheadline.weight(.bold))
                    Text("Latest requests recorded in ~/Library/Application Support/JEV Menu Bar/analytics/requests.sqlite3")
                        .font(.caption2)
                        .foregroundStyle(palette.inkSecondary)
                }
                Spacer()
                TactileMicroTag(text: "\(outcomes.count) RECENT", palette: palette)
            }

            if outcomes.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "waveform.path.ecg")
                        .foregroundStyle(palette.inkMuted)
                    Text("No decision outcomes recorded yet. Run a live contract probe or send a POST /v1/decision request to :8096.")
                        .font(.caption)
                        .foregroundStyle(palette.inkSecondary)
                    Spacer()
                }
                .padding(14)
                .tactileWell(palette, cornerRadius: 14)
            } else {
                VStack(spacing: 6) {
                    HStack {
                        Text("TIME")
                            .frame(width: 72, alignment: .leading)
                        Text("BACKEND")
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text("OUTCOME")
                            .frame(width: 100, alignment: .leading)
                        Text("LATENCY")
                            .frame(width: 78, alignment: .trailing)
                        Text("COST")
                            .frame(width: 72, alignment: .trailing)
                    }
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(palette.inkMuted)
                    .padding(.horizontal, 10)

                    ForEach(outcomes.prefix(20)) { row in
                        let isRemote = row.backendID.hasPrefix("remote:")
                        let statusDot: Color = {
                            if row.cached || row.status == "cache_hit" { return palette.emerald }
                            if row.status == "failed" || row.status == "error" { return palette.coral }
                            return palette.chartBlue
                        }()

                        HStack(spacing: 8) {
                            Text(row.timestamp.map(shortTimeString) ?? "—")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(palette.inkSecondary)
                                .frame(width: 72, alignment: .leading)

                            HStack(spacing: 6) {
                                DecisionBackendPip(isRemoteAPI: isRemote, isAssigned: !row.backendID.isEmpty, palette: palette, size: 10)
                                Text(row.backendID.isEmpty ? "unknown" : row.backendID)
                                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                    .foregroundStyle(palette.ink)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            TactileMicroTag(
                                text: row.cached ? "CACHE_HIT" : row.status.uppercased(),
                                palette: palette,
                                dotColor: statusDot
                            )
                            .frame(width: 100, alignment: .leading)

                            Text(formatLatencyMS(row.latencyMS))
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced).monospacedDigit())
                                .foregroundStyle(row.cached ? palette.emerald : palette.ink)
                                .frame(width: 78, alignment: .trailing)

                            Text(row.costUSD > 0 ? formatUSD(row.costUSD) : "$0.00")
                                .font(.system(size: 10.5, design: .monospaced).monospacedDigit())
                                .foregroundStyle(palette.inkSecondary)
                                .frame(width: 72, alignment: .trailing)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .tactileRaised(palette, cornerRadius: 11)
                    }
                }
                .padding(8)
                .tactileWell(palette, cornerRadius: 16)
            }
        }
        .padding(14)
        .tactileCard(palette, cornerRadius: 20)
    }

    private func shortTimeString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }
}

// MARK: - Formatting Helpers

private func shortSpecifierName(_ specifier: String) -> String {
    let trimmed = specifier.trimmingCharacters(in: .whitespacesAndNewlines)
    if let slash = trimmed.lastIndex(of: "/") {
        return String(trimmed[trimmed.index(after: slash)...])
    }
    return trimmed
}

private func formatUSD(_ value: Double) -> String {
    if value <= 0 { return "$0.00" }
    if value < 0.01 { return String(format: "$%.4f", value) }
    return String(format: "$%.2f", value)
}

private func formatLatencyMS(_ ms: Double) -> String {
    if ms <= 0 { return "—" }
    if ms >= 1000 { return String(format: "%.2fs", ms / 1000.0) }
    return String(format: "%.0fms", ms)
}

private func formatDurationMS(_ ms: Double) -> String {
    if ms <= 0 { return "0ms" }
    if ms >= 60_000 { return String(format: "%.1fm", ms / 60_000.0) }
    if ms >= 1000 { return String(format: "%.1fs", ms / 1000.0) }
    return String(format: "%.0fms", ms)
}
