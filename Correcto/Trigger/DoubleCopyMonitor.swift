import AppKit

/// Détecte un double ⌘C (⌘ maintenu, C pressé deux fois rapidement) dans n'importe quelle app.
///
/// - Avec la permission Accessibilité : écoute globale du clavier (précis).
/// - Sans : surveille le presse-papiers (deux copies rapprochées), aucune permission requise.
///
/// Dans les deux cas, le panneau ne s'ouvre que si le presse-papiers vient réellement de
/// changer : un double ⌘C sans texte sélectionné ne copie rien, donc n'ouvre rien.
@MainActor
final class DoubleCopyMonitor {
    var onTrigger: ((String) -> Void)?

    private var keyMonitor: Any?
    private var pollTimer: Timer?
    private var usesKeyboard = false
    private var lastCopyKeyAt: Date = .distantPast
    private var lastChangeCount = NSPasteboard.general.changeCount
    private var lastPasteboardChangeAt: Date = .distantPast
    private var previousPasteboardChangeAt: Date = .distantPast

    private var isEnabled: Bool { UserDefaults.standard.bool(forKey: Prefs.doubleCopyEnabled) }
    private var interval: TimeInterval {
        let value = UserDefaults.standard.double(forKey: Prefs.doubleCopyInterval)
        return value > 0 ? value : 0.4
    }

    func start() {
        usesKeyboard = AXPermission.isTrusted
        if usesKeyboard { startKeyMonitor() }
        startPasteboardPolling()
    }

    func restart() {
        stop()
        start()
    }

    func stop() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        pollTimer?.invalidate()
        pollTimer = nil
    }

    // MARK: - Mode clavier

    private func startKeyMonitor() {
        keyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            guard mods == .command,
                  event.charactersIgnoringModifiers?.lowercased() == "c",
                  !event.isARepeat else { return }
            Task { @MainActor in self?.copyKeyPressed() }
        }
    }

    private func copyKeyPressed() {
        guard isEnabled else { return }
        let now = Date()
        let isDouble = now.timeIntervalSince(lastCopyKeyAt) <= interval
        lastCopyKeyAt = isDouble ? .distantPast : now
        guard isDouble else { return }

        let pressedAt = now
        Task { @MainActor in
            // Laisse le temps à l'app source d'écrire dans le presse-papiers.
            try? await Task.sleep(for: .milliseconds(150))
            pollPasteboard()
            // Rien de copié pendant le double ⌘C (aucune sélection) : on n'ouvre pas.
            let window = interval + 0.3
            guard pressedAt.timeIntervalSince(lastPasteboardChangeAt) < window else { return }
            fire()
        }
    }

    // MARK: - Presse-papiers (horodatage + mode de repli sans permission)

    private func startPasteboardPolling() {
        lastChangeCount = NSPasteboard.general.changeCount
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.pollPasteboard() }
        }
    }

    private func pollPasteboard() {
        let count = NSPasteboard.general.changeCount
        guard count != lastChangeCount else { return }
        lastChangeCount = count
        previousPasteboardChangeAt = lastPasteboardChangeAt
        lastPasteboardChangeAt = Date()

        // Sans permission Accessibilité : deux copies rapprochées = double ⌘C.
        guard !usesKeyboard, isEnabled else { return }
        if lastPasteboardChangeAt.timeIntervalSince(previousPasteboardChangeAt) <= interval {
            lastPasteboardChangeAt = .distantPast
            fire()
        }
    }

    private func fire() {
        guard let text = NSPasteboard.general.string(forType: .string) else { return }
        onTrigger?(text)
    }
}
