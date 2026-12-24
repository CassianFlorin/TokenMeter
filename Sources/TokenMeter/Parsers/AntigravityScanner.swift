import Foundation
import SQLite3

final class AntigravityScanner {
    private struct FileFingerprint: Codable, Equatable {
        let dbMtime: TimeInterval
        let dbSize: UInt64
        let walMtime: TimeInterval
        let walSize: UInt64
    }

    private struct CacheEntry: Codable {
        let fingerprint: FileFingerprint
        let records: [UsageRecord]
    }

    private var cache: [String: CacheEntry] = [:]
    private let cacheURL: URL

    init() {
        self.cacheURL = PricingCatalog.configDirectory.appendingPathComponent("cache-agy-v1.json")
        if let data = try? Data(contentsOf: cacheURL),
           let decoded = try? JSONDecoder().decode([String: CacheEntry].self, from: data) {
            self.cache = decoded
        }
    }

    func scan() -> (records: [UsageRecord], nativeCount: Int, orcaCount: Int) {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser

        var targets: [(url: URL, source: UsageSource)] = []

        // 1. Standard Antigravity roots under ~/.gemini/
        let nativeRoots = [
            home.appendingPathComponent(".gemini/antigravity/conversations"),
            home.appendingPathComponent(".gemini/antigravity-cli/conversations"),
            home.appendingPathComponent(".gemini/antigravity-acp/conversations")
        ]
        var nativeCount = 0
        for root in nativeRoots {
            for dbURL in dbFiles(in: root) {
                targets.append((dbURL, .antigravityNative))
                nativeCount += 1
            }
        }

        // 2. Dynamic Orca sessions under ~/Library/Application Support/orca/agy-sessions/*/conversations/*.db
        let orcaSessionsRoot = home.appendingPathComponent("Library/Application Support/orca/agy-sessions")
        var orcaCount = 0
        if let sessionDirs = try? fm.contentsOfDirectory(
            at: orcaSessionsRoot,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) {
            for dir in sessionDirs {
                let convDir = dir.appendingPathComponent("conversations")
                for dbURL in dbFiles(in: convDir) {
                    targets.append((dbURL, .antigravityOrca))
                    orcaCount += 1
                }
            }
        }

        var activePaths = Set<String>()
        var allRecords: [UsageRecord] = []
        var cacheDirty = false

        for target in targets {
            let path = target.url.path
            activePaths.insert(path)

            guard let fp = fingerprint(for: target.url) else { continue }
            if let cached = cache[path], cached.fingerprint == fp {
                allRecords.append(contentsOf: cached.records)
                continue
            }

            let parsed = parseConversationDB(at: target.url, source: target.source, fallbackDate: Date(timeIntervalSince1970: max(fp.dbMtime, fp.walMtime)))
            cache[path] = CacheEntry(fingerprint: fp, records: parsed)
            cacheDirty = true
            allRecords.append(contentsOf: parsed)
        }

        // Evict removed files
        let beforeCount = cache.count
        cache = cache.filter { activePaths.contains($0.key) }
        if cacheDirty || cache.count != beforeCount {
            try? FileManager.default.createDirectory(at: PricingCatalog.configDirectory, withIntermediateDirectories: true)
            if let data = try? JSONEncoder().encode(cache) {
                try? data.write(to: cacheURL, options: .atomic)
            }
        }

        return (allRecords, nativeCount, orcaCount)
    }

    private func dbFiles(in dir: URL) -> [URL] {
        guard let items = try? FileManager.default.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        return items.filter { $0.pathExtension == "db" }
    }

