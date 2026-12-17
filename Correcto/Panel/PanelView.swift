import SwiftUI
import Translation

struct PanelView: View {
    @Bindable var model: PanelModel
    var onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            Group {
                switch model.tab {
                case .correction: CorrectionView(model: model)
                case .translation: TranslationView(model: model)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            Divider()
            footer
        }
        .frame(width: model.size.width, height: model.size.height)
        .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 11))
        .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(Color.primary.opacity(0.12)))
        .clipShape(RoundedRectangle(cornerRadius: 11))
        .translationTask(model.translationConfig) { session in
            await model.performTranslation(with: session)
        }
        .onChange(of: model.tab) { model.refreshCurrentTab() }
    }

    private var header: some View {
        HStack(spacing: 4) {
            ForEach(PanelTab.allCases) { tab in
                Button {
                    model.tab = tab
                } label: {
                    Label(tab.title, systemImage: tab.icon)
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .foregroundStyle(model.tab == tab ? Color.accentColor : .secondary)
                        .background(model.tab == tab ? Color.accentColor.opacity(0.18) : .clear,
                                    in: RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .pointerStyle(.link)
            }
            Spacer()
            if model.tab == .correction, let lang = model.detectedLanguage {
                Text("\(lang.code.uppercased()) (détecté)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Button {
                // On ferme d'abord le panneau pour qu'il ne suive pas l'app
                // si macOS change d'écran en ouvrant les réglages.
                onClose()
                SettingsWindowController.shared.show()
            } label: {
                Image(systemName: "gearshape")
            }
            .buttonStyle(.borderless)
            .pointerStyle(.link)
            Button(action: onClose) {
                Image(systemName: "xmark")
            }
            .buttonStyle(.borderless)
            .pointerStyle(.link)
            .keyboardShortcut(.cancelAction)
        }
        .font(.system(size: 12))
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Button {
                model.replace()
            } label: {
                Label("Remplacer", systemImage: "arrow.left.arrow.right")
            }
            .keyboardShortcut(.return, modifiers: [])
            .disabled(model.currentOutput == nil)
            .pointerStyle(.link)

            if model.tab == .correction {
                Button {
                    model.runCorrection(rephrase: !model.isRephrased)
                } label: {
                    Label(model.isRephrased ? "Corriger" : "Reformuler",
                          systemImage: model.isRephrased ? "checkmark" : "sparkles")
                }
                .pointerStyle(.link)
            }

            Button {
                model.copyOutput()
            } label: {
                Image(systemName: "doc.on.doc")
            }
            .help("Copier")
            .disabled(model.currentOutput == nil)
            .pointerStyle(.link)

            Spacer()

            if model.tab == .correction {
                Text(model.engineName)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            Button {
                model.toggleExpanded()
            } label: {
                Image(systemName: model.isExpanded
                      ? "arrow.down.right.and.arrow.up.left"
                      : "arrow.up.left.and.arrow.down.right")
            }
            .buttonStyle(.borderless)
            .help(model.isExpanded ? "Réduire" : "Agrandir")
            .pointerStyle(.link)
        }
        .controlSize(.small)
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
    }
}

// MARK: - Correction

struct CorrectionView: View {
    var model: PanelModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                switch model.correction {
                case .idle, .loading:
                    ProgressView(model.isRephrased ? "Reformulation…" : "Correction…")
                        .controlSize(.small)
                    Text(model.sourceText)
                        .foregroundStyle(.secondary)
                case .failed(let message):
                    Label(message, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                case .done(let result):
                    summary(result)
                    highlighted(result)
                        .font(.system(size: 15))
                        .textSelection(.enabled)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func summary(_ result: CorrectionResult) -> some View {
        if model.isRephrased {
            Label("Texte reformulé", systemImage: "sparkles")
                .font(.caption).foregroundStyle(.secondary)
        } else if result.changeCount == 0 {
            Label("Aucune erreur trouvée", systemImage: "checkmark.circle.fill")
                .font(.caption).foregroundStyle(.green)
        } else {
            HStack(spacing: 6) {
                Text("\(result.changeCount)")
                    .font(.caption2.bold())
                    .padding(.horizontal, 5).padding(.vertical, 1)
                    .background(Color.accentColor.opacity(0.2), in: RoundedRectangle(cornerRadius: 4))
                Text(result.changeCount > 1 ? "erreurs corrigées" : "erreur corrigée")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func highlighted(_ result: CorrectionResult) -> Text {
        var string = AttributedString()
        for segment in result.segments {
            var part = AttributedString(segment.text)
            if segment.isChanged && !model.isRephrased {
                part.foregroundColor = .accentColor
                part.underlineStyle = .init(pattern: .dash, color: .accentColor)
            }
            string.append(part)
        }
        return Text(string)
    }
}

// MARK: - Traduction

struct TranslationView: View {
    @Bindable var model: PanelModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            languageBar
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    Text(model.sourceText)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    switch model.translation {
                    case .idle, .loading:
                        ProgressView().controlSize(.small)
                    case .failed(let message):
                        Label(message, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    case .done(let text):
                        Text(text)
                            .font(.system(size: 15))
                            .textSelection(.enabled)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var languageBar: some View {
        HStack(spacing: 8) {
            Picker("De", selection: $model.sourceLanguageCode) {
                Text(model.detectedLanguage.map { "\($0.name) (détecté)" } ?? "Détection auto")
                    .tag(String?.none)
                Divider()
                ForEach(AppLanguage.all) { lang in
                    Text(lang.name).tag(String?.some(lang.code))
                }
            }
            .labelsHidden()
            .pointerStyle(.link)
            .frame(width: 140)

            Button {
                model.swapLanguages()
            } label: {
                Image(systemName: "arrow.left.arrow.right")
            }
            .buttonStyle(.borderless)
            .pointerStyle(.link)

            Picker("Vers", selection: $model.targetLanguageCode) {
                ForEach(AppLanguage.all) { lang in
                    Text(lang.name).tag(lang.code)
                }
            }
            .labelsHidden()
            .pointerStyle(.link)
            .frame(width: 120)

            Spacer()
        }
        .controlSize(.small)
        .onChange(of: model.sourceLanguageCode) { model.requestTranslation() }
        .onChange(of: model.targetLanguageCode) { model.requestTranslation() }
    }
}
