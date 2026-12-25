import Foundation
import Combine

final class UsageScanEngine {
    private let agyScanner = AntigravityScanner()
    private let claudeScanner = ClaudeCodeScanner()
    private let codexScanner = CodexScanner()
    private let quotaScanner = OrcaQuotaScanner()
    private let subscriptionDetector = SubscriptionDetector()

    struct RawScanResult: Sendable {
        let records: [UsageRecord]
        let quotas: [QuotaReading]
        let detectedSubscriptions: [ProviderGroup: DetectedSubscription]
        let fileCounts: [String: Int]
        let pricing: PricingCatalog
        let scannedAt: Date
    }

    func performScan() -> RawScanResult {
        var agyResult: (records: [UsageRecord], nativeCount: Int, orcaCount: Int) = ([], 0, 0)
        var claudeResult: (records: [UsageRecord], fileCount: Int) = ([], 0)
        var codexResult: (records: [UsageRecord], fileCount: Int) = ([], 0)
        var quotas: [QuotaReading] = []
        var detectedSubs: [ProviderGroup: DetectedSubscription] = [:]

        let group = DispatchGroup()
        let queue = DispatchQueue.global(qos: .userInitiated)

        group.enter()
        queue.async {
            agyResult = self.agyScanner.scan()
            group.leave()
        }

        group.enter()
        queue.async {
            claudeResult = self.claudeScanner.scan()
            group.leave()
        }

        group.enter()
        queue.async {
            codexResult = self.codexScanner.scan()
            group.leave()
        }

        group.enter()
        queue.async {
            quotas = self.quotaScanner.scan()
            group.leave()
        }

        group.enter()
        queue.async {
            detectedSubs = self.subscriptionDetector.detectAll()
            group.leave()
        }

        group.wait()
        let pricing = PricingCatalog.load()

        var combined: [UsageRecord] = []
        combined.reserveCapacity(agyResult.records.count + claudeResult.records.count + codexResult.records.count)
        combined.append(contentsOf: agyResult.records)
        combined.append(contentsOf: claudeResult.records)
        combined.append(contentsOf: codexResult.records)

        let counts: [String: Int] = [
            "agy_orca": agyResult.orcaCount,
            "agy_native": agyResult.nativeCount,
            "claude": claudeResult.fileCount,
            "codex": codexResult.fileCount
        ]

        return RawScanResult(
            records: combined,
            quotas: quotas,
            detectedSubscriptions: detectedSubs,
            fileCounts: counts,
            pricing: pricing,
            scannedAt: Date()
        )
    }

