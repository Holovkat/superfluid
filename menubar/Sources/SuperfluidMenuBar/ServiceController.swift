import AppKit
import Foundation
import SuperfluidMenuBarCore
import SwiftUI

public enum StudioTab: String, CaseIterable, Identifiable, Sendable {
    case overview = "Overview"
    case fleet = "Fleet"
    case charts = "Charts"
    case catalog = "Catalog"
    case folders = "Folders"
    case parameters = "Params & Runtimes"

    public var id: String { rawValue }

    public var icon: String {
        switch self {
        case .overview: "square.grid.2x2"
        case .fleet: "point.3.connected.trianglepath.dotted"
        case .charts: "waveform.path.ecg"
        case .catalog: "square.stack.3d.down.right"
        case .folders: "folder.badge.gearshape"
        case .parameters: "slider.horizontal.3"
        }
    }
}

public enum ChartTimeRange: String, CaseIterable, Identifiable, Sendable {
    case live5m = "Live 5m"
    case oneHour = "1h"
    case twelveHours = "12h"

    public var id: String { rawValue }

    public var seconds: TimeInterval {
        switch self {
        case .live5m: 5 * 60
        case .oneHour: 3600
        case .twelveHours: 12 * 3600
        }
    }
}

public enum MenuPopoverSlot: Sendable {
    case modelPicker
    case logs
}

@MainActor
final class ServiceController: NSObject, ObservableObject {
    // MARK: - Published State

    @Published var state: ServerLifecycleState = .stopped
    @Published var draftConfig: ServerConfig
    @Published private(set) var activeConfig: ServerConfig
    @Published var watchedFolders: [String]
    @Published var customModelPaths: [String]

    @Published private(set) var health: HealthResponse?
    @Published private(set) var props: PropsResponse?
    @Published private(set) var slots: [SlotInfo] = []
    @Published private(set) var metrics: PrometheusMetrics = PrometheusMetrics()
    @Published private(set) var fleetNodes: [FleetNodeInfo] = []
    @Published private(set) var discoveredHeads: [DiscoveredFleetHead] = []
    @Published var selectedFleetNodeIndex: Int = 0
    @Published private(set) var fleetToken: String = ""
    @Published private(set) var fleetNetworkID: String = ""
    @Published var copiedFleetTokenFeedback: Bool = false
    @Published var opticalWaveTrigger: Int = 0
    @Published private(set) var adoptedInfo: AdoptedProcessInfo?
    @Published private(set) var systemMemory: SystemMemorySnapshot = SystemMemorySampler.sample()
    @Published private(set) var lastChecked: Date?

    @Published private(set) var liveSamples: [TelemetrySample] = []
    @Published private(set) var chartSamples: [TelemetrySample] = []
    @Published var selectedChartRange: ChartTimeRange = .live5m {
        didSet { reloadChartSamples() }
    }
    @Published private(set) var pulseSnapshot: TokenPulseSnapshot?

    @Published private(set) var catalogResponse: ModelsCatalogResponse = ModelsCatalogResponse()
    @Published private(set) var isLoadingCatalog = false
    @Published private(set) var catalogError: String?

    @Published var catalogSourceMode: CatalogSourceMode = .basertCatalog
    @Published var hfFilter: HFRuntimeFilter = .all
    @Published var hfSearchQuery: String = ""
    @Published private(set) var hfModels: [HFHubModel] = []
    @Published private(set) var isSearchingHF = false
    @Published private(set) var hfSearchError: String?
    @Published private(set) var hfRepoDetails: [String: HFRepoDetail] = [:]
    @Published private(set) var loadingHFRepoIDs: Set<String> = []
    @Published var selectedHFQuantByRepo: [String: String] = [:]

    @Published private(set) var localModels: [LocalDiscoveredModel] = []
    @Published private(set) var isScanningFolders = false

    @Published private(set) var runtimes: [RuntimeInfo] = []
    @Published private(set) var isLoadingRuntimes = false
    @Published private(set) var installingRuntimeID: String?
    @Published private(set) var runtimeInstallLog: [String] = []
    @Published private(set) var runtimeInstallError: String?

    @Published var selectedStudioTab: StudioTab = .overview
    @Published var studioSearchQuery: String = ""
    @Published var appearanceMode: AppearanceMode
    @Published var launchAtLogin: Bool = LoginItemManager.isEnabled
    @Published var actionError: String?
    @Published var copiedEndpointFeedback = false
    @Published private(set) var copiedModelName: String?
    @Published var lastServeLogTail: String = ""

    /// Runtime installation confirmation prompt when pulling a model whose runtime is not yet installed.
    @Published var pendingRuntimeInstallPrompt: (runtimeID: String, modelSpecifier: String)?

    // MARK: - Internal Handles

    private let httpClient = SuperfluidHTTPClient()
    private let hfHubClient = HuggingFaceHubClient()
    private let telemetryStore = TelemetryStore()
    private let bonjourBrowser = BonjourFleetBrowser()
    private var previousNodeDecodeCounts: [String: (tokens: UInt64, at: Date)] = [:]
    private var hfSearchTask: Task<Void, Never>?
    private var copiedModelResetTask: Task<Void, Never>?
    private var managedProcess: Process?
    private var managedPID: Int32?
    private var serveLogHandle: FileHandle?
    private var pollingTask: Task<Void, Never>?
    private var tickCounter: Int = 0
    private var hasAdoptedInitialServer = false

    private var overlays: [MenuPopoverSlot: NSPopover] = [:]
    private var anchorViews: [MenuPopoverSlot: NSView] = [:]
    private var studioWindow: NSWindow?

    // MARK: - Computed Properties

    var hasPendingChanges: Bool {
        state.isRunning && draftConfig.normalized() != activeConfig.normalized()
    }

    var primarySlot: SlotInfo? {
        slots.first
    }

    var effectiveRole: MachineRole {
        state.isRunning ? activeConfig.role : draftConfig.role
    }

    var isFleetHeadActive: Bool {
        (state.isRunning && activeConfig.role == .fleetHead) || metrics.isFleetHead || !fleetNodes.isEmpty
    }

    var focusedFleetNode: FleetNodeInfo? {
        guard !fleetNodes.isEmpty else { return nil }
        if selectedFleetNodeIndex >= 0 && selectedFleetNodeIndex < fleetNodes.count {
            return fleetNodes[selectedFleetNodeIndex]
        }
        return fleetNodes.first
    }

