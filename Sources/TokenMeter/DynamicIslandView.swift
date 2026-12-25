import SwiftUI
import AppKit

struct DynamicIslandRootView: View {
    @ObservedObject var store: UsageStore
    @ObservedObject var controller: NotchWindowController
    @ObservedObject var updater: UpdaterController
    @State private var showAllModels = false

    private var islandSize: CGSize { controller.currentIslandSize }

    private var topEarRadius: CGFloat {
        switch controller.phase {
        case .collapsed: return controller.hasPhysicalNotch ? 8 : 6
        case .peeking: return 12
        case .expanded: return 16
        }
    }

    private var bottomCornerRadius: CGFloat {
        switch controller.phase {
        case .collapsed: return controller.hasPhysicalNotch ? 11 : 12
        case .peeking: return 20
        case .expanded: return 26
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear

            let shape = NotchShape(topCornerRadius: topEarRadius, bottomCornerRadius: bottomCornerRadius)
            // Hardware-friendly clip matching the inner body of NotchShape (avoids offscreen CAShapeLayer mask over NSScrollView)
            let contentClip = UnevenRoundedRectangle(
                topLeadingRadius: 0,
                bottomLeadingRadius: bottomCornerRadius,
                bottomTrailingRadius: bottomCornerRadius,
                topTrailingRadius: 0,
                style: .continuous
            )

            ZStack(alignment: .top) {
                // Pure vector black notch silhouette — ZERO per-frame Gaussian blur shadow!
                shape
                    .fill(Color.black)

                islandShell
                    .frame(width: islandSize.width, height: islandSize.height, alignment: .top)
                    .clipShape(contentClip)
                    .overlay(
                        shape
                            .stroke(
                                Color.white.opacity(controller.phase == .collapsed ? 0.10 : 0.16),
                                lineWidth: 0.9
                            )
                            .allowsHitTesting(false)
                    )
            }
            .frame(width: islandSize.width, height: islandSize.height, alignment: .top)
            .animation(.spring(response: 0.20, dampingFraction: 0.92), value: store.settings.alwaysShowNotchWings)
        }
        .frame(width: controller.canvasWidth, height: controller.canvasHeight, alignment: .top)
        .preferredColorScheme(.dark)
    }

    // MARK: - Island Content Switcher

    @ViewBuilder
    private var islandShell: some View {
        switch controller.phase {
        case .collapsed:
            collapsedView
                .transition(.identity)
        case .peeking:
            peekingView
                .frame(width: controller.peekingSize.width, height: controller.peekingSize.height, alignment: .top)
                .transition(.identity)
        case .expanded:
            expandedView
                .frame(width: controller.expandedSize.width, height: controller.expandedSize.height, alignment: .top)
                .transition(.identity)
        }
    }

    // MARK: - 1. Collapsed Ambient Pill

