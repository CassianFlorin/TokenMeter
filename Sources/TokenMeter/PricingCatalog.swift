import Foundation

struct PricingCatalog: Sendable {
    let customOverrides: [String: ModelPricing]
    let syncedPrices: [String: ModelPricing]
    let syncedSource: String?
    let syncedAt: Date?
    let syncedModelCount: Int

    static var configDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("TokenMeter", isDirectory: true)
    }

    static var customPricingFileURL: URL {
        configDirectory.appendingPathComponent("pricing.json")
    }

    static var settingsFileURL: URL {
        configDirectory.appendingPathComponent("settings.json")
    }

    static func load(syncedCache: SyncedPricingCache? = nil) -> PricingCatalog {
        migrateLegacyStarterPricingIfUnmodified()

        var overrides: [String: ModelPricing] = [:]
        if let data = try? Data(contentsOf: customPricingFileURL),
           let decoded = try? JSONDecoder().decode([String: ModelPricing].self, from: data) {
            for (k, v) in decoded {
                overrides[canonicalLookupKey(k)] = v
                overrides[k.lowercased()] = v
            }
        }

        let cache = syncedCache ?? PricingSyncService.loadCached()
        return PricingCatalog(
            customOverrides: overrides,
            syncedPrices: cache?.prices ?? [:],
            syncedSource: cache?.source,
            syncedAt: cache?.fetchedAt,
            syncedModelCount: cache?.modelCount ?? 0
        )
    }

    /// Creates an empty override JSON file when user clicks "手动覆盖"
    static func ensureDefaultCustomFileExists() {
        let fm = FileManager.default
        try? fm.createDirectory(at: configDirectory, withIntermediateDirectories: true)
        guard !fm.fileExists(atPath: customPricingFileURL.path) else { return }
        let empty = "{}\n"
        try? empty.data(using: .utf8)?.write(to: customPricingFileURL, options: .atomic)
    }

    /// v1 wrote 5 guessed reference prices into pricing.json automatically.
    /// Clear them ONLY if untouched so auto-synced official prices take effect immediately.
    private static func migrateLegacyStarterPricingIfUnmodified() {
        guard let data = try? Data(contentsOf: customPricingFileURL),
              let decoded = try? JSONDecoder().decode([String: ModelPricing].self, from: data),
              !decoded.isEmpty else {
            return
        }
        let legacyKeys: Set<String> = [
            "gemini-4-neon", "gemini-4-carbon", "gemini-4-hydrogen",
            "claude-opus-5-5", "gpt-6.3-astra"
        ]
        if Set(decoded.keys) == legacyKeys && decoded.values.allSatisfy({ $0.isReferenceEstimate }) {
            let empty = "{}\n"
            try? empty.data(using: .utf8)?.write(to: customPricingFileURL, options: .atomic)
        }
    }

    static func normalizeModelName(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        // Strip proxy / routing prefixes such as "openrouter/anthropic/", "auto/", "vertex/"
        if let lastSlash = s.lastIndex(of: "/") {
            s = String(s[s.index(after: lastSlash)...])
        }
        if s.hasPrefix("~") {
            s.removeFirst()
        }
        return s
    }

    /// Canonical key bridging naming differences like `claude-opus-5-5` vs `anthropic/claude-opus-5.5`
    /// and stripping effort / date suffixes (`-high`, `-xhigh`, `-20251101`).
    static func canonicalLookupKey(_ raw: String) -> String {
        var s = normalizeModelName(raw)

        // Strip vendor dot prefixes (e.g. "anthropic.claude-opus-5-5", "us.anthropic.claude-...")
        if let range = s.range(of: "anthropic.") {
            s = String(s[range.upperBound...])
        }
        if let range = s.range(of: ":0") {
            s = String(s[..<range.lowerBound])
        }

        // Normalize dots to hyphens so 5.5 == 5-5 and 6.3 == 6-3
        s = s.replacingOccurrences(of: ".", with: "-")

        // Strip trailing 8-digit date suffix like -20251101 or -20260401
        if s.count > 9 {
            let suffix9 = s.suffix(9)
            if suffix9.first == "-", suffix9.dropFirst().allSatisfy(\.isNumber) {
                s.removeLast(9)
            }
        }

        // Strip trailing -v1 / -latest / effort levels
        let removableSuffixes = ["-xhigh", "-high", "-medium", "-low", "-latest", "-v1"]
        var changed = true
        while changed {
            changed = false
            for suf in removableSuffixes where s.hasSuffix(suf) {
                s.removeLast(suf.count)
                changed = true
            }
        }

        return s
    }

    func pricing(for rawModel: String) -> ModelPricing {
        let normalized = Self.normalizeModelName(rawModel)
        let canonical = Self.canonicalLookupKey(rawModel)

        // 1) User manual overrides (highest priority)
        if let hit = customOverrides[rawModel.lowercased()]
            ?? customOverrides[normalized]
            ?? customOverrides[canonical] {
            return hit
        }

        // 2) Auto-synced online official pricing (OpenRouter / LiteLLM)
        if let hit = lookupInSynced(canonical: canonical) {
            return hit
        }

        // 3) Offline built-in fallback rules (used only when offline & uncached or model not yet listed)
        return builtInFallbackPricing(normalized: normalized)
    }

    private func lookupInSynced(canonical: String) -> ModelPricing? {
        guard !syncedPrices.isEmpty else { return nil }

        // Direct exact match
        if let exact = syncedPrices[canonical] {
            return exact
        }

        // Known Antigravity orchestrator aliases
        if canonical == "gemini-pro-orchestrator-neon" || canonical.contains("orchestrator-neon") {
            if let hit = syncedPrices["gemini-4-neon"] { return hit }
        }
        if canonical == "gemini-pro-orchestrator" || canonical.contains("orchestrator-carbon") {
            if let hit = syncedPrices["gemini-4-carbon"] { return hit }
        }
        if canonical.hasPrefix("gemini-4-helium") {
            if let hit = syncedPrices["gemini-helium"] { return hit }
        }

        // Prefix match for versioned snapshots (e.g. "gpt-6-3-astra-preview" -> "gpt-6-3-astra")
        var bestMatch: (len: Int, pricing: ModelPricing)?
        for (key, price) in syncedPrices {
            if canonical.hasPrefix(key + "-") {
                if bestMatch == nil || key.count > bestMatch!.len {
                    bestMatch = (key.count, price)
                }
            }
        }
        return bestMatch?.pricing
    }

    private func builtInFallbackPricing(normalized: String) -> ModelPricing {
        // 1) Gemini / Antigravity models
        if normalized.contains("neon") || normalized.contains("orchestrator-neon") {
            return ModelPricing(inputPerMillion: 3.00, outputPerMillion: 15.00, cacheReadPerMillion: 0.15, cacheWritePerMillion: 3.00, isReferenceEstimate: true)
        }
        if normalized.contains("carbon") || normalized.contains("orchestrator") {
            return ModelPricing(inputPerMillion: 4.00, outputPerMillion: 20.00, cacheReadPerMillion: 0.20, cacheWritePerMillion: 4.00, isReferenceEstimate: true)
        }
        if normalized.contains("helium") || normalized.contains("hydrogen") {
            return ModelPricing(inputPerMillion: 1.50, outputPerMillion: 7.50, cacheReadPerMillion: 0.075, cacheWritePerMillion: 1.50, isReferenceEstimate: true)
        }
        if normalized.contains("gemini") && normalized.contains("flash") {
            return ModelPricing(inputPerMillion: 0.15, outputPerMillion: 0.60, cacheReadPerMillion: 0.015, cacheWritePerMillion: 0.15, isReferenceEstimate: false)
        }
        if normalized.contains("gemini") && normalized.contains("pro") {
            return ModelPricing(inputPerMillion: 1.25, outputPerMillion: 10.00, cacheReadPerMillion: 0.125, cacheWritePerMillion: 1.25, isReferenceEstimate: false)
        }

        // 2) Claude models
        if normalized.contains("claude") {
            if normalized.contains("fable") {
                return ModelPricing(inputPerMillion: 8.00, outputPerMillion: 40.00, cacheReadPerMillion: 0.20, cacheWritePerMillion: 10.00, isReferenceEstimate: true)
            }
            if normalized.contains("opus-4-0") || normalized.contains("opus-4-1") || normalized.contains("opus-3") {
                return ModelPricing(inputPerMillion: 15.00, outputPerMillion: 75.00, cacheReadPerMillion: 1.50, cacheWritePerMillion: 18.75, isReferenceEstimate: false)
            }
            if normalized.contains("opus-5-5") || normalized.contains("opus-5.5") || normalized.contains("opus-5-6") || normalized.contains("opus-5.6") {
                return ModelPricing(inputPerMillion: 4.00, outputPerMillion: 20.00, cacheReadPerMillion: 0.20, cacheWritePerMillion: 5.00, isReferenceEstimate: true)
            }
            if normalized.contains("opus") {
                return ModelPricing(inputPerMillion: 5.00, outputPerMillion: 25.00, cacheReadPerMillion: 0.50, cacheWritePerMillion: 6.25, isReferenceEstimate: true)
            }
            if normalized.contains("haiku") {
                return ModelPricing(inputPerMillion: 1.00, outputPerMillion: 5.00, cacheReadPerMillion: 0.10, cacheWritePerMillion: 1.25, isReferenceEstimate: false)
            }
            return ModelPricing(inputPerMillion: 2.00, outputPerMillion: 10.00, cacheReadPerMillion: 0.10, cacheWritePerMillion: 2.50, isReferenceEstimate: true)
        }

        // 3) OpenAI / Codex models
        if normalized.contains("astra") {
            return ModelPricing(inputPerMillion: 8.00, outputPerMillion: 40.00, cacheReadPerMillion: 0.40, cacheWritePerMillion: 10.00, isReferenceEstimate: true)
        }
        if normalized.contains("sol") {
            return ModelPricing(inputPerMillion: 2.00, outputPerMillion: 10.00, cacheReadPerMillion: 0.10, cacheWritePerMillion: 2.50, isReferenceEstimate: true)
        }
        if normalized.contains("gpt-4o-mini") {
            return ModelPricing(inputPerMillion: 0.15, outputPerMillion: 0.60, cacheReadPerMillion: 0.075, cacheWritePerMillion: 0.15, isReferenceEstimate: false)
        }
        if normalized.contains("gpt-") || normalized.contains("o3") || normalized.contains("o4") || normalized.contains("codex") {
            return ModelPricing(inputPerMillion: 2.00, outputPerMillion: 8.00, cacheReadPerMillion: 0.50, cacheWritePerMillion: 2.00, isReferenceEstimate: true)
        }

        // 4) DeepSeek
        if normalized.contains("deepseek") {
            return ModelPricing(inputPerMillion: 0.28, outputPerMillion: 0.42, cacheReadPerMillion: 0.028, cacheWritePerMillion: 0.28, isReferenceEstimate: false)
        }

        return ModelPricing(inputPerMillion: 1.00, outputPerMillion: 5.00, cacheReadPerMillion: 0.10, cacheWritePerMillion: 1.00, isReferenceEstimate: true)
    }
}
