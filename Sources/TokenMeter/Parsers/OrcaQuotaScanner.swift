import Foundation

final class OrcaQuotaScanner {
    private static let supportedProviders: Set<String> = ["antigravity", "codex", "claude"]

    func scan() -> [QuotaReading] {
        var bySlot: [String: QuotaReading] = [:]

        // 1. Orca sampled quotas — grouped by (provider, accountId) so we only keep the
        //    most recently active account per provider and never mix secondary accounts' windows.
        for reading in scanOrcaReadings() {
            merge(reading, into: &bySlot)
        }

        // 2. Native Codex session rate_limits (~/.codex/sessions) — authoritative for the
        //    active Codex account and works even without Orca installed.
        for reading in scanCodexNativeRateLimits() {
            merge(reading, into: &bySlot)
        }

        let order = [
            "Antigravity|5h 窗口",
            "Antigravity|周限额",
            "Antigravity|月限额",
            "Codex|5h 窗口",
            "Codex|周限额",
            "Codex|月限额",
            "Claude|5h 窗口",
            "Claude|周限额",
            "Claude|月限额"
        ]

        return bySlot.values
            .filter { !$0.isExpired }
            .sorted { a, b in
                let ia = order.firstIndex(of: a.id) ?? 99
                let ib = order.firstIndex(of: b.id) ?? 99
                if ia != ib { return ia < ib }
                return a.id < b.id
            }
    }

    private func merge(_ reading: QuotaReading, into map: inout [String: QuotaReading]) {
        guard !reading.isExpired else { return }
        if let existing = map[reading.id] {
            if reading.sampledAt >= existing.sampledAt {
                map[reading.id] = reading
            }
        } else {
            map[reading.id] = reading
        }
    }

    // MARK: - Orca Usage Readings

    private func scanOrcaReadings() -> [QuotaReading] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let fileURL = home.appendingPathComponent("Library/Application Support/orca/orca-usage-readings.json")
        guard let data = try? Data(contentsOf: fileURL),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let series = json["series"] as? [String: [String: Any]] else {
            return []
        }

        struct AccountEntry {
            let accountId: String
            let reading: QuotaReading
        }

        // Group non-expired readings by provider -> accountId
        var byProvider: [String: [String: [QuotaReading]]] = [:]

        for (rawKey, payload) in series {
            guard let points = payload["points"] as? [[Any]], let last = points.last, last.count >= 2 else {
                continue
            }
            guard let sampledUnix = (last[0] as? NSNumber)?.doubleValue,
                  let usedPct = (last[1] as? NSNumber)?.doubleValue else {
                continue
            }
            let resetUnix: Double? = last.count >= 3 ? (last[2] as? NSNumber)?.doubleValue : nil
            let windowMinutes: Int? = (payload["windowMinutes"] as? NSNumber)?.intValue

            let parts = rawKey.split(separator: "|").map(String.init)
            guard parts.count >= 4 else { continue }
            let providerRaw = parts[1].lowercased()
            guard Self.supportedProviders.contains(providerRaw) else { continue }
            let accountId = parts[2]
            let windowRaw = parts[3].lowercased()

            let providerLabel = displayProviderLabel(providerRaw)
            let sampledDate = Date(timeIntervalSince1970: sampledUnix)
            let resetDate = resetUnix.map { Date(timeIntervalSince1970: $0) }

            let windowLabel = resolveWindowLabel(
                windowRaw: windowRaw,
                windowMinutes: windowMinutes,
                sampledAt: sampledDate,
                resetAt: resetDate
            )

            let slotKey = "\(providerLabel)|\(windowLabel)"
            let reading = QuotaReading(
                id: slotKey,
                providerLabel: providerLabel,
                windowLabel: windowLabel,
                usedPercent: min(100, max(0, usedPct)),
                sampledAt: sampledDate,
                resetAt: resetDate,
                sourceLabel: "Orca"
            )
            guard !reading.isExpired else { continue }

            byProvider[providerRaw, default: [:]][accountId, default: []].append(reading)
        }

