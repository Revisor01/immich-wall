#!/bin/bash
# Beschreibt Kurzbefehle und Fokusfilter für macOS, was sonst nur Xcode beim Bauen macht. Aufruf: kurzbefehle.sh <Ordner für Metadata.appintents>
set -euo pipefail
ziel=$(cd "$1" && pwd)
cd "$(dirname "$0")/.."
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
sdk=$(xcrun --sdk macosx --show-sdk-path); dreier=arm64-apple-macosx15.0
echo '["AppIntent","EntityQuery","AppEntity","TransientEntity","AppEnum","AppShortcutProviding","AppShortcutsProvider","AnyResolverProviding","AppIntentsPackage","DynamicOptionsProvider","SetFocusFilterIntent"]' > "$t/protokolle.json"
grund=(xcrun swiftc -sdk "$sdk" -target "$dreier" -swift-version 6 -parse-as-library -wmo -I "$t")
"${grund[@]}" -emit-module -module-name ImmichWallKern -emit-module-path "$t/ImmichWallKern.swiftmodule" Sources/ImmichWallKern/*.swift
"${grund[@]}" -c -module-name ImmichWall -emit-const-values -Xfrontend -const-gather-protocols-file -Xfrontend "$t/protokolle.json" -o "$t/ImmichWall.o" Sources/ImmichWall/*.swift
ls "$t"
printf '%s\n' "$PWD"/Sources/ImmichWall/*.swift > "$t/quellen"
find "$t" . -maxdepth 1 -name '*.swiftconstvalues' > "$t/werte"
xcrun appintentsmetadataprocessor --toolchain-dir "$(dirname "$(dirname "$(dirname "$(xcrun --find swiftc)")")")" --module-name ImmichWall --sdk-root "$sdk" \
  --xcode-version "$(xcodebuild -version | awk '/Build/{print $3}')" --platform-family macOS --deployment-target 15.0 --target-triple "$dreier" \
  --source-file-list "$t/quellen" --swift-const-vals-list "$t/werte" --output "$ziel" --force --compile-time-extraction --deployment-aware-processing
test -s "$ziel/Metadata.appintents/extract.actionsdata"
