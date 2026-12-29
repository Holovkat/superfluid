import Foundation

// MARK: - Prometheus Metrics Parser

public enum PrometheusParser {
    public static func parse(_ text: String) -> PrometheusMetrics {
        var metrics = PrometheusMetrics()
        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            let parts = line.split(whereSeparator: { $0 == " " || $0 == "\t" })
            guard parts.count >= 2, let value = Double(parts[1]) else { continue }
            let rawName = String(parts[0])
            let metricName: String
            if let brace = rawName.firstIndex(of: "{") {
                metricName = String(rawName[..<brace])
            } else {
                metricName = rawName
            }
            switch metricName {
            case "superfluid_prefill_tokens_total":
                metrics.prefillTokensTotal += value
            case "superfluid_decode_tokens_total":
                metrics.decodeTokensTotal += value
            case "superfluid_warm_prefix_tokens_total":
                metrics.warmPrefixTokensTotal += value
            case "superfluid_cold_admissions_total":
                metrics.coldAdmissionsTotal += value
            case "superfluid_os_pressure_events_total":
                metrics.osPressureEventsTotal += value
            case "superfluid_pressure_evictions_total":
                metrics.pressureEvictionsTotal += value
            case "superfluid_pressure_bytes_evicted_total":
                metrics.pressureBytesEvictedTotal += value
            case "superfluid_ticks_total":
                metrics.ticksTotal += value
            case "superfluid_spec_proposed_total":
                metrics.specProposedTotal += value
            case "superfluid_spec_accepted_total":
                metrics.specAcceptedTotal += value
            case "superfluid_worker_respawns_total":
                metrics.workerRespawnsTotal += value
            default:
                break
            }
        }
        return metrics
    }
}

// MARK: - Models Catalog Parser

public enum ModelsCatalogParser {
    public static func parse(_ data: Data) throws -> ModelsCatalogResponse {
        try JSONDecoder().decode(ModelsCatalogResponse.self, from: data)
    }
}

// MARK: - Runtimes Table Parser

public enum RuntimesTableParser {
    private static let knownHeaders = [
        "RUNTIME",
        "STATE",
        "INSTALL",
        "VERSION",
        "INSTALLABLE",
        "READS",
        "DEVICE (MEMORY BUDGET)",
        "WORKER"
    ]

    public static func parse(_ text: String) -> [RuntimeInfo] {
        let lines = text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init)
        guard let headerIndex = lines.firstIndex(where: {
            $0.contains("RUNTIME") && $0.contains("STATE") && $0.contains("READS")
        }) else {
            return []
        }

        let headerLine = lines[headerIndex]
        let columnOffsets = computeColumnOffsets(headerLine: headerLine)
        guard columnOffsets.count >= 6 else { return [] }

        var results: [RuntimeInfo] = []
        for line in lines.dropFirst(headerIndex + 1) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { break }
            // Stop once explanatory footnote lines begin (e.g., "llamacpp: the llamacpp runtime is not installed...")
            if trimmed.hasPrefix("`") || trimmed.hasPrefix("superfluid ") || trimmed.hasPrefix("installed runtimes:") {
                break
            }
            if let colonRange = trimmed.range(of: ": "),
               !trimmed[..<colonRange.lowerBound].contains(" ") {
                break
            }

            let fields = sliceColumns(line: line, offsets: columnOffsets)
            guard !fields[0].isEmpty else { continue }
            results.append(
                RuntimeInfo(
                    id: fields[0],
                    state: fields.count > 1 ? fields[1] : "",
                    installName: fields.count > 2 ? fields[2] : "",
                    version: fields.count > 3 ? fields[3] : "",
                    installable: fields.count > 4 ? fields[4] : "",
                    reads: fields.count > 5 ? fields[5] : "",
                    deviceMemoryBudget: fields.count > 6 ? fields[6] : "",
                    worker: fields.count > 7 ? fields[7] : ""
                )
            )
        }
        return results
    }

    private static func computeColumnOffsets(headerLine: String) -> [Int] {
        var offsets: [Int] = []
        var searchStart = headerLine.startIndex
        for header in knownHeaders {
            if let range = headerLine.range(of: header, range: searchStart..<headerLine.endIndex) {
                let offset = headerLine.distance(from: headerLine.startIndex, to: range.lowerBound)
                offsets.append(offset)
                searchStart = range.upperBound
            }
        }
        return offsets
    }

    private static func sliceColumns(line: String, offsets: [Int]) -> [String] {
        let chars = Array(line)
        var values: [String] = []
        for idx in offsets.indices {
            let start = offsets[idx]
            let end = (idx + 1 < offsets.count) ? offsets[idx + 1] : chars.count
            if start >= chars.count {
                values.append("")
            } else {
                let clampedEnd = min(end, chars.count)
                let raw = String(chars[start..<clampedEnd]).trimmingCharacters(in: .whitespaces)
                values.append(raw)
            }
        }
        return values
    }
}

// MARK: - Process Adoption & CLI Flag Parser

