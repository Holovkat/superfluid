import Foundation

public final class LockedLineBuffer: @unchecked Sendable {
    private let lock = NSLock()
    private var buffer = Data()

    public init() {}

    public func appendAndExtractLines(_ chunk: Data) -> [String] {
        lock.lock()
        defer { lock.unlock() }
        buffer.append(chunk)
        var lines: [String] = []
        while let sep = buffer.firstRange(of: Data([0x0A])) ?? buffer.firstRange(of: Data([0x0D])) {
            let lineData = buffer.subdata(in: 0..<sep.lowerBound)
            buffer.removeSubrange(0..<sep.upperBound)
            if let text = String(data: lineData, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines),
               !text.isEmpty {
                lines.append(text)
            }
        }
        return lines
    }

    public func flushRemainder(_ extra: Data = Data()) -> [String] {
        lock.lock()
        defer { lock.unlock() }
        if !extra.isEmpty {
            buffer.append(extra)
        }
        var lines: [String] = []
        while let sep = buffer.firstRange(of: Data([0x0A])) ?? buffer.firstRange(of: Data([0x0D])) {
            let lineData = buffer.subdata(in: 0..<sep.lowerBound)
            buffer.removeSubrange(0..<sep.upperBound)
            if let text = String(data: lineData, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines),
               !text.isEmpty {
                lines.append(text)
            }
        }
        if !buffer.isEmpty {
            if let tail = String(data: buffer, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines),
               !tail.isEmpty {
                lines.append(tail)
            }
            buffer.removeAll()
        }
        return lines
    }
}

public enum SuperfluidCLIError: LocalizedError, Sendable {
    case binaryNotFound
    case commandFailed(Int32, String)

    public var errorDescription: String? {
        switch self {
        case .binaryNotFound:
            return "Could not find `superfluid` in ~/.local/bin, ~/.superfluid/versions/current/bin, /opt/homebrew/bin, or /usr/local/bin."
        case .commandFailed(let code, let output):
            let snippet = output.trimmingCharacters(in: .whitespacesAndNewlines)
            return snippet.isEmpty ? "superfluid exited with status \(code)." : snippet
        }
    }
}

public enum SuperfluidCLI {
    public static func candidateBinaryPaths(homeDirectory: String = FileManager.default.homeDirectoryForCurrentUser.path) -> [String] {
        [
            "\(homeDirectory)/.local/bin/superfluid",
            "\(homeDirectory)/.superfluid/versions/current/bin/superfluid",
            "/opt/homebrew/bin/superfluid",
            "/usr/local/bin/superfluid"
        ]
    }

    public static func resolveExecutable(homeDirectory: String = FileManager.default.homeDirectoryForCurrentUser.path) -> String? {
        candidateBinaryPaths(homeDirectory: homeDirectory).first {
            FileManager.default.isExecutableFile(atPath: $0)
        }
    }

    public static func environment(
        base: [String: String] = ProcessInfo.processInfo.environment,
        homeDirectory: String = FileManager.default.homeDirectoryForCurrentUser.path
    ) -> [String: String] {
        var env = base
        let injected = [
            "\(homeDirectory)/.local/bin",
            "\(homeDirectory)/.superfluid/versions/current/bin",
            "/opt/homebrew/bin",
            "/usr/local/bin",
            "/usr/bin",
            "/bin",
            "/usr/sbin",
            "/sbin"
        ]
        let existing = (env["PATH"] ?? "").split(separator: ":").map(String.init)
        var merged: [String] = []
        for entry in injected + existing where !entry.isEmpty && !merged.contains(entry) {
            merged.append(entry)
        }
        env["PATH"] = merged.joined(separator: ":")
        if env["HOME"] == nil {
            env["HOME"] = homeDirectory
        }
        if env["BASERT_MODELS_DIR"] == nil || env["BASERT_MODELS_DIR"]?.isEmpty == true {
            env["BASERT_MODELS_DIR"] = AppSettings.resolvedBaseRTModelsPath(environment: env, homeDirectory: homeDirectory)
        }
        return env
    }