    static func aggregate(
        raw: RawScanResult,
        range: TimeRange,
        now: Date = Date()
    ) -> UsageSnapshot {
        let calendar = Calendar.current
        let startDate = range.startDate(relativeTo: now, calendar: calendar)
        let filtered: [UsageRecord]
        if let startDate {
            filtered = raw.records.filter { $0.timestamp >= startDate }
        } else {
            filtered = raw.records
        }

        var totalCost = 0.0
        var totalIn: Int64 = 0
        var totalCacheRead: Int64 = 0
        var totalCacheWrite: Int64 = 0
        var totalOut: Int64 = 0
        var totalThinking: Int64 = 0

        struct GroupAcc {
            var cost: Double = 0
            var input: Int64 = 0
            var cacheRead: Int64 = 0
            var cacheWrite: Int64 = 0
            var output: Int64 = 0
            var thinking: Int64 = 0
            var count: Int = 0
            var sources: [UsageSource: (cost: Double, tokens: Int64, count: Int)] = [:]
        }

        struct ModelAcc {
            let model: String
            let group: ProviderGroup
            var cost: Double = 0
            var input: Int64 = 0
            var cacheRead: Int64 = 0
            var cacheWrite: Int64 = 0
            var output: Int64 = 0
            var count: Int = 0
            var isReference: Bool = false
        }

        var groupAccs: [ProviderGroup: GroupAcc] = [:]
        var modelAccs: [String: ModelAcc] = [:]

        // Daily trend window: last 14 days (or 7 days if range == .days7)
        let trendDays = (range == .days7) ? 7 : 14
        let todayStart = calendar.startOfDay(for: now)
        let trendStart = calendar.date(byAdding: .day, value: -(trendDays - 1), to: todayStart) ?? todayStart

        var dailyBuckets: [Date: (agy: Double, claude: Double, codex: Double)] = [:]
        for offset in 0..<trendDays {
            if let d = calendar.date(byAdding: .day, value: offset, to: trendStart) {
                dailyBuckets[d] = (0, 0, 0)
            }
        }

        // Pre-resolve pricing once per unique model name for 10x faster aggregation
        var priceCache: [String: ModelPricing] = [:]
        @inline(__always)
        func cachedPrice(for model: String) -> ModelPricing {
            if let hit = priceCache[model] { return hit }
            let p = raw.pricing.pricing(for: model)
            priceCache[model] = p
            return p
        }

        // Compute daily trend from ALL records within trend window so chart always looks informative
        for rec in raw.records where rec.timestamp >= trendStart {
            let day = calendar.startOfDay(for: rec.timestamp)
            guard var bucket = dailyBuckets[day] else { continue }
            let cost = cachedPrice(for: rec.model).cost(for: rec)
            switch rec.source.providerGroup {
            case .antigravity: bucket.agy += cost
            case .claude: bucket.claude += cost
            case .codex: bucket.codex += cost
            }
            dailyBuckets[day] = bucket
        }

        for rec in filtered {
            let price = cachedPrice(for: rec.model)
            let cost = price.cost(for: rec)

            totalCost += cost
            totalIn += rec.inputTokens
            totalCacheRead += rec.cacheReadTokens
            totalCacheWrite += rec.cacheWriteTokens
            totalOut += rec.outputTokens
            totalThinking += rec.thinkingTokens

            let group = rec.source.providerGroup
            var gAcc = groupAccs[group] ?? GroupAcc()
            gAcc.cost += cost
            gAcc.input += rec.inputTokens
            gAcc.cacheRead += rec.cacheReadTokens
            gAcc.cacheWrite += rec.cacheWriteTokens
            gAcc.output += rec.outputTokens
            gAcc.thinking += rec.thinkingTokens
            gAcc.count += 1

            var sAcc = gAcc.sources[rec.source] ?? (0, 0, 0)
            sAcc.cost += cost
            sAcc.tokens += rec.totalTokens
            sAcc.count += 1
            gAcc.sources[rec.source] = sAcc
            groupAccs[group] = gAcc

            let cleanModel = PricingCatalog.normalizeModelName(rec.model)
            let modelKey = "\(group.rawValue):\(cleanModel)"
            var mAcc = modelAccs[modelKey] ?? ModelAcc(model: cleanModel, group: group, isReference: price.isReferenceEstimate)
            mAcc.cost += cost
            mAcc.input += rec.inputTokens
            mAcc.cacheRead += rec.cacheReadTokens
            mAcc.cacheWrite += rec.cacheWriteTokens
            mAcc.output += rec.outputTokens
            mAcc.count += 1
            modelAccs[modelKey] = mAcc
        }

        let providers: [ProviderSummary] = ProviderGroup.allCases.compactMap { group in
            guard let acc = groupAccs[group], acc.count > 0 else { return nil }
            let subs = acc.sources.map { src, val in
                SourceSummary(source: src, costUSD: val.cost, totalTokens: val.tokens, requestCount: val.count)
            }.sorted { $0.costUSD > $1.costUSD }
            return ProviderSummary(
                group: group,
                costUSD: acc.cost,
                inputTokens: acc.input,
                cacheReadTokens: acc.cacheRead,
                cacheWriteTokens: acc.cacheWrite,
                outputTokens: acc.output,
                thinkingTokens: acc.thinking,
                requestCount: acc.count,
                subSources: subs
            )
        }.sorted { $0.costUSD > $1.costUSD }

        let models: [ModelSummary] = modelAccs.values.map { acc in
            ModelSummary(
                model: acc.model,
                group: acc.group,
                costUSD: acc.cost,
                inputTokens: acc.input,
                cacheReadTokens: acc.cacheRead,
                cacheWriteTokens: acc.cacheWrite,
                outputTokens: acc.output,
                requestCount: acc.count,
                isReferencePricing: acc.isReference
            )
        }.sorted { $0.costUSD > $1.costUSD }

        let dayFormatter = DateFormatter()
        dayFormatter.dateFormat = "M/d"

        let dailyPoints: [DailyCostPoint] = dailyBuckets.keys.sorted().map { day in
            let b = dailyBuckets[day] ?? (0, 0, 0)
            return DailyCostPoint(
                date: day,
                label: dayFormatter.string(from: day),
                totalUSD: b.agy + b.claude + b.codex,
                antigravityUSD: b.agy,
                claudeUSD: b.claude,
                codexUSD: b.codex
            )
        }

        return UsageSnapshot(
            generatedAt: raw.scannedAt,
            totalCostUSD: totalCost,
            totalInputTokens: totalIn,
            totalCacheReadTokens: totalCacheRead,
            totalCacheWriteTokens: totalCacheWrite,
            totalOutputTokens: totalOut,
            totalThinkingTokens: totalThinking,
            totalRequests: filtered.count,
            providers: providers,
            models: models,
            dailyPoints: dailyPoints,
            quotas: raw.quotas,
            scannedFileCounts: raw.fileCounts
        )
    }
}

