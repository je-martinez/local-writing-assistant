#!/bin/sh
set -eu

cache="$HOME/.cache/local-writing-assistant/r07"
mkdir -p "$cache"
cd "$cache"

archive=LanguageTool-6.6.zip
# Trust-on-first-use pin computed locally on 2026-12-10; no upstream hash is published on languagetool.org/download/.
checksum=53600506b399bb5ffe1e4c8dec794fd378212f14aaf38ccef9b6f89314d11631
if [ ! -f "$archive" ]; then
    temp=$(mktemp "$archive.XXXXXX")
    trap 'rm -f "$temp"' EXIT
    curl -fsSL "https://languagetool.org/download/$archive" -o "$temp"
    printf '%s  %s\n' "$checksum" "$temp" | shasum -a 256 -c -
    mv "$temp" "$archive"
fi
printf '%s  %s\n' "$checksum" "$archive" | shasum -a 256 -c -
shasum -a 256 "$archive"
unzip -oq "$archive"

# The upstream CLI manifest has publish = false, so use the tagged Git source.
cargo install harper-cli --git https://github.com/Automattic/harper --tag v3.4.0 \
    --version 3.4.0 --locked --root "$cache/harper"
