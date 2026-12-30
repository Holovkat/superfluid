import Foundation

// MARK: - Server Configuration & Presets

public enum RuntimeChoice: String, CaseIterable, Codable, Sendable, Identifiable, Hashable {
    case auto
    case basert
    case llamacpp
    case mlx

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .auto: "Auto"
        case .basert: "BaseRT"
        case .llamacpp: "llama.cpp"
        case .mlx: "MLX"
        }
    }
}

public enum SpeculateOption: String, CaseIterable, Codable, Sendable, Identifiable, Hashable {
    case auto
    case off
    case mtpHead = "mtp-head"
    case promptLookup = "prompt-lookup"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .auto: "Auto"
        case .off: "Off"
        case .mtpHead: "MTP Head"
        case .promptLookup: "Prompt Lookup"
        }
    }
}

public enum KVBitsOption: String, CaseIterable, Codable, Sendable, Identifiable, Hashable {
    case auto = "0"
    case q4 = "4"
    case q8 = "8"
    case f16 = "16"
    case q84 = "84"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .auto: "Auto"
        case .q4: "4-bit"
        case .q8: "8-bit"
        case .f16: "16-bit (f16)"
        case .q84: "8/4-bit"
        }
    }
}

public enum ServerPreset: String, CaseIterable, Sendable, Identifiable, Hashable {
    case codingAgent
    case balanced
    case clusterBatch

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .codingAgent: "Coding Agent"
        case .balanced: "Balanced"
        case .clusterBatch: "Cluster / Batch"
        }
    }

    public var subtitle: String {
        switch self {
        case .codingAgent: "1 lane · spec off"
        case .balanced: "4 lanes · auto spec"
        case .clusterBatch: "8 lanes · high throughput"
        }
    }
}

public enum MachineRole: String, CaseIterable, Codable, Sendable, Identifiable, Hashable {
    case standalone
    case fleetHead
    case nodeJoin

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .standalone: "Standalone"
        case .fleetHead: "Fleet Head"
        case .nodeJoin: "Join Fleet"
        }
    }

    public var shortTitle: String {
        switch self {
        case .standalone: "Solo"
        case .fleetHead: "Head"
        case .nodeJoin: "Join"
        }
    }

    public var subtitle: String {
        switch self {
        case .standalone: "Local API + GPU engine"
        case .fleetHead: "mDNS + Link F · 0 local weights"
        case .nodeJoin: "Stream local GPU lanes to Head"
        }
    }
}

public enum FleetPlacementPolicy: String, CaseIterable, Codable, Sendable, Identifiable, Hashable {
    case loadAware = "load-aware"
    case leastLoaded = "least-loaded"
    case roundRobin = "round-robin"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .loadAware: "Load-Aware"
        case .leastLoaded: "Least-Loaded"
        case .roundRobin: "Round-Robin"
        }
    }

    public var subtitle: String {
        switch self {
        case .loadAware: "ETA + Warm Prefix"
        case .leastLoaded: "Fewest Active Lanes"
        case .roundRobin: "Cyclic Distribution"
        }
    }
}

public struct ServerConfig: Codable, Equatable, Sendable {
    public var role: MachineRole
    public var model: String {
        didSet {
            guard model != oldValue else { return }
            syncInferenceSlotFromPrimary()
        }
    }
    public var modelDir: String
    public var host: String
    public var port: Int
    public var maxBatch: Int
    /// Empty string or "auto" means `--max-context auto` (omitted when auto).
    public var maxContext: String
    public var speculate: SpeculateOption
    public var kvBits: KVBitsOption
    public var runtime: RuntimeChoice {
        didSet {
            guard runtime != oldValue else { return }
            syncInferenceSlotFromPrimary()
        }
    }
    public var park: Bool
    public var parkLossy: Bool
    public var osPressure: Bool
    public var pressureHigh: Int
    public var apiKeyFile: String
    public var extraFlags: String

    // Multi-Modality Role Slots & Residency
    public var roleSlots: [ModelRole: RoleAssignment] {
        didSet {
            guard roleSlots != oldValue else { return }
            syncPrimaryFromInferenceSlot()
        }
    }
    public var idleTimeoutSeconds: Int

    // Fleet Head & Node Join settings
    public var fleetListenAddress: String
    public var fleetDialPeers: String
    public var fleetPolicy: FleetPlacementPolicy
    public var fleetPoolHigh: Int
    public var joinHeadAddress: String
    public var nodeIdentity: String
    public var followHeadModel: Bool

