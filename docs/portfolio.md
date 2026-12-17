# Fiche portfolio (à coller dans ma-dev.fr/admin/projets/new)

Même structure que la fiche « Claude Bar ».

| Champ | Valeur |
|---|---|
| **slug** | `correcto` |
| **title** | Correcto |
| **description** | App macOS pour corriger et traduire n'importe quel texte en un double ⌘C, 100 % locale et sans quota. |
| **clientName** | Projet personnel |
| **projectDate** | Décembre 2026 |
| **tags** | Swift, macOS, Apple Intelligence |
| **projectUrl** | *(vide, ou le dépôt GitHub s'il est publié)* |
| **downloadUrl** | `https://ma-dev.fr/Correcto.dmg` |
| **image** | à téléverser : `docs/portfolio-cover.png` |

**longDescription**

> Correcto est une application native macOS qui corrige l'orthographe et la grammaire, reformule et traduit n'importe quel texte, dans n'importe quelle app. On sélectionne un texte, on fait ⌘C deux fois : un petit panneau s'ouvre avec la correction surlignée, et un clic remplace le texte d'origine. Née pour se passer des quotas des correcteurs en ligne, elle tourne entièrement en local grâce à Apple Intelligence et au traducteur intégré de macOS : aucune donnée n'est envoyée, aucun abonnement. Construite avec Claude Code.

**features**

- Correction et reformulation via Apple Intelligence (local)
- Traduction française, anglaise, turque et plus, hors ligne
- Double ⌘C dans n'importe quelle app, bouton Remplacer
- Discrète : pas d'icône dans le Dock, icône de barre des menus masquable
- Mises à jour automatiques

## Mise en ligne

1. Construire le DMG notarisé : `./scripts/build-dmg.sh` → `dist/Correcto.dmg`.
2. Le déposer dans `public/` du portfolio sur le serveur (comme `ClaudeBar.dmg`, ignoré par git).
3. Créer la fiche dans l'admin avec les valeurs ci-dessus.
