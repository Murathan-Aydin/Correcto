import SwiftUI
import KeyboardShortcuts
import ServiceManagement
import FoundationModels
import UniformTypeIdentifiers

struct SettingsView: View {
    @ObservedObject var updater: Updater

    var body: some View {
        TabView {
            GeneralSettings()
                .tabItem { Label("Général", systemImage: "gearshape") }
            LanguageSettings()
                .tabItem { Label("Langues", systemImage: "globe") }
            EngineSettings()
                .tabItem { Label("Moteur", systemImage: "cpu") }
            ExceptionSettings()
                .tabItem { Label("Exceptions", systemImage: "nosign") }
            UpdateSettings(updater: updater)
                .tabItem { Label("Mises à jour", systemImage: "arrow.triangle.2.circlepath") }
        }
        .frame(width: 480)
        .padding(.vertical, 8)
    }
}

private struct GeneralSettings: View {
    @AppStorage(Prefs.doubleCopyEnabled) private var doubleCopyEnabled = true
    @AppStorage(Prefs.doubleCopyInterval) private var doubleCopyInterval = 0.4
    @AppStorage(Prefs.defaultTab) private var defaultTab = PanelTab.correction.rawValue
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @AppStorage(Prefs.showMenuBarIcon) private var showMenuBarIcon = true
    @AppStorage(Prefs.animatePanel) private var animatePanel = true
    @State private var trusted = AXPermission.isTrusted

