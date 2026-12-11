#!/bin/sh
# Install the pinned llama.cpp build and the models in models.tsv into the cache.
# Usage: ./install.sh [model-id ...]   (no ids: every model in models.tsv)
set -eu

HERE=$(cd "$(dirname "$0")" && pwd)
CACHE="$HOME/.cache/local-writing-assistant/r06"
BUILD=b12977 # the build that llama.cpp release v1.1.1 points to (nightly-tag.txt)
ARCHIVE="llama-$BUILD-bin-macos-arm64.tar.gz"
ARCHIVE_SHA256=3eca6041c3a4e1a42c56136c34b88c55f5dc52028b8947f3e688548de1d7b1c9

check() { # check <file> <sha256>
  echo "$2  $1" | shasum -a 256 -c - >/dev/null || { echo "checksum mismatch: $1" >&2; exit 1; }
}

mkdir -p "$CACHE/dl" "$CACHE/tools" "$CACHE/models"

if [ ! -x "$CACHE/tools/llama-$BUILD/llama-server" ]; then
  curl -fsSL --retry 3 -o "$CACHE/dl/$ARCHIVE" \
    "https://github.com/ggml-org/llama.cpp/releases/download/$BUILD/$ARCHIVE"
  check "$CACHE/dl/$ARCHIVE" "$ARCHIVE_SHA256"
  tar -xzf "$CACHE/dl/$ARCHIVE" -C "$CACHE/tools"
fi
"$CACHE/tools/llama-$BUILD/llama-server" --version 2>&1 | grep '^version'

tail -n +2 "$HERE/models.tsv" | while IFS="$(printf '\t')" read -r id _ _ repo rev file bytes sha _ _; do
  if [ "$#" -gt 0 ]; then
    case " $* " in *" $id "*) ;; *) continue ;; esac
  fi
  dest="$CACHE/models/$file"
  if [ ! -f "$dest" ]; then
    # Anonymous download pinned to the revision; -C - resumes a partial file.
    curl -fsSL --retry 3 -C - -o "$dest.part" "https://huggingface.co/$repo/resolve/$rev/$file"
    check "$dest.part" "$sha"
    mv "$dest.part" "$dest"
  fi
  [ "$(stat -f %z "$dest")" = "$bytes" ] || { echo "size mismatch: $file" >&2; exit 1; }
  echo "ok $id $file"
done