@MainActor
final class UsageStore: ObservableObject {
    @Published var selectedRange: TimeRange = .days7 {
        didSet { applyPrecomputedSelection() }
    }
    @Published var settings: AppSettings {
        didSet {
            saveSettings()
            if oldValue.menuBarMetric != settings.menuBarMetric {
                selectedRange = settings.menuBarMetric.correspondingRange
            }
            applyPrecomputedSelection()
            if oldValue.refreshIntervalMinutes != settings.refreshIntervalMinutes {
                rescheduleTimer()
            }
        }
    }
    @Published private(set) var snapshot: UsageSnapshot = .empty
    @Published private(set) var todaySnapshot: UsageSnapshot = .empty
    @Published private(set) var monthSnapshot: UsageSnapshot = .empty
    @Published private(set) var detectedSubscriptions: [ProviderGroup: DetectedSubscription] = [:]
    @Published private(set) var menuBarCostUSD: Double = 0
    @Published private(set) var thisMonthCostUSD: Double = 0
    @Published private(set) var todayCostUSD: Double = 0
    @Published private(set) var isScanning: Bool = false
    @Published private(set) var isSyncingPricing: Bool = false
    @Published private(set) var pricingSyncSource: String?
    @Published private(set) var pricingSyncedAt: Date?
    @Published private(set) var pricingModelCount: Int = 0
    @Published private(set) var lastUpdated: Date?

    private let engine = UsageScanEngine()
    private var lastRawResult: UsageScanEngine.RawScanResult?
    private var precomputedSnapshots: [TimeRange: UsageSnapshot] = [:]
    private var timer: Timer?

    init() {
        self.settings = Self.loadSettings()
        self.detectedSubscriptions = SubscriptionDetector().detectAll()
        if let cached = PricingSyncService.loadCached() {
            self.pricingSyncSource = cached.source
            self.pricingSyncedAt = cached.fetchedAt
            self.pricingModelCount = cached.modelCount
        }
        refresh()
        syncPricingInBackground(force: false)
        rescheduleTimer()
    }

    // MARK: - Usage Share Card Aggregation

    func makeCardData(range: UsageCardRange) -> UsageCardData {
        UsageScanEngine.buildCardData(
            raw: lastRawResult,
            range: range,
            monthlySubscriptionUSD: totalEffectiveMonthlySubscriptionUSD
        )
    }

    // MARK: - Effective Subscription Resolution (Auto-detected + Optional Override)

    var totalEffectiveMonthlySubscriptionUSD: Double {
        ProviderGroup.allCases.reduce(0) { $0 + effectiveMonthlySubscription(for: $1) }
    }