    private func fingerprint(for dbURL: URL) -> FileFingerprint? {
        let fm = FileManager.default
        guard let attrs = try? fm.attributesOfItem(atPath: dbURL.path) else { return nil }
        let dbMtime = (attrs[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        let dbSize = (attrs[.size] as? NSNumber)?.uint64Value ?? 0

        let walPath = dbURL.path + "-wal"
        var walMtime: TimeInterval = 0
        var walSize: UInt64 = 0
        if let walAttrs = try? fm.attributesOfItem(atPath: walPath) {
            walMtime = (walAttrs[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
            walSize = (walAttrs[.size] as? NSNumber)?.uint64Value ?? 0
        }

        return FileFingerprint(dbMtime: dbMtime, dbSize: dbSize, walMtime: walMtime, walSize: walSize)
    }

    private func parseConversationDB(at url: URL, source: UsageSource, fallbackDate: Date) -> [UsageRecord] {
        // Check if a non-empty WAL exists (active session); if not, immutable=1 avoids
        // SQLITE_READONLY_CANTINIT on WAL-mode DBs without an existing -shm file and avoids creating sidecar files.
        let walPath = url.path + "-wal"
        let walSize = (try? FileManager.default.attributesOfItem(atPath: walPath)[.size] as? NSNumber)?.uint64Value ?? 0

        let encodedPath = url.path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? url.path
        let primaryURI = walSize > 0
            ? "file:\(encodedPath)?mode=ro"
            : "file:\(encodedPath)?mode=ro&immutable=1"

        if let recs = queryConversationDB(uri: primaryURI, source: source, fallbackDate: fallbackDate) {
            return recs
        }
        // Fallback to immutable=1 if active WAL failed read-only shm init
        if walSize > 0, let recs = queryConversationDB(uri: "file:\(encodedPath)?mode=ro&immutable=1", source: source, fallbackDate: fallbackDate) {
            return recs
        }
        return []
    }

    private func queryConversationDB(uri: String, source: UsageSource, fallbackDate: Date) -> [UsageRecord]? {
        var db: OpaquePointer?
        let flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_URI
        guard sqlite3_open_v2(uri, &db, flags, nil) == SQLITE_OK, let db else {
            if let db { sqlite3_close(db) }
            return nil
        }
        defer { sqlite3_close(db) }
        sqlite3_busy_timeout(db, 1500)

        // 1. Load step timestamps (step idx -> unix seconds)
        var stepTimestamps: [Int: TimeInterval] = [:]
        var sortedStepIndices: [Int] = []
        var stepStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT idx, metadata FROM steps WHERE metadata IS NOT NULL ORDER BY idx", -1, &stepStmt, nil) == SQLITE_OK,
           let stepStmt {
            defer { sqlite3_finalize(stepStmt) }
            while sqlite3_step(stepStmt) == SQLITE_ROW {
                let idx = Int(sqlite3_column_int(stepStmt, 0))
                if let ptr = sqlite3_column_blob(stepStmt, 1) {
                    let len = Int(sqlite3_column_bytes(stepStmt, 1))
                    if len > 0 {
                        let data = Data(bytes: ptr, count: len)
                        if let ts = extractStepTimestamp(from: data) {
                            stepTimestamps[idx] = ts
                            sortedStepIndices.append(idx)
                        }
                    }
                }
            }
        }

        // 2. Parse gen_metadata rows
        var records: [UsageRecord] = []
        var genStmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, "SELECT idx, data FROM gen_metadata WHERE data IS NOT NULL ORDER BY idx", -1, &genStmt, nil) == SQLITE_OK,
              let genStmt else {
            return nil
        }
        defer { sqlite3_finalize(genStmt) }
        while sqlite3_step(genStmt) == SQLITE_ROW {
            guard let ptr = sqlite3_column_blob(genStmt, 1) else { continue }
            let len = Int(sqlite3_column_bytes(genStmt, 1))
            guard len > 0 else { continue }
            let data = Data(bytes: ptr, count: len)

            if let rec = parseGenMetadata(
                data: data,
                source: source,
                stepTimestamps: stepTimestamps,
                sortedStepIndices: sortedStepIndices,
                fallbackDate: fallbackDate
            ) {
                records.append(rec)
            }
        }

        return records
    }

    private func extractStepTimestamp(from data: Data) -> TimeInterval? {
        for field in ProtobufReader.parseFields(from: data) {
            if field.number == 1, case .bytes(let tsBytes) = field.value {
                for tsField in ProtobufReader.parseFields(from: tsBytes) {
                    if tsField.number == 1, case .varint(let seconds) = tsField.value {
                        if seconds > 1_600_000_000 && seconds < 2_500_000_000 {
                            return TimeInterval(seconds)
                        }
                    }
                }
            }
        }
        return nil
    }

    private func parseGenMetadata(
        data: Data,
        source: UsageSource,
        stepTimestamps: [Int: TimeInterval],
        sortedStepIndices: [Int],
        fallbackDate: Date
    ) -> UsageRecord? {
        let topFields = ProtobufReader.parseFields(from: data)
        guard let innerData = topFields.first(where: { $0.number == 1 }).flatMap({ field -> Data? in
            if case .bytes(let d) = field.value { return d }
            return nil
        }) else {
            return nil
        }

        let fields = ProtobufReader.parseFields(from: innerData)

        var modelID: String?
        var modelDisplay: String?
        var usageData: Data?
        var lastStepIndex: Int?

        for field in fields {
            switch field.number {
            case 4:
                if case .bytes(let d) = field.value {
                    usageData = d
                }
            case 19:
                if case .bytes(let d) = field.value, let s = String(data: d, encoding: .utf8), !s.isEmpty {
                    modelID = s
                }
            case 20:
                if case .bytes(let kvBytes) = field.value {
                    var k: String?
                    var v: String?
                    for kvField in ProtobufReader.parseFields(from: kvBytes) {
                        if kvField.number == 1, case .bytes(let d) = kvField.value {
                            k = String(data: d, encoding: .utf8)
                        } else if kvField.number == 2, case .bytes(let d) = kvField.value {
                            v = String(data: d, encoding: .utf8)
                        }
                    }
                    if k == "last_step_index", let v, let stepIdx = Int(v) {
                        lastStepIndex = stepIdx
                    }
                }
            case 21:
                if case .bytes(let d) = field.value, let s = String(data: d, encoding: .utf8), !s.isEmpty {
                    modelDisplay = s
                }
            default:
                break
            }
        }

        guard let usageData else { return nil }

        var inputTokens: Int64 = 0
        var outputTokens: Int64 = 0
        var cacheWriteTokens: Int64 = 0
        var cacheReadTokens: Int64 = 0
        var thinkingTokens: Int64 = 0
        var visibleOutputTokens: Int64 = 0

        for uField in ProtobufReader.parseFields(from: usageData) {
            guard case .varint(let val) = uField.value else { continue }
            let count = Int64(bitPattern: val)
            guard count >= 0 else { continue }
            switch uField.number {
            case 2: inputTokens = count
            case 3: outputTokens = count
            case 4: cacheWriteTokens = count
            case 5: cacheReadTokens = count
            case 9: thinkingTokens = count
            case 10: visibleOutputTokens = count
            default: break
            }
        }

        if outputTokens == 0 && (thinkingTokens > 0 || visibleOutputTokens > 0) {
            outputTokens = thinkingTokens + visibleOutputTokens
        }

        guard (inputTokens + cacheReadTokens + cacheWriteTokens + outputTokens) > 0 else {
            return nil
        }

        let resolvedDate: Date
        if let stepIdx = lastStepIndex {
            if let ts = stepTimestamps[stepIdx] {
                resolvedDate = Date(timeIntervalSince1970: ts)
            } else if let nearest = nearestTimestamp(for: stepIdx, sortedIndices: sortedStepIndices, map: stepTimestamps) {
                resolvedDate = Date(timeIntervalSince1970: nearest)
            } else {
                resolvedDate = fallbackDate
            }
        } else if let firstIdx = sortedStepIndices.last, let ts = stepTimestamps[firstIdx] {
            resolvedDate = Date(timeIntervalSince1970: ts)
        } else {
            resolvedDate = fallbackDate
        }

        let finalModel = modelID ?? normalizeDisplayToModel(modelDisplay) ?? "antigravity-unknown"

        return UsageRecord(
            timestamp: resolvedDate,
            source: source,
            model: finalModel,
            inputTokens: inputTokens,
            cacheReadTokens: cacheReadTokens,
            cacheWriteTokens: cacheWriteTokens,
            outputTokens: outputTokens,
            thinkingTokens: thinkingTokens
        )
    }

    private func nearestTimestamp(for stepIdx: Int, sortedIndices: [Int], map: [Int: TimeInterval]) -> TimeInterval? {
        guard !sortedIndices.isEmpty else { return nil }
        var bestIdx = sortedIndices[0]
        var bestDist = abs(stepIdx - bestIdx)
        for candidate in sortedIndices {
            let dist = abs(stepIdx - candidate)
            if dist <= bestDist {
                bestDist = dist
                bestIdx = candidate
            } else if candidate > stepIdx {
                break
            }
        }
        return map[bestIdx]
    }

    private func normalizeDisplayToModel(_ display: String?) -> String? {
        guard let display = display?.lowercased(), !display.isEmpty else { return nil }
        if display.contains("neon") { return "gemini-4-neon" }
        if display.contains("carbon") { return "gemini-4-carbon" }
        if display.contains("hydrogen") { return "gemini-4-hydrogen" }
        if display.contains("helium") { return "gemini-4-helium" }
        return display
    }
}
