import Foundation

// MARK: - Card Configuration Types

enum UsageCardRange: String, CaseIterable, Identifiable, Codable, Sendable {
    case days7 = "7d"
    case days30 = "30d"
    case thisMonth = "month"
    case months3 = "3m"
    case ytd = "ytd"
    case all = "all"

    var id: String { rawValue }

    init(from timeRange: TimeRange) {
        switch timeRange {
        case .today, .days7: self = .days7
        case .thisMonth: self = .thisMonth
        case .days30: self = .days30
        case .all: self = .all
        }
    }

    func label(language: UsageCardLanguage) -> String {
        switch language {
        case .zh:
            switch self {
            case .days7: return "近 7 天"
            case .days30: return "近 30 天"
            case .thisMonth: return "本月"
            case .months3: return "近 3 个月"
            case .ytd: return "今年"
            case .all: return "全部"
            }
        case .en:
            switch self {
            case .days7: return "Last 7 Days"
            case .days30: return "Last 30 Days"
            case .thisMonth: return "This Month"
            case .months3: return "Last 3 Months"
            case .ytd: return "Year to Date"
            case .all: return "All Time"
            }
        }
    }

    func shortControlLabel() -> String {
        switch self {
        case .days7: return "近 7 天"
        case .days30: return "近 30 天"
        case .thisMonth: return "本月"
        case .months3: return "近 3 个月"
        case .ytd: return "今年"
        case .all: return "全部"
        }
    }

    func startDate(relativeTo now: Date = Date(), calendar: Calendar = .current) -> Date? {
        let today = calendar.startOfDay(for: now)
        switch self {
        case .days7:
            return calendar.date(byAdding: .day, value: -6, to: today)
        case .days30:
            return calendar.date(byAdding: .day, value: -29, to: today)
        case .thisMonth:
            let comps = calendar.dateComponents([.year, .month], from: today)
            return calendar.date(from: comps)
        case .months3:
            return calendar.date(byAdding: .day, value: -89, to: today)
        case .ytd:
            let year = calendar.component(.year, from: today)
            return calendar.date(from: DateComponents(year: year, month: 1, day: 1))
        case .all:
            return nil
        }
    }
}

enum UsageCardMetric: String, CaseIterable, Identifiable, Codable, Sendable {
    case costUSD = "usd"
    case tokens = "tokens"

    var id: String { rawValue }

    var controlLabel: String {
        switch self {
        case .costUSD: return "折合 API 费用"
        case .tokens: return "Token 总量"
        }
    }

    func heroEyebrow(range: UsageCardRange, language: UsageCardLanguage) -> String {
        let rangeLabel = range.label(language: language)
        switch language {
        case .zh:
            switch self {
            case .costUSD: return "折合 API 价值 · \(rangeLabel)"
            case .tokens: return "累计 Token 消耗 · \(rangeLabel)"
            }
        case .en:
            switch self {
            case .costUSD: return "EST. API VALUE · \(rangeLabel.uppercased())"
            case .tokens: return "TOTAL TOKENS · \(rangeLabel.uppercased())"
            }
        }
    }
}

enum UsageCardTier: String, CaseIterable, Identifiable, Comparable, Codable, Sendable {
    case white
    case black
    case blue

    var id: String { rawValue }

    var rank: Int {
        switch self {
        case .white: return 0
        case .black: return 1
        case .blue: return 2
        }
    }

    static func < (lhs: UsageCardTier, rhs: UsageCardTier) -> Bool {
        lhs.rank < rhs.rank
    }

    var usdThreshold: Double {
        switch self {
        case .white: return 0
        case .black: return 1_000
        case .blue: return 10_000
        }
    }

    var tokenThreshold: Int64 {
        switch self {
        case .white: return 0
        case .black: return 100_000_000       // 100M
        case .blue: return 1_000_000_000      // 1B
        }
    }

    var controlTitle: String {
        switch self {
        case .white: return "白卡"
        case .black: return "黑卡"
        case .blue: return "蓝卡"
        }
    }

    func badgeLabel(language: UsageCardLanguage) -> String {
        switch language {
        case .zh:
            switch self {
            case .white: return "白卡"
            case .black: return "黑卡"
            case .blue: return "蓝卡"
            }
        case .en:
            switch self {
            case .white: return "STANDARD"
            case .black: return "OBSIDIAN"
            case .blue: return "APEX BLUE"
            }
        }
    }

