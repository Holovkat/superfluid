import Foundation
import SuperfluidMenuBarCore
import XCTest

final class SuperfluidMenuBarTests: XCTestCase {
    // MARK: - Prometheus Metrics Parser

    func testPrometheusMetricsParsing() {
        let raw = """
        # HELP superfluid_ticks_total Scheduler ticks executed.
        # TYPE superfluid_ticks_total counter
        superfluid_ticks_total 404
        superfluid_prefill_tokens_total 36909
        superfluid_decode_tokens_total 31585
        superfluid_warm_prefix_tokens_total 21720
        superfluid_cold_admissions_total 11
        superfluid_os_pressure_events_total 19
        superfluid_pressure_evictions_total 2
        superfluid_pressure_bytes_evicted_total 1048576
        superfluid_parks_total{encoding="lossless"} 3
        superfluid_spec_proposed_total 120
        superfluid_spec_accepted_total 90
        """

        let parsed = PrometheusParser.parse(raw)
        XCTAssertEqual(parsed.ticksTotal, 404)
        XCTAssertEqual(parsed.prefillTokensTotal, 36909)
        XCTAssertEqual(parsed.decodeTokensTotal, 31585)
        XCTAssertEqual(parsed.warmPrefixTokensTotal, 21720)
        XCTAssertEqual(parsed.coldAdmissionsTotal, 11)
        XCTAssertEqual(parsed.osPressureEventsTotal, 19)
        XCTAssertEqual(parsed.pressureEvictionsTotal, 2)
        XCTAssertEqual(parsed.pressureBytesEvictedTotal, 1_048_576)
        XCTAssertEqual(parsed.specProposedTotal, 120)
        XCTAssertEqual(parsed.specAcceptedTotal, 90)
        // Warm hit ratio = 21720 / (21720 + 36909) ~= 37.0465%
        XCTAssertEqual(parsed.warmPrefixHitPercent, 37.0465, accuracy: 0.01)
    }

    // MARK: - Models JSON Parser

    func testModelsCatalogJSONParsing() throws {
        let json = """
        {
          "schema": 1,
          "downloaded": [
            {
              "id": "basecompute/Qwen4-35B-A3B:default-q4",
              "served_name": "basecompute/Qwen4-35B-A3B",
              "runtime": "basert",
              "path": "/Users/test/Library/Caches/baseRT/models/basecompute/Qwen4-35B-A3B/default-q4/model.base",
              "size": 34920851456,
              "pulled_at": 1798497860,
              "exists": true
            }
          ],
          "catalog_updated": "2026-12-10",
          "catalog": [
            {
              "id": "basecompute/Inkling-2-Mini",
              "hf_repo": "basecompute/Inkling-2-Mini",
              "file": "Inkling-2-Mini.base",
              "arch": "inkling2_loop",
              "quant": "default-bf16",
              "size": 19540492288,
              "backend": "metal",
              "downloaded": false
            },
            {
              "id": "basecompute/Inkling-2-Mini-DFlash2",
              "hf_repo": "basecompute/Inkling-2-Mini-DFlash2",
              "file": "Inkling-2-Mini-DFlash2-F16.base",
              "arch": "dflash",
              "quant": "default-f16",
              "size": 1911362048,
              "speculator": "dflash",
              "speculator_for": "basecompute/Inkling-2-Mini",
              "downloaded": false
            },
            {
              "id": "basecompute/Llama-3.2-1B-Instruct",
              "hf_repo": "basecompute/Llama-3.2-1B-Instruct",
              "file": "Llama-3.2-1B-Instruct-cuda-q4mix.base",
              "arch": "llama",
              "quant": "cuda-q4mix",
              "size": 1079447552,
              "backend": "cuda",
              "downloaded": false
            }
          ]
        }
        """

        let response = try ModelsCatalogParser.parse(Data(json.utf8))
        XCTAssertEqual(response.schema, 1)
        XCTAssertEqual(response.catalogUpdated, "2026-12-10")
        XCTAssertEqual(response.downloaded.count, 1)
        XCTAssertEqual(response.downloaded[0].id, "basecompute/Qwen4-35B-A3B:default-q4")
        XCTAssertEqual(response.downloaded[0].runtime, "basert")

        XCTAssertEqual(response.catalog.count, 3)
        XCTAssertFalse(response.catalog[0].isSpeculator)
        XCTAssertFalse(response.catalog[0].isCUDAOnly)
        XCTAssertEqual(response.catalog[0].serveSpecifier, "basecompute/Inkling-2-Mini:default-bf16")

        XCTAssertTrue(response.catalog[1].isSpeculator)
        XCTAssertTrue(response.catalog[2].isCUDAOnly)
    }

    // MARK: - Runtimes Table Parser

    func testRuntimesTableParsing() {
        let output = """
        RUNTIME             STATE          INSTALL      VERSION  INSTALLABLE        READS  DEVICE (MEMORY BUDGET)          WORKER
        basert              ready          -            0.6.2    0.6.2 (installed)  base   Metal: Apple M1 Ultra, 47.3 GB  built in
        basert@0.6.2-metal  ready          0.6.2-metal  0.6.2    -                  base   Metal: Apple M1 Ultra, 47.3 GB  installed: basert/0.6.2-metal
        llamacpp            not installed  -            -        b13597             gguf   -                               shipped with superfluid
        mlx                 not installed  -            -        0.33.0             mlx    -                               shipped with superfluid
        llamacpp: the llamacpp runtime is not installed: llama.cpp not found
        mlx: the mlx runtime is not installed
        `superfluid runtime versions <id>` lists every version
        """

        let runtimes = RuntimesTableParser.parse(output)
        XCTAssertEqual(runtimes.count, 4)

        XCTAssertEqual(runtimes[0].id, "basert")
        XCTAssertTrue(runtimes[0].isReady)
        XCTAssertTrue(runtimes[0].isBaseRuntime)
        XCTAssertEqual(runtimes[0].version, "0.6.2")
        XCTAssertEqual(runtimes[0].reads, "base")
        XCTAssertEqual(runtimes[0].parsedMemoryBudgetGB ?? 0, 47.3, accuracy: 0.01)

        XCTAssertEqual(runtimes[1].id, "basert@0.6.2-metal")
        XCTAssertFalse(runtimes[1].isBaseRuntime)

        XCTAssertEqual(runtimes[2].id, "llamacpp")
        XCTAssertFalse(runtimes[2].isReady)
        XCTAssertEqual(runtimes[2].installable, "b13597")

        XCTAssertEqual(runtimes[3].id, "mlx")
        XCTAssertFalse(runtimes[3].isReady)
        XCTAssertEqual(runtimes[3].reads, "mlx")
    }

    // MARK: - Process Adoption Parser (Live Command Match)

