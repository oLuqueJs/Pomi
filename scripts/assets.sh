#!/bin/bash
# Regenera o ícone (Support/Pomi.icns) e as imagens do README a partir do próprio app.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build
out="$(mktemp -d "${TMPDIR:-/tmp}/pomi-assets.XXXXXX")"
trap 'rm -rf "$out"' EXIT
POMI_SNAPSHOT="$out" "$(swift build --show-bin-path)/Pomi"
iconutil -c icns "$out/Pomi.iconset" -o Support/Pomi.icns
mkdir -p docs/images
cp "$out/Pomi.iconset/icon_256x256@2x.png" docs/images/icone.png
for f in "$out"/doc-*; do cp "$f" "docs/images/$(basename "${f#*/doc-}" | sed 's/^doc-//')"; done
ls -lh docs/images