    func thresholdSummary(metric: UsageCardMetric) -> String {
        switch self {
        case .white:
            return metric == .costUSD ? "< $1,000" : "< 100M"
        case .black:
            return metric == .costUSD ? "≥ $1,000" : "≥ 100M"
        case .blue:
            return metric == .costUSD ? "≥ $10,000" : "≥ 1B"
        }
    }

    static func earnedTier(metric: UsageCardMetric, costUSD: Double, totalTokens: Int64) -> UsageCardTier {
        switch metric {
        case .costUSD:
            if costUSD >= UsageCardTier.blue.usdThreshold { return .blue }
            if costUSD >= UsageCardTier.black.usdThreshold { return .black }
            return .white
        case .tokens:
            if totalTokens >= UsageCardTier.blue.tokenThreshold { return .blue }
            if totalTokens >= UsageCardTier.black.tokenThreshold { return .black }
            return .white
        }
    }

    struct NextMilestone: Sendable {
        let nextTier: UsageCardTier
        let remainingUSD: Double
        let remainingTokens: Int64
        let progress: Double
    }

    static func nextMilestone(
        metric: UsageCardMetric,
        costUSD: Double,
        totalTokens: Int64
    ) -> NextMilestone? {
        let earned = earnedTier(metric: metric, costUSD: costUSD, totalTokens: totalTokens)
        let target: UsageCardTier
        let prevUSD: Double
        let prevTokens: Int64

        switch earned {
        case .white:
            target = .black
            prevUSD = 0
            prevTokens = 0
        case .black:
            target = .blue
            prevUSD = UsageCardTier.black.usdThreshold
            prevTokens = UsageCardTier.black.tokenThreshold
        case .blue:
            return nil
        }

        let remainingUSD = max(0, target.usdThreshold - costUSD)
        let remainingTokens = max(0, target.tokenThreshold - totalTokens)

        let progress: Double
        switch metric {
        case .costUSD:
            let span = max(1, target.usdThreshold - prevUSD)
            progress = min(1, max(0, (costUSD - prevUSD) / span))
        case .tokens:
            let span = max(1.0, Double(target.tokenThreshold - prevTokens))
            progress = min(1, max(0, Double(totalTokens - prevTokens) / span))
        }

        return NextMilestone(
            nextTier: target,
            remainingUSD: remainingUSD,
            remainingTokens: remainingTokens,
            progress: progress
        )
    }
}

enum UsageCardAspect: String, CaseIterable, Identifiable, Codable, Sendable {
    case dynamic
    case square
    case story

    var id: String { rawValue }

    static let logicalWidth: CGFloat = 540

    var fixedHeight: CGFloat? {
        switch self {
        case .dynamic: return nil
        case .square: return 540
        case .story: return 960
        }
    }

    var controlLabel: String {
        switch self {
        case .dynamic: return "自适应"
        case .square: return "1:1 方形"
        case .story: return "9:16 竖屏"
        }
    }

    var exportBadgeText: String {
        switch self {
        case .dynamic: return "1080 px 宽"
        case .square: return "1080 × 1080 px"
        case .story: return "1080 × 1920 px"
        }
    }
}

enum UsageCardLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case zh
    case en

    var id: String { rawValue }

    var controlLabel: String {
        switch self {
        case .zh: return "中文"
        case .en: return "English"
        }
    }
}

struct UsageCardConfig: Equatable, Sendable {
    var range: UsageCardRange = .days7
    var metric: UsageCardMetric = .costUSD
    /// Nil means automatically follow the highest earned tier.
    /// Non-nil values are always clamped to `<= earnedTier` when rendering/exporting.
    var selectedTier: UsageCardTier? = nil
    var aspect: UsageCardAspect = .dynamic
    var language: UsageCardLanguage = .zh
    var showROI: Bool = true
    var showTopModels: Bool = false
    var handle: String = ""

    var trimmedHandle: String {
        let raw = handle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return "" }
        let limited = String(raw.prefix(32))
        return limited.hasPrefix("@") ? limited : "@\(limited)"
    }

    func effectiveTier(for data: UsageCardData) -> UsageCardTier {
        let earned = UsageCardTier.earnedTier(
            metric: metric,
            costUSD: data.totalCostUSD,
            totalTokens: data.totalTokens
        )
        if let selected = selectedTier, selected <= earned {
            return selected
        }
        return earned
    }
}