    func effectiveMonthlySubscription(for group: ProviderGroup) -> Double {
        if !settings.autoDetectSubscriptions {
            return max(0, settings.monthlySubscription(for: group))
        }

        switch group {
        case .codex:
            if let override = settings.codexCustomOverrideUSD {
                return max(0, override)
            }
            if let detected = detectedSubscriptions[.codex], detected.isAutoDetected {
                return detected.monthlyUSD
            }
            return 0
        case .claude:
            if let override = settings.claudeCustomOverrideUSD {
                return max(0, override)
            }
            if let detected = detectedSubscriptions[.claude], detected.isAutoDetected {
                return detected.monthlyUSD
            }
            return 0
        case .antigravity:
            if let detected = detectedSubscriptions[.antigravity], detected.isAutoDetected {
                return detected.monthlyUSD
            }
            return settings.antigravityTier.monthlyUSD(customValue: settings.antigravityMonthlyUSD)
        }
    }

    func effectivePlanBadge(for group: ProviderGroup) -> String? {
        if !settings.autoDetectSubscriptions {
            return nil
        }

        switch group {
        case .codex:
            if let override = settings.codexCustomOverrideUSD {
                return override == 0 ? "未计入" : "自定义"
            }
            if let detected = detectedSubscriptions[.codex], detected.isAutoDetected {
                return detected.planName
            }
            return nil
        case .claude:
            if let override = settings.claudeCustomOverrideUSD {
                return override == 0 ? "未计入" : "自定义"
            }
            if let detected = detectedSubscriptions[.claude], detected.isAutoDetected {
                return detected.planName
            }
            return nil
        case .antigravity:
            if let detected = detectedSubscriptions[.antigravity], detected.isAutoDetected {
                return detected.planName
            }
            return settings.antigravityTier == .custom ? nil : settings.antigravityTier.badgeLabel
        }
    }

    func isSubscriptionAutoDetected(for group: ProviderGroup) -> Bool {
        guard settings.autoDetectSubscriptions else { return false }
        switch group {
        case .codex:
            return settings.codexCustomOverrideUSD == nil && (detectedSubscriptions[.codex]?.isAutoDetected ?? false)
        case .claude:
            return settings.claudeCustomOverrideUSD == nil && (detectedSubscriptions[.claude]?.isAutoDetected ?? false)
        case .antigravity:
            return detectedSubscriptions[.antigravity]?.isAutoDetected ?? false
        }
    }

