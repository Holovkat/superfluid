import Foundation

// MARK: - Live Model Control Payloads (`/v1/models`)

public struct LoadedModelInfo: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: String
    public let object: String?
    public let ownedBy: String?
    public let runtime: String?
    public let loaded: Bool?
    public let created: Int?

    enum CodingKeys: String, CodingKey {
        case id
        case object
        case ownedBy = "owned_by"
        case runtime
        case loaded
        case created
    }

    public init(
        id: String,
        object: String? = "model",
        ownedBy: String? = nil,
        runtime: String? = nil,
        loaded: Bool? = true,
        created: Int? = nil
    ) {
        self.id = id
        self.object = object
        self.ownedBy = ownedBy
        self.runtime = runtime
        self.loaded = loaded
        self.created = created
    }
}

private struct LoadedModelsListResponse: Decodable {
    let data: [LoadedModelInfo]
}

// MARK: - HTTP Client for Live Superfluid Endpoints

public struct SuperfluidHTTPClient: Sendable {
    private let session: URLSession

    public init(timeoutSeconds: TimeInterval = 2.5) {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = timeoutSeconds
        config.timeoutIntervalForResource = timeoutSeconds * 2
        config.waitsForConnectivity = false
        self.session = URLSession(configuration: config)
    }

    private static func makeBaseURL(host: String, port: Int) throws -> URL {
        let cleanHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanHost.isEmpty, let url = URL(string: "http://\(cleanHost):\(port)") else {
            throw URLError(.badURL)
        }
        return url
    }

    public func fetchLoadedModels(
        host: String,
        port: Int,
        apiKey: String? = nil
    ) async throws -> [LoadedModelInfo] {
        let baseURL = try Self.makeBaseURL(host: host, port: port)
        return try await fetchLoadedModels(baseURL: baseURL, apiKey: apiKey)
    }

