import AppKit
import Sparkle

/// Mises à jour automatiques via Sparkle (https://sparkle-project.org).
///
/// L'app vérifie un fichier `appcast.xml` hébergé sur ton site, qui liste les versions
/// publiées (DMG signés). Tant que `SUFeedURL` et `SUPublicEDKey` ne sont pas renseignés
/// dans Info.plist, le système reste désactivé et les réglages l'indiquent.
@MainActor
final class Updater: NSObject, ObservableObject, SPUStandardUserDriverDelegate {
    @Published private(set) var canCheckForUpdates = false
    @Published private(set) var lastCheck: Date?

    private var controller: SPUStandardUpdaterController!
    private var observations: [NSKeyValueObservation] = []

    /// true si l'URL de l'appcast et la clé publique sont renseignées.
    let isConfigured: Bool = {
        let info = Bundle.main.infoDictionary ?? [:]
        let feed = (info["SUFeedURL"] as? String) ?? ""
        let key = (info["SUPublicEDKey"] as? String) ?? ""
        return !feed.isEmpty && !key.isEmpty
    }()

    override init() {
        super.init()
        controller = SPUStandardUpdaterController(startingUpdater: false,
                                                  updaterDelegate: nil,
                                                  userDriverDelegate: self)
        guard isConfigured else { return }
        controller.startUpdater()

        let updater = controller.updater
        observations = [
            updater.observe(\.canCheckForUpdates, options: [.initial, .new]) { [weak self] updater, _ in
                Task { @MainActor in self?.canCheckForUpdates = updater.canCheckForUpdates }
            },
            updater.observe(\.lastUpdateCheckDate, options: [.initial, .new]) { [weak self] updater, _ in
                Task { @MainActor in self?.lastCheck = updater.lastUpdateCheckDate }
            },
        ]
    }

    var currentVersion: String {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "?"
        let build = info["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }

    var automaticallyChecks: Bool {
        get { controller.updater.automaticallyChecksForUpdates }
        set {
            controller.updater.automaticallyChecksForUpdates = newValue
            objectWillChange.send()
        }
    }

    var automaticallyDownloads: Bool {
        get { controller.updater.automaticallyDownloadsUpdates }
        set {
            controller.updater.automaticallyDownloadsUpdates = newValue
            objectWillChange.send()
        }
    }

    func checkForUpdates() {
        NSApp.activate()
        controller.checkForUpdates(nil)
    }

    // MARK: - SPUStandardUserDriverDelegate

    /// Correcto n'a pas d'icône dans le Dock : Sparkle affiche des rappels discrets.
    nonisolated var supportsGentleScheduledUpdateReminders: Bool { true }
}
