#!/bin/bash
# Monta .build/Pomi.app a partir do executável do SwiftPM e assina ad hoc.
# Uso: scripts/bundle-app.sh [debug|release]
set -euo pipefail
cd "$(dirname "$0")/.."

configuration="${1:-debug}"
case "$configuration" in
  debug|release) ;;
  *) echo "uso: $0 [debug|release]" >&2; exit 64 ;;
esac

swift build -c "$configuration" --product Pomi
bin_dir="$(swift build -c "$configuration" --show-bin-path)"

app=".build/Pomi.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin_dir/Pomi" "$app/Contents/MacOS/Pomi"
cp Support/Info.plist "$app/Contents/Info.plist"
cp Support/Pomi.icns "$app/Contents/Resources/Pomi.icns"
codesign --force --sign - "$app"

echo "$app"