public enum ProcessAdoptionParser {
    public struct PSRow: Equatable, Sendable {
        public let pid: Int32
        public let ppid: Int32
        public let rssKB: Int64
        public let command: String
    }

    public static func parsePSRows(_ text: String) -> [PSRow] {
        var rows: [PSRow] = []
        for rawLine in text.split(whereSeparator: \.isNewline) {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }
            var scannerIndex = trimmed.startIndex
            func nextToken() -> String? {
                while scannerIndex < trimmed.endIndex, trimmed[scannerIndex].isWhitespace {
                    scannerIndex = trimmed.index(after: scannerIndex)
                }
                guard scannerIndex < trimmed.endIndex else { return nil }
                let start = scannerIndex
                while scannerIndex < trimmed.endIndex, !trimmed[scannerIndex].isWhitespace {
                    scannerIndex = trimmed.index(after: scannerIndex)
                }
                return String(trimmed[start..<scannerIndex])
            }
            guard let pidStr = nextToken(), let pid = Int32(pidStr),
                  let ppidStr = nextToken(), let ppid = Int32(ppidStr),
                  let rssStr = nextToken(), let rss = Int64(rssStr) else {
                continue
            }
            while scannerIndex < trimmed.endIndex, trimmed[scannerIndex].isWhitespace {
                scannerIndex = trimmed.index(after: scannerIndex)
            }
            let command = String(trimmed[scannerIndex...])
            guard !command.isEmpty else { continue }
            rows.append(PSRow(pid: pid, ppid: ppid, rssKB: rss, command: command))
        }
        return rows
    }

    public static func parsePSOutput(
        _ text: String,
        targetHost: String = "127.0.0.1",
        targetPort: Int = 8453
    ) -> AdoptedProcessInfo? {
        let rows = parsePSRows(text)
        var candidates: [(row: PSRow, config: ServerConfig)] = []

        for row in rows {
            let tokens = tokenizeShellCommand(row.command)
            guard let serveIndex = findServeSubcommandIndex(tokens: tokens) else { continue }
            let args = Array(tokens.dropFirst(serveIndex + 1))
            let config = parseServeArguments(args)
            candidates.append((row, config))
        }

        guard !candidates.isEmpty else { return nil }

        // Prefer exact port + host match, then port match, then first running `superfluid serve`.
        let chosen = candidates.first(where: {
            $0.config.port == targetPort && hostsMatch($0.config.host, targetHost)
        }) ?? candidates.first(where: {
            $0.config.port == targetPort
        }) ?? candidates[0]

        let daemonPID = chosen.row.pid
        let workers = rows.filter { row in
            row.ppid == daemonPID && (row.command.contains("superfluid-workerd") || row.command.contains("superfluid"))
        }
        let workerRSS = workers.reduce(Int64(0)) { $0 + $1.rssKB }
        let totalRSS = chosen.row.rssKB + workerRSS

        return AdoptedProcessInfo(
            pid: daemonPID,
            workerPIDs: workers.map(\.pid),
            totalRSSKilobytes: totalRSS,
            workerRSSKilobytes: workerRSS,
            commandLine: chosen.row.command,
            parsedConfig: chosen.config
        )
    }

    public static func parseServeArguments(_ args: [String]) -> ServerConfig {
        var config = ServerConfig(
            model: "",
            modelDir: "",
            host: "127.0.0.1",
            port: 8453,
            maxBatch: 8,
            maxContext: "auto",
            speculate: .auto,
            kvBits: .auto,
            runtime: .auto,
            park: false,
            parkLossy: false,
            osPressure: true,
            pressureHigh: 85,
            apiKeyFile: "",
            extraFlags: ""
        )

        var extraTokens: [String] = []
        var i = 0
        while i < args.count {
            let token = args[i]

            func consumeValue() -> String? {
                if let eq = token.firstIndex(of: "=") {
                    return String(token[token.index(after: eq)...])
                }
                guard i + 1 < args.count else { return nil }
                i += 1
                return args[i]
            }

            let flagName: String
            if let eq = token.firstIndex(of: "=") {
                flagName = String(token[..<eq])
            } else {
                flagName = token
            }

            switch flagName {
            case "--no-tui", "--tui":
                break
            case "--model":
                if let val = consumeValue(), config.model.isEmpty {
                    config.model = val
                }
            case "--model-dir":
                if let val = consumeValue() { config.modelDir = val }
            case "--http":
                if let val = consumeValue() {
                    let (parsedHost, parsedPort) = parseHostPort(val, fallbackHost: config.host, fallbackPort: config.port)
                    config.host = parsedHost
                    config.port = parsedPort
                }
            case "--host":
                if let val = consumeValue() { config.host = val }
            case "--port":
                if let val = consumeValue(), let port = Int(val) { config.port = port }
            case "--max-batch":
                if let val = consumeValue(), let batch = Int(val) { config.maxBatch = batch }
            case "--max-context":
                if let val = consumeValue() { config.maxContext = val }
            case "--kv-bits":
                if let val = consumeValue(), let opt = KVBitsOption(rawValue: val) {
                    config.kvBits = opt
                }
            case "--speculate":
                if let val = consumeValue(), let opt = SpeculateOption(rawValue: val) {
                    config.speculate = opt
                } else if let val = consumeValue() {
                    extraTokens.append("--speculate")
                    extraTokens.append(val)
                }
            case "--runtime":
                if let val = consumeValue() {
                    let base = val.split(separator: "@").first.map(String.init) ?? val
                    if let opt = RuntimeChoice(rawValue: base) {
                        config.runtime = opt
                    } else {
                        extraTokens.append("--runtime")
                        extraTokens.append(val)
                    }
                }
            case "--park":
                config.park = true
            case "--no-park":
                config.park = false
                config.parkLossy = false
            case "--park-lossy":
                config.park = true
                config.parkLossy = true
            case "--os-pressure":
                config.osPressure = true
            case "--no-os-pressure":
                config.osPressure = false
            case "--pressure-high":
                if let val = consumeValue(), let pct = Int(val) { config.pressureHigh = pct }
            case "--api-key-file":
                if let val = consumeValue() { config.apiKeyFile = val }
            default:
                if !token.hasPrefix("-"), config.model.isEmpty {
                    config.model = token
                } else {
                    extraTokens.append(token)
                }
            }
            i += 1
        }

        if !extraTokens.isEmpty {
            config.extraFlags = extraTokens.joined(separator: " ")
        }
        return config.normalized()
    }

    public static func tokenizeShellCommand(_ input: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var quote: Character? = nil
        var escaped = false

        for ch in input {
            if escaped {
                current.append(ch)
                escaped = false
                continue
            }
            if ch == "\\" && quote != "'" {
                escaped = true
                continue
            }
            if let q = quote {
                if ch == q {
                    quote = nil
                } else {
                    current.append(ch)
                }
            } else if ch == "\"" || ch == "'" {
                quote = ch
            } else if ch.isWhitespace {
                if !current.isEmpty {
                    tokens.append(current)
                    current = ""
                }
            } else {
                current.append(ch)
            }
        }
        if !current.isEmpty {
            tokens.append(current)
        }
        return tokens
    }

    private static func findServeSubcommandIndex(tokens: [String]) -> Int? {
        guard !tokens.isEmpty else { return nil }
        let exeName = URL(fileURLWithPath: tokens[0]).lastPathComponent
        guard exeName == "superfluid" else { return nil }
        return tokens.dropFirst().firstIndex(of: "serve")
    }

    private static func parseHostPort(_ raw: String, fallbackHost: String, fallbackPort: Int) -> (String, Int) {
        if let lastColon = raw.lastIndex(of: ":") {
            let hostPart = String(raw[..<lastColon])
            let portPart = String(raw[raw.index(after: lastColon)...])
            if let port = Int(portPart) {
                return (hostPart.isEmpty ? fallbackHost : hostPart, port)
            }
        }
        if let portOnly = Int(raw) {
            return (fallbackHost, portOnly)
        }
        return (raw.isEmpty ? fallbackHost : raw, fallbackPort)
    }

    private static func hostsMatch(_ a: String, _ b: String) -> Bool {
        let normA = (a == "localhost" || a == "0.0.0.0") ? "127.0.0.1" : a
        let normB = (b == "localhost" || b == "0.0.0.0") ? "127.0.0.1" : b
        return normA == normB
    }
}