    public init(
        role: MachineRole = .standalone,
        model: String = "basecompute/Qwen4-35B-A3B:default-q4",
        modelDir: String = "",
        host: String = "127.0.0.1",
        port: Int = 8453,
        maxBatch: Int = 1,
        maxContext: String = "auto",
        speculate: SpeculateOption = .off,
        kvBits: KVBitsOption = .auto,
        runtime: RuntimeChoice = .auto,
        park: Bool = false,
        parkLossy: Bool = false,
        osPressure: Bool = true,
        pressureHigh: Int = 85,
        apiKeyFile: String = "",
        extraFlags: String = "",
        fleetListenAddress: String = "0.0.0.0:8454",
        fleetDialPeers: String = "",
        fleetPolicy: FleetPlacementPolicy = .loadAware,
        fleetPoolHigh: Int = 90,
        joinHeadAddress: String = "",
        nodeIdentity: String = "",
        followHeadModel: Bool = true,
        roleSlots: [ModelRole: RoleAssignment]? = nil,
        idleTimeoutSeconds: Int = 300
    ) {
        self.role = role
        self.model = model
        self.modelDir = modelDir
        self.host = host
        self.port = port
        self.maxBatch = maxBatch
        self.maxContext = maxContext
        self.speculate = speculate
        self.kvBits = kvBits
        self.runtime = runtime
        self.park = park
        self.parkLossy = parkLossy
        self.osPressure = osPressure
        self.pressureHigh = pressureHigh
        self.apiKeyFile = apiKeyFile
        self.extraFlags = extraFlags
        self.fleetListenAddress = fleetListenAddress
        self.fleetDialPeers = fleetDialPeers
        self.fleetPolicy = fleetPolicy
        self.fleetPoolHigh = fleetPoolHigh
        self.joinHeadAddress = joinHeadAddress
        self.nodeIdentity = nodeIdentity
        self.followHeadModel = followHeadModel
        self.idleTimeoutSeconds = max(0, idleTimeoutSeconds)

        if var providedSlots = roleSlots {
            if let inferenceSlot = providedSlots[.inference] {
                if case .localSuperfluid(let slotModel, let slotRuntime, _) = inferenceSlot {
                    let trimmedSlotModel = slotModel.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmedSlotModel.isEmpty {
                        self.model = trimmedSlotModel
                        self.runtime = slotRuntime
                    }
                }
            } else if !model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                providedSlots[.inference] = .localSuperfluid(model: model, runtime: runtime, residency: .pinned)
            }
            self.roleSlots = providedSlots
        } else {
            var defaultSlots: [ModelRole: RoleAssignment] = [:]
            if !model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                defaultSlots[.inference] = .localSuperfluid(model: model, runtime: runtime, residency: .pinned)
            }
            self.roleSlots = defaultSlots
        }
    }

    enum CodingKeys: String, CodingKey {
        case role
        case model
        case modelDir
        case host
        case port
        case maxBatch
        case maxContext
        case speculate
        case kvBits
        case runtime
        case park
        case parkLossy
        case osPressure
        case pressureHigh
        case apiKeyFile
        case extraFlags
        case roleSlots
        case idleTimeoutSeconds
        case fleetListenAddress
        case fleetDialPeers
        case fleetPolicy
        case fleetPoolHigh
        case joinHeadAddress
        case nodeIdentity
        case followHeadModel
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let decodedModel = try c.decodeIfPresent(String.self, forKey: .model) ?? "basecompute/Qwen4-35B-A3B:default-q4"
        let decodedRuntime = try c.decodeIfPresent(RuntimeChoice.self, forKey: .runtime) ?? .auto

        self.role = try c.decodeIfPresent(MachineRole.self, forKey: .role) ?? .standalone
        self.model = decodedModel
        self.modelDir = try c.decodeIfPresent(String.self, forKey: .modelDir) ?? ""
        self.host = try c.decodeIfPresent(String.self, forKey: .host) ?? "127.0.0.1"
        self.port = try c.decodeIfPresent(Int.self, forKey: .port) ?? 8453
        self.maxBatch = try c.decodeIfPresent(Int.self, forKey: .maxBatch) ?? 1
        self.maxContext = try c.decodeIfPresent(String.self, forKey: .maxContext) ?? "auto"
        self.speculate = try c.decodeIfPresent(SpeculateOption.self, forKey: .speculate) ?? .off
        self.kvBits = try c.decodeIfPresent(KVBitsOption.self, forKey: .kvBits) ?? .auto
        self.runtime = decodedRuntime
        self.park = try c.decodeIfPresent(Bool.self, forKey: .park) ?? false
        self.parkLossy = try c.decodeIfPresent(Bool.self, forKey: .parkLossy) ?? false
        self.osPressure = try c.decodeIfPresent(Bool.self, forKey: .osPressure) ?? true
        self.pressureHigh = try c.decodeIfPresent(Int.self, forKey: .pressureHigh) ?? 85
        self.apiKeyFile = try c.decodeIfPresent(String.self, forKey: .apiKeyFile) ?? ""
        self.extraFlags = try c.decodeIfPresent(String.self, forKey: .extraFlags) ?? ""
        self.fleetListenAddress = try c.decodeIfPresent(String.self, forKey: .fleetListenAddress) ?? "0.0.0.0:8454"
        self.fleetDialPeers = try c.decodeIfPresent(String.self, forKey: .fleetDialPeers) ?? ""
        self.fleetPolicy = try c.decodeIfPresent(FleetPlacementPolicy.self, forKey: .fleetPolicy) ?? .loadAware
        self.fleetPoolHigh = try c.decodeIfPresent(Int.self, forKey: .fleetPoolHigh) ?? 90
        self.joinHeadAddress = try c.decodeIfPresent(String.self, forKey: .joinHeadAddress) ?? ""
        self.nodeIdentity = try c.decodeIfPresent(String.self, forKey: .nodeIdentity) ?? ""
        self.followHeadModel = try c.decodeIfPresent(Bool.self, forKey: .followHeadModel) ?? true
        self.idleTimeoutSeconds = max(0, try c.decodeIfPresent(Int.self, forKey: .idleTimeoutSeconds) ?? 300)

        var decodedSlots = try c.decodeIfPresent([ModelRole: RoleAssignment].self, forKey: .roleSlots) ?? [:]
        if decodedSlots[.inference] == nil {
            if !decodedModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                decodedSlots[.inference] = .localSuperfluid(model: decodedModel, runtime: decodedRuntime, residency: .pinned)
            }
        } else if case .localSuperfluid(let slotModel, let slotRuntime, _) = decodedSlots[.inference] {
            let trimmed = slotModel.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                self.model = trimmed
                self.runtime = slotRuntime
            }
        }
        self.roleSlots = decodedSlots
    }

    private mutating func syncInferenceSlotFromPrimary() {
        let trimmed = model.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            if case .localSuperfluid = roleSlots[.inference] {
                roleSlots[.inference] = .unassigned
            }
            return
        }
        let residency = roleSlots[.inference]?.residency ?? .pinned
        let target = RoleAssignment.localSuperfluid(model: model, runtime: runtime, residency: residency)
        if roleSlots[.inference] != target {
            roleSlots[.inference] = target
        }
    }

    private mutating func syncPrimaryFromInferenceSlot() {
        guard let slot = roleSlots[.inference] else { return }
        switch slot {
        case .localSuperfluid(let slotModel, let slotRuntime, _):
            if model != slotModel {
                model = slotModel
            }
            if runtime != slotRuntime {
                runtime = slotRuntime
            }
        case .unassigned:
            if !model.isEmpty {
                model = ""
            }
        case .remoteAPI, .legacyJev, .sidecarAdapter:
            break
        }
    }

    /// Deduplicated list of all pinned local Superfluid models (primary `.inference` first, then remaining roles).
    public var pinnedLocalModels: [(model: String, runtime: RuntimeChoice)] {
        var result: [(model: String, runtime: RuntimeChoice)] = []
        var seen = Set<String>()

        func appendIfPinned(_ assignment: RoleAssignment?) {
            guard case .localSuperfluid(let rawModel, let rt, let residency) = assignment,
                  residency == .pinned else {
                return
            }
            let trimmed = rawModel.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, seen.insert(trimmed).inserted else { return }
            result.append((model: trimmed, runtime: rt))
        }

        if let inferenceSlot = roleSlots[.inference] {
            appendIfPinned(inferenceSlot)
        } else {
            let trimmed = model.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, seen.insert(trimmed).inserted {
                result.append((model: trimmed, runtime: runtime))
            }
        }

        for role in ModelRole.allCases where role != .inference {
            appendIfPinned(roleSlots[role])
        }
        return result
    }

    public var hasOnDemandLocalSlots: Bool {
        for role in ModelRole.allCases {
            if case .localSuperfluid(let m, _, .onDemand) = roleSlots[role],
               !m.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return true
            }
        }
        return false
    }

    public var assignedLocalDecisionModel: String? {
        guard case .localSuperfluid(let m, _, _) = roleSlots[.decisions] else {
            return nil
        }
        let trimmed = m.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    public var httpAddress: String {
        "\(host):\(port)"
    }

    public var baseURL: URL {
        URL(string: "http://\(host):\(port)") ?? URL(string: "http://127.0.0.1:8453")!
    }

    public var openAIBaseURLString: String {
        "http://\(host):\(port)/v1"
    }

    public mutating func apply(preset: ServerPreset) {
        switch preset {
        case .codingAgent:
            maxBatch = 1
            speculate = .off
            kvBits = .auto
            pressureHigh = 85
        case .balanced:
            maxBatch = 4
            speculate = .auto
            kvBits = .auto
            pressureHigh = 85
        case .clusterBatch:
            maxBatch = 8
            speculate = .auto
            kvBits = .auto
            pressureHigh = 85
        }
    }

    /// Compares configs after normalizing whitespace and default values so
    /// "Pending changes" accurately detects meaningful differences, and clears
    /// stale incompatible runtime overrides (e.g. `llamacpp` stuck on a `.base` or BaseRT repo).
    public func normalized() -> ServerConfig {
        var copy = self
        copy.model = copy.model.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.modelDir = copy.modelDir.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.host = copy.host.trimmingCharacters(in: .whitespacesAndNewlines)
        if copy.host.isEmpty { copy.host = "127.0.0.1" }
        let ctx = copy.maxContext.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        copy.maxContext = (ctx.isEmpty || ctx == "auto") ? "auto" : ctx
        copy.apiKeyFile = copy.apiKeyFile.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.extraFlags = copy.extraFlags.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.fleetListenAddress = copy.fleetListenAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        if copy.fleetListenAddress.isEmpty { copy.fleetListenAddress = "0.0.0.0:8454" }
        copy.fleetDialPeers = copy.fleetDialPeers.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.fleetPoolHigh = min(max(copy.fleetPoolHigh, 50), 99)
        copy.joinHeadAddress = copy.joinHeadAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.nodeIdentity = copy.nodeIdentity.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.idleTimeoutSeconds = max(0, copy.idleTimeoutSeconds)
        if copy.parkLossy { copy.park = true }

        copy.runtime = Self.healedRuntime(copy.runtime, forModel: copy.model)

        var cleanedSlots: [ModelRole: RoleAssignment] = [:]
        for (role, assignment) in copy.roleSlots {
            switch assignment {
            case .unassigned:
                cleanedSlots[role] = .unassigned
            case .localSuperfluid(let slotModel, let slotRuntime, let residency):
                let trimmed = slotModel.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.isEmpty {
                    cleanedSlots[role] = .unassigned
                } else {
                    let healedRT = Self.healedRuntime(slotRuntime, forModel: trimmed)
                    cleanedSlots[role] = .localSuperfluid(model: trimmed, runtime: healedRT, residency: residency)
                }
            case .remoteAPI(let profileID):
                let trimmed = profileID.trimmingCharacters(in: .whitespacesAndNewlines)
                cleanedSlots[role] = trimmed.isEmpty ? .unassigned : .remoteAPI(profileID: trimmed)
            case .legacyJev(let backendID):
                let trimmed = backendID.trimmingCharacters(in: .whitespacesAndNewlines)
                cleanedSlots[role] = trimmed.isEmpty ? .unassigned : .legacyJev(backendID: trimmed)
            case .sidecarAdapter(let name, let endpoint):
                let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
                let cleanEndpoint = endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
                if cleanName.isEmpty && cleanEndpoint.isEmpty {
                    cleanedSlots[role] = .unassigned
                } else {
                    cleanedSlots[role] = .sidecarAdapter(name: cleanName, endpoint: cleanEndpoint)
                }
            }
        }

        if !copy.model.isEmpty {
            let inferenceResidency = cleanedSlots[.inference]?.residency ?? .pinned
            cleanedSlots[.inference] = .localSuperfluid(
                model: copy.model,
                runtime: copy.runtime,
                residency: inferenceResidency
            )
        } else if case .localSuperfluid = cleanedSlots[.inference] {
            cleanedSlots[.inference] = .unassigned
        }
        copy.roleSlots = cleanedSlots
        return copy
    }

    private static func healedRuntime(_ runtime: RuntimeChoice, forModel model: String) -> RuntimeChoice {
        guard !model.isEmpty && runtime != .auto else { return runtime }
        let lower = model.lowercased()
        // Heal definite format mismatches (e.g. `.base` or `basecompute/...` non-GGUF forced onto `llamacpp`),
        // while preserving explicit `--runtime mlx` or `--runtime llamacpp` on generic Hugging Face repo IDs.
        let definitelyBaseRT = lower.hasSuffix(".base")
            || (lower.hasPrefix("basecompute/") && !lower.contains("gguf") && !lower.contains("mlx"))
        let definitelyGGUF = lower.hasSuffix(".gguf") || lower.contains("gguf")
        let definitelyMLX = lower.hasPrefix("mlx-community/") || lower.contains("mlx")

        if (definitelyBaseRT && runtime != .basert)
            || (definitelyGGUF && runtime != .llamacpp)
            || (definitelyMLX && runtime != .mlx) {
            return .auto
        }
        return runtime
    }
}