// MARK: - Aggregated Card Data

struct UsageCardSeriesPoint: Identifiable, Sendable {
    let date: Date
    let dailyUSD: Double
    let dailyTokens: Int64
    let dailyRequests: Int
    let cumulativeUSD: Double
    let cumulativeTokens: Int64

    var id: Date { date }
}

struct UsageCardProviderItem: Identifiable, Sendable {
    let group: ProviderGroup
    let costUSD: Double
    let totalTokens: Int64
    let requestCount: Int
    let costShare: Double
    let tokenShare: Double

    var id: String { group.rawValue }

    func share(for metric: UsageCardMetric) -> Double {
        metric == .costUSD ? costShare : tokenShare
    }
}

struct UsageCardModelItem: Identifiable, Sendable {
    let model: String
    let group: ProviderGroup
    let costUSD: Double
    let totalTokens: Int64
    let requestCount: Int

    var id: String { "\(group.rawValue):\(model)" }
}

struct UsageCardROI: Sendable {
    let multiplier: Double
    let effectiveSubscriptionUSD: Double
    let monthlySubscriptionUSD: Double
    let isProrated: Bool
    let windowDays: Int

    func badgeText(language: UsageCardLanguage) -> String {
        switch language {
        case .zh:
            if isProrated {
                return String(format: "%.1f× 折算回本", multiplier)
            }
            return String(format: "%.1f× 回本", multiplier)
        case .en:
            if isProrated {
                return String(format: "%.1f× est. ROI", multiplier)
            }
            return String(format: "%.1f× ROI", multiplier)
        }
    }
}

struct UsageCardData: Sendable {
    let range: UsageCardRange
    let startDate: Date
    let endDate: Date
    let generatedAt: Date
    let totalDays: Int
    let activeDays: Int
    let totalCostUSD: Double
    let totalInputTokens: Int64
    let totalCacheReadTokens: Int64
    let totalCacheWriteTokens: Int64
    let totalOutputTokens: Int64
    let totalRequests: Int
    let series: [UsageCardSeriesPoint]
    let providers: [UsageCardProviderItem]
    let topModelsByCost: [UsageCardModelItem]
    let topModelsByTokens: [UsageCardModelItem]
    let roi: UsageCardROI?

    var totalTokens: Int64 {
        totalInputTokens + totalCacheReadTokens + totalCacheWriteTokens + totalOutputTokens
    }

    var cacheHitRate: Double {
        let denom = totalInputTokens + totalCacheReadTokens + totalCacheWriteTokens
        guard denom > 0 else { return 0 }
        return Double(totalCacheReadTokens) / Double(denom)
    }

    var dailyAverageUSD: Double {
        totalDays > 0 ? totalCostUSD / Double(totalDays) : totalCostUSD
    }

    var dailyAverageTokens: Int64 {
        totalDays > 0 ? Int64((Double(totalTokens) / Double(totalDays)).rounded()) : totalTokens
    }

    func topModels(for metric: UsageCardMetric) -> [UsageCardModelItem] {
        metric == .costUSD ? topModelsByCost : topModelsByTokens
    }

    static let empty = UsageCardData(
        range: .days7,
        startDate: Calendar.current.startOfDay(for: Date()),
        endDate: Calendar.current.startOfDay(for: Date()),
        generatedAt: Date(),
        totalDays: 7,
        activeDays: 0,
        totalCostUSD: 0,
        totalInputTokens: 0,
        totalCacheReadTokens: 0,
        totalCacheWriteTokens: 0,
        totalOutputTokens: 0,
        totalRequests: 0,
        series: [],
        providers: [],
        topModelsByCost: [],
        topModelsByTokens: [],
        roi: nil
    )

