import AppKit
import SwiftUI

/// Panneau flottant qui ne vole pas le focus à l'app où se trouve le texte.
final class FloatingPanel: NSPanel {
    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: PanelModel.compactSize.width, height: PanelModel.compactSize.height),
                   styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
                   backing: .buffered, defer: false)
        isFloatingPanel = true
        level = .floating
        hidesOnDeactivate = false
        isMovableByWindowBackground = true
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        // Reste sur le bureau (Space) où il a été ouvert, sans suivre l'utilisateur.
        collectionBehavior = [.fullScreenAuxiliary, .transient, .ignoresCycle]
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class PanelController {
    private let panel = FloatingPanel()
    private let model = PanelModel()
    private var clickMonitor: Any?
    private var escapeMonitor: Any?
    private var workspaceObservers: [NSObjectProtocol] = []
    private var host: NSHostingView<PanelView>!

    init() {
        // Le contenu garde sa taille et reste collé à gauche dans un conteneur qui coupe
        // ce qui dépasse : en élargissant la fenêtre, le panneau se dévoile de gauche à droite.
        host = NSHostingView(rootView: PanelView(model: model, onClose: { [weak self] in self?.close() }))
        let container = NSView(frame: NSRect(origin: .zero, size: PanelModel.compactSize))
        container.clipsToBounds = true
        // Coins arrondis aussi pendant l'ouverture, pas seulement une fois le panneau déployé.
        container.wantsLayer = true
        container.layer?.cornerRadius = 11
        container.layer?.cornerCurve = .continuous
        container.layer?.masksToBounds = true
        container.addSubview(host)
        panel.contentView = container
        layoutHost()

        model.onReplace = { [weak self] text in
            guard let self else { return }
            let app = self.model.sourceApp
            self.close()
            Task { await TextReplacer.replace(with: text, in: app) }
        }
        model.onSizeChange = { [weak self] size in self?.resize(to: size) }
    }

    func show(text: String, sourceApp: NSRunningApplication?, anchor: CGRect?) {
        model.load(text: text, sourceApp: sourceApp)
        let target = NSRect(origin: origin(for: anchor), size: model.size)
        installMonitors()

        let animate = UserDefaults.standard.bool(forKey: Prefs.animatePanel)
            && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        guard animate else {
            panel.alphaValue = 1
            panel.setFrame(target, display: true)
            layoutHost()
            panel.orderFrontRegardless()
            panel.makeKey()
            return
        }

        // Ouverture : part tout petit depuis le coin haut gauche (près du pointeur),
        // puis grandit en largeur et en hauteur jusqu'à sa taille. Il est déjà visible au départ.
        let start = NSRect(x: target.minX, y: target.maxY - target.height * 0.12,
                           width: target.width * 0.12, height: target.height * 0.12)
        panel.alphaValue = 0.6
        panel.setFrame(start, display: false)
        layoutHost()
        panel.orderFrontRegardless()
        panel.makeKey()
        NSAnimationContext.runAnimationGroup { context in
            // Départ lent (on voit le panneau naître), fin douce.
            context.duration = 0.3
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.5, 0, 0.2, 1)
            panel.animator().setFrame(target, display: true)
            panel.animator().alphaValue = 1
        } completionHandler: { [weak self] in
            Task { @MainActor in self?.panel.invalidateShadow() }
        }
    }

    /// Le contenu SwiftUI garde la taille du modèle, ancré en haut à gauche du conteneur.
    private func layoutHost() {
        // Collé en haut à gauche : si la fenêtre est plus petite (animation), le bas et la
        // droite sont coupés, et la marge du bas s'ajuste quand la fenêtre grandit.
        let size = model.size
        let height = panel.contentView?.bounds.height ?? size.height
        host.frame = NSRect(x: 0, y: height - size.height, width: size.width, height: size.height)
        host.autoresizingMask = [.maxXMargin, .minYMargin]
    }

    func close() {
        panel.orderOut(nil)
        model.cancel()
        removeMonitors()
    }

    // MARK: - Position

    private func origin(for anchor: CGRect?) -> CGPoint {
        let size = model.size
        let reference = anchor ?? CGRect(origin: NSEvent.mouseLocation, size: .zero)
        let screen = NSScreen.screens.first { $0.frame.contains(reference.origin) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? .zero

        // Sous la sélection par défaut, au-dessus s'il n'y a pas la place.
        var origin = CGPoint(x: reference.minX, y: reference.minY - size.height - 8)
        if origin.y < visible.minY { origin.y = reference.maxY + 8 }
        origin.x = min(max(origin.x, visible.minX + 8), visible.maxX - size.width - 8)
        origin.y = min(max(origin.y, visible.minY + 8), visible.maxY - size.height - 8)
        return origin
    }

    /// Agrandit/réduit en gardant le coin haut gauche fixe, sans sortir de l'écran.
    private func resize(to size: CGSize) {
        let old = panel.frame
        let visible = (panel.screen ?? NSScreen.main)?.visibleFrame ?? old
        var frame = NSRect(x: old.minX, y: old.maxY - size.height, width: size.width, height: size.height)
        frame.origin.x = min(max(frame.minX, visible.minX + 8), visible.maxX - size.width - 8)
        frame.origin.y = min(max(frame.minY, visible.minY + 8), visible.maxY - size.height - 8)
        panel.setFrame(frame, display: true)
        layoutHost()
    }

    // MARK: - Fermeture (clic à l'extérieur, Échap, changement d'écran ou d'app)

    private func installMonitors() {
        removeMonitors()
        let center = NSWorkspace.shared.notificationCenter
        // Changement de bureau / d'écran plein écran : le panneau n'a plus de sens.
        workspaceObservers.append(center.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.close() }
        })
        // Passage à une autre app (⌘Tab, Dock…) : on ferme, sauf si c'est Correcto elle-même.
        workspaceObservers.append(center.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            guard app?.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
            Task { @MainActor in
                guard let self, app?.processIdentifier != self.model.sourceApp?.processIdentifier else { return }
                self.close()
            }
        })
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in self?.close() }
        }
        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // Échap
                self?.close()
                return nil
            }
            return event
        }
    }

    private func removeMonitors() {
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        if let escapeMonitor { NSEvent.removeMonitor(escapeMonitor) }
        clickMonitor = nil
        escapeMonitor = nil
        workspaceObservers.forEach { NSWorkspace.shared.notificationCenter.removeObserver($0) }
        workspaceObservers.removeAll()
    }
}