// MARK: - Process Adoption & Lifecycle

public struct AdoptedProcessInfo: Equatable, Sendable {
    public let pid: Int32
    public let workerPIDs: [Int32]
    public let totalRSSKilobytes: Int64
    public let workerRSSKilobytes: Int64
    public let commandLine: String
    public let parsedConfig: ServerConfig

    public init(
        pid: Int32,
        workerPIDs: [Int32],
        totalRSSKilobytes: Int64,
        workerRSSKilobytes: Int64,
        commandLine: String,
        parsedConfig: ServerConfig
    ) {
        self.pid = pid
        self.workerPIDs = workerPIDs
        self.totalRSSKilobytes = totalRSSKilobytes
        self.workerRSSKilobytes = workerRSSKilobytes
        self.commandLine = commandLine
        self.parsedConfig = parsedConfig
    }

    public var workerRSSGigabytes: Double {
        let kb = workerRSSKilobytes > 0 ? workerRSSKilobytes : totalRSSKilobytes
        return Double(kb) / (1024.0 * 1024.0)
    }

    public var totalRSSGigabytes: Double {
        Double(totalRSSKilobytes) / (1024.0 * 1024.0)
    }
}

public struct PullProgress: Equatable, Sendable {
    public let percent: Double?
    public let downloadedText: String?
    public let speedText: String?
    public let etaText: String?
    public let rawLine: String

    public init(
        percent: Double?,
        downloadedText: String?,
        speedText: String?,
        etaText: String?,
        rawLine: String
    ) {
        self.percent = percent
        self.downloadedText = downloadedText
        self.speedText = speedText
        self.etaText = etaText
        self.rawLine = rawLine
    }

    public var summaryText: String {
        var parts: [String] = []
        if let percent {
            parts.append(String(format: "%.0f%%", percent))
        }
        if let speedText, !speedText.isEmpty {
            parts.append(speedText)
        }
        if let etaText, !etaText.isEmpty {
            parts.append(etaText)
        }
        return parts.isEmpty ? rawLine : parts.joined(separator: " · ")
    }
}

public enum ServerLifecycleState: Equatable, Sendable {
    case stopped
    case starting
    case pulling(PullProgress)
    case running(adopted: Bool, pid: Int32?)
    case draining(pid: Int32?)
    case failed(String)

    public var isRunning: Bool {
        if case .running = self { return true }
        return false
    }

    public var isBusyTransition: Bool {
        switch self {
        case .starting, .pulling, .draining: return true
        default: return false
        }
    }

    public var statusTitle: String {
        switch self {
        case .stopped:
            return "Stopped"
        case .starting:
            return "Starting…"
        case .pulling(let progress):
            if let pct = progress.percent {
                if let speed = progress.speedText {
                    return String(format: "Pulling %.0f%% (%@)", pct, speed)
                }
                return String(format: "Pulling %.0f%%", pct)
            }
            return "Pulling model…"
        case .running(let adopted, let pid):
            if adopted, let pid {
                return "Running (Adopted PID \(pid))"
            }
            if let pid {
                return "Running (PID \(pid))"
            }
            return "Running"
        case .draining:
            return "Draining…"
        case .failed(let message):
            return message
        }
    }
}