    func refresh() {
        guard !isScanning else { return }
        isScanning = true
        let engineRef = self.engine

        Task.detached(priority: .utility) {
            let result = engineRef.performScan()
            let now = Date()
            // Precompute all 5 TimeRanges off the main thread so switching tabs is 0ms O(1)
            var snapshots: [TimeRange: UsageSnapshot] = [:]
            for range in TimeRange.allCases {
                snapshots[range] = UsageScanEngine.aggregate(raw: result, range: range, now: now)
            }

            let finalSnapshots = snapshots
            let detectedSubs = result.detectedSubscriptions
            let syncSource = result.pricing.syncedSource
            let syncDate = result.pricing.syncedAt
            let syncCount = result.pricing.syncedModelCount
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.lastRawResult = result
                self.precomputedSnapshots = finalSnapshots
                self.detectedSubscriptions = detectedSubs
                if let syncSource {
                    self.pricingSyncSource = syncSource
                    self.pricingSyncedAt = syncDate
                    self.pricingModelCount = syncCount
                }
                self.lastUpdated = result.scannedAt
                self.applyPrecomputedSelection()
                self.isScanning = false
            }
        }
    }

    func syncPricingInBackground(force: Bool = true) {
        guard !isSyncingPricing else { return }
        isSyncingPricing = true

        Task { [weak self] in
            let synced = await Task.detached(priority: .utility) {
                await PricingSyncService.syncIfNeeded(force: force)
            }.value

            guard let self else { return }
            if let synced {
                self.pricingSyncSource = synced.source
                self.pricingSyncedAt = synced.fetchedAt
                self.pricingModelCount = synced.modelCount
            }

            if let existingRaw = self.lastRawResult {
                let recomputed: (UsageScanEngine.RawScanResult, [TimeRange: UsageSnapshot]) = await Task.detached(priority: .utility) {
                    let updatedCatalog = PricingCatalog.load(syncedCache: synced)
                    let rawWithNewPrice = UsageScanEngine.RawScanResult(
                        records: existingRaw.records,
                        quotas: existingRaw.quotas,
                        detectedSubscriptions: existingRaw.detectedSubscriptions,
                        fileCounts: existingRaw.fileCounts,
                        pricing: updatedCatalog,
                        scannedAt: existingRaw.scannedAt
                    )
                    let now = Date()
                    var snaps: [TimeRange: UsageSnapshot] = [:]
                    for range in TimeRange.allCases {
                        snaps[range] = UsageScanEngine.aggregate(raw: rawWithNewPrice, range: range, now: now)
                    }
                    return (rawWithNewPrice, snaps)
                }.value

                self.lastRawResult = recomputed.0
                self.precomputedSnapshots = recomputed.1
                self.applyPrecomputedSelection()
            }

            self.isSyncingPricing = false
        }
    }

    private func applyPrecomputedSelection() {
        guard !precomputedSnapshots.isEmpty else { return }
        let selectedSnap = precomputedSnapshots[selectedRange] ?? .empty
        self.snapshot = selectedSnap
        let todaySnap = precomputedSnapshots[.today] ?? .empty
        self.todaySnapshot = todaySnap
        self.todayCostUSD = todaySnap.totalCostUSD
        let monthSnap = precomputedSnapshots[.thisMonth] ?? .empty
        self.monthSnapshot = monthSnap
        self.thisMonthCostUSD = monthSnap.totalCostUSD
        // Keep collapsed/peek/expanded 100% consistent with the currently selected range
        self.menuBarCostUSD = selectedSnap.totalCostUSD
    }

    private func rescheduleTimer() {
        timer?.invalidate()
        let interval = TimeInterval(max(1, settings.refreshIntervalMinutes) * 60)
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refresh()
                self?.syncPricingInBackground(force: false)
            }
        }
    }

    private static func loadSettings() -> AppSettings {
        guard let data = try? Data(contentsOf: PricingCatalog.settingsFileURL),
              let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) else {
            return AppSettings()
        }
        return decoded
    }

    private func saveSettings() {
        let fm = FileManager.default
        try? fm.createDirectory(at: PricingCatalog.configDirectory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(settings) {
            try? data.write(to: PricingCatalog.settingsFileURL, options: .atomic)
        }
    }
}

enum UsageFormatter {
    static func usd(_ amount: Double) -> String {
        if amount >= 1000 {
            return String(format: "$%.0f", amount)
        } else if amount >= 100 {
            return String(format: "$%.1f", amount)
        } else {
            return String(format: "$%.2f", amount)
        }
    }

    static func usdCompact(_ amount: Double) -> String {
        if amount >= 100 {
            return String(format: "$%.0f", amount)
        } else if amount >= 10 {
            return String(format: "$%.1f", amount)
        } else {
            return String(format: "$%.2f", amount)
        }
    }

    static func usdPrecise(_ amount: Double) -> String {
        return String(format: "$%.2f", amount)
    }

    static func tokens(_ count: Int64) -> String {
        let d = Double(count)
        if d >= 1_000_000_000 {
            return String(format: "%.2fB", d / 1_000_000_000)
        } else if d >= 1_000_000 {
            return String(format: "%.1fM", d / 1_000_000)
        } else if d >= 1_000 {
            return String(format: "%.1fK", d / 1_000)
        } else {
            return "\(count)"
        }
    }

    static func percent(_ ratio: Double) -> String {
        return String(format: "%.0f%%", ratio * 100)
    }

    static func countdown(until date: Date?) -> String {
        guard let date else { return "" }
        let sec = Int(date.timeIntervalSinceNow)
        if sec <= 0 { return "即将重置" }
        let days = sec / 86400
        let hours = (sec % 86400) / 3600
        let mins = (sec % 3600) / 60
        if days > 0 {
            return "\(days)d \(hours)h 后重置"
        } else if hours > 0 {
            return "\(hours)h \(mins)m 后重置"
        } else {
            return "\(max(1, mins))m 后重置"
        }
    }
}
