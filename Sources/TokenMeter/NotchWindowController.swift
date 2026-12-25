import AppKit
import SwiftUI
import Combine

enum IslandPhase: Equatable {
    case collapsed
    case peeking
    case expanded
}

final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class NotchWindowController: ObservableObject {
    @Published var phase: IslandPhase = .collapsed
    @Published var isPinned: Bool = false
    @Published var showingSettings: Bool = false
    @Published private(set) var hasPhysicalNotch: Bool = true
    @Published private(set) var physicalNotchWidth: CGFloat = 185
    @Published private(set) var physicalNotchHeight: CGFloat = 32

    private let store: UsageStore
    private let updater: UpdaterController
    private let onOpenUsageCard: (() -> Void)?
    private var panel: NotchPanel?
    private var currentScreen: NSScreen?
    private var globalMoveMonitor: Any?
    private var localMoveMonitor: Any?
    private var globalClickMonitor: Any?
    private var localClickMonitor: Any?
    private var hoverOpenTask: Task<Void, Never>?
    private var hoverCloseTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()

    // Fixed host canvas size — island animates smoothly inside without resizing the NSWindow
    let canvasWidth: CGFloat = 490
    let canvasHeight: CGFloat = 620

    init(store: UsageStore, updater: UpdaterController, onOpenUsageCard: (() -> Void)? = nil) {
        self.store = store
        self.updater = updater
        self.onOpenUsageCard = onOpenUsageCard
        setupPanel()
        setupEventMonitors()
        observeSettingsAndScreens()
    }

    deinit {
        if let m = globalMoveMonitor { NSEvent.removeMonitor(m) }
        if let m = localMoveMonitor { NSEvent.removeMonitor(m) }
        if let m = globalClickMonitor { NSEvent.removeMonitor(m) }
        if let m = localClickMonitor { NSEvent.removeMonitor(m) }
    }

    // MARK: - Current Island Visual Dimensions

    // Fixed target sizes for inner views so spring morphs never re-layout content mid-animation
    var peekingSize: CGSize {
        CGSize(width: 444, height: hasPhysicalNotch ? 156 : 148)
    }

    var expandedSize: CGSize {
        CGSize(width: 472, height: showingSettings ? 536 : 584)
    }

    var currentIslandSize: CGSize {
        switch phase {
        case .collapsed:
            if hasPhysicalNotch {
                if store.settings.alwaysShowNotchWings {
                    return CGSize(width: physicalNotchWidth + 168, height: physicalNotchHeight)
                } else {
                    return CGSize(width: physicalNotchWidth + 14, height: physicalNotchHeight)
                }
            } else {
                // External / non-notched display: sleek compact top pill
                return store.settings.alwaysShowNotchWings
                    ? CGSize(width: 214, height: 30)
                    : CGSize(width: 118, height: 24)
            }
        case .peeking:
            return peekingSize
        case .expanded:
            return expandedSize
        }
    }

    // MARK: - Public Actions

    func expand(showSettings: Bool = false) {
        hoverOpenTask?.cancel()
        hoverOpenTask = nil
        hoverCloseTask?.cancel()
        hoverCloseTask = nil
        withAnimation(.spring(response: 0.20, dampingFraction: 0.92)) {
            showingSettings = showSettings
            phase = .expanded
        }
        updateMousePassthrough(forceInteractive: true)
        if showSettings {
            activatePanelForTyping()
        }
    }

    func collapse() {
        hoverOpenTask?.cancel()
        hoverOpenTask = nil
        hoverCloseTask?.cancel()
        hoverCloseTask = nil
        isPinned = false
        withAnimation(.spring(response: 0.18, dampingFraction: 0.94)) {
            showingSettings = false
            phase = .collapsed
        }
        updateMousePassthrough(forceInteractive: false)
    }

    func toggleExpanded() {
        if phase == .expanded {
            collapse()
        } else {
            expand()
        }
    }

    func toggleSettings() {
        let next = !showingSettings
        if next && phase != .expanded {
            expand(showSettings: true)
        } else {
            withAnimation(.spring(response: 0.20, dampingFraction: 0.92)) {
                showingSettings = next
            }
            if next {
                activatePanelForTyping()
            }
        }
    }

    func openUsageCard() {
        collapse()
        onOpenUsageCard?()
    }

    func activatePanelForTyping() {
        guard let panel else { return }
        panel.ignoresMouseEvents = false
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    // MARK: - Window Setup

    private func setupPanel() {
        let panel = NotchPanel(
            contentRect: NSRect(x: 0, y: 0, width: canvasWidth, height: canvasHeight),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.statusWindow)) + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.ignoresMouseEvents = true

        let rootView = DynamicIslandRootView(store: store, controller: self, updater: updater)
        let hosting = NSHostingView(rootView: rootView)
        // Critical on macOS: disable AppKit min/max/intrinsic window sizing churn during SwiftUI animations
        hosting.sizingOptions = []
        hosting.frame = NSRect(x: 0, y: 0, width: canvasWidth, height: canvasHeight)
        hosting.autoresizingMask = [.width, .height]
        panel.contentView = hosting

        self.panel = panel
        repositionPanel()
        applyVisibility()
    }

    private func observeSettingsAndScreens() {
        store.$settings
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.repositionPanel()
                self?.applyVisibility()
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.repositionPanel()
            }
            .store(in: &cancellables)
    }

    private func applyVisibility() {
        guard let panel else { return }
        if store.settings.enableDynamicIsland {
            panel.orderFrontRegardless()
        } else {
            panel.orderOut(nil)
        }
    }

    func repositionPanel(forMouseAt mouseLoc: NSPoint? = nil) {
        guard let panel else { return }
        guard let target = resolveTargetScreen(mouseLocation: mouseLoc) else { return }
        currentScreen = target

        let safeTop = target.safeAreaInsets.top
        if safeTop > 0,
           let leftAux = target.auxiliaryTopLeftArea,
           let rightAux = target.auxiliaryTopRightArea {
            let gap = rightAux.minX - leftAux.maxX
            hasPhysicalNotch = gap > 60
            physicalNotchWidth = gap > 60 ? gap : 185
            physicalNotchHeight = max(safeTop, 30)
        } else {
            hasPhysicalNotch = false
            physicalNotchWidth = 185
            physicalNotchHeight = 30
        }

        let screenFrame = target.frame
        let originX = round(screenFrame.midX - canvasWidth / 2)
        let originY = screenFrame.maxY - canvasHeight
        let newFrame = NSRect(x: originX, y: originY, width: canvasWidth, height: canvasHeight)

        if panel.frame != newFrame {
            panel.setFrame(newFrame, display: true)
        }
    }

    private func resolveTargetScreen(mouseLocation: NSPoint? = nil) -> NSScreen? {
        let screens = NSScreen.screens
        guard !screens.isEmpty else { return nil }

        let notched = screens.first { $0.safeAreaInsets.top > 0 }
        let external = screens.first { $0.safeAreaInsets.top == 0 }

        switch store.settings.islandScreen {
        case .notchPreferred:
            return notched ?? NSScreen.main ?? screens.first
        case .externalPreferred:
            return external ?? notched ?? NSScreen.main ?? screens.first
        case .followMouse:
            let pt = mouseLocation ?? NSEvent.mouseLocation
            if let hit = screens.first(where: { $0.frame.contains(pt) }) {
                return hit
            }
            return notched ?? NSScreen.main ?? screens.first
        }
    }

    // MARK: - Global + Local Mouse Hit-Testing & Hover Choreography

    private func islandScreenRect() -> NSRect? {
        guard let panel else { return nil }
        let size = currentIslandSize
        // Slight generous padding so cursor movement around edges feels forgiving
        let padX: CGFloat = (phase == .collapsed) ? 8 : 10
        let padBottom: CGFloat = (phase == .collapsed) ? 6 : 10
        let w = size.width + padX * 2
        let h = size.height + padBottom
        let x = panel.frame.midX - w / 2
        let y = panel.frame.maxY - h
        return NSRect(x: x, y: y, width: w, height: h)
    }

    private var lastMouseCheckTime: CFTimeInterval = 0

    private func setupEventMonitors() {
        // AppKit delivers NSEvent monitors on the main thread — avoid spawning a Swift Task per mouse pixel!
        globalMoveMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.handleMouseMoved()
            }
        }
        localMoveMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { [weak self] event in
            MainActor.assumeIsolated {
                self?.handleMouseMoved()
            }
            return event
        }

        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            MainActor.assumeIsolated {
                self?.handleGlobalClick(isLeftClick: event.type == .leftMouseDown)
            }
        }
        localClickMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] event in
            let consumed = MainActor.assumeIsolated {
                self?.handleLocalClick() ?? false
            }
            return consumed ? nil : event
        }
    }

    private func handleMouseMoved() {
        guard store.settings.enableDynamicIsland, let panel else { return }

        // Throttle to ~60Hz max to keep main thread completely silky
        let now = CACurrentMediaTime()
        if now - lastMouseCheckTime < 0.016 { return }
        lastMouseCheckTime = now

        let pt = NSEvent.mouseLocation

        if store.settings.islandScreen == .followMouse && phase == .collapsed {
            if let cur = currentScreen, !cur.frame.contains(pt) {
                repositionPanel(forMouseAt: pt)
            }
        }

        guard let hitRect = islandScreenRect() else { return }
        let isInside = hitRect.contains(pt)

        // Dynamically toggle pass-through so transparent area NEVER steals clicks
        let shouldIgnore = !isInside
        if panel.ignoresMouseEvents != shouldIgnore {
            panel.ignoresMouseEvents = shouldIgnore
        }

        switch phase {
        case .collapsed:
            if isInside {
                hoverCloseTask?.cancel()
                hoverCloseTask = nil
                if hoverOpenTask == nil {
                    hoverOpenTask = Task { [weak self] in
                        try? await Task.sleep(nanoseconds: 110_000_000) // 110ms snappy intent delay
                        guard !Task.isCancelled else { return }
                        await MainActor.run {
                            guard let self, self.phase == .collapsed else { return }
                            if let rect = self.islandScreenRect(), rect.contains(NSEvent.mouseLocation) {
                                withAnimation(.spring(response: 0.20, dampingFraction: 0.92)) {
                                    self.phase = .peeking
                                }
                                self.panel?.ignoresMouseEvents = false
                            }
                            self.hoverOpenTask = nil
                        }
                    }
                }
            } else if hoverOpenTask != nil {
                hoverOpenTask?.cancel()
                hoverOpenTask = nil
            }

        case .peeking:
            if isInside {
                hoverCloseTask?.cancel()
                hoverCloseTask = nil
            } else if hoverCloseTask == nil {
                hoverCloseTask = Task { [weak self] in
                    try? await Task.sleep(nanoseconds: 180_000_000)
                    guard !Task.isCancelled else { return }
                    await MainActor.run {
                        guard let self, self.phase == .peeking else { return }
                        if let rect = self.islandScreenRect(), !rect.contains(NSEvent.mouseLocation) {
                            withAnimation(.spring(response: 0.18, dampingFraction: 0.94)) {
                                self.phase = .collapsed
                            }
                            self.panel?.ignoresMouseEvents = true
                        }
                        self.hoverCloseTask = nil
                    }
                }
            }

        case .expanded:
            if hoverOpenTask != nil { hoverOpenTask?.cancel(); hoverOpenTask = nil }
            if hoverCloseTask != nil { hoverCloseTask?.cancel(); hoverCloseTask = nil }
        }
    }

    private func handleGlobalClick(isLeftClick: Bool) {
        guard store.settings.enableDynamicIsland else { return }
        let pt = NSEvent.mouseLocation
        guard let rect = islandScreenRect() else { return }

        if phase == .expanded {
            if !isPinned && !rect.contains(pt) {
                collapse()
            }
        } else if isLeftClick && rect.contains(pt) {
            // Instant 0ms expand even if mouse moved fast before hover enabled hit-testing
            expand()
        }
    }

    private func handleLocalClick() -> Bool {
        guard store.settings.enableDynamicIsland else { return false }
        let pt = NSEvent.mouseLocation
        guard let rect = islandScreenRect() else { return false }

        switch phase {
        case .collapsed, .peeking:
            if rect.contains(pt) {
                // Expand immediately on mouseDown (zero SwiftUI TapGesture delay)
                expand()
                return true
            }
            return false
        case .expanded:
            if !isPinned && !rect.contains(pt) {
                collapse()
                return true
            }
            return false
        }
    }

    private func updateMousePassthrough(forceInteractive: Bool) {
        guard let panel else { return }
        if forceInteractive {
            panel.ignoresMouseEvents = false
        } else {
            let pt = NSEvent.mouseLocation
            let inside = islandScreenRect()?.contains(pt) ?? false
            panel.ignoresMouseEvents = !inside
        }
    }
}