    func testProcessAdoptionLiveCommandParsing() throws {
        let psSample = """
          1     0    5120 /sbin/launchd
        610 69120   11344 superfluid serve basecompute/Qwen4-35B-A3B:default-q4 --no-tui --http 127.0.0.1:8453 --max-batch 1 --kv-bits 8 --speculate off
        614   610 33030608 /Users/tonyholovka/.superfluid/versions/0.2.12/bin/superfluid-workerd --engine basert --model /Users/tonyholovka/Library/Caches/baseRT/models/basecompute/Qwen4-35B-A3B/default-q4/model.base --max-context 100352 --max-batch 1 --kv-bits 8 --frames-fd 3 --fd-channel-fd 4
        """

        let adopted = try XCTUnwrap(ProcessAdoptionParser.parsePSOutput(psSample, targetHost: "127.0.0.1", targetPort: 8453))
        XCTAssertEqual(adopted.pid, 610)
        XCTAssertEqual(adopted.workerPIDs, [614])
        XCTAssertEqual(adopted.workerRSSKilobytes, 33_030_608)
        XCTAssertEqual(adopted.totalRSSKilobytes, 33_041_952)
        XCTAssertEqual(adopted.workerRSSGigabytes, 31.50, accuracy: 0.02)

        let cfg = adopted.parsedConfig
        XCTAssertEqual(cfg.model, "basecompute/Qwen4-35B-A3B:default-q4")
        XCTAssertEqual(cfg.host, "127.0.0.1")
        XCTAssertEqual(cfg.port, 8453)
        XCTAssertEqual(cfg.maxBatch, 1)
        XCTAssertEqual(cfg.kvBits, .q8)
        XCTAssertEqual(cfg.speculate, .off)
        XCTAssertEqual(cfg.maxContext, "auto")
        XCTAssertEqual(cfg.pressureHigh, 85)
        XCTAssertTrue(cfg.osPressure)
    }

    // MARK: - CLI Argument Builder

    func testCLIArgumentBuilder() {
        var config = ServerConfig(
            model: "basecompute/Qwen4-35B-A3B:default-q4",
            host: "127.0.0.1",
            port: 8453,
            maxBatch: 1,
            maxContext: "auto",
            speculate: .off,
            kvBits: .q8,
            runtime: .auto,
            park: true,
            parkLossy: false,
            osPressure: true,
            pressureHigh: 85
        )

        let args = CLIArgumentBuilder.buildServeArguments(for: config)
        XCTAssertEqual(args, [
            "serve",
            "basecompute/Qwen4-35B-A3B:default-q4",
            "--no-tui",
            "--http", "127.0.0.1:8453",
            "--max-batch", "1",
            "--kv-bits", "8",
            "--speculate", "off",
            "--park"
        ])

        config.model = "mlx-community/Qwen3-4B-4bit"
        config.maxContext = "65536"
        config.pressureHigh = 80
        config.osPressure = false
        config.runtime = .mlx
        let args2 = CLIArgumentBuilder.buildServeArguments(for: config)
        XCTAssertTrue(args2.contains("--max-context"))
        XCTAssertTrue(args2.contains("65536"))
        XCTAssertTrue(args2.contains("--pressure-high"))
        XCTAssertTrue(args2.contains("80"))
        XCTAssertTrue(args2.contains("--no-os-pressure"))
        XCTAssertTrue(args2.contains("--runtime"))
        XCTAssertTrue(args2.contains("mlx"))
    }

    // MARK: - Pull Progress Parser

    func testPullProgressParsing() throws {
        let line = "pulling model.base 42.5%  14.2 GB / 33.4 GB  52.4 MB/s  6m12s left"
        let progress = try XCTUnwrap(PullProgressParser.parse(line: line))
        XCTAssertEqual(progress.percent ?? -1, 42.5, accuracy: 0.01)
        XCTAssertEqual(progress.speedText, "52.4 MB/s")
        XCTAssertEqual(progress.downloadedText, "14.2 GB / 33.4 GB")
        XCTAssertEqual(progress.etaText, "6m12s left")
    }

    // MARK: - Local Model Scanner (Including HF Symlinked MLX Snapshots)

