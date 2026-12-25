import SwiftUI
import AppKit

// MARK: - Pure-Vector Palette per Tier (ImageRenderer Safe — Zero Materials)

private struct UsageCardPalette {
    let backgroundGradient: [Color]
    let ambientGlow: Color
    let secondaryGlow: Color
    let surfaceFill: Color
    let surfaceBorder: Color
    let outerBorder: Color
    let primaryText: Color
    let secondaryText: Color
    let tertiaryText: Color
    let divider: Color
    let badgeFill: Color
    let badgeBorder: Color
    let badgeText: Color
    let curveStart: Color
    let curveEnd: Color
    let curveAreaTop: Color
    let curveAreaBottom: Color
    let gridLine: Color
    let roiFill: Color
    let roiBorder: Color
    let roiText: Color
    let barTrack: Color
    let dotGlow: Color
    let gaugeTrack: Color
    let gaugeNeedle: Color
    let showBlueprintGrid: Bool

    static func palette(for tier: UsageCardTier) -> UsageCardPalette {
        switch tier {
        case .white:
            return UsageCardPalette(
                backgroundGradient: [
                    Color(red: 0.992, green: 0.995, blue: 1.0),
                    Color(red: 0.955, green: 0.968, blue: 0.985),
                    Color(red: 0.928, green: 0.945, blue: 0.968)
                ],
                ambientGlow: Color(red: 0.145, green: 0.388, blue: 0.922).opacity(0.085),
                secondaryGlow: Color(red: 0.06, green: 0.72, blue: 0.85).opacity(0.055),
                surfaceFill: Color.white.opacity(0.86),
                surfaceBorder: Color(red: 0.059, green: 0.090, blue: 0.165).opacity(0.08),
                outerBorder: Color(red: 0.059, green: 0.090, blue: 0.165).opacity(0.11),
                primaryText: Color(red: 0.059, green: 0.090, blue: 0.165),
                secondaryText: Color(red: 0.278, green: 0.333, blue: 0.412),
                tertiaryText: Color(red: 0.420, green: 0.475, blue: 0.553),
                divider: Color(red: 0.059, green: 0.090, blue: 0.165).opacity(0.09),
                badgeFill: Color(red: 0.059, green: 0.090, blue: 0.165).opacity(0.06),
                badgeBorder: Color(red: 0.059, green: 0.090, blue: 0.165).opacity(0.12),
                badgeText: Color(red: 0.12, green: 0.17, blue: 0.27),
                curveStart: Color(red: 0.145, green: 0.388, blue: 0.922),
                curveEnd: Color(red: 0.04, green: 0.58, blue: 0.82),
                curveAreaTop: Color(red: 0.145, green: 0.388, blue: 0.922).opacity(0.18),
                curveAreaBottom: Color(red: 0.145, green: 0.388, blue: 0.922).opacity(0.005),
                gridLine: Color(red: 0.059, green: 0.090, blue: 0.165).opacity(0.08),
                roiFill: Color(red: 0.06, green: 0.62, blue: 0.36).opacity(0.12),
                roiBorder: Color(red: 0.06, green: 0.62, blue: 0.36).opacity(0.28),
                roiText: Color(red: 0.04, green: 0.48, blue: 0.28),
                barTrack: Color(red: 0.059, green: 0.090, blue: 0.165).opacity(0.08),
                dotGlow: Color(red: 0.145, green: 0.388, blue: 0.922).opacity(0.32),
                gaugeTrack: Color(red: 0.059, green: 0.090, blue: 0.165).opacity(0.16),
                gaugeNeedle: Color(red: 0.059, green: 0.090, blue: 0.165),
                showBlueprintGrid: false
            )

        case .black:
            return UsageCardPalette(
                backgroundGradient: [
                    Color(red: 0.082, green: 0.094, blue: 0.130),
                    Color(red: 0.042, green: 0.049, blue: 0.072),
                    Color(red: 0.020, green: 0.024, blue: 0.036)
                ],
                ambientGlow: Color(red: 0.23, green: 0.51, blue: 0.98).opacity(0.22),
                secondaryGlow: Color(red: 0.13, green: 0.83, blue: 0.93).opacity(0.09),
                surfaceFill: Color.white.opacity(0.055),
                surfaceBorder: Color.white.opacity(0.085),
                outerBorder: Color.white.opacity(0.14),
                primaryText: Color(red: 0.97, green: 0.98, blue: 1.0),
                secondaryText: Color(red: 0.69, green: 0.74, blue: 0.82),
                tertiaryText: Color(red: 0.49, green: 0.54, blue: 0.63),
                divider: Color.white.opacity(0.09),
                badgeFill: Color.white.opacity(0.09),
                badgeBorder: Color.white.opacity(0.17),
                badgeText: Color(red: 0.92, green: 0.95, blue: 1.0),
                curveStart: Color(red: 0.23, green: 0.51, blue: 0.98),
                curveEnd: Color(red: 0.13, green: 0.83, blue: 0.93),
                curveAreaTop: Color(red: 0.23, green: 0.56, blue: 0.98).opacity(0.24),
                curveAreaBottom: Color(red: 0.13, green: 0.83, blue: 0.93).opacity(0.005),
                gridLine: Color.white.opacity(0.08),
                roiFill: Color(red: 0.13, green: 0.77, blue: 0.37).opacity(0.16),
                roiBorder: Color(red: 0.24, green: 0.86, blue: 0.48).opacity(0.32),
                roiText: Color(red: 0.34, green: 0.91, blue: 0.56),
                barTrack: Color.white.opacity(0.09),
                dotGlow: Color(red: 0.13, green: 0.83, blue: 0.93).opacity(0.55),
                gaugeTrack: Color.white.opacity(0.22),
                gaugeNeedle: Color.white,
                showBlueprintGrid: false
            )

        case .blue:
            return UsageCardPalette(
                backgroundGradient: [
                    Color(red: 0.055, green: 0.176, blue: 0.416),
                    Color(red: 0.039, green: 0.208, blue: 0.502),
                    Color(red: 0.024, green: 0.098, blue: 0.255)
                ],
                ambientGlow: Color(red: 0.22, green: 0.74, blue: 0.98).opacity(0.26),
                secondaryGlow: Color(red: 0.34, green: 0.58, blue: 1.0).opacity(0.16),
                surfaceFill: Color(red: 0.02, green: 0.08, blue: 0.20).opacity(0.36),
                surfaceBorder: Color(red: 0.49, green: 0.83, blue: 0.99).opacity(0.20),
                outerBorder: Color(red: 0.56, green: 0.86, blue: 1.0).opacity(0.28),
                primaryText: Color.white,
                secondaryText: Color(red: 0.76, green: 0.87, blue: 0.99),
                tertiaryText: Color(red: 0.56, green: 0.73, blue: 0.94),
                divider: Color.white.opacity(0.12),
                badgeFill: Color(red: 0.22, green: 0.74, blue: 0.98).opacity(0.18),
                badgeBorder: Color(red: 0.49, green: 0.83, blue: 0.99).opacity(0.38),
                badgeText: Color(red: 0.88, green: 0.96, blue: 1.0),
                curveStart: Color(red: 0.22, green: 0.74, blue: 0.98),
                curveEnd: Color(red: 0.65, green: 0.92, blue: 1.0),
                curveAreaTop: Color(red: 0.22, green: 0.74, blue: 0.98).opacity(0.28),
                curveAreaBottom: Color(red: 0.22, green: 0.74, blue: 0.98).opacity(0.01),
                gridLine: Color.white.opacity(0.11),
                roiFill: Color(red: 0.22, green: 0.90, blue: 0.62).opacity(0.18),
                roiBorder: Color(red: 0.40, green: 0.95, blue: 0.74).opacity(0.36),
                roiText: Color(red: 0.55, green: 0.98, blue: 0.80),
                barTrack: Color.white.opacity(0.12),
                dotGlow: Color(red: 0.49, green: 0.83, blue: 0.99).opacity(0.65),
                gaugeTrack: Color.white.opacity(0.26),
                gaugeNeedle: Color.white,
                showBlueprintGrid: true
            )
        }
    }
}

