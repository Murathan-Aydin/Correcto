import Foundation

/// Mots que la correction ne doit jamais modifier (noms propres, jargon, marques…).
enum PersonalDictionary {
    /// Un mot par ligne (les virgules sont aussi acceptées).
    static var words: [String] {
        (UserDefaults.standard.string(forKey: Prefs.personalWords) ?? "")
            .components(separatedBy: CharacterSet(charactersIn: ",\n"))
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    /// Consigne ajoutée au prompt pour que le modèle laisse ces mots tels quels.
    static func instruction() -> String {
        let list = words
        guard !list.isEmpty else { return "" }
        return "\nNe modifie jamais ces mots, écris-les exactement ainsi : " + list.joined(separator: ", ") + "."
    }

    /// Filet de sécurité : si le modèle a quand même touché à un mot du dictionnaire,
    /// on remet le passage d'origine à cet endroit.
    static func restore(original: String, corrected: String) -> String {
        // Forme exacte de chaque mot du dictionnaire, retrouvée sans tenir compte de la casse.
        let canonical = Dictionary(words.map { ($0.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
        guard !canonical.isEmpty else { return corrected }

        let old = CorrectionResult.tokenize(original)
        let new = CorrectionResult.tokenize(corrected)
        var removed = Set<Int>(), inserted = Set<Int>()
        for change in new.difference(from: old) {
            switch change {
            case .remove(let offset, _, _): removed.insert(offset)
            case .insert(let offset, _, _): inserted.insert(offset)
            }
        }

        var output = ""
        var i = 0, j = 0
        while i < old.count || j < new.count {
            if removed.contains(i) || inserted.contains(j) || i >= old.count || j >= new.count {
                // Un passage modifié : les tokens retirés de l'original et ceux ajoutés.
                var oldRun: [String] = [], newRun: [String] = []
                while i < old.count, removed.contains(i) { oldRun.append(old[i]); i += 1 }
                while j < new.count, inserted.contains(j) { newRun.append(new[j]); j += 1 }
                if oldRun.isEmpty, newRun.isEmpty { break }   // sécurité : ne boucle jamais
                let touchesProtected = oldRun.contains { canonical[$0.lowercased()] != nil }
                guard touchesProtected else { output += newRun.joined(); continue }
                // Passage d'origine, mots du dictionnaire dans leur forme exacte, en gardant
                // la ponctuation finale ajoutée par la correction (« Oid » → « Oid. »).
                output += oldRun.map { canonical[$0.lowercased()] ?? $0 }.joined()
                if oldRun.last.map(isWord) == true {
                    output += newRun.reversed().prefix { !isWord($0) }.reversed().joined()
                }
            } else {
                output += new[j]
                i += 1; j += 1
            }
        }
        return output
    }

    private static func isWord(_ token: String) -> Bool {
        token.first.map { $0.isLetter || $0.isNumber } ?? false
    }
}