    public func fetchLoadedModels(
        baseURL: URL,
        apiKey: String? = nil
    ) async throws -> [LoadedModelInfo] {
        var request = URLRequest(url: baseURL.resolvePath("v1/models"))
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        if let apiKey, !apiKey.isEmpty {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(LoadedModelsListResponse.self, from: data).data
    }

    public func loadModel(
        _ model: String,
        runtime: RuntimeChoice? = nil,
        host: String,
        port: Int,
        apiKey: String? = nil
    ) async throws {
        let baseURL = try Self.makeBaseURL(host: host, port: port)
        try await loadModel(model, runtime: runtime, baseURL: baseURL, apiKey: apiKey)
    }

    public func loadModel(
        _ model: String,
        runtime: RuntimeChoice? = nil,
        baseURL: URL,
        apiKey: String? = nil
    ) async throws {
        var request = URLRequest(url: baseURL.resolvePath("v1/models/load"))
        request.httpMethod = "POST"
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.timeoutInterval = 120
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let apiKey, !apiKey.isEmpty {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        var payload: [String: String] = ["model": model]
        if let runtime, runtime != .auto {
            payload["runtime"] = runtime.rawValue
        }
        request.httpBody = try JSONEncoder().encode(payload)
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            let snippet = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            throw NSError(
                domain: "SuperfluidHTTPClient",
                code: code,
                userInfo: [NSLocalizedDescriptionKey: snippet.isEmpty ? "Load model failed (HTTP \(code))." : snippet]
            )
        }
    }

    public func unloadModel(
        _ model: String,
        host: String,
        port: Int,
        apiKey: String? = nil
    ) async throws {
        let baseURL = try Self.makeBaseURL(host: host, port: port)
        try await unloadModel(model, baseURL: baseURL, apiKey: apiKey)
    }

    public func unloadModel(
        _ model: String,
        baseURL: URL,
        apiKey: String? = nil
    ) async throws {
        var request = URLRequest(url: baseURL.resolvePath("v1/models/unload"))
        request.httpMethod = "POST"
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let apiKey, !apiKey.isEmpty {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSONEncoder().encode(["model": model])
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            let snippet = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            throw NSError(
                domain: "SuperfluidHTTPClient",
                code: code,
                userInfo: [NSLocalizedDescriptionKey: snippet.isEmpty ? "Unload model failed (HTTP \(code))." : snippet]
            )
        }
    }

    public func fetchHealth(baseURL: URL) async throws -> HealthResponse {
        var request = URLRequest(url: baseURL.appendingPathComponent("health"))
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse,
              ((200..<300).contains(http.statusCode) || http.statusCode == 503) else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(HealthResponse.self, from: data)
    }

    public func fetchFleetNodes(baseURL: URL, apiKey: String? = nil) async throws -> [FleetNodeInfo] {
        var request = URLRequest(url: baseURL.resolvePath("v1/fleet/nodes"))
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        if let apiKey, !apiKey.isEmpty {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        // Standalone non-fleet servers answer 404 `not_a_fleet_head`.
        if http.statusCode == 404 {
            return []
        }
        guard (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(FleetNodesListResponse.self, from: data).data
    }

    public func removeFleetNode(name: String, baseURL: URL, apiKey: String? = nil) async throws {
        let encoded = name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? name
        var request = URLRequest(url: baseURL.resolvePath("v1/fleet/nodes/\(encoded)"))
        request.httpMethod = "DELETE"
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        if let apiKey, !apiKey.isEmpty {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        let (_, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
    }

    public func fetchProps(baseURL: URL) async throws -> PropsResponse {
        let data = try await fetchData(url: baseURL.appendingPathComponent("props"))
        return try JSONDecoder().decode(PropsResponse.self, from: data)
    }

    public func fetchSlots(baseURL: URL) async throws -> [SlotInfo] {
        let data = try await fetchData(url: baseURL.appendingPathComponent("slots"))
        return try JSONDecoder().decode([SlotInfo].self, from: data)
    }

    public func fetchMetrics(baseURL: URL) async throws -> PrometheusMetrics {
        let data = try await fetchData(url: baseURL.appendingPathComponent("metrics"))
        let text = String(data: data, encoding: .utf8) ?? ""
        return PrometheusParser.parse(text)
    }

    private func fetchData(url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return data
    }
}

// MARK: - Hugging Face Hub Public Search Client

public struct HuggingFaceHubClient: Sendable {
    private let session: URLSession
    private let endpointBase: String

    public init(timeoutSeconds: TimeInterval = 12, endpointBase: String = "https://huggingface.co") {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = timeoutSeconds
        config.timeoutIntervalForResource = timeoutSeconds * 2
        self.session = URLSession(configuration: config)
        self.endpointBase = endpointBase.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    public func searchModels(
        query: String,
        filter: HFRuntimeFilter,
        limit: Int = 30
    ) async throws -> [HFHubModel] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        switch filter {
        case .mlx:
            return try await fetchFilteredModels(query: trimmed, hfFilterTag: "mlx", limit: limit)
        case .gguf:
            return try await fetchFilteredModels(query: trimmed, hfFilterTag: "gguf", limit: limit)
        case .all:
            let perKind = max(15, limit / 2 + 5)
            async let mlxModels = fetchFilteredModels(query: trimmed, hfFilterTag: "mlx", limit: perKind)
            async let ggufModels = fetchFilteredModels(query: trimmed, hfFilterTag: "gguf", limit: perKind)
            let (m, g) = try await (mlxModels, ggufModels)
            var seen = Set<String>()
            var combined: [HFHubModel] = []
            for item in (m + g) where seen.insert(item.id).inserted {
                combined.append(item)
            }
            combined.sort { lhs, rhs in
                if lhs.downloads != rhs.downloads {
                    return lhs.downloads > rhs.downloads
                }
                return lhs.likes > rhs.likes
            }
            return Array(combined.prefix(limit))
        }
    }

    public func fetchRepoDetail(repoID: String) async throws -> HFRepoDetail {
        let cleanID = repoID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var components = URLComponents(string: "\(endpointBase)/api/models/\(cleanID)") else {
            throw URLError(.badURL)
        }
        components.queryItems = [URLQueryItem(name: "blobs", value: "true")]
        guard let url = components.url else {
            throw URLError(.badURL)
        }
        let data = try await performGET(url: url)
        return try HuggingFaceHubParser.parseRepoDetail(data, repoID: cleanID)
    }

    private func fetchFilteredModels(query: String, hfFilterTag: String, limit: Int) async throws -> [HFHubModel] {
        guard var components = URLComponents(string: "\(endpointBase)/api/models") else {
            throw URLError(.badURL)
        }
        var items: [URLQueryItem] = [
            URLQueryItem(name: "filter", value: hfFilterTag),
            URLQueryItem(name: "sort", value: "downloads"),
            URLQueryItem(name: "direction", value: "-1"),
            URLQueryItem(name: "limit", value: String(limit))
        ]
        if !query.isEmpty {
            items.insert(URLQueryItem(name: "search", value: query), at: 0)
        }
        components.queryItems = items
        guard let url = components.url else {
            throw URLError(.badURL)
        }
        let data = try await performGET(url: url)
        return try HuggingFaceHubParser.parseSearchModels(data)
    }

    private func performGET(url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.setValue("SuperfluidMenuBar/1.0", forHTTPHeaderField: "User-Agent")
        if let token = ProcessInfo.processInfo.environment["HF_TOKEN"],
           !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            request.setValue("Bearer \(token.trimmingCharacters(in: .whitespacesAndNewlines))", forHTTPHeaderField: "Authorization")
        }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw NSError(
                domain: "HuggingFaceHubClient",
                code: code,
                userInfo: [NSLocalizedDescriptionKey: "Hugging Face Hub returned HTTP \(code)."]
            )
        }
        return data
    }
}

// MARK: - Persistent App Settings

public enum SettingsStore {
    public static var settingsURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Superfluid Menu Bar/settings.json")
    }

    public static func load(from url: URL = settingsURL) -> AppSettings {
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) else {
            return AppSettings()
        }
        return decoded
    }

    public static func save(_ settings: AppSettings, to url: URL = settingsURL) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(settings)
        try data.write(to: url, options: .atomic)
    }
}