    func shareSummaryText(config: UsageCardConfig) -> String {
        let lang = config.language
        let period = range.label(language: lang)
        let span = UsageCardFormatter.dateSpan(start: startDate, end: endDate, language: lang)
        let heroValue: String
        let secondaryValue: String
        switch config.metric {
        case .costUSD:
            heroValue = UsageCardFormatter.heroUSD(totalCostUSD)
            secondaryValue = "\(UsageCardFormatter.heroTokens(totalTokens)) tokens"
        case .tokens:
            heroValue = "\(UsageCardFormatter.heroTokens(totalTokens)) tokens"
            secondaryValue = UsageCardFormatter.heroUSD(totalCostUSD)
        }

        let providerLine = providers.prefix(3).map { item in
            let pct = Int((item.share(for: config.metric) * 100).rounded())
            return "\(item.group.displayName) \(pct)%"
        }.joined(separator: " · ")

        var lines: [String] = []
        if lang == .zh {
            var headline = "TokenMeter \(period) AI 编程用量：\(heroValue)（\(secondaryValue)）"
            if config.showROI, let roi {
                headline += " · \(roi.badgeText(language: .zh))"
            }
            lines.append(headline)
            if !providerLine.isEmpty {
                lines.append("\(span)｜\(providerLine)")
            } else {
                lines.append(span)
            }
        } else {
            var headline = "TokenMeter \(period) AI coding usage: \(heroValue) (\(secondaryValue))"
            if config.showROI, let roi {
                headline += " · \(roi.badgeText(language: .en))"
            }
            lines.append(headline)
            if !providerLine.isEmpty {
                lines.append("\(span) | \(providerLine)")
            } else {
                lines.append(span)
            }
        }

        if !config.trimmedHandle.isEmpty {
            lines.append("\(config.trimmedHandle) · tokenmeter.cassianflorin.com")
        } else {
            lines.append("tokenmeter.cassianflorin.com")
        }
        return lines.joined(separator: "\n")
    }
}

// MARK: - Precision Formatting

enum UsageCardFormatter {
    private static let integerFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "en_US_POSIX")
        f.usesGroupingSeparator = true
        f.groupingSeparator = ","
        f.maximumFractionDigits = 0
        return f
    }()

    private static let currencyFormatter2: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "en_US_POSIX")
        f.usesGroupingSeparator = true
        f.groupingSeparator = ","
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return f
    }()

    private static let currencyFormatter0: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "en_US_POSIX")
        f.usesGroupingSeparator = true
        f.groupingSeparator = ","
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = 0
        return f
    }()

    static func heroUSD(_ amount: Double) -> String {
        if amount >= 10_000 {
            let formatted = currencyFormatter0.string(from: NSNumber(value: amount.rounded())) ?? String(format: "%.0f", amount)
            return "$\(formatted)"
        }
        let formatted = currencyFormatter2.string(from: NSNumber(value: amount)) ?? String(format: "%.2f", amount)
        return "$\(formatted)"
    }

    static func compactUSD(_ amount: Double) -> String {
        if amount >= 1_000 {
            let formatted = currencyFormatter0.string(from: NSNumber(value: amount.rounded())) ?? String(format: "%.0f", amount)
            return "$\(formatted)"
        }
        let formatted = currencyFormatter2.string(from: NSNumber(value: amount)) ?? String(format: "%.2f", amount)
        return "$\(formatted)"
    }

    static func heroTokens(_ count: Int64) -> String {
        let d = Double(count)
        if d >= 1_000_000_000 {
            return String(format: "%.2fB", d / 1_000_000_000)
        } else if d >= 100_000_000 {
            return String(format: "%.0fM", d / 1_000_000)
        } else if d >= 1_000_000 {
            return String(format: "%.1fM", d / 1_000_000)
        } else if d >= 10_000 {
            return String(format: "%.1fK", d / 1_000)
        } else if d >= 1_000 {
            return String(format: "%.2fK", d / 1_000)
        } else {
            return integerFormatter.string(from: NSNumber(value: count)) ?? "\(count)"
        }
    }

    static func axisUSD(_ amount: Double) -> String {
        if amount >= 10_000 {
            return String(format: "$%.0fK", amount / 1_000)
        } else if amount >= 1_000 {
            return String(format: "$%.1fK", amount / 1_000)
        } else if amount >= 10 {
            return String(format: "$%.0f", amount)
        } else {
            return String(format: "$%.2f", amount)
        }
    }

    static func integer(_ value: Int) -> String {
        integerFormatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    static func dateSpan(start: Date, end: Date, language: UsageCardLanguage, calendar: Calendar = .current) -> String {
        let sameYear = calendar.component(.year, from: start) == calendar.component(.year, from: end)
        let f1 = DateFormatter()
        let f2 = DateFormatter()
        f1.calendar = calendar
        f2.calendar = calendar

        switch language {
        case .zh:
            f1.locale = Locale(identifier: "en_US_POSIX")
            f2.locale = Locale(identifier: "en_US_POSIX")
            f1.dateFormat = "yyyy.MM.dd"
            f2.dateFormat = sameYear ? "MM.dd" : "yyyy.MM.dd"
            return "\(f1.string(from: start)) – \(f2.string(from: end))"
        case .en:
            f1.locale = Locale(identifier: "en_US_POSIX")
            f2.locale = Locale(identifier: "en_US_POSIX")
            f1.dateFormat = sameYear ? "MMM d" : "MMM d, yyyy"
            f2.dateFormat = "MMM d, yyyy"
            return "\(f1.string(from: start)) – \(f2.string(from: end))"
        }
    }

    static func axisTick(_ date: Date, language: UsageCardLanguage, calendar: Calendar = .current) -> String {
        let f = DateFormatter()
        f.calendar = calendar
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = (language == .zh) ? "M/d" : "MMM d"
        return f.string(from: date)
    }
}

