import Foundation

enum UsageSource: String, Codable, CaseIterable, Identifiable, Sendable {
    case antigravityOrca = "antigravity_orca"
    case antigravityNative = "antigravity_native"
    case claudeCode = "claude_code"
    case codex = "codex"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .antigravityOrca: return "Antigravity (Orca)"
        case .antigravityNative: return "Antigravity (原生)"
        case .claudeCode: return "Claude Code"
        case .codex: return "Codex"
        }
    }

    var providerGroup: ProviderGroup {
        switch self {
        case .antigravityOrca, .antigravityNative: return .antigravity
        case .claudeCode: return .claude
        case .codex: return .codex
        }
    }
}

enum ProviderGroup: String, Codable, CaseIterable, Identifiable, Sendable {
    case antigravity
    case claude
    case codex

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .antigravity: return "Antigravity"
        case .claude: return "Claude Code"
        case .codex: return "Codex"
        }
    }

    var symbolName: String {
        switch self {
        case .antigravity: return "sparkles"
        case .claude: return "brain.head.profile"
        case .codex: return "terminal"
        }
    }
}

struct UsageRecord: Codable, Sendable {
    let timestamp: Date
    let source: UsageSource
    let model: String
    let inputTokens: Int64       // uncached input tokens
    let cacheReadTokens: Int64
    let cacheWriteTokens: Int64
    let outputTokens: Int64      // total output tokens (includes thinking)
    let thinkingTokens: Int64

    var totalTokens: Int64 {
        inputTokens + cacheReadTokens + cacheWriteTokens + outputTokens
    }

    var totalPromptTokens: Int64 {
        inputTokens + cacheReadTokens + cacheWriteTokens
    }
}

enum TimeRange: String, CaseIterable, Identifiable, Codable, Sendable {
    case today = "today"
    case days7 = "7d"
    case thisMonth = "month"
    case days30 = "30d"
    case all = "all"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .today: return "今日"
        case .days7: return "7天"
        case .thisMonth: return "本月"
        case .days30: return "30天"
        case .all: return "全部"
        }
    }

    func startDate(relativeTo now: Date = Date(), calendar: Calendar = .current) -> Date? {
        switch self {
        case .today:
            return calendar.startOfDay(for: now)
        case .days7:
            return calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: now))
        case .thisMonth:
            let comps = calendar.dateComponents([.year, .month], from: now)
            return calendar.date(from: comps)
        case .days30:
            return calendar.date(byAdding: .day, value: -29, to: calendar.startOfDay(for: now))
        case .all:
            return nil
        }
    }
}

enum MenuBarMetric: String, CaseIterable, Identifiable, Codable, Sendable {
    case today
    case days7
    case thisMonth
    case days30

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .today: return "今日费用"
        case .days7: return "近7天费用"
        case .thisMonth: return "本月费用"
        case .days30: return "近30天费用"
        }
    }

    var correspondingRange: TimeRange {
        switch self {
        case .today: return .today
        case .days7: return .days7
        case .thisMonth: return .thisMonth
        case .days30: return .days30
        }
    }
}

struct QuotaReading: Identifiable, Sendable {
    let id: String
    let providerLabel: String
    let windowLabel: String
    let usedPercent: Double
    let sampledAt: Date
    let resetAt: Date?
    let sourceLabel: String

    var remainingPercent: Double {
        max(0, min(100, 100.0 - usedPercent))
    }

    func displayPercent(mode: QuotaDisplayMode) -> Double {
        mode == .used ? usedPercent : remainingPercent
    }

    var shortWindowTag: String {
        if windowLabel.contains("5h") { return "5h" }
        if windowLabel.contains("周") { return "周" }
        if windowLabel.contains("月") { return "月" }
        if windowLabel.contains("日") { return "日" }
        return windowLabel
    }

    var isExpired: Bool {
        if let resetAt {
            return Date() > resetAt
        }
        return false
    }
}

enum QuotaDisplayMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case used
    case remaining

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .used: return "已用比例（默认）"
        case .remaining: return "剩余比例"
        }
    }

    var shortLabel: String {
        switch self {
        case .used: return "已用"
        case .remaining: return "剩余"
        }
    }
}

struct ModelPricing: Codable, Equatable, Sendable {
    var inputPerMillion: Double
    var outputPerMillion: Double
    var cacheReadPerMillion: Double
    var cacheWritePerMillion: Double
    var isReferenceEstimate: Bool

