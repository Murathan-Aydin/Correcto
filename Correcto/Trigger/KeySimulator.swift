import AppKit
import Carbon.HIToolbox

/// Envoie des raccourcis clavier à l'app active (nécessite la permission Accessibilité).
enum KeySimulator {
    enum Key {
        case c, v
        var code: CGKeyCode {
            switch self {
            case .c: CGKeyCode(kVK_ANSI_C)
            case .v: CGKeyCode(kVK_ANSI_V)
            }
        }
    }

    static func press(_ key: Key, command: Bool) {
        let source = CGEventSource(stateID: .combinedSessionState)
        let down = CGEvent(keyboardEventSource: source, virtualKey: key.code, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: key.code, keyDown: false)
        if command {
            down?.flags = .maskCommand
            up?.flags = .maskCommand
        }
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
    }
}

/// Remplace la sélection dans l'app d'origine : presse-papiers + ⌘V, puis restauration.
enum TextReplacer {
    @MainActor
    static func replace(with text: String, in app: NSRunningApplication?) async {
        let pasteboard = NSPasteboard.general
        let saved = pasteboard.pasteboardItems?.map { item -> NSPasteboardItem in
            let copy = NSPasteboardItem()
            for type in item.types {
                if let data = item.data(forType: type) { copy.setData(data, forType: type) }
            }
            return copy
        } ?? []

        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)

        app?.activate()
        try? await Task.sleep(for: .milliseconds(150))
        KeySimulator.press(.v, command: true)

        // Restaure le presse-papiers d'origine une fois le collage effectué.
        try? await Task.sleep(for: .milliseconds(500))
        pasteboard.clearContents()
        if !saved.isEmpty { pasteboard.writeObjects(saved) }
    }

    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