    var fleetTotalDecodeTokS: Double {
        fleetNodes.reduce(0) { $0 + $1.liveDecodeTokS }
    }

    var fleetActiveLanes: Int {
        fleetNodes.filter(\.up).reduce(0) { $0 + $1.lanesActive }
    }

    var fleetTotalLanes: Int {
        fleetNodes.filter(\.up).reduce(0) { $0 + $1.effectiveMaxLanes }
    }

    var fleetAggregateKVUsed: UInt64 {
        fleetNodes.filter(\.up).reduce(0) { $0 + $1.kvBlocksUsed }
    }

    var fleetAggregateKVTotal: UInt64 {
        fleetNodes.filter(\.up).reduce(0) { $0 + $1.kvBlocksTotal }
    }

    var fleetAggregateKVOccupancyFraction: Double {
        fleetAggregateKVTotal > 0 ? min(max(Double(fleetAggregateKVUsed) / Double(fleetAggregateKVTotal), 0), 1) : 0
    }

    var fleetAggregateKVOccupancyPercent: Double {
        fleetAggregateKVOccupancyFraction * 100.0
    }

    var effectiveDecodeTokS: Double {
        isFleetHeadActive ? fleetTotalDecodeTokS : (primarySlot?.decodeTokS ?? 0)
    }

    var effectiveKVOccupancyFraction: Double {
        isFleetHeadActive ? fleetAggregateKVOccupancyFraction : (primarySlot?.kvOccupancyFraction ?? 0)
    }

    var effectiveKVOccupancyPercent: Double {
        effectiveKVOccupancyFraction * 100.0
    }

    var activeModelDisplayName: String {
        if state.isRunning {
            if let propModel = props?.activeModelName, !propModel.isEmpty {
                return propModel
            }
            if !activeConfig.model.isEmpty {
                return activeConfig.model
            }
        }
        if !draftConfig.model.isEmpty {
            return draftConfig.model
        }
        if !activeConfig.model.isEmpty {
            return activeConfig.model
        }
        return "No model selected"
    }

    /// Canonical model identifier (including namespace) to copy when clicking the active model name.
    var activeModelCopyName: String {
        if state.isRunning, let propModel = props?.activeModelName, !propModel.isEmpty {
            return propModel
        }
        let raw = !draftConfig.model.isEmpty ? draftConfig.model : activeConfig.model
        guard !raw.isEmpty else { return "" }
        if let dl = catalogResponse.downloaded.first(where: { $0.id == raw }) {
            return dl.displayName
        }
        if let local = localModels.first(where: { $0.path == raw }) {
            return local.displayName
        }
        return raw
    }

    var activeRuntimeSummary: String {
        var parts: [String] = []
        if state.isRunning, let props {
            parts.append(props.runtimeID)
            parts.append(props.backendName)
            if let ctx = props.maxContext, ctx > 0 {
                parts.append("\(Formatters.integerWithCommas(ctx)) ctx")
            }
            if let kvPool = props.effectiveKVPool, !kvPool.isEmpty {
                parts.append("\(kvPool) KV")
            }
        } else {
            let inferred = draftConfig.runtime == .auto
                ? SuperfluidCLI.inferRuntime(for: draftConfig.model)
                : draftConfig.runtime.rawValue
            parts.append(inferred)
            parts.append("metal")
            if draftConfig.maxContext != "auto" && !draftConfig.maxContext.isEmpty {
                parts.append("\(draftConfig.maxContext) ctx")
            }
            if draftConfig.kvBits != .auto {
                parts.append("kv-\(draftConfig.kvBits.rawValue)")
            }
        }
        return parts.joined(separator: " · ")
    }

    var metalMemoryBudgetGB: Double {
        for rt in runtimes {
            if let gb = rt.parsedMemoryBudgetGB {
                return gb
            }
        }
        // Fallback: Apple Silicon unified memory Metal budget (~74% of system RAM, 47.3 GB on 64 GB).
        let total = systemMemory.totalGB
        if total >= 60 && total <= 68 { return 47.3 }
        return (total * 0.74 * 10).rounded() / 10
    }

    var workerRSSGB: Double {
        adoptedInfo?.workerRSSGigabytes ?? 0
    }

