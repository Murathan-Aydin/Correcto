import Foundation

/// Résultat d'une correction, avec les mots modifiés calculés par diff
/// (on ne fait pas confiance au modèle pour lister ses propres changements).
struct CorrectionResult {
    struct Segment: Identifiable {
        let id: Int
        let text: String
        let isChanged: Bool
    }

    let original: String
    let corrected: String
    let segments: [Segment]
    let changeCount: Int

    init(original: String, corrected: String) {
        self.original = original
        self.corrected = corrected

        let old = Self.tokenize(original)
        let new = Self.tokenize(corrected)
        let diff = new.difference(from: old)

        var inserted = Set<Int>()
        for change in diff {
            if case .insert(let offset, _, _) = change { inserted.insert(offset) }
        }

        // Un token est « modifié » s'il a été inséré par la correction. Un espace entre
        // deux mots modifiés l'est aussi, pour compter « mot1 mot2 » comme une seule erreur.
        let isSpace = new.map { $0.allSatisfy(\.isWhitespace) }
        var status = new.indices.map { inserted.contains($0) && !isSpace[$0] }
        for i in new.indices where isSpace[i] && i > 0 && i + 1 < new.count {
            status[i] = status[i - 1] && status[i + 1]
        }

        // Regroupe les tokens consécutifs de même statut.
        var segments: [Segment] = []
        var buffer = ""
        var bufferChanged = false
        var changes = 0
        for (index, token) in new.enumerated() {
            let status = status[index]
            if status != bufferChanged, !buffer.isEmpty {
                segments.append(.init(id: segments.count, text: buffer, isChanged: bufferChanged))
                if bufferChanged { changes += 1 }
                buffer = ""
            }
            bufferChanged = status
            buffer += token
        }
        if !buffer.isEmpty {
            segments.append(.init(id: segments.count, text: buffer, isChanged: bufferChanged))
            if bufferChanged { changes += 1 }
        }

        // Une suppression pure (mot retiré) compte aussi comme une correction.
        let hasRemovalsOnly = changes == 0 && original != corrected
        self.segments = segments
        self.changeCount = hasRemovalsOnly ? 1 : changes
    }

    /// Découpe en mots, espaces et ponctuation.
    static func tokenize(_ text: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var currentKind: Int? = nil   // 0 = lettre/chiffre, 1 = espace
        for char in text {
            let kind: Int
            if char.isLetter || char.isNumber || char == "'" || char == "’" || char == "-" {
                kind = 0
            } else if char.isWhitespace {
                kind = 1
            } else {
                kind = 2 + tokens.count   // chaque ponctuation est un token à part
            }
            if kind != currentKind, !current.isEmpty {
                tokens.append(current)
                current = ""
            }
            currentKind = kind
            current.append(char)
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens
    }
}