        // For each provider, select only the single most recently sampled account
        // so secondary/free accounts don't bleed into the active account's quota slots.
        var result: [QuotaReading] = []
        for (_, accounts) in byProvider {
            guard let bestAccount = accounts.max(by: { lhs, rhs in
                let lhsLatest = lhs.value.map(\.sampledAt).max() ?? .distantPast
                let rhsLatest = rhs.value.map(\.sampledAt).max() ?? .distantPast
                return lhsLatest < rhsLatest
            }) else { continue }
            result.append(contentsOf: bestAccount.value)
        }
        return result
    }

    // MARK: - Native Codex Session Rate Limits

    private func scanCodexNativeRateLimits() -> [QuotaReading] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let sessionsRoot = home.appendingPathComponent(".codex/sessions")
        guard let enumerator = FileManager.default.enumerator(
            at: sessionsRoot,
            includingPropertiesForKeys: [.isRegularFileKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var recentFiles: [(url: URL, mtime: Date)] = []
        for case let url as URL in enumerator {
            guard url.pathExtension == "jsonl" else { continue }
            guard let vals = try? url.resourceValues(forKeys: [.isRegularFileKey, .contentModificationDateKey]),
                  vals.isRegularFile == true,
                  let mtime = vals.contentModificationDate else { continue }
            recentFiles.append((url, mtime))
        }

        recentFiles.sort { $0.mtime > $1.mtime }

        // Inspect only the newest 5 sessions (reading tail chunks) for instant execution
        for item in recentFiles.prefix(5) {
            if let readings = extractCodexRateLimits(from: item.url), !readings.isEmpty {
                return readings
            }
        }
        return []
    }

    private func extractCodexRateLimits(from url: URL) -> [QuotaReading]? {
        guard let fh = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? fh.close() }

        let fileSize = (try? fh.seekToEnd()) ?? 0
        let tailBytes: UInt64 = 131_072 // 128 KB tail is plenty for latest token_count event
        let offset = fileSize > tailBytes ? (fileSize - tailBytes) : 0
        try? fh.seek(toOffset: offset)
        guard let data = try? fh.readToEnd(), !data.isEmpty,
              let text = String(data: data, encoding: .utf8) else {
            return nil
        }

        let lines = text.split(separator: "\n", omittingEmptySubsequences: true)
        let isoFrac = ISO8601DateFormatter()
        isoFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let isoBasic = ISO8601DateFormatter()
        isoBasic.formatOptions = [.withInternetDateTime]

        for line in lines.reversed() {
            guard line.contains("\"rate_limits\"") else { continue }
            guard let lineData = line.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
                  let payload = obj["payload"] as? [String: Any],
                  let rateLimits = payload["rate_limits"] as? [String: Any] else {
                continue
            }

            let sampledAt: Date
            if let tsStr = obj["timestamp"] as? String,
               let parsed = isoFrac.date(from: tsStr) ?? isoBasic.date(from: tsStr) {
                sampledAt = parsed
            } else {
                sampledAt = Date()
            }

            var out: [QuotaReading] = []
            for key in ["primary", "secondary"] {
                guard let bucket = rateLimits[key] as? [String: Any],
                      let usedPct = (bucket["used_percent"] as? NSNumber)?.doubleValue else {
                    continue
                }
                let winMin = (bucket["window_minutes"] as? NSNumber)?.intValue
                let resetUnix = (bucket["resets_at"] as? NSNumber)?.doubleValue
                let resetDate = resetUnix.map { Date(timeIntervalSince1970: $0) }

                let windowLabel = resolveWindowLabel(
                    windowRaw: key,
                    windowMinutes: winMin,
                    sampledAt: sampledAt,
                    resetAt: resetDate
                )

                let reading = QuotaReading(
                    id: "Codex|\(windowLabel)",
                    providerLabel: "Codex",
                    windowLabel: windowLabel,
                    usedPercent: min(100, max(0, usedPct)),
                    sampledAt: sampledAt,
                    resetAt: resetDate,
                    sourceLabel: "Codex 日志"
                )
                if !reading.isExpired {
                    out.append(reading)
                }
            }

            if !out.isEmpty {
                return out
            }
        }
        return nil
    }

    // MARK: - Label Inference

    private func displayProviderLabel(_ raw: String) -> String {
        switch raw {
        case "antigravity": return "Antigravity"
        case "codex": return "Codex"
        case "claude": return "Claude"
        default: return raw.capitalized
        }
    }

    private func resolveWindowLabel(
        windowRaw: String,
        windowMinutes: Int?,
        sampledAt: Date,
        resetAt: Date?
    ) -> String {
        // 1. Trust actual reset span first when it contradicts a short label
        //    (e.g. a 30-day billing-cycle quota keyed as "session" must never display as "5h 窗口")
        if let resetAt {
            let spanHours = resetAt.timeIntervalSince(sampledAt) / 3600.0
            if spanHours > 24.0 * 8.0 {
                return "月限额"
            }
            if spanHours > 6.5 {
                return "周限额"
            }
        }

        // 2. Next use explicit windowMinutes when available
        if let winMin = windowMinutes, winMin > 0 {
            if winMin <= 360 {
                return "5h 窗口"
            } else if winMin <= 1440 {
                return "日限额"
            } else if winMin <= 11520 {
                return "周限额"
            } else {
                return "月限额"
            }
        }

        // 3. Fallback to raw window string
        if windowRaw.contains("5h") || windowRaw.contains("session") {
            return "5h 窗口"
        } else if windowRaw.contains("week") {
            return "周限额"
        } else if windowRaw.contains("month") {
            return "月限额"
        } else {
            return windowRaw
        }
    }
}
