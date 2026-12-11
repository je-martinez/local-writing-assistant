#!/bin/sh
# Install the pinned llama.cpp build and the models in models.tsv into the cache.
# Usage: ./install.sh [model-id ...]   (no ids: every model in models.tsv)
set -eu

HERE=$(cd "$(dirname "$0")" && pwd)
CACHE="$HOME/.cache/local-writing-assistant/r06"
BUILD=b12977 # the build that llama.cpp release v1.1.1 points to (nightly-tag.txt)
ARCHIVE="llama-$BUILD-bin-macos-arm64.tar.gz"
ARCHIVE_SHA256=3eca6041c3a4e1a42c56136c34b88c55f5dc52028b8947f3e688548de1d7b1c9
COMMIT=1579b0254

sha_ok() { # sha_ok <file> <sha256>
  echo "$2  $1" | shasum -a 256 -c - >/dev/null 2>&1
}
check() {
  sha_ok "$1" "$2" || { echo "checksum mismatch: $1" >&2; exit 1; }
}

mkdir -p "$CACHE/dl" "$CACHE/tools" "$CACHE/models"

archive="$CACHE/dl/$ARCHIVE"
if ! sha_ok "$archive" "$ARCHIVE_SHA256"; then
  curl -fsSL --retry 3 -o "$archive" \
    "https://github.com/ggml-org/llama.cpp/releases/download/$BUILD/$ARCHIVE"
  check "$archive" "$ARCHIVE_SHA256"
fi
# Recreate the runtime from the verified archive on every run, so a modified cache is never reused.
rm -rf "$CACHE/tools/llama-$BUILD"
tar -xzf "$archive" -C "$CACHE/tools"
"$CACHE/tools/llama-$BUILD/llama-server" --version 2>&1 | grep "^version: .*(build ${BUILD#b}, commit $COMMIT)" ||
  { echo "unexpected llama.cpp version" >&2; exit 1; }

tail -n +2 "$HERE/models.tsv" | while IFS="$(printf '\t')" read -r id _ _ repo rev file _ sha _ _; do
  if [ "$#" -gt 0 ]; then
    case " $* " in *" $id "*) ;; *) continue ;; esac
  fi
  dest="$CACHE/models/$file"
  if [ -f "$dest" ]; then
    check "$dest" "$sha"
  else
    # Anonymous download pinned to the revision; -C - resumes a partial file.
    curl -fsSL --retry 3 -C - -o "$dest.part" "https://huggingface.co/$repo/resolve/$rev/$file"
    check "$dest.part" "$sha"
    mv "$dest.part" "$dest"
  fi
  echo "ok $id $file"
done
