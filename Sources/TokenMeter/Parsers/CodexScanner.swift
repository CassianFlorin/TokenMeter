import Foundation

final class CodexScanner {
    private struct FileFingerprint: Codable, Equatable {
        let mtime: TimeInterval
        let size: UInt64
    }

    private struct CacheEntry: Codable {
        let fingerprint: FileFingerprint
        let records: [UsageRecord]
    }

    private var cache: [String: CacheEntry] = [:]
    private let cacheURL: URL
    private let tokenNeedle = Data("\"token_count\"".utf8)
    private let turnNeedle = Data("\"turn_context\"".utf8)

    init() {
        self.cacheURL = PricingCatalog.configDirectory.appendingPathComponent("cache-codex-v1.json")
        if let data = try? Data(contentsOf: cacheURL),
           let decoded = try? JSONDecoder().decode([String: CacheEntry].self, from: data) {
            self.cache = decoded
        }
    }

    func scan() -> (records: [UsageRecord], fileCount: Int) {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        let roots = [
            home.appendingPathComponent(".codex/sessions"),
            home.appendingPathComponent(".codex/archived_sessions")
        ]

        var jsonlFiles: [URL] = []
        for root in roots {
            guard fm.fileExists(atPath: root.path) else { continue }
            if let enumerator = fm.enumerator(
                at: root,
                includingPropertiesForKeys: [.isRegularFileKey, .contentModificationDateKey, .fileSizeKey],
                options: [.skipsHiddenFiles]
            ) {
                for case let fileURL as URL in enumerator {
                    if fileURL.pathExtension == "jsonl" {
                        jsonlFiles.append(fileURL)
                    }
                }
            }
        }

        var activePaths = Set<String>()
        var allRecords: [UsageRecord] = []
        var cacheDirty = false

        let isoWithFrac = ISO8601DateFormatter()
        isoWithFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let isoPlain = ISO8601DateFormatter()
        isoPlain.formatOptions = [.withInternetDateTime]

        for fileURL in jsonlFiles {
            let path = fileURL.path
            activePaths.insert(path)

            guard let values = try? fileURL.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey]) else {
                continue
            }
            let mtime = values.contentModificationDate?.timeIntervalSince1970 ?? 0
            let size = UInt64(values.fileSize ?? 0)
            let fp = FileFingerprint(mtime: mtime, size: size)

            if let cached = cache[path], cached.fingerprint == fp {
                allRecords.append(contentsOf: cached.records)
                continue
            }

            let parsed = parseFile(
                at: fileURL,
                fallbackDate: Date(timeIntervalSince1970: mtime),
                isoWithFrac: isoWithFrac,
                isoPlain: isoPlain
            )
            cache[path] = CacheEntry(fingerprint: fp, records: parsed)
            cacheDirty = true
            allRecords.append(contentsOf: parsed)
        }

        let beforeCount = cache.count
        cache = cache.filter { activePaths.contains($0.key) }
        if cacheDirty || cache.count != beforeCount {
            saveCache()
        }
        return (allRecords, jsonlFiles.count)
    }

    private func saveCache() {
        try? FileManager.default.createDirectory(at: PricingCatalog.configDirectory, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(cache) {
            try? data.write(to: cacheURL, options: .atomic)
        }
    }

    private func parseFile(
        at url: URL,
        fallbackDate: Date,
        isoWithFrac: ISO8601DateFormatter,
        isoPlain: ISO8601DateFormatter
    ) -> [UsageRecord] {
        var currentModel = "codex-unknown"
        var prevTotalSignature: (Int64, Int64, Int64, Int64)?
        var records: [UsageRecord] = []

        // Codex token_count and turn_context lines are compact (< 256 KB); skip giant base64/tool lines
        FastLineScanner.forEachMatchingLine(at: url, needles: [tokenNeedle, turnNeedle], maxLineBytes: 262_144) { lineData in
            guard let obj = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
                  let type = obj["type"] as? String,
                  let payload = obj["payload"] as? [String: Any] else {
                return
            }

            if type == "turn_context", let model = payload["model"] as? String, !model.isEmpty {
                currentModel = model
                return
            }

            guard type == "event_msg",
                  (payload["type"] as? String) == "token_count",
                  let info = payload["info"] as? [String: Any] else {
                return
            }

            if let totalUsage = info["total_token_usage"] as? [String: Any] {
                let sig = (
                    int64Value(totalUsage["input_tokens"]),
                    int64Value(totalUsage["cached_input_tokens"]),
                    int64Value(totalUsage["output_tokens"]),
                    int64Value(totalUsage["total_tokens"])
                )
                if let prev = prevTotalSignature, prev == sig {
                    return
                }
                prevTotalSignature = sig
            }

            guard let lastUsage = info["last_token_usage"] as? [String: Any] else { return }

            let rawInput = int64Value(lastUsage["input_tokens"])
            let cacheRead = int64Value(lastUsage["cached_input_tokens"])
            let cacheWrite = int64Value(lastUsage["cache_write_input_tokens"])
            let outputTokens = int64Value(lastUsage["output_tokens"])
            let thinkingTokens = int64Value(lastUsage["reasoning_output_tokens"])

            let uncachedInput = max(0, rawInput - cacheRead)
            guard (uncachedInput + cacheRead + cacheWrite + outputTokens) > 0 else { return }

            let timestamp: Date
            if let tsStr = obj["timestamp"] as? String,
               let parsed = isoWithFrac.date(from: tsStr) ?? isoPlain.date(from: tsStr) {
                timestamp = parsed
            } else {
                timestamp = fallbackDate
            }

            records.append(UsageRecord(
                timestamp: timestamp,
                source: .codex,
                model: currentModel,
                inputTokens: uncachedInput,
                cacheReadTokens: cacheRead,
                cacheWriteTokens: cacheWrite,
                outputTokens: outputTokens,
                thinkingTokens: thinkingTokens
            ))
        }

        return records
    }

    private func int64Value(_ any: Any?) -> Int64 {
        if let n = any as? NSNumber { return max(0, n.int64Value) }
        return 0
    }
}
