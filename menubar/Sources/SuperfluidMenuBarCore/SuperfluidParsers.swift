import Foundation

// MARK: - Prometheus Metrics Parser

public enum PrometheusParser {
    public static func parse(_ text: String) -> PrometheusMetrics {
        var metrics = PrometheusMetrics()
        var nodeMap: [String: FleetNodeMetricSnapshot] = [:]
        var nodeOrder: [String] = []

        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            guard let lastSpace = line.lastIndex(where: { $0 == " " || $0 == "\t" }) else { continue }
            let rawName = String(line[..<lastSpace]).trimmingCharacters(in: .whitespaces)
            let rawVal = String(line[line.index(after: lastSpace)...]).trimmingCharacters(in: .whitespaces)
            guard let value = Double(rawVal) else { continue }

            let metricName: String
            let labelBlock: String?
            if let brace = rawName.firstIndex(of: "{") {
                metricName = String(rawName[..<brace])
                labelBlock = String(rawName[brace...])
            } else {
                metricName = rawName
                labelBlock = nil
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
            case "superfluid_fleet_head_info":
                metrics.isFleetHead = true
                if let labelBlock {
                    let host = extractLabel(from: labelBlock, key: "host")
                    if !host.isEmpty { metrics.fleetHeadHost = host }
                    let modelsRaw = extractLabel(from: labelBlock, key: "models")
                    let primary = extractLabel(from: labelBlock, key: "model")
                    if !modelsRaw.isEmpty {
                        metrics.fleetHeadModels = modelsRaw.split(separator: ",").map { String($0) }.filter { !$0.isEmpty }
                    } else if !primary.isEmpty {
                        metrics.fleetHeadModels = [primary]
                    }
                }
            default:
                if metricName.hasPrefix("superfluid_fleet_node_"), let labelBlock {
                    let nodeName = extractLabel(from: labelBlock, key: "node")
                    let addr = extractLabel(from: labelBlock, key: "addr")
                    let modelsRaw = extractLabel(from: labelBlock, key: "model")
                    let models = modelsRaw.split(separator: ",").map { String($0) }.filter { !$0.isEmpty }
                    let key = "\(nodeName)@\(addr)"
                    if nodeMap[key] == nil {
                        nodeOrder.append(key)
                        nodeMap[key] = FleetNodeMetricSnapshot(name: nodeName, addr: addr, models: models)
                    } else if !models.isEmpty && (nodeMap[key]?.models.isEmpty ?? true) {
                        nodeMap[key]?.models = models
                    }
                    switch metricName {
                    case "superfluid_fleet_node_up":
                        nodeMap[key]?.up = (Int(value) == 1)
                    case "superfluid_fleet_node_lanes":
                        nodeMap[key]?.lanes = Int(value)
                    case "superfluid_fleet_node_lanes_active":
                        nodeMap[key]?.lanesActive = Int(value)
                    case "superfluid_fleet_node_queue_depth":
                        nodeMap[key]?.queueDepth = Int(value)
                    case "superfluid_fleet_node_pool_blocks_used":
                        nodeMap[key]?.kvBlocksUsed = UInt64(max(0, value))
                    case "superfluid_fleet_node_pool_blocks_total":
                        nodeMap[key]?.kvBlocksTotal = UInt64(max(0, value))
                    case "superfluid_fleet_node_decode_tokens_total":
                        nodeMap[key]?.decodeTokensTotal = UInt64(max(0, value))
                    default:
                        break
                    }
                }
            }
        }

        metrics.fleetNodeMetrics = nodeOrder.compactMap { nodeMap[$0] }
        return metrics
    }

    private static func extractLabel(from labels: String, key: String) -> String {
        let needle = "\(key)=\""
        guard let range = labels.range(of: needle) else { return "" }
        let rest = labels[range.upperBound...]
        guard let endQuote = rest.firstIndex(of: "\"") else { return "" }
        return String(rest[..<endQuote])
    }
}

// MARK: - Models Catalog Parser

public enum ModelsCatalogParser {
    public static func parse(_ data: Data) throws -> ModelsCatalogResponse {
        let decoded = try JSONDecoder().decode(ModelsCatalogResponse.self, from: data)
        // Filter out orphan `.lock` entries from aborted pulls where `exists` is false/null and `path` is empty,
        // while preserving every valid downloaded model and the full catalog.
        let validDownloads = decoded.downloaded.filter(\.isUsableDownload)
        return ModelsCatalogResponse(
            schema: decoded.schema,
            downloaded: validDownloads,
            catalog: decoded.catalog,
            catalogUpdated: decoded.catalogUpdated,
            catalogFetched: decoded.catalogFetched
        )
    }
}

