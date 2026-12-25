import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - Window Controller & Shared Studio State

@MainActor
final class UsageCardStudioState: ObservableObject {
    @Published var config = UsageCardConfig()
}

@MainActor
final class UsageCardWindowController {
    private let store: UsageStore
    private let state = UsageCardStudioState()
    private var window: NSWindow?

    init(store: UsageStore) {
        self.store = store
    }

    func present(initialRange: TimeRange? = nil) {
        if let initialRange {
            state.config.range = UsageCardRange(from: initialRange)
            state.config.selectedTier = nil
        }

        if let existing = window {
            centerWindow(existing)
            NSApp.activate(ignoringOtherApps: true)
            existing.makeKeyAndOrderFront(nil)
            return
        }

        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 940, height: 680),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.title = "用量分享卡片 · TokenMeter"
        win.titlebarAppearsTransparent = true
        win.titleVisibility = .hidden
        win.isMovableByWindowBackground = false
        win.minSize = NSSize(width: 840, height: 600)
        win.appearance = NSAppearance(named: .darkAqua)
        win.backgroundColor = NSColor(red: 0.048, green: 0.054, blue: 0.075, alpha: 1.0)
        win.isReleasedWhenClosed = false

        let rootView = UsageCardStudioView(store: store, state: state)
        win.contentView = NSHostingView(rootView: rootView)
        centerWindow(win)

        self.window = win
        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
    }

    private func centerWindow(_ window: NSWindow) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main ?? NSScreen.screens.first
        guard let screen else {
            window.center()
            return
        }
        let visible = screen.visibleFrame
        let size = window.frame.size
        let origin = NSPoint(
            x: round(visible.midX - size.width / 2),
            y: round(visible.midY - size.height / 2)
        )
        window.setFrameOrigin(origin)
    }
}

// MARK: - Studio View (Left Controls + Right Preview & Export Stage)

struct UsageCardStudioView: View {
    @ObservedObject var store: UsageStore
    @ObservedObject var state: UsageCardStudioState

    @State private var cardData: UsageCardData = .empty
    @State private var toastMessage: String?
    @State private var toastTask: Task<Void, Never>?
    @State private var shareTrigger: Int = 0
    @State private var shareItems: [Any] = []

    private var effectiveTier: UsageCardTier {
        state.config.effectiveTier(for: cardData)
    }

    private var earnedTier: UsageCardTier {
        UsageCardTier.earnedTier(
            metric: state.config.metric,
            costUSD: cardData.totalCostUSD,
            totalTokens: cardData.totalTokens
        )
    }

    private var nextMilestone: UsageCardTier.NextMilestone? {
        UsageCardTier.nextMilestone(
            metric: state.config.metric,
            costUSD: cardData.totalCostUSD,
            totalTokens: cardData.totalTokens
        )
    }

