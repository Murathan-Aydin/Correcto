import AppKit
import ApplicationServices

enum AXPermission {
    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// Affiche la demande système d'autorisation Accessibilité.
    static func requestTrust() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    static func openSystemSettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }

    /// Rectangle (coordonnées Cocoa, origine en bas à gauche) du texte sélectionné
    /// dans l'app active, si l'app l'expose via l'Accessibilité.
    static func selectionBounds() -> CGRect? {
        guard isTrusted else { return nil }
        let system = AXUIElementCreateSystemWide()

        var focusedRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &focusedRef) == .success,
              let focusedRef, CFGetTypeID(focusedRef) == AXUIElementGetTypeID() else { return nil }
        let focused = focusedRef as! AXUIElement

        var rangeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(focused, kAXSelectedTextRangeAttribute as CFString, &rangeRef) == .success,
              let rangeRef else { return nil }

        var boundsRef: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(
            focused, kAXBoundsForRangeParameterizedAttribute as CFString, rangeRef, &boundsRef) == .success,
              let boundsRef, CFGetTypeID(boundsRef) == AXValueGetTypeID() else { return nil }

        var rect = CGRect.zero
        guard AXValueGetValue(boundsRef as! AXValue, .cgRect, &rect),
              rect.width > 0 || rect.height > 0 else { return nil }

        // AX utilise une origine en haut à gauche de l'écran principal.
        guard let primary = NSScreen.screens.first else { return nil }
        rect.origin.y = primary.frame.height - rect.maxY
        return rect
    }
}