    var body: some View {
        Form {
            Section("Déclenchement") {
                Toggle("Ouvrir avec un double ⌘C", isOn: $doubleCopyEnabled)
                LabeledContent("Délai entre les deux ⌘C") {
                    HStack {
                        Slider(value: $doubleCopyInterval, in: 0.2...0.8, step: 0.05)
                        Text("\(Int(doubleCopyInterval * 1000)) ms")
                            .monospacedDigit()
                            .frame(width: 55, alignment: .trailing)
                    }
                }
                .disabled(!doubleCopyEnabled)
                KeyboardShortcuts.Recorder("Raccourci personnalisé :", name: .openPanel)
            }

            Section("Panneau") {
                Picker("Onglet à l'ouverture", selection: $defaultTab) {
                    ForEach(PanelTab.allCases) { Text($0.title).tag($0.rawValue) }
                }
                Toggle("Animer l'ouverture du panneau", isOn: $animatePanel)
            }

            Section {
                Toggle("Afficher l'icône dans la barre des menus", isOn: $showMenuBarIcon)
            } footer: {
                Text("Icône masquée : rouvre les réglages en relançant Correcto (Spotlight, Finder) ou avec la roue du panneau.")
            }

            Section("Système") {
                Toggle("Lancer au démarrage", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in
                        do {
                            if enabled { try SMAppService.mainApp.register() }
                            else { try SMAppService.mainApp.unregister() }
                        } catch {
                            launchAtLogin = SMAppService.mainApp.status == .enabled
                        }
                    }
                LabeledContent("Accessibilité") {
                    if trusted {
                        Label("Autorisée", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Autoriser…") { AXPermission.openSystemSettings() }
                    }
                }
                Text("Nécessaire pour « Remplacer », le raccourci personnalisé et une détection fiable du double ⌘C.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
            trusted = AXPermission.isTrusted
        }
    }
}

private struct LanguageSettings: View {
    @AppStorage(Prefs.primaryLanguage) private var primary = "en"
    @AppStorage(Prefs.secondaryLanguage) private var secondary = "fr"

    var body: some View {
        Form {
            Section {
                Picker("Traduire vers", selection: $primary) {
                    ForEach(AppLanguage.all) { Text($0.name).tag($0.code) }
                }
                Picker("Si le texte est déjà dans cette langue, traduire vers", selection: $secondary) {
                    ForEach(AppLanguage.all) { Text($0.name).tag($0.code) }
                }
            } footer: {
                Text("Exemple : un texte français est traduit en anglais, un texte anglais en français.")
            }

            Section("Prise en charge sur ce Mac") {
                ForEach(AppLanguage.all) { lang in
                    LabeledContent(lang.name) {
                        Text(AppleIntelligenceEngine.supports(lang) ? "Correction + traduction" : "Traduction")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(height: 460)
    }
}

private struct EngineSettings: View {
    @AppStorage(Prefs.engine) private var engine = EngineKind.appleIntelligence.rawValue
    @AppStorage(Prefs.ollamaModel) private var ollamaModel = "qwen3:4b"

    var body: some View {
        Form {
            Section {
                Picker("Moteur de correction", selection: $engine) {
                    ForEach(EngineKind.allCases) { Text($0.title).tag($0.rawValue) }
                }
                if engine == EngineKind.ollama.rawValue {
                    TextField("Modèle Ollama", text: $ollamaModel)
                    Text("Installe Ollama puis lance `ollama pull \(ollamaModel)`.")
                        .font(.caption).foregroundStyle(.secondary)
                } else if let message = AppleIntelligenceEngine.availabilityMessage {
                    Label(message, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                } else {
                    Label("Apple Intelligence est disponible.", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
            } footer: {
                Text("La traduction utilise toujours le traducteur intégré à macOS (local, sans quota).")
            }
        }
        .formStyle(.grouped)
    }
}

private struct UpdateSettings: View {
    @ObservedObject var updater: Updater

    var body: some View {
        Form {
            Section {
                LabeledContent("Version installée", value: updater.currentVersion)
                if updater.isConfigured {
                    Toggle("Rechercher automatiquement les mises à jour", isOn: Binding(
                        get: { updater.automaticallyChecks },
                        set: { updater.automaticallyChecks = $0 }))
                    Toggle("Télécharger et installer automatiquement", isOn: Binding(
                        get: { updater.automaticallyDownloads },
                        set: { updater.automaticallyDownloads = $0 }))
                        .disabled(!updater.automaticallyChecks)
                    LabeledContent("Dernière vérification") {
                        Text(updater.lastCheck.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "Jamais")
                    }
                    HStack {
                        Spacer()
                        Button("Rechercher maintenant") { updater.checkForUpdates() }
                            .disabled(!updater.canCheckForUpdates)
                    }
                } else {
                    Label("Mises à jour pas encore configurées (URL de l'appcast et clé de signature à renseigner dans Info.plist).",
                          systemImage: "info.circle")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct ExceptionSettings: View {
    @AppStorage(Prefs.personalWords) private var personalWords = ""
    @State private var excluded = ExcludedApps.bundleIDs

    var body: some View {
        Form {
            Section {
                TextEditor(text: $personalWords)
                    .font(.body)
                    .frame(height: 110)
                    .scrollContentBackground(.hidden)
            } header: {
                Text("Dictionnaire personnel")
            } footer: {
                Text("Un mot par ligne. La correction ne les modifiera jamais : noms propres, marques, jargon…")
            }

            Section {
                if excluded.isEmpty {
                    Text("Aucune application exclue.").foregroundStyle(.secondary)
                }
                ForEach(excluded, id: \.self) { id in
                    HStack {
                        AppRow(bundleID: id)
                        Spacer()
                        Button {
                            ExcludedApps.remove(id)
                            excluded = ExcludedApps.bundleIDs
                        } label: {
                            Image(systemName: "minus.circle.fill").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .pointerStyle(.link)
                        .help("Retirer")
                    }
                }
                Button("Ajouter une application…") { chooseApp() }
            } header: {
                Text("Applications exclues")
            } footer: {
                Text("Le double ⌘C n'ouvre pas Correcto dans ces apps. Le raccourci personnalisé reste actif.")
            }
        }
        .formStyle(.grouped)
    }

    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = true
        panel.prompt = "Exclure"
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            if let id = Bundle(url: url)?.bundleIdentifier { ExcludedApps.add(id) }
        }
        excluded = ExcludedApps.bundleIDs
    }
}

/// Icône et nom d'une app à partir de son bundle ID.
private struct AppRow: View {
    let bundleID: String

    var body: some View {
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
        HStack(spacing: 8) {
            if let url {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                    .resizable()
                    .frame(width: 20, height: 20)
            }
            Text(url.map { FileManager.default.displayName(atPath: $0.path).replacingOccurrences(of: ".app", with: "") } ?? bundleID)
        }
    }
}
