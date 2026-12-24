import Foundation

struct SyncedPricingCache: Codable, Sendable {
    let source: String
    let fetchedAt: Date
    let modelCount: Int
    let prices: [String: ModelPricing] // keyed by canonicalLookupKey
}

enum PricingSyncService {
    static let openRouterURL = URL(string: "https://openrouter.ai/api/v1/models")!
    static let litellmURL = URL(string: "https://raw.githubusercontent.com/BerriAI/litellm/main/model_prices_and_context_window.json")!
    static let cacheTTLSeconds: TimeInterval = 24 * 60 * 60 // 24 hours

    static var syncedCacheFileURL: URL {
        PricingCatalog.configDirectory.appendingPathComponent("synced_pricing.json")
    }

    static func loadCached() -> SyncedPricingCache? {
        guard let data = try? Data(contentsOf: syncedCacheFileURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(SyncedPricingCache.self, from: data)
    }

    static func needsRefresh(cache: SyncedPricingCache?) -> Bool {
        guard let cache else { return true }
        return Date().timeIntervalSince(cache.fetchedAt) >= cacheTTLSeconds || cache.prices.isEmpty
    }

    static func syncIfNeeded(force: Bool = false) async -> SyncedPricingCache? {
        let existing = loadCached()
        if !force && !needsRefresh(cache: existing) {
            return existing
        }
        if let fresh = await fetchLatest() {
            saveCache(fresh)
            return fresh
        }
        return existing
    }

    /// Synchronous helper for CLI `--audit` mode
    static func syncBlockingIfMissing() -> SyncedPricingCache? {
        if let existing = loadCached(), !existing.prices.isEmpty {
            return existing
        }
        let sem = DispatchSemaphore(value: 0)
        final class Box: @unchecked Sendable { var value: SyncedPricingCache? }
        let box = Box()
        Task.detached {
            box.value = await syncIfNeeded(force: true)
            sem.signal()
        }
        _ = sem.wait(timeout: .now() + 12)
        return box.value
    }

    private static func saveCache(_ cache: SyncedPricingCache) {
        let fm = FileManager.default
        try? fm.createDirectory(at: PricingCatalog.configDirectory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(cache) {
            try? data.write(to: syncedCacheFileURL, options: .atomic)
        }
    }

    // MARK: - Network Fetchers (OpenRouter primary, LiteLLM fallback)

    private static func fetchLatest() async -> SyncedPricingCache? {
        if let orCache = await fetchFromOpenRouter() {
            return orCache
        }
        if let llCache = await fetchFromLiteLLM() {
            return llCache
        }
        return nil
    }

    private static func fetchFromOpenRouter() async -> SyncedPricingCache? {
        var req = URLRequest(url: openRouterURL)
        req.timeoutInterval = 12
        req.setValue("TokenMeter/1.0", forHTTPHeaderField: "User-Agent")

        guard let (data, response) = try? await URLSession.shared.data(for: req),
              let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let models = root["data"] as? [[String: Any]] else {
            return nil
        }

        var canonicalPrices: [String: ModelPricing] = [:]
        var canonicalIsAlias: [String: Bool] = [:]

        for model in models {
            guard let rawId = model["id"] as? String, !rawId.isEmpty else { continue }
            // Skip variant endpoints (:batch, :free, :nitro, :extended, :floor)
            if rawId.contains(":") { continue }
            guard let pricing = model["pricing"] as? [String: Any] else { continue }

            guard let promptPerTok = parseDouble(pricing["prompt"]),
                  let completionPerTok = parseDouble(pricing["completion"]),
                  promptPerTok >= 0, completionPerTok >= 0 else {
                continue
            }
            // Skip free-router / zero-cost placeholder entries when both are 0
            if promptPerTok == 0 && completionPerTok == 0 { continue }

            let inputPerM = promptPerTok * 1_000_000.0
            let outputPerM = completionPerTok * 1_000_000.0
            let cacheReadPerM = (parseDouble(pricing["input_cache_read"]).map { max(0, $0) * 1_000_000.0 })
                ?? (inputPerM * 0.10)
            let cacheWritePerM = (parseDouble(pricing["input_cache_write"]).map { max(0, $0) * 1_000_000.0 })
                ?? inputPerM

            let isAlias = rawId.hasPrefix("~")
            let key = PricingCatalog.canonicalLookupKey(rawId)
            guard !key.isEmpty else { continue }

            // Prefer non-alias canonical entries over ~latest aliases
            if let existingAlias = canonicalIsAlias[key], !existingAlias && isAlias {
                continue
            }

            canonicalPrices[key] = ModelPricing(
                inputPerMillion: inputPerM,
                outputPerMillion: outputPerM,
                cacheReadPerMillion: cacheReadPerM,
                cacheWritePerMillion: cacheWritePerM,
                isReferenceEstimate: false
            )
            canonicalIsAlias[key] = isAlias
        }

        guard !canonicalPrices.isEmpty else { return nil }
        return SyncedPricingCache(
            source: "OpenRouter",
            fetchedAt: Date(),
            modelCount: canonicalPrices.count,
            prices: canonicalPrices
        )
    }

    private static func fetchFromLiteLLM() async -> SyncedPricingCache? {
        var req = URLRequest(url: litellmURL)
        req.timeoutInterval = 15
        req.setValue("TokenMeter/1.0", forHTTPHeaderField: "User-Agent")

        guard let (data, response) = try? await URLSession.shared.data(for: req),
              let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        var canonicalPrices: [String: ModelPricing] = [:]

        for (rawKey, rawVal) in root {
            if rawKey == "sample_spec" { continue }
            guard let info = rawVal as? [String: Any],
                  let inTok = parseDouble(info["input_cost_per_token"]),
                  let outTok = parseDouble(info["output_cost_per_token"]),
                  inTok >= 0, outTok >= 0, (inTok > 0 || outTok > 0) else {
                continue
            }

            let inputPerM = inTok * 1_000_000.0
            let outputPerM = outTok * 1_000_000.0
            let cacheReadPerM = (parseDouble(info["cache_read_input_token_cost"]).map { max(0, $0) * 1_000_000.0 })
                ?? (inputPerM * 0.10)
            let cacheWritePerM = (parseDouble(info["cache_creation_input_token_cost"]).map { max(0, $0) * 1_000_000.0 })
                ?? inputPerM

            let key = PricingCatalog.canonicalLookupKey(rawKey)
            guard !key.isEmpty else { continue }

            // Prefer direct provider keys (no regional bedrock/vertex prefixes)
            let isRegionalPrefix = rawKey.hasPrefix("us.") || rawKey.hasPrefix("eu.") || rawKey.hasPrefix("au.") || rawKey.hasPrefix("global.") || rawKey.contains("bedrock")
            if canonicalPrices[key] != nil && isRegionalPrefix {
                continue
            }

            canonicalPrices[key] = ModelPricing(
                inputPerMillion: inputPerM,
                outputPerMillion: outputPerM,
                cacheReadPerMillion: cacheReadPerM,
                cacheWritePerMillion: cacheWritePerM,
                isReferenceEstimate: false
            )
        }

        guard !canonicalPrices.isEmpty else { return nil }
        return SyncedPricingCache(
            source: "LiteLLM",
            fetchedAt: Date(),
            modelCount: canonicalPrices.count,
            prices: canonicalPrices
        )
    }

    private static func parseDouble(_ value: Any?) -> Double? {
        if let d = value as? Double { return d }
        if let n = value as? NSNumber { return n.doubleValue }
        if let s = value as? String { return Double(s) }
        return nil
    }
}