// MARK: - Live Pull Progress Parser

public enum PullProgressParser {
    public static func parse(line: String) -> PullProgress? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let lower = trimmed.lowercased()
        let looksLikePull = lower.contains("%")
            || lower.contains("pulling")
            || lower.contains("downloading")
            || lower.contains("mb/s")
            || lower.contains("gb/s")
            || lower.contains("kb/s")
        guard looksLikePull else { return nil }

        let percent = firstMatch(in: trimmed, pattern: #"(\d{1,3}(?:\.\d+)?)\s*%"#).flatMap(Double.init)
        let speed = firstFullMatch(in: trimmed, pattern: #"\d+(?:\.\d+)?\s*(?:[KMG]i?B/s|MB/s|GB/s|KB/s)"#)
        let downloaded = firstFullMatch(in: trimmed, pattern: #"\d+(?:\.\d+)?\s*(?:[KMG]i?B|GB|MB)\s*/\s*\d+(?:\.\d+)?\s*(?:[KMG]i?B|GB|MB)"#)
        let eta = firstFullMatch(in: trimmed, pattern: #"(?:\d+[hms]\s*)+left|eta\s+\S+"#)

        guard percent != nil || speed != nil || downloaded != nil || lower.contains("pulling") || lower.contains("downloading") else {
            return nil
        }

        return PullProgress(
            percent: percent.map { min(max($0, 0), 100) },
            downloadedText: downloaded,
            speedText: speed,
            etaText: eta,
            rawLine: trimmed
        )
    }

    private static func firstMatch(in text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: range), match.numberOfRanges > 1,
              let captureRange = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[captureRange])
    }

    private static func firstFullMatch(in text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              let fullRange = Range(match.range(at: 0), in: text) else {
            return nil
        }
        return String(text[fullRange])
    }
}
