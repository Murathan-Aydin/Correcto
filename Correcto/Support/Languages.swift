import Foundation
import NaturalLanguage

/// Langues proposées dans l'interface. Pour en ajouter une, il suffit d'ajouter une ligne.
struct AppLanguage: Identifiable, Hashable {
    let code: String   // code BCP-47 (« fr », « en », « tr »…)
    let name: String

    var id: String { code }
    var localeLanguage: Locale.Language { Locale.Language(identifier: code) }

    static let all: [AppLanguage] = [
        .init(code: "fr", name: "Français"),
        .init(code: "en", name: "Anglais"),
        .init(code: "tr", name: "Turc"),
        .init(code: "es", name: "Espagnol"),
        .init(code: "de", name: "Allemand"),
        .init(code: "it", name: "Italien"),
        .init(code: "pt", name: "Portugais"),
        .init(code: "nl", name: "Néerlandais"),
        .init(code: "ar", name: "Arabe"),
        .init(code: "ru", name: "Russe"),
        .init(code: "zh", name: "Chinois"),
        .init(code: "ja", name: "Japonais"),
        .init(code: "ko", name: "Coréen"),
    ]

    static func named(_ code: String) -> AppLanguage {
        all.first { $0.code == code } ?? .init(code: code, name: code.uppercased())
    }

    /// Détecte la langue d'un texte, limitée aux langues connues de l'app.
    static func detect(_ text: String) -> AppLanguage? {
        let recognizer = NLLanguageRecognizer()
        recognizer.languageConstraints = all.map { NLLanguage($0.code) }
        recognizer.processString(text)
        guard let lang = recognizer.dominantLanguage else { return nil }
        return named(lang.rawValue)
    }
}
