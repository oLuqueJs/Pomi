#!/bin/bash
# Verifica o artefato distribuído, após extrair o ZIP tal como quem o baixa.
set -euo pipefail
cd "$(dirname "$0")/.."

version="${1:?uso: scripts/verify-package.sh VERSION}"
require_file() {
  if [[ ! -s "$1" ]]; then echo "Arquivo ausente ou vazio no pacote: $1" >&2; exit 1; fi
}
arch="$(uname -m)"
archive="dist/Pomi-${version}-macos-${arch}.zip"
require_file "$archive"
(cd dist && shasum -a 256 -c SHA256SUMS.txt)

temp_dir="$(mktemp -d "${TMPDIR:-/tmp}/pomi-package-test.XXXXXX")"
trap 'rm -rf "$temp_dir"' EXIT
ditto -x -k "$archive" "$temp_dir"
app="$temp_dir/Pomi.app"
require_file "$app/Contents/MacOS/Pomi"
if [[ ! -x "$app/Contents/MacOS/Pomi" ]]; then echo "Pomi sem permissão de execução" >&2; exit 1; fi
require_file "$app/Contents/Resources/Pomi.icns"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")" = "${version%%[-+]*}"
test "$(/usr/libexec/PlistBuddy -c 'Print :PomiVersion' "$app/Contents/Info.plist")" = "$version"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app/Contents/Info.plist")" = Pomi
lipo "$app/Contents/MacOS/Pomi" -verify_arch "$arch"
codesign --verify --deep --strict "$app"
printf 'Pacote validado: %s\n' "$archive"
