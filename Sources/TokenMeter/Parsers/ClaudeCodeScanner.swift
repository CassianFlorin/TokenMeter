import Foundation

final class ClaudeCodeScanner {
    private struct FileFingerprint: Codable, Equatable {
        let mtime: TimeInterval
        let size: UInt64
    }

    private struct DeduplicatedEntry: Codable {
        let key: String
        let record: UsageRecord
    }

    private struct CacheEntry: Codable {
        let fingerprint: FileFingerprint
        let entries: [DeduplicatedEntry]
    }

    private var cache: [String: CacheEntry] = [:]
    private let cacheURL: URL
    private let usageNeedle = Data("\"usage\"".utf8)

    init() {
        self.cacheURL = PricingCatalog.configDirectory.appendingPathComponent("cache-claude-v1.json")
        if let data = try? Data(contentsOf: cacheURL),
           let decoded = try? JSONDecoder().decode([String: CacheEntry].self, from: data) {
            self.cache = decoded
        }
    }

    func scan() -> (records: [UsageRecord], fileCount: Int) {
        let fm = FileManager.default
        let projectsRoot = fm.homeDirectoryForCurrentUser.appendingPathComponent(".claude/projects")
        guard fm.fileExists(atPath: projectsRoot.path) else { return ([], 0) }

        var jsonlFiles: [URL] = []
        if let enumerator = fm.enumerator(
            at: projectsRoot,
            includingPropertiesForKeys: [.isRegularFileKey, .contentModificationDateKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) {
            for case let fileURL as URL in enumerator {
                if fileURL.pathExtension == "jsonl" {
                    jsonlFiles.append(fileURL)
                }
            }
        }

        var activePaths = Set<String>()
        var mergedByKey: [String: UsageRecord] = [:]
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

            let fileEntries: [DeduplicatedEntry]
            if let cached = cache[path], cached.fingerprint == fp {
                fileEntries = cached.entries
            } else {
                fileEntries = parseFile(
                    at: fileURL,
                    fallbackDate: Date(timeIntervalSince1970: mtime),
                    isoWithFrac: isoWithFrac,
                    isoPlain: isoPlain
                )
                cache[path] = CacheEntry(fingerprint: fp, entries: fileEntries)
                cacheDirty = true
            }

            for entry in fileEntries {
                if let existing = mergedByKey[entry.key] {
                    if entry.record.outputTokens >= existing.outputTokens {
                        mergedByKey[entry.key] = entry.record
                    }
                } else {
                    mergedByKey[entry.key] = entry.record
                }
            }
        }

        let beforeCount = cache.count
        cache = cache.filter { activePaths.contains($0.key) }
        if cacheDirty || cache.count != beforeCount {
            saveCache()
        }
        return (Array(mergedByKey.values), jsonlFiles.count)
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
    ) -> [DeduplicatedEntry] {
        var localMap: [String: UsageRecord] = [:]
        var fallbackCounter = 0

        FastLineScanner.forEachMatchingLine(at: url, needles: [usageNeedle], maxLineBytes: nil) { lineData in
            guard let obj = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
                  let message = obj["message"] as? [String: Any],
                  let usage = message["usage"] as? [String: Any] else {
                return
            }

            let model = (message["model"] as? String) ?? "claude-unknown"
            if model == "<synthetic>" { return }

            let inputTokens = int64Value(usage["input_tokens"])
            let cacheRead = int64Value(usage["cache_read_input_tokens"])
            let cacheWrite = int64Value(usage["cache_creation_input_tokens"])
            let outputTokens = int64Value(usage["output_tokens"])
            let thinkingTokens: Int64
            if let details = usage["output_tokens_details"] as? [String: Any] {
                thinkingTokens = int64Value(details["thinking_tokens"])
            } else {
                thinkingTokens = 0
            }

            guard (inputTokens + cacheRead + cacheWrite + outputTokens) > 0 else { return }

            let timestamp: Date
            if let tsStr = obj["timestamp"] as? String,
               let parsed = isoWithFrac.date(from: tsStr) ?? isoPlain.date(from: tsStr) {
                timestamp = parsed
            } else {
                timestamp = fallbackDate
            }

            let msgId = message["id"] as? String
            let reqId = obj["requestId"] as? String
            let dedupKey: String
            if let msgId, !msgId.isEmpty {
                dedupKey = "\(msgId)|\(reqId ?? "")"
            } else {
                fallbackCounter += 1
                dedupKey = "\(url.lastPathComponent)#\(fallbackCounter)"
            }

            let record = UsageRecord(
                timestamp: timestamp,
                source: .claudeCode,
                model: model,
                inputTokens: inputTokens,
                cacheReadTokens: cacheRead,
                cacheWriteTokens: cacheWrite,
                outputTokens: outputTokens,
                thinkingTokens: thinkingTokens
            )

            if let existing = localMap[dedupKey] {
                if record.outputTokens >= existing.outputTokens {
                    localMap[dedupKey] = record
                }
            } else {
                localMap[dedupKey] = record
            }
        }

        return localMap.map { DeduplicatedEntry(key: $0.key, record: $0.value) }
    }

    private func int64Value(_ any: Any?) -> Int64 {
        if let n = any as? NSNumber { return max(0, n.int64Value) }
        return 0
    }
}
