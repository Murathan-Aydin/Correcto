import SwiftUI

struct MenuBarContent: View {
    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject var updater: Updater
    @AppStorage(Prefs.doubleCopyEnabled) private var doubleCopyEnabled = true

    var body: some View {
        Button("Ouvrir avec le presse-papiers") {
            coordinator.openFromClipboard()
        }

        Divider()

        Text(doubleCopyEnabled ? "Double ⌘C : actif" : "Double ⌘C : désactivé")

        if !coordinator.isAccessibilityTrusted {
            Button("Autoriser l'accessibilité…") {
                AXPermission.openSystemSettings()
            }
        }

        Divider()

        if updater.isConfigured {
            Button("Rechercher des mises à jour…") { updater.checkForUpdates() }
                .disabled(!updater.canCheckForUpdates)
        }

        Button("Réglages…") {
            SettingsWindowController.shared.show()
        }
        .keyboardShortcut(",")

        Button("Quitter Correcto") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