// MARK: - HTTP API Payloads

public struct HealthResponse: Decodable, Equatable, Sendable {
    public let status: String
    public let modelsLoaded: Int?
    public let modelsKnown: Int?
    public let nodesUp: Int?
    public let nodesKnown: Int?

    enum CodingKeys: String, CodingKey {
        case status
        case modelsLoaded = "models_loaded"
        case modelsKnown = "models_known"
        case nodesUp = "nodes_up"
        case nodesKnown = "nodes_known"
    }

    public var isOK: Bool { status.lowercased() == "ok" }
    /// Fleet Head returns HTTP 503 `{"status": "no_nodes"}` while alive and waiting for its first node.
    public var isWaitingForFleetNodes: Bool { status.lowercased() == "no_nodes" }
    public var isAlive: Bool { isOK || isWaitingForFleetNodes }
}

public struct FleetNodesListResponse: Codable, Equatable, Sendable {
    public let object: String?
    public let schema: Int?
    public let data: [FleetNodeInfo]

    public init(object: String? = "list", schema: Int? = 1, data: [FleetNodeInfo] = []) {
        self.object = object
        self.schema = schema
        self.data = data
    }
}

public struct FleetNodeInfo: Codable, Equatable, Sendable, Identifiable, Hashable {
    public let name: String
    public let addr: String
    public let connection: String
    public let up: Bool
    public let since: UInt64?
    public let models: [String]
    public let sessions: Int
    public let lanes: Int
    public let lanesActive: Int
    public let queueDepth: Int
    public let kvBlocksUsed: UInt64
    public let kvBlocksTotal: UInt64
    public let decodeTokens: UInt64
    public let maxContextTokens: UInt64
    public let maxLanes: Int
    /// Populated by `ServiceController` from `decodeTokens` delta across poll intervals.
    public var liveDecodeTokS: Double = 0

    enum CodingKeys: String, CodingKey {
        case name
        case addr
        case connection
        case up
        case since
        case models
        case sessions
        case lanes
        case lanesActive = "lanes_active"
        case queueDepth = "queue_depth"
        case kvBlocksUsed = "kv_blocks_used"
        case kvBlocksTotal = "kv_blocks_total"
        case decodeTokens = "decode_tokens"
        case maxContextTokens = "max_context_tokens"
        case maxLanes = "max_lanes"
    }

    public init(
        name: String,
        addr: String,
        connection: String = "joined",
        up: Bool = true,
        since: UInt64? = nil,
        models: [String] = [],
        sessions: Int = 0,
        lanes: Int = 8,
        lanesActive: Int = 0,
        queueDepth: Int = 0,
        kvBlocksUsed: UInt64 = 0,
        kvBlocksTotal: UInt64 = 0,
        decodeTokens: UInt64 = 0,
        maxContextTokens: UInt64 = 0,
        maxLanes: Int = 8,
        liveDecodeTokS: Double = 0
    ) {
        self.name = name
        self.addr = addr
        self.connection = connection
        self.up = up
        self.since = since
        self.models = models
        self.sessions = sessions
        self.lanes = lanes
        self.lanesActive = lanesActive
        self.queueDepth = queueDepth
        self.kvBlocksUsed = kvBlocksUsed
        self.kvBlocksTotal = kvBlocksTotal
        self.decodeTokens = decodeTokens
        self.maxContextTokens = maxContextTokens
        self.maxLanes = maxLanes
        self.liveDecodeTokS = liveDecodeTokS
    }

    public var id: String { "\(name)@\(addr)" }

    public var isDialed: Bool { connection.lowercased() == "dialed" }

    public var effectiveMaxLanes: Int {
        max(maxLanes, max(lanes, max(lanesActive, 1)))
    }

    public var kvOccupancyFraction: Double {
        guard kvBlocksTotal > 0 else { return 0 }
        return min(max(Double(kvBlocksUsed) / Double(kvBlocksTotal), 0), 1.0)
    }

    public var kvOccupancyPercent: Double {
        kvOccupancyFraction * 100.0
    }

    public var shortName: String {
        if name.hasSuffix(".local") {
            return String(name.dropLast(6))
        }
        return name.isEmpty ? addr : name
    }
}

public struct DiscoveredFleetHead: Equatable, Sendable, Identifiable, Hashable {
    public let instanceName: String
    public let hostName: String
    public let linkFPort: Int
    public let httpPort: Int?
    public let networkID: String?
    public let models: [String]

    public var id: String { "\(instanceName)@\(hostName):\(linkFPort)" }

    public init(
        instanceName: String,
        hostName: String,
        linkFPort: Int,
        httpPort: Int? = nil,
        networkID: String? = nil,
        models: [String] = []
    ) {
        self.instanceName = instanceName
        self.hostName = hostName
        self.linkFPort = linkFPort
        self.httpPort = httpPort
        self.networkID = networkID
        self.models = models
    }

    public var cleanHost: String {
        hostName.trimmingCharacters(in: CharacterSet(charactersIn: "."))
    }

    public var linkFEndpoint: String {
        "\(cleanHost):\(linkFPort)"
    }

    public var httpBaseURL: URL? {
        guard let httpPort, httpPort > 0 else { return nil }
        return URL(string: "http://\(cleanHost):\(httpPort)")
    }
}

public struct FleetNodeMetricSnapshot: Equatable, Sendable, Identifiable, Hashable {
    public var name: String
    public var addr: String
    public var models: [String]
    public var up: Bool
    public var lanes: Int
    public var lanesActive: Int
    public var queueDepth: Int
    public var kvBlocksUsed: UInt64
    public var kvBlocksTotal: UInt64
    public var decodeTokensTotal: UInt64

    public var id: String { "\(name)@\(addr)" }

    public init(
        name: String,
        addr: String,
        models: [String] = [],
        up: Bool = false,
        lanes: Int = 0,
        lanesActive: Int = 0,
        queueDepth: Int = 0,
        kvBlocksUsed: UInt64 = 0,
        kvBlocksTotal: UInt64 = 0,
        decodeTokensTotal: UInt64 = 0
    ) {
        self.name = name
        self.addr = addr
        self.models = models
        self.up = up
        self.lanes = lanes
        self.lanesActive = lanesActive
        self.queueDepth = queueDepth
        self.kvBlocksUsed = kvBlocksUsed
        self.kvBlocksTotal = kvBlocksTotal
        self.decodeTokensTotal = decodeTokensTotal
    }
}

public struct PropsResponse: Decodable, Equatable, Sendable {
    public struct BuildInfo: Decodable, Equatable, Sendable {
        public let version: String?
        public let target: String?
    }

    public struct Capabilities: Decodable, Equatable, Sendable {
        public struct LoadInfo: Decodable, Equatable, Sendable {
            public let pagedKV: Bool?
            public let prefixCache: Bool?
            public let maxBatchSize: Int?
            public let kvPool: String?

            enum CodingKeys: String, CodingKey {
                case pagedKV = "paged_kv"
                case prefixCache = "prefix_cache"
                case maxBatchSize = "max_batch_size"
                case kvPool = "kv_pool"
            }
        }

        public struct RuntimeDescriptor: Decodable, Equatable, Sendable {
            public let id: String?
        }