    func cost(for record: UsageRecord) -> Double {
        let inCost = Double(record.inputTokens) * inputPerMillion / 1_000_000.0
        let outCost = Double(record.outputTokens) * outputPerMillion / 1_000_000.0
        let cacheReadCost = Double(record.cacheReadTokens) * cacheReadPerMillion / 1_000_000.0
        let cacheWriteCost = Double(record.cacheWriteTokens) * cacheWritePerMillion / 1_000_000.0
        return inCost + outCost + cacheReadCost + cacheWriteCost
    }
}

struct DetectedSubscription: Codable, Equatable, Sendable {
    let group: ProviderGroup
    let planName: String
    let rawIdentifier: String
    let monthlyUSD: Double
    let sourceLabel: String
    let isAutoDetected: Bool
}

enum AntigravityPlanTier: String, CaseIterable, Identifiable, Codable, Sendable {
    case free
    case pro
    case ultra
    case custom

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .free: return "免费"
        case .pro: return "Pro $20"
        case .ultra: return "Ultra $250"
        case .custom: return "自定义"
        }
    }

    var badgeLabel: String {
        switch self {
        case .free: return "Free"
        case .pro: return "Pro"
        case .ultra: return "Ultra"
        case .custom: return "自定义"
        }
    }

    func monthlyUSD(customValue: Double) -> Double {
        switch self {
        case .free: return 0
        case .pro: return 20
        case .ultra: return 250
        case .custom: return max(0, customValue)
        }
    }
}

enum IslandScreenPreference: String, CaseIterable, Identifiable, Codable, Sendable {
    case notchPreferred
    case externalPreferred
    case followMouse

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .notchPreferred: return "内置刘海屏优先"
        case .externalPreferred: return "外接屏优先"
        case .followMouse: return "跟随鼠标屏幕"
        }
    }
}

struct AppSettings: Codable, Equatable, Sendable {
    var autoDetectSubscriptions: Bool = true
    var antigravityTier: AntigravityPlanTier = .pro
    var antigravityMonthlyUSD: Double = 20.0
    var claudeMonthlyUSD: Double = 20.0
    var codexMonthlyUSD: Double = 20.0
    // Optional per-provider manual override when autoDetectSubscriptions is enabled
    var claudeCustomOverrideUSD: Double? = nil
    var codexCustomOverrideUSD: Double? = nil
    var menuBarMetric: MenuBarMetric = .thisMonth
    var refreshIntervalMinutes: Int = 5
    var enableDynamicIsland: Bool = true
    var alwaysShowNotchWings: Bool = true
    var islandScreen: IslandScreenPreference = .notchPreferred
    var quotaDisplayMode: QuotaDisplayMode = .used

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let hasAutoFlag = c.contains(.autoDetectSubscriptions)
        autoDetectSubscriptions = try c.decodeIfPresent(Bool.self, forKey: .autoDetectSubscriptions) ?? true
        antigravityMonthlyUSD = try c.decodeIfPresent(Double.self, forKey: .antigravityMonthlyUSD) ?? 20.0
        claudeMonthlyUSD = try c.decodeIfPresent(Double.self, forKey: .claudeMonthlyUSD) ?? 20.0
        codexMonthlyUSD = try c.decodeIfPresent(Double.self, forKey: .codexMonthlyUSD) ?? 20.0
        claudeCustomOverrideUSD = try c.decodeIfPresent(Double.self, forKey: .claudeCustomOverrideUSD)
        codexCustomOverrideUSD = try c.decodeIfPresent(Double.self, forKey: .codexCustomOverrideUSD)

        if let decodedTier = try c.decodeIfPresent(AntigravityPlanTier.self, forKey: .antigravityTier) {
            antigravityTier = decodedTier
        } else {
            // Smooth migration from previous settings.json
            if abs(antigravityMonthlyUSD - 0) < 0.01 {
                antigravityTier = .free
            } else if abs(antigravityMonthlyUSD - 20) < 0.01 {
                antigravityTier = .pro
            } else if abs(antigravityMonthlyUSD - 250) < 0.01 {
                antigravityTier = .ultra
            } else {
                antigravityTier = .custom
            }
        }

        // If upgrading from v1 settings where user explicitly set Claude to $0, preserve that override
        if !hasAutoFlag && claudeCustomOverrideUSD == nil && abs(claudeMonthlyUSD - 0) < 0.01 {
            claudeCustomOverrideUSD = 0
        }

