import AppKit
import Observation
import Translation

enum PanelTab: String, CaseIterable, Identifiable {
    case correction, translation
    var id: String { rawValue }
    var title: String { self == .correction ? "Correction" : "Traduire" }
    var icon: String { self == .correction ? "wand.and.sparkles" : "character.bubble" }
}

enum LoadState<Value> {
    case idle, loading, done(Value), failed(String)
}

@MainActor
@Observable
final class PanelModel {
    var tab: PanelTab = .correction
    var sourceText = ""
    var sourceApp: NSRunningApplication?
    var detectedLanguage: AppLanguage?

    // Correction
    var correction: LoadState<CorrectionResult> = .idle
    var isRephrased = false
    var isExpanded = false

    static let compactSize = CGSize(width: 380, height: 210)
    static let expandedSize = CGSize(width: 640, height: 520)
    var size: CGSize { isExpanded ? Self.expandedSize : Self.compactSize }

    // Traduction
    var sourceLanguageCode: String? = nil   // nil = détection automatique
    var targetLanguageCode = "en"
    var translation: LoadState<String> = .idle
    var translationConfig: TranslationSession.Configuration?

    @ObservationIgnored var onReplace: ((String) -> Void)?
    @ObservationIgnored var onSizeChange: ((CGSize) -> Void)?
    @ObservationIgnored private var task: Task<Void, Never>?
    private var engine: CorrectionEngine { EngineFactory.correctionEngine() }

    var engineName: String { engine.displayName }

    func load(text: String, sourceApp: NSRunningApplication?) {
        cancel()
        sourceText = text
        self.sourceApp = sourceApp
        detectedLanguage = AppLanguage.detect(text)
        tab = PanelTab(rawValue: UserDefaults.standard.string(forKey: Prefs.defaultTab) ?? "") ?? .correction
        correction = .idle
        translation = .idle
        sourceLanguageCode = nil
        isRephrased = false
        isExpanded = false
        chooseDefaultTarget()
        refreshCurrentTab()
    }

    func cancel() {
        task?.cancel()
        task = nil
    }

    func refreshCurrentTab() {
        switch tab {
        case .correction: if case .idle = correction { runCorrection() }
        case .translation: if case .idle = translation { requestTranslation() }
        }
    }

    // MARK: - Correction

    func runCorrection(rephrase: Bool = false) {
        cancel()
        correction = .loading
        isRephrased = rephrase
        let text = sourceText
        let language = detectedLanguage
        task = Task {
            do {
                let output = rephrase
                    ? try await engine.rephrase(text, language: language)
                    : try await engine.correct(text, language: language)
                guard !Task.isCancelled else { return }
                correction = .done(CorrectionResult(original: text, corrected: output))
            } catch {
                guard !Task.isCancelled else { return }
                correction = .failed(error.localizedDescription)
            }
        }
    }

    // MARK: - Traduction

    var effectiveSourceLanguage: AppLanguage? {
        sourceLanguageCode.map(AppLanguage.named) ?? detectedLanguage
    }

    /// Comme Reverso : si le texte est déjà dans la langue principale, on traduit vers la secondaire.
    private func chooseDefaultTarget() {
        let defaults = UserDefaults.standard
        let primary = defaults.string(forKey: Prefs.primaryLanguage) ?? "en"
        let secondary = defaults.string(forKey: Prefs.secondaryLanguage) ?? "fr"
        targetLanguageCode = detectedLanguage?.code == primary ? secondary : primary
    }

    func swapLanguages() {
        guard let source = effectiveSourceLanguage else { return }
        let oldTarget = targetLanguageCode
        targetLanguageCode = source.code
        sourceLanguageCode = oldTarget
        requestTranslation()
    }

    func requestTranslation() {
        translation = .loading
        let source = effectiveSourceLanguage?.localeLanguage
        let target = Locale.Language(identifier: targetLanguageCode)

        if source?.languageCode == target.languageCode {
            translation = .done(sourceText)
            translationConfig = nil
            return
        }
        if let current = translationConfig, current.source == source, current.target == target {
            translationConfig?.invalidate()   // relance avec les mêmes langues
        } else {
            translationConfig = .init(source: source, target: target)
        }
    }

    func performTranslation(with session: TranslationSession) async {
        do {
            let response = try await session.translate(sourceText)
            translation = .done(response.targetText)
        } catch {
            translation = .failed(error.localizedDescription)
        }
    }

    // MARK: - Actions

    var currentOutput: String? {
        switch tab {
        case .correction: if case .done(let r) = correction { return r.corrected }
        case .translation: if case .done(let t) = translation { return t }
        }
        return nil
    }

    func toggleExpanded() {
        isExpanded.toggle()
        onSizeChange?(size)
    }

    func replace() {
        guard let text = currentOutput else { return }
        onReplace?(text)
    }

    func copyOutput() {
        guard let text = currentOutput else { return }
        TextReplacer.copy(text)
    }
}