        public let architecture: String?
        public let backend: String?
        public let load: LoadInfo?
        public let runtime: RuntimeDescriptor?
    }

    public let model: String?
    public let defaultModel: String?
    public let models: [String]?
    public let maxContext: Int?
    public let totalSlots: Int?
    public let build: BuildInfo?
    public let capabilities: Capabilities?
    public let loaded: Bool?

    enum CodingKeys: String, CodingKey {
        case model
        case defaultModel = "default_model"
        case models
        case maxContext = "max_context"
        case totalSlots = "total_slots"
        case build
        case capabilities
        case loaded
    }

    public var activeModelName: String? {
        defaultModel ?? model ?? models?.first
    }

    public var runtimeID: String {
        capabilities?.runtime?.id ?? "basert"
    }

    public var backendName: String {
        capabilities?.backend ?? build?.target ?? "metal"
    }

    public var effectiveKVPool: String? {
        capabilities?.load?.kvPool
    }
}

public struct SlotInfo: Decodable, Equatable, Sendable, Identifiable {
    public let id: Int
    public let model: String?
    public let isProcessing: Bool?
    public let cachePosition: Int?
    public let reuseSnapshots: Int?
    public let idleSeconds: Double?
    public let lanesActive: Int?
    public let kvPoolUsed: Int?
    public let kvPoolTotal: Int?
    public let decodeTokS: Double?
    public let prefillTokS: Double?
    public let ttftLastMs: Double?
    public let tickWallMs: Double?

    enum CodingKeys: String, CodingKey {
        case id
        case model
        case isProcessing = "is_processing"
        case cachePosition = "cache_position"
        case reuseSnapshots = "reuse_snapshots"
        case idleSeconds = "idle_seconds"
        case lanesActive = "lanes_active"
        case kvPoolUsed = "kv_pool_used"
        case kvPoolTotal = "kv_pool_total"
        case decodeTokS = "decode_tok_s"
        case prefillTokS = "prefill_tok_s"
        case ttftLastMs = "ttft_last_ms"
        case tickWallMs = "tick_wall_ms"
    }

    public var kvOccupancyFraction: Double {
        guard let used = kvPoolUsed, let total = kvPoolTotal, total > 0 else { return 0 }
        return min(max(Double(used) / Double(total), 0), 1.0)
    }

    public var kvOccupancyPercent: Double {
        kvOccupancyFraction * 100.0
    }
}

public struct PrometheusMetrics: Equatable, Sendable {
    public var prefillTokensTotal: Double = 0
    public var decodeTokensTotal: Double = 0
    public var warmPrefixTokensTotal: Double = 0
    public var coldAdmissionsTotal: Double = 0
    public var osPressureEventsTotal: Double = 0
    public var pressureEvictionsTotal: Double = 0
    public var pressureBytesEvictedTotal: Double = 0
    public var ticksTotal: Double = 0
    public var specProposedTotal: Double = 0
    public var specAcceptedTotal: Double = 0
    public var workerRespawnsTotal: Double = 0
    public var isFleetHead: Bool = false
    public var fleetHeadHost: String? = nil
    public var fleetHeadModels: [String] = []
    public var fleetNodeMetrics: [FleetNodeMetricSnapshot] = []

    public init(
        prefillTokensTotal: Double = 0,
        decodeTokensTotal: Double = 0,
        warmPrefixTokensTotal: Double = 0,
        coldAdmissionsTotal: Double = 0,
        osPressureEventsTotal: Double = 0,
        pressureEvictionsTotal: Double = 0,
        pressureBytesEvictedTotal: Double = 0,
        ticksTotal: Double = 0,
        specProposedTotal: Double = 0,
        specAcceptedTotal: Double = 0,
        workerRespawnsTotal: Double = 0
    ) {
        self.prefillTokensTotal = prefillTokensTotal
        self.decodeTokensTotal = decodeTokensTotal
        self.warmPrefixTokensTotal = warmPrefixTokensTotal
        self.coldAdmissionsTotal = coldAdmissionsTotal
        self.osPressureEventsTotal = osPressureEventsTotal
        self.pressureEvictionsTotal = pressureEvictionsTotal
        self.pressureBytesEvictedTotal = pressureBytesEvictedTotal
        self.ticksTotal = ticksTotal
        self.specProposedTotal = specProposedTotal
        self.specAcceptedTotal = specAcceptedTotal
        self.workerRespawnsTotal = workerRespawnsTotal
    }

    public var warmPrefixHitRatio: Double {
        let denom = warmPrefixTokensTotal + prefillTokensTotal
        guard denom > 0 else { return 0 }
        return warmPrefixTokensTotal / denom
    }

    public var warmPrefixHitPercent: Double {
        warmPrefixHitRatio * 100.0
    }
}

// MARK: - CLI Catalog & Runtimes

public struct DownloadedModel: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    public let servedName: String?
    public let runtime: String
    public let path: String
    public let size: Int64
    public let pulledAt: TimeInterval?
    public let exists: Bool
    public let idGuessed: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case servedName = "served_name"
        case runtime
        case path
        case size
        case pulledAt = "pulled_at"
        case exists
        case idGuessed = "id_guessed"
    }

    public init(
        id: String,
        servedName: String?,
        runtime: String,
        path: String,
        size: Int64,
        pulledAt: TimeInterval?,
        exists: Bool,
        idGuessed: Bool = false
    ) {
        self.id = id
        self.servedName = servedName
        self.runtime = runtime
        self.path = path
        self.size = size
        self.pulledAt = pulledAt
        self.exists = exists
        self.idGuessed = idGuessed
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedID = try container.decode(String.self, forKey: .id)
        self.id = decodedID
        self.servedName = try container.decodeIfPresent(String.self, forKey: .servedName)
        let rawPath = try container.decodeIfPresent(String.self, forKey: .path)
        self.path = rawPath ?? ""
        let rawRuntime = try container.decodeIfPresent(String.self, forKey: .runtime)
        if let rawRuntime, !rawRuntime.isEmpty {
            self.runtime = rawRuntime
        } else {
            self.runtime = SuperfluidCLI.inferRuntime(for: decodedID, fileName: rawPath)
        }
        self.size = try container.decodeIfPresent(Int64.self, forKey: .size) ?? 0
        self.pulledAt = try container.decodeIfPresent(TimeInterval.self, forKey: .pulledAt)
        self.exists = try container.decodeIfPresent(Bool.self, forKey: .exists) ?? false
        self.idGuessed = try container.decodeIfPresent(Bool.self, forKey: .idGuessed) ?? false
    }

    /// True when the model exists on disk with a concrete path (filters out 0-byte orphan `.lock` entries).
    public var isUsableDownload: Bool {
        exists && !path.isEmpty
    }

    public var displayName: String {
        servedName ?? id
    }
}

public struct CatalogEntry: Codable, Equatable, Sendable, Identifiable {
    public let modelID: String
    public let hfRepo: String?
    public let file: String?
    public let arch: String?
    public let quant: String?
    public let size: Int64
    public let backend: String?
    public let speculator: String?
    public let speculatorFor: String?
    public let downloaded: Bool

    enum CodingKeys: String, CodingKey {
        case modelID = "id"
        case hfRepo = "hf_repo"
        case file
        case arch
        case quant
        case size
        case backend
        case speculator
        case speculatorFor = "speculator_for"
        case downloaded
    }

