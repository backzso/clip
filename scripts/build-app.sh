#!/bin/bash
# Builds build/<APP_NAME>.app from the Swift package and signs it.
# usage: scripts/build-app.sh [debug|release]
#   CLIP_APP_STORE=1     build the App Store variant (no auto-paste)
#   CLIP_DEBUG_HOOKS=1   keep the development hooks in a release build (performance checks)
#   CLIP_SIGN_IDENTITY   codesign identity; defaults to ad-hoc ("-").
#                        scripts/signing.local.sh (not in git) may export it.
set -euo pipefail
cd "$(dirname "$0")/.."
CONFIG="${1:-debug}"
source scripts/app-config.sh
if [ -f scripts/signing.local.sh ]; then source scripts/signing.local.sh; fi

SWIFT_FLAGS=()
if [ "${CLIP_APP_STORE:-0}" = "1" ]; then SWIFT_FLAGS+=(-Xswiftc -DCLIP_APP_STORE); fi
# CLIP_DEBUG_HOOKS=1 keeps the development hooks in an optimized build, for performance checks only.
if [ "${CLIP_DEBUG_HOOKS:-0}" = "1" ]; then SWIFT_FLAGS+=(-Xswiftc -DDEBUG); fi

swift build -c "$CONFIG" --product Clip ${SWIFT_FLAGS[@]+"${SWIFT_FLAGS[@]}"}
BIN_DIR="$(swift build -c "$CONFIG" --show-bin-path)"

APP="build/$APP_NAME.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Clip" "$APP/Contents/MacOS/Clip"
sed -e "s|@APP_NAME@|$APP_NAME|g" \
    -e "s|@BUNDLE_ID@|$BUNDLE_ID|g" \
    -e "s|@VERSION@|$VERSION|g" \
    -e "s|@BUILD@|$BUILD|g" \
    -e "s|@RELEASES_URL@|$RELEASES_URL|g" \
    Config/Info.plist.in > "$APP/Contents/Info.plist"
cp -R Resources/*.lproj "$APP/Contents/Resources/"
codesign --force --options runtime --timestamp=none --sign "${CLIP_SIGN_IDENTITY:--}" "$APP"
echo "Built $APP ($CONFIG), signed with ${CLIP_SIGN_IDENTITY:--}"
