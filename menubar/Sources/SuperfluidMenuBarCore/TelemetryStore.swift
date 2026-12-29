import Foundation
import SQLite3

private let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public final class TelemetryStore: @unchecked Sendable {
    public let databaseURL: URL
    private let lock = NSLock()
    private var db: OpaquePointer?
    private var lastPruneDate: Date = .distantPast

    public static var defaultDatabaseURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Superfluid Menu Bar/telemetry.sqlite3")
    }

    public init(databaseURL: URL = TelemetryStore.defaultDatabaseURL) {
        self.databaseURL = databaseURL
        openIfNeeded()
    }

    deinit {
        lock.lock()
        if let db {
            sqlite3_close_v2(db)
            self.db = nil
        }
        lock.unlock()
    }

    private func openIfNeeded() {
        lock.lock()
        defer { lock.unlock() }
        guard db == nil else { return }

        do {
            try FileManager.default.createDirectory(
                at: databaseURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
        } catch {
            return
        }

        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        guard sqlite3_open_v2(databaseURL.path, &handle, flags, nil) == SQLITE_OK, let handle else {
            if let handle { sqlite3_close_v2(handle) }
            return
        }
        db = handle
        sqlite3_busy_timeout(handle, 2_000)

        let schema = """
        PRAGMA journal_mode=WAL;
        PRAGMA synchronous=NORMAL;
        CREATE TABLE IF NOT EXISTS telemetry_samples (
            ts REAL PRIMARY KEY,
            sys_used_pct REAL NOT NULL,
            sys_used_gb REAL NOT NULL,
            sys_total_gb REAL NOT NULL,
            pressure_level INTEGER NOT NULL,
            worker_rss_gb REAL NOT NULL,
            kv_used INTEGER NOT NULL,
            kv_total INTEGER NOT NULL,
            kv_pct REAL NOT NULL,
            prefill_tok_s REAL NOT NULL,
            decode_tok_s REAL NOT NULL,
            ttft_ms REAL NOT NULL,
            prefill_tokens_total REAL NOT NULL,
            decode_tokens_total REAL NOT NULL,
            warm_prefix_tokens_total REAL NOT NULL,
            cold_admissions_total REAL NOT NULL,
            os_pressure_events_total REAL NOT NULL,
            pressure_evictions_total REAL NOT NULL,
            model_name TEXT NOT NULL
        );
        CREATE INDEX IF NOT EXISTS idx_telemetry_ts ON telemetry_samples(ts);
        """
        sqlite3_exec(handle, schema, nil, nil, nil)
    }

    public func record(_ sample: TelemetrySample) {
        openIfNeeded()
        lock.lock()
        defer { lock.unlock() }
        guard let db else { return }

        let sql = """
        INSERT OR REPLACE INTO telemetry_samples (
            ts, sys_used_pct, sys_used_gb, sys_total_gb, pressure_level,
            worker_rss_gb, kv_used, kv_total, kv_pct, prefill_tok_s,
            decode_tok_s, ttft_ms, prefill_tokens_total, decode_tokens_total,
            warm_prefix_tokens_total, cold_admissions_total,
            os_pressure_events_total, pressure_evictions_total, model_name
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else { return }
        defer { sqlite3_finalize(stmt) }

        sqlite3_bind_double(stmt, 1, sample.timestamp.timeIntervalSince1970)
        sqlite3_bind_double(stmt, 2, sample.systemUsedPercent)
        sqlite3_bind_double(stmt, 3, sample.systemUsedGB)
        sqlite3_bind_double(stmt, 4, sample.systemTotalGB)
        sqlite3_bind_int(stmt, 5, Int32(sample.pressureLevel.rawValue))
        sqlite3_bind_double(stmt, 6, sample.workerRSSGB)
        sqlite3_bind_int64(stmt, 7, Int64(sample.kvPoolUsed))
        sqlite3_bind_int64(stmt, 8, Int64(sample.kvPoolTotal))
        sqlite3_bind_double(stmt, 9, sample.kvOccupancyPercent)
        sqlite3_bind_double(stmt, 10, sample.prefillTokS)
        sqlite3_bind_double(stmt, 11, sample.decodeTokS)
        sqlite3_bind_double(stmt, 12, sample.ttftMs)
        sqlite3_bind_double(stmt, 13, sample.prefillTokensTotal)
        sqlite3_bind_double(stmt, 14, sample.decodeTokensTotal)
        sqlite3_bind_double(stmt, 15, sample.warmPrefixTokensTotal)
        sqlite3_bind_double(stmt, 16, sample.coldAdmissionsTotal)
        sqlite3_bind_double(stmt, 17, sample.osPressureEventsTotal)
        sqlite3_bind_double(stmt, 18, sample.pressureEvictionsTotal)
        sqlite3_bind_text(stmt, 19, sample.modelName, -1, sqliteTransient)

        sqlite3_step(stmt)

        // Prune rows older than 48 hours once every 5 minutes.
        if sample.timestamp.timeIntervalSince(lastPruneDate) > 300 {
            lastPruneDate = sample.timestamp
            let cutoff = sample.timestamp.addingTimeInterval(-48 * 3600).timeIntervalSince1970
            var delStmt: OpaquePointer?
            if sqlite3_prepare_v2(db, "DELETE FROM telemetry_samples WHERE ts < ?;", -1, &delStmt, nil) == SQLITE_OK, let delStmt {
                sqlite3_bind_double(delStmt, 1, cutoff)
                sqlite3_step(delStmt)
                sqlite3_finalize(delStmt)
            }
        }
    }

    public func samples(
        since startDate: Date,
        until endDate: Date = Date(),
        maxPoints: Int = 600
    ) -> [TelemetrySample] {
        openIfNeeded()
        lock.lock()
        defer { lock.unlock() }
        guard let db else { return [] }

        let sql = """
        SELECT ts, sys_used_pct, sys_used_gb, sys_total_gb, pressure_level,
               worker_rss_gb, kv_used, kv_total, kv_pct, prefill_tok_s,
               decode_tok_s, ttft_ms, prefill_tokens_total, decode_tokens_total,
               warm_prefix_tokens_total, cold_admissions_total,
               os_pressure_events_total, pressure_evictions_total, model_name
        FROM telemetry_samples
        WHERE ts BETWEEN ? AND ?
        ORDER BY ts ASC;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else { return [] }
        defer { sqlite3_finalize(stmt) }

        sqlite3_bind_double(stmt, 1, startDate.timeIntervalSince1970)
        sqlite3_bind_double(stmt, 2, endDate.timeIntervalSince1970)

        var rows: [TelemetrySample] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            let modelName: String
            if let cStr = sqlite3_column_text(stmt, 18) {
                modelName = String(cString: cStr)
            } else {
                modelName = ""
            }
            let sample = TelemetrySample(
                timestamp: Date(timeIntervalSince1970: sqlite3_column_double(stmt, 0)),
                systemUsedPercent: sqlite3_column_double(stmt, 1),
                systemUsedGB: sqlite3_column_double(stmt, 2),
                systemTotalGB: sqlite3_column_double(stmt, 3),
                pressureLevel: MemoryPressureLevel(rawKernelValue: sqlite3_column_int(stmt, 4)),
                workerRSSGB: sqlite3_column_double(stmt, 5),
                kvPoolUsed: Int(sqlite3_column_int64(stmt, 6)),
                kvPoolTotal: Int(sqlite3_column_int64(stmt, 7)),
                kvOccupancyPercent: sqlite3_column_double(stmt, 8),
                prefillTokS: sqlite3_column_double(stmt, 9),
                decodeTokS: sqlite3_column_double(stmt, 10),
                ttftMs: sqlite3_column_double(stmt, 11),
                prefillTokensTotal: sqlite3_column_double(stmt, 12),
                decodeTokensTotal: sqlite3_column_double(stmt, 13),
                warmPrefixTokensTotal: sqlite3_column_double(stmt, 14),
                coldAdmissionsTotal: sqlite3_column_double(stmt, 15),
                osPressureEventsTotal: sqlite3_column_double(stmt, 16),
                pressureEvictionsTotal: sqlite3_column_double(stmt, 17),
                modelName: modelName
            )
            rows.append(sample)
        }

        guard maxPoints > 0, rows.count > maxPoints else { return rows }
        // Evenly downsample while preserving first, last, and local peaks.
        let stride = Double(rows.count - 1) / Double(maxPoints - 1)
        var sampled: [TelemetrySample] = []
        sampled.reserveCapacity(maxPoints)
        for i in 0..<maxPoints {
            let index = min(rows.count - 1, Int((Double(i) * stride).rounded()))
            sampled.append(rows[index])
        }
        return sampled
    }

    public func pulseSnapshot(
        windowSeconds: TimeInterval = 12 * 3600,
        bucketCount: Int = 72,
        now: Date = Date()
    ) -> TokenPulseSnapshot {
        let start = now.addingTimeInterval(-windowSeconds)
        // Fetch slightly earlier than window start so the first counter delta inside the window is accurate.
        let allSamples = samples(since: start.addingTimeInterval(-60), until: now, maxPoints: 0)
        let bucketDuration = windowSeconds / Double(max(1, bucketCount))

        var warm = [Double](repeating: 0, count: bucketCount)
        var cold = [Double](repeating: 0, count: bucketCount)
        var decoded = [Double](repeating: 0, count: bucketCount)

        if allSamples.count >= 2 {
            for idx in 1..<allSamples.count {
                let prev = allSamples[idx - 1]
                let curr = allSamples[idx]
                guard curr.timestamp >= start else { continue }

                // Handle server restarts cleanly: if counters reset downwards, treat current value as fresh delta.
                let dWarm = curr.warmPrefixTokensTotal >= prev.warmPrefixTokensTotal
                    ? (curr.warmPrefixTokensTotal - prev.warmPrefixTokensTotal)
                    : curr.warmPrefixTokensTotal
                let dCold = curr.prefillTokensTotal >= prev.prefillTokensTotal
                    ? (curr.prefillTokensTotal - prev.prefillTokensTotal)
                    : curr.prefillTokensTotal
                let dDecode = curr.decodeTokensTotal >= prev.decodeTokensTotal
                    ? (curr.decodeTokensTotal - prev.decodeTokensTotal)
                    : curr.decodeTokensTotal

                let slot = min(max(Int(curr.timestamp.timeIntervalSince(start) / bucketDuration), 0), bucketCount - 1)
                warm[slot] += max(0, dWarm)
                cold[slot] += max(0, dCold)
                decoded[slot] += max(0, dDecode)
            }
        } else if let single = allSamples.first, single.timestamp >= start {
            // When the app just started and adopted a server that already processed tokens,
            // reflect its existing cumulative tokens cleanly in the current bucket so the pulse isn't misleadingly empty.
            let slot = min(max(Int(single.timestamp.timeIntervalSince(start) / bucketDuration), 0), bucketCount - 1)
            warm[slot] += max(0, single.warmPrefixTokensTotal)
            cold[slot] += max(0, single.prefillTokensTotal)
            decoded[slot] += max(0, single.decodeTokensTotal)
        }

        let buckets: [TokenPulseBucket] = (0..<bucketCount).map { i in
            let bStart = start.addingTimeInterval(Double(i) * bucketDuration)
            let bEnd = bStart.addingTimeInterval(bucketDuration)
            return TokenPulseBucket(
                id: i,
                start: bStart,
                end: bEnd,
                warmPrefixTokens: warm[i],
                coldPrefillTokens: cold[i],
                decodedTokens: decoded[i]
            )
        }

        return TokenPulseSnapshot(
            buckets: buckets,
            windowSeconds: windowSeconds,
            windowEnd: now,
            totalWarmTokens: warm.reduce(0, +),
            totalColdPrefillTokens: cold.reduce(0, +),
            totalDecodedTokens: decoded.reduce(0, +)
        )
    }

    public func sampleCount() -> Int {
        openIfNeeded()
        lock.lock()
        defer { lock.unlock() }
        guard let db else { return 0 }
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, "SELECT COUNT(*) FROM telemetry_samples;", -1, &stmt, nil) == SQLITE_OK, let stmt else {
            return 0
        }
        defer { sqlite3_finalize(stmt) }
        return sqlite3_step(stmt) == SQLITE_ROW ? Int(sqlite3_column_int64(stmt, 0)) : 0
    }
}
