import Foundation

/// Moteur alternatif : un modèle servi en local par Ollama (https://ollama.com).
/// Exemple : `ollama pull qwen3:4b` puis choisir « Ollama » dans les réglages.
struct OllamaEngine: CorrectionEngine {
    let model: String
    var baseURL = URL(string: "http://localhost:11434")!

    var displayName: String { "Ollama · \(model)" }

    func correct(_ text: String, language: AppLanguage?) async throws -> String {
        try await run(text, system: Prompts.correctionInstructions(language: language))
    }

    func rephrase(_ text: String, language: AppLanguage?) async throws -> String {
        try await run(text, system: Prompts.rephraseInstructions(language: language))
    }

    private struct Request: Encodable {
        struct Message: Encodable { let role: String; let content: String }
        let model: String
        let messages: [Message]
        let stream = false
        let think = false
        let options = ["temperature": 0]
    }

    private struct Response: Decodable {
        struct Message: Decodable { let content: String }
        let message: Message
    }

    private func run(_ text: String, system: String) async throws -> String {
        var request = URLRequest(url: baseURL.appending(path: "api/chat"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 60
        request.httpBody = try JSONEncoder().encode(Request(
            model: model,
            messages: [
                .init(role: "system", content: system + "\nRenvoie uniquement le texte final, sans les délimiteurs <<< >>>."),
                .init(role: "user", content: Prompts.userPrompt(text)),
            ]
        ))

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw EngineError(message: "Ollama ne répond pas sur \(baseURL.absoluteString). Est-il lancé ?")
        }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw EngineError(message: "Erreur Ollama : \(body)")
        }
        let content = try JSONDecoder().decode(Response.self, from: data).message.content
        return AppleIntelligenceEngine.preservingEdges(of: text, in: content)
    }
}