// MARK: - Main Pure-Vector Share Card

struct UsageCardCanvasView: View {
    let data: UsageCardData
    let config: UsageCardConfig

    private var tier: UsageCardTier { config.effectiveTier(for: data) }
    private var palette: UsageCardPalette { UsageCardPalette.palette(for: tier) }
    private var lang: UsageCardLanguage { config.language }
    private var isSquare: Bool { config.aspect == .square }
    private var isStory: Bool { config.aspect == .story }
    private var sortedProviders: [UsageCardProviderItem] {
        data.providers.sorted { $0.share(for: config.metric) > $1.share(for: config.metric) }
    }
    private var showROIActive: Bool {
        config.showROI && data.roi != nil
    }
    private var topModels: [UsageCardModelItem] {
        config.showTopModels ? data.topModels(for: config.metric) : []
    }

    var body: some View {
        ZStack {
            cardBackground

            VStack(alignment: .leading, spacing: sectionSpacing) {
                headerSection

                if isStory {
                    Spacer(minLength: 10)
                }

                heroSection

                if isStory {
                    Spacer(minLength: 8)
                }

                cumulativeChartCard

                providerBreakdownCard

                if !topModels.isEmpty {
                    topModelsSection
                }

                if isStory {
                    Spacer(minLength: 16)
                } else if isSquare {
                    Spacer(minLength: 0)
                }

                footerSection
            }
            .padding(.horizontal, isSquare ? 24 : 28)
            .padding(.top, isStory ? 34 : (isSquare ? 20 : 26))
            .padding(.bottom, isStory ? 28 : (isSquare ? 16 : 22))
        }
        .frame(width: UsageCardAspect.logicalWidth, height: config.aspect.fixedHeight, alignment: .top)
        .clipped()
    }

