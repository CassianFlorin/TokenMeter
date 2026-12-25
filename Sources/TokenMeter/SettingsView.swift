import SwiftUI
import AppKit

struct SettingsView: View {
    @ObservedObject var store: UsageStore
    var controller: NotchWindowController? = nil
    var updater: UpdaterController? = nil
    let onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Dynamic Island Controls
            VStack(alignment: .leading, spacing: 9) {
                Text("灵动岛外观与屏幕")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)

                Toggle("启用刘海灵动岛", isOn: $store.settings.enableDynamicIsland)
                    .font(.system(size: 12))
                    .toggleStyle(.switch)
                    .controlSize(.small)

                Toggle("始终在刘海两侧显示费用与回本", isOn: $store.settings.alwaysShowNotchWings)
                    .font(.system(size: 12))
                    .toggleStyle(.switch)
                    .controlSize(.small)

                HStack {
                    Text("显示屏幕")
                        .font(.system(size: 12))
                    Spacer()
                    Picker("", selection: $store.settings.islandScreen) {
                        ForEach(IslandScreenPreference.allCases) { pref in
                            Text(pref.displayName).tag(pref)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 145)
                }
            }
            .padding(11)
            .background(cardBg)

            // Subscription Costs (Auto-detect + 1-click preset)
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("订阅套餐（用于算回本倍数）")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Toggle("自动识别", isOn: $store.settings.autoDetectSubscriptions)
                        .font(.system(size: 11))
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                }

                if store.settings.autoDetectSubscriptions {
                    autoDetectedRow(
                        group: .codex,
                        title: "Codex",
                        overrideBinding: $store.settings.codexCustomOverrideUSD
                    )

                    Divider().overlay(Color.white.opacity(0.08))

                    autoDetectedRow(
                        group: .claude,
                        title: "Claude Code",
                        overrideBinding: $store.settings.claudeCustomOverrideUSD
                    )

                    Divider().overlay(Color.white.opacity(0.08))

                    antigravityPresetRow
                } else {
                    subscriptionRow(label: "Antigravity (Pro/Ultra)", value: $store.settings.antigravityMonthlyUSD)
                    subscriptionRow(label: "Claude Code (Pro/Max)", value: $store.settings.claudeMonthlyUSD)
                    subscriptionRow(label: "Codex (Plus/Pro)", value: $store.settings.codexMonthlyUSD)
                }

                Divider().overlay(Color.white.opacity(0.08))

                HStack {
                    Text("月订阅合计")
                        .font(.system(size: 11.5, weight: .semibold))
                    Spacer()
                    Text(UsageFormatter.usdPrecise(store.totalEffectiveMonthlySubscriptionUSD))
                        .font(.system(size: 12, weight: .bold))
                        .monospacedDigit()
                }
            }
            .padding(11)
            .background(cardBg)

            // Metric & Refresh
            VStack(alignment: .leading, spacing: 9) {
                Text("统计与刷新")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)

                HStack {
                    Text("默认统计区间")
                        .font(.system(size: 12))
                    Spacer()
                    Picker("", selection: $store.settings.menuBarMetric) {
                        ForEach(MenuBarMetric.allCases) { m in
                            Text(m.displayName).tag(m)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 145)
                }

                HStack {
                    Text("配额显示方式")
                        .font(.system(size: 12))
                    Spacer()
                    Picker("", selection: $store.settings.quotaDisplayMode) {
                        ForEach(QuotaDisplayMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 145)
                }

                HStack {
                    Text("自动刷新间隔")
                        .font(.system(size: 12))
                    Spacer()
                    Picker("", selection: $store.settings.refreshIntervalMinutes) {
                        Text("1 分钟").tag(1)
                        Text("5 分钟").tag(5)
                        Text("15 分钟").tag(15)
                        Text("30 分钟").tag(30)
                    }
                    .labelsHidden()
                    .frame(width: 145)
                }
            }
            .padding(11)
            .background(cardBg)

            // Online Pricing Sync + Optional Manual Override
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("官方模型单价（自动同步）")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if let source = store.pricingSyncSource, store.pricingModelCount > 0 {
                        Text("\(source) · \(store.pricingModelCount) 模型")
                            .font(.system(size: 9.5, weight: .semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(Capsule().fill(Color.green.opacity(0.18)))
                            .foregroundStyle(.green)
                    } else {
                        Text("离线内置表")
                            .font(.system(size: 9.5))
                            .foregroundStyle(.secondary)
                    }
                }

                Text(pricingSyncSubtitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    Button {
                        store.syncPricingInBackground(force: true)
                    } label: {
                        HStack(spacing: 4) {
                            if store.isSyncingPricing {
                                ProgressView()
                                    .controlSize(.mini)
                                    .scaleEffect(0.75)
                            }
                            Text(store.isSyncingPricing ? "同步中..." : "立即同步价目表")
                        }
                    }
                    .disabled(store.isSyncingPricing)
                    .controlSize(.small)

                    Button("手动覆盖") {
                        PricingCatalog.ensureDefaultCustomFileExists()
                        NSWorkspace.shared.open(PricingCatalog.customPricingFileURL)
                    }
                    .controlSize(.small)

                    Button("配置目录") {
                        PricingCatalog.ensureDefaultCustomFileExists()
                        NSWorkspace.shared.open(PricingCatalog.configDirectory)
                    }
                    .controlSize(.small)
                }
            }
            .padding(11)
            .background(cardBg)

            // Usage Share Card Studio
            if let controller {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("用量分享卡片")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("1080px PNG")
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }

                    HStack(spacing: 10) {
                        Text("按真实用量解锁白 / 黑 / 蓝卡，支持双语与回本倍数折算。")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        Button("制作分享卡片") {
                            controller.openUsageCard()
                        }
                        .controlSize(.small)
                    }
                }
                .padding(11)
                .background(cardBg)
            }

            // Software Update (Sparkle 2)
            if let updater {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("软件更新")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        if let newVer = updater.availableVersion {
                            Text("可更新至 v\(newVer)")
                                .font(.system(size: 9.5, weight: .semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(Color.blue.opacity(0.24)))
                                .foregroundStyle(.blue)
                        } else {
                            Text("当前 v\(updater.currentVersionString)")
                                .font(.system(size: 9.5))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }

                    HStack {
                        Text(updater.isConfigured ? "通过 Sparkle 2 验证 EdDSA 与 Apple 签名后自动替换重启。" : "当前为本地开发构建，未配置更新公钥。")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        Button(updater.availableVersion != nil ? "立即更新" : "检查更新") {
                            updater.checkForUpdates()
                        }
                        .disabled(!updater.isConfigured || !updater.canCheckForUpdates)
                        .controlSize(.small)
                    }
                }
                .padding(11)
                .background(cardBg)
            }

            HStack {
                Spacer()
                Button("完成") {
                    onDone()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 16)
    }

    // MARK: - Auto-Detected Subscription Rows

    private func autoDetectedRow(
        group: ProviderGroup,
        title: String,
        overrideBinding: Binding<Double?>
    ) -> some View {
        let detected = store.detectedSubscriptions[group]
        let isOverridden = overrideBinding.wrappedValue != nil

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.system(size: 12, weight: .medium))

                if isOverridden {
                    Text("手动")
                        .font(.system(size: 9.5, weight: .semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(Color.orange.opacity(0.2)))
                        .foregroundStyle(.orange)
                } else if let detected, detected.isAutoDetected {
                    Text("自动 · \(detected.planName)")
                        .font(.system(size: 9.5, weight: .semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(Color.green.opacity(0.18)))
                        .foregroundStyle(.green)
                } else {
                    Text("未检测到登录")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if isOverridden {
                    HStack(spacing: 4) {
                        Text("$")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        TextField(
                            "0",
                            value: Binding(
                                get: { overrideBinding.wrappedValue ?? 0 },
                                set: { overrideBinding.wrappedValue = max(0, $0) }
                            ),
                            format: .number.precision(.fractionLength(0...2))
                        )
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 58)
                        .multilineTextAlignment(.trailing)
                        .monospacedDigit()
                        .onTapGesture {
                            controller?.activatePanelForTyping()
                        }

                        Button {
                            overrideBinding.wrappedValue = nil
                        } label: {
                            Text("恢复自动")
                                .font(.system(size: 10))
                                .foregroundStyle(.blue)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 3)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                } else {
                    HStack(spacing: 8) {
                        Text("\(UsageFormatter.usdCompact(store.effectiveMonthlySubscription(for: group)))/月")
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .monospacedDigit()

                        Button {
                            overrideBinding.wrappedValue = store.effectiveMonthlySubscription(for: group)
                            controller?.activatePanelForTyping()
                        } label: {
                            Text("改价")
                                .font(.system(size: 10))
                                .foregroundStyle(.white.opacity(0.55))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 3)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !isOverridden, let detected, detected.isAutoDetected {
                Text("自动读取自 \(detected.sourceLabel)")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.white.opacity(0.42))
            }
        }
    }

    private var antigravityPresetRow: some View {
        let detected = store.detectedSubscriptions[.antigravity]
        let isAuto = detected?.isAutoDetected ?? false

        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Text("Antigravity")
                    .font(.system(size: 12, weight: .medium))

                if isAuto, let detected {
                    Text("自动 · \(detected.planName)")
                        .font(.system(size: 9.5, weight: .semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(Color.green.opacity(0.18)))
                        .foregroundStyle(.green)
                } else {
                    Text("本地未存档位 · 一键选择")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.white.opacity(0.45))
                }

                Spacer()

                Text("\(UsageFormatter.usdCompact(store.effectiveMonthlySubscription(for: .antigravity)))/月")
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            }

            if !isAuto {
                HStack(spacing: 4) {
                    ForEach(AntigravityPlanTier.allCases) { tier in
                        let selected = store.settings.antigravityTier == tier
                        Button {
                            store.settings.antigravityTier = tier
                            if tier != .custom {
                                store.settings.antigravityMonthlyUSD = tier.monthlyUSD(customValue: store.settings.antigravityMonthlyUSD)
                            } else {
                                controller?.activatePanelForTyping()
                            }
                        } label: {
                            Text(tier.shortLabel)
                                .font(.system(size: 10, weight: selected ? .semibold : .medium))
                                .foregroundStyle(selected ? .white : .white.opacity(0.65))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(selected ? Color.blue.opacity(0.35) : Color.white.opacity(0.06))
                                )
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }

                if store.settings.antigravityTier == .custom {
                    HStack {
                        Text("自定义月费")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("$")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        TextField(
                            "200",
                            value: $store.settings.antigravityMonthlyUSD,
                            format: .number.precision(.fractionLength(0...2))
                        )
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 72)
                        .multilineTextAlignment(.trailing)
                        .monospacedDigit()
                        .onTapGesture {
                            controller?.activatePanelForTyping()
                        }
                    }
                }
            }
        }
    }

    private var pricingSyncSubtitle: String {
        if let syncedAt = store.pricingSyncedAt {
            let f = DateFormatter()
            f.dateFormat = "MM-dd HH:mm"
            return "每 24 小时自动从 OpenRouter / LiteLLM 同步公开 API 单价并本地缓存。上次同步：\(f.string(from: syncedAt))。"
        }
        return "启动后自动从 OpenRouter / LiteLLM 拉取最新公开 API 单价并缓存到本地，离线仍可用。"
    }

    private var cardBg: some View {
        RoundedRectangle(cornerRadius: 11, style: .continuous)
            .fill(Color.white.opacity(0.065))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.07), lineWidth: 0.75)
            )
    }

    private func subscriptionRow(label: String, value: Binding<Double>) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 11.5))
            Spacer()
            Text("$")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            TextField("20", value: value, format: .number.precision(.fractionLength(0...2)))
                .textFieldStyle(.roundedBorder)
                .frame(width: 72)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .onTapGesture {
                    controller?.activatePanelForTyping()
                }
        }
    }
}