// MARK: - Hugging Face Hub Parser

public enum HuggingFaceHubParser {
    private struct SiblingEntry: Decodable {
        let rfilename: String
        let size: Int64?
        let lfs: LFSEntry?
    }

    private struct LFSEntry: Decodable {
        let size: Int64?
    }

    private struct RepoDetailPayload: Decodable {
        let id: String?
        let siblings: [SiblingEntry]?
    }

    public static func parseSearchModels(_ data: Data) throws -> [HFHubModel] {
        let decoded = try JSONDecoder().decode([HFHubModel].self, from: data)
        return decoded.filter { !$0.isPrivate && $0.isSuperfluidCompatible }
    }

    public static func parseRepoDetail(_ data: Data, repoID: String) throws -> HFRepoDetail {
        let payload = try JSONDecoder().decode(RepoDetailPayload.self, from: data)
        let siblings = payload.siblings ?? []

        var totalWeightBytes: Int64 = 0
        struct GGUFAccumulator {
            var quantTag: String
            var primaryFile: String
            var totalBytes: Int64
            var shardCount: Int
        }
        var groupedGGUF: [String: GGUFAccumulator] = [:]

        for sib in siblings {
            let path = sib.rfilename
            let lower = path.lowercased()
            let fileBytes = sib.size ?? sib.lfs?.size ?? 0

            if lower.hasSuffix(".safetensors") || lower.hasSuffix(".base") {
                totalWeightBytes += fileBytes
            }

            guard lower.hasSuffix(".gguf") else { continue }
            // Skip vision multimodal projector helper files (`mmproj`); llama.cpp pulls them automatically alongside the model.
            if lower.contains("mmproj") || lower.contains("imatrix") { continue }

            totalWeightBytes += fileBytes
            let quant = extractGGUFQuantTag(from: path)
            let isFirstShard = !isSecondaryGGUFShard(path)

            if var existing = groupedGGUF[quant] {
                existing.totalBytes += fileBytes
                existing.shardCount += 1
                if isFirstShard {
                    existing.primaryFile = path
                }
                groupedGGUF[quant] = existing
            } else {
                groupedGGUF[quant] = GGUFAccumulator(
                    quantTag: quant,
                    primaryFile: path,
                    totalBytes: fileBytes,
                    shardCount: 1
                )
            }
        }

        let variants = groupedGGUF.values
            .map {
                HFGGUFVariant(
                    quantTag: $0.quantTag,
                    primaryFile: $0.primaryFile,
                    totalBytes: $0.totalBytes,
                    shardCount: $0.shardCount
                )
            }
            .sorted { lhs, rhs in
                if lhs.totalBytes > 0 && rhs.totalBytes > 0 && lhs.totalBytes != rhs.totalBytes {
                    return lhs.totalBytes < rhs.totalBytes
                }
                return lhs.quantTag.localizedStandardCompare(rhs.quantTag) == .orderedAscending
            }

        let recommended = chooseRecommendedQuant(from: variants)
        return HFRepoDetail(
            repoID: payload.id ?? repoID,
            totalWeightBytes: totalWeightBytes,
            ggufVariants: variants,
            recommendedQuantTag: recommended
        )
    }

    public static func isSecondaryGGUFShard(_ path: String) -> Bool {
        let lower = (path as NSString).lastPathComponent.lowercased()
        guard let range = lower.range(of: #"-[0-9]{5}-of-[0-9]{5}\.gguf$"#, options: .regularExpression) else {
            return false
        }
        return !lower[range].hasPrefix("-00001-of-")
    }

    /// Extracts a clean Hugging Face / `llama.cpp` GGUF manifest quant tag (e.g. `UD-Q4_K_XL`, `Q4_K_M`, `IQ4_XS`, `Q8_0`, `BF16`).
    public static func extractGGUFQuantTag(from rfilename: String) -> String {
        let components = rfilename.split(separator: "/").map(String.init)
        var stem = (rfilename as NSString).lastPathComponent
        if stem.lowercased().hasSuffix(".gguf") {
            stem = String(stem.dropLast(5))
        }
        if let shardRange = stem.range(of: #"-[0-9]{5}-of-[0-9]{5}$"#, options: .regularExpression) {
            stem = String(stem[..<shardRange.lowerBound])
        }

        let pattern = #"(?i)(?:^|[-._])((?:UD-)?(?:IQ[1-4]_[A-Z0-9_]+|TQ[1-2]_[0-9]|Q[2-8]_[A-Z0-9_]+|MXFP4(?:_MOE)?|NVFP4|BF16|FP16|F16|F32))$"#
        if let regex = try? NSRegularExpression(pattern: pattern),
           let match = regex.firstMatch(in: stem, range: NSRange(stem.startIndex..., in: stem)),
           match.numberOfRanges >= 2,
           let captureRange = Range(match.range(at: 1), in: stem) {
            return String(stem[captureRange]).uppercased()
        }

        // If files live in a quant subfolder (e.g. `UD-Q4_K_XL/Model-00001-of-00003.gguf`), prefer the subfolder name.
        if components.count >= 2 {
            return components[0]
        }

        if let lastDash = stem.lastIndex(of: "-") {
            let tail = String(stem[stem.index(after: lastDash)...])
            if !tail.isEmpty { return tail }
        }
        return stem
    }

