import AppKit
import SuperfluidMenuBarCore
import SwiftUI

private enum PopoverMode: String, CaseIterable, Identifiable, Hashable {
    case monitor = "Monitor"
    case role = "Role"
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

private enum QuickSwitchTab: String, CaseIterable, Identifiable, Hashable {
    case inference = "Inference"
    case decisions = "Decisions"
    var id: String { rawValue }
}

@MainActor
private enum QuickSwitchTabHint {
    static var preferred: QuickSwitchTab = .inference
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
    @State private var portText: String = ""
    @Namespace private var metricStripNamespace
    @Namespace private var miniNodeNamespace
    @Namespace private var roleSledNamespace

    private var palette: TactilePalette {
        TactilePalette.resolve(mode: controller.appearanceMode, systemScheme: systemColorScheme)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            topControlRow
            heroMetricHeader
            compactRolePillsRow

            switch mode {
            case .monitor:
                recessedMetricStripTray
                if controller.effectiveRole != .standalone || controller.isFleetHeadActive {
                    compactFleetOpticalCard
                }
                telemetryWellsSection
            case .role:
                roleControlSection
            case .params:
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
                horizontalPadding: 11,
                verticalPadding: 5.5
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
        HStack(alignment: .bottom, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                Button {
                    controller.openStudio(tab: .fleet)
                } label: {
                    FleetMachineTotemView(
                        kind: heroTotemKind,
                        palette: palette,
                        size: 38
                    )
                }
                .buttonStyle(.plain)
                .help("Open Fleet in Superfluid Studio")

                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(heroReadoutValue)
                            .font(.system(size: 44, weight: .light, design: .rounded).monospacedDigit())
                            .tracking(-1.8)
                            .foregroundStyle(palette.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        if !heroReadoutUnit.isEmpty {
                            Text(heroReadoutUnit)
                                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                                .foregroundStyle(palette.inkSecondary)
                                .lineLimit(1)
                        }
                    }
                    Text(heroReadoutCaption)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(palette.inkMuted)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 6)

            VStack(alignment: .trailing, spacing: 5) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [palette.chartCyan, palette.chartBlue],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 8, height: 8)
                        .shadow(color: palette.chartCyan.opacity(0.55), radius: 3)

                    TactileCopyableModelName(
                        displayText: shortModelTitle,
                        copyValue: controller.activeModelCopyName,
                        palette: palette,
                        font: .system(size: 13.5, weight: .semibold)
                    ) { copied in
                        controller.copyModelName(copied)
                    }

                    Button {
                        QuickSwitchTabHint.preferred = .inference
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
                    .help("Quick switch Inference or Decisions model")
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

    // MARK: - Calm Compact Decisions Role Pill (Inference is in Hero above)

    private var compactRolePillsRow: some View {
        let isRemote = controller.isDecisionUsingRemoteAPI
        let decisionSlot = controller.draftConfig.roleSlots[.decisions] ?? .unassigned
        let isAssigned = decisionSlot.isAssigned || !controller.jevSettings.selectedBackend.isEmpty
        let decisionName: String = {
            let raw = controller.activeDecisionSummary
            if let slash = raw.lastIndex(of: "/") {
                return String(raw[raw.index(after: slash)...])
            }
            return raw
        }()
        let cacheBadge: (text: String, dot: Color) = {
            if case .externalOwner = controller.jevGatewayState {
                return ("EXT :8096", palette.amber)
            }
            if let stats = controller.decisionCacheStats, stats.totalRequests > 0 {
                return (String(format: "%.0f%% HIT", stats.hitRatePercent), palette.emerald)
            }
            if controller.jevSettings.decisionCacheEnabled {
                return ("CACHE ON", palette.emerald)
            }
            return ("CACHE OFF", palette.inkMuted)
        }()

        return HStack(spacing: 8) {
            Button {
                QuickSwitchTabHint.preferred = .decisions
                controller.toggleOverlay(.modelPicker)
            } label: {
                HStack(spacing: 7) {
                    DecisionBackendPip(
                        isRemoteAPI: isRemote,
                        isAssigned: isAssigned,
                        palette: palette,
                        size: 11
                    )

                    Text("DECISIONS")
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(palette.inkMuted)

                    Text(decisionName)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.ink)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Spacer(minLength: 4)

                    TactileMicroTag(
                        text: cacheBadge.text,
                        palette: palette,
                        dotColor: cacheBadge.dot
                    )

                    Image(systemName: "chevron.down")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(palette.coral)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 6.5)
                .tactileRaised(palette, cornerRadius: 13)
                .contentShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("Quick switch Decision backend (Local Superfluid or Remote API)")
        }
    }

    // MARK: - Recessed 6-Tile Metric Strip Tray (Screenshot 1)

    private var recessedMetricStripTray: some View {
        let slot = controller.primarySlot
        let kvPct = controller.effectiveKVOccupancyPercent
        let tiles: [(key: MetricTileKey, value: String, hasDot: Bool, highlightCoral: Bool)] = [
            (.ram, String(format: "%.0f%%", controller.systemMemory.usedPercent), controller.systemMemory.usedPercent >= 80, false),
            (.rss, String(format: "%.0fG", controller.workerRSSGB), controller.workerRSSGB > 0, false),
            (.kv, String(format: "%.0f%%", kvPct), kvPct > 0, kvPct >= Double(controller.activeConfig.pressureHigh) * 0.85),
            (.warm, String(format: "%.0f%%", controller.metrics.warmPrefixHitPercent), controller.metrics.warmPrefixTokensTotal > 0, false),
            (.ttft, compactTTFT(slot?.ttftLastMs ?? 0), (slot?.ttftLastMs ?? 0) > 0, false),
            (.press, "\(Int(controller.metrics.osPressureEventsTotal))", controller.metrics.osPressureEventsTotal > 0, controller.systemMemory.pressureLevel != .normal)
        ]

        return HStack(spacing: 3) {
            ForEach(tiles, id: \.key) { tile in
                let isSelected = selectedTile == tile.key
                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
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
                                .matchedGeometryEffect(id: "popoverMetricTile", in: metricStripNamespace)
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

    // MARK: - Calm Compact Fleet Optical Card (`Monitor` Mode)

    private var compactFleetOpticalCard: some View {
        let upCount = controller.fleetNodes.filter(\.up).count
        let totalCount = controller.fleetNodes.count
        let clampedFocus = min(controller.selectedFleetNodeIndex, max(totalCount - 1, 0))
        let headerLabel: String = {
            if totalCount > 0 {
                return "LINK F · \(upCount)/\(totalCount) NODES UP"
            }
            if controller.effectiveRole == .nodeJoin {
                return "JOINING FLEET HEAD"
            }
            return "AWAITING LAN NODES"
        }()

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(totalCount > 0 && upCount > 0 ? palette.opticalIce : palette.amber)
                        .frame(width: 5.5, height: 5.5)
                    Text(headerLabel)
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(palette.inkSecondary)
                        .lineLimit(1)
                }

                Spacer()

                Button {
                    controller.openStudio(tab: .fleet)
                } label: {
                    Text("Fleet →")
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(palette.coral)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .tactileRaised(palette, cornerRadius: 9)
                }
                .buttonStyle(.plain)
            }

            CompactOpticalRibbonView(
                nodeCount: max(totalCount, 1),
                focusedIndex: clampedFocus,
                isActive: controller.state.isRunning,
                palette: palette
            )

            if !controller.fleetNodes.isEmpty {
                let visibleNodes = Array(controller.fleetNodes.prefix(4).enumerated())
                HStack(spacing: 4) {
                    ForEach(visibleNodes, id: \.element.id) { idx, node in
                        let isSelected = clampedFocus == idx
                        Button {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                                controller.selectFleetNode(index: idx)
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 4) {
                                    Circle()
                                        .fill(node.up ? palette.opticalIce : palette.amber)
                                        .frame(width: 4.5, height: 4.5)
                                    Text(node.shortName)
                                        .font(.system(size: 10, weight: isSelected ? .semibold : .medium))
                                        .foregroundStyle(isSelected ? palette.ink : palette.inkSecondary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                }
                                Text(String(format: "%.0f t/s · %.0f%%", node.liveDecodeTokS, node.kvOccupancyPercent))
                                    .font(.system(size: 8.5, design: .monospaced).monospacedDigit())
                                    .foregroundStyle(isSelected ? palette.coral : palette.inkMuted)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 5)
                            .background {
                                if isSelected {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(palette.raisedGradient)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .stroke(palette.bevelGradient, lineWidth: 0.8)
                                        )
                                        .shadow(color: palette.outerHighlight, radius: 3, x: -1.5, y: -1.5)
                                        .shadow(color: palette.outerShadow, radius: 4, x: 2, y: 2.5)
                                        .matchedGeometryEffect(id: "miniNodePuck", in: miniNodeNamespace)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(4)
                .tactileWell(palette, cornerRadius: 13)
            }
        }
        .padding(11)
        .tactileWellDeep(palette, cornerRadius: 16)
    }

    // MARK: - Telemetry Wells (Sparkline + KV Cliff + 12h Token Pulse)

    private var telemetryWellsSection: some View {
        let slot = controller.primarySlot
        let kvFrac = controller.effectiveKVOccupancyFraction
        let cliffFrac = Double(min(max(controller.activeConfig.pressureHigh, 10), 99)) / 100.0
        let kvUsed = controller.isFleetHeadActive ? Int(controller.fleetAggregateKVUsed) : (slot?.kvPoolUsed ?? 0)
        let kvTotal = controller.isFleetHeadActive ? Int(controller.fleetAggregateKVTotal) : (slot?.kvPoolTotal ?? 0)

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
                        if kvTotal > 0 {
                            Text("\(Formatters.integerWithCommas(kvUsed)) / \(Formatters.integerWithCommas(kvTotal))")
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

    // MARK: - Sliding Role Mode (`Role` Tab)

    private var roleControlSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(spacing: 6) {
                ForEach(MachineRole.allCases) { role in
                    let isSelected = controller.draftConfig.role == role
                    TactileSledRow(
                        isSelected: isSelected,
                        namespace: roleSledNamespace,
                        sledID: "popoverRoleSled",
                        palette: palette
                    ) {
                        controller.setMachineRole(role)
                    } content: {
                        HStack(spacing: 10) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(isSelected ? AnyShapeStyle(palette.obsidianGradient) : AnyShapeStyle(palette.wellDeep))
                                    .frame(width: 26, height: 26)
                                Image(systemName: roleIconName(role))
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(isSelected ? palette.obsidianFg : palette.inkSecondary)
                            }

                            VStack(alignment: .leading, spacing: 1.5) {
                                Text(role.title)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(palette.ink)
                                Text(role.subtitle)
                                    .font(.system(size: 10))
                                    .foregroundStyle(palette.inkSecondary)
                                    .lineLimit(1)
                            }

                            Spacer(minLength: 6)

                            FleetMachineTotemView(
                                kind: roleRowTotemKind(for: role),
                                palette: palette,
                                size: 28,
                                isHighlighted: isSelected
                            )
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                    }
                }
            }
            .padding(8)
            .tactileWell(palette, cornerRadius: 16)

            if controller.draftConfig.role == .fleetHead {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(controller.fleetToken.isEmpty ? palette.amber : palette.opticalIce)
                                .frame(width: 5.5, height: 5.5)
                            Text("net:\(controller.fleetNetworkID.isEmpty ? "auto" : String(controller.fleetNetworkID.prefix(12)))")
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(palette.ink)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .tactileWellPill(palette)

                        Button {
                            controller.copyFleetToken()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: controller.copiedFleetTokenFeedback ? "checkmark" : "key.fill")
                                    .font(.system(size: 9.5, weight: .semibold))
                                Text(controller.copiedFleetTokenFeedback ? "Copied" : "Copy Key")
                                    .font(.system(size: 10.5, weight: .semibold))
                            }
                            .foregroundStyle(controller.copiedFleetTokenFeedback ? palette.emerald : palette.ink)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .tactileRaised(palette, cornerRadius: 12)
                        }
                        .buttonStyle(.plain)
                    }

                    TactileRecessedField(
                        placeholder: "0.0.0.0:8454",
                        text: $controller.draftConfig.fleetListenAddress,
                        palette: palette,
                        trailingTag: "LINK F"
                    ) {
                        controller.saveSettings()
                    }
                    .onChange(of: controller.draftConfig.fleetListenAddress) { _, _ in
                        controller.saveSettings()
                    }
                }
                .padding(10)
                .tactileWell(palette, cornerRadius: 16)
            } else if controller.draftConfig.role == .nodeJoin {
                VStack(alignment: .leading, spacing: 8) {
                    TactileRockerSwitch(
                        isOn: $controller.draftConfig.followHeadModel,
                        palette: palette,
                        label: "Follow Head Model"
                    )
                    .onChange(of: controller.draftConfig.followHeadModel) { _, _ in
                        controller.saveSettings()
                    }

                    TactileRecessedField(
                        placeholder: "Auto-discover via mDNS (or host:8454)",
                        text: $controller.draftConfig.joinHeadAddress,
                        palette: palette,
                        trailingTag: "HEAD"
                    ) {
                        controller.saveSettings()
                    }
                    .onChange(of: controller.draftConfig.joinHeadAddress) { _, _ in
                        controller.saveSettings()
                    }

                    if !controller.discoveredHeads.isEmpty {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("DISCOVERED LAN HEADS")
                                .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(palette.inkMuted)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    ForEach(controller.discoveredHeads) { head in
                                        Button {
                                            controller.joinDiscoveredHead(head, autoStart: true)
                                        } label: {
                                            HStack(spacing: 5) {
                                                Circle()
                                                    .fill(palette.opticalIce)
                                                    .frame(width: 5, height: 5)
                                                Text(head.instanceName)
                                                    .font(.system(size: 10.5, weight: .semibold))
                                                    .foregroundStyle(palette.ink)
                                                Text(head.linkFEndpoint)
                                                    .font(.system(size: 9.5, design: .monospaced))
                                                    .foregroundStyle(palette.inkSecondary)
                                            }
                                            .padding(.horizontal, 9)
                                            .padding(.vertical, 5)
                                            .tactileRaised(palette, cornerRadius: 11)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(10)
                .tactileWell(palette, cornerRadius: 16)
            }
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

            VStack(spacing: 9) {
                paramRow("Lanes (--max-batch)") {
                    TactileStepperPill(
                        value: $controller.draftConfig.maxBatch,
                        range: 1...32,
                        palette: palette
                    )
                    .onChange(of: controller.draftConfig.maxBatch) { _, _ in
                        controller.saveSettings()
                    }
                }

                paramRow("Context (--max-context)") {
                    TactileRecessedField(
                        placeholder: "auto",
                        text: $controller.draftConfig.maxContext,
                        palette: palette,
                        width: 118,
                        trailingTag: "CTX"
                    ) {
                        controller.saveSettings()
                    }
                    .onChange(of: controller.draftConfig.maxContext) { _, _ in
                        controller.saveSettings()
                    }
                }

                paramRow("Speculation") {
                    TactileSegmentedControl(
                        options: SpeculateOption.allCases,
                        selection: $controller.draftConfig.speculate,
                        palette: palette,
                        horizontalPadding: 8,
                        verticalPadding: 4.5
                    ) { compactSpecLabel($0) }
                    .onChange(of: controller.draftConfig.speculate) { _, _ in
                        controller.saveSettings()
                    }
                }

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("KV Cache Bits")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(palette.inkSecondary)
                        if let eff = controller.props?.effectiveKVPool {
                            TactileMicroTag(text: "eff \(eff)", palette: palette)
                        }
                        Spacer()
                    }
                    TactileSegmentedControl(
                        options: KVBitsOption.allCases,
                        selection: $controller.draftConfig.kvBits,
                        palette: palette,
                        horizontalPadding: 8,
                        verticalPadding: 4.5,
                        expandEqually: true
                    ) { compactKVBitsLabel($0) }
                    .onChange(of: controller.draftConfig.kvBits) { _, _ in
                        controller.saveSettings()
                    }
                }

                paramRow("Port & Parking") {
                    HStack(spacing: 10) {
                        TactileRecessedField(
                            placeholder: "8453",
                            text: $portText,
                            palette: palette,
                            width: 102,
                            trailingTag: "PORT"
                        ) {
                            commitPortText()
                        }
                        .onAppear {
                            portText = String(controller.draftConfig.port)
                        }
                        .onChange(of: controller.draftConfig.port) { _, newPort in
                            if Int(portText) != newPort {
                                portText = String(newPort)
                            }
                        }
                        .onChange(of: portText) { _, newValue in
                            let digits = newValue.filter(\.isNumber)
                            if digits != newValue {
                                portText = digits
                                return
                            }
                            if let parsed = Int(digits), parsed > 0, parsed <= 65535, parsed != controller.draftConfig.port {
                                controller.draftConfig.port = parsed
                                controller.saveSettings()
                            }
                        }

                        TactileRockerSwitch(
                            isOn: $controller.draftConfig.park,
                            palette: palette,
                            label: "Park"
                        )
                        .onChange(of: controller.draftConfig.park) { _, _ in
                            controller.saveSettings()
                        }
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

            Button {
                controller.toggleLoginItem()
            } label: {
                HStack(spacing: 5) {
                    Circle()
                        .fill(controller.launchAtLogin ? palette.coral : palette.inkMuted.opacity(0.45))
                        .frame(width: 5.5, height: 5.5)
                        .shadow(
                            color: controller.launchAtLogin ? palette.coral.opacity(0.55) : .clear,
                            radius: controller.launchAtLogin ? 3 : 0
                        )
                    Text("Login")
                        .font(.system(size: 10.5, weight: controller.launchAtLogin ? .semibold : .medium))
                        .foregroundStyle(controller.launchAtLogin ? palette.ink : palette.inkSecondary)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3.5)
                .tactileWellPill(palette)
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .help(controller.launchAtLogin ? "Disable launch at login" : "Enable launch at login")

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

    private var heroTotemKind: FleetTotemKind {
        switch controller.effectiveRole {
        case .standalone:
            return .standalone
        case .fleetHead:
            return .fleetHead(connectedCount: controller.fleetNodes.filter(\.up).count)
        case .nodeJoin:
            return .joinedNode(
                activeLanes: controller.activeConfig.maxBatch,
                maxLanes: max(controller.activeConfig.maxBatch, 1),
                isUp: controller.state.isRunning
            )
        }
    }

    private func roleRowTotemKind(for role: MachineRole) -> FleetTotemKind {
        switch role {
        case .standalone:
            return .standalone
        case .fleetHead:
            return .fleetHead(connectedCount: controller.fleetNodes.filter(\.up).count)
        case .nodeJoin:
            return .joinedNode(
                activeLanes: controller.draftConfig.maxBatch,
                maxLanes: max(controller.draftConfig.maxBatch, 1),
                isUp: controller.effectiveRole == .nodeJoin ? controller.state.isRunning : true
            )
        }
    }

    private func roleIconName(_ role: MachineRole) -> String {
        switch role {
        case .standalone: "cpu"
        case .fleetHead: "point.3.connected.trianglepath.dotted"
        case .nodeJoin: "arrow.triangle.branch"
        }
    }

    private func compactSpecLabel(_ opt: SpeculateOption) -> String {
        switch opt {
        case .auto: "Auto"
        case .off: "Off"
        case .mtpHead: "MTP"
        case .promptLookup: "Lookup"
        }
    }

    private func compactKVBitsLabel(_ opt: KVBitsOption) -> String {
        switch opt {
        case .auto: "Auto"
        case .q4: "Q4"
        case .q8: "Q8"
        case .f16: "F16"
        case .q84: "8/4"
        }
    }

    private func commitPortText() {
        let digits = portText.filter(\.isNumber)
        if let parsed = Int(digits), parsed > 0, parsed <= 65535 {
            controller.draftConfig.port = parsed
            controller.saveSettings()
        } else {
            portText = String(controller.draftConfig.port)
        }
    }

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
            let tok = controller.effectiveDecodeTokS
            if tok > 0 {
                return String(format: "%.1f", tok)
            }
            let kv = controller.effectiveKVOccupancyPercent
            if kv > 0 {
                return String(format: "%.0f%%", kv)
            }
            return "0.0"
        }
    }

    private var heroReadoutUnit: String {
        if case .running = controller.state {
            if controller.effectiveDecodeTokS > 0 {
                return controller.isFleetHeadActive ? "Σ tok/s" : "tok/s"
            }
            if controller.effectiveKVOccupancyPercent > 0 {
                return "KV"
            }
            return controller.isFleetHeadActive ? "Σ tok/s" : "tok/s"
        }
        return ""
    }

    private var heroReadoutCaption: String {
        switch controller.state {
        case .running(let adopted, let pid):
            if controller.isFleetHeadActive {
                let up = controller.fleetNodes.filter(\.up).count
                return "FLEET AGGREGATE · \(up)/\(controller.fleetNodes.count) NODES UP"
            }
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
            if controller.isFleetHeadActive {
                return String(format: "%.1f%% aggregate", controller.effectiveKVOccupancyPercent)
            }
            return maxCtx > 0
                ? "\(Formatters.compactTokens(Double(pos))) / \(Formatters.compactTokens(Double(maxCtx))) ctx"
                : String(format: "%.1f%% used", controller.effectiveKVOccupancyPercent)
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
    @State private var selectedTab: QuickSwitchTab = QuickSwitchTabHint.preferred

    private var palette: TactilePalette {
        TactilePalette.resolve(mode: controller.appearanceMode, systemScheme: systemColorScheme)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                TactileSegmentedControl(
                    options: QuickSwitchTab.allCases,
                    selection: $selectedTab,
                    palette: palette,
                    horizontalPadding: 12,
                    verticalPadding: 5,
                    expandEqually: true
                ) { $0.rawValue }
            }
            .padding(.horizontal, 10)
            .padding(.top, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    if selectedTab == .inference {
                        inferenceQuickList
                    } else {
                        decisionsQuickList
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
            }
            .frame(maxHeight: 290)

            Divider().overlay(palette.divider)

            HStack {
                Button {
                    controller.closeOverlay(.modelPicker)
                    controller.modelsSubTab = .roleSlots
                    controller.expandedRoleSlot = selectedTab == .decisions ? .decisions : .inference
                    controller.openStudio(tab: .models)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "square.stack.3d.down.right")
                        Text("Open Models…")
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(palette.inkMuted)
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.coral)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 10)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(width: 344)
        .background(palette.surface)
        .preferredColorScheme(controller.appearanceMode.swiftUIColorScheme)
        .onAppear {
            selectedTab = QuickSwitchTabHint.preferred
        }
    }

    @ViewBuilder
    private var inferenceQuickList: some View {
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

    @ViewBuilder
    private var decisionsQuickList: some View {
        let decisionSlot = controller.draftConfig.roleSlots[.decisions] ?? .unassigned

        if case .externalOwner(let pid) = controller.jevGatewayState {
            HStack(spacing: 8) {
                Circle().fill(palette.amber).frame(width: 6, height: 6)
                Text("External :8096\(pid.map { " (\($0))" } ?? "")")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(palette.ink)
                Spacer()
                Button("Take Over") {
                    controller.takeOverJevGateway()
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(palette.obsidianFg)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(Capsule().fill(palette.obsidianGradient))
            }
            .padding(8)
            .tactileWell(palette, cornerRadius: 12)
        }

        sectionHeader("LOCAL · SUPERFLUID DECISIONS")
        let localChoices = quickDecisionLocalChoices()
        if localChoices.isEmpty {
            Text("No local Superfluid models installed yet.")
                .font(.caption2)
                .foregroundStyle(palette.inkMuted)
                .padding(.vertical, 4)
        } else {
            ForEach(localChoices, id: \.specifier) { item in
                let isSelected = decisionSlot.localModelSpecifier == item.specifier
                Button {
                    controller.assignLocalModel(item.specifier, to: .decisions, runtime: .auto)
                    controller.closeOverlay(.modelPicker)
                } label: {
                    HStack(spacing: 8) {
                        DecisionBackendPip(isRemoteAPI: false, isAssigned: true, palette: palette, size: 11)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.title)
                                .font(.caption.weight(isSelected ? .bold : .medium))
                                .foregroundStyle(palette.ink)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Text("superfluid:\(item.title)")
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundStyle(palette.inkSecondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        if isSelected {
                            Image(systemName: "checkmark")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(palette.coral)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .tactileRaised(palette, cornerRadius: 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }

        sectionHeader("REMOTE DECISION APIS")
        if controller.remoteAPIProfiles.isEmpty {
            Text("No remote API profiles configured.")
                .font(.caption2)
                .foregroundStyle(palette.inkMuted)
                .padding(.vertical, 4)
        } else {
            ForEach(controller.remoteAPIProfiles) { profile in
                let isSelected = decisionSlot.remoteProfileID == profile.id
                Button {
                    controller.assignRemoteProfileToDecisions(profile.id)
                    controller.closeOverlay(.modelPicker)
                } label: {
                    HStack(spacing: 8) {
                        DecisionBackendPip(isRemoteAPI: true, isAssigned: true, palette: palette, size: 11)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(profile.name)
                                .font(.caption.weight(isSelected ? .bold : .medium))
                                .foregroundStyle(palette.ink)
                                .lineLimit(1)
                            Text("\(profile.hostDisplay)\(profile.model.isEmpty ? "" : " · \(profile.model)")")
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundStyle(palette.inkSecondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        Spacer(minLength: 4)
                        if isSelected {
                            Image(systemName: "checkmark")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(palette.coral)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .tactileRaised(palette, cornerRadius: 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func quickDecisionLocalChoices() -> [(specifier: String, title: String)] {
        var seen = Set<String>()
        var result: [(specifier: String, title: String)] = []
        if let assigned = controller.draftConfig.roleSlots[.decisions]?.localModelSpecifier, !assigned.isEmpty {
            let short = assigned.split(separator: "/").last.map(String.init) ?? assigned
            if seen.insert(assigned).inserted {
                result.append((assigned, short))
            }
        }
        if let inf = controller.draftConfig.roleSlots[.inference]?.localModelSpecifier, !inf.isEmpty {
            let short = inf.split(separator: "/").last.map(String.init) ?? inf
            if seen.insert(inf).inserted {
                result.append((inf, short))
            }
        }
        for dl in controller.catalogResponse.downloaded {
            if seen.insert(dl.id).inserted {
                result.append((dl.id, dl.displayName))
            }
        }
        for local in controller.localModels {
            if seen.insert(local.path).inserted {
                result.append((local.path, local.displayName))
            }
        }
        return result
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
            actionRow("JEV Gateway Log (:8096)", icon: "bolt.horizontal.circle") {
                controller.openInFinder(controller.jevGatewayLogURL)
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