    func testLocalFolderScannerResolvesHFSymlinkedMLXAndBaseAndGGUF() throws {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("superfluid-scanner-test-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let fm = FileManager.default

        // 1. Hugging Face cache layout with symlinked blob for MLX model
        let hfRoot = tempRoot.appendingPathComponent("hf_hub", isDirectory: true)
        let blobsDir = hfRoot.appendingPathComponent("models--LiquidAI--LFM3-1.7B-MLX-8bit/blobs", isDirectory: true)
        let snapDir = hfRoot.appendingPathComponent("models--LiquidAI--LFM3-1.7B-MLX-8bit/snapshots/rev123", isDirectory: true)
        try fm.createDirectory(at: blobsDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: snapDir, withIntermediateDirectories: true)

        let weightBlob = blobsDir.appendingPathComponent("sha256-weights")
        let weightPayload = Data(repeating: 0xAB, count: 4096)
        try weightPayload.write(to: weightBlob)

        let configBlob = blobsDir.appendingPathComponent("sha256-config")
        try Data("{\"model_type\":\"lfm\"}".utf8).write(to: configBlob)

        try fm.createSymbolicLink(
            at: snapDir.appendingPathComponent("model.safetensors"),
            withDestinationURL: weightBlob
        )
        try fm.createSymbolicLink(
            at: snapDir.appendingPathComponent("config.json"),
            withDestinationURL: configBlob
        )

        // 2. BaseRT cache layout (.base)
        let baseDir = tempRoot.appendingPathComponent("baseRT/models/basecompute/Qwen4-35B-A3B/default-q4", isDirectory: true)
        try fm.createDirectory(at: baseDir, withIntermediateDirectories: true)
        try Data(repeating: 0xCD, count: 2048).write(to: baseDir.appendingPathComponent("model.base"))

        // 3. Local GGUF file (.gguf)
        let ggufDir = tempRoot.appendingPathComponent("ggufs", isDirectory: true)
        try fm.createDirectory(at: ggufDir, withIntermediateDirectories: true)
        try Data(repeating: 0xEF, count: 1024).write(to: ggufDir.appendingPathComponent("Qwen3-8B-Q4_K_M.gguf"))

        let models = LocalModelScanner.scan(folders: [hfRoot.path, tempRoot.appendingPathComponent("baseRT/models").path, ggufDir.path])
        XCTAssertEqual(models.count, 3)

        let mlx = try XCTUnwrap(models.first(where: { $0.runtime == "mlx" }))
        XCTAssertEqual(mlx.displayName, "LiquidAI/LFM3-1.7B-MLX-8bit")
        XCTAssertEqual(mlx.sizeBytes, Int64(4096 + "{\"model_type\":\"lfm\"}".utf8.count))
        XCTAssertTrue(mlx.isDirectory)

        let basert = try XCTUnwrap(models.first(where: { $0.runtime == "basert" }))
        XCTAssertEqual(basert.displayName, "basecompute/Qwen4-35B-A3B:default-q4")
        XCTAssertEqual(basert.sizeBytes, 2048)

        let gguf = try XCTUnwrap(models.first(where: { $0.runtime == "llamacpp" }))
        XCTAssertEqual(gguf.displayName, "Qwen3-8B-Q4_K_M")
        XCTAssertEqual(gguf.sizeBytes, 1024)
    }

    // MARK: - Telemetry SQLite Store

    func testTelemetryStoreRecordAndPulse() {
        let dbURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("superfluid-telemetry-\(UUID().uuidString).sqlite3")
        defer {
            try? FileManager.default.removeItem(at: dbURL)
            try? FileManager.default.removeItem(atPath: dbURL.path + "-wal")
            try? FileManager.default.removeItem(atPath: dbURL.path + "-shm")
        }

        let store = TelemetryStore(databaseURL: dbURL)
        let now = Date()

        let s1 = TelemetrySample(
            timestamp: now.addingTimeInterval(-30),
            systemUsedPercent: 62,
            systemUsedGB: 39.7,
            systemTotalGB: 64,
            pressureLevel: .normal,
            workerRSSGB: 31.5,
            kvPoolUsed: 4000,
            kvPoolTotal: 12548,
            kvOccupancyPercent: 31.8,
            prefillTokS: 500,
            decodeTokS: 72,
            ttftMs: 800,
            prefillTokensTotal: 10_000,
            decodeTokensTotal: 5_000,
            warmPrefixTokensTotal: 20_000,
            coldAdmissionsTotal: 4,
            osPressureEventsTotal: 1,
            pressureEvictionsTotal: 0,
            modelName: "basecompute/Qwen4-35B-A3B"
        )
        let s2 = TelemetrySample(
            timestamp: now.addingTimeInterval(-10),
            systemUsedPercent: 64,
            systemUsedGB: 41.0,
            systemTotalGB: 64,
            pressureLevel: .normal,
            workerRSSGB: 31.6,
            kvPoolUsed: 8198,
            kvPoolTotal: 12548,
            kvOccupancyPercent: 65.3,
            prefillTokS: 600,
            decodeTokS: 75,
            ttftMs: 650,
            prefillTokensTotal: 12_500,
            decodeTokensTotal: 6_200,
            warmPrefixTokensTotal: 28_000,
            coldAdmissionsTotal: 5,
            osPressureEventsTotal: 1,
            pressureEvictionsTotal: 0,
            modelName: "basecompute/Qwen4-35B-A3B"
        )

        store.record(s1)
        store.record(s2)

        XCTAssertEqual(store.sampleCount(), 2)
        let recent = store.samples(since: now.addingTimeInterval(-120), until: now)
        XCTAssertEqual(recent.count, 2)
        XCTAssertEqual(recent.last?.kvPoolUsed, 8198)

        let pulse = store.pulseSnapshot(windowSeconds: 3600, bucketCount: 12, now: now)
        XCTAssertEqual(pulse.totalColdPrefillTokens, 2_500, accuracy: 0.1)
        XCTAssertEqual(pulse.totalDecodedTokens, 1_200, accuracy: 0.1)
        XCTAssertEqual(pulse.totalWarmTokens, 8_000, accuracy: 0.1)
    }

    // MARK: - AppearanceMode & Backward-Compatible AppSettings

    func testLegacySettingsJSONDecodesCleanlyWithDefaultLightAppearance() throws {
        // Legacy settings.json without `appearanceMode` MUST preserve watchedFolders & serverConfig.
        let legacyJSON = """
        {
          "customModelPaths" : [],
          "serverConfig" : {
            "apiKeyFile" : "",
            "extraFlags" : "",
            "host" : "127.0.0.1",
            "kvBits" : "8",
            "maxBatch" : 1,
            "maxContext" : "auto",
            "model" : "basecompute/Qwen4-35B-A3B:default-q4",
            "modelDir" : "",
            "osPressure" : true,
            "park" : false,
            "parkLossy" : false,
            "port" : 8453,
            "pressureHigh" : 85,
            "runtime" : "auto",
            "speculate" : "off"
          },
          "watchedFolders" : [
            "/Volumes/Extreme SSD/3 Resources/LLLM/basecompute",
            "/Users/tonyholovka/.cache/huggingface/hub"
          ]
        }
        """

        let decoded = try JSONDecoder().decode(AppSettings.self, from: Data(legacyJSON.utf8))
        XCTAssertEqual(decoded.appearanceMode, .light)
        XCTAssertEqual(decoded.serverConfig.model, "basecompute/Qwen4-35B-A3B:default-q4")
        XCTAssertEqual(decoded.serverConfig.port, 8453)
        XCTAssertEqual(decoded.watchedFolders, [
            "/Volumes/Extreme SSD/3 Resources/LLLM/basecompute",
            "/Users/tonyholovka/.cache/huggingface/hub"
        ])
    }

    func testAppearanceModePersistenceRoundTripAndCycle() throws {
        XCTAssertEqual(AppearanceMode.light.nextCycled, .dark)
        XCTAssertEqual(AppearanceMode.dark.nextCycled, .system)
        XCTAssertEqual(AppearanceMode.system.nextCycled, .light)

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("superfluid-settings-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tempURL) }

        var settings = AppSettings(
            watchedFolders: ["/Volumes/Extreme SSD/3 Resources/LLLM/basecompute"],
            appearanceMode: .dark
        )
        try SettingsStore.save(settings, to: tempURL)
        let loaded = SettingsStore.load(from: tempURL)
        XCTAssertEqual(loaded.appearanceMode, .dark)
        XCTAssertEqual(loaded.watchedFolders, ["/Volumes/Extreme SSD/3 Resources/LLLM/basecompute"])

        settings.appearanceMode = .system
        try SettingsStore.save(settings, to: tempURL)
        XCTAssertEqual(SettingsStore.load(from: tempURL).appearanceMode, .system)
    }

    func testLlamaCppAndMLXModelsOmitBaseRTOnlyFlagsAndHealStaleRuntime() {
        // 1. Stale `llamacpp` runtime on a BaseRT Hub model (`Inkling-2-Mini`) heals to `.auto`.
        let poisonedInkling = ServerConfig(
            model: "basecompute/Inkling-2-Mini:default-bf16",
            maxBatch: 4,
            speculate: .auto,
            kvBits: .q8,
            runtime: .llamacpp
        )
        let normalizedInkling = poisonedInkling.normalized()
        XCTAssertEqual(normalizedInkling.runtime, .auto)
        let inklingArgs = CLIArgumentBuilder.buildServeArguments(for: poisonedInkling)
        XCTAssertFalse(inklingArgs.contains("llamacpp"))
        XCTAssertTrue(inklingArgs.contains("--kv-bits"), "BaseRT models may receive --kv-bits")

        // 2. Local `.gguf` (`llamacpp`) omits `--kv-bits` and degrades `--park-lossy` / `mtp-head` so exit-code-2 never happens.
        let ggufConfig = ServerConfig(
            model: "/Volumes/Extreme SSD/models/Inkling-2-Mini-Q4_K_M.gguf",
            maxBatch: 2,
            speculate: .mtpHead,
            kvBits: .q8,
            runtime: .auto,
            parkLossy: true
        )
        let ggufArgs = CLIArgumentBuilder.buildServeArguments(for: ggufConfig)
        XCTAssertFalse(ggufArgs.contains("--kv-bits"), "llamacpp rejects --kv-bits with exit code 2")
        XCTAssertFalse(ggufArgs.contains("--park-lossy"), "llamacpp rejects --park-lossy")
        XCTAssertTrue(ggufArgs.contains("--park"))
        XCTAssertTrue(ggufArgs.contains("prompt-lookup"))
        XCTAssertFalse(ggufArgs.contains("mtp-head"))

        // 3. MLX repo omits `--kv-bits`.
        let mlxConfig = ServerConfig(
            model: "mlx-community/gemma-4-12B-4bit",
            kvBits: .q8,
            runtime: .basert // stale mismatch should also heal to `.auto`
        )
        XCTAssertEqual(mlxConfig.normalized().runtime, .auto)
        let mlxArgs = CLIArgumentBuilder.buildServeArguments(for: mlxConfig)
        XCTAssertFalse(mlxArgs.contains("--kv-bits"))

        // 4. Explicit `--runtime mlx` on a generic HF repo slug without "mlx" in its name is preserved.
        let genericHFMLX = ServerConfig(
            model: "dwightf/gemma-3-4b-it-4bit",
            runtime: .mlx
        )
        XCTAssertEqual(genericHFMLX.normalized().runtime, .mlx)
        let genericArgs = CLIArgumentBuilder.buildServeArguments(for: genericHFMLX)
        XCTAssertTrue(genericArgs.contains("--runtime"))
        XCTAssertTrue(genericArgs.contains("mlx"))
        XCTAssertFalse(genericArgs.contains("--kv-bits"))
    }

    func testOrphanPullLockWithNullFieldsDoesNotBreakCatalogParsing() throws {
        // Exact JSON shape emitted by `superfluid models --json` when `~/.superfluid/pulls/*.lock`
        // exists from an aborted pull with `"id_guessed": true` and `null` metadata fields.
        let json = """
        {
          "schema": 1,
          "downloaded": [
            {
              "id": "basecompute/Inkling-2-Mini:default-bf16",
              "served_name": "basecompute/Inkling-2-Mini",
              "runtime": null,
              "path": null,
              "size": null,
              "pulled_at": null,
              "exists": null,
              "id_guessed": true
            },
            {
              "id": "basecompute/Qwen4-35B-A3B:default-q4",
              "served_name": "basecompute/Qwen4-35B-A3B",
              "runtime": "basert",
              "path": "/Volumes/Extreme SSD/3 Resources/LLLM/basecompute/basecompute/Qwen4-35B-A3B/default-q4/model.base",
              "size": 34920851456,
              "pulled_at": 1798497860,
              "exists": true
            }
          ],
          "catalog_updated": "2026-12-28",
          "catalog": [
            {
              "id": "basecompute/Inkling-2-Mini",
              "hf_repo": "basecompute/Inkling-2-Mini",
              "file": "Inkling-2-Mini.base",
              "arch": "inkling2_loop",
              "quant": "default-bf16",
              "size": 19540492288,
              "backend": "metal",
              "downloaded": false
            }
          ]
        }
        """

        let parsed = try ModelsCatalogParser.parse(Data(json.utf8))
        // The 0-byte orphan lock entry is filtered from `downloaded`, while valid downloads and all catalog items survive.
        XCTAssertEqual(parsed.downloaded.count, 1)
        XCTAssertEqual(parsed.downloaded[0].id, "basecompute/Qwen4-35B-A3B:default-q4")
        XCTAssertEqual(parsed.catalog.count, 1)
        XCTAssertEqual(parsed.catalog[0].modelID, "basecompute/Inkling-2-Mini")
    }

    func testHuggingFaceHubSearchAndGGUFVariantParsing() throws {
        let searchJSON = """
        [
          {
            "id": "unsloth/Qwen3.8-27B-GGUF",
            "likes": 6276,
            "private": false,
            "downloads": 8092831,
            "tags": ["gguf", "qwen", "conversational"],
            "pipeline_tag": "text-generation",
            "gated": false
          },
          {
            "id": "dwightf/gemma-4-12b-it-4bit",
            "likes": 412,
            "private": false,
            "downloads": 154200,
            "tags": ["mlx", "safetensors"],
            "library_name": "mlx",
            "gated": "auto"
          },
          {
            "id": "meta-llama/Llama-3.1-8B",
            "likes": 5000,
            "private": false,
            "downloads": 9000000,
            "tags": ["pytorch", "transformers"],
            "gated": "manual"
          }
        ]
        """

        let models = try HuggingFaceHubParser.parseSearchModels(Data(searchJSON.utf8))
        // Raw PyTorch repo is excluded; GGUF and MLX repos decode cleanly including string `"gated": "auto"`.
        XCTAssertEqual(models.count, 2)
        XCTAssertEqual(models[0].id, "unsloth/Qwen3.8-27B-GGUF")
        XCTAssertEqual(models[0].inferredRuntime, .llamacpp)
        XCTAssertFalse(models[0].isGated)

        XCTAssertEqual(models[1].id, "dwightf/gemma-4-12b-it-4bit")
        XCTAssertEqual(models[1].inferredRuntime, .mlx)
        XCTAssertTrue(models[1].isGated)

        let repoDetailJSON = """
        {
          "id": "unsloth/Qwen3-30B-A3B-GGUF",
          "siblings": [
            { "rfilename": ".gitattributes", "size": 1519 },
            { "rfilename": "mmproj-F16.gguf", "size": 850000000 },
            { "rfilename": "Qwen3-30B-A3B-IQ4_XS.gguf", "size": 16400000000 },
            { "rfilename": "Qwen3-30B-A3B-Q4_K_M.gguf", "size": 18500000000 },
            { "rfilename": "UD-Q8_K_XL/Qwen3-30B-A3B-UD-Q8_K_XL-00001-of-00002.gguf", "size": 19000000000 },
            { "rfilename": "UD-Q8_K_XL/Qwen3-30B-A3B-UD-Q8_K_XL-00002-of-00002.gguf", "size": 17000000000 }
          ]
        }
        """

        let detail = try HuggingFaceHubParser.parseRepoDetail(Data(repoDetailJSON.utf8), repoID: "unsloth/Qwen3-30B-A3B-GGUF")
        XCTAssertEqual(detail.ggufVariants.count, 3, "mmproj skipped and 2-part Q8 shard merged into 1 quant")
        XCTAssertEqual(detail.recommendedQuantTag, "Q4_K_M")

        let q8 = try XCTUnwrap(detail.ggufVariants.first(where: { $0.quantTag == "UD-Q8_K_XL" }))
        XCTAssertEqual(q8.shardCount, 2)
        XCTAssertEqual(q8.totalBytes, 36_000_000_000)
        XCTAssertEqual(q8.primaryFile, "UD-Q8_K_XL/Qwen3-30B-A3B-UD-Q8_K_XL-00001-of-00002.gguf")
    }

    // MARK: - Fleet Token, CLI, Adoption & Telemetry

    func testFleetTokenManagerAndNetworkID() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("superfluid-fleet-token-test-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let tokenURL = tempDir.appendingPathComponent("fleet/token", isDirectory: false)
        let generated = try FleetTokenManager.ensureToken(at: tokenURL)
        XCTAssertEqual(generated.count, 64)
        let hexChars = CharacterSet(charactersIn: "0123456789abcdef")
        XCTAssertTrue(generated.unicodeScalars.allSatisfy { hexChars.contains($0) })

        let attrs1 = try FileManager.default.attributesOfItem(atPath: tokenURL.path)
        XCTAssertEqual((attrs1[.posixPermissions] as? NSNumber)?.intValue, 0o600)

        let secondRead = try FleetTokenManager.ensureToken(at: tokenURL)
        XCTAssertEqual(secondRead, generated)

        try FleetTokenManager.writeToken("  \t 0123456789abcdef \n ", at: tokenURL)
        XCTAssertEqual(FleetTokenManager.readToken(at: tokenURL), "0123456789abcdef")
        let attrs2 = try FileManager.default.attributesOfItem(atPath: tokenURL.path)
        XCTAssertEqual((attrs2[.posixPermissions] as? NSNumber)?.intValue, 0o600)

        let netID1 = try XCTUnwrap(FleetTokenManager.networkID(for: "0123456789abcdef"))
        let netID2 = try XCTUnwrap(FleetTokenManager.networkID(for: "0123456789abcdef"))
        XCTAssertEqual(netID1, netID2)
        XCTAssertEqual(netID1.count, 16)
        XCTAssertTrue(netID1.unicodeScalars.allSatisfy { hexChars.contains($0) })
        XCTAssertNotEqual(netID1, "0123456789abcdef")
        XCTAssertFalse(netID1.contains("0123456789abcdef"))

        let generatedNetID = try XCTUnwrap(FleetTokenManager.networkID(for: generated))
        XCTAssertFalse(generatedNetID.contains(generated))
        XCTAssertFalse(generated.contains(generatedNetID))

        let mutatedNetID = try XCTUnwrap(FleetTokenManager.networkID(for: "0123456789abcdee"))
        XCTAssertNotEqual(netID1, mutatedNetID)
        XCTAssertNil(FleetTokenManager.networkID(for: "   "))
    }

    func testFleetCLIArgumentBuilderHeadAndNodeJoin() {
        let headConfig = ServerConfig(
            role: .fleetHead,
            model: "basecompute/Qwen4-35B-A3B:default-q4",
            host: "0.0.0.0",
            port: 8453,
            maxBatch: 4,
            kvBits: .q8,
            park: true,
            pressureHigh: 75,
            fleetListenAddress: "0.0.0.0:8454",
            fleetDialPeers: "10.0.0.12:8454,10.0.0.13:8454",
            fleetPolicy: .leastLoaded,
            fleetPoolHigh: 88
        )
        let headArgs = CLIArgumentBuilder.buildLaunchArguments(for: headConfig)
        XCTAssertEqual(headArgs, [
            "serve",
            "basecompute/Qwen4-35B-A3B:default-q4",
            "--no-tui",
            "--http", "0.0.0.0:8453",
            "--fleet-listen", "0.0.0.0:8454",
            "--fleet", "10.0.0.12:8454,10.0.0.13:8454",
            "--fleet-policy", "least-loaded",
            "--fleet-pool-high", "88"
        ])
        XCTAssertFalse(headArgs.contains("--kv-bits"))
        XCTAssertFalse(headArgs.contains("--pressure-high"))
        XCTAssertFalse(headArgs.contains("--max-batch"))
        XCTAssertFalse(headArgs.contains("--park"))

        let followJoinConfig = ServerConfig(
            role: .nodeJoin,
            model: "basecompute/Qwen4-35B-A3B:default-q4",
            maxBatch: 2,
            osPressure: false,
            pressureHigh: 75,
            joinHeadAddress: "10.0.0.5:8454",
            followHeadModel: true
        )
        let followArgs = CLIArgumentBuilder.buildLaunchArguments(for: followJoinConfig)
        XCTAssertEqual(Array(followArgs.prefix(3)), ["node", "join", "10.0.0.5:8454"])
        XCTAssertFalse(followArgs.contains("--model"))
        XCTAssertFalse(followArgs.contains("--no-tui"))
        XCTAssertFalse(followArgs.contains("--http"))
        XCTAssertFalse(followArgs.contains("--os-pressure"))
        XCTAssertFalse(followArgs.contains("--no-os-pressure"))
        XCTAssertFalse(followArgs.contains("--pressure-high"))

        let explicitJoinConfig = ServerConfig(
            role: .nodeJoin,
            model: "basecompute/Qwen4-35B-A3B:default-q4",
            maxBatch: 4,
            kvBits: .q8,
            park: true,
            joinHeadAddress: "10.0.0.5:8454",
            nodeIdentity: "m4-book",
            followHeadModel: false
        )
        let explicitArgs = CLIArgumentBuilder.buildLaunchArguments(for: explicitJoinConfig)
        XCTAssertEqual(explicitArgs, [
            "node", "join",
            "10.0.0.5:8454",
            "--model", "basecompute/Qwen4-35B-A3B:default-q4",
            "--identity", "m4-book",
            "--max-batch", "4",
            "--kv-bits", "8",
            "--speculate", "off",
            "--park"
        ])
    }

    func testProcessAdoptionFleetHeadAndNodeJoin() throws {
        let headPS = """
          1     0    5120 /sbin/launchd
        710     1   18432 superfluid serve basecompute/Qwen4-35B-A3B --http 0.0.0.0:8453 --fleet-listen 0.0.0.0:8454 --fleet-policy least-loaded --fleet-pool-high 88
        """
        let adoptedHead = try XCTUnwrap(
            ProcessAdoptionParser.parsePSOutput(headPS, targetHost: "127.0.0.1", targetPort: 8453)
        )
        XCTAssertEqual(adoptedHead.pid, 710)
        XCTAssertEqual(adoptedHead.parsedConfig.role, .fleetHead)
        XCTAssertEqual(adoptedHead.parsedConfig.model, "basecompute/Qwen4-35B-A3B")
        XCTAssertEqual(adoptedHead.parsedConfig.host, "0.0.0.0")
        XCTAssertEqual(adoptedHead.parsedConfig.port, 8453)
        XCTAssertEqual(adoptedHead.parsedConfig.fleetListenAddress, "0.0.0.0:8454")
        XCTAssertEqual(adoptedHead.parsedConfig.fleetPolicy, .leastLoaded)
        XCTAssertEqual(adoptedHead.parsedConfig.fleetPoolHigh, 88)

        let joinPS = """
          1     0    5120 /sbin/launchd
        820     1   24576 superfluid node join 10.0.0.5:8454 --model mlx-community/Qwen3-8B-4bit --identity m4-max --max-batch 4 --park
        """
        let adoptedJoin = try XCTUnwrap(
            ProcessAdoptionParser.parsePSOutput(joinPS, targetHost: "127.0.0.1", targetPort: 8453)
        )
        XCTAssertEqual(adoptedJoin.pid, 820)
        XCTAssertEqual(adoptedJoin.parsedConfig.role, .nodeJoin)
        XCTAssertEqual(adoptedJoin.parsedConfig.joinHeadAddress, "10.0.0.5:8454")
        XCTAssertFalse(adoptedJoin.parsedConfig.followHeadModel)
        XCTAssertEqual(adoptedJoin.parsedConfig.model, "mlx-community/Qwen3-8B-4bit")
        XCTAssertEqual(adoptedJoin.parsedConfig.nodeIdentity, "m4-max")
        XCTAssertEqual(adoptedJoin.parsedConfig.maxBatch, 4)
        XCTAssertTrue(adoptedJoin.parsedConfig.park)
    }

    func testPrometheusFleetMetricsAndFleetModelsDecoding() throws {
        let prom = """
        superfluid_fleet_head_info{host="studio",models="qwen,gemma"} 1
        superfluid_fleet_node_up{node="m4-max",addr="10.0.0.6:9001",model="qwen,gemma"} 1
        superfluid_fleet_node_lanes{node="m4-max",addr="10.0.0.6:9001"} 8
        superfluid_fleet_node_lanes_active{node="m4-max",addr="10.0.0.6:9001"} 3
        superfluid_fleet_node_queue_depth{node="m4-max",addr="10.0.0.6:9001"} 2
        superfluid_fleet_node_pool_blocks_used{node="m4-max",addr="10.0.0.6:9001"} 4096
        superfluid_fleet_node_pool_blocks_total{node="m4-max",addr="10.0.0.6:9001"} 8192
        superfluid_fleet_node_decode_tokens_total{node="m4-max",addr="10.0.0.6:9001"} 12345
        """
        let metrics = PrometheusParser.parse(prom)
        XCTAssertTrue(metrics.isFleetHead)
        XCTAssertEqual(metrics.fleetHeadHost, "studio")
        XCTAssertEqual(metrics.fleetHeadModels, ["qwen", "gemma"])
        XCTAssertEqual(metrics.fleetNodeMetrics.count, 1)

        let nodeMetric = try XCTUnwrap(metrics.fleetNodeMetrics.first)
        XCTAssertEqual(nodeMetric.name, "m4-max")
        XCTAssertEqual(nodeMetric.addr, "10.0.0.6:9001")
        XCTAssertEqual(nodeMetric.models, ["qwen", "gemma"])
        XCTAssertTrue(nodeMetric.up)
        XCTAssertEqual(nodeMetric.lanes, 8)
        XCTAssertEqual(nodeMetric.lanesActive, 3)
        XCTAssertEqual(nodeMetric.queueDepth, 2)
        XCTAssertEqual(nodeMetric.kvBlocksUsed, 4096)
        XCTAssertEqual(nodeMetric.kvBlocksTotal, 8192)
        XCTAssertEqual(nodeMetric.decodeTokensTotal, 12345)

        let healthJSON = #"{"status": "no_nodes", "nodes_up": 0, "nodes_known": 2}"#
        let health = try JSONDecoder().decode(HealthResponse.self, from: Data(healthJSON.utf8))
        XCTAssertFalse(health.isOK)
        XCTAssertTrue(health.isWaitingForFleetNodes)
        XCTAssertTrue(health.isAlive)
        XCTAssertEqual(health.nodesUp, 0)
        XCTAssertEqual(health.nodesKnown, 2)

        let fleetNodesJSON = """
        {
          "object": "list",
          "schema": 1,
          "data": [
            {
              "name": "studio.local",
              "addr": "10.0.0.10:8455",
              "connection": "dialed",
              "up": true,
              "since": 1798500000,
              "models": ["basecompute/Qwen4-35B-A3B:default-q4"],
              "sessions": 2,
              "lanes": 8,
              "lanes_active": 3,
              "queue_depth": 1,
              "kv_blocks_used": 2500,
              "kv_blocks_total": 10000,
              "decode_tokens": 98765,
              "max_context_tokens": 65536,
              "max_lanes": 8
            },
            {
              "name": "m4-book",
              "addr": "10.0.0.11:8455",
              "connection": "joined",
              "up": true,
              "since": 1798500100,
              "models": ["basecompute/Qwen4-35B-A3B:default-q4"],
              "sessions": 0,
              "lanes": 4,
              "lanes_active": 0,
              "queue_depth": 0,
              "kv_blocks_used": 0,
              "kv_blocks_total": 0,
              "decode_tokens": 0,
              "max_context_tokens": 32768,
              "max_lanes": 4
            }
          ]
        }
        """
        let fleetNodes = try JSONDecoder().decode(FleetNodesListResponse.self, from: Data(fleetNodesJSON.utf8))
        XCTAssertEqual(fleetNodes.object, "list")
        XCTAssertEqual(fleetNodes.schema, 1)
        XCTAssertEqual(fleetNodes.data.count, 2)

        let dialedNode = fleetNodes.data[0]
        XCTAssertTrue(dialedNode.isDialed)
        XCTAssertEqual(dialedNode.kvOccupancyPercent, 25.0, accuracy: 0.001)
        XCTAssertEqual(dialedNode.shortName, "studio")

        let joinedNode = fleetNodes.data[1]
        XCTAssertFalse(joinedNode.isDialed)
        XCTAssertEqual(joinedNode.kvOccupancyPercent, 0.0, accuracy: 0.001)
    }

    // MARK: - Role Slots, Backward-Compatible ServerConfig & Multi-Model CLI

    func testServerConfigBackwardCompatibleDecodingAndRoleSlotSync() throws {
        // Legacy ServerConfig JSON without `roleSlots` or `idleTimeoutSeconds`
        let legacyJSON = """
        {
          "model": "basecompute/Qwen4-35B-A3B:default-q4",
          "host": "127.0.0.1",
          "port": 8453,
          "runtime": "auto",
          "maxBatch": 2
        }
        """
        let decoded = try JSONDecoder().decode(ServerConfig.self, from: Data(legacyJSON.utf8))
        XCTAssertEqual(decoded.model, "basecompute/Qwen4-35B-A3B:default-q4")
        XCTAssertEqual(decoded.idleTimeoutSeconds, 300)
        XCTAssertEqual(
            decoded.roleSlots[.inference],
            .localSuperfluid(model: "basecompute/Qwen4-35B-A3B:default-q4", runtime: .auto, residency: .pinned)
        )
        XCTAssertFalse(decoded.hasOnDemandLocalSlots)
        XCTAssertNil(decoded.assignedLocalDecisionModel)

        // Two-way sync between `model`/`runtime` and `roleSlots[.inference]`
        var config = decoded
        config.model = "mlx-community/Qwen3-8B-4bit"
        config.runtime = .mlx
        XCTAssertEqual(
            config.roleSlots[.inference],
            .localSuperfluid(model: "mlx-community/Qwen3-8B-4bit", runtime: .mlx, residency: .pinned)
        )

        config.roleSlots[.inference] = .localSuperfluid(
            model: "dwightf/gemma-3-4b-it-4bit",
            runtime: .mlx,
            residency: .pinned
        )
        XCTAssertEqual(config.model, "dwightf/gemma-3-4b-it-4bit")
        XCTAssertEqual(config.runtime, .mlx)

        config.roleSlots[.decisions] = .localSuperfluid(
            model: "mlx-community/LFM2-1.2B-8bit",
            runtime: .mlx,
            residency: .pinned
        )
        config.roleSlots[.vision] = .localSuperfluid(
            model: "mlx-community/Qwen2.5-VL-7B-4bit",
            runtime: .mlx,
            residency: .onDemand
        )
        config.idleTimeoutSeconds = 420

        XCTAssertEqual(config.assignedLocalDecisionModel, "mlx-community/LFM2-1.2B-8bit")
        XCTAssertTrue(config.hasOnDemandLocalSlots)
        XCTAssertEqual(config.pinnedLocalModels.map(\.model), [
            "dwightf/gemma-3-4b-it-4bit",
            "mlx-community/LFM2-1.2B-8bit"
        ])

        // Full Codable round-trip
        let encoded = try JSONEncoder().encode(config)
        let roundTripped = try JSONDecoder().decode(ServerConfig.self, from: encoded)
        XCTAssertEqual(roundTripped, config)
        XCTAssertEqual(roundTripped.idleTimeoutSeconds, 420)
        XCTAssertEqual(roundTripped.assignedLocalDecisionModel, "mlx-community/LFM2-1.2B-8bit")
    }

    func testMultiModelCLIArgumentsPinnedDeduplicationAndIdleTimeout() {
        var config = ServerConfig(
            model: "basecompute/Qwen4-35B-A3B:default-q4",
            host: "127.0.0.1",
            port: 8453,
            maxBatch: 4,
            speculate: .off,
            kvBits: .q8,
            runtime: .auto,
            idleTimeoutSeconds: 450
        )
        // Pin a distinct local decision model with explicit runtime + a duplicate pinned slot + an on-demand vision slot
        config.roleSlots[.decisions] = .localSuperfluid(
            model: "dwightf/lfm-decision-3b",
            runtime: .mlx,
            residency: .pinned
        )
        config.roleSlots[.stt] = .localSuperfluid(
            model: "basecompute/Qwen4-35B-A3B:default-q4", // duplicate of primary inference -> must deduplicate
            runtime: .auto,
            residency: .pinned
        )
        config.roleSlots[.vision] = .localSuperfluid(
            model: "mlx-community/Qwen2.5-VL-7B-4bit",
            runtime: .mlx,
            residency: .onDemand
        )

        let args = CLIArgumentBuilder.serveArguments(for: config)
        XCTAssertEqual(args[0], "serve")
        XCTAssertEqual(args[1], "--model")
        XCTAssertEqual(args[2], "basecompute/Qwen4-35B-A3B:default-q4")
        XCTAssertEqual(args[3], "--model")
        XCTAssertEqual(args[4], "dwightf/lfm-decision-3b")

        // Ensure deduplicated (only two `--model` flags total)
        let modelFlagCount = args.filter { $0 == "--model" }.count
        XCTAssertEqual(modelFlagCount, 2)

        // Ensure per-slot runtime override `<model>=<runtime>` is emitted
        if let rtIdx = args.firstIndex(of: "--runtime") {
            XCTAssertEqual(args[rtIdx + 1], "dwightf/lfm-decision-3b=mlx")
        } else {
            XCTFail("Expected --runtime <model>=<runtime> flag")
        }

        // Ensure `--idle-timeout 450` is emitted
        if let idleIdx = args.firstIndex(of: "--idle-timeout") {
            XCTAssertEqual(args[idleIdx + 1], "450")
        } else {
            XCTFail("Expected --idle-timeout flag for multi-model / on-demand config")
        }

        // Single primary model + on-demand vision slot should also emit `--idle-timeout`
        var onDemandOnly = ServerConfig(
            model: "basecompute/Qwen4-35B-A3B:default-q4",
            idleTimeoutSeconds: 180
        )
        onDemandOnly.roleSlots[.vision] = .localSuperfluid(
            model: "mlx-community/Qwen2.5-VL-7B-4bit",
            runtime: .auto,
            residency: .onDemand
        )
        let onDemandArgs = CLIArgumentBuilder.buildServeArguments(for: onDemandOnly)
        XCTAssertTrue(onDemandArgs.contains("--idle-timeout"))
        XCTAssertTrue(onDemandArgs.contains("180"))
    }

    // MARK: - JevStore Round-Trip & Unknown Field Preservation

    func testJevStoreRoundTripPreservesUnknownFieldsAndPermissions() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("superfluid-jev-store-test-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = JevStore(baseDirectory: tempDir)
        let fm = FileManager.default

        // 1. Seed `.secure/typesafe.json` with extra unknown fields
        try fm.createDirectory(at: store.secureDirectoryURL, withIntermediateDirectories: true)
        let initialTypesafe = """
        {
          "configs": [
            {
              "id": "typesafe-primary",
              "name": "TypeSafe Primary",
              "endpoint": "https://api.typesafe.ai/v1/systemone",
              "api_key": "sk-initial",
              "model": "jev-latest",
              "protocol": "typesafe",
              "enabled": true,
              "organization_id": "org-keep-me",
              "workbench_question_batch_size": 12
            },
            {
              "id": "openai-custom",
              "name": "OpenAI Custom",
              "base_url": "https://api.openai.com/v1",
              "api_key": "sk-openai",
              "model": "gpt-6-luna",
              "image_input": true
            }
          ],
          "schema_version": 2
        }
        """
        try Data(initialTypesafe.utf8).write(to: store.typesafeURL)

        let loadedProfiles = store.loadRemoteProfiles()
        XCTAssertEqual(loadedProfiles.count, 2)
        XCTAssertEqual(loadedProfiles[0].baseURL, "https://api.typesafe.ai/v1/systemone")
        XCTAssertEqual(loadedProfiles[1].baseURL, "https://api.openai.com/v1")
        XCTAssertTrue(loadedProfiles[1].enabled)

        // Update existing profile and verify unknown fields + 0600 permissions are preserved
        var updatedPrimary = loadedProfiles[0]
        updatedPrimary.model = "jev-1.16.0"
        updatedPrimary.apiKey = "sk-rotated"
        try store.upsertRemoteProfile(updatedPrimary)

        let attrs = try fm.attributesOfItem(atPath: store.typesafeURL.path)
        XCTAssertEqual((attrs[.posixPermissions] as? NSNumber)?.intValue, 0o600)

        let rawTypesafe = try JSONSerialization.jsonObject(with: Data(contentsOf: store.typesafeURL)) as? [String: Any]
        XCTAssertEqual(rawTypesafe?["schema_version"] as? Int, 2)
        let rows = try XCTUnwrap(rawTypesafe?["configs"] as? [[String: Any]])
        let primaryRow = try XCTUnwrap(rows.first(where: { ($0["id"] as? String) == "typesafe-primary" }))
        XCTAssertEqual(primaryRow["model"] as? String, "jev-1.16.0")
        XCTAssertEqual(primaryRow["api_key"] as? String, "sk-rotated")
        XCTAssertEqual(primaryRow["organization_id"] as? String, "org-keep-me")
        XCTAssertEqual(primaryRow["workbench_question_batch_size"] as? Int, 12)

        // Add and delete a new profile
        let extra = RemoteAPIProfile(
            id: "temp-profile",
            name: "Temp",
            baseURL: "https://example.com/v1/decisions",
            apiKey: "sk-temp",
            model: "demo-1"
        )
        try store.upsertRemoteProfile(extra)
        XCTAssertEqual(store.loadRemoteProfiles().count, 3)
        try store.deleteRemoteProfile(id: "temp-profile")
        XCTAssertEqual(store.loadRemoteProfiles().count, 2)

        // 2. Seed `rates.json` and verify round-trip
        let initialRates = """
        {
          "rates": {
            "jev-1.16.0": { "input_per_mtok": 0.042, "output_per_mtok": 0.0 }
          },
          "currency": "USD"
        }
        """
        try Data(initialRates.utf8).write(to: store.ratesURL)
        let loadedRates = store.loadRates()
        XCTAssertEqual(loadedRates["jev-1.16.0"]?.inputPerMillion ?? -1, 0.042, accuracy: 0.0001)

        try store.upsertRate(forKey: "gpt-6-luna", rate: ModelRateCard(inputPerMillion: 0.10, outputPerMillion: 0.25))
        let reloadedRates = store.loadRates()
        XCTAssertEqual(reloadedRates["gpt-6-luna"]?.inputPerMillion ?? -1, 0.10, accuracy: 0.0001)
        XCTAssertEqual(reloadedRates["gpt-6-luna"]?.outputPerMillion ?? -1, 0.25, accuracy: 0.0001)
        let rawRates = try JSONSerialization.jsonObject(with: Data(contentsOf: store.ratesURL)) as? [String: Any]
        XCTAssertEqual(rawRates?["currency"] as? String, "USD")

        // 3. Seed `settings.json` with legacy JEV keys and verify unknown keys are preserved
        let initialSettings = """
        {
          "local_decision_model": "d1:3b",
          "service_local_decisions": false,
          "service_api_backend": "remote:typesafe-primary",
          "selected_backend": "remote:typesafe-primary"
        }
        """
        try Data(initialSettings.utf8).write(to: store.settingsURL)

        var settings = store.loadSettings()
        XCTAssertEqual(settings.selectedBackend, "remote:typesafe-primary")
        XCTAssertTrue(settings.decisionCacheEnabled)
        XCTAssertEqual(settings.decisionCacheTTLDays, 14)

        settings.selectedBackend = "superfluid:basecompute/Qwen4-35B-A3B:default-q4"
        settings.superfluidDecisionModel = "basecompute/Qwen4-35B-A3B:default-q4"
        settings.fallbackToRemoteAPI = true
        settings.fallbackRemoteProfileID = "typesafe-primary"
        settings.decisionCacheEnabled = true
        settings.decisionCacheTTLDays = 30
        try store.saveSettings(settings)

        let reloadedSettings = store.loadSettings()
        XCTAssertEqual(reloadedSettings, settings)

        let rawSettings = try JSONSerialization.jsonObject(with: Data(contentsOf: store.settingsURL)) as? [String: Any]
        XCTAssertEqual(rawSettings?["local_decision_model"] as? String, "d1:3b")
        XCTAssertEqual(rawSettings?["service_local_decisions"] as? Bool, false)
        XCTAssertEqual(rawSettings?["service_api_backend"] as? String, "remote:typesafe-primary")
    }

    // MARK: - Metal Memory Headroom & Role Metadata

    func testMetalMemoryHeadroomCalculationAndModelRoleMetadata() {
        let gib: UInt64 = 1024 * 1024 * 1024
        let physical64GB = 64 * gib
        let used20GB = 20 * gib

        // Known size + heuristic size + duplicate deduplication
        let headroom = MetalMemoryHeadroom.calculate(
            physicalMemoryBytes: physical64GB,
            systemUsedBytes: used20GB,
            pinnedModels: [
                "basecompute/Qwen4-35B-A3B:default-q4",
                "basecompute/Qwen4-35B-A3B:default-q4", // duplicate should not double-count
                "LiquidAI/LFM3-1.7B-MLX-8bit"
            ],
            knownModelSizes: [
                "basecompute/Qwen4-35B-A3B:default-q4": 20 * gib
            ]
        )

        XCTAssertEqual(headroom.gpuBudgetGB, 48.0, accuracy: 0.01)
        XCTAssertEqual(headroom.systemUsedGB, 20.0, accuracy: 0.01)
        // 20 GiB * 1.15 = 23 GiB + (~1.7B * 1.08 * 1.15 ~= 1.97 GiB) ~= 24.97 GiB
        XCTAssertGreaterThan(headroom.estimatedPinnedModelsGB, 24.0)
        XCTAssertLessThan(headroom.estimatedPinnedModelsGB, 27.0)
        XCTAssertFalse(headroom.isOverBudget)
        XCTAssertGreaterThan(headroom.availableHeadroomGB, 21.0)

        // Heuristic footprint for 35B q4 without known size should be ~21 GiB
        let est35B = Double(MetalMemoryHeadroom.estimatedModelFootprintBytes(for: "Qwen4-35B-A3B-Q4_K_M")) / Double(gib)
        XCTAssertGreaterThan(est35B, 18.0)
        XCTAssertLessThan(est35B, 26.0)

        // Over-budget detection
        let over = MetalMemoryHeadroom.calculate(
            physicalMemoryBytes: 32 * gib,
            systemUsedBytes: 10 * gib,
            pinnedModels: ["huge-model"],
            knownModelSizes: ["huge-model": 30 * gib]
        )
        XCTAssertEqual(over.gpuBudgetGB, 24.0, accuracy: 0.01)
        XCTAssertTrue(over.isOverBudget)
        XCTAssertEqual(over.availableHeadroomBytes, 0)

        // Role metadata invariants
        XCTAssertEqual(ModelRole.allCases.count, 6)
        XCTAssertTrue(ModelRole.inference.isPhase1Native)
        XCTAssertTrue(ModelRole.decisions.isPhase1Native)
        XCTAssertTrue(ModelRole.vision.isPhase1Native)
        XCTAssertTrue(ModelRole.stt.isPhase1Native)
        XCTAssertFalse(ModelRole.tts.isPhase1Native)
        XCTAssertFalse(ModelRole.image.isPhase1Native)
        XCTAssertEqual(ModelRole.inference.defaultResidency, .pinned)
        XCTAssertEqual(ModelRole.decisions.defaultResidency, .pinned)
        XCTAssertEqual(ModelRole.vision.defaultResidency, .onDemand)
        XCTAssertEqual(ModelRole.stt.defaultResidency, .onDemand)
    }

    func testJevGatewayProviderParsingPrefersBackendIDAndNormalizesRemotePrefix() throws {
        let json = """
        {
          "selected_backend": "remote:ts-fallback",
          "providers": [
            {
              "id": "ts-fallback",
              "backend_id": "remote:ts-fallback",
              "kind": "remote",
              "available": true,
              "name": "TypeSafe Fallback",
              "model": "jev-latest"
            },
            {
              "id": "legacy-remote-no-backend-id",
              "kind": "remote",
              "available": true,
              "name": "Legacy Remote Row"
            },
            {
              "id": "superfluid:basecompute/Qwen4-35B-A3B:default-q4",
              "backend_id": "superfluid:basecompute/Qwen4-35B-A3B:default-q4",
              "kind": "superfluid",
              "available": true,
              "name": "Qwen4 Local"
            },
            {
              "id": "ollama:d1:3b",
              "kind": "legacy",
              "available": true,
              "name": "Ollama D1"
            }
          ]
        }
        """

        let providers = try JevGatewayClient.parseProviders(from: Data(json.utf8))
        XCTAssertEqual(providers.count, 4)
        XCTAssertEqual(providers[0].id, "remote:ts-fallback")
        XCTAssertEqual(providers[0].kind, "remote")
        XCTAssertEqual(providers[1].id, "remote:legacy-remote-no-backend-id")
        XCTAssertEqual(providers[1].kind, "remote")
        XCTAssertEqual(providers[2].id, "superfluid:basecompute/Qwen4-35B-A3B:default-q4")
        XCTAssertEqual(providers[2].kind, "superfluid")
        XCTAssertEqual(providers[3].id, "ollama:d1:3b")
        XCTAssertEqual(providers[3].kind, "legacy")
    }
}
