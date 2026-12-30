import Darwin
import Foundation

// MARK: - JEV File Store (`~/Library/Application Support/JEV Menu Bar/`)

public struct JevStore: Sendable {
    public let baseDirectory: URL

    public static var defaultBaseDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Application Support", isDirectory: true)
            .appendingPathComponent("JEV Menu Bar", isDirectory: true)
    }

    public init(baseDirectory: URL = defaultBaseDirectory) {
        self.baseDirectory = baseDirectory
    }

    public var secureDirectoryURL: URL {
        baseDirectory.appendingPathComponent(".secure", isDirectory: true)
    }

    public var typesafeURL: URL {
        secureDirectoryURL.appendingPathComponent("typesafe.json", isDirectory: false)
    }

    public var ratesURL: URL {
        baseDirectory.appendingPathComponent("rates.json", isDirectory: false)
    }

    public var settingsURL: URL {
        baseDirectory.appendingPathComponent("settings.json", isDirectory: false)
    }

    // MARK: - Remote API Profiles (`.secure/typesafe.json`)

    public func loadRemoteProfiles() -> [RemoteAPIProfile] {
        guard let root = readJSONObject(at: typesafeURL),
              let rawConfigs = root["configs"] as? [[String: Any]] else {
            return []
        }

        return rawConfigs.compactMap { row in
            guard let id = Self.nonEmptyString(row["id"]) else { return nil }
            let name = Self.nonEmptyString(row["name"]) ?? id
            let baseURL = Self.nonEmptyString(row["endpoint"])
                ?? Self.nonEmptyString(row["base_url"])
                ?? Self.nonEmptyString(row["baseURL"])
                ?? ""
            let apiKey = (row["api_key"] as? String)
                ?? (row["apiKey"] as? String)
                ?? ""
            let model = (row["model"] as? String) ?? ""
            let protocolType = Self.nonEmptyString(row["protocol"])
                ?? Self.nonEmptyString(row["protocol_type"])
                ?? "typesafe"
            let enabled = (row["enabled"] as? Bool) ?? true

            return RemoteAPIProfile(
                id: id,
                name: name,
                baseURL: baseURL,
                apiKey: apiKey,
                model: model,
                protocolType: protocolType,
                enabled: enabled
            )
        }
    }

    public func upsertRemoteProfile(_ profile: RemoteAPIProfile) throws {
        var root = readJSONObject(at: typesafeURL) ?? [:]
        var rows = (root["configs"] as? [[String: Any]]) ?? []

        if let index = rows.firstIndex(where: { Self.nonEmptyString($0["id"]) == profile.id }) {
            rows[index] = mergeProfile(profile, into: rows[index])
        } else {
            rows.append(mergeProfile(profile, into: [:]))
        }

        root["configs"] = rows
        try writeJSONObject(root, to: typesafeURL, mode: 0o600, directoryMode: 0o700)
    }

    public func deleteRemoteProfile(id: String) throws {
        guard var root = readJSONObject(at: typesafeURL),
              var rows = root["configs"] as? [[String: Any]] else {
            return
        }
        rows.removeAll { Self.nonEmptyString($0["id"]) == id }
        root["configs"] = rows
        try writeJSONObject(root, to: typesafeURL, mode: 0o600, directoryMode: 0o700)
    }

    public func saveRemoteProfiles(_ profiles: [RemoteAPIProfile]) throws {
        var root = readJSONObject(at: typesafeURL) ?? [:]
        let existingRows = (root["configs"] as? [[String: Any]]) ?? []
        var existingByID: [String: [String: Any]] = [:]
        for row in existingRows {
            if let id = Self.nonEmptyString(row["id"]) {
                existingByID[id] = row
            }
        }

        let mergedRows = profiles.map { profile in
            mergeProfile(profile, into: existingByID[profile.id] ?? [:])
        }
        root["configs"] = mergedRows
        try writeJSONObject(root, to: typesafeURL, mode: 0o600, directoryMode: 0o700)
    }

    private func mergeProfile(_ profile: RemoteAPIProfile, into existing: [String: Any]) -> [String: Any] {
        var row = existing
        row["id"] = profile.id
        row["name"] = profile.name
        row["api_key"] = profile.apiKey
        row["model"] = profile.model
        row["enabled"] = profile.enabled

        if existing["endpoint"] == nil && existing["base_url"] != nil {
            row["base_url"] = profile.baseURL
        } else {
            row["endpoint"] = profile.baseURL
        }

        let trimmedProto = profile.protocolType.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedProto.isEmpty {
            if existing["protocol"] != nil || existing["protocol_type"] == nil {
                row["protocol"] = trimmedProto
            } else {
                row["protocol_type"] = trimmedProto
            }
        }
        return row
    }

    // MARK: - Rate Cards (`rates.json`)

    public func loadRates() -> [String: ModelRateCard] {
        guard let root = readJSONObject(at: ratesURL) else { return [:] }
        let rawMap: [String: Any]
        if let nested = root["rates"] as? [String: Any] {
            rawMap = nested
        } else {
            rawMap = root
        }

        var result: [String: ModelRateCard] = [:]
        for (key, value) in rawMap {
            guard let dict = value as? [String: Any] else { continue }
            let input = Self.doubleValue(dict["input_per_mtok"])
                ?? Self.doubleValue(dict["input_per_million"])
                ?? Self.doubleValue(dict["inputPerMillion"])
                ?? 0
            let output = Self.doubleValue(dict["output_per_mtok"])
                ?? Self.doubleValue(dict["output_per_million"])
                ?? Self.doubleValue(dict["outputPerMillion"])
                ?? 0
            result[key] = ModelRateCard(inputPerMillion: input, outputPerMillion: output)
        }
        return result
    }

    public func saveRates(_ rates: [String: ModelRateCard]) throws {
        var root = readJSONObject(at: ratesURL) ?? [:]
        var serialized: [String: [String: Double]] = [:]
        for (key, card) in rates {
            serialized[key] = [
                "input_per_mtok": card.inputPerMillion,
                "output_per_mtok": card.outputPerMillion
            ]
        }
        root["rates"] = serialized
        try writeJSONObject(root, to: ratesURL, mode: 0o600)
    }

    public func upsertRate(forKey key: String, rate: ModelRateCard) throws {
        var current = loadRates()
        current[key] = rate
        try saveRates(current)
    }

    // MARK: - Gateway Settings (`settings.json`)

    public func loadSettings() -> JevSettingsSnapshot {
        guard let root = readJSONObject(at: settingsURL) else {
            return JevSettingsSnapshot()
        }

        return JevSettingsSnapshot(
            selectedBackend: (root["selected_backend"] as? String) ?? "",
            superfluidDecisionModel: (root["superfluid_decision_model"] as? String) ?? "",
            fallbackToRemoteAPI: Self.boolValue(root["fallback_to_remote_api"]) ?? false,
            fallbackRemoteProfileID: (root["fallback_remote_profile_id"] as? String) ?? "",
            decisionCacheEnabled: Self.boolValue(root["decision_cache_enabled"]) ?? true,
            decisionCacheTTLDays: Self.intValue(root["decision_cache_ttl_days"]) ?? 14
        )
    }

    public func saveSettings(_ snapshot: JevSettingsSnapshot) throws {
        var root = readJSONObject(at: settingsURL) ?? [:]
        root["selected_backend"] = snapshot.selectedBackend
        root["superfluid_decision_model"] = snapshot.superfluidDecisionModel
        root["fallback_to_remote_api"] = snapshot.fallbackToRemoteAPI
        root["fallback_remote_profile_id"] = snapshot.fallbackRemoteProfileID
        root["decision_cache_enabled"] = snapshot.decisionCacheEnabled
        root["decision_cache_ttl_days"] = max(1, snapshot.decisionCacheTTLDays)
        try writeJSONObject(root, to: settingsURL, mode: 0o600)
    }

    // MARK: - Single-Owner Port 8096 Guard

    /// Returns the listening PID owning TCP port 8096 (if any) using `lsof`.
    public static func detectPort8096OwnerPID() -> Int32? {
        detectPortOwnerPID(port: 8096)
    }

    public static func detectPortOwnerPID(port: Int) -> Int32? {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/sbin/lsof")
        task.arguments = ["-nP", "-iTCP:\(port)", "-sTCP:LISTEN", "-t"]

        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = FileHandle.nullDevice

        do {
            try task.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            task.waitUntilExit()
            guard task.terminationStatus == 0,
                  let text = String(data: data, encoding: .utf8) else {
                return nil
            }
            for line in text.split(whereSeparator: \.isNewline) {
                if let pid = Int32(line.trimmingCharacters(in: .whitespacesAndNewlines)), pid > 0 {
                    return pid
                }
            }
            return nil
        } catch {
            return nil
        }
    }

    // MARK: - JSON Helpers

    private func readJSONObject(at url: URL) -> [String: Any]? {
        guard let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data, options: []),
              let dict = object as? [String: Any] else {
            return nil
        }
        return dict
    }

    private func writeJSONObject(
        _ object: [String: Any],
        to url: URL,
        mode: mode_t = 0o600,
        directoryMode: mode_t? = nil
    ) throws {
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let directoryMode {
            _ = Darwin.chmod(dir.path, directoryMode)
        }
        let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: url, options: .atomic)
        _ = Darwin.chmod(url.path, mode)
    }

    private static func nonEmptyString(_ raw: Any?) -> String? {
        guard let s = raw as? String else { return nil }
        let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func doubleValue(_ raw: Any?) -> Double? {
        if let d = raw as? Double { return d }
        if let n = raw as? NSNumber { return n.doubleValue }
        if let s = raw as? String { return Double(s) }
        return nil
    }

    private static func intValue(_ raw: Any?) -> Int? {
        if let i = raw as? Int { return i }
        if let n = raw as? NSNumber { return n.intValue }
        if let s = raw as? String { return Int(s) }
        return nil
    }

    private static func boolValue(_ raw: Any?) -> Bool? {
        if let b = raw as? Bool { return b }
        if let n = raw as? NSNumber { return n.boolValue }
        if let s = raw as? String {
            switch s.lowercased() {
            case "true", "1", "yes": return true
            case "false", "0", "no": return false
            default: return nil
            }
        }
        return nil
    }
}

