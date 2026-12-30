import Foundation

// MARK: - Multi-Modality Role Slots

public enum ModelRole: String, CaseIterable, Codable, CodingKeyRepresentable, Sendable, Identifiable, Hashable {
    case inference
    case decisions
    case vision
    case stt
    case tts
    case image

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .inference: "Inference"
        case .decisions: "Decisions"
        case .vision: "Vision"
        case .stt: "Speech-to-Text"
        case .tts: "Text-to-Speech"
        case .image: "Image Generation"
        }
    }

    public var shortTitle: String {
        switch self {
        case .inference: "Inference"
        case .decisions: "Decisions"
        case .vision: "Vision"
        case .stt: "STT"
        case .tts: "TTS"
        case .image: "Image"
        }
    }

    public var icon: String {
        switch self {
        case .inference: "cpu"
        case .decisions: "bolt.horizontal.circle"
        case .vision: "eye"
        case .stt: "waveform"
        case .tts: "speaker.wave.2"
        case .image: "photo.artframe"
        }
    }

    public var isPhase1Native: Bool {
        switch self {
        case .inference, .decisions, .vision, .stt:
            return true
        case .tts, .image:
            return false
        }
    }

    public var defaultResidency: SlotResidency {
        switch self {
        case .inference, .decisions:
            return .pinned
        case .vision, .stt, .tts, .image:
            return .onDemand
        }
    }

    public var phaseBadgeText: String {
        isPhase1Native ? "Superfluid Native" : "Phase 2 Adapter Contract"
    }

    public var suggestedRuntimeHint: String {
        switch self {
        case .inference: "BaseRT · MLX · llama.cpp"
        case .decisions: "Superfluid Local or Remote API"
        case .vision: "BaseRT · MLX VLM"
        case .stt: "BaseRT Audio · Whisper"
        case .tts: "Sidecar Adapter Endpoint"
        case .image: "Sidecar Adapter Endpoint"
        }
    }

    public var supportsRemoteAPI: Bool {
        self == .decisions
    }
}

public enum SlotResidency: String, CaseIterable, Codable, Sendable, Identifiable, Hashable {
    case pinned
    case onDemand

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .pinned: "Pinned"
        case .onDemand: "On-Demand"
        }
    }
}

public enum RoleAssignment: Codable, Equatable, Hashable, Sendable {
    case unassigned
    case localSuperfluid(model: String, runtime: RuntimeChoice, residency: SlotResidency)
    case remoteAPI(profileID: String)
    case legacyJev(backendID: String)
    case sidecarAdapter(name: String, endpoint: String)

    public var isLocal: Bool {
        if case .localSuperfluid = self { return true }
        return false
    }

    public var isRemoteAPI: Bool {
        if case .remoteAPI = self { return true }
        return false
    }

    public var isLegacyJev: Bool {
        if case .legacyJev = self { return true }
        return false
    }

    public var isSidecarAdapter: Bool {
        if case .sidecarAdapter = self { return true }
        return false
    }

