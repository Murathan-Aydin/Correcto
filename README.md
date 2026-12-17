<p align="center">
  <img src="Correcto/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" width="128" alt="Icône de Correcto">
</p>

<h1 align="center">Correcto</h1>

<p align="center">
  <a href="https://github.com/Murathan-Aydin/Correcto/releases/latest/download/Correcto.dmg">
    <img src="https://img.shields.io/badge/T%C3%A9l%C3%A9charger-Correcto.dmg-0A84FF?style=for-the-badge&logo=apple&logoColor=white" alt="Télécharger Correcto pour macOS">
  </a>
  <br>
  <sub>macOS 26 ou plus récent · signé et notarisé par Apple</sub>
</p>

Correcteur et traducteur pour macOS, 100 % local et sans quota.
Sélectionne du texte n'importe où, fais **⌘C deux fois** : un panneau s'ouvre pour corriger,
reformuler ou traduire, puis **Remplacer** colle le résultat à la place de la sélection.

- **Correction / reformulation** : Apple Intelligence (framework Foundation Models), ou Ollama en option.
- **Traduction** : framework Translation de macOS (français, anglais, turc, etc.).
- App de barre des menus, sans icône dans le Dock.

## Développement

```bash
brew install xcodegen      # si besoin
xcodegen generate          # régénère Correcto.xcodeproj depuis project.yml
open Correcto.xcodeproj
```

Le `.xcodeproj` est généré : modifie `project.yml`, pas le projet.

Au premier lancement, autorise Correcto dans **Réglages Système › Confidentialité et sécurité › Accessibilité**.

## Structure

| Dossier | Rôle |
|---|---|
| `App/` | Point d'entrée, barre des menus, coordinateur |
| `Trigger/` | Détection du double ⌘C, Accessibilité, simulation ⌘C/⌘V |
| `Panel/` | Panneau flottant, modèle, vues Correction/Traduction, diff |
| `Engines/` | Moteurs de correction (`CorrectionEngine`) : Apple Intelligence, Ollama |
| `Settings/` | Fenêtre de réglages |
| `Support/` | Préférences, liste des langues |

Pour ajouter une langue : une ligne dans `Support/Languages.swift`.

## Distribution (DMG sur ton site)

Une seule commande : archive Release, signature Developer ID, DMG, notarisation, agrafage.

```bash
./scripts/build-dmg.sh            # version lue dans project.yml
```

Sortie : `dist/Correcto-<version>.dmg` et `dist/Correcto.dmg` (nom fixe, pour un lien stable).

Avant la première fois, enregistrer le profil de notarisation dans le trousseau
(demande un mot de passe pour app, à créer sur https://account.apple.com) :

```bash
xcrun notarytool store-credentials correcto-notary --apple-id <ton-apple-id> --team-id L266993242
```

`SKIP_NOTARIZE=1 ./scripts/build-dmg.sh` produit un DMG signé mais non notarisé (test local).

## Mises à jour automatiques (Sparkle)

L'app lit `https://ma-dev.fr/correcto/appcast.xml`. La clé publique est dans `Correcto/Info.plist`,
la clé privée dans le trousseau (compte Sparkle « correcto ») : sans elle, impossible de publier.

**Publier une version :**

1. Augmenter `MARKETING_VERSION` et `CURRENT_PROJECT_VERSION` dans `project.yml`.
2. `./scripts/build-dmg.sh` : DMG notarisé + `dist/updates/appcast.xml` signé.
3. Mettre en ligne dans `public/` du portfolio :
   - `dist/Correcto.dmg` → `public/Correcto.dmg` (lien de téléchargement) ;
   - `dist/updates/*` → `public/correcto/` (appcast + DMG versionnés).

Garder `dist/updates/` entre deux versions : l'appcast liste toutes les versions publiées.
