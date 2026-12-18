import Foundation

/// Moteur de correction interchangeable (Apple Intelligence, Ollama, …).
protocol CorrectionEngine: Sendable {
    var displayName: String { get }
    func correct(_ text: String, language: AppLanguage?) async throws -> String
    func rephrase(_ text: String, language: AppLanguage?) async throws -> String
}

enum EngineKind: String, CaseIterable, Identifiable {
    case appleIntelligence, ollama
    var id: String { rawValue }
    var title: String {
        switch self {
        case .appleIntelligence: "Apple Intelligence (local)"
        case .ollama: "Ollama (modèle local)"
        }
    }
}

enum EngineFactory {
    static func correctionEngine() -> CorrectionEngine {
        let defaults = UserDefaults.standard
        let kind = EngineKind(rawValue: defaults.string(forKey: Prefs.engine) ?? "") ?? .appleIntelligence
        switch kind {
        case .appleIntelligence:
            return AppleIntelligenceEngine()
        case .ollama:
            return OllamaEngine(model: defaults.string(forKey: Prefs.ollamaModel) ?? "qwen3:4b")
        }
    }
}

struct EngineError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

/// Consignes partagées par tous les moteurs.
enum Prompts {
    static func correctionInstructions(language: AppLanguage?) -> String {
        let lang = language.map { " Le texte est en \($0.name.lowercased()) : réponds dans cette même langue." } ?? " Réponds dans la langue du texte."
        return """
        Tu es un correcteur orthographique et grammatical professionnel.
        Corrige UNIQUEMENT les fautes d'orthographe, de grammaire, de conjugaison, d'accord, \
        d'accentuation, de ponctuation et de majuscules.
        Ne reformule pas, ne change pas le style, ne traduis pas, n'ajoute ni ne retire d'idées.
        Conserve les retours à la ligne, les noms propres et les mots que tu ne connais pas.
        Si le texte est déjà correct, renvoie-le à l'identique.\(lang)\(PersonalDictionary.instruction())
        """
    }

    static func rephraseInstructions(language: AppLanguage?) -> String {
        let lang = language.map { " Le texte est en \($0.name.lowercased()) : réponds dans cette même langue." } ?? " Réponds dans la langue du texte."
        return """
        Tu reformules des textes pour les rendre plus clairs, fluides et naturels, \
        sans fautes, en gardant exactement le même sens, le même ton et une longueur proche.
        Ne traduis pas. Ne donne aucune explication.\(lang)\(PersonalDictionary.instruction())
        """
    }

    static func userPrompt(_ text: String) -> String {
        "Texte :\n<<<\n\(text)\n>>>"
    }
}