// MARK: - LaunchAgent Login Item

public enum LoginItemManager {
    public static let label = "com.tonyholovka.superfluid.menubar"

    public static var plistURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(label).plist")
    }

    public static var isEnabled: Bool {
        FileManager.default.fileExists(atPath: plistURL.path)
    }

    public static func setEnabled(_ enabled: Bool, executablePath: String? = Bundle.main.executablePath) throws {
        if enabled {
            let executable = executablePath ?? "/Applications/Superfluid Menu Bar.app/Contents/MacOS/SuperfluidMenuBar"
            let plist: [String: Any] = [
                "Label": label,
                "ProgramArguments": [executable],
                "EnvironmentVariables": [
                    "BASERT_MODELS_DIR": AppSettings.resolvedBaseRTModelsPath()
                ],
                "RunAtLoad": true,
                "KeepAlive": false,
                "ProcessType": "Interactive"
            ]
            try FileManager.default.createDirectory(
                at: plistURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            try data.write(to: plistURL, options: .atomic)
            _ = try? runLaunchctl(["bootout", "gui/\(getuid())", plistURL.path])
            try runLaunchctl(["bootstrap", "gui/\(getuid())", plistURL.path])
        } else {
            _ = try? runLaunchctl(["bootout", "gui/\(getuid())", plistURL.path])
            try? FileManager.default.removeItem(at: plistURL)
        }
    }

    private static func runLaunchctl(_ arguments: [String]) throws {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        task.arguments = arguments
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        try task.run()
        task.waitUntilExit()
        if task.terminationStatus != 0 {
            throw NSError(domain: "launchctl", code: Int(task.terminationStatus))
        }
    }
}

private extension URL {
    func resolvePath(_ relativePath: String) -> URL {
        var result = self
        for segment in relativePath.split(separator: "/") {
            result.appendPathComponent(String(segment))
        }
        return result
    }
}

// MARK: - Bonjour mDNS LAN Fleet Head Discovery (`_superfluid-fleet._tcp`)

@MainActor
public final class BonjourFleetBrowser: NSObject, @preconcurrency NetServiceBrowserDelegate, @preconcurrency NetServiceDelegate {
    private let browser = NetServiceBrowser()
    private var resolvingServices: [NetService] = []
    private var discoveredByKey: [String: DiscoveredFleetHead] = [:]
    public var onUpdate: (([DiscoveredFleetHead]) -> Void)?

    public override init() {
        super.init()
        browser.delegate = self
    }

    public func start() {
        browser.stop()
        resolvingServices.removeAll()
        discoveredByKey.removeAll()
        browser.searchForServices(ofType: "_superfluid-fleet._tcp.", inDomain: "local.")
    }

    public func stop() {
        browser.stop()
        for svc in resolvingServices {
            svc.stop()
        }
        resolvingServices.removeAll()
    }

    public func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        service.delegate = self
        resolvingServices.append(service)
        service.resolve(withTimeout: 5.0)
    }

    public func netServiceBrowser(_ browser: NetServiceBrowser, didRemove service: NetService, moreComing: Bool) {
        discoveredByKey.removeValue(forKey: service.name)
        resolvingServices.removeAll { $0.name == service.name }
        if !moreComing {
            publish()
        }
    }

    public func netServiceDidResolveAddress(_ sender: NetService) {
        guard let host = sender.hostName, sender.port > 0 else { return }
        let txtDict: [String: Data]
        if let rawTXT = sender.txtRecordData() {
            txtDict = NetService.dictionary(fromTXTRecord: rawTXT)
        } else {
            txtDict = [:]
        }
        func txt(_ key: String) -> String {
            guard let data = txtDict[key] else { return "" }
            return String(data: data, encoding: .utf8) ?? ""
        }

        var models: [String] = []
        var idx = 0
        while true {
            let key = (idx == 0) ? "models" : "models.\(idx)"
            let part = txt(key)
            if part.isEmpty { break }
            models.append(contentsOf: part.split(separator: ",").map(String.init).filter { !$0.isEmpty })
            idx += 1
        }
        if models.isEmpty {
            let single = txt("model")
            if !single.isEmpty { models.append(single) }
        }

        let httpPort = Int(txt("http"))
        let netID = txt("net").isEmpty ? nil : txt("net")

        discoveredByKey[sender.name] = DiscoveredFleetHead(
            instanceName: sender.name,
            hostName: host,
            linkFPort: sender.port,
            httpPort: httpPort,
            networkID: netID,
            models: models
        )
        publish()
    }

    private func publish() {
        let sorted = discoveredByKey.values.sorted { $0.instanceName.localizedStandardCompare($1.instanceName) == .orderedAscending }
        onUpdate?(sorted)
    }
}
