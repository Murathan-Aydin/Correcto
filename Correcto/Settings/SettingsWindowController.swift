import AppKit
import SwiftUI

/// Fenêtre de réglages gérée à la main, ouvrable de partout (panneau, barre des menus,
/// relance de l'app), même quand l'icône de la barre des menus est masquée.
@MainActor
final class SettingsWindowController {
    static let shared = SettingsWindowController()

    var updater: Updater?
    private var window: NSWindow?

    func show() {
        let window = self.window ?? makeWindow()
        self.window = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let host = NSHostingController(rootView: SettingsView(updater: updater ?? Updater()))
        host.sizingOptions = .preferredContentSize
        let window = NSWindow(contentViewController: host)
        window.title = "Réglages"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        // S'ouvre sur l'écran courant (y compris par-dessus une app en plein écran)
        // au lieu de renvoyer sur le bureau où la fenêtre a été créée.
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        window.center()
        return window
    }
}