    private var sectionSpacing: CGFloat {
        if isSquare { return 9 }
        if isStory { return 20 }
        return 14
    }

    // MARK: - Background Layers

    private var cardBackground: some View {
        ZStack {
            LinearGradient(
                colors: palette.backgroundGradient,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Top-right soft radial bloom
            RadialGradient(
                colors: [palette.ambientGlow, .clear],
                center: UnitPoint(x: 0.88, y: 0.08),
                startRadius: 10,
                endRadius: isStory ? 440 : 320
            )

            // Lower-left subtle balancing glow
            RadialGradient(
                colors: [palette.secondaryGlow, .clear],
                center: UnitPoint(x: 0.14, y: 0.90),
                startRadius: 8,
                endRadius: 280
            )

            // Precision faint coordinate grid exclusively for Apex Blue flagship tier
            if palette.showBlueprintGrid {
                Canvas { context, size in
                    let step: CGFloat = 36
                    var path = Path()
                    var x: CGFloat = step
                    while x < size.width {
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x, y: size.height))
                        x += step
                    }
                    var y: CGFloat = step
                    while y < size.height {
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: size.width, y: y))
                        y += step
                    }
                    context.stroke(path, with: .color(.white.opacity(0.032)), lineWidth: 0.5)
                }
                .allowsHitTesting(false)
            }

            // Crisp hairline perimeter
            Rectangle()
                .strokeBorder(palette.outerBorder, lineWidth: 1)
                .allowsHitTesting(false)
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        HStack(alignment: .center, spacing: 8) {
            HStack(spacing: 8) {
                TokenMeterGlyphMark(palette: palette)
                    .frame(width: isSquare ? 22 : 24, height: isSquare ? 22 : 24)

                Text("TokenMeter")
                    .font(.system(size: isSquare ? 14.5 : 15.5, weight: .bold))
                    .foregroundStyle(palette.primaryText)

                Text(tier.badgeLabel(language: lang))
                    .font(.system(size: 9.5, weight: .bold))
                    .tracking(lang == .en ? 0.8 : 0.4)
                    .foregroundStyle(palette.badgeText)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2.5)
                    .background(
                        Capsule()
                            .fill(palette.badgeFill)
                            .overlay(Capsule().strokeBorder(palette.badgeBorder, lineWidth: 0.75))
                    )
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 2) {
                Text(UsageCardFormatter.dateSpan(start: data.startDate, end: data.endDate, language: lang))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(palette.secondaryText)
                    .monospacedDigit()

                if !config.trimmedHandle.isEmpty {
                    Text(config.trimmedHandle)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(palette.tertiaryText)
                        .lineLimit(1)
                }
            }
        }
    }

    // MARK: - Hero Metric & Telemetry Strip

    private var heroSection: some View {
        let heroText = config.metric == .costUSD
            ? UsageCardFormatter.heroUSD(data.totalCostUSD)
            : UsageCardFormatter.heroTokens(data.totalTokens)

        let complementaryLabel = lang == .zh
            ? (config.metric == .costUSD ? "总 Token" : "折合 API 费用")
            : (config.metric == .costUSD ? "Total Tokens" : "Est. API Value")
        let complementaryValue = config.metric == .costUSD
            ? UsageCardFormatter.heroTokens(data.totalTokens)
            : UsageCardFormatter.heroUSD(data.totalCostUSD)

        let cacheLabel = lang == .zh ? "缓存命中" : "Cache Hit"
        let reqLabel = lang == .zh ? "调用次数" : "Requests"
        let daysLabel = lang == .zh ? "活跃天数" : "Active Days"

        return VStack(alignment: .leading, spacing: isSquare ? 6 : 10) {
            HStack(alignment: .center, spacing: 8) {
                Text(config.metric.heroEyebrow(range: config.range, language: lang))
                    .font(.system(size: isSquare ? 10 : 10.5, weight: .semibold))
                    .tracking(lang == .en ? 0.9 : 0.3)
                    .foregroundStyle(palette.secondaryText)

                Spacer(minLength: 6)

                if showROIActive, let roi = data.roi {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 9, weight: .bold))
                        Text(roi.badgeText(language: lang))
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                    }
                    .foregroundStyle(palette.roiText)
                    .padding(.horizontal, 8.5)
                    .padding(.vertical, 3.5)
                    .background(
                        Capsule()
                            .fill(palette.roiFill)
                            .overlay(Capsule().strokeBorder(palette.roiBorder, lineWidth: 0.8))
                    )
                }
            }

            Text(heroText)
                .font(.system(size: isStory ? 62 : (isSquare ? 42 : 52), weight: .bold, design: .rounded))
                .foregroundStyle(palette.primaryText)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            HStack(spacing: 0) {
                telemetryItem(label: complementaryLabel, value: complementaryValue)
                Spacer(minLength: 8)
                telemetryItem(label: cacheLabel, value: UsageFormatter.percent(data.cacheHitRate))
                Spacer(minLength: 8)
                telemetryItem(label: reqLabel, value: UsageCardFormatter.integer(data.totalRequests))
                Spacer(minLength: 8)
                telemetryItem(label: daysLabel, value: "\(data.activeDays)/\(data.totalDays)")
            }
            .padding(.top, isSquare ? 1 : 2)
        }
    }

    private func telemetryItem(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: isSquare ? 9 : 9.5, weight: .medium))
                .foregroundStyle(palette.tertiaryText)
            Text(value)
                .font(.system(size: isSquare ? 12.5 : 13.5, weight: .semibold, design: .rounded))
                .foregroundStyle(palette.primaryText)
                .monospacedDigit()
        }
    }

    // MARK: - Cumulative Monotone Curve Card

    private var cumulativeChartCard: some View {
        let title = lang == .zh ? "累计趋势" : "CUMULATIVE CURVE"
        let avgText: String
        if config.metric == .costUSD {
            avgText = lang == .zh
                ? "日均 \(UsageCardFormatter.compactUSD(data.dailyAverageUSD))"
                : "Avg \(UsageCardFormatter.compactUSD(data.dailyAverageUSD))/d"
        } else {
            avgText = lang == .zh
                ? "日均 \(UsageCardFormatter.heroTokens(data.dailyAverageTokens))"
                : "Avg \(UsageCardFormatter.heroTokens(data.dailyAverageTokens))/d"
        }

        let values: [Double] = data.series.map {
            config.metric == .costUSD ? $0.cumulativeUSD : Double($0.cumulativeTokens)
        }
        let maxVal = values.max() ?? 0
        let chartHeight: CGFloat = isStory ? 236 : (isSquare ? 88 : 136)

        return VStack(alignment: .leading, spacing: isSquare ? 5 : 8) {
            HStack {
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(lang == .en ? 0.8 : 0.2)
                    .foregroundStyle(palette.secondaryText)
                Spacer()
                Text(avgText)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(palette.tertiaryText)
                    .monospacedDigit()
            }

            CumulativeCurveCanvas(
                values: values,
                maxValue: maxVal,
                metric: config.metric,
                palette: palette,
                emptyLabel: lang == .zh ? "所选时间范围内暂无用量记录" : "No usage recorded in this period"
            )
            .frame(height: chartHeight)

            // X-Axis ticks (Start / Mid / End) aligned to the plot area (excluding right Y-axis label column)
            HStack {
                Text(UsageCardFormatter.axisTick(data.startDate, language: lang))
                Spacer()
                if data.series.count >= 3 {
                    let mid = data.series[data.series.count / 2].date
                    Text(UsageCardFormatter.axisTick(mid, language: lang))
                    Spacer()
                }
                Text(UsageCardFormatter.axisTick(data.endDate, language: lang))
            }
            .padding(.trailing, 46)
            .font(.system(size: 9, weight: .medium))
            .foregroundStyle(palette.tertiaryText)
            .monospacedDigit()
        }
        .padding(.horizontal, isSquare ? 12 : 14)
        .padding(.vertical, isSquare ? 9 : 12)
        .background(cardSurface)
    }

    // MARK: - Provider Breakdown Card

    private var providerBreakdownCard: some View {
        let title = lang == .zh ? "按工具分布" : "PROVIDER BREAKDOWN"
        let providers = sortedProviders

        return VStack(alignment: .leading, spacing: isSquare ? 6 : 9) {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .tracking(lang == .en ? 0.8 : 0.2)
                .foregroundStyle(palette.secondaryText)

            if providers.isEmpty {
                Text(lang == .zh ? "暂无工具调用记录" : "No provider activity")
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.tertiaryText)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, isSquare ? 6 : 12)
            } else {
                // Proportional stacked capsule bar
                GeometryReader { geo in
                    let totalW = geo.size.width
                    let gaps = CGFloat(max(0, providers.count - 1)) * 2.5
                    let usableW = max(1, totalW - gaps)

                    HStack(spacing: 2.5) {
                        ForEach(providers) { item in
                            let rawShare = max(0, min(1, item.share(for: config.metric)))
                            Capsule()
                                .fill(providerColor(item.group))
                                .frame(width: max(providers.count > 1 ? 4 : 0, usableW * rawShare))
                        }
                    }
                    .frame(width: totalW, height: isSquare ? 6 : 7, alignment: .leading)
                    .background(Capsule().fill(palette.barTrack))
                }
                .frame(height: isSquare ? 6 : 7)

                VStack(spacing: isSquare ? 4 : 7) {
                    ForEach(providers) { item in
                        let share = item.share(for: config.metric)
                        let primary = config.metric == .costUSD
                            ? UsageCardFormatter.compactUSD(item.costUSD)
                            : UsageCardFormatter.heroTokens(item.totalTokens)
                        let secondary = config.metric == .costUSD
                            ? UsageCardFormatter.heroTokens(item.totalTokens)
                            : UsageCardFormatter.compactUSD(item.costUSD)

                        HStack(spacing: 7) {
                            Circle()
                                .fill(providerColor(item.group))
                                .frame(width: 7, height: 7)

                            Text(item.group.displayName)
                                .font(.system(size: isSquare ? 11 : 12, weight: .semibold))
                                .foregroundStyle(palette.primaryText)

                            Text(UsageFormatter.percent(share))
                                .font(.system(size: isSquare ? 9.5 : 10, weight: .semibold))
                                .foregroundStyle(palette.secondaryText)
                                .monospacedDigit()
                                .padding(.horizontal, 5.5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(palette.barTrack))

                            Spacer(minLength: 6)

                            Text(secondary)
                                .font(.system(size: isSquare ? 10 : 10.5, weight: .medium))
                                .foregroundStyle(palette.tertiaryText)
                                .monospacedDigit()

                            Text(primary)
                                .font(.system(size: isSquare ? 11.5 : 12.5, weight: .bold, design: .rounded))
                                .foregroundStyle(palette.primaryText)
                                .monospacedDigit()
                                .frame(minWidth: 58, alignment: .trailing)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, isSquare ? 12 : 14)
        .padding(.vertical, isSquare ? 9 : 12)
        .background(cardSurface)
    }

    // MARK: - Optional Top 3 Models

    private var topModelsSection: some View {
        let title = lang == .zh ? "Top 模型" : "TOP MODELS"

        return VStack(alignment: .leading, spacing: isSquare ? 5 : 7) {
            Text(title)
                .font(.system(size: isSquare ? 9 : 10, weight: .semibold))
                .tracking(lang == .en ? 0.8 : 0.2)
                .foregroundStyle(palette.secondaryText)

            if isSquare {
                // Compact 3-column horizontal chip strip keeps 1:1 square strictly <= 540pt
                HStack(spacing: 6) {
                    ForEach(topModels) { item in
                        let val = config.metric == .costUSD
                            ? UsageCardFormatter.compactUSD(item.costUSD)
                            : UsageCardFormatter.heroTokens(item.totalTokens)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(providerColor(item.group))
                                    .frame(width: 5, height: 5)
                                Text(item.model)
                                    .font(.system(size: 9.5, weight: .medium))
                                    .foregroundStyle(palette.primaryText)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            Text(val)
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                .foregroundStyle(palette.secondaryText)
                                .monospacedDigit()
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(palette.barTrack.opacity(0.65))
                        )
                    }
                }
            } else {
                VStack(spacing: 5.5) {
                    ForEach(topModels) { item in
                        let val = config.metric == .costUSD
                            ? UsageCardFormatter.compactUSD(item.costUSD)
                            : UsageCardFormatter.heroTokens(item.totalTokens)
                        HStack(spacing: 7) {
                            Circle()
                                .fill(providerColor(item.group))
                                .frame(width: 6, height: 6)
                            Text(item.model)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(palette.primaryText)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer(minLength: 6)
                            Text("\(UsageCardFormatter.integer(item.requestCount)) req")
                                .font(.system(size: 9.5))
                                .foregroundStyle(palette.tertiaryText)
                                .monospacedDigit()
                            Text(val)
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .foregroundStyle(palette.primaryText)
                                .monospacedDigit()
                                .frame(minWidth: 54, alignment: .trailing)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, isSquare ? 12 : 14)
        .padding(.vertical, isSquare ? 7 : 11)
        .background(cardSurface)
    }

    // MARK: - Footer

    private var footerSection: some View {
        let disclosure: String
        if let roi = data.roi, showROIActive {
            if lang == .zh {
                let subStr = UsageCardFormatter.compactUSD(roi.effectiveSubscriptionUSD)
                disclosure = roi.isProrated
                    ? "按公开 API 单价折算 · 订阅按窗口折算 \(subStr)"
                    : "按公开 API 单价折算 · 月订阅 \(subStr)"
            } else {
                let subStr = UsageCardFormatter.compactUSD(roi.effectiveSubscriptionUSD)
                disclosure = roi.isProrated
                    ? "Public API rates · prorated sub \(subStr)"
                    : "Public API rates · monthly sub \(subStr)"
            }
        } else {
            disclosure = lang == .zh ? "按公开 API 单价折算 · 本地只读统计" : "Estimated at public API rates · local-only"
        }

        return VStack(spacing: isSquare ? 6 : 9) {
            Rectangle()
                .fill(palette.divider)
                .frame(height: 0.75)

            HStack(spacing: 6) {
                Text(disclosure)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(palette.tertiaryText)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text("tokenmeter.cassianflorin.com")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundStyle(palette.secondaryText.opacity(0.82))
                    .lineLimit(1)
            }
        }
    }

    private var cardSurface: some View {
        RoundedRectangle(cornerRadius: isSquare ? 12 : 14, style: .continuous)
            .fill(palette.surfaceFill)
            .overlay(
                RoundedRectangle(cornerRadius: isSquare ? 12 : 14, style: .continuous)
                    .strokeBorder(palette.surfaceBorder, lineWidth: 0.8)
            )
    }

    private func providerColor(_ group: ProviderGroup) -> Color {
        switch group {
        case .antigravity: return Color(red: 0.231, green: 0.510, blue: 0.965) // #3B82F6
        case .claude:      return Color(red: 0.976, green: 0.451, blue: 0.086) // #F97316
        case .codex:       return Color(red: 0.133, green: 0.773, blue: 0.369) // #22C55E
        }
    }
}

// MARK: - Precision Vector Gauge Brand Mark

private struct TokenMeterGlyphMark: View {
    let palette: UsageCardPalette

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height * 0.54)
            let radius = min(size.width, size.height) * 0.39
            let start = Angle.degrees(145)
            let end = Angle.degrees(395)
            let activeEnd = Angle.degrees(325)

            var bgRect = Path()
            bgRect.addRoundedRect(in: CGRect(origin: .zero, size: size), cornerSize: CGSize(width: size.width * 0.26, height: size.height * 0.26))
            context.fill(bgRect, with: .color(palette.badgeFill))
            context.stroke(bgRect, with: .color(palette.badgeBorder), lineWidth: 0.8)

            var track = Path()
            track.addArc(center: center, radius: radius, startAngle: start, endAngle: end, clockwise: false)
            context.stroke(track, with: .color(palette.gaugeTrack), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))

            var active = Path()
            active.addArc(center: center, radius: radius, startAngle: start, endAngle: activeEnd, clockwise: false)
            context.stroke(
                active,
                with: .linearGradient(
                    Gradient(colors: [palette.curveStart, palette.curveEnd]),
                    startPoint: CGPoint(x: 0, y: size.height),
                    endPoint: CGPoint(x: size.width, y: 0)
                ),
                style: StrokeStyle(lineWidth: 2.2, lineCap: .round)
            )

            let rad = activeEnd.radians
            let tip = CGPoint(x: center.x + cos(rad) * radius * 0.74, y: center.y + sin(rad) * radius * 0.74)
            var needle = Path()
            needle.move(to: center)
            needle.addLine(to: tip)
            context.stroke(needle, with: .color(palette.gaugeNeedle), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))

            let dot = CGRect(x: center.x - 1.6, y: center.y - 1.6, width: 3.2, height: 3.2)
            context.fill(Path(ellipseIn: dot), with: .color(palette.curveStart))
        }
    }
}

