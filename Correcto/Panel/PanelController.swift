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

    init() {
        let root = PanelView(model: model, onClose: { [weak self] in self?.close() })
        let host = NSHostingView(rootView: root)
        host.frame = NSRect(origin: .zero, size: PanelModel.compactSize)
        host.autoresizingMask = [.width, .height]
        panel.contentView = host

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
        panel.setContentSize(model.size)
        panel.setFrameOrigin(origin(for: anchor))
        panel.orderFrontRegardless()
        panel.makeKey()
        installMonitors()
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