    var serveLogURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/Superfluid Menu Bar/superfluid-serve.log")
    }

    var superfluidSessionsURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".superfluid/sessions", isDirectory: true)
    }

    var baseRTCacheURL: URL {
        URL(fileURLWithPath: AppSettings.resolvedBaseRTModelsPath(), isDirectory: true)
    }

    var telemetryDatabaseURL: URL {
        telemetryStore.databaseURL
    }

    var currentRunningPID: Int32? {
        if let managed = managedProcess, managed.isRunning {
            return managed.processIdentifier
        }
        return adoptedInfo?.pid
    }

    // MARK: - Init

    override init() {
        let hadSavedSettings = FileManager.default.fileExists(atPath: SettingsStore.settingsURL.path)
        let saved = SettingsStore.load()
        self.draftConfig = saved.serverConfig
        self.activeConfig = saved.serverConfig
        self.watchedFolders = saved.watchedFolders
        self.customModelPaths = saved.customModelPaths
        self.appearanceMode = saved.appearanceMode
        self.hasAdoptedInitialServer = hadSavedSettings
        super.init()

        // Seed recent telemetry from SQLite so charts aren't empty on restart.
        let fiveMinAgo = Date().addingTimeInterval(-5 * 60)
        self.liveSamples = telemetryStore.samples(since: fiveMinAgo, until: Date(), maxPoints: 180)
        self.chartSamples = self.liveSamples
        self.pulseSnapshot = telemetryStore.pulseSnapshot()

        let initialToken = FleetTokenManager.readToken() ?? ""
        self.fleetToken = initialToken
        self.fleetNetworkID = FleetTokenManager.networkID(for: initialToken) ?? ""

        bonjourBrowser.onUpdate = { [weak self] heads in
            self?.discoveredHeads = heads
        }
        bonjourBrowser.start()

        refreshCatalog(forceRefresh: false)
        refreshRuntimes()
        scanLocalFolders()
        searchHuggingFace()
        startPollingLoop()
    }

    // MARK: - Persistence

    func saveSettings() {
        let settings = AppSettings(
            serverConfig: draftConfig.normalized(),
            watchedFolders: watchedFolders,
            customModelPaths: customModelPaths,
            appearanceMode: appearanceMode
        )
        try? SettingsStore.save(settings)
    }

    func setAppearanceMode(_ mode: AppearanceMode) {
        appearanceMode = mode
        applyAppearanceToWindows()
        saveSettings()
    }

    func cycleAppearanceMode() {
        setAppearanceMode(appearanceMode.nextCycled)
    }

    func applyAppearanceToWindows() {
        let appearance = appearanceMode.nsAppearance
        studioWindow?.appearance = appearance
        for popover in overlays.values {
            popover.appearance = appearance
        }
    }

    var designShowcaseURL: URL {
        URL(fileURLWithPath: "/Volumes/Seagate/workspace/Superfluid/menubar/designs/showcase.html")
    }

    func openDesignShowcase() {
        if FileManager.default.fileExists(atPath: designShowcaseURL.path) {
            NSWorkspace.shared.open(designShowcaseURL)
        }
    }

    // MARK: - Polling & Live Telemetry

    private func startPollingLoop() {
        pollingTask?.cancel()
        pollingTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                await self.pollOnce()
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    func pollOnce() async {
        let targetHost = activeConfig.host
        let targetPort = activeConfig.port
        let draftHost = draftConfig.host
        let draftPort = draftConfig.port
        let baseURL = activeConfig.baseURL

        // Gather host memory + ps inspection off the main actor.
        let (memSnap, psInfo) = await Task.detached(priority: .utility) { () -> (SystemMemorySnapshot, AdoptedProcessInfo?) in
            let mem = SystemMemorySampler.sample()
            let ps = SystemMemorySampler.inspectRunningServer(targetHost: targetHost, targetPort: targetPort)
                ?? SystemMemorySampler.inspectRunningServer(targetHost: draftHost, targetPort: draftPort)
            return (mem, ps)
        }.value

        self.systemMemory = memSnap
        self.adoptedInfo = psInfo

        let isManagedRunning = managedProcess?.isRunning == true
        let isNodeJoinProcess = (psInfo?.parsedConfig.role == .nodeJoin) || (isManagedRunning && activeConfig.role == .nodeJoin)
        var fetchedMetrics: PrometheusMetrics? = nil

        if isNodeJoinProcess {
            let adopted = !isManagedRunning
            let pid = isManagedRunning ? managedProcess?.processIdentifier : psInfo?.pid

            if let psInfo, !isManagedRunning {
                self.activeConfig = psInfo.parsedConfig
                if !self.hasAdoptedInitialServer {
                    self.draftConfig = psInfo.parsedConfig
                    self.hasAdoptedInitialServer = true
                    self.saveSettings()
                }
            }

            self.health = nil
            self.props = nil
            self.slots = []

            switch self.state {
            case .draining, .pulling:
                break
            default:
                let wasRunning = self.state.isRunning
                self.state = .running(adopted: adopted, pid: pid)
                if !wasRunning {
                    self.refreshCatalog(forceRefresh: false)
                    self.scanLocalFolders()
                }
            }

            let remoteHeadURL = resolveRemoteFleetHeadHTTPURL(joinHeadAddress: self.activeConfig.joinHeadAddress)
            let client = self.httpClient
            var remoteNodes: [FleetNodeInfo] = []
            if let remoteHeadURL {
                let remoteResult = await Task.detached(priority: .utility) { () -> (PrometheusMetrics?, [FleetNodeInfo]) in
                    async let metricsTask = try? client.fetchMetrics(baseURL: remoteHeadURL)
                    async let nodesTask = try? client.fetchFleetNodes(baseURL: remoteHeadURL)
                    let (m, n) = await (metricsTask, nodesTask)
                    return (m, n ?? [])
                }.value
                fetchedMetrics = remoteResult.0
                remoteNodes = remoteResult.1
            }

            let now = Date()
            self.lastChecked = now
            if let fetchedMetrics {
                self.metrics = fetchedMetrics
            }
            self.updateFleetNodes(
                rawNodes: remoteNodes,
                metricSnapshots: fetchedMetrics?.fleetNodeMetrics ?? [],
                now: now
            )
        } else {
            // Determine endpoint to query: prefer adopted process's host:port if live, else activeConfig.
            let probeBaseURL = psInfo?.parsedConfig.baseURL ?? baseURL

            // Probe HTTP endpoints concurrently.
            let client = self.httpClient
            let httpResult = await Task.detached(priority: .utility) { () -> (HealthResponse?, PropsResponse?, [SlotInfo], PrometheusMetrics?, [FleetNodeInfo]) in
                guard let health = try? await client.fetchHealth(baseURL: probeBaseURL) else {
                    return (nil, nil, [], nil, [])
                }
                async let propsTask = try? client.fetchProps(baseURL: probeBaseURL)
                async let slotsTask = try? client.fetchSlots(baseURL: probeBaseURL)
                async let metricsTask = try? client.fetchMetrics(baseURL: probeBaseURL)
                async let fleetNodesTask = try? client.fetchFleetNodes(baseURL: probeBaseURL)
                let (p, s, m, fn) = await (propsTask, slotsTask, metricsTask, fleetNodesTask)
                return (health, p, s ?? [], m, fn ?? [])
            }.value

            let (fetchedHealth, fetchedProps, fetchedSlots, fetchedMetricsResult, fetchedNodes) = httpResult
            let now = Date()
            self.lastChecked = now
            fetchedMetrics = fetchedMetricsResult

            if let fetchedHealth, fetchedHealth.isAlive {
                self.health = fetchedHealth
                self.props = fetchedProps
                self.slots = fetchedSlots
                if let fetchedMetricsResult {
                    self.metrics = fetchedMetricsResult
                }
                self.updateFleetNodes(
                    rawNodes: fetchedNodes,
                    metricSnapshots: fetchedMetricsResult?.fleetNodeMetrics ?? [],
                    now: now
                )

                let adopted = !isManagedRunning
                let pid = isManagedRunning ? managedProcess?.processIdentifier : psInfo?.pid

                if let psInfo, adopted {
                    self.activeConfig = psInfo.parsedConfig
                    // On first launch (before user edits settings), mirror the adopted live server into draftConfig
                    // so the UI matches the running server cleanly without a false "Pending changes" warning.
                    if !self.hasAdoptedInitialServer {
                        self.draftConfig = psInfo.parsedConfig
                        self.hasAdoptedInitialServer = true
                        self.saveSettings()
                    }
                } else if !isManagedRunning && !self.hasAdoptedInitialServer, let propModel = fetchedProps?.activeModelName {
                    var inferred = self.activeConfig
                    inferred.model = propModel
                    self.activeConfig = inferred
                    self.draftConfig = inferred
                    self.hasAdoptedInitialServer = true
                }

                if case .draining = self.state {
                    // Stay in draining state until endpoint drops or process exits.
                } else {
                    let wasRunning = self.state.isRunning
                    self.state = .running(adopted: adopted, pid: pid)
                    if !wasRunning {
                        // Refresh downloaded models & local folders after a new pull/start lands.
                        self.refreshCatalog(forceRefresh: false)
                        self.scanLocalFolders()
                    }
                }
            } else {
                self.health = nil
                self.props = nil
                self.slots = []
                self.fleetNodes = []
                self.previousNodeDecodeCounts = [:]
                self.selectedFleetNodeIndex = 0
                if case .draining = self.state {
                    if psInfo == nil && !isManagedRunning {
                        self.state = .stopped
                    }
                } else if case .pulling = self.state {
                    if !isManagedRunning {
                        self.state = .stopped
                    }
                } else if case .starting = self.state {
                    if !isManagedRunning && psInfo == nil {
                        self.state = .stopped
                    }
                } else if case .failed = self.state {
                    // Keep failure banner visible until user retries or server comes up.
                } else if psInfo != nil {
                    // Process exists in ps but HTTP isn't ready yet (loading weights into Metal).
                    self.state = .starting
                } else {
                    self.state = .stopped
                }
            }
        }

        // Record live telemetry sample to SQLite and memory ring buffer.
        let primarySlot = self.slots.first
        let kvPoolUsed = self.isFleetHeadActive ? Int(self.fleetAggregateKVUsed) : (primarySlot?.kvPoolUsed ?? 0)
        let kvPoolTotal = self.isFleetHeadActive ? Int(self.fleetAggregateKVTotal) : (primarySlot?.kvPoolTotal ?? 0)
        let sample = TelemetrySample(
            timestamp: memSnap.timestamp,
            systemUsedPercent: memSnap.usedPercent,
            systemUsedGB: memSnap.usedGB,
            systemTotalGB: memSnap.totalGB,
            pressureLevel: memSnap.pressureLevel,
            workerRSSGB: psInfo?.workerRSSGigabytes ?? 0,
            kvPoolUsed: kvPoolUsed,
            kvPoolTotal: kvPoolTotal,
            kvOccupancyPercent: self.effectiveKVOccupancyPercent,
            prefillTokS: primarySlot?.prefillTokS ?? 0,
            decodeTokS: self.effectiveDecodeTokS,
            ttftMs: primarySlot?.ttftLastMs ?? 0,
            prefillTokensTotal: fetchedMetrics?.prefillTokensTotal ?? self.metrics.prefillTokensTotal,
            decodeTokensTotal: fetchedMetrics?.decodeTokensTotal ?? self.metrics.decodeTokensTotal,
            warmPrefixTokensTotal: fetchedMetrics?.warmPrefixTokensTotal ?? self.metrics.warmPrefixTokensTotal,
            coldAdmissionsTotal: fetchedMetrics?.coldAdmissionsTotal ?? self.metrics.coldAdmissionsTotal,
            osPressureEventsTotal: fetchedMetrics?.osPressureEventsTotal ?? self.metrics.osPressureEventsTotal,
            pressureEvictionsTotal: fetchedMetrics?.pressureEvictionsTotal ?? self.metrics.pressureEvictionsTotal,
            modelName: self.props?.activeModelName ?? self.activeConfig.model
        )

        self.liveSamples.append(sample)
        if self.liveSamples.count > 180 {
            self.liveSamples.removeFirst(self.liveSamples.count - 180)
        }
        if self.selectedChartRange == .live5m {
            self.chartSamples = self.liveSamples
        }

        let store = self.telemetryStore
        let shouldRefreshPulse = (self.tickCounter % 5 == 0) || self.pulseSnapshot == nil
        let shouldReloadHistorical = (self.tickCounter % 5 == 0) && self.selectedChartRange != .live5m
        let range = self.selectedChartRange
        self.tickCounter += 1

        let (newPulse, historicalSamples) = await Task.detached(priority: .utility) { () -> (TokenPulseSnapshot?, [TelemetrySample]?) in
            store.record(sample)
            let pulse = shouldRefreshPulse ? store.pulseSnapshot() : nil
            let hist = shouldReloadHistorical
                ? store.samples(since: Date().addingTimeInterval(-range.seconds), until: Date(), maxPoints: 360)
                : nil
            return (pulse, hist)
        }.value

        if let newPulse {
            self.pulseSnapshot = newPulse
        }
        if let historicalSamples {
            self.chartSamples = historicalSamples
        }
    }

    func reloadChartSamples() {
        if selectedChartRange == .live5m {
            chartSamples = liveSamples
            return
        }
        let range = selectedChartRange
        let store = telemetryStore
        Task.detached(priority: .utility) {
            let loaded = store.samples(since: Date().addingTimeInterval(-range.seconds), until: Date(), maxPoints: 360)
            await MainActor.run {
                if self.selectedChartRange == range {
                    self.chartSamples = loaded
                }
            }
        }
    }

    // MARK: - Server Lifecycle Controls

    func startServer() {
        guard !state.isBusyTransition else { return }
        if state.isRunning {
            restartServer()
            return
        }

        let config = draftConfig.normalized()
        let allowsEmptyModel = (config.role == .nodeJoin && config.followHeadModel)
        guard allowsEmptyModel || !config.model.isEmpty || !config.modelDir.isEmpty else {
            actionError = "Select a model or model directory before starting."
            return
        }
        guard let binaryPath = SuperfluidCLI.resolveExecutable() else {
            state = .failed("superfluid CLI not found")
            actionError = SuperfluidCLIError.binaryNotFound.localizedDescription
            return
        }

        if config.role == .fleetHead {
            ensureFleetToken()
        }

        actionError = nil
        pendingRuntimeInstallPrompt = nil
        saveSettings()
        activeConfig = config
        state = .starting
        lastServeLogTail = ""

        do {
            try FileManager.default.createDirectory(
                at: serveLogURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            if !FileManager.default.fileExists(atPath: serveLogURL.path) {
                FileManager.default.createFile(atPath: serveLogURL.path, contents: nil)
            }
            let logFile = try FileHandle(forWritingTo: serveLogURL)
            try logFile.seekToEnd()
            let header = "\n--- [\(ISO8601DateFormatter().string(from: Date()))] \(CLIArgumentBuilder.shellPreview(executable: binaryPath, config: config)) ---\n"
            if let data = header.data(using: .utf8) {
                logFile.write(data)
            }
            serveLogHandle = logFile

            let process = Process()
            process.executableURL = URL(fileURLWithPath: binaryPath)
            process.arguments = CLIArgumentBuilder.buildLaunchArguments(for: config)
            process.environment = SuperfluidCLI.environment()

            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe

            let reader = pipe.fileHandleForReading
            let logWriteHandle = logFile
            let lineBuffer = LockedLineBuffer()

            reader.readabilityHandler = { [weak self] handle in
                let chunk = handle.availableData
                guard !chunk.isEmpty else { return }
                logWriteHandle.write(chunk)
                for text in lineBuffer.appendAndExtractLines(chunk) {
                    let progress = PullProgressParser.parse(line: text)
                    Task { @MainActor [weak self] in
                        guard let self else { return }
                        self.lastServeLogTail = text
                        if let progress, !self.state.isRunning {
                            self.state = .pulling(progress)
                        }
                    }
                }
            }

            process.terminationHandler = { [weak self] exited in
                reader.readabilityHandler = nil
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if self.managedProcess === exited {
                        self.managedProcess = nil
                        self.managedPID = nil
                    }
                    try? self.serveLogHandle?.close()
                    self.serveLogHandle = nil

                    if case .draining = self.state {
                        self.state = .stopped
                    } else if self.state == .stopped {
                        // Intentional stop
                    } else if exited.terminationStatus != 0 {
                        let detail = self.lastServeLogTail.isEmpty
                            ? "Exited (code \(exited.terminationStatus)) — see Serve Log"
                            : "Exited (\(exited.terminationStatus)): \(self.lastServeLogTail.prefix(140))"
                        self.state = .failed(detail)
                        self.actionError = detail
                    } else {
                        self.state = .stopped
                    }
                }
            }

            try process.run()
            self.managedProcess = process
            self.managedPID = process.processIdentifier
        } catch {
            state = .failed("Failed to launch: \(error.localizedDescription)")
            actionError = error.localizedDescription
        }
    }

    func cancelPull() {
        guard let proc = managedProcess, proc.isRunning else {
            state = .stopped
            return
        }
        state = .stopped
        proc.terminate()
    }

    func stopServer(drain: Bool) {
        guard let pid = currentRunningPID else {
            state = .stopped
            return
        }
        actionError = nil

        if drain {
            state = .draining(pid: pid)
            Task.detached(priority: .userInitiated) {
                // Prefer official `superfluid stop --drain --pid <pid>`; fallback to SIGUSR1.
                if let result = try? await SuperfluidCLI.runCapture(
                    arguments: ["stop", "--drain", "--pid", String(pid)],
                    timeoutSeconds: 65
                ), result.exitCode == 0 {
                    await MainActor.run {
                        self.managedProcess = nil
                        self.managedPID = nil
                        self.state = .stopped
                    }
                    return
                }
                _ = Darwin.kill(pid, SIGUSR1)
                for _ in 0..<120 {
                    if Darwin.kill(pid, 0) != 0 { break }
                    try? await Task.sleep(for: .milliseconds(500))
                }
                await MainActor.run {
                    if Darwin.kill(pid, 0) != 0 {
                        self.managedProcess = nil
                        self.managedPID = nil
                        self.state = .stopped
                    } else {
                        self.actionError = "Drain timed out — use Force Stop to terminate immediately."
                        self.state = .running(adopted: self.managedProcess == nil, pid: pid)
                    }
                }
            }
        } else {
            state = .stopped
            if let proc = managedProcess, proc.isRunning {
                proc.terminate()
            } else {
                _ = Darwin.kill(pid, SIGTERM)
            }
            managedProcess = nil
            managedPID = nil
        }
    }

    func restartServer() {
        guard let pid = currentRunningPID else {
            startServer()
            return
        }
        state = .draining(pid: pid)
        Task {
            await stopAndWaitForExit(pid: pid, drain: true)
            try? await Task.sleep(for: .milliseconds(350))
            self.startServer()
        }
    }

    /// Leaves `superfluid serve` completely untouched and quits only the menu bar UI.
    func quitMenuBarOnly() {
        pollingTask?.cancel()
        NSApplication.shared.terminate(nil)
    }

    /// Gracefully stops the active `superfluid serve` process and then quits the menu bar app.
    func stopServerAndQuit() {
        pollingTask?.cancel()
        guard let pid = currentRunningPID else {
            NSApplication.shared.terminate(nil)
            return
        }
        state = .draining(pid: pid)
        Task {
            await stopAndWaitForExit(pid: pid, drain: true)
            NSApplication.shared.terminate(nil)
        }
    }

    private func stopAndWaitForExit(pid: Int32, drain: Bool) async {
        await Task.detached(priority: .userInitiated) {
            if drain {
                if let res = try? await SuperfluidCLI.runCapture(
                    arguments: ["stop", "--drain", "--pid", String(pid)],
                    timeoutSeconds: 65
                ), res.exitCode == 0 {
                    return
                }
                _ = Darwin.kill(pid, SIGUSR1)
                for _ in 0..<60 {
                    if Darwin.kill(pid, 0) != 0 { return }
                    try? await Task.sleep(for: .milliseconds(500))
                }
            }
            _ = Darwin.kill(pid, SIGTERM)
            for _ in 0..<20 {
                if Darwin.kill(pid, 0) != 0 { return }
                try? await Task.sleep(for: .milliseconds(250))
            }
        }.value
        managedProcess = nil
        managedPID = nil
    }

    func dismissErrorBanner() {
        actionError = nil
        if case .failed = state {
            state = .stopped
        }
    }

    // MARK: - Model Selection & Switching

    func selectModel(_ specifier: String, runtimeOverride: RuntimeChoice? = nil, autoStartOrRestart: Bool = false) {
        draftConfig.model = specifier
        draftConfig.modelDir = ""
        // Always reset runtime to the caller's override or `.auto` so a previous model's
        // manual runtime (e.g. `.llamacpp` from a `.gguf` file) never poisons a BaseRT or MLX pull!
        draftConfig.runtime = runtimeOverride ?? .auto
        actionError = nil
        pendingRuntimeInstallPrompt = nil
        if case .failed = state {
            state = .stopped
        }
        hasAdoptedInitialServer = true
        saveSettings()

        if autoStartOrRestart {
            // `superfluid serve` automatically installs `llamacpp` or `mlx` on first use when needed,
            // so launch directly and stream live progress into the popover & Studio banners.
            if state.isRunning || state.isBusyTransition {
                if case .pulling = state {
                    cancelPull()
                }
                restartServer()
            } else {
                startServer()
            }
        }
    }

    func serveModelDirectory(_ folderPath: String) {
        draftConfig.modelDir = folderPath
        draftConfig.model = ""
        hasAdoptedInitialServer = true
        saveSettings()
        if state.isRunning {
            restartServer()
        } else {
            startServer()
        }
    }

    func applyPreset(_ preset: ServerPreset) {
        draftConfig.apply(preset: preset)
        hasAdoptedInitialServer = true
        saveSettings()
    }

    // MARK: - Fleet Mode Actions & Helpers

    func setMachineRole(_ role: MachineRole) {
        draftConfig.role = role
        if role == .fleetHead {
            ensureFleetToken()
            if draftConfig.host == "127.0.0.1" {
                draftConfig.host = "0.0.0.0"
            }
        }
        hasAdoptedInitialServer = true
        saveSettings()
        opticalWaveTrigger += 1
    }

    func ensureFleetToken() {
        if let token = try? FleetTokenManager.ensureToken() {
            fleetToken = token
            fleetNetworkID = FleetTokenManager.networkID(for: token) ?? ""
        } else {
            let token = FleetTokenManager.readToken() ?? ""
            fleetToken = token
            fleetNetworkID = FleetTokenManager.networkID(for: token) ?? ""
        }
    }

    func updateFleetToken(_ raw: String) {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        do {
            try FleetTokenManager.writeToken(cleaned)
            fleetToken = cleaned
            fleetNetworkID = FleetTokenManager.networkID(for: cleaned) ?? ""
            actionError = nil
        } catch {
            actionError = "Failed to save fleet token: \(error.localizedDescription)"
        }
    }

    func copyFleetToken() {
        ensureFleetToken()
        guard !fleetToken.isEmpty else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(fleetToken, forType: .string)
        copiedFleetTokenFeedback = true
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            self?.copiedFleetTokenFeedback = false
        }
    }

    func selectFleetNode(index: Int) {
        let upperBound = max(fleetNodes.count, 1) - 1
        selectedFleetNodeIndex = min(max(index, 0), upperBound)
        opticalWaveTrigger += 1
    }

    func joinDiscoveredHead(_ head: DiscoveredFleetHead, autoStart: Bool = true) {
        draftConfig.role = .nodeJoin
        draftConfig.joinHeadAddress = head.linkFEndpoint
        hasAdoptedInitialServer = true
        saveSettings()
        opticalWaveTrigger += 1
        if autoStart {
            if state.isRunning || state.isBusyTransition {
                if case .pulling = state {
                    cancelPull()
                }
                restartServer()
            } else {
                startServer()
            }
        }
    }

    func evictFleetNode(_ node: FleetNodeInfo) {
        let client = httpClient
        let baseURL = activeConfig.baseURL
        let nodeName = node.name
        Task { [weak self] in
            guard let self else { return }
            do {
                try await client.removeFleetNode(name: nodeName, baseURL: baseURL)
                await self.pollOnce()
            } catch {
                self.actionError = "Failed to evict node \(node.shortName): \(error.localizedDescription)"
            }
        }
    }

    private func updateFleetNodes(
        rawNodes: [FleetNodeInfo],
        metricSnapshots: [FleetNodeMetricSnapshot],
        now: Date = Date()
    ) {
        var resolved: [FleetNodeInfo]
        if !rawNodes.isEmpty {
            resolved = rawNodes
        } else if !metricSnapshots.isEmpty {
            resolved = metricSnapshots.map { snap in
                FleetNodeInfo(
                    name: snap.name,
                    addr: snap.addr,
                    connection: "joined",
                    up: snap.up,
                    models: snap.models,
                    lanes: snap.lanes,
                    lanesActive: snap.lanesActive,
                    queueDepth: snap.queueDepth,
                    kvBlocksUsed: snap.kvBlocksUsed,
                    kvBlocksTotal: snap.kvBlocksTotal,
                    decodeTokens: snap.decodeTokensTotal,
                    maxLanes: max(snap.lanes, max(snap.lanesActive, 1))
                )
            }
        } else {
            resolved = []
        }

        var nextCounts: [String: (tokens: UInt64, at: Date)] = [:]
        for idx in resolved.indices {
            var node = resolved[idx]
            if let prev = previousNodeDecodeCounts[node.id] {
                let elapsed = now.timeIntervalSince(prev.at)
                if elapsed > 0.05 && node.decodeTokens >= prev.tokens {
                    node.liveDecodeTokS = Double(node.decodeTokens - prev.tokens) / elapsed
                } else {
                    node.liveDecodeTokS = 0
                }
            } else {
                node.liveDecodeTokS = 0
            }
            nextCounts[node.id] = (tokens: node.decodeTokens, at: now)
            resolved[idx] = node
        }
        previousNodeDecodeCounts = nextCounts
        fleetNodes = resolved

        let upperBound = max(resolved.count, 1) - 1
        if selectedFleetNodeIndex < 0 {
            selectedFleetNodeIndex = 0
        } else if selectedFleetNodeIndex > upperBound {
            selectedFleetNodeIndex = upperBound
        }
    }

    private func resolveRemoteFleetHeadHTTPURL(joinHeadAddress: String) -> URL? {
        let cleaned = joinHeadAddress
            .replacingOccurrences(of: "http://", with: "")
            .replacingOccurrences(of: "https://", with: "")
            .trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        let joinHost = Self.extractHost(from: cleaned)

        if !cleaned.isEmpty,
           let match = discoveredHeads.first(where: {
               $0.httpBaseURL != nil &&
               ($0.linkFEndpoint.caseInsensitiveCompare(cleaned) == .orderedSame ||
                (!joinHost.isEmpty && $0.cleanHost.caseInsensitiveCompare(joinHost) == .orderedSame))
           }) {
            return match.httpBaseURL
        }

        if !fleetNetworkID.isEmpty,
           let netMatch = discoveredHeads.first(where: {
               $0.httpBaseURL != nil && $0.networkID == fleetNetworkID
           }) {
            return netMatch.httpBaseURL
        }

        if !joinHost.isEmpty {
            return URL(string: "http://\(joinHost):8453")
        }
        return nil
    }

    private static func extractHost(from endpoint: String) -> String {
        guard !endpoint.isEmpty else { return "" }
        if endpoint.hasPrefix("["), let closeBracket = endpoint.firstIndex(of: "]") {
            return String(endpoint[endpoint.startIndex...closeBracket])
        }
        if let colon = endpoint.lastIndex(of: ":"),
           endpoint.firstIndex(of: ":") == colon {
            return String(endpoint[..<colon])
        }
        return endpoint
    }

    func isRuntimeReady(_ runtimeID: String) -> Bool {
        if runtimes.isEmpty { return true } // Don't block before initial runtime fetch completes.
        return runtimes.contains { $0.id == runtimeID && $0.isReady }
    }

    // MARK: - Catalog, Runtimes & Folders

    func refreshCatalog(forceRefresh: Bool) {
        guard !isLoadingCatalog else { return }
        isLoadingCatalog = true
        catalogError = nil
        let args = forceRefresh ? ["models", "--refresh", "--json"] : ["models", "--json"]

        Task.detached(priority: .utility) {
            do {
                let result = try await SuperfluidCLI.runCapture(arguments: args, timeoutSeconds: 45)
                guard result.exitCode == 0 else {
                    throw SuperfluidCLIError.commandFailed(result.exitCode, result.stderr)
                }
                let data = Data(result.stdout.utf8)
                let parsed = try ModelsCatalogParser.parse(data)
                await MainActor.run {
                    self.catalogResponse = parsed
                    self.isLoadingCatalog = false
                }
            } catch {
                await MainActor.run {
                    self.catalogError = error.localizedDescription
                    self.isLoadingCatalog = false
                }
            }
        }
    }

    // MARK: - Hugging Face Hub Live Search

    func searchHuggingFace(query: String? = nil, filter: HFRuntimeFilter? = nil, debounceMilliseconds: Int = 0) {
        if let query { hfSearchQuery = query }
        if let filter { hfFilter = filter }

        let effectiveQuery = hfSearchQuery
        let effectiveFilter = hfFilter
        let client = hfHubClient

        hfSearchTask?.cancel()
        isSearchingHF = true
        hfSearchError = nil

        hfSearchTask = Task { [weak self] in
            if debounceMilliseconds > 0 {
                try? await Task.sleep(for: .milliseconds(debounceMilliseconds))
            }
            guard !Task.isCancelled else { return }
            do {
                let models = try await client.searchModels(query: effectiveQuery, filter: effectiveFilter, limit: 30)
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    guard let self else { return }
                    self.hfModels = models
                    self.isSearchingHF = false
                    // Preload file size / GGUF quant variants for the top visible models so tags appear immediately.
                    for topModel in models.prefix(6) {
                        self.loadHFRepoDetailIfNeeded(for: topModel)
                    }
                }
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    guard let self else { return }
                    self.hfSearchError = error.localizedDescription
                    self.isSearchingHF = false
                }
            }
        }
    }

    func loadHFRepoDetailIfNeeded(for model: HFHubModel) {
        let repoID = model.id
        guard hfRepoDetails[repoID] == nil, !loadingHFRepoIDs.contains(repoID) else { return }
        loadingHFRepoIDs.insert(repoID)
        let client = hfHubClient

        Task { [weak self] in
            do {
                let detail = try await client.fetchRepoDetail(repoID: repoID)
                await MainActor.run {
                    guard let self else { return }
                    self.hfRepoDetails[repoID] = detail
                    self.loadingHFRepoIDs.remove(repoID)
                    if self.selectedHFQuantByRepo[repoID] == nil, let rec = detail.recommendedQuantTag {
                        self.selectedHFQuantByRepo[repoID] = rec
                    }
                }
            } catch {
                await MainActor.run {
                    _ = self?.loadingHFRepoIDs.remove(repoID)
                }
            }
        }
    }

    func resolvedHFServeSpecifier(for model: HFHubModel) -> String {
        if model.isGGUF {
            if let chosen = selectedHFQuantByRepo[model.id], !chosen.isEmpty {
                return "\(model.id):\(chosen)"
            }
            if let rec = hfRepoDetails[model.id]?.recommendedQuantTag, !rec.isEmpty {
                return "\(model.id):\(rec)"
            }
        }
        return model.id
    }

    func pullAndServeHFModel(_ model: HFHubModel) {
        let spec = resolvedHFServeSpecifier(for: model)
        // If the repo ID doesn't visibly carry "mlx" or "gguf", pass the HF card's inferred runtime explicitly.
        let cliInferred = SuperfluidCLI.inferRuntime(for: spec)
        let targetRuntime = model.inferredRuntime
        let override: RuntimeChoice = (targetRuntime != .auto && cliInferred != targetRuntime.rawValue)
            ? targetRuntime
            : .auto
        selectModel(spec, runtimeOverride: override, autoStartOrRestart: true)
    }

    func refreshRuntimes() {
        guard !isLoadingRuntimes else { return }
        isLoadingRuntimes = true
        Task.detached(priority: .utility) {
            do {
                let result = try await SuperfluidCLI.runCapture(arguments: ["runtimes"], timeoutSeconds: 20)
                let parsed = RuntimesTableParser.parse(result.stdout)
                await MainActor.run {
                    self.runtimes = parsed
                    self.isLoadingRuntimes = false
                }
            } catch {
                await MainActor.run {
                    self.isLoadingRuntimes = false
                }
            }
        }
    }

    func installRuntime(_ runtimeID: String, thenServeModel modelToServe: String? = nil) {
        guard installingRuntimeID == nil else { return }
        installingRuntimeID = runtimeID
        runtimeInstallError = nil
        runtimeInstallLog = ["$ superfluid runtime install \(runtimeID)"]
        pendingRuntimeInstallPrompt = nil

        Task { [weak self] in
            guard let self else { return }
            do {
                let code = try await SuperfluidCLI.runStreaming(arguments: ["runtime", "install", runtimeID]) { [weak self] line in
                    Task { @MainActor [weak self] in
                        guard let self else { return }
                        self.runtimeInstallLog.append(line)
                        if self.runtimeInstallLog.count > 200 {
                            self.runtimeInstallLog.removeFirst(self.runtimeInstallLog.count - 200)
                        }
                    }
                }
                self.installingRuntimeID = nil
                self.refreshRuntimes()
                if code != 0 {
                    self.runtimeInstallError = "Runtime install failed (exit code \(code))."
                } else if let modelToServe {
                    self.selectModel(modelToServe, autoStartOrRestart: true)
                }
            } catch {
                self.installingRuntimeID = nil
                self.runtimeInstallError = error.localizedDescription
            }
        }
    }

    func scanLocalFolders() {
        isScanningFolders = true
        let folders = watchedFolders
        let extras = customModelPaths
        Task.detached(priority: .utility) {
            let discovered = LocalModelScanner.scan(folders: folders, extraPaths: extras)
            await MainActor.run {
                self.localModels = discovered
                self.isScanningFolders = false
            }
        }
    }

    func addWatchedFolderViaPanel() {
        let panel = NSOpenPanel()
        panel.title = "Add Model Folder"
        panel.message = "Choose a folder containing .base, .gguf, or MLX models."
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK, let url = panel.url {
            if !watchedFolders.contains(url.path) {
                watchedFolders.append(url.path)
                saveSettings()
                scanLocalFolders()
            }
        }
    }

    func removeWatchedFolder(_ path: String) {
        watchedFolders.removeAll { $0 == path }
        saveSettings()
        scanLocalFolders()
    }

    func pickSingleModelViaPanel() {
        let panel = NSOpenPanel()
        panel.title = "Select Local Model (.gguf, .base, or MLX Directory)"
        panel.message = "Choose a .gguf file, .base bundle, or MLX model directory."
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK, let url = panel.url {
            if !customModelPaths.contains(url.path) {
                customModelPaths.append(url.path)
                saveSettings()
                scanLocalFolders()
            }
            if LocalModelScanner.inspectSingleItem(url, rootFolder: url.deletingLastPathComponent().path) != nil {
                selectModel(url.path, autoStartOrRestart: false)
            }
        }
    }

    // MARK: - Login Item, Clipboard & Shell Utilities

    func toggleLoginItem() {
        do {
            try LoginItemManager.setEnabled(!launchAtLogin)
            launchAtLogin = LoginItemManager.isEnabled
            actionError = nil
        } catch {
            actionError = "Login item error: \(error.localizedDescription)"
        }
    }

    func copyOpenAIBaseURL() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(activeConfig.openAIBaseURLString, forType: .string)
        copiedEndpointFeedback = true
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            self.copiedEndpointFeedback = false
        }
    }

    func copyCLICommand() {
        let cmd = CLIArgumentBuilder.shellPreview(config: draftConfig)
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(cmd, forType: .string)
    }

    func copyModelName(_ modelName: String) {
        let trimmed = modelName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(trimmed, forType: .string)
        copiedModelName = trimmed
        copiedModelResetTask?.cancel()
        copiedModelResetTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.6))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                if self?.copiedModelName == trimmed {
                    self?.copiedModelName = nil
                }
            }
        }
    }

    func openInFinder(_ url: URL) {
        if FileManager.default.fileExists(atPath: url.path) {
            NSWorkspace.shared.open(url)
        } else {
            let parent = url.deletingLastPathComponent()
            if FileManager.default.fileExists(atPath: parent.path) {
                NSWorkspace.shared.open(parent)
            }
        }
    }

    func revealInFinder(path: String) {
        let url = URL(fileURLWithPath: path)
        if FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }

    // MARK: - AppKit Studio Window & Anchored Popovers

    func openStudio(tab: StudioTab = .overview) {
        selectedStudioTab = tab
        closeAllOverlays()

        if let window = studioWindow {
            window.appearance = appearanceMode.nsAppearance
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let hosting = NSHostingController(rootView: StudioWindowView(controller: self))
        let window = NSWindow(contentViewController: hosting)
        window.title = "Superfluid Studio"
        window.setContentSize(NSSize(width: 1080, height: 720))
        window.minSize = NSSize(width: 920, height: 620)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.titlebarAppearsTransparent = true
        window.appearance = appearanceMode.nsAppearance
        window.center()
        window.isReleasedWhenClosed = false
        studioWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func setAnchor(_ view: NSView, for slot: MenuPopoverSlot) {
        anchorViews[slot] = view
    }

    func toggleOverlay(_ slot: MenuPopoverSlot) {
        let popover = overlayPopover(for: slot)
        if popover.isShown {
            popover.performClose(nil)
            return
        }
        guard let anchor = anchorViews[slot], anchor.window != nil else { return }
        switch slot {
        case .modelPicker:
            popover.contentViewController = NSHostingController(rootView: ModelPickerPopover(controller: self))
        case .logs:
            popover.contentViewController = NSHostingController(rootView: LogsPopover(controller: self))
        }
        popover.behavior = .transient
        popover.appearance = appearanceMode.nsAppearance
        popover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
        NSApp.activate(ignoringOtherApps: true)
    }

    func closeOverlay(_ slot: MenuPopoverSlot) {
        overlays[slot]?.performClose(nil)
    }

    func closeAllOverlays() {
        for popover in overlays.values {
            popover.performClose(nil)
        }
    }

    private func overlayPopover(for slot: MenuPopoverSlot) -> NSPopover {
        if let existing = overlays[slot] { return existing }
        let popover = NSPopover()
        overlays[slot] = popover
        return popover
    }
}