        menuBarMetric = try c.decodeIfPresent(MenuBarMetric.self, forKey: .menuBarMetric) ?? .thisMonth
        refreshIntervalMinutes = try c.decodeIfPresent(Int.self, forKey: .refreshIntervalMinutes) ?? 5
        enableDynamicIsland = try c.decodeIfPresent(Bool.self, forKey: .enableDynamicIsland) ?? true
        alwaysShowNotchWings = try c.decodeIfPresent(Bool.self, forKey: .alwaysShowNotchWings) ?? true
        islandScreen = try c.decodeIfPresent(IslandScreenPreference.self, forKey: .islandScreen) ?? .notchPreferred
        quotaDisplayMode = try c.decodeIfPresent(QuotaDisplayMode.self, forKey: .quotaDisplayMode) ?? .used
    }

    var totalMonthlySubscriptionUSD: Double {
        antigravityMonthlyUSD + claudeMonthlyUSD + codexMonthlyUSD
    }

    func monthlySubscription(for group: ProviderGroup) -> Double {
        switch group {
        case .antigravity: return antigravityMonthlyUSD
        case .claude: return claudeMonthlyUSD
        case .codex: return codexMonthlyUSD
        }
    }
}

struct ProviderSummary: Identifiable, Sendable {
    let group: ProviderGroup
    let costUSD: Double
    let inputTokens: Int64
    let cacheReadTokens: Int64
    let cacheWriteTokens: Int64
    let outputTokens: Int64
    let thinkingTokens: Int64
    let requestCount: Int
    let subSources: [SourceSummary]

    var id: String { group.rawValue }
    var totalTokens: Int64 { inputTokens + cacheReadTokens + cacheWriteTokens + outputTokens }
    var cacheHitRate: Double {
        let denom = inputTokens + cacheReadTokens + cacheWriteTokens
        guard denom > 0 else { return 0 }
        return Double(cacheReadTokens) / Double(denom)
    }
}

struct SourceSummary: Identifiable, Sendable {
    let source: UsageSource
    let costUSD: Double
    let totalTokens: Int64
    let requestCount: Int

    var id: String { source.rawValue }
}

struct ModelSummary: Identifiable, Sendable {
    let model: String
    let group: ProviderGroup
    let costUSD: Double
    let inputTokens: Int64
    let cacheReadTokens: Int64
    let cacheWriteTokens: Int64
    let outputTokens: Int64
    let requestCount: Int
    let isReferencePricing: Bool

    var id: String { "\(group.rawValue):\(model)" }
    var totalTokens: Int64 { inputTokens + cacheReadTokens + cacheWriteTokens + outputTokens }
    var cacheHitRate: Double {
        let denom = inputTokens + cacheReadTokens + cacheWriteTokens
        guard denom > 0 else { return 0 }
        return Double(cacheReadTokens) / Double(denom)
    }
}

struct DailyCostPoint: Identifiable, Sendable {
    let date: Date
    let label: String
    let totalUSD: Double
    let antigravityUSD: Double
    let claudeUSD: Double
    let codexUSD: Double

    var id: Date { date }
}

struct UsageSnapshot: Sendable {
    let generatedAt: Date
    let totalCostUSD: Double
    let totalInputTokens: Int64
    let totalCacheReadTokens: Int64
    let totalCacheWriteTokens: Int64
    let totalOutputTokens: Int64
    let totalThinkingTokens: Int64
    let totalRequests: Int
    let providers: [ProviderSummary]
    let models: [ModelSummary]
    let dailyPoints: [DailyCostPoint]
    let quotas: [QuotaReading]
    let scannedFileCounts: [String: Int]

    var totalTokens: Int64 {
        totalInputTokens + totalCacheReadTokens + totalCacheWriteTokens + totalOutputTokens
    }

    var cacheHitRate: Double {
        let denom = totalInputTokens + totalCacheReadTokens + totalCacheWriteTokens
        guard denom > 0 else { return 0 }
        return Double(totalCacheReadTokens) / Double(denom)
    }

    static let empty = UsageSnapshot(
        generatedAt: Date(),
        totalCostUSD: 0,
        totalInputTokens: 0,
        totalCacheReadTokens: 0,
        totalCacheWriteTokens: 0,
        totalOutputTokens: 0,
        totalThinkingTokens: 0,
        totalRequests: 0,
        providers: [],
        models: [],
        dailyPoints: [],
        quotas: [],
        scannedFileCounts: [:]
    )
}