    public var isAssigned: Bool {
        switch self {
        case .unassigned:
            return false
        case .localSuperfluid(let model, _, _):
            return !model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .remoteAPI(let profileID):
            return !profileID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .legacyJev(let backendID):
            return !backendID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .sidecarAdapter(let name, let endpoint):
            return !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || !endpoint.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    public var displayModelName: String {
        switch self {
        case .unassigned:
            return "Unassigned"
        case .localSuperfluid(let model, _, _):
            let trimmed = model.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "Unassigned" : trimmed
        case .remoteAPI(let profileID):
            let trimmed = profileID.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "Remote API" : trimmed
        case .legacyJev(let backendID):
            let trimmed = backendID.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "Legacy JEV" : trimmed
        case .sidecarAdapter(let name, let endpoint):
            let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleanName.isEmpty { return cleanName }
            let cleanEndpoint = endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
            return cleanEndpoint.isEmpty ? "Sidecar Adapter" : cleanEndpoint
        }
    }

    public var residency: SlotResidency? {
        if case .localSuperfluid(_, _, let residency) = self {
            return residency
        }
        return nil
    }

    public var localModelSpecifier: String? {
        if case .localSuperfluid(let model, _, _) = self {
            let trimmed = model.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        return nil
    }

    public var localRuntime: RuntimeChoice? {
        if case .localSuperfluid(_, let runtime, _) = self {
            return runtime
        }
        return nil
    }

    public var remoteProfileID: String? {
        if case .remoteAPI(let profileID) = self {
            let trimmed = profileID.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        return nil
    }
}

// MARK: - Remote API Profiles, Rate Cards & JEV Settings

public struct RemoteAPIProfile: Codable, Equatable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var baseURL: String
    public var apiKey: String
    public var model: String
    public var protocolType: String
    public var enabled: Bool

    public init(
        id: String,
        name: String,
        baseURL: String,
        apiKey: String = "",
        model: String = "",
        protocolType: String = "typesafe",
        enabled: Bool = true
    ) {
        self.id = id
        self.name = name
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.model = model
        self.protocolType = protocolType
        self.enabled = enabled
    }

    public var hostDisplay: String {
        if let url = URL(string: baseURL), let host = url.host, !host.isEmpty {
            return host
        }
        return baseURL
    }
}

public struct ModelRateCard: Codable, Equatable, Hashable, Sendable {
    public var inputPerMillion: Double
    public var outputPerMillion: Double

    public init(inputPerMillion: Double = 0, outputPerMillion: Double = 0) {
        self.inputPerMillion = inputPerMillion
        self.outputPerMillion = outputPerMillion
    }

    enum CodingKeys: String, CodingKey {
        case inputPerMtok = "input_per_mtok"
        case outputPerMtok = "output_per_mtok"
        case inputPerMillion = "input_per_million"
        case outputPerMillion = "output_per_million"
        case inputPerMillionCamel = "inputPerMillion"
        case outputPerMillionCamel = "outputPerMillion"
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.inputPerMillion = try c.decodeIfPresent(Double.self, forKey: .inputPerMtok)
            ?? c.decodeIfPresent(Double.self, forKey: .inputPerMillion)
            ?? c.decodeIfPresent(Double.self, forKey: .inputPerMillionCamel)
            ?? 0
        self.outputPerMillion = try c.decodeIfPresent(Double.self, forKey: .outputPerMtok)
            ?? c.decodeIfPresent(Double.self, forKey: .outputPerMillion)
            ?? c.decodeIfPresent(Double.self, forKey: .outputPerMillionCamel)
            ?? 0
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(inputPerMillion, forKey: .inputPerMtok)
        try c.encode(outputPerMillion, forKey: .outputPerMtok)
    }
}

public struct JevSettingsSnapshot: Codable, Equatable, Hashable, Sendable {
    public var selectedBackend: String
    public var superfluidDecisionModel: String
    public var fallbackToRemoteAPI: Bool
    public var fallbackRemoteProfileID: String
    public var decisionCacheEnabled: Bool
    public var decisionCacheTTLDays: Int

    public init(
        selectedBackend: String = "",
        superfluidDecisionModel: String = "",
        fallbackToRemoteAPI: Bool = false,
        fallbackRemoteProfileID: String = "",
        decisionCacheEnabled: Bool = true,
        decisionCacheTTLDays: Int = 14
    ) {
        self.selectedBackend = selectedBackend
        self.superfluidDecisionModel = superfluidDecisionModel
        self.fallbackToRemoteAPI = fallbackToRemoteAPI
        self.fallbackRemoteProfileID = fallbackRemoteProfileID
        self.decisionCacheEnabled = decisionCacheEnabled
        self.decisionCacheTTLDays = decisionCacheTTLDays
    }
}

// MARK: - Decision Gateway Lifecycle, Cache, Health, Probe & Analytics

public enum DecisionGatewayOwnerState: Equatable, Hashable, Sendable {
    case stopped
    case starting
    case runningManaged(pid: Int32)
    case externalOwner(pid: Int32?)
    case failed(String)

    public var isRunning: Bool {
        switch self {
        case .runningManaged, .externalOwner:
            return true
        case .stopped, .starting, .failed:
            return false
        }
    }

    public var pid: Int32? {
        switch self {
        case .runningManaged(let pid):
            return pid
        case .externalOwner(let pid):
            return pid
        case .stopped, .starting, .failed:
            return nil
        }
    }

    public var statusTitle: String {
        switch self {
        case .stopped:
            return "Stopped"
        case .starting:
            return "Starting…"
        case .runningManaged(let pid):
            return "Managed (PID \(pid))"
        case .externalOwner(let pid):
            if let pid {
                return "External Owner (PID \(pid))"
            }
            return "External Owner"
        case .failed(let message):
            return message
        }
    }
}

public struct DecisionCacheStats: Codable, Equatable, Hashable, Sendable {
    public var enabled: Bool
    public var ttlDays: Int
    public var entryCount: Int
    public var maxRows: Int
    public var totalRequests: Int
    public var cacheHits: Int
    /// Hit rate as a fraction in `0.0...1.0`.
    public var hitRate: Double
    public var avoidedInputTokens: Int
    public var avoidedOutputTokens: Int
    public var avoidedCostUSD: Double
    public var avoidedLatencyMS: Double

    public init(
        enabled: Bool = true,
        ttlDays: Int = 14,
        entryCount: Int = 0,
        maxRows: Int = 50_000,
        totalRequests: Int = 0,
        cacheHits: Int = 0,
        hitRate: Double = 0,
        avoidedInputTokens: Int = 0,
        avoidedOutputTokens: Int = 0,
        avoidedCostUSD: Double = 0,
        avoidedLatencyMS: Double = 0
    ) {
        self.enabled = enabled
        self.ttlDays = ttlDays
        self.entryCount = entryCount
        self.maxRows = maxRows
        self.totalRequests = totalRequests
        self.cacheHits = cacheHits
        self.hitRate = hitRate
        self.avoidedInputTokens = avoidedInputTokens
        self.avoidedOutputTokens = avoidedOutputTokens
        self.avoidedCostUSD = avoidedCostUSD
        self.avoidedLatencyMS = avoidedLatencyMS
    }

    public var hitRatePercent: Double {
        hitRate * 100.0
    }
}

public struct DecisionGatewayHealth: Codable, Equatable, Hashable, Sendable {
    public var status: String
    public var activeBackend: String?
    public var superfluidURL: String?
    public var cacheEnabled: Bool?
    public var version: String?
    public var pid: Int32?

    public init(
        status: String,
        activeBackend: String? = nil,
        superfluidURL: String? = nil,
        cacheEnabled: Bool? = nil,
        version: String? = nil,
        pid: Int32? = nil
    ) {
        self.status = status
        self.activeBackend = activeBackend
        self.superfluidURL = superfluidURL
        self.cacheEnabled = cacheEnabled
        self.version = version
        self.pid = pid
    }

    public var isOK: Bool {
        let lower = status.lowercased()
        return lower == "ok" || lower == "healthy" || lower == "running"
    }
}

public struct DecisionProviderInfo: Codable, Equatable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var kind: String
    public var available: Bool
    public var model: String?
    public var detail: String?

    public init(
        id: String,
        name: String,
        kind: String = "remote",
        available: Bool = true,
        model: String? = nil,
        detail: String? = nil
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.available = available
        self.model = model
        self.detail = detail
    }
}

public struct DecisionProbeResult: Codable, Equatable, Hashable, Sendable {
    public var success: Bool
    public var latencyMS: Double
    public var chosenValue: String?
    public var backendID: String?
    public var cached: Bool
    public var errorMessage: String?

    public init(
        success: Bool,
        latencyMS: Double,
        chosenValue: String? = nil,
        backendID: String? = nil,
        cached: Bool = false,
        errorMessage: String? = nil
    ) {
        self.success = success
        self.latencyMS = latencyMS
        self.chosenValue = chosenValue
        self.backendID = backendID
        self.cached = cached
        self.errorMessage = errorMessage
    }
}

public struct DecisionOutcomeEntry: Codable, Equatable, Hashable, Sendable, Identifiable {
    public var id: String
    public var timestamp: Date?
    public var backendID: String
    public var status: String
    public var latencyMS: Double
    public var cached: Bool
    public var costUSD: Double

    public init(
        id: String = UUID().uuidString,
        timestamp: Date? = nil,
        backendID: String = "",
        status: String = "complete",
        latencyMS: Double = 0,
        cached: Bool = false,
        costUSD: Double = 0
    ) {
        self.id = id
        self.timestamp = timestamp
        self.backendID = backendID
        self.status = status
        self.latencyMS = latencyMS
        self.cached = cached
        self.costUSD = costUSD
    }
}

public struct DecisionAnalyticsSummary: Codable, Equatable, Hashable, Sendable {
    public var totalRequests: Int
    public var cacheHits: Int
    public var liveComplete: Int
    public var failed: Int
    public var medianLiveLatencyMS: Double
    public var medianCachedLatencyMS: Double
    public var avoidedCostUSD: Double
    public var recentOutcomes: [DecisionOutcomeEntry]

    public init(
        totalRequests: Int = 0,
        cacheHits: Int = 0,
        liveComplete: Int = 0,
        failed: Int = 0,
        medianLiveLatencyMS: Double = 0,
        medianCachedLatencyMS: Double = 0,
        avoidedCostUSD: Double = 0,
        recentOutcomes: [DecisionOutcomeEntry] = []
    ) {
        self.totalRequests = totalRequests
        self.cacheHits = cacheHits
        self.liveComplete = liveComplete
        self.failed = failed
        self.medianLiveLatencyMS = medianLiveLatencyMS
        self.medianCachedLatencyMS = medianCachedLatencyMS
        self.avoidedCostUSD = avoidedCostUSD
        self.recentOutcomes = recentOutcomes
    }

    public var cacheHitRate: Double {
        guard totalRequests > 0 else { return 0 }
        return min(max(Double(cacheHits) / Double(totalRequests), 0), 1.0)
    }
}

// MARK: - Metal Memory Headroom Estimator

public struct MetalMemoryHeadroom: Equatable, Hashable, Sendable {
    public let physicalMemoryBytes: UInt64
    public let gpuBudgetBytes: UInt64
    public let systemUsedBytes: UInt64
    public let estimatedPinnedModelsBytes: UInt64

    public init(
        physicalMemoryBytes: UInt64,
        gpuBudgetBytes: UInt64,
        systemUsedBytes: UInt64,
        estimatedPinnedModelsBytes: UInt64
    ) {
        self.physicalMemoryBytes = physicalMemoryBytes
        self.gpuBudgetBytes = gpuBudgetBytes
        self.systemUsedBytes = systemUsedBytes
        self.estimatedPinnedModelsBytes = estimatedPinnedModelsBytes
    }

    private static let bytesPerGiB: Double = 1024.0 * 1024.0 * 1024.0

    public var physicalMemoryGB: Double { Double(physicalMemoryBytes) / Self.bytesPerGiB }
    public var gpuBudgetGB: Double { Double(gpuBudgetBytes) / Self.bytesPerGiB }
    public var systemUsedGB: Double { Double(systemUsedBytes) / Self.bytesPerGiB }
    public var estimatedPinnedModelsGB: Double { Double(estimatedPinnedModelsBytes) / Self.bytesPerGiB }

    public var availableHeadroomBytes: UInt64 {
        gpuBudgetBytes > estimatedPinnedModelsBytes ? (gpuBudgetBytes - estimatedPinnedModelsBytes) : 0
    }

    public var availableHeadroomGB: Double {
        Double(availableHeadroomBytes) / Self.bytesPerGiB
    }

    public var pinnedFraction: Double {
        guard gpuBudgetBytes > 0 else { return 0 }
        return min(max(Double(estimatedPinnedModelsBytes) / Double(gpuBudgetBytes), 0), 1.5)
    }

    public var systemUsedFraction: Double {
        guard physicalMemoryBytes > 0 else { return 0 }
        return min(max(Double(systemUsedBytes) / Double(physicalMemoryBytes), 0), 1.0)
    }

    public var isOverBudget: Bool {
        estimatedPinnedModelsBytes > gpuBudgetBytes
    }

    /// Computes live Metal GPU headroom using `SystemMemorySampler`.
    public static func current(
        pinnedModels: [String] = [],
        knownModelSizes: [String: UInt64] = [:],
        explicitGPUBudgetBytes: UInt64? = nil
    ) -> MetalMemoryHeadroom {
        let snapshot = SystemMemorySampler.sample()
        return calculate(
            physicalMemoryBytes: snapshot.totalBytes,
            systemUsedBytes: snapshot.usedBytes,
            pinnedModels: pinnedModels,
            knownModelSizes: knownModelSizes,
            explicitGPUBudgetBytes: explicitGPUBudgetBytes
        )
    }

    /// Deterministic headroom calculation for UI and unit testing.
    /// Apple Silicon macOS allocates ~75% of unified physical RAM as the default Metal GPU working set.
    public static func calculate(
        physicalMemoryBytes: UInt64,
        systemUsedBytes: UInt64,
        pinnedModels: [String] = [],
        knownModelSizes: [String: UInt64] = [:],
        explicitGPUBudgetBytes: UInt64? = nil
    ) -> MetalMemoryHeadroom {
        let gpuBudget = explicitGPUBudgetBytes ?? UInt64(Double(physicalMemoryBytes) * 0.75)
        var seen = Set<String>()
        var pinnedTotal: UInt64 = 0
        for rawModel in pinnedModels {
            let trimmed = rawModel.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, seen.insert(trimmed).inserted else { continue }
            pinnedTotal &+= estimatedModelFootprintBytes(
                for: trimmed,
                knownSizeBytes: knownModelSizes[trimmed]
            )
        }
        return MetalMemoryHeadroom(
            physicalMemoryBytes: physicalMemoryBytes,
            gpuBudgetBytes: gpuBudget,
            systemUsedBytes: systemUsedBytes,
            estimatedPinnedModelsBytes: pinnedTotal
        )
    }

    /// Estimates resident Metal footprint (weights + ~15% KV/runtime overhead) from known disk size
    /// or heuristic parsing of parameter count and quantization tags in the model name/size string.
    public static func estimatedModelFootprintBytes(
        for modelIdentifier: String,
        knownSizeBytes: UInt64? = nil
    ) -> UInt64 {
        let trimmed = modelIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return 0 }

        if let known = knownSizeBytes, known > 0 {
            return UInt64(Double(known) * 1.15)
        }

        let lower = trimmed.lowercased()

        // Direct explicit size string like "18.5 GB" or "4096 MB"
        if let explicitBytes = parseExplicitByteSize(lower) {
            return UInt64(Double(explicitBytes) * 1.15)
        }

        // Parse parameter count like "35b", "1.7b", "12b", "0.5b", "70b"
        let paramBillions = parseParameterBillions(lower) ?? 4.0

        // Estimate bytes per parameter from quant tag
        let bytesPerParam: Double
        if lower.contains("bf16") || lower.contains("fp16") || lower.contains("f16") {
            bytesPerParam = 2.05
        } else if lower.contains("fp32") || lower.contains("f32") {
            bytesPerParam = 4.0
        } else if lower.contains("q8") || lower.contains("8bit") || lower.contains("8-bit") || lower.contains("int8") {
            bytesPerParam = 1.08
        } else if lower.contains("q6") || lower.contains("6bit") || lower.contains("6-bit") {
            bytesPerParam = 0.82
        } else if lower.contains("q5") || lower.contains("5bit") || lower.contains("5-bit") {
            bytesPerParam = 0.70
        } else if lower.contains("q4") || lower.contains("4bit") || lower.contains("4-bit") || lower.contains("iq4") {
            bytesPerParam = 0.56
        } else if lower.contains("q3") || lower.contains("3bit") || lower.contains("iq3") {
            bytesPerParam = 0.44
        } else if lower.contains("q2") || lower.contains("2bit") || lower.contains("iq2") {
            bytesPerParam = 0.34
        } else {
            bytesPerParam = 0.65
        }

        let rawWeightBytes = paramBillions * 1_000_000_000.0 * bytesPerParam
        let withOverhead = rawWeightBytes * 1.15
        return UInt64(max(withOverhead, 256.0 * 1024.0 * 1024.0))
    }

    private static func parseExplicitByteSize(_ lower: String) -> UInt64? {
        let pattern = #"(\d+(?:\.\d+)?)\s*(gb|gib|mb|mib)\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: lower, range: NSRange(lower.startIndex..., in: lower)),
              let numRange = Range(match.range(at: 1), in: lower),
              let unitRange = Range(match.range(at: 2), in: lower),
              let value = Double(lower[numRange]) else {
            return nil
        }
        let unit = String(lower[unitRange])
        if unit.hasPrefix("g") {
            return UInt64(value * bytesPerGiB)
        }
        return UInt64(value * 1024.0 * 1024.0)
    }

    private static func parseParameterBillions(_ lower: String) -> Double? {
        // Match parameter sizes such as "35b", "1.7b", "0.5b" (preferring the first/largest total parameter count
        // rather than active MoE suffix like "a3b" by requiring a non-'a' boundary before the digits).
        let pattern = #"(?:^|[^a-z0-9])(\d+(?:\.\d+)?)b(?:$|[^a-z0-9])"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let matches = regex.matches(in: lower, range: NSRange(lower.startIndex..., in: lower))
        for match in matches {
            if let numRange = Range(match.range(at: 1), in: lower),
               let value = Double(lower[numRange]),
               value > 0.05 && value <= 2000 {
                return value
            }
        }
        return nil
    }
}