    public init(
        modelID: String,
        hfRepo: String?,
        file: String?,
        arch: String?,
        quant: String?,
        size: Int64,
        backend: String?,
        speculator: String?,
        speculatorFor: String?,
        downloaded: Bool
    ) {
        self.modelID = modelID
        self.hfRepo = hfRepo
        self.file = file
        self.arch = arch
        self.quant = quant
        self.size = size
        self.backend = backend
        self.speculator = speculator
        self.speculatorFor = speculatorFor
        self.downloaded = downloaded
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.modelID = try container.decode(String.self, forKey: .modelID)
        self.hfRepo = try container.decodeIfPresent(String.self, forKey: .hfRepo)
        self.file = try container.decodeIfPresent(String.self, forKey: .file)
        self.arch = try container.decodeIfPresent(String.self, forKey: .arch)
        self.quant = try container.decodeIfPresent(String.self, forKey: .quant)
        self.size = try container.decodeIfPresent(Int64.self, forKey: .size) ?? 0
        self.backend = try container.decodeIfPresent(String.self, forKey: .backend)
        self.speculator = try container.decodeIfPresent(String.self, forKey: .speculator)
        self.speculatorFor = try container.decodeIfPresent(String.self, forKey: .speculatorFor)
        self.downloaded = try container.decodeIfPresent(Bool.self, forKey: .downloaded) ?? false
    }

    public var id: String {
        "\(modelID):\(quant ?? file ?? "default"):\(backend ?? "any")"
    }

    public var serveSpecifier: String {
        if let quant, !quant.isEmpty {
            return "\(modelID):\(quant)"
        }
        return modelID
    }

    public var isSpeculator: Bool {
        (speculator != nil && !(speculator?.isEmpty ?? true)) || speculatorFor != nil
    }

    public var isCUDAOnly: Bool {
        if let backend, backend.lowercased() == "cuda" { return true }
        if let quant, quant.lowercased().contains("cuda") { return true }
        if let file, file.lowercased().contains("cuda") { return true }
        return false
    }

    public var inferredRuntime: String {
        SuperfluidCLI.inferRuntime(for: serveSpecifier, fileName: file)
    }

    public var family: String {
        let lower = (arch ?? modelID).lowercased()
        if lower.contains("qwen") { return "Qwen" }
        if lower.contains("llama") { return "Llama" }
        if lower.contains("gemma") { return "Gemma" }
        if lower.contains("inkling") { return "Inkling" }
        if lower.contains("gpt") || lower.contains("oss") { return "GPT-OSS" }
        if lower.contains("mistral") || lower.contains("devstral") { return "Mistral" }
        if lower.contains("deepseek") { return "DeepSeek" }
        if lower.contains("lfm") { return "LFM" }
        return arch?.capitalized ?? "Other"
    }

    public var sizeGigabytes: Double {
        Double(size) / 1_073_741_824.0
    }
}

public struct ModelsCatalogResponse: Codable, Equatable, Sendable {
    public let schema: Int
    public let downloaded: [DownloadedModel]
    public let catalog: [CatalogEntry]
    public let catalogUpdated: String?
    public let catalogFetched: TimeInterval?

    enum CodingKeys: String, CodingKey {
        case schema
        case downloaded
        case catalog
        case catalogUpdated = "catalog_updated"
        case catalogFetched = "catalog_fetched"
    }

    public init(
        schema: Int = 1,
        downloaded: [DownloadedModel] = [],
        catalog: [CatalogEntry] = [],
        catalogUpdated: String? = nil,
        catalogFetched: TimeInterval? = nil
    ) {
        self.schema = schema
        self.downloaded = downloaded
        self.catalog = catalog
        self.catalogUpdated = catalogUpdated
        self.catalogFetched = catalogFetched
    }
}

public struct RuntimeInfo: Equatable, Sendable, Identifiable {
    public let id: String
    public let state: String
    public let installName: String
    public let version: String
    public let installable: String
    public let reads: String
    public let deviceMemoryBudget: String
    public let worker: String

    public init(
        id: String,
        state: String,
        installName: String,
        version: String,
        installable: String,
        reads: String,
        deviceMemoryBudget: String,
        worker: String
    ) {
        self.id = id
        self.state = state
        self.installName = installName
        self.version = version
        self.installable = installable
        self.reads = reads
        self.deviceMemoryBudget = deviceMemoryBudget
        self.worker = worker
    }

    public var isReady: Bool {
        state.lowercased() == "ready"
    }

    public var isBaseRuntime: Bool {
        !id.contains("@")
    }

    /// Parses e.g. `"Metal: Apple M1 Ultra, 47.3 GB"` → `47.3`.
    public var parsedMemoryBudgetGB: Double? {
        guard let range = deviceMemoryBudget.range(of: #"([0-9]+(?:\.[0-9]+)?)\s*GB"#, options: .regularExpression) else {
            return nil
        }
        let match = deviceMemoryBudget[range]
            .replacingOccurrences(of: "GB", with: "")
            .trimmingCharacters(in: .whitespaces)
        return Double(match)
    }
}

// MARK: - Local Discovered Models

public struct LocalDiscoveredModel: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    public let displayName: String
    public let path: String
    public let runtime: String
    public let sizeBytes: Int64
    public let rootFolder: String
    public let isDirectory: Bool

    public init(
        displayName: String,
        path: String,
        runtime: String,
        sizeBytes: Int64,
        rootFolder: String,
        isDirectory: Bool
    ) {
        self.id = path
        self.displayName = displayName
        self.path = path
        self.runtime = runtime
        self.sizeBytes = sizeBytes
        self.rootFolder = rootFolder
        self.isDirectory = isDirectory
    }

    public var sizeGigabytes: Double {
        Double(sizeBytes) / 1_073_741_824.0
    }
}

// MARK: - System Memory & Telemetry

public enum MemoryPressureLevel: Int, Codable, Equatable, Sendable {
    case normal = 1
    case warn = 2
    case critical = 4

    public init(rawKernelValue: Int32) {
        switch rawKernelValue {
        case 4...: self = .critical
        case 2...3: self = .warn
        default: self = .normal
        }
    }

    public var label: String {
        switch self {
        case .normal: "Normal"
        case .warn: "Warn"
        case .critical: "Critical"
        }
    }
}

public struct SystemMemorySnapshot: Equatable, Sendable {
    public let timestamp: Date
    public let totalBytes: UInt64
    public let usedBytes: UInt64
    public let activeBytes: UInt64
    public let wiredBytes: UInt64
    public let compressedBytes: UInt64
    public let pressureLevel: MemoryPressureLevel

    public init(
        timestamp: Date = Date(),
        totalBytes: UInt64,
        usedBytes: UInt64,
        activeBytes: UInt64,
        wiredBytes: UInt64,
        compressedBytes: UInt64,
        pressureLevel: MemoryPressureLevel
    ) {
        self.timestamp = timestamp
        self.totalBytes = totalBytes
        self.usedBytes = usedBytes
        self.activeBytes = activeBytes
        self.wiredBytes = wiredBytes
        self.compressedBytes = compressedBytes
        self.pressureLevel = pressureLevel
    }

