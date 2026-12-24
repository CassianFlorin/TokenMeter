import AppKit
import Sparkle

/// In-app update controller backed by Sparkle 2.
///
/// Reads `SUFeedURL` and `SUPublicEDKey` from Info.plist.
/// Performs one silent background probe on launch to light up a subtle badge
/// when a newer signed & notarized release is available; never downloads or
/// restarts until the user explicitly chooses to install.
@MainActor
final class UpdaterController: NSObject, ObservableObject {
    @Published private(set) var availableVersion: String?
    @Published private(set) var canCheckForUpdates: Bool = false

    private var controller: SPUStandardUpdaterController?
    private var observation: NSKeyValueObservation?

    var currentVersionString: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        return short
    }

    var isConfigured: Bool {
        Self.feedURLString != nil && Self.publicEDKey != nil
    }

    override init() {
        super.init()
        guard Self.feedURLString != nil, Self.publicEDKey != nil else { return }

        let controller = SPUStandardUpdaterController(
            startingUpdater: true,
            updaterDelegate: self,
            userDriverDelegate: nil
        )
        self.controller = controller
        self.observation = controller.updater.observe(\.canCheckForUpdates, options: [.initial, .new]) { [weak self] updater, _ in
            let canCheck = updater.canCheckForUpdates
            Task { @MainActor in
                self?.canCheckForUpdates = canCheck
            }
        }
    }

    nonisolated static var feedURLString: String? {
        #if DEBUG
        if let override = ProcessInfo.processInfo.environment["TOKENMETER_UPDATE_FEED"], !override.isEmpty {
            return override
        }
        #endif
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String,
              !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return raw
    }

    nonisolated static var publicEDKey: String? {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String,
              !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return raw
    }

    func checkForUpdates() {
        NSApp.activate(ignoringOtherApps: true)
        controller?.checkForUpdates(nil)
    }

    func probeAtLaunch() {
        guard controller != nil else { return }
        controller?.updater.checkForUpdateInformation()
    }
}

extension UpdaterController: SPUUpdaterDelegate {
    nonisolated func feedURLString(for updater: SPUUpdater) -> String? {
        Self.feedURLString
    }

    nonisolated func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        let version = item.displayVersionString
        Task { @MainActor in
            self.availableVersion = version
        }
    }

    nonisolated func updaterDidNotFindUpdate(_ updater: SPUUpdater) {
        Task { @MainActor in
            self.availableVersion = nil
        }
    }
}