    /// Infers which Superfluid runtime will handle a model specifier or local path.
    public static func inferRuntime(for specifier: String, fileName: String? = nil) -> String {
        let lower = specifier.lowercased()
        let fileLower = (fileName ?? "").lowercased()

        if lower.hasSuffix(".base") || fileLower.hasSuffix(".base") {
            return "basert"
        }
        if lower.hasSuffix(".gguf") || fileLower.hasSuffix(".gguf") || lower.contains("gguf") {
            return "llamacpp"
        }
        if lower.hasPrefix("mlx-community/") || lower.contains("mlx") {
            return "mlx"
        }
        if FileManager.default.fileExists(atPath: specifier) {
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: specifier, isDirectory: &isDir), isDir.boolValue {
                return "mlx"
            }
        }
        return "basert"
    }

    public static func runCapture(
        arguments: [String],
        executablePath: String? = nil,
        timeoutSeconds: TimeInterval = 30
    ) async throws -> (stdout: String, stderr: String, exitCode: Int32) {
        guard let binary = executablePath ?? resolveExecutable() else {
            throw SuperfluidCLIError.binaryNotFound
        }
        return try await Task.detached(priority: .utility) {
            try runCaptureSync(binary: binary, arguments: arguments, timeoutSeconds: timeoutSeconds)
        }.value
    }

    private static func runCaptureSync(
        binary: String,
        arguments: [String],
        timeoutSeconds: TimeInterval
    ) throws -> (stdout: String, stderr: String, exitCode: Int32) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: binary)
        process.arguments = arguments
        process.environment = SuperfluidCLI.environment()

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        try process.run()

        // Read stdout & stderr concurrently before waiting so large JSON outputs never block on pipe buffer.
        let outQueue = DispatchQueue(label: "superfluid.cli.stdout")
        let errQueue = DispatchQueue(label: "superfluid.cli.stderr")
        let group = DispatchGroup()

        nonisolated(unsafe) var outData = Data()
        nonisolated(unsafe) var errData = Data()

        group.enter()
        outQueue.async {
            outData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }
        group.enter()
        errQueue.async {
            errData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }

        let deadline = Date().addingTimeInterval(timeoutSeconds)
        while process.isRunning && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.05)
        }
        if process.isRunning {
            process.terminate()
        }
        process.waitUntilExit()
        group.wait()

        let stdout = String(data: outData, encoding: .utf8) ?? ""
        let stderr = String(data: errData, encoding: .utf8) ?? ""
        return (stdout, stderr, process.terminationStatus)
    }

    public static func runStreaming(
        arguments: [String],
        executablePath: String? = nil,
        onLine: @escaping @Sendable (String) -> Void
    ) async throws -> Int32 {
        guard let binary = executablePath ?? resolveExecutable() else {
            throw SuperfluidCLIError.binaryNotFound
        }
        return try await Task.detached(priority: .userInitiated) {
            try runStreamingSync(binary: binary, arguments: arguments, onLine: onLine)
        }.value
    }

    private static func runStreamingSync(
        binary: String,
        arguments: [String],
        onLine: @escaping @Sendable (String) -> Void
    ) throws -> Int32 {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: binary)
        process.arguments = arguments
        process.environment = SuperfluidCLI.environment()

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        let reader = pipe.fileHandleForReading
        let lineBuffer = LockedLineBuffer()

        reader.readabilityHandler = { handle in
            let chunk = handle.availableData
            guard !chunk.isEmpty else { return }
            for line in lineBuffer.appendAndExtractLines(chunk) {
                onLine(line)
            }
        }

        try process.run()
        process.waitUntilExit()
        reader.readabilityHandler = nil

        let remaining = reader.readDataToEndOfFile()
        for line in lineBuffer.flushRemainder(remaining) {
            onLine(line)
        }
        return process.terminationStatus
    }
}

// MARK: - CLI Argument Builder

public enum CLIArgumentBuilder {
    public static func buildServeArguments(for rawConfig: ServerConfig) -> [String] {
        let config = rawConfig.normalized()
        var args: [String] = ["serve"]

        if !config.model.isEmpty {
            args.append(config.model)
        }
        if !config.modelDir.isEmpty {
            args.append(contentsOf: ["--model-dir", config.modelDir])
        }

        let effectiveRuntime: String = {
            if config.runtime != .auto {
                return config.runtime.rawValue
            }
            if !config.model.isEmpty {
                return SuperfluidCLI.inferRuntime(for: config.model)
            }
            return "basert"
        }()
        let isBaseRT = (effectiveRuntime == "basert")

        args.append("--no-tui")
        args.append(contentsOf: ["--http", config.httpAddress])
        args.append(contentsOf: ["--max-batch", String(max(1, config.maxBatch))])

        if config.maxContext != "auto" && !config.maxContext.isEmpty {
            args.append(contentsOf: ["--max-context", config.maxContext])
        }

        // `--kv-bits` is accepted ONLY by the `basert` runtime; `llamacpp` and `mlx`
        // exit with status 2 if `--kv-bits` is passed.
        if isBaseRT && config.kvBits != .auto {
            args.append(contentsOf: ["--kv-bits", config.kvBits.rawValue])
        }

        if config.speculate != .auto {
            // `mtp-head` is only supported on `basert`; on `llamacpp`/`mlx` fall back to `prompt-lookup`.
            if !isBaseRT && config.speculate == .mtpHead {
                args.append(contentsOf: ["--speculate", SpeculateOption.promptLookup.rawValue])
            } else {
                args.append(contentsOf: ["--speculate", config.speculate.rawValue])
            }
        }

        if config.runtime != .auto {
            args.append(contentsOf: ["--runtime", config.runtime.rawValue])
        }

        // `--park-lossy` is `basert`-only; degrade gracefully to lossless `--park` on `llamacpp`/`mlx`.
        if config.parkLossy {
            args.append(isBaseRT ? "--park-lossy" : "--park")
        } else if config.park {
            args.append("--park")
        }

        if !config.osPressure {
            args.append("--no-os-pressure")
        }

        if config.pressureHigh != 85 {
            args.append(contentsOf: ["--pressure-high", String(min(max(config.pressureHigh, 10), 99))])
        }

        if !config.apiKeyFile.isEmpty {
            args.append(contentsOf: ["--api-key-file", config.apiKeyFile])
        }

        if !config.extraFlags.isEmpty {
            args.append(contentsOf: ProcessAdoptionParser.tokenizeShellCommand(config.extraFlags))
        }

        return args
    }

    public static func shellPreview(executable: String = "superfluid", config: ServerConfig) -> String {
        let args = buildServeArguments(for: config)
        let escaped = ([executable] + args).map(shellQuote)
        return escaped.joined(separator: " ")
    }

    private static func shellQuote(_ token: String) -> String {
        let safe = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_./:@="))
        if !token.isEmpty, token.unicodeScalars.allSatisfy({ safe.contains($0) }) {
            return token
        }
        return "'" + token.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}
