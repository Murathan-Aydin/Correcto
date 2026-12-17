import SwiftUI

@main
struct CorrectoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @AppStorage(Prefs.showMenuBarIcon) private var showMenuBarIcon = true

    var body: some Scene {
        MenuBarExtra("Correcto", systemImage: "text.badge.checkmark", isInserted: $showMenuBarIcon) {
            MenuBarContent(coordinator: appDelegate.coordinator, updater: appDelegate.updater)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let coordinator: AppCoordinator
    let updater = Updater()

    override init() {
        Prefs.register()
        coordinator = AppCoordinator()
        super.init()
        SettingsWindowController.shared.updater = updater
    }

    /// Relancer l'app (Finder, Spotlight, Launchpad) alors qu'elle tourne déjà
    /// ouvre les réglages : c'est l'accès quand l'icône de la barre des menus est masquée.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        SettingsWindowController.shared.show()
        return false
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        coordinator.start()
    }
}
