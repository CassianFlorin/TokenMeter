import SwiftUI
import AppKit

@MainActor
final class AppRuntime: ObservableObject {
    let store: UsageStore
    let updater: UpdaterController
    let usageCard: UsageCardWindowController
    let island: NotchWindowController

    init() {
        let store = UsageStore()
        let updater = UpdaterController()
        let usageCard = UsageCardWindowController(store: store)
        self.store = store
        self.updater = updater
        self.usageCard = usageCard
        self.island = NotchWindowController(
            store: store,
            updater: updater,
            onOpenUsageCard: {
                usageCard.present(initialRange: store.selectedRange)
            }
        )

        // One silent background update check shortly after launch
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            updater.probeAtLaunch()
        }
    }
}

@main
struct TokenMeterApp: App {
    @StateObject private var runtime: AppRuntime

    init() {
        if CommandLine.arguments.contains("--audit") {
            _ = PricingSyncService.syncBlockingIfMissing()
            let engine = UsageScanEngine()
            let raw = engine.performScan()
            for range in [TimeRange.today, .days7, .thisMonth, .days30, .all] {
                let snap = UsageScanEngine.aggregate(raw: raw, range: range)
                print("=== \(range.shortLabel) (\(range.rawValue)) ===")
                print(String(format: "Total: %@ | Requests: %d | Tokens: %@ (in:%@ cache:%@ out:%@)",
                             UsageFormatter.usdPrecise(snap.totalCostUSD),
                             snap.totalRequests,
                             UsageFormatter.tokens(snap.totalTokens),
                             UsageFormatter.tokens(snap.totalInputTokens),
                             UsageFormatter.tokens(snap.totalCacheReadTokens),
                             UsageFormatter.tokens(snap.totalOutputTokens)))
                for p in snap.providers {
                    let name = p.group.displayName.padding(toLength: 12, withPad: " ", startingAt: 0)
                    print("  - \(name) \(UsageFormatter.usdPrecise(p.costUSD)) | \(p.requestCount) reqs | \(UsageFormatter.tokens(p.totalTokens)) tok | cache \(UsageFormatter.percent(p.cacheHitRate))")
                    if p.group == .antigravity {
                        for sub in p.subSources {
                            print("      • \(sub.source.displayName): \(UsageFormatter.usdPrecise(sub.costUSD)) | \(sub.requestCount) reqs | \(UsageFormatter.tokens(sub.totalTokens)) tok")
                        }
                    }
                }
                for m in snap.models.prefix(8) {
                    let tag = m.isReferencePricing ? " [ref]" : " [official]"
                    print("      * \(m.model)\(tag): \(UsageFormatter.usdPrecise(m.costUSD)) | \(m.requestCount) reqs | \(UsageFormatter.tokens(m.totalTokens)) tok")
                }
            }
            print("=== Quotas ===")
            for q in raw.quotas {
                print("  \(q.providerLabel) \(q.windowLabel): 已用 \(Int(q.usedPercent))% / 剩余 \(Int(q.remainingPercent))% (\(UsageFormatter.countdown(until: q.resetAt))) [\(q.sourceLabel)]")
            }
            print("=== Detected Subscriptions ===")
            for group in ProviderGroup.allCases {
                if let sub = raw.detectedSubscriptions[group] {
                    print("  \(group.displayName): \(sub.planName) ($\(Int(sub.monthlyUSD))/mo, auto=\(sub.isAutoDetected), source=\(sub.sourceLabel))")
                } else {
                    print("  \(group.displayName): not detected")
                }
            }
            print("=== Pricing Source ===")
            if let src = raw.pricing.syncedSource {
                print("  Auto-synced: \(src) (\(raw.pricing.syncedModelCount) models)")
            } else {
                print("  Offline built-in fallback")
            }
            print("Files scanned: \(raw.fileCounts)")
            exit(0)
        }

        _runtime = StateObject(wrappedValue: AppRuntime())
    }

    var body: some Scene {
        // Keep a lightweight menu bar icon for quick access / toggling the Dynamic Island
        MenuBarExtra {
            Button("展开 / 收起灵动岛") {
                runtime.island.toggleExpanded()
            }

            Button(runtime.store.settings.enableDynamicIsland ? "隐藏灵动岛" : "显示灵动岛") {
                runtime.store.settings.enableDynamicIsland.toggle()
            }

            Button(runtime.store.settings.alwaysShowNotchWings ? "切为隐身刘海（悬停显现）" : "常驻显示刘海两侧数据") {
                runtime.store.settings.alwaysShowNotchWings.toggle()
            }

            Divider()

            Menu("灵动岛屏幕") {
                ForEach(IslandScreenPreference.allCases) { pref in
                    Button {
                        runtime.store.settings.islandScreen = pref
                    } label: {
                        if runtime.store.settings.islandScreen == pref {
                            Text("✓ \(pref.displayName)")
                        } else {
                            Text(pref.displayName)
                        }
                    }
                }
            }

            Button("立即刷新本地日志") {
                runtime.store.refresh()
            }

            Button("制作分享卡片...") {
                runtime.island.openUsageCard()
            }

            if runtime.updater.isConfigured {
                Button(runtime.updater.availableVersion.map { "发现新版本 v\($0) · 安装更新..." } ?? "检查更新...") {
                    runtime.updater.checkForUpdates()
                }
                .disabled(!runtime.updater.canCheckForUpdates)
            }

            Button("灵动岛设置...") {
                runtime.island.expand(showSettings: true)
            }

            Divider()

            Button("退出 TokenMeter") {
                NSApplication.shared.terminate(nil)
            }
        } label: {
            Image(systemName: "gauge.with.dots.needle.67percent")
        }
    }
}
