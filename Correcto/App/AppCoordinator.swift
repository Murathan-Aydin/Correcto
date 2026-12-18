import AppKit
import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    /// Raccourci optionnel (configurable dans les réglages) qui copie la sélection et ouvre le panneau.
    static let openPanel = Self("openPanel")
}

/// Relie les déclencheurs (double ⌘C, raccourci) au panneau flottant.
@MainActor
final class AppCoordinator: ObservableObject {
    @Published private(set) var isAccessibilityTrusted = AXPermission.isTrusted

    private let doubleCopy = DoubleCopyMonitor()
    private let panelController = PanelController()
    private var trustTimer: Timer?

    func start() {
        doubleCopy.onTrigger = { [weak self] text in
            // Le double ⌘C est ignoré dans les apps exclues (le raccourci, lui, reste actif).
            guard !ExcludedApps.contains(NSWorkspace.shared.frontmostApplication) else { return }
            self?.open(with: text)
        }
        doubleCopy.start()

        KeyboardShortcuts.onKeyUp(for: .openPanel) { [weak self] in
            Task { @MainActor in await self?.copySelectionAndOpen() }
        }

        // La permission Accessibilité peut être accordée pendant que l'app tourne :
        // on la surveille pour basculer du mode presse-papiers au mode clavier.
        trustTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshTrust() }
        }

        if !AXPermission.isTrusted {
            AXPermission.requestTrust()
        }
    }

    func open(with text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        panelController.show(text: text,
                             sourceApp: NSWorkspace.shared.frontmostApplication,
                             anchor: AXPermission.selectionBounds())
    }

    func openFromClipboard() {
        open(with: NSPasteboard.general.string(forType: .string) ?? "")
    }

    /// Simule ⌘C dans l'app active puis ouvre le panneau avec le texte copié.
    private func copySelectionAndOpen() async {
        let before = NSPasteboard.general.changeCount
        KeySimulator.press(.c, command: true)
        try? await Task.sleep(for: .milliseconds(180))
        guard NSPasteboard.general.changeCount != before,
              let text = NSPasteboard.general.string(forType: .string) else { return }
        open(with: text)
    }

    private func refreshTrust() {
        let trusted = AXPermission.isTrusted
        guard trusted != isAccessibilityTrusted else { return }
        isAccessibilityTrusted = trusted
        doubleCopy.restart()
    }
}
