import Foundation

final class OrcaQuotaScanner {
    func scan() -> [QuotaReading] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let fileURL = home.appendingPathComponent("Library/Application Support/orca/orca-usage-readings.json")
        guard let data = try? Data(contentsOf: fileURL),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let series = json["series"] as? [String: [String: Any]] else {
            return []
        }

        // Key: "provider|window" -> keep the most recently sampled reading
        var bestBySlot: [String: QuotaReading] = [:]

        for (rawKey, payload) in series {
            guard let points = payload["points"] as? [[Any]], let last = points.last, last.count >= 2 else {
                continue
            }
            guard let sampledUnix = (last[0] as? NSNumber)?.doubleValue,
                  let usedPct = (last[1] as? NSNumber)?.doubleValue else {
                continue
            }
            let resetUnix: Double? = last.count >= 3 ? (last[2] as? NSNumber)?.doubleValue : nil

            let parts = rawKey.split(separator: "|").map(String.init)
            guard parts.count >= 4 else { continue }
            let providerRaw = parts[1].lowercased()
            let windowRaw = parts[3].lowercased()

            let providerLabel: String
            switch providerRaw {
            case "antigravity": providerLabel = "Antigravity"
            case "codex": providerLabel = "Codex"
            case "claude": providerLabel = "Claude"
            case "grok": providerLabel = "Grok"
            default: providerLabel = providerRaw.capitalized
            }

            let windowLabel: String
            if windowRaw.contains("5h") || windowRaw.contains("session") {
                windowLabel = "5h 窗口"
            } else if windowRaw.contains("week") {
                windowLabel = "周限额"
            } else {
                windowLabel = windowRaw
            }

            let slotKey = "\(providerLabel)|\(windowLabel)"
            let reading = QuotaReading(
                id: slotKey,
                providerLabel: providerLabel,
                windowLabel: windowLabel,
                usedPercent: min(100, max(0, usedPct)),
                sampledAt: Date(timeIntervalSince1970: sampledUnix),
                resetAt: resetUnix.map { Date(timeIntervalSince1970: $0) }
            )

            if let existing = bestBySlot[slotKey] {
                if reading.sampledAt > existing.sampledAt {
                    bestBySlot[slotKey] = reading
                }
            } else {
                bestBySlot[slotKey] = reading
            }
        }

        let order = ["Antigravity|5h 窗口", "Antigravity|周限额", "Codex|5h 窗口", "Codex|周限额", "Claude|5h 窗口", "Claude|周限额", "Grok|周限额"]
        return bestBySlot.values
            .filter { !$0.isExpired }
            .sorted { a, b in
                let ia = order.firstIndex(of: a.id) ?? 99
                let ib = order.firstIndex(of: b.id) ?? 99
                if ia != ib { return ia < ib }
                return a.id < b.id
            }
    }
}
