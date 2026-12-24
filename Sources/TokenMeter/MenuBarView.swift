import SwiftUI
import AppKit

struct MenuBarView: View {
    @ObservedObject var store: UsageStore
    @State private var showingSettings = false
    @State private var showAllModels = false

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider()

            if showingSettings {
                SettingsView(store: store, onDone: { showingSettings = false })
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(spacing: 12) {
                        heroCard
                        dailyTrendCard
                        providerBreakdownCard
                        if !store.snapshot.quotas.isEmpty {
                            quotaCard
                        }
                        modelBreakdownCard
                    }
                    .padding(12)
                }
                .frame(maxHeight: 520)

                Divider()
                footerBar
            }
        }
        .frame(width: 400)
        .background(.ultraThinMaterial)
    }

    // MARK: - Header

    private var headerBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "gauge.with.dots.needle.67percent")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.blue)
                Text("TokenMeter")
                    .font(.system(size: 13, weight: .semibold))
                Text("本地全模型 API 账单")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Spacer()

                Button {
                    store.refresh()
                } label: {
                    if store.isScanning {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.75)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12, weight: .medium))
                    }
                }
                .buttonStyle(.borderless)
                .help("重新扫描本地日志")

                Button {
                    showingSettings.toggle()
                } label: {
                    Image(systemName: showingSettings ? "xmark.circle.fill" : "gearshape")
                        .font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(.borderless)
                .help("订阅费用与设置")
            }

            if !showingSettings {
                Picker("", selection: $store.selectedRange) {
                    ForEach(TimeRange.allCases) { range in
                        Text(range.shortLabel).tag(range)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    // MARK: - Hero Card

    private var heroCard: some View {
        let snap = store.snapshot
        let subTotal = store.totalEffectiveMonthlySubscriptionUSD
        let roiBaseCost = (store.selectedRange == .thisMonth || store.selectedRange == .days30) ? snap.totalCostUSD : store.thisMonthCostUSD
        let roiMultiplier = subTotal > 0 ? (roiBaseCost / subTotal) : 0

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("折合 API 费用（\(store.selectedRange.shortLabel)）")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text(UsageFormatter.usdPrecise(snap.totalCostUSD))
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .monospacedDigit()
                }

                Spacer()

                if subTotal > 0 {
                    VStack(alignment: .trailing, spacing: 3) {
                        HStack(spacing: 4) {
                            Image(systemName: roiMultiplier >= 1.0 ? "arrow.up.right.circle.fill" : "circle.dashed")
                                .font(.system(size: 11))
                            Text(String(format: "%.1f× 回本", roiMultiplier))
                                .font(.system(size: 12, weight: .bold))
                                .monospacedDigit()
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule().fill(roiMultiplier >= 1.0 ? Color.green.opacity(0.16) : Color.orange.opacity(0.16))
                        )
                        .foregroundStyle(roiMultiplier >= 1.0 ? .green : .orange)

                        Text("月订阅 \(UsageFormatter.usd(subTotal))（本月 \(UsageFormatter.usd(store.thisMonthCostUSD))）")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
            }

            HStack(spacing: 0) {
                statMiniChip(title: "总 Token", value: UsageFormatter.tokens(snap.totalTokens))
                Spacer()
                statMiniChip(title: "输入 / 输出", value: "\(UsageFormatter.tokens(snap.totalInputTokens)) / \(UsageFormatter.tokens(snap.totalOutputTokens))")
                Spacer()
                statMiniChip(title: "缓存命中", value: UsageFormatter.percent(snap.cacheHitRate))
                Spacer()
                statMiniChip(title: "调用次数", value: "\(snap.totalRequests)")
            }
            .padding(.top, 2)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.75))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private func statMiniChip(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.system(size: 9.5))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 11.5, weight: .semibold))
                .monospacedDigit()
        }
    }

    // MARK: - Daily Trend

    private var dailyTrendCard: some View {
        let points = store.snapshot.dailyPoints
        let maxVal = max(points.map(\.totalUSD).max() ?? 1.0, 0.01)
        let peakPoint = points.max(by: { $0.totalUSD < $1.totalUSD })

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("近 \(points.count) 天每日折合费用")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if let peak = peakPoint, peak.totalUSD > 0 {
                    Text("峰值 \(peak.label): \(UsageFormatter.usdPrecise(peak.totalUSD))")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }

            HStack(alignment: .bottom, spacing: 4) {
                ForEach(points) { pt in
                    let totalHeight: CGFloat = 54
                    let agyH = CGFloat(pt.antigravityUSD / maxVal) * totalHeight
                    let claudeH = CGFloat(pt.claudeUSD / maxVal) * totalHeight
                    let codexH = CGFloat(pt.codexUSD / maxVal) * totalHeight

                    VStack(spacing: 3) {
                        ZStack(alignment: .bottom) {
                            RoundedRectangle(cornerRadius: 2.5)
                                .fill(Color.primary.opacity(0.05))
                                .frame(height: totalHeight)

                            VStack(spacing: 0) {
                                if codexH > 0.5 {
                                    Rectangle()
                                        .fill(providerColor(.codex))
                                        .frame(height: max(1.5, codexH))
                                }
                                if claudeH > 0.5 {
                                    Rectangle()
                                        .fill(providerColor(.claude))
                                        .frame(height: max(1.5, claudeH))
                                }
                                if agyH > 0.5 {
                                    Rectangle()
                                        .fill(providerColor(.antigravity))
                                        .frame(height: max(1.5, agyH))
                                }
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 2.5))
                        }
                        .help("\(pt.label) · 总计 \(UsageFormatter.usdPrecise(pt.totalUSD))\nAntigravity: \(UsageFormatter.usdPrecise(pt.antigravityUSD))\nClaude Code: \(UsageFormatter.usdPrecise(pt.claudeUSD))\nCodex: \(UsageFormatter.usdPrecise(pt.codexUSD))")

                        Text(shortDayTick(pt.label, index: points.firstIndex(where: { $0.id == pt.id }) ?? 0, count: points.count))
                            .font(.system(size: 8.5))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    .frame(maxWidth: .infinity)
                }
            }

            HStack(spacing: 12) {
                legendDot(color: providerColor(.antigravity), label: "Antigravity")
                legendDot(color: providerColor(.claude), label: "Claude Code")
                legendDot(color: providerColor(.codex), label: "Codex")
                Spacer()
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.65))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }

    private func shortDayTick(_ label: String, index: Int, count: Int) -> String {
        if count <= 7 { return label }
        if index == 0 || index == count - 1 || index % 3 == 0 {
            return label
        }
        return ""
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(label).font(.system(size: 9.5)).foregroundStyle(.secondary)
        }
    }

    // MARK: - Provider Breakdown

    private var providerBreakdownCard: some View {
        let providers = store.snapshot.providers
        let total = max(store.snapshot.totalCostUSD, 0.0001)

        return VStack(alignment: .leading, spacing: 8) {
            Text("按工具拆解")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)

            if providers.isEmpty {
                Text("当前时间范围内暂无调用记录")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 12)
            } else {
                ForEach(providers) { p in
                    let ratio = min(1.0, p.costUSD / total)
                    let subFee = store.effectiveMonthlySubscription(for: p.group)
                    let showROI = (store.selectedRange == .thisMonth || store.selectedRange == .days30) && subFee > 0

                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 6) {
                            Image(systemName: p.group.symbolName)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(providerColor(p.group))
                                .frame(width: 16)

                            Text(p.group.displayName)
                                .font(.system(size: 12.5, weight: .semibold))

                            if showROI {
                                Text(String(format: "%.1f×", p.costUSD / subFee))
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .background(Capsule().fill(providerColor(p.group).opacity(0.15)))
                                    .foregroundStyle(providerColor(p.group))
                                    .monospacedDigit()
                            }

                            Spacer()

                            Text(UsageFormatter.usdPrecise(p.costUSD))
                                .font(.system(size: 12.5, weight: .bold))
                                .monospacedDigit()
                        }

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.primary.opacity(0.08))
                                Capsule()
                                    .fill(providerColor(p.group))
                                    .frame(width: max(3, geo.size.width * ratio))
                            }
                        }
                        .frame(height: 5)

                        HStack(spacing: 8) {
                            Text("\(UsageFormatter.tokens(p.totalTokens)) tok")
                            Text("·")
                            Text("\(p.requestCount) 次")
                            Text("·")
                            Text("缓存 \(UsageFormatter.percent(p.cacheHitRate))")
                            Spacer()
                            Text("占总费 \(UsageFormatter.percent(ratio))")
                        }
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()

                        // Show Orca vs Native breakdown for Antigravity
                        if p.group == .antigravity && !p.subSources.isEmpty {
                            HStack(spacing: 6) {
                                ForEach(p.subSources) { sub in
                                    HStack(spacing: 4) {
                                        Circle()
                                            .fill(sub.source == .antigravityOrca ? Color.cyan : Color.indigo)
                                            .frame(width: 5, height: 5)
                                        Text(sub.source == .antigravityOrca ? "Orca" : "原生")
                                            .font(.system(size: 10, weight: .medium))
                                        Text(UsageFormatter.usdPrecise(sub.costUSD))
                                            .font(.system(size: 10, weight: .semibold))
                                            .monospacedDigit()
                                        Text("(\(sub.requestCount))")
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(.secondary)
                                            .monospacedDigit()
                                    }
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(Color.primary.opacity(0.05))
                                    )
                                }
                                Spacer()
                            }
                            .padding(.top, 1)
                        }
                    }
                    .padding(.vertical, 4)

                    if p.id != providers.last?.id {
                        Divider().opacity(0.45)
                    }
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.65))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }

    // MARK: - Live Quotas (Orca)

    private var quotaCard: some View {
        let mode = store.settings.quotaDisplayMode

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("实时配额窗口")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                HStack(spacing: 2) {
                    ForEach(QuotaDisplayMode.allCases) { item in
                        let selected = mode == item
                        Button {
                            store.settings.quotaDisplayMode = item
                        } label: {
                            Text(item.shortLabel)
                                .font(.system(size: 9.5, weight: selected ? .semibold : .medium))
                                .foregroundStyle(selected ? .primary : .secondary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule()
                                        .fill(selected ? Color.primary.opacity(0.12) : Color.clear)
                                )
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .background(Capsule().fill(Color.primary.opacity(0.05)))
            }

            ForEach(store.snapshot.quotas) { q in
                let displayPct = q.displayPercent(mode: mode)
                let color = quotaColor(q.usedPercent)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text("\(q.providerLabel) · \(q.windowLabel)")
                            .font(.system(size: 11, weight: .medium))
                        Spacer()
                        Text(UsageFormatter.countdown(until: q.resetAt))
                            .font(.system(size: 9.5))
                            .foregroundStyle(.secondary)
                        Text("\(mode.shortLabel) \(String(format: "%.0f%%", displayPct))")
                            .font(.system(size: 10.5, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(color)
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.primary.opacity(0.08))
                            Capsule()
                                .fill(color)
                                .frame(width: max(3, geo.size.width * min(1, displayPct / 100.0)))
                        }
                    }
                    .frame(height: 4.5)
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.65))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }

    // MARK: - Top Models

    private var modelBreakdownCard: some View {
        let allModels = store.snapshot.models
        let visibleModels = showAllModels ? allModels : Array(allModels.prefix(6))

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("模型消耗排行")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if allModels.count > 6 {
                    Button(showAllModels ? "收起" : "展开全部 (\(allModels.count))") {
                        showAllModels.toggle()
                    }
                    .buttonStyle(.borderless)
                    .font(.system(size: 10.5))
                }
            }

            if visibleModels.isEmpty {
                Text("暂无模型记录")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            } else {
                ForEach(visibleModels) { m in
                    HStack(spacing: 6) {
                        Circle()
                            .fill(providerColor(m.group))
                            .frame(width: 6, height: 6)
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(spacing: 4) {
                                Text(m.model)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                if m.isReferencePricing {
                                    Text("参考价")
                                        .font(.system(size: 8.5))
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 0.5)
                                        .background(Capsule().fill(Color.secondary.opacity(0.15)))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Text("\(UsageFormatter.tokens(m.totalTokens)) tok · \(m.requestCount) 次 · 缓存 \(UsageFormatter.percent(m.cacheHitRate))")
                                .font(.system(size: 9.5))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                        Spacer()
                        Text(UsageFormatter.usdPrecise(m.costUSD))
                            .font(.system(size: 11.5, weight: .semibold))
                            .monospacedDigit()
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.65))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }

    // MARK: - Footer

    private var footerBar: some View {
        let c = store.snapshot.scannedFileCounts
        let agyTotal = (c["agy_orca"] ?? 0) + (c["agy_native"] ?? 0)
        let agyOrca = c["agy_orca"] ?? 0
        let claude = c["claude"] ?? 0
        let codex = c["codex"] ?? 0

        return HStack(spacing: 6) {
            Text("已扫 AGY \(agyTotal)(含Orca \(agyOrca)) · Claude \(claude) · Codex \(codex)")
                .font(.system(size: 9.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer()
            Button("退出") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.borderless)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    // MARK: - Colors

    private func providerColor(_ group: ProviderGroup) -> Color {
        switch group {
        case .antigravity: return .blue
        case .claude: return .orange
        case .codex: return .green
        }
    }

    private func quotaColor(_ pct: Double) -> Color {
        if pct >= 85 { return .red }
        if pct >= 60 { return .orange }
        return .green
    }
}
