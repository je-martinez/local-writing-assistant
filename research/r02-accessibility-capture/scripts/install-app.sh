#!/bin/sh
# Builds the probe and installs it as an ad hoc signed app bundle outside the repository.
# TCC ties an ad hoc grant to the binary's code hash: run this once, before the Accessibility grant, and not after it.
set -eu
cd "$(dirname "$0")/.."
APP="$HOME/.cache/local-writing-assistant/r02/R02Probe.app"
swift build -c release --product r02-probe
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp .build/release/r02-probe "$APP/Contents/MacOS/R02Probe"
cp app/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - --identifier dev.lwa.r02-probe "$APP"
codesign --verify --strict "$APP"
codesign --display --verbose=4 "$APP" 2>&1 | grep -E '^(Identifier|Format|Signature|CDHash)='