    private var collapsedView: some View {
        let snap = store.snapshot
        let sub = store.totalEffectiveMonthlySubscriptionUSD
        let roiBase = (store.selectedRange == .thisMonth || store.selectedRange == .days30) ? snap.totalCostUSD : store.thisMonthCostUSD
        let roi = sub > 0 ? (roiBase / sub) : 0

        return Group {
            if controller.hasPhysicalNotch {
                if store.settings.alwaysShowNotchWings {
                    HStack(spacing: 0) {
                        // Left wing flanking the hardware notch
                        HStack(spacing: 5) {
                            Circle()
                                .fill(store.isScanning ? Color.cyan : Color.blue)
                                .frame(width: 5.5, height: 5.5)
                                .shadow(color: .blue.opacity(0.8), radius: 3)
                            Text(UsageFormatter.usd(store.menuBarCostUSD))
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.95))
                                .monospacedDigit()
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.leading, 14)
                        .padding(.trailing, 8)

                        // Center hardware notch spacer
                        Spacer()
                            .frame(width: controller.physicalNotchWidth)

                        // Right wing flanking the hardware notch
                        HStack(spacing: 4) {
                            if sub > 0 {
                                Text(String(format: "%.1f×", roi))
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .foregroundStyle(roi >= 1 ? Color.green : Color.orange)
                                    .monospacedDigit()
                            } else {
                                Text("API")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.65))
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, 8)
                        .padding(.trailing, 14)
                    }
                    .frame(height: controller.physicalNotchHeight)
                } else {
                    // Stealth mode: flush inside the physical notch
                    Color.clear
                        .frame(height: controller.physicalNotchHeight)
                }
            } else {
                // External monitor top-center floating Dynamic Island capsule
                HStack(spacing: 7) {
                    Circle()
                        .fill(store.isScanning ? Color.cyan : Color.blue)
                        .frame(width: 6, height: 6)
                        .shadow(color: .blue.opacity(0.75), radius: 3)

                    if store.settings.alwaysShowNotchWings {
                        Text(UsageFormatter.usd(store.menuBarCostUSD))
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .monospacedDigit()

                        if sub > 0 {
                            Text("·")
                                .foregroundStyle(.white.opacity(0.3))
                            Text(String(format: "%.1f× 回本", roi))
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                .foregroundStyle(roi >= 1 ? Color.green : Color.orange)
                                .monospacedDigit()
                        }
                    } else {
                        Text("TokenMeter")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                }
                .padding(.horizontal, 16)
                .frame(height: islandSize.height)
            }
        }
    }

    // MARK: - 2. Hover Peek Card

    private var peekingView: some View {
        let snap = store.snapshot
        let sub = store.totalEffectiveMonthlySubscriptionUSD
        let isMonthlyROI = (store.selectedRange == .thisMonth || store.selectedRange == .days30)
        let roiBase = isMonthlyROI ? snap.totalCostUSD : store.thisMonthCostUSD
        let roi = sub > 0 ? (roiBase / sub) : 0
        let providers = snap.providers
        let agyProvider = providers.first { $0.group == .antigravity }
        let claudeProvider = providers.first { $0.group == .claude }
        let codexProvider = providers.first { $0.group == .codex }
        let topQuotas = Array(snap.quotas.prefix(3))

        return VStack(spacing: 12) {
            // Top bar flanking notch / bezel
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "gauge.with.dots.needle.67percent")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.blue)
                    Text("TokenMeter")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.9))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                Spacer()
                HStack(spacing: 4) {
                    Text("点击展开")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.white.opacity(0.48))
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.48))
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, controller.hasPhysicalNotch ? 10 : 11)

            // Main summary strip — 100% synced with selectedRange inside Expanded view
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(UsageFormatter.usdPrecise(snap.totalCostUSD))
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .monospacedDigit()
                        Text(store.selectedRange.shortLabel)
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.5))
                    }
                    if store.selectedRange == .today {
                        Text("本月 \(UsageFormatter.usdPrecise(store.thisMonthCostUSD)) · \(UsageFormatter.tokens(snap.totalTokens)) tok")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.white.opacity(0.55))
                            .monospacedDigit()
                    } else {
                        Text("今日 \(UsageFormatter.usdPrecise(store.todayCostUSD)) · \(UsageFormatter.tokens(snap.totalTokens)) tok")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.white.opacity(0.55))
                            .monospacedDigit()
                    }
                }

                Spacer()

                if sub > 0 {
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(String(format: isMonthlyROI ? "%.1f× 回本" : "%.1f× 本月回本", roi))
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(roi >= 1 ? .green : .orange)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill((roi >= 1 ? Color.green : Color.orange).opacity(0.18)))
                            .monospacedDigit()
                        Text("月订阅 \(UsageFormatter.usd(sub))")
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                }
            }
            .padding(.horizontal, 28)

            // Spacious single-line provider pills (match active providers inside Expanded) + quota pill
            HStack(spacing: 8) {
                if let agy = agyProvider, agy.costUSD > 0 {
                    peekProviderChip(name: "AGY", cost: agy.costUSD, color: .blue)
                }
                if let codex = codexProvider, codex.costUSD > 0 {
                    peekProviderChip(name: "Codex", cost: codex.costUSD, color: .green)
                }
                if let claude = claudeProvider, claude.costUSD > 0 {
                    peekProviderChip(name: "Claude", cost: claude.costUSD, color: .orange)
                }
                if providers.isEmpty {
                    Text("当前区间暂无记录")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.white.opacity(0.45))
                }

                Spacer(minLength: 4)

                if let q = topQuotas.first {
                    let mode = store.settings.quotaDisplayMode
                    let shownPct = Int(q.displayPercent(mode: mode).rounded())
                    HStack(spacing: 4) {
                        Text(q.shortWindowTag)
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.48))
                        Text(mode == .used ? "用\(shownPct)%" : "剩\(shownPct)%")
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .foregroundStyle(quotaColor(q.usedPercent))
                            .monospacedDigit()
                    }
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color.white.opacity(0.08)))
                }
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 16)
        }
    }

    private func peekProviderChip(name: String, cost: Double, color: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 5.5, height: 5.5)
            Text(name)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.72))
            Text(UsageFormatter.usdCompact(cost))
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .monospacedDigit()
        }
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Capsule().fill(Color.white.opacity(0.08)))
    }

    // MARK: - 3. Expanded Full Island

    private var expandedView: some View {
        VStack(spacing: 0) {
            expandedHeader

            if controller.showingSettings {
                ScrollView(.vertical, showsIndicators: true) {
                    SettingsView(store: store, controller: controller, updater: updater, onDone: {
                        controller.showingSettings = false
                    })
                }
            } else {
                // Time range pills — full-cell hit area via contentShape(Rectangle())
                HStack(spacing: 4) {
                    ForEach(TimeRange.allCases) { range in
                        let selected = store.selectedRange == range
                        Button {
                            store.selectedRange = range
                        } label: {
                            Text(range.shortLabel)
                                .font(.system(size: 11, weight: selected ? .semibold : .medium))
                                .foregroundStyle(selected ? .white : .white.opacity(0.6))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(selected ? Color.white.opacity(0.18) : Color.white.opacity(0.001))
                                )
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color.white.opacity(0.06))
                )
                .padding(.horizontal, 22)
                .padding(.bottom, 10)

                ScrollView(.vertical, showsIndicators: true) {
                    VStack(spacing: 10) {
                        if let newVer = updater.availableVersion {
                            updateBanner(version: newVer)
                        }
                        heroCard
                        dailyTrendCard
                        providerBreakdownCard
                        if !store.snapshot.quotas.isEmpty {
                            quotaCard
                        }
                        modelBreakdownCard
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 10)
                }

                expandedFooter
            }
        }
    }

    private var expandedHeader: some View {
        HStack(spacing: 0) {
            // Left of physical notch — strictly single-line so it never wraps or hits the camera housing
            HStack(spacing: 6) {
                Image(systemName: "gauge.with.dots.needle.67percent")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.blue)
                Text("TokenMeter")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if controller.hasPhysicalNotch {
                Spacer().frame(width: max(188, controller.physicalNotchWidth + 6))
            } else {
                Spacer(minLength: 16)
            }

            // Right of physical notch: actions with generous 24x24 hit targets
            HStack(spacing: 3) {
                Button {
                    store.refresh()
                } label: {
                    Group {
                        if store.isScanning {
                            ProgressView()
                                .controlSize(.small)
                                .scaleEffect(0.65)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.78))
                        }
                    }
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("刷新本地日志")

                Button {
                    controller.isPinned.toggle()
                } label: {
                    Image(systemName: controller.isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(controller.isPinned ? .blue : .white.opacity(0.78))
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(controller.isPinned ? "取消固定" : "固定展开")

                Button {
                    controller.toggleSettings()
                } label: {
                    Image(systemName: controller.showingSettings ? "slider.horizontal.3" : "gearshape")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(controller.showingSettings ? .blue : .white.opacity(0.78))
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("设置")

                Button {
                    controller.collapse()
                } label: {
                    Image(systemName: "chevron.up.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.5))
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("收起回刘海")
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, 20)
        .padding(.top, controller.hasPhysicalNotch ? 6 : 10)
        .padding(.bottom, 10)
    }

    private func updateBanner(version: String) -> some View {
        Button {
            updater.checkForUpdates()
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.blue)
                Text("发现新版本 v\(version)")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white)
                Spacer()
                HStack(spacing: 3) {
                    Text("立即更新")
                        .font(.system(size: 10.5, weight: .semibold))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                }
                .foregroundStyle(.blue)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.blue.opacity(0.14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Color.blue.opacity(0.32), lineWidth: 0.75)
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Expanded Cards (OLED Dark Theme)

    private var heroCard: some View {
        let snap = store.snapshot
        let subTotal = store.totalEffectiveMonthlySubscriptionUSD
        let roiBase = (store.selectedRange == .thisMonth || store.selectedRange == .days30) ? snap.totalCostUSD : store.thisMonthCostUSD
        let roiMultiplier = subTotal > 0 ? (roiBase / subTotal) : 0

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("折合 API 费用 · \(store.selectedRange.shortLabel)")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                    Text(UsageFormatter.usdPrecise(snap.totalCostUSD))
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                }

                Spacer()

                if subTotal > 0 {
                    VStack(alignment: .trailing, spacing: 3) {
                        HStack(spacing: 4) {
                            Image(systemName: roiMultiplier >= 1.0 ? "arrow.up.right.circle.fill" : "circle.dashed")
                                .font(.system(size: 11))
                            Text(String(format: "%.1f× 回本", roiMultiplier))
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .monospacedDigit()
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill((roiMultiplier >= 1.0 ? Color.green : Color.orange).opacity(0.18)))
                        .foregroundStyle(roiMultiplier >= 1.0 ? .green : .orange)

                        Text("月订阅 \(UsageFormatter.usd(subTotal))（本月 \(UsageFormatter.usd(store.thisMonthCostUSD))）")
                            .font(.system(size: 9.5))
                            .foregroundStyle(.white.opacity(0.45))
                            .monospacedDigit()
                    }
                }
            }

            HStack(spacing: 0) {
                darkMiniStat(title: "总 Token", value: UsageFormatter.tokens(snap.totalTokens))
                Spacer()
                darkMiniStat(title: "输入 / 输出", value: "\(UsageFormatter.tokens(snap.totalInputTokens)) / \(UsageFormatter.tokens(snap.totalOutputTokens))")
                Spacer()
                darkMiniStat(title: "缓存命中", value: UsageFormatter.percent(snap.cacheHitRate))
                Spacer()
                darkMiniStat(title: "调用次数", value: "\(snap.totalRequests)")
            }
        }
        .padding(12)
        .background(islandCardBackground)
    }

    private func darkMiniStat(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.system(size: 9.5))
                .foregroundStyle(.white.opacity(0.45))
            Text(value)
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.92))
                .monospacedDigit()
        }
    }

    private var dailyTrendCard: some View {
        let points = store.snapshot.dailyPoints
        let maxVal = max(points.map(\.totalUSD).max() ?? 1.0, 0.01)
        let peakPoint = points.max(by: { $0.totalUSD < $1.totalUSD })

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("近 \(points.count) 天每日折合费用")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
                Spacer()
                if let peak = peakPoint, peak.totalUSD > 0 {
                    Text("峰值 \(peak.label): \(UsageFormatter.usdPrecise(peak.totalUSD))")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.5))
                        .monospacedDigit()
                }
            }

            HStack(alignment: .bottom, spacing: 4) {
                ForEach(Array(points.enumerated()), id: \.element.id) { idx, pt in
                    let totalHeight: CGFloat = 52
                    let agyH = CGFloat(pt.antigravityUSD / maxVal) * totalHeight
                    let claudeH = CGFloat(pt.claudeUSD / maxVal) * totalHeight
                    let codexH = CGFloat(pt.codexUSD / maxVal) * totalHeight

                    VStack(spacing: 3) {
                        ZStack(alignment: .bottom) {
                            RoundedRectangle(cornerRadius: 2.5)
                                .fill(Color.white.opacity(0.06))
                                .frame(height: totalHeight)

                            VStack(spacing: 0) {
                                if codexH > 0.5 {
                                    Rectangle().fill(providerColor(.codex)).frame(height: max(1.5, codexH))
                                }
                                if claudeH > 0.5 {
                                    Rectangle().fill(providerColor(.claude)).frame(height: max(1.5, claudeH))
                                }
                                if agyH > 0.5 {
                                    Rectangle().fill(providerColor(.antigravity)).frame(height: max(1.5, agyH))
                                }
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 2.5))
                        }

                        Text(shortDayTick(pt.label, index: idx, count: points.count))
                            .font(.system(size: 8.5))
                            .foregroundStyle(.white.opacity(0.45))
                            .monospacedDigit()
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .frame(height: 11)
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
        .padding(11)
        .background(islandCardBackground)
    }

    private func shortDayTick(_ label: String, index: Int, count: Int) -> String {
        if count <= 7 { return label }
        if index == 0 || index == count - 1 || (index % 3 == 0 && index < count - 2) { return label }
        return ""
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(label).font(.system(size: 9.5)).foregroundStyle(.white.opacity(0.5))
        }
    }

    private var providerBreakdownCard: some View {
        let providers = store.snapshot.providers
        let total = max(store.snapshot.totalCostUSD, 0.0001)

        return VStack(alignment: .leading, spacing: 8) {
            Text("按工具拆解")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(0.6))

            if providers.isEmpty {
                Text("当前时间范围内暂无调用记录")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.45))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 10)
            } else {
                ForEach(providers) { p in
                    let ratio = min(1.0, p.costUSD / total)
                    let subFee = store.effectiveMonthlySubscription(for: p.group)
                    let planBadge = store.effectivePlanBadge(for: p.group)
                    let showROI = (store.selectedRange == .thisMonth || store.selectedRange == .days30) && subFee > 0

                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 6) {
                            Image(systemName: p.group.symbolName)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(providerColor(p.group))
                                .frame(width: 16)

                            Text(p.group.displayName)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(.white)

                            if let planBadge, !planBadge.isEmpty {
                                Text(planBadge)
                                    .font(.system(size: 9, weight: .medium))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .background(Capsule().fill(Color.white.opacity(0.09)))
                                    .foregroundStyle(.white.opacity(0.68))
                            }

                            if showROI {
                                Text(String(format: "%.1f×", p.costUSD / subFee))
                                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 5.5)
                                    .padding(.vertical, 1.5)
                                    .background(Capsule().fill(providerColor(p.group).opacity(0.20)))
                                    .foregroundStyle(providerColor(p.group))
                                    .monospacedDigit()
                            }

                            Spacer()

                            Text(UsageFormatter.usdPrecise(p.costUSD))
                                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .monospacedDigit()
                        }

                        fastProgressBar(ratio: ratio, color: providerColor(p.group), height: 5)

                        HStack(spacing: 7) {
                            Text("\(UsageFormatter.tokens(p.totalTokens)) tok")
                            Text("·")
                            Text("\(p.requestCount) 次")
                            Text("·")
                            Text("缓存 \(UsageFormatter.percent(p.cacheHitRate))")
                            Spacer()
                            Text("占总费 \(UsageFormatter.percent(ratio))")
                        }
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.5))
                        .monospacedDigit()

                        if p.group == .antigravity && !p.subSources.isEmpty {
                            HStack(spacing: 6) {
                                ForEach(p.subSources) { sub in
                                    HStack(spacing: 4) {
                                        Circle()
                                            .fill(sub.source == .antigravityOrca ? Color.cyan : Color.indigo)
                                            .frame(width: 5, height: 5)
                                        Text(sub.source == .antigravityOrca ? "Orca" : "原生")
                                            .font(.system(size: 10, weight: .medium))
                                            .foregroundStyle(.white.opacity(0.75))
                                        Text(UsageFormatter.usdPrecise(sub.costUSD))
                                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                                            .foregroundStyle(.white)
                                            .monospacedDigit()
                                        Text("(\(sub.requestCount))")
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(.white.opacity(0.45))
                                            .monospacedDigit()
                                    }
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(Color.white.opacity(0.07))
                                    )
                                }
                                Spacer()
                            }
                            .padding(.top, 1)
                        }
                    }
                    .padding(.vertical, 3)

                    if p.id != providers.last?.id {
                        Divider().overlay(Color.white.opacity(0.08))
                    }
                }
            }
        }
        .padding(11)
        .background(islandCardBackground)
    }

    private var quotaCard: some View {
        let mode = store.settings.quotaDisplayMode

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("实时配额窗口")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
                Spacer()
                HStack(spacing: 2) {
                    ForEach(QuotaDisplayMode.allCases) { item in
                        let selected = mode == item
                        Button {
                            store.settings.quotaDisplayMode = item
                        } label: {
                            Text(item.shortLabel)
                                .font(.system(size: 9.5, weight: selected ? .semibold : .medium))
                                .foregroundStyle(selected ? .white : .white.opacity(0.5))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2.5)
                                .background(
                                    Capsule()
                                        .fill(selected ? Color.white.opacity(0.18) : Color.clear)
                                )
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .background(Capsule().fill(Color.white.opacity(0.06)))
            }

            ForEach(store.snapshot.quotas) { q in
                let displayPct = q.displayPercent(mode: mode)
                let color = quotaColor(q.usedPercent)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text("\(q.providerLabel) · \(q.windowLabel)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.88))
                        Spacer()
                        Text(UsageFormatter.countdown(until: q.resetAt))
                            .font(.system(size: 9.5))
                            .foregroundStyle(.white.opacity(0.45))
                        Text("\(mode.shortLabel) \(String(format: "%.0f%%", displayPct))")
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(color)
                    }

                    fastProgressBar(ratio: displayPct / 100.0, color: color, height: 4.5)
                }
            }
        }
        .padding(11)
        .background(islandCardBackground)
    }

    private var modelBreakdownCard: some View {
        let allModels = store.snapshot.models
        let visibleModels = showAllModels ? allModels : Array(allModels.prefix(6))

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("模型消耗排行")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
                Spacer()
                if allModels.count > 6 {
                    Button {
                        showAllModels.toggle()
                    } label: {
                        Text(showAllModels ? "收起" : "展开全部 (\(allModels.count))")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.blue)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }

            if visibleModels.isEmpty {
                Text("暂无模型记录")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.white.opacity(0.45))
                    .padding(.vertical, 6)
            } else {
                ForEach(visibleModels) { m in
                    HStack(spacing: 6) {
                        Circle().fill(providerColor(m.group)).frame(width: 6, height: 6)
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(spacing: 4) {
                                Text(m.model)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.92))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                if m.isReferencePricing {
                                    Text("参考价")
                                        .font(.system(size: 8.5))
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 0.5)
                                        .background(Capsule().fill(Color.white.opacity(0.10)))
                                        .foregroundStyle(.white.opacity(0.55))
                                }
                            }
                            Text("\(UsageFormatter.tokens(m.totalTokens)) tok · \(m.requestCount) 次 · 缓存 \(UsageFormatter.percent(m.cacheHitRate))")
                                .font(.system(size: 9.5))
                                .foregroundStyle(.white.opacity(0.45))
                                .monospacedDigit()
                        }
                        Spacer()
                        Text(UsageFormatter.usdPrecise(m.costUSD))
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .monospacedDigit()
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .padding(11)
        .background(islandCardBackground)
    }

    private var expandedFooter: some View {
        let c = store.snapshot.scannedFileCounts
        let agyTotal = (c["agy_orca"] ?? 0) + (c["agy_native"] ?? 0)
        let agyOrca = c["agy_orca"] ?? 0
        let claude = c["claude"] ?? 0
        let codex = c["codex"] ?? 0

        return HStack(spacing: 6) {
            Text("已扫 AGY \(agyTotal)(含Orca \(agyOrca)) · Claude \(claude) · Codex \(codex)")
                .font(.system(size: 9.5))
                .foregroundStyle(.white.opacity(0.42))
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer()
            Button {
                controller.openUsageCard()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 9.5, weight: .semibold))
                    Text("分享卡片")
                        .font(.system(size: 10, weight: .medium))
                }
                .foregroundStyle(.white.opacity(0.75))
                .padding(.horizontal, 8)
                .padding(.vertical, 3.5)
                .background(
                    Capsule()
                        .fill(Color.white.opacity(0.08))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.10), lineWidth: 0.6))
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("生成用量分享卡片（1080px PNG）")
            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Text("退出")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.white.opacity(0.55))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 9)
        .background(Color.white.opacity(0.03))
    }

    // MARK: - Helpers

    private var islandCardBackground: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.white.opacity(0.065))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.07), lineWidth: 0.75)
            )
    }

    private func providerColor(_ group: ProviderGroup) -> Color {
        switch group {
        case .antigravity: return .blue
        case .claude: return .orange
        case .codex: return .green
        }
    }

    private func fastProgressBar(ratio: Double, color: Color, height: CGFloat) -> some View {
        let clamped = max(0.012, min(1.0, ratio))
        return ZStack(alignment: .leading) {
            Capsule().fill(Color.white.opacity(0.08))
            Capsule()
                .fill(color)
                .scaleEffect(x: clamped, y: 1, anchor: .leading)
        }
        .frame(height: height)
        .clipShape(Capsule())
    }

    private func quotaColor(_ pct: Double) -> Color {
        if pct >= 85 { return .red }
        if pct >= 60 { return .orange }
        return .green
    }
}
