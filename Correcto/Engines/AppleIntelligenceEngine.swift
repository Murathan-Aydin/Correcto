import Foundation
import FoundationModels

/// Modèle d'Apple Intelligence (~3 milliards de paramètres), embarqué dans macOS :
/// 100 % local, gratuit, sans quota ni téléchargement.
struct AppleIntelligenceEngine: CorrectionEngine {
    var displayName: String { "Apple Intelligence" }

    static var availabilityMessage: String? {
        switch SystemLanguageModel.default.availability {
        case .available:
            return nil
        case .unavailable(.appleIntelligenceNotEnabled):
            return "Apple Intelligence est désactivé (Réglages Système › Apple Intelligence et Siri)."
        case .unavailable(.deviceNotEligible):
            return "Ce Mac ne prend pas en charge Apple Intelligence."
        case .unavailable(.modelNotReady):
            return "Le modèle d'Apple Intelligence est en cours de téléchargement. Réessaie dans quelques minutes."
        case .unavailable:
            return "Apple Intelligence est indisponible."
        }
    }

    /// Langues que le modèle de correction gère sur ce Mac.
    static func supports(_ language: AppLanguage) -> Bool {
        SystemLanguageModel.default.supportedLanguages.contains { $0.languageCode == language.localeLanguage.languageCode }
    }

    func correct(_ text: String, language: AppLanguage?) async throws -> String {
        try await run(text, instructions: Prompts.correctionInstructions(language: language))
    }

    func rephrase(_ text: String, language: AppLanguage?) async throws -> String {
        try await run(text, instructions: Prompts.rephraseInstructions(language: language))
    }

    /// Filtre de sécurité adapté à la correction/reformulation d'un texte fourni par l'utilisateur :
    /// le filtre par défaut bloque à tort des textes anodins (adresses IP, vocabulaire technique…).
    private static let model = SystemLanguageModel(guardrails: .permissiveContentTransformations)

    private func run(_ text: String, instructions: String) async throws -> String {
        if let message = Self.availabilityMessage { throw EngineError(message: message) }

        // Génération de texte simple (pas de @Generable) : le filtre permissif ne s'applique qu'à elle.
        let session = LanguageModelSession(model: Self.model, instructions: instructions)
        do {
            let response = try await session.respond(
                to: Prompts.userPrompt(text),
                options: GenerationOptions(samplingMode: .greedy)
            )
            return Self.preservingEdges(of: text, in: response.content)
        } catch {
            throw Self.friendlyError(error)
        }
    }

    /// Messages en français, que l'erreur vienne de l'ancienne API (macOS 26) ou de la nouvelle (macOS 27).
    private static func friendlyError(_ error: Error) -> Error {
        enum Kind { case tooLong, language, guardrail, refusal, other }
        var kind = Kind.other
        if let error = error as? LanguageModelSession.GenerationError {
            switch error {
            case .exceededContextWindowSize: kind = .tooLong
            case .unsupportedLanguageOrLocale: kind = .language
            case .guardrailViolation: kind = .guardrail
            case .refusal: kind = .refusal
            default: break
            }
        }
        if #available(macOS 27, *), let error = error as? LanguageModelError {
            switch error {
            case .contextSizeExceeded: kind = .tooLong
            case .unsupportedLanguageOrLocale: kind = .language
            case .guardrailViolation: kind = .guardrail
            case .refusal: kind = .refusal
            default: break
            }
        }
        switch kind {
        case .tooLong:
            return EngineError(message: "Texte trop long pour le modèle local. Sélectionne un passage plus court.")
        case .language:
            return EngineError(message: "Cette langue n'est pas prise en charge par Apple Intelligence.")
        case .guardrail, .refusal:
            return EngineError(message: "Apple Intelligence a refusé ce texte (filtre de sécurité d'Apple). Essaie « Reformuler » ou le moteur Ollama.")
        case .other:
            return EngineError(message: error.localizedDescription)
        }
    }

    /// Le modèle supprime souvent les espaces/retours de début et de fin : on les remet.
    static func preservingEdges(of original: String, in output: String) -> String {
        let leading = original.prefix { $0.isWhitespace }
        let trailing = String(original.reversed().prefix { $0.isWhitespace }.reversed())
        return leading + strippingPromptMarkers(output, original: original) + trailing
    }

    /// Le modèle recopie parfois l'enveloppe du prompt (« Texte : », « <<< », « >>> ») :
    /// on la retire, sauf si elle faisait vraiment partie du texte d'origine.
    static func strippingPromptMarkers(_ output: String, original: String) -> String {
        var text = output.trimmingCharacters(in: .whitespacesAndNewlines)
        if !original.contains("Texte :"), text.hasPrefix("Texte :") {
            text = String(text.dropFirst("Texte :".count)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if !original.contains("<<<"), text.hasPrefix("<<<") {
            text = String(text.dropFirst(3)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if !original.contains(">>>"), text.hasSuffix(">>>") {
            text = String(text.dropLast(3)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return text
    }
}
