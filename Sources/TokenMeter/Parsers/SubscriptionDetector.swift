import Foundation

final class SubscriptionDetector {
    func detectAll() -> [ProviderGroup: DetectedSubscription] {
        var result: [ProviderGroup: DetectedSubscription] = [:]
        if let codex = detectCodex() {
            result[.codex] = codex
        }
        if let claude = detectClaude() {
            result[.claude] = claude
        }
        if let agy = detectAntigravity() {
            result[.antigravity] = agy
        }
        return result
    }

    // MARK: - Codex (~/.codex/auth.json)

    private func detectCodex() -> DetectedSubscription? {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let authURL = home.appendingPathComponent(".codex/auth.json")
        guard let data = try? Data(contentsOf: authURL),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        let authMode = (json["auth_mode"] as? String)?.lowercased() ?? ""
        let apiKey = (json["OPENAI_API_KEY"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        // Prefer access_token (refreshed more frequently), fallback to id_token
        if let tokens = json["tokens"] as? [String: Any] {
            for key in ["access_token", "id_token"] {
                guard let jwt = tokens[key] as? String,
                      let payload = decodeJWTPayload(jwt),
                      let authClaim = payload["https://api.openai.com/auth"] as? [String: Any],
                      let rawPlan = authClaim["chatgpt_plan_type"] as? String,
                      !rawPlan.isEmpty else {
                    continue
                }

                let mapped = mapCodexPlan(rawPlan)
                return DetectedSubscription(
                    group: .codex,
                    planName: mapped.name,
                    rawIdentifier: rawPlan,
                    monthlyUSD: mapped.monthlyUSD,
                    sourceLabel: "~/.codex/auth.json",
                    isAutoDetected: true
                )
            }
        }

        if !apiKey.isEmpty && authMode != "chatgpt" {
            return DetectedSubscription(
                group: .codex,
                planName: "API 按量",
                rawIdentifier: "api_key",
                monthlyUSD: 0,
                sourceLabel: "~/.codex/auth.json",
                isAutoDetected: true
            )
        }

        return nil
    }

    private func mapCodexPlan(_ raw: String) -> (name: String, monthlyUSD: Double) {
        switch raw.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) {
        case "free":
            return ("Free", 0)
        case "go":
            return ("Go", 8)
        case "plus":
            return ("Plus", 20)
        case "prolite", "pro_lite", "pro-lite":
            return ("Pro Lite", 100)
        case "pro":
            return ("Pro", 200)
        case "team", "business":
            return ("Business", 30)
        case "edu":
            return ("Edu", 20)
        case "enterprise":
            return ("Enterprise", 60)
        default:
            return (raw.capitalized, 20)
        }
    }

    // MARK: - Claude Code (~/.claude.json)

    private func detectClaude() -> DetectedSubscription? {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let candidates = [
            home.appendingPathComponent(".claude.json"),
            home.appendingPathComponent(".claude/.claude.json")
        ]

        for url in candidates {
            guard let data = try? Data(contentsOf: url),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let oauth = json["oauthAccount"] as? [String: Any] else {
                continue
            }

            let orgType = (oauth["organizationType"] as? String)?.lowercased() ?? ""
            let orgTier = (oauth["organizationRateLimitTier"] as? String)?.lowercased() ?? ""
            let userTier = (oauth["userRateLimitTier"] as? String)?.lowercased() ?? ""
            let seatTier = (oauth["seatTier"] as? String)?.lowercased() ?? ""
            let combinedTier = "\(orgType) \(orgTier) \(userTier) \(seatTier)"

            guard !combinedTier.trimmingCharacters(in: .whitespaces).isEmpty else { continue }

            let mapped = mapClaudePlan(orgType: orgType, combinedTier: combinedTier)
            return DetectedSubscription(
                group: .claude,
                planName: mapped.name,
                rawIdentifier: orgType.isEmpty ? orgTier : orgType,
                monthlyUSD: mapped.monthlyUSD,
                sourceLabel: "~/.claude.json",
                isAutoDetected: true
            )
        }

        return nil
    }

    private func mapClaudePlan(orgType: String, combinedTier: String) -> (name: String, monthlyUSD: Double) {
        if combinedTier.contains("max_20x") || combinedTier.contains("20x") {
            return ("Max 20×", 200)
        }
        if combinedTier.contains("max_5x") || combinedTier.contains("5x") || orgType == "claude_max" {
            return ("Max 5×", 100)
        }
        if orgType == "claude_pro" || combinedTier.contains("claude_pro") {
            return ("Pro", 20)
        }
        if orgType == "claude_team" || combinedTier.contains("team") {
            return ("Team", 30)
        }
        if orgType == "claude_enterprise" || combinedTier.contains("enterprise") {
            return ("Enterprise", 60)
        }
        if orgType == "claude_free" || combinedTier.contains("free") {
            return ("Free", 0)
        }
        return ("Pro", 20)
    }

    // MARK: - Antigravity (local files do not persist tier; check for future fields cleanly)

    private func detectAntigravity() -> DetectedSubscription? {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        let nativeDir = home.appendingPathComponent(".gemini/antigravity")
        let orcaDir = home.appendingPathComponent("Library/Application Support/orca/agy-sessions")
        let exists = fm.fileExists(atPath: nativeDir.path) || fm.fileExists(atPath: orcaDir.path)
        guard exists else { return nil }

        // Check if ~/.gemini/config/config.json ever exposes a tier field in future releases
        let cfgURL = home.appendingPathComponent(".gemini/config/config.json")
        if let data = try? Data(contentsOf: cfgURL),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            let tierVal = (json["planTier"] as? String)
                ?? (json["subscriptionTier"] as? String)
                ?? ((json["userSettings"] as? [String: Any])?["planTier"] as? String)
            if let tierVal, !tierVal.isEmpty {
                let lower = tierVal.lowercased()
                if lower.contains("ultra") {
                    return DetectedSubscription(
                        group: .antigravity,
                        planName: "Ultra",
                        rawIdentifier: tierVal,
                        monthlyUSD: 250,
                        sourceLabel: "~/.gemini/config/config.json",
                        isAutoDetected: true
                    )
                } else if lower.contains("pro") {
                    return DetectedSubscription(
                        group: .antigravity,
                        planName: "Pro",
                        rawIdentifier: tierVal,
                        monthlyUSD: 20,
                        sourceLabel: "~/.gemini/config/config.json",
                        isAutoDetected: true
                    )
                } else if lower.contains("free") {
                    return DetectedSubscription(
                        group: .antigravity,
                        planName: "Free",
                        rawIdentifier: tierVal,
                        monthlyUSD: 0,
                        sourceLabel: "~/.gemini/config/config.json",
                        isAutoDetected: true
                    )
                }
            }
        }

        // Antigravity currently does not persist subscription tier to local disk
        return DetectedSubscription(
            group: .antigravity,
            planName: "未落盘",
            rawIdentifier: "local_unavailable",
            monthlyUSD: 20,
            sourceLabel: "本地未存储档位",
            isAutoDetected: false
        )
    }

    // MARK: - JWT Base64URL Payload Decoder (Read-only, no signature verification needed)

    private func decodeJWTPayload(_ jwt: String) -> [String: Any]? {
        let parts = jwt.split(separator: ".")
        guard parts.count >= 2 else { return nil }
        var base64 = String(parts[1])
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = base64.count % 4
        if remainder > 0 {
            base64 += String(repeating: "=", count: 4 - remainder)
        }
        guard let data = Data(base64Encoded: base64),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return json
    }
}