// MARK: - Aggregation Engine Extension

extension UsageScanEngine {
    static func buildCardData(
        raw: RawScanResult?,
        range: UsageCardRange,
        monthlySubscriptionUSD: Double,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> UsageCardData {
        let todayStart = calendar.startOfDay(for: now)

        guard let raw else {
            let fallbackStart = range.startDate(relativeTo: now, calendar: calendar) ?? todayStart
            let dayCount = max(1, (calendar.dateComponents([.day], from: fallbackStart, to: todayStart).day ?? 0) + 1)
            return UsageCardData(
                range: range,
                startDate: fallbackStart,
                endDate: todayStart,
                generatedAt: now,
                totalDays: dayCount,
                activeDays: 0,
                totalCostUSD: 0,
                totalInputTokens: 0,
                totalCacheReadTokens: 0,
                totalCacheWriteTokens: 0,
                totalOutputTokens: 0,
                totalRequests: 0,
                series: [],
                providers: [],
                topModelsByCost: [],
                topModelsByTokens: [],
                roi: nil
            )
        }

        // Resolve exact window bounds [startDay, todayStart] inclusive
        let resolvedStartDay: Date
        if let fixedStart = range.startDate(relativeTo: now, calendar: calendar) {
            resolvedStartDay = calendar.startOfDay(for: fixedStart)
        } else {
            // All time: earliest record's startOfDay (never after todayStart)
            if let earliest = raw.records.map(\.timestamp).min() {
                resolvedStartDay = min(calendar.startOfDay(for: earliest), todayStart)
            } else {
                resolvedStartDay = todayStart
            }
        }

        let startDay = min(resolvedStartDay, todayStart)

        var priceCache: [String: ModelPricing] = [:]
        @inline(__always)
        func cachedPrice(for model: String) -> ModelPricing {
            if let hit = priceCache[model] { return hit }
            let p = raw.pricing.pricing(for: model)
            priceCache[model] = p
            return p
        }

        struct DayBucket {
            var usd: Double = 0
            var tokens: Int64 = 0
            var requests: Int = 0
        }

        struct GroupAcc {
            var cost: Double = 0
            var tokens: Int64 = 0
            var requests: Int = 0
        }

        struct ModelAcc {
            let model: String
            let group: ProviderGroup
            var cost: Double = 0
            var tokens: Int64 = 0
            var requests: Int = 0
        }

        var dayBuckets: [Date: DayBucket] = [:]
        var groupAccs: [ProviderGroup: GroupAcc] = [:]
        var modelAccs: [String: ModelAcc] = [:]

        var totalCost = 0.0
        var totalIn: Int64 = 0
        var totalCacheRead: Int64 = 0
        var totalCacheWrite: Int64 = 0
        var totalOut: Int64 = 0
        var totalRequests = 0

        for rec in raw.records {
            let day = calendar.startOfDay(for: rec.timestamp)
            guard day >= startDay && day <= todayStart else { continue }

            let price = cachedPrice(for: rec.model)
            let cost = price.cost(for: rec)
            let tokens = rec.totalTokens

            totalCost += cost
            totalIn += rec.inputTokens
            totalCacheRead += rec.cacheReadTokens
            totalCacheWrite += rec.cacheWriteTokens
            totalOut += rec.outputTokens
            totalRequests += 1

            var bucket = dayBuckets[day] ?? DayBucket()
            bucket.usd += cost
            bucket.tokens += tokens
            bucket.requests += 1
            dayBuckets[day] = bucket

            let group = rec.source.providerGroup
            var gAcc = groupAccs[group] ?? GroupAcc()
            gAcc.cost += cost
            gAcc.tokens += tokens
            gAcc.requests += 1
            groupAccs[group] = gAcc

            let cleanModel = PricingCatalog.normalizeModelName(rec.model)
            let modelKey = "\(group.rawValue):\(cleanModel)"
            var mAcc = modelAccs[modelKey] ?? ModelAcc(model: cleanModel, group: group)
            mAcc.cost += cost
            mAcc.tokens += tokens
            mAcc.requests += 1
            modelAccs[modelKey] = mAcc
        }

        // Build strictly contiguous daily cumulative series
        var series: [UsageCardSeriesPoint] = []
        var cursor = startDay
        var runningUSD = 0.0
        var runningTokens: Int64 = 0
        var activeDays = 0

        while cursor <= todayStart {
            let bucket = dayBuckets[cursor] ?? DayBucket()
            runningUSD += bucket.usd
            runningTokens += bucket.tokens
            if bucket.requests > 0 || bucket.tokens > 0 {
                activeDays += 1
            }
            series.append(
                UsageCardSeriesPoint(
                    date: cursor,
                    dailyUSD: bucket.usd,
                    dailyTokens: bucket.tokens,
                    dailyRequests: bucket.requests,
                    cumulativeUSD: runningUSD,
                    cumulativeTokens: runningTokens
                )
            )
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }

        let totalDays = max(1, series.count)
        let totalTokens = totalIn + totalCacheRead + totalCacheWrite + totalOut

        let providers: [UsageCardProviderItem] = ProviderGroup.allCases.compactMap { group in
            guard let acc = groupAccs[group], acc.requests > 0 else { return nil }
            let costShare = totalCost > 0 ? acc.cost / totalCost : 0
            let tokenShare = totalTokens > 0 ? Double(acc.tokens) / Double(totalTokens) : 0
            return UsageCardProviderItem(
                group: group,
                costUSD: acc.cost,
                totalTokens: acc.tokens,
                requestCount: acc.requests,
                costShare: costShare,
                tokenShare: tokenShare
            )
        }.sorted { $0.costUSD > $1.costUSD }

        let allModels = modelAccs.values.map {
            UsageCardModelItem(
                model: $0.model,
                group: $0.group,
                costUSD: $0.cost,
                totalTokens: $0.tokens,
                requestCount: $0.requests
            )
        }
        let topModelsByCost = Array(allModels.sorted { $0.costUSD > $1.costUSD }.prefix(3))
        let topModelsByTokens = Array(allModels.sorted { $0.totalTokens > $1.totalTokens }.prefix(3))

        // Rigorous window-aligned ROI calculation
        let roi: UsageCardROI?
        if monthlySubscriptionUSD > 0 && totalCost > 0 {
            let effectiveSub: Double
            let isProrated: Bool
            switch range {
            case .thisMonth, .days30:
                effectiveSub = monthlySubscriptionUSD
                isProrated = false
            case .days7:
                effectiveSub = monthlySubscriptionUSD * (7.0 / 30.0)
                isProrated = true
            case .months3:
                effectiveSub = monthlySubscriptionUSD * 3.0
                isProrated = true
            case .ytd, .all:
                effectiveSub = monthlySubscriptionUSD * max(1.0, Double(totalDays) / 30.0)
                isProrated = true
            }
            if effectiveSub > 0 {
                roi = UsageCardROI(
                    multiplier: totalCost / effectiveSub,
                    effectiveSubscriptionUSD: effectiveSub,
                    monthlySubscriptionUSD: monthlySubscriptionUSD,
                    isProrated: isProrated,
                    windowDays: totalDays
                )
            } else {
                roi = nil
            }
        } else {
            roi = nil
        }

        return UsageCardData(
            range: range,
            startDate: startDay,
            endDate: todayStart,
            generatedAt: raw.scannedAt,
            totalDays: totalDays,
            activeDays: activeDays,
            totalCostUSD: totalCost,
            totalInputTokens: totalIn,
            totalCacheReadTokens: totalCacheRead,
            totalCacheWriteTokens: totalCacheWrite,
            totalOutputTokens: totalOut,
            totalRequests: totalRequests,
            series: series,
            providers: providers,
            topModelsByCost: topModelsByCost,
            topModelsByTokens: topModelsByTokens,
            roi: roi
        )
    }
}