    var body: some View {
        HStack(spacing: 0) {
            controlSidebar
                .frame(width: 288)
                .background(Color(red: 0.067, green: 0.075, blue: 0.102))

            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(width: 1)

            previewStage
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(red: 0.036, green: 0.041, blue: 0.056))
        }
        .preferredColorScheme(.dark)
        .onAppear {
            reloadCardData()
        }
        .onChange(of: state.config.range) { _, _ in
            reloadCardData()
        }
        .onChange(of: store.lastUpdated) { _, _ in
            reloadCardData()
        }
        .onChange(of: store.totalEffectiveMonthlySubscriptionUSD) { _, _ in
            reloadCardData()
        }
        .onChange(of: state.config.metric) { _, _ in
            clampSelectedTierToEarned()
        }
    }

    private func reloadCardData() {
        cardData = store.makeCardData(range: state.config.range)
        clampSelectedTierToEarned()
    }

    private func clampSelectedTierToEarned() {
        if let selected = state.config.selectedTier, selected > earnedTier {
            state.config.selectedTier = nil
        }
    }

    // MARK: - Left Control Sidebar

    private var controlSidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Top title bar clearance for traffic light buttons
            HStack(spacing: 8) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.blue)
                Text("用量分享卡片")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.top, 38)
            .padding(.bottom, 14)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    rangeSection
                    metricSection
                    tierSection
                    aspectSection
                    languageSection
                    optionsSection
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }
        }
    }

    private var rangeSection: some View {
        controlCard(title: "统计区间") {
            let columns = [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)]
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(UsageCardRange.allCases) { r in
                    let selected = state.config.range == r
                    Button {
                        state.config.range = r
                    } label: {
                        Text(r.shortControlLabel())
                            .font(.system(size: 10.5, weight: selected ? .semibold : .medium))
                            .foregroundStyle(selected ? .white : .white.opacity(0.68))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6.5)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(selected ? Color.blue.opacity(0.36) : Color.white.opacity(0.06))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .strokeBorder(selected ? Color.blue.opacity(0.55) : Color.clear, lineWidth: 0.8)
                                    )
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var metricSection: some View {
        controlCard(title: "主指标") {
            HStack(spacing: 6) {
                ForEach(UsageCardMetric.allCases) { m in
                    let selected = state.config.metric == m
                    Button {
                        state.config.metric = m
                    } label: {
                        Text(m.controlLabel)
                            .font(.system(size: 11, weight: selected ? .semibold : .medium))
                            .foregroundStyle(selected ? .white : .white.opacity(0.68))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(selected ? Color.white.opacity(0.16) : Color.white.opacity(0.05))
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var tierSection: some View {
        controlCard(title: "卡片段位（按真实用量解锁）") {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 7) {
                    ForEach(UsageCardTier.allCases) { t in
                        let unlocked = t <= earnedTier
                        let selected = effectiveTier == t

                        Button {
                            guard unlocked else { return }
                            state.config.selectedTier = (t == earnedTier) ? nil : t
                        } label: {
                            VStack(spacing: 5) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(tierSwatchGradient(t))
                                        .frame(height: 36)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .strokeBorder(
                                                    selected ? Color.blue : Color.white.opacity(unlocked ? 0.20 : 0.08),
                                                    lineWidth: selected ? 2 : 0.8
                                                )
                                        )

                                    if !unlocked {
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(Color.black.opacity(0.55))
                                        Image(systemName: "lock.fill")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(.white.opacity(0.8))
                                    } else if selected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(t == .white ? Color.blue : .white)
                                    }
                                }

                                VStack(spacing: 1) {
                                    Text(t.controlTitle)
                                        .font(.system(size: 10.5, weight: selected ? .bold : .medium))
                                        .foregroundStyle(unlocked ? .white.opacity(0.92) : .white.opacity(0.4))
                                    Text(t.thresholdSummary(metric: state.config.metric))
                                        .font(.system(size: 8.5, weight: .medium))
                                        .foregroundStyle(.white.opacity(0.42))
                                        .monospacedDigit()
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(!unlocked)
                    }
                }

                // Milestone Unlock Progress Bar
                if let milestone = nextMilestone {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("距离解锁\(milestone.nextTier.controlTitle)")
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.58))
                            Spacer()
                            Text(
                                state.config.metric == .costUSD
                                    ? "还差 \(UsageCardFormatter.compactUSD(milestone.remainingUSD))"
                                    : "还差 \(UsageCardFormatter.heroTokens(milestone.remainingTokens))"
                            )
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(.blue)
                            .monospacedDigit()
                        }

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.white.opacity(0.10))
                                Capsule()
                                    .fill(
                                        LinearGradient(
                                            colors: [.blue, .cyan],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(width: max(4, geo.size.width * milestone.progress))
                            }
                        }
                        .frame(height: 4.5)
                    }
                } else {
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.cyan)
                        Text("已解锁全部最高段位（蓝卡）")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(.cyan.opacity(0.92))
                    }
                }
            }
        }
    }

    private func tierSwatchGradient(_ tier: UsageCardTier) -> LinearGradient {
        switch tier {
        case .white:
            return LinearGradient(
                colors: [Color(red: 0.98, green: 0.99, blue: 1.0), Color(red: 0.87, green: 0.90, blue: 0.94)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .black:
            return LinearGradient(
                colors: [Color(red: 0.14, green: 0.16, blue: 0.22), Color(red: 0.03, green: 0.035, blue: 0.055)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .blue:
            return LinearGradient(
                colors: [Color(red: 0.09, green: 0.30, blue: 0.68), Color(red: 0.03, green: 0.12, blue: 0.32)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private var aspectSection: some View {
        controlCard(title: "画幅比例") {
            HStack(spacing: 6) {
                ForEach(UsageCardAspect.allCases) { a in
                    let selected = state.config.aspect == a
                    Button {
                        state.config.aspect = a
                    } label: {
                        Text(a.controlLabel)
                            .font(.system(size: 10.5, weight: selected ? .semibold : .medium))
                            .foregroundStyle(selected ? .white : .white.opacity(0.68))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6.5)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(selected ? Color.white.opacity(0.16) : Color.white.opacity(0.05))
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var languageSection: some View {
        controlCard(title: "卡片语言") {
            HStack(spacing: 6) {
                ForEach(UsageCardLanguage.allCases) { l in
                    let selected = state.config.language == l
                    Button {
                        state.config.language = l
                    } label: {
                        Text(l.controlLabel)
                            .font(.system(size: 11, weight: selected ? .semibold : .medium))
                            .foregroundStyle(selected ? .white : .white.opacity(0.68))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6.5)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(selected ? Color.white.opacity(0.16) : Color.white.opacity(0.05))
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var optionsSection: some View {
        let hasSubscription = store.totalEffectiveMonthlySubscriptionUSD > 0
        return controlCard(title: "显示选项") {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Toggle("显示回本倍数", isOn: $state.config.showROI)
                        .font(.system(size: 11.5, weight: .medium))
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .disabled(!hasSubscription)

                    if !hasSubscription {
                        Text("未设置月订阅费，回本倍数已自动隐藏")
                            .font(.system(size: 9.5))
                            .foregroundStyle(.white.opacity(0.42))
                    } else if let roi = cardData.roi, state.config.showROI {
                        Text(
                            roi.isProrated
                                ? "已按 \(roi.windowDays) 天窗口折算订阅成本（\(UsageCardFormatter.compactUSD(roi.effectiveSubscriptionUSD))）"
                                : "基于月订阅费 \(UsageCardFormatter.compactUSD(roi.monthlySubscriptionUSD)) 计算"
                        )
                        .font(.system(size: 9.5))
                        .foregroundStyle(.white.opacity(0.46))
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Divider().overlay(Color.white.opacity(0.08))

                Toggle("显示 Top 3 模型", isOn: $state.config.showTopModels)
                    .font(.system(size: 11.5, weight: .medium))
                    .toggleStyle(.switch)
                    .controlSize(.small)

                Divider().overlay(Color.white.opacity(0.08))

                VStack(alignment: .leading, spacing: 5) {
                    Text("署名（可选）")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))

                    HStack(spacing: 6) {
                        TextField("@yourhandle", text: $state.config.handle)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11.5))
                            .onChange(of: state.config.handle) { _, newValue in
                                if newValue.count > 32 {
                                    state.config.handle = String(newValue.prefix(32))
                                }
                            }

                        if !state.config.handle.isEmpty {
                            Button {
                                state.config.handle = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.white.opacity(0.45))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func controlCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(.white.opacity(0.55))
            content()
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color.white.opacity(0.055))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.075), lineWidth: 0.75)
                )
        )
    }

    // MARK: - Right Live Preview & Export Stage

    private var previewStage: some View {
        VStack(spacing: 0) {
            // Top Info Strip
            HStack(spacing: 8) {
                Text(state.config.aspect.exportBadgeText)
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.75))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.white.opacity(0.08)))

                Text("\(effectiveTier.controlTitle) · \(state.config.range.shortControlLabel())")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))

                Spacer()

                if let toastMessage {
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 11))
                        Text(toastMessage)
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(.green)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.green.opacity(0.14)))
                    .transition(.opacity)
                }

                Button {
                    store.refresh()
                } label: {
                    if store.isScanning {
                        ProgressView()
                            .controlSize(.mini)
                            .scaleEffect(0.8)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.7))
                    }
                }
                .buttonStyle(.plain)
                .frame(width: 26, height: 26)
                .background(Circle().fill(Color.white.opacity(0.07)))
                .help("刷新本地日志")
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
            .padding(.bottom, 10)

            // Scaled Live Card Canvas
            GeometryReader { geo in
                let maxW = max(120, geo.size.width - 48)
                let maxH = max(120, geo.size.height - 24)
                let logicalW = UsageCardAspect.logicalWidth
                let estimatedH = state.config.aspect.fixedHeight ?? estimatedDynamicHeight
                let scale = min(1.0, min(maxW / logicalW, maxH / estimatedH))

                ZStack {
                    UsageCardCanvasView(data: cardData, config: state.config)
                        .environment(\.colorScheme, effectiveTier == .white ? .light : .dark)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(Color.white.opacity(effectiveTier == .white ? 0.16 : 0.12), lineWidth: 1)
                        )
                        .shadow(color: Color.black.opacity(0.55), radius: 28, x: 0, y: 14)
                        .scaleEffect(scale)
                }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
            }

            // Export Action Bar
            HStack(spacing: 10) {
                Button {
                    copyCardToPasteboard()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 12, weight: .semibold))
                        Text("复制图片")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8.5)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(Color.blue)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button {
                    saveCardAsPNG()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.down")
                            .font(.system(size: 12, weight: .semibold))
                        Text("保存 PNG")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(.white.opacity(0.92))
                    .padding(.horizontal, 15)
                    .padding(.vertical, 8.5)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(Color.white.opacity(0.11))
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75)
                            )
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button {
                    triggerSystemShare()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 12, weight: .semibold))
                        Text("系统分享")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(.white.opacity(0.92))
                    .padding(.horizontal, 15)
                    .padding(.vertical, 8.5)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(Color.white.opacity(0.11))
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75)
                            )
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .background(
                    ShareServicePickerAnchor(trigger: shareTrigger, items: shareItems)
                )
            }
            .padding(.horizontal, 22)
            .padding(.top, 10)
            .padding(.bottom, 20)
        }
    }

    private var estimatedDynamicHeight: CGFloat {
        let base: CGFloat = 510
        let providerRows = CGFloat(max(1, cardData.providers.count)) * 28
        let modelRows: CGFloat = (state.config.showTopModels && !cardData.topModels(for: state.config.metric).isEmpty) ? 112 : 0
        return base + providerRows + modelRows
    }

    // MARK: - Export Actions

    private func copyCardToPasteboard() {
        guard let pngData = UsageCardRenderer.renderPNGData(data: cardData, config: state.config),
              let image = NSImage(data: pngData) else {
            showToast("导出失败")
            return
        }
        let pb = NSPasteboard.general
        pb.clearContents()
        let item = NSPasteboardItem()
        item.setData(pngData, forType: .png)
        if let tiff = image.tiffRepresentation {
            item.setData(tiff, forType: .tiff)
        }
        pb.writeObjects([item])
        showToast("已复制到剪贴板")
    }

    private func saveCardAsPNG() {
        guard let pngData = UsageCardRenderer.renderPNGData(data: cardData, config: state.config) else {
            showToast("导出失败")
            return
        }
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd"
        let defaultName = "TokenMeter-\(state.config.range.rawValue)-\(f.string(from: Date())).png"

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = defaultName
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false

        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            do {
                try pngData.write(to: url, options: .atomic)
                Task { @MainActor in
                    showToast("已保存 \(url.lastPathComponent)")
                }
            } catch {
                Task { @MainActor in
                    showToast("保存失败")
                }
            }
        }
    }

    private func triggerSystemShare() {
        guard let image = UsageCardRenderer.renderNSImage(data: cardData, config: state.config) else {
            showToast("导出失败")
            return
        }
        let summary = cardData.shareSummaryText(config: state.config)
        shareItems = [image, summary]
        shareTrigger += 1
    }

    private func showToast(_ message: String) {
        toastTask?.cancel()
        withAnimation(.easeInOut(duration: 0.18)) {
            toastMessage = message
        }
        toastTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_900_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.22)) {
                toastMessage = nil
            }
        }
    }
}

// MARK: - macOS Native NSSharingServicePicker Anchor

private struct ShareServicePickerAnchor: NSViewRepresentable {
    let trigger: Int
    let items: [Any]

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        view.wantsLayer = false
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        guard trigger != context.coordinator.lastTrigger, !items.isEmpty else { return }
        context.coordinator.lastTrigger = trigger
        DispatchQueue.main.async {
            let picker = NSSharingServicePicker(items: items)
            picker.show(relativeTo: nsView.bounds, of: nsView, preferredEdge: .minY)
        }
    }

    final class Coordinator {
        var lastTrigger: Int = 0
    }
}
