import Sparkle

/// Looks for a new version every six hours, downloads it quietly and installs it when the app quits.
/// `restart` is there once one is ready, for people who never quit.
@Observable final class Updater: NSObject, SPUUpdaterDelegate {
    private(set) var restart: (() -> Void)?
    @ObservationIgnored private var controller: SPUStandardUpdaterController?

    override init() {
        super.init()
        guard Demo.coverPath == nil else { return }
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: nil)
    }

    func check() { controller?.checkForUpdates(nil) }

    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem, immediateInstallationBlock install: @escaping () -> Void) -> Bool {
        restart = install
        return true
    }
}