// MARK: - Loopback HTTP Client for Bundled JEV Decision Gateway (`:8096`)

public actor JevGatewayClient {
    public let baseURL: URL
    private let session: URLSession

    public init(
        baseURL: URL = URL(string: "http://127.0.0.1:8096")!,
        timeoutSeconds: TimeInterval = 5.0
    ) {
        self.baseURL = baseURL
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = timeoutSeconds
        config.timeoutIntervalForResource = max(timeoutSeconds * 2, 15.0)
        config.waitsForConnectivity = false
        self.session = URLSession(configuration: config)
    }

    public func fetchHealth() async throws -> DecisionGatewayHealth {
        let (data, _) = try await performRequest(path: "health", method: "GET")
        guard let dict = parseJSONDict(data) else {
            throw URLError(.cannotParseResponse)
        }
        let status = (dict["status"] as? String)
            ?? ((dict["ok"] as? Bool) == true ? "ok" : "unknown")
        let activeBackend = (dict["active_backend"] as? String)
            ?? (dict["selected_backend"] as? String)
            ?? (dict["backend"] as? String)
        let superfluidURL = dict["superfluid_url"] as? String
        let cacheEnabled = (dict["cache_enabled"] as? Bool)
            ?? (dict["decision_cache_enabled"] as? Bool)
        let version = dict["version"] as? String
        let pid = Self.intValue(dict["pid"]).map(Int32.init)

        return DecisionGatewayHealth(
            status: status,
            activeBackend: activeBackend,
            superfluidURL: superfluidURL,
            cacheEnabled: cacheEnabled,
            version: version,
            pid: pid
        )
    }

    public func fetchProviders() async throws -> [DecisionProviderInfo] {
        let (data, _) = try await performRequest(path: "providers", method: "GET")
        return try Self.parseProviders(from: data)
    }

    public static func parseProviders(from data: Data) throws -> [DecisionProviderInfo] {
        guard let obj = try? JSONSerialization.jsonObject(with: data, options: []) else {
            throw URLError(.cannotParseResponse)
        }

        let rawList: [[String: Any]]
        if let dict = obj as? [String: Any], let arr = dict["providers"] as? [[String: Any]] {
            rawList = arr
        } else if let dict = obj as? [String: Any], let arr = dict["data"] as? [[String: Any]] {
            rawList = arr
        } else if let arr = obj as? [[String: Any]] {
            rawList = arr
        } else {
            rawList = []
        }

        return rawList.compactMap { row in
            let candidates = [
                row["backend_id"] as? String,
                row["id"] as? String,
                row["backend"] as? String
            ]
            guard var id = candidates
                .compactMap({ $0?.trimmingCharacters(in: .whitespacesAndNewlines) })
                .first(where: { !$0.isEmpty }) else {
                return nil
            }
            let name = (row["name"] as? String) ?? (row["label"] as? String) ?? id
            let kind: String
            if let k = row["kind"] as? String, !k.isEmpty {
                kind = k
            } else if id.hasPrefix("superfluid:") {
                kind = "superfluid"
            } else if id.hasPrefix("remote:") {
                kind = "remote"
            } else {
                kind = "legacy"
            }
            if kind == "remote" && !id.hasPrefix("remote:") {
                id = "remote:\(id)"
            }
            let available = (row["available"] as? Bool) ?? (row["enabled"] as? Bool) ?? true
            let model = row["model"] as? String
            let detail = (row["detail"] as? String) ?? (row["endpoint"] as? String)
            return DecisionProviderInfo(
                id: id,
                name: name,
                kind: kind,
                available: available,
                model: model,
                detail: detail
            )
        }
    }

    public func fetchCacheStats() async throws -> DecisionCacheStats {
        let (data, _) = try await performRequest(path: "api/cache/stats", method: "GET")
        guard let dict = parseJSONDict(data) else {
            throw URLError(.cannotParseResponse)
        }

        let enabled = (dict["enabled"] as? Bool)
            ?? (dict["decision_cache_enabled"] as? Bool)
            ?? true
        let ttlDays = Self.intValue(dict["ttl_days"])
            ?? Self.intValue(dict["decision_cache_ttl_days"])
            ?? 14
        let entryCount = Self.intValue(dict["entry_count"])
            ?? Self.intValue(dict["cached_rows"])
            ?? Self.intValue(dict["rows"])
            ?? 0
        let maxRows = Self.intValue(dict["max_rows"]) ?? 50_000
        let totalRequests = Self.intValue(dict["total_requests"]) ?? 0
        let cacheHits = Self.intValue(dict["cache_hits"]) ?? 0

        let rawHitRate: Double
        if let r = Self.doubleValue(dict["hit_rate"]) {
            rawHitRate = r > 1.0 ? (r / 100.0) : r
        } else if let pct = Self.doubleValue(dict["hit_rate_pct"]) {
            rawHitRate = pct / 100.0
        } else if totalRequests > 0 {
            rawHitRate = Double(cacheHits) / Double(totalRequests)
        } else {
            rawHitRate = 0
        }

        let avoidedInput = Self.intValue(dict["avoided_input_tokens"]) ?? 0
        let avoidedOutput = Self.intValue(dict["avoided_output_tokens"]) ?? 0
        let avoidedCost = Self.doubleValue(dict["avoided_cost_usd"]) ?? 0
        let avoidedLatency = Self.doubleValue(dict["avoided_latency_ms"]) ?? 0

        return DecisionCacheStats(
            enabled: enabled,
            ttlDays: ttlDays,
            entryCount: entryCount,
            maxRows: maxRows,
            totalRequests: totalRequests,
            cacheHits: cacheHits,
            hitRate: min(max(rawHitRate, 0), 1.0),
            avoidedInputTokens: avoidedInput,
            avoidedOutputTokens: avoidedOutput,
            avoidedCostUSD: avoidedCost,
            avoidedLatencyMS: avoidedLatency
        )
    }

    public func clearCache() async throws {
        _ = try await performRequest(path: "api/cache/clear", method: "POST", body: Data("{}".utf8))
    }

    public func updateCacheConfig(enabled: Bool, ttlDays: Int) async throws {
        let payload: [String: Any] = [
            "enabled": enabled,
            "ttl_days": max(1, ttlDays),
            "decision_cache_enabled": enabled,
            "decision_cache_ttl_days": max(1, ttlDays)
        ]
        let body = try JSONSerialization.data(withJSONObject: payload, options: [])
        _ = try await performRequest(path: "api/cache/config", method: "POST", body: body)
    }

    public func fetchAnalyticsSummary() async throws -> DecisionAnalyticsSummary {
        let (data, _) = try await performRequest(path: "api/analytics", method: "GET")
        guard let dict = parseJSONDict(data) else {
            throw URLError(.cannotParseResponse)
        }

        let summary = (dict["summary"] as? [String: Any]) ?? dict
        let totalRequests = Self.intValue(summary["total_requests"]) ?? 0
        let cacheHits = Self.intValue(summary["cache_hits"]) ?? 0
        let liveComplete = Self.intValue(summary["live_complete"])
            ?? Self.intValue(summary["complete"])
            ?? max(0, totalRequests - cacheHits - (Self.intValue(summary["failed"]) ?? 0))
        let failed = Self.intValue(summary["failed"]) ?? 0
        let medianLiveMS = Self.doubleValue(summary["median_live_latency_ms"])
            ?? Self.doubleValue(summary["median_latency_ms"])
            ?? 0
        let medianCachedMS = Self.doubleValue(summary["median_cached_latency_ms"]) ?? 0
        let avoidedCost = Self.doubleValue(summary["avoided_cost_usd"]) ?? 0

        let rawRecent = (dict["recent_outcomes"] as? [[String: Any]])
            ?? (dict["recent"] as? [[String: Any]])
            ?? (summary["recent_outcomes"] as? [[String: Any]])
            ?? []

        let isoFormatter = ISO8601DateFormatter()
        let recent: [DecisionOutcomeEntry] = rawRecent.enumerated().map { idx, row in
            let id = (row["id"] as? String)
                ?? Self.intValue(row["id"]).map(String.init)
                ?? "outcome-\(idx)"
            var ts: Date?
            if let tsStr = row["timestamp"] as? String {
                ts = isoFormatter.date(from: tsStr)
            } else if let epoch = Self.doubleValue(row["timestamp"]) ?? Self.doubleValue(row["created_at"]) {
                ts = Date(timeIntervalSince1970: epoch)
            }
            let backend = (row["backend_id"] as? String)
                ?? (row["backend"] as? String)
                ?? ""
            let status = (row["status"] as? String) ?? "complete"
            let latency = Self.doubleValue(row["latency_ms"]) ?? 0
            let cached = (row["cached"] as? Bool) ?? (status == "cache_hit")
            let cost = Self.doubleValue(row["cost_usd"]) ?? 0
            return DecisionOutcomeEntry(
                id: id,
                timestamp: ts,
                backendID: backend,
                status: status,
                latencyMS: latency,
                cached: cached,
                costUSD: cost
            )
        }

        return DecisionAnalyticsSummary(
            totalRequests: totalRequests,
            cacheHits: cacheHits,
            liveComplete: liveComplete,
            failed: failed,
            medianLiveLatencyMS: medianLiveMS,
            medianCachedLatencyMS: medianCachedMS,
            avoidedCostUSD: avoidedCost,
            recentOutcomes: recent
        )
    }

    /// Runs a live `POST /v1/decision` red/blue schema contract probe against the active gateway.
    public func runProbe(bypassCache: Bool = false) async -> DecisionProbeResult {
        let startedAt = Date()
        let payload: [String: Any] = [
            "context": "The apple on the table is bright red. Answer strictly from the context.",
            "questions": [
                [
                    "id": "probe_color",
                    "type": "choice",
                    "prompt": "What color is the apple?",
                    "options": ["red", "blue"]
                ]
            ]
        ]

        do {
            let body = try JSONSerialization.data(withJSONObject: payload, options: [])
            var headers: [String: String] = ["Content-Type": "application/json"]
            if bypassCache {
                headers["X-JEV-No-Cache"] = "1"
            }
            let (data, http) = try await performRequest(
                path: "v1/decision",
                method: "POST",
                body: body,
                headers: headers,
                timeoutOverride: 30.0
            )
            let latencyMS = Date().timeIntervalSince(startedAt) * 1000.0
            let cacheHeader = http.value(forHTTPHeaderField: "X-JEV-Cache")?.lowercased()
            let backendHeader = http.value(forHTTPHeaderField: "X-JEV-Backend")
                ?? http.value(forHTTPHeaderField: "X-JEV-Fallback")

            guard let dict = parseJSONDict(data) else {
                return DecisionProbeResult(
                    success: false,
                    latencyMS: latencyMS,
                    backendID: backendHeader,
                    cached: cacheHeader == "hit",
                    errorMessage: "Gateway returned non-JSON decision payload."
                )
            }

            let cached = (dict["cached"] as? Bool) ?? (cacheHeader == "hit")
            let backendID = (dict["backend"] as? String)
                ?? (dict["provider"] as? String)
                ?? backendHeader
            let chosenValue = extractChosenValue(from: dict)

            return DecisionProbeResult(
                success: chosenValue != nil,
                latencyMS: latencyMS,
                chosenValue: chosenValue,
                backendID: backendID,
                cached: cached,
                errorMessage: chosenValue == nil ? "Decision response missing answer value." : nil
            )
        } catch {
            let latencyMS = Date().timeIntervalSince(startedAt) * 1000.0
            return DecisionProbeResult(
                success: false,
                latencyMS: latencyMS,
                errorMessage: error.localizedDescription
            )
        }
    }

    // MARK: - HTTP & Parsing Helpers

    private func performRequest(
        path: String,
        method: String,
        body: Data? = nil,
        headers: [String: String] = [:],
        timeoutOverride: TimeInterval? = nil
    ) async throws -> (Data, HTTPURLResponse) {
        var url = baseURL
        for segment in path.split(separator: "/") {
            url.appendPathComponent(String(segment))
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        if let timeoutOverride {
            request.timeoutInterval = timeoutOverride
        }
        if let body {
            request.httpBody = body
            if headers["Content-Type"] == nil {
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
        }
        for (k, v) in headers {
            request.setValue(v, forHTTPHeaderField: k)
        }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        guard (200..<300).contains(http.statusCode) else {
            let snippet = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            throw NSError(
                domain: "JevGatewayClient",
                code: http.statusCode,
                userInfo: [
                    NSLocalizedDescriptionKey: snippet.isEmpty
                        ? "JEV Gateway returned HTTP \(http.statusCode)."
                        : "HTTP \(http.statusCode): \(snippet)"
                ]
            )
        }
        return (data, http)
    }

    private func parseJSONDict(_ data: Data) -> [String: Any]? {
        guard let obj = try? JSONSerialization.jsonObject(with: data, options: []),
              let dict = obj as? [String: Any] else {
            return nil
        }
        return dict
    }

    private func extractChosenValue(from dict: [String: Any]) -> String? {
        if let answers = dict["answers"] as? [String: Any] {
            if let entry = answers["probe_color"] as? [String: Any] {
                if let v = entry["value"] { return String(describing: v) }
                if let v = entry["choice"] { return String(describing: v) }
            }
            if let first = answers.values.first {
                if let entry = first as? [String: Any], let v = entry["value"] ?? entry["choice"] {
                    return String(describing: v)
                }
                return String(describing: first)
            }
        }
        if let results = dict["results"] as? [[String: Any]], let first = results.first {
            if let v = first["value"] ?? first["choice"] ?? first["answer"] {
                return String(describing: v)
            }
        }
        if let decisions = dict["decisions"] as? [[String: Any]], let first = decisions.first {
            if let v = first["value"] ?? first["choice"] ?? first["answer"] {
                return String(describing: v)
            }
        }
        if let v = dict["value"] ?? dict["choice"] {
            return String(describing: v)
        }
        return nil
    }

    private static func doubleValue(_ raw: Any?) -> Double? {
        if let d = raw as? Double { return d }
        if let n = raw as? NSNumber { return n.doubleValue }
        if let s = raw as? String { return Double(s) }
        return nil
    }

    private static func intValue(_ raw: Any?) -> Int? {
        if let i = raw as? Int { return i }
        if let n = raw as? NSNumber { return n.intValue }
        if let s = raw as? String { return Int(s) }
        return nil
    }
}
