import Foundation

/// Clés UserDefaults partagées (utilisées via @AppStorage et UserDefaults).
enum Prefs {
    static let doubleCopyEnabled = "doubleCopyEnabled"
    static let doubleCopyInterval = "doubleCopyInterval"
    static let primaryLanguage = "primaryLanguage"     // langue cible par défaut
    static let secondaryLanguage = "secondaryLanguage" // cible si le texte est déjà dans la langue principale
    static let defaultTab = "defaultTab"
    static let engine = "engine"
    static let ollamaModel = "ollamaModel"
    static let showMenuBarIcon = "showMenuBarIcon"
    static let animatePanel = "animatePanel"
    static let personalWords = "personalWords"       // dictionnaire personnel, un mot par ligne
    static let excludedApps = "excludedApps"         // bundle IDs où le double ⌘C est ignoré
    static let panelCompactSize = "panelCompactSize" // tailles choisies à la souris
    static let panelExpandedSize = "panelExpandedSize"

    static func register() {
        UserDefaults.standard.register(defaults: [
            doubleCopyEnabled: true,
            doubleCopyInterval: 0.4,
            primaryLanguage: "en",
            secondaryLanguage: "fr",
            defaultTab: PanelTab.correction.rawValue,
            engine: EngineKind.appleIntelligence.rawValue,
            ollamaModel: "qwen3:4b",
            showMenuBarIcon: true,
            animatePanel: true,
            personalWords: "",
            excludedApps: [String](),
        ])
    }
}