// MARK: - Monotone Cubic Hermite Cumulative Curve (Strictly Non-Decreasing)

private struct CumulativeCurveCanvas: View {
    let values: [Double]
    let maxValue: Double
    let metric: UsageCardMetric
    let palette: UsageCardPalette
    let emptyLabel: String

    var body: some View {
        ZStack(alignment: .center) {
            Canvas { context, size in
                let labelReserve: CGFloat = 46
                let padTop: CGFloat = 8
                let padBottom: CGFloat = 6
                let plotLeft: CGFloat = 2
                let plotRight: CGFloat = max(plotLeft + 20, size.width - labelReserve)
                let plotW = plotRight - plotLeft
                let plotH = max(16, size.height - padTop - padBottom)
                let bottomY = padTop + plotH

                // Guide lines (0%, 50%, 100%)
                let levels: [(ratio: CGFloat, label: String)] = maxValue > 0 ? [
                    (1.0, formatAxis(maxValue)),
                    (0.5, formatAxis(maxValue * 0.5)),
                    (0.0, metric == .costUSD ? "$0" : "0")
                ] : [
                    (0.0, metric == .costUSD ? "$0" : "0")
                ]

                for lvl in levels {
                    let y = bottomY - lvl.ratio * plotH
                    var dashPath = Path()
                    dashPath.move(to: CGPoint(x: plotLeft, y: y))
                    dashPath.addLine(to: CGPoint(x: plotRight, y: y))
                    context.stroke(
                        dashPath,
                        with: .color(palette.gridLine),
                        style: StrokeStyle(lineWidth: 0.75, dash: lvl.ratio == 0 ? [] : [3, 3.5])
                    )

                    let txt = Text(lvl.label)
                        .font(.system(size: 8.5, weight: .medium, design: .rounded))
                        .foregroundColor(palette.tertiaryText)
                    context.draw(
                        txt,
                        at: CGPoint(x: size.width - 1, y: y),
                        anchor: .trailing
                    )
                }

                guard maxValue > 0 else { return }

                // Prepare strictly non-decreasing sample points
                let rawSeries: [Double]
                if values.isEmpty {
                    rawSeries = [0, 0]
                } else if values.count == 1 {
                    rawSeries = [0, max(0, values[0])]
                } else {
                    rawSeries = values.map { max(0, $0) }
                }

                let denomX = CGFloat(max(1, rawSeries.count - 1))
                let points: [CGPoint] = rawSeries.enumerated().map { idx, val in
                    let x = plotLeft + (CGFloat(idx) / denomX) * plotW
                    let normY = CGFloat(min(1.0, max(0.0, val / maxValue)))
                    let y = bottomY - normY * plotH
                    return CGPoint(x: x, y: y)
                }

                let curvePath = Self.monotoneCubicPath(through: points)

                // Area fill beneath curve
                var areaPath = curvePath
                if let last = points.last, let first = points.first {
                    areaPath.addLine(to: CGPoint(x: last.x, y: bottomY))
                    areaPath.addLine(to: CGPoint(x: first.x, y: bottomY))
                    areaPath.closeSubpath()
                }
                context.fill(
                    areaPath,
                    with: .linearGradient(
                        Gradient(colors: [palette.curveAreaTop, palette.curveAreaBottom]),
                        startPoint: CGPoint(x: plotLeft, y: padTop),
                        endPoint: CGPoint(x: plotLeft, y: bottomY)
                    )
                )

                // Soft luminous stroke halo behind curve
                context.stroke(
                    curvePath,
                    with: .color(palette.dotGlow.opacity(0.32)),
                    style: StrokeStyle(lineWidth: 5.5, lineCap: .round, lineJoin: .round)
                )

                // Primary vector curve stroke
                context.stroke(
                    curvePath,
                    with: .linearGradient(
                        Gradient(colors: [palette.curveStart, palette.curveEnd]),
                        startPoint: CGPoint(x: plotLeft, y: bottomY),
                        endPoint: CGPoint(x: plotRight, y: padTop)
                    ),
                    style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round)
                )

                // Glowing terminal dot
                if let endPt = points.last {
                    let outerHalo = CGRect(x: endPt.x - 8, y: endPt.y - 8, width: 16, height: 16)
                    context.fill(Path(ellipseIn: outerHalo), with: .color(palette.dotGlow.opacity(0.35)))

                    let ring = CGRect(x: endPt.x - 4.2, y: endPt.y - 4.2, width: 8.4, height: 8.4)
                    context.fill(Path(ellipseIn: ring), with: .color(palette.curveEnd))

                    let core = CGRect(x: endPt.x - 1.9, y: endPt.y - 1.9, width: 3.8, height: 3.8)
                    context.fill(Path(ellipseIn: core), with: .color(.white))
                }
            }

            if maxValue <= 0 {
                Text(emptyLabel)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(palette.tertiaryText)
            }
        }
    }

    private func formatAxis(_ value: Double) -> String {
        switch metric {
        case .costUSD:
            return UsageCardFormatter.axisUSD(value)
        case .tokens:
            return UsageCardFormatter.heroTokens(Int64(value.rounded()))
        }
    }

    /// Fritsch–Carlson monotone cubic Hermite spline.
    /// Guarantees zero overshoot and preserves monotonicity for cumulative curves.
    private static func monotoneCubicPath(through points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)

        let n = points.count
        guard n > 1 else { return path }
        if n == 2 {
            path.addLine(to: points[1])
            return path
        }

        var dx = [CGFloat](repeating: 0, count: n - 1)
        var dy = [CGFloat](repeating: 0, count: n - 1)
        var slopes = [CGFloat](repeating: 0, count: n - 1)

        for i in 0..<(n - 1) {
            dx[i] = max(0.0001, points[i + 1].x - points[i].x)
            dy[i] = points[i + 1].y - points[i].y
            slopes[i] = dy[i] / dx[i]
        }

        var tangents = [CGFloat](repeating: 0, count: n)
        tangents[0] = slopes[0]
        tangents[n - 1] = slopes[n - 2]

        for i in 1..<(n - 1) {
            let s0 = slopes[i - 1]
            let s1 = slopes[i]
            if s0 * s1 <= 0 {
                tangents[i] = 0
            } else {
                tangents[i] = (s0 + s1) * 0.5
            }
        }

        for i in 0..<(n - 1) {
            let s = slopes[i]
            if abs(s) < 0.00001 {
                tangents[i] = 0
                tangents[i + 1] = 0
            } else {
                let a = tangents[i] / s
                let b = tangents[i + 1] / s
                let mag = a * a + b * b
                if mag > 9.0 {
                    let tau = 3.0 / sqrt(mag)
                    tangents[i] = tau * a * s
                    tangents[i + 1] = tau * b * s
                }
            }
        }

        for i in 0..<(n - 1) {
            let p0 = points[i]
            let p1 = points[i + 1]
            let h = dx[i]
            let c1 = CGPoint(x: p0.x + h / 3.0, y: p0.y + tangents[i] * h / 3.0)
            let c2 = CGPoint(x: p1.x - h / 3.0, y: p1.y - tangents[i + 1] * h / 3.0)
            path.addCurve(to: p1, control1: c1, control2: c2)
        }

        return path
    }
}