    public var totalGB: Double { Double(totalBytes) / 1_073_741_824.0 }
    public var usedGB: Double { Double(usedBytes) / 1_073_741_824.0 }
    public var usedPercent: Double {
        guard totalBytes > 0 else { return 0 }
        return min(max(Double(usedBytes) / Double(totalBytes) * 100.0, 0), 100.0)
    }
}

public struct TelemetrySample: Equatable, Sendable, Identifiable {
    public let id: TimeInterval
    public let timestamp: Date
    public let systemUsedPercent: Double
    public let systemUsedGB: Double
    public let systemTotalGB: Double
    public let pressureLevel: MemoryPressureLevel
    public let workerRSSGB: Double
    public let kvPoolUsed: Int
    public let kvPoolTotal: Int
    public let kvOccupancyPercent: Double
    public let prefillTokS: Double
    public let decodeTokS: Double
    public let ttftMs: Double
    public let prefillTokensTotal: Double
    public let decodeTokensTotal: Double
    public let warmPrefixTokensTotal: Double
    public let coldAdmissionsTotal: Double
    public let osPressureEventsTotal: Double
    public let pressureEvictionsTotal: Double
    public let modelName: String

    public init(
        timestamp: Date,
        systemUsedPercent: Double,
        systemUsedGB: Double,
        systemTotalGB: Double,
        pressureLevel: MemoryPressureLevel,
        workerRSSGB: Double,
        kvPoolUsed: Int,
        kvPoolTotal: Int,
        kvOccupancyPercent: Double,
        prefillTokS: Double,
        decodeTokS: Double,
        ttftMs: Double,
        prefillTokensTotal: Double,
        decodeTokensTotal: Double,
        warmPrefixTokensTotal: Double,
        coldAdmissionsTotal: Double,
        osPressureEventsTotal: Double,
        pressureEvictionsTotal: Double,
        modelName: String
    ) {
        self.id = timestamp.timeIntervalSince1970
        self.timestamp = timestamp
        self.systemUsedPercent = systemUsedPercent
        self.systemUsedGB = systemUsedGB
        self.systemTotalGB = systemTotalGB
        self.pressureLevel = pressureLevel
        self.workerRSSGB = workerRSSGB
        self.kvPoolUsed = kvPoolUsed
        self.kvPoolTotal = kvPoolTotal
        self.kvOccupancyPercent = kvOccupancyPercent
        self.prefillTokS = prefillTokS
        self.decodeTokS = decodeTokS
        self.ttftMs = ttftMs
        self.prefillTokensTotal = prefillTokensTotal
        self.decodeTokensTotal = decodeTokensTotal
        self.warmPrefixTokensTotal = warmPrefixTokensTotal
        self.coldAdmissionsTotal = coldAdmissionsTotal
        self.osPressureEventsTotal = osPressureEventsTotal
        self.pressureEvictionsTotal = pressureEvictionsTotal
        self.modelName = modelName
    }
}

public struct TokenPulseBucket: Equatable, Sendable, Identifiable {
    public let id: Int
    public let start: Date
    public let end: Date
    public let warmPrefixTokens: Double
    public let coldPrefillTokens: Double
    public let decodedTokens: Double

    public var totalTokens: Double {
        warmPrefixTokens + coldPrefillTokens + decodedTokens
    }

    public init(
        id: Int,
        start: Date,
        end: Date,
        warmPrefixTokens: Double,
        coldPrefillTokens: Double,
        decodedTokens: Double
    ) {
        self.id = id
        self.start = start
        self.end = end
        self.warmPrefixTokens = warmPrefixTokens
        self.coldPrefillTokens = coldPrefillTokens
        self.decodedTokens = decodedTokens
    }
}

public struct TokenPulseSnapshot: Equatable, Sendable {
    public let buckets: [TokenPulseBucket]
    public let windowSeconds: TimeInterval
    public let windowEnd: Date
    public let totalWarmTokens: Double
    public let totalColdPrefillTokens: Double
    public let totalDecodedTokens: Double

    public var prefixHitPercent: Double {
        let denom = totalWarmTokens + totalColdPrefillTokens
        guard denom > 0 else { return 0 }
        return (totalWarmTokens / denom) * 100.0
    }

    public init(
        buckets: [TokenPulseBucket],
        windowSeconds: TimeInterval,
        windowEnd: Date,
        totalWarmTokens: Double,
        totalColdPrefillTokens: Double,
        totalDecodedTokens: Double
    ) {
        self.buckets = buckets
        self.windowSeconds = windowSeconds
        self.windowEnd = windowEnd
        self.totalWarmTokens = totalWarmTokens
        self.totalColdPrefillTokens = totalColdPrefillTokens
        self.totalDecodedTokens = totalDecodedTokens
    }
}

// MARK: - Appearance & Settings

public enum AppearanceMode: String, Codable, CaseIterable, Sendable, Identifiable {
    case light
    case dark
    case system

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .light: "Light"
        case .dark: "Dark"
        case .system: "Auto"
        }
    }

    public var iconName: String {
        switch self {
        case .light: "sun.max.fill"
        case .dark: "moon.fill"
        case .system: "circle.lefthalf.filled"
        }
    }

    public var nextCycled: AppearanceMode {
        switch self {
        case .light: .dark
        case .dark: .system
        case .system: .light
        }
    }
}

public struct AppSettings: Codable, Equatable, Sendable {
    public var serverConfig: ServerConfig
    public var watchedFolders: [String]
    public var customModelPaths: [String]
    public var appearanceMode: AppearanceMode

    public init(
        serverConfig: ServerConfig = ServerConfig(),
        watchedFolders: [String] = AppSettings.defaultWatchedFolders(),
        customModelPaths: [String] = [],
        appearanceMode: AppearanceMode = .light
    ) {
        self.serverConfig = serverConfig
        self.watchedFolders = watchedFolders
        self.customModelPaths = customModelPaths
        self.appearanceMode = appearanceMode
    }

    enum CodingKeys: String, CodingKey {
        case serverConfig
        case watchedFolders
        case customModelPaths
        case appearanceMode
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.serverConfig = try container.decodeIfPresent(ServerConfig.self, forKey: .serverConfig) ?? ServerConfig()
        self.watchedFolders = try container.decodeIfPresent([String].self, forKey: .watchedFolders) ?? AppSettings.defaultWatchedFolders()
        self.customModelPaths = try container.decodeIfPresent([String].self, forKey: .customModelPaths) ?? []
        self.appearanceMode = try container.decodeIfPresent(AppearanceMode.self, forKey: .appearanceMode) ?? .light
    }

    public static let preferredExternalBaseRTModelsPath = "/Volumes/Extreme SSD/3 Resources/LLLM/basecompute"

    public static func resolvedBaseRTModelsPath(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        homeDirectory: String = FileManager.default.homeDirectoryForCurrentUser.path
    ) -> String {
        if let configured = environment["BASERT_MODELS_DIR"], !configured.isEmpty {
            return (configured as NSString).expandingTildeInPath
        }
        let fm = FileManager.default
        let externalParent = (preferredExternalBaseRTModelsPath as NSString).deletingLastPathComponent
        if fm.fileExists(atPath: preferredExternalBaseRTModelsPath) || fm.fileExists(atPath: externalParent) {
            return preferredExternalBaseRTModelsPath
        }
        return "\(homeDirectory)/Library/Caches/baseRT/models"
    }

