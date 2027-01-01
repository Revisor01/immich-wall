#!/bin/bash
# Baut „build/Immich Wall.app“; „installieren“ legt sie nach /Applications, „dmg“ macht das Abbild für GitHub, „paket“ das Paket für den Mac App Store.
# SIGNATUR nennt den Ordner mit Zertifikaten (<name>.cer, <name>.key): app und installer samt immich-wall.provisionprofile für „paket“, developer-id für ein beglaubigtes „dmg“.
# UNSPLASH=1 baut die private Fassung mit Unsplash; dessen Regeln erlauben keine veröffentlichten Hintergrundbild-Programme.
set -euo pipefail
cd "$(dirname "$0")/.."
ziel=${1:-}
arch=(); case "$ziel" in dmg|paket) arch=(--arch arm64 --arch x86_64);; esac
if [ -n "${UNSPLASH:-}" ]; then
  case "$ziel" in dmg|paket) echo "Die Fassung mit Unsplash wird nicht veröffentlicht." >&2; exit 1;; esac
  arch=(--scratch-path .build/unsplash -Xswiftc -DUNSPLASH)
fi
swift build -c release --product ImmichWall ${arch[@]+"${arch[@]}"}
bin=$(swift build -c release --show-bin-path ${arch[@]+"${arch[@]}"})
app="build/Immich Wall.app"
rm -rf "$app"; mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin/ImmichWall" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
cp -R Resources/symbol-dunkel.icns Resources/container-migration.plist Resources/*.lproj "$app/Contents/Resources/"
if [ -n "${UNSPLASH:-}" ]; then cat Resources/unsplash-en.strings >> "$app/Contents/Resources/en.lproj/Localizable.strings"; fi
# Ohne eigene deutsche Datei fiele macOS auf Englisch zurück.
sed -E 's/^("([^"\\]|\\.)*") = .*/\1 = \1;/' "$app/Contents/Resources/en.lproj/Localizable.strings" > "$app/Contents/Resources/de.lproj/Localizable.strings"
scripts/kurzbefehle.sh "$app/Contents/Resources"
xattr -cr "$app"
version=$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)
rechte=Resources/ImmichWall.entitlements
t=$(mktemp -d); bund="$t/signatur.keychain-db"
trap 'hdiutil detach -quiet "$t/abbild" 2>/dev/null || true; security delete-keychain "$bund" 2>/dev/null || true; rm -rf "$t"' EXIT

# Eigener Schlüsselbund nur für diesen Lauf, der des Benutzers bleibt unberührt.
schluessel() {
  local wort; wort=$(openssl rand -hex 16)
  security create-keychain -p "$wort" "$bund"
  for z in "$@"; do
    openssl x509 -inform der -in "$SIGNATUR/$z.cer" -out "$t/$z.pem"
    /usr/bin/openssl pkcs12 -export -inkey "$SIGNATUR/$z.key" -in "$t/$z.pem" -out "$t/$z.p12" -passout "pass:$wort"
    security import "$t/$z.p12" -k "$bund" -P "$wort" -T /usr/bin/codesign -T /usr/bin/productbuild >/dev/null
  done
  security set-key-partition-list -S apple-tool:,apple: -s -k "$wort" "$bund" >/dev/null
}
abdruck() { openssl x509 -in "$t/$1.pem" -noout -fingerprint -sha1 | sed 's/.*=//; s/://g'; }

beglaubigt=
signieren() {
  if [ -f "${SIGNATUR:-}/developer-id.cer" ]; then
    beglaubigt=1; schluessel developer-id
    codesign --force --options runtime --timestamp --keychain "$bund" --sign "$(abdruck developer-id)" --entitlements "$rechte" "$app"
  else
    codesign --force --sign - --entitlements "$rechte" "$app"
  fi
  codesign --verify --strict "$app"
}

case "$ziel" in
paket)
  schluessel app installer
  cp "$SIGNATUR/immich-wall.provisionprofile" "$app/Contents/embedded.provisionprofile"
  # Apple lehnt Pakete ab, deren Dateien nur root lesen darf.
  chmod -R a+rX "$app"
  xattr -cr "$app"
  cp "$rechte" "$t/rechte.plist"
  security cms -D -i "$SIGNATUR/immich-wall.provisionprofile" > "$t/profil.plist"
  for k in com.apple.application-identifier com.apple.developer.team-identifier; do
    /usr/libexec/PlistBuddy -c "Add :$k string $(/usr/libexec/PlistBuddy -c "Print :Entitlements:$k" "$t/profil.plist")" "$t/rechte.plist"
  done
  codesign --force --options runtime --timestamp --keychain "$bund" --sign "$(abdruck app)" --entitlements "$t/rechte.plist" "$app"
  codesign --verify --strict "$app"
  productbuild --component "$app" /Applications --keychain "$bund" --sign "$(abdruck installer)" "build/Immich-Wall-$version-$(plutil -extract CFBundleVersion raw Resources/Info.plist).pkg"
  ;;
dmg)
  dmg="build/Immich-Wall-$version.dmg"
  signieren
  hdiutil create -quiet -size 40m -fs HFS+ -volname "Immich Wall" "$t/roh.dmg"
  mkdir "$t/abbild"; hdiutil attach -quiet -nobrowse -mountpoint "$t/abbild" "$t/roh.dmg"
  ditto "$app" "$t/abbild/Immich Wall.app"; ln -s /Applications "$t/abbild/Applications"
  cp Resources/symbol-dunkel.icns "$t/abbild/.VolumeIcon.icns"; xcrun SetFile -a C "$t/abbild"
  hdiutil detach -quiet "$t/abbild"
  rm -f "$dmg"; hdiutil convert -quiet "$t/roh.dmg" -format UDZO -o "$dmg"
  if [ -n "$beglaubigt" ]; then
    codesign --timestamp --keychain "$bund" --sign "$(abdruck developer-id)" "$dmg"
    xcrun notarytool submit "$dmg" --wait --key "$APP_STORE_CONNECT_KEY_PATH" --key-id "$APP_STORE_CONNECT_KEY_ID" --issuer "$APP_STORE_CONNECT_ISSUER_ID"
    xcrun stapler staple "$dmg"
  fi
  shasum -a 256 "$dmg"
  ;;
*)
  signieren
  if [ "$ziel" = installieren ]; then rm -rf "/Applications/Immich Wall.app"; cp -R "$app" /Applications/; fi
  ;;
esac
