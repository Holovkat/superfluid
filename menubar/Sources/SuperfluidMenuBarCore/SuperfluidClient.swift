import Foundation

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

    public func fetchHealth(baseURL: URL) async throws -> HealthResponse {
        let data = try await fetchData(url: baseURL.appendingPathComponent("health"))
        return try JSONDecoder().decode(HealthResponse.self, from: data)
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