    private static func chooseRecommendedQuant(from variants: [HFGGUFVariant]) -> String? {
        guard !variants.isEmpty else { return nil }
        let preferredOrder = [
            "UD-Q4_K_XL",
            "Q4_K_M",
            "UD-Q4_K_M",
            "Q4_K_L",
            "IQ4_XS",
            "IQ4_NL",
            "Q5_K_M",
            "MXFP4",
            "MXFP4_MOE",
            "Q8_0",
            "BF16",
            "F16"
        ]
        for pref in preferredOrder {
            if let hit = variants.first(where: { $0.quantTag.caseInsensitiveCompare(pref) == .orderedSame }) {
                return hit.quantTag
            }
        }
        return variants.first?.quantTag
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
            if let serveIndex = findServeSubcommandIndex(tokens: tokens) {
                let args = Array(tokens.dropFirst(serveIndex + 1))
                let config = parseServeArguments(args)
                candidates.append((row, config))
            } else if let joinIndex = findNodeJoinSubcommandIndex(tokens: tokens) {
                let args = Array(tokens.dropFirst(joinIndex + 1))
                let config = parseNodeJoinArguments(args)
                candidates.append((row, config))
            } else if isNodedProcess(tokens: tokens) {
                let args = Array(tokens.dropFirst())
                let config = parseNodeJoinArguments(args)
                candidates.append((row, config))
            }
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
            case "--fleet-listen":
                config.role = .fleetHead
                if let val = consumeValue() { config.fleetListenAddress = val }
            case "--fleet":
                config.role = .fleetHead
                if let val = consumeValue() { config.fleetDialPeers = val }
            case "--fleet-policy":
                if let val = consumeValue(), let pol = FleetPlacementPolicy(rawValue: val) {
                    config.fleetPolicy = pol
                }
            case "--fleet-pool-high":
                if let val = consumeValue(), let pct = Int(val) {
                    config.fleetPoolHigh = pct
                }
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

    public static func parseNodeJoinArguments(_ args: [String]) -> ServerConfig {
        var config = ServerConfig(
            role: .nodeJoin,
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
            extraFlags: "",
            joinHeadAddress: "",
            nodeIdentity: "",
            followHeadModel: true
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
            case "--model":
                if let val = consumeValue() {
                    if config.model.isEmpty { config.model = val }
                    config.followHeadModel = false
                }
            case "--identity":
                if let val = consumeValue() { config.nodeIdentity = val }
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
            case "--runtime", "--engine":
                if let val = consumeValue() {
                    let base = val.split(separator: "@").first.map(String.init) ?? val
                    if let opt = RuntimeChoice(rawValue: base) {
                        config.runtime = opt
                    }
                }
            case "--park":
                config.park = true
            case "--park-lossy":
                config.park = true
                config.parkLossy = true
            case "--token", "--auth-file", "--listen", "--model-name":
                _ = consumeValue()
            default:
                if !token.hasPrefix("-"), config.joinHeadAddress.isEmpty {
                    config.joinHeadAddress = token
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

    private static func findNodeJoinSubcommandIndex(tokens: [String]) -> Int? {
        guard tokens.count >= 3 else { return nil }
        let exeName = URL(fileURLWithPath: tokens[0]).lastPathComponent
        guard exeName == "superfluid" else { return nil }
        for idx in 1..<(tokens.count - 1) where tokens[idx] == "node" && tokens[idx + 1] == "join" {
            return idx + 1
        }
        return nil
    }

    private static func isNodedProcess(tokens: [String]) -> Bool {
        guard !tokens.isEmpty else { return false }
        return URL(fileURLWithPath: tokens[0]).lastPathComponent == "superfluid-noded"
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
