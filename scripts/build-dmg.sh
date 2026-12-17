#!/usr/bin/env bash
# Construit Correcto signé « Developer ID », le notarise et produit un .dmg prêt à mettre en ligne.
#
# Usage : ./tools/build-dmg.sh [version]          ex. ./tools/build-dmg.sh 1.1.0
#   NOTARY_PROFILE=correcto-notary  profil notarytool du trousseau (même équipe, réutilisable ; créé avec
#       xcrun notarytool store-credentials correcto-notary --apple-id <id> --team-id L266993242)
#   SKIP_NOTARIZE=1                  DMG signé mais non notarisé (test local)
#
# Sortie : dist/Correcto-<version>.dmg, dist/Correcto.dmg (copie au nom fixe, pour un lien stable)
#          et dist/updates/ (appcast.xml signé + DMG versionnés, pour les mises à jour Sparkle).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TEAM_ID="L266993242"
NOTARY_PROFILE="${NOTARY_PROFILE:-correcto-notary}"
VERSION="${1:-$(sed -n "s/.*MARKETING_VERSION: \"\(.*\)\"/\1/p" "$ROOT/project.yml")}"
BUILD_NUMBER="${BUILD_NUMBER:-$(sed -n "s/.*CURRENT_PROJECT_VERSION: \"\(.*\)\"/\1/p" "$ROOT/project.yml")}"
WORK="$ROOT/build/release"
DIST="$ROOT/dist"
ARCHIVE="$WORK/Correcto.xcarchive"
EXPORT="$WORK/export"
APP_NAME="Correcto"
DMG="$DIST/Correcto-$VERSION.dmg"

rm -rf "$WORK"; mkdir -p "$WORK" "$DIST"

echo "▸ Archive (version $VERSION, build $BUILD_NUMBER)"
# Hors sandbox : Accessibilité + simulation de ⌘V.
xcodebuild -project "$ROOT/Correcto.xcodeproj" -scheme Correcto -configuration Release \
  -destination 'generic/platform=macOS' -archivePath "$ARCHIVE" -allowProvisioningUpdates \
  ENABLE_APP_SANDBOX=NO MARKETING_VERSION="$VERSION" CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
  archive -quiet

echo "▸ Export Developer ID"
cat > "$WORK/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>developer-id</string>
  <key>teamID</key><string>$TEAM_ID</string>
  <key>signingStyle</key><string>automatic</string>
</dict></plist>
PLIST
xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath "$EXPORT" \
  -exportOptionsPlist "$WORK/ExportOptions.plist" -allowProvisioningUpdates -quiet

SRC_APP="$(find "$EXPORT" -maxdepth 1 -name '*.app' | head -1)"
APP="$EXPORT/$APP_NAME.app"
[ "$SRC_APP" = "$APP" ] || mv "$SRC_APP" "$APP"
codesign --verify --deep --strict "$APP"
echo "  signé par : $(codesign -dvv "$APP" 2>&1 | grep -m1 '^Authority=' | cut -d= -f2)"

echo "▸ Création du DMG"
STAGE="$WORK/dmg"
mkdir -p "$STAGE"
ditto "$APP" "$STAGE/$APP_NAME.app"
ln -s /Applications "$STAGE/Applications"
rm -f "$DMG"
hdiutil create -volname "$APP_NAME" -srcfolder "$STAGE" -fs HFS+ -format ULFO -ov "$DMG" -quiet
codesign --sign "Developer ID Application: Murathan Aydin ($TEAM_ID)" --timestamp "$DMG"

if [ "${SKIP_NOTARIZE:-0}" = "1" ]; then
  echo "⚠︎ Notarisation ignorée (SKIP_NOTARIZE=1) : Gatekeeper bloquera le DMG sur un autre Mac."
else
  echo "▸ Notarisation (profil $NOTARY_PROFILE, quelques minutes)"
  xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$DMG"
  spctl -a -t open --context context:primary-signature -vv "$DMG"
fi

# Les copies intermédiaires de l'app ne doivent pas rester enregistrées dans LaunchServices :
# (évite les doublons dans « Ouvrir avec » et les lancements de mauvaise copie).
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
for copy in "$APP" "$STAGE/$APP_NAME.app" "$ARCHIVE/Products/Applications/"*.app; do
  [ -d "$copy" ] && "$LSREGISTER" -u "$copy" 2>/dev/null || true
done
rm -rf "$STAGE"

cp -f "$DMG" "$DIST/Correcto.dmg"
shasum -a 256 "$DMG"

echo "▸ Appcast des mises à jour (Sparkle)"
# dist/updates/ garde toutes les versions publiées : generate_appcast les signe avec la clé
# privée du trousseau (compte « correcto ») et produit appcast.xml.
UPDATES="$DIST/updates"
mkdir -p "$UPDATES"
cp -f "$DMG" "$UPDATES/"
SPARKLE_BIN="$(find "$ROOT/build" "$HOME/Library/Developer/Xcode/DerivedData" -path '*artifacts/sparkle/Sparkle/bin/generate_appcast' -type f 2>/dev/null | head -1)"
[ -n "$SPARKLE_BIN" ] || { echo "generate_appcast introuvable (compiler une fois le projet)"; exit 1; }
"$SPARKLE_BIN" --account correcto --download-url-prefix "https://ma-dev.fr/correcto/" "$UPDATES"

echo "✔ $DMG"
echo "  À mettre en ligne dans public/ du portfolio :"
echo "    dist/Correcto.dmg        → public/Correcto.dmg      (lien de téléchargement)"
echo "    dist/updates/*           → public/correcto/         (appcast.xml + DMG versionnés)"