    public static func defaultWatchedFolders() -> [String] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return [
            resolvedBaseRTModelsPath(homeDirectory: home),
            "\(home)/.cache/huggingface/hub"
        ]
    }
}

// MARK: - Hugging Face Hub Search Models

public enum CatalogSourceMode: String, CaseIterable, Sendable, Identifiable {
    case basertCatalog
    case huggingFaceHub

    public var id: String { rawValue }
}

public enum HFRuntimeFilter: String, CaseIterable, Sendable, Identifiable {
    case all = "All (MLX & GGUF)"
    case mlx = "MLX"
    case gguf = "GGUF"

    public var id: String { rawValue }
}

public struct HFHubModel: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    public let downloads: Int
    public let likes: Int
    public let tags: [String]
    public let pipelineTag: String?
    public let libraryName: String?
    public let isPrivate: Bool
    public let isGated: Bool
    public let lastModified: String?

    enum CodingKeys: String, CodingKey {
        case id
        case modelId
        case downloads
        case likes
        case tags
        case pipelineTag = "pipeline_tag"
        case libraryName = "library_name"
        case isPrivate = "private"
        case gated
        case lastModified
    }

    public init(
        id: String,
        downloads: Int = 0,
        likes: Int = 0,
        tags: [String] = [],
        pipelineTag: String? = nil,
        libraryName: String? = nil,
        isPrivate: Bool = false,
        isGated: Bool = false,
        lastModified: String? = nil
    ) {
        self.id = id
        self.downloads = downloads
        self.likes = likes
        self.tags = tags
        self.pipelineTag = pipelineTag
        self.libraryName = libraryName
        self.isPrivate = isPrivate
        self.isGated = isGated
        self.lastModified = lastModified
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let primary = try container.decodeIfPresent(String.self, forKey: .id), !primary.isEmpty {
            self.id = primary
        } else {
            self.id = try container.decode(String.self, forKey: .modelId)
        }
        self.downloads = try container.decodeIfPresent(Int.self, forKey: .downloads) ?? 0
        self.likes = try container.decodeIfPresent(Int.self, forKey: .likes) ?? 0
        self.tags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
        self.pipelineTag = try container.decodeIfPresent(String.self, forKey: .pipelineTag)
        self.libraryName = try container.decodeIfPresent(String.self, forKey: .libraryName)
        self.isPrivate = try container.decodeIfPresent(Bool.self, forKey: .isPrivate) ?? false
        if let boolGated = try? container.decodeIfPresent(Bool.self, forKey: .gated) {
            self.isGated = boolGated
        } else if let strGated = try? container.decodeIfPresent(String.self, forKey: .gated) {
            let lower = strGated.lowercased()
            self.isGated = !lower.isEmpty && lower != "false" && lower != "none"
        } else {
            self.isGated = false
        }
        self.lastModified = try container.decodeIfPresent(String.self, forKey: .lastModified)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(downloads, forKey: .downloads)
        try container.encode(likes, forKey: .likes)
        try container.encode(tags, forKey: .tags)
        try container.encodeIfPresent(pipelineTag, forKey: .pipelineTag)
        try container.encodeIfPresent(libraryName, forKey: .libraryName)
        try container.encode(isPrivate, forKey: .isPrivate)
        try container.encode(isGated, forKey: .gated)
        try container.encodeIfPresent(lastModified, forKey: .lastModified)
    }

    public var inferredRuntime: RuntimeChoice {
        let lowerID = id.lowercased()
        let lowerLib = (libraryName ?? "").lowercased()
        let lowerTags = Set(tags.map { $0.lowercased() })

        if lowerTags.contains("gguf") || lowerLib == "gguf" || lowerID.contains("gguf") {
            return .llamacpp
        }
        if lowerTags.contains("mlx") || lowerLib == "mlx" || lowerID.hasPrefix("mlx-community/") || lowerID.contains("mlx") {
            return .mlx
        }
        if lowerID.hasPrefix("basecompute/") {
            return .basert
        }
        return .auto
    }

    public var isGGUF: Bool {
        inferredRuntime == .llamacpp
    }

    public var isSuperfluidCompatible: Bool {
        switch inferredRuntime {
        case .basert, .llamacpp, .mlx: true
        case .auto: false
        }
    }

    public var runtimeBadge: String {
        switch inferredRuntime {
        case .mlx: "mlx"
        case .llamacpp: "llamacpp · gguf"
        case .basert: "basert"
        case .auto: "hub"
        }
    }
}

public struct HFGGUFVariant: Equatable, Sendable, Identifiable {
    public let quantTag: String
    public let primaryFile: String
    public let totalBytes: Int64
    public let shardCount: Int

    public var id: String { quantTag }

    public init(quantTag: String, primaryFile: String, totalBytes: Int64, shardCount: Int = 1) {
        self.quantTag = quantTag
        self.primaryFile = primaryFile
        self.totalBytes = totalBytes
        self.shardCount = shardCount
    }

    public var sizeGigabytes: Double {
        Double(totalBytes) / 1_073_741_824.0
    }

    public var menuLabel: String {
        if totalBytes > 0 {
            let shardSuffix = shardCount > 1 ? " (\(shardCount) shards)" : ""
            return "\(quantTag) · \(Formatters.byteSize(totalBytes))\(shardSuffix)"
        }
        return quantTag
    }
}

public struct HFRepoDetail: Equatable, Sendable {
    public let repoID: String
    public let totalWeightBytes: Int64
    public let ggufVariants: [HFGGUFVariant]
    public let recommendedQuantTag: String?

    public init(
        repoID: String,
        totalWeightBytes: Int64,
        ggufVariants: [HFGGUFVariant],
        recommendedQuantTag: String?
    ) {
        self.repoID = repoID
        self.totalWeightBytes = totalWeightBytes
        self.ggufVariants = ggufVariants
        self.recommendedQuantTag = recommendedQuantTag
    }

    public var totalWeightGigabytes: Double {
        Double(totalWeightBytes) / 1_073_741_824.0
    }
}

// MARK: - Formatting Helpers

public enum Formatters {
    public static func compactCount(_ count: Int) -> String {
        if count >= 1_000_000 {
            return String(format: "%.1fM", Double(count) / 1_000_000.0)
        }
        if count >= 1_000 {
            return String(format: "%.1fk", Double(count) / 1_000.0)
        }
        return "\(count)"
    }

    public static func byteSize(_ bytes: Int64) -> String {
        guard bytes > 0 else { return "0 B" }
        let gb = Double(bytes) / 1_073_741_824.0
        if gb >= 1.0 {
            return String(format: "%.1f GB", gb)
        }
        let mb = Double(bytes) / 1_048_576.0
        if mb >= 1.0 {
            return String(format: "%.0f MB", mb)
        }
        let kb = Double(bytes) / 1024.0
        return String(format: "%.0f KB", kb)
    }

    public static func compactTokens(_ count: Double) -> String {
        if count >= 1_000_000 {
            return String(format: "%.2fM", count / 1_000_000.0)
        }
        if count >= 1_000 {
            return String(format: "%.1fk", count / 1_000.0)
        }
        return String(format: "%.0f", count)
    }

    public static func integerWithCommas(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}