// MARK: - 1080px Retina ImageRenderer

enum UsageCardRenderer {
    @MainActor
    static func renderCGImage(data: UsageCardData, config: UsageCardConfig) -> CGImage? {
        let effectiveTier = config.effectiveTier(for: data)
        let cardView = UsageCardCanvasView(data: data, config: config)
            .environment(\.colorScheme, effectiveTier == .white ? .light : .dark)

        let renderer = ImageRenderer(content: cardView)
        renderer.scale = 2.0
        renderer.proposedSize = ProposedViewSize(
            width: UsageCardAspect.logicalWidth,
            height: config.aspect.fixedHeight
        )
        return renderer.cgImage
    }

    @MainActor
    static func renderPNGData(data: UsageCardData, config: UsageCardConfig) -> Data? {
        guard let cg = renderCGImage(data: data, config: config) else { return nil }
        let rep = NSBitmapImageRep(cgImage: cg)
        return rep.representation(using: .png, properties: [:])
    }

    @MainActor
    static func renderNSImage(data: UsageCardData, config: UsageCardConfig) -> NSImage? {
        guard let cg = renderCGImage(data: data, config: config) else { return nil }
        let size = NSSize(width: CGFloat(cg.width) / 2.0, height: CGFloat(cg.height) / 2.0)
        return NSImage(cgImage: cg, size: size)
    }
}
