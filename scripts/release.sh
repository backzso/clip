#!/bin/bash
# Builds the universal release (Apple silicon and Intel), signs it with Developer ID,
# notarizes it and packs it into a DMG. Prints the DMG's SHA-256.
# usage: scripts/release.sh [--skip-notarize]
#   scripts/signing.local.sh (not in git) must export:
#     CLIP_DEVELOPER_ID    a "Developer ID Application" identity (its name or SHA-1)
#     CLIP_NOTARY_PROFILE  a keychain profile saved with `xcrun notarytool store-credentials`
#   --skip-notarize  builds, signs and packs without notarizing, to check the pipeline. Signs with
#                    CLIP_DEVELOPER_ID when set, else CLIP_SIGN_IDENTITY, else ad hoc.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/app-config.sh
source scripts/bundle.sh
if [ -f scripts/signing.local.sh ]; then source scripts/signing.local.sh; fi

NOTARIZE=1
for arg in "$@"; do
    case "$arg" in
        --skip-notarize) NOTARIZE=0 ;;
        *) echo "usage: scripts/release.sh [--skip-notarize]" >&2; exit 64 ;;
    esac
done

if [ "$NOTARIZE" = 1 ]; then
    : "${CLIP_DEVELOPER_ID:?set CLIP_DEVELOPER_ID in scripts/signing.local.sh}"
    : "${CLIP_NOTARY_PROFILE:?set CLIP_NOTARY_PROFILE in scripts/signing.local.sh}"
fi
IDENTITY="${CLIP_DEVELOPER_ID:-${CLIP_SIGN_IDENTITY:--}}"
if [ -n "${CLIP_DEVELOPER_ID:-}" ]; then TIMESTAMP=(--timestamp); else TIMESTAMP=(--timestamp=none); fi

# notarize <file to submit> <file to staple the ticket to>
notarize() {
    local output
    output="$(xcrun notarytool submit "$1" --keychain-profile "$CLIP_NOTARY_PROFILE" --wait 2>&1)" || {
        echo "$output" >&2
        return 1
    }
    echo "$output"
    if ! grep -q "status: Accepted" <<<"$output"; then
        echo "Notarization was not accepted. Details: xcrun notarytool log <id> --keychain-profile $CLIP_NOTARY_PROFILE" >&2
        return 1
    fi
    xcrun stapler staple "$2"
}

OUT="build/release"
APP="$OUT/$APP_NAME.app"
DMG="$OUT/$APP_NAME-$VERSION.dmg"
rm -rf "$OUT"
mkdir -p "$OUT"

ARCHS=(--arch arm64 --arch x86_64)
swift build -c release --product Clip "${ARCHS[@]}"
BIN_DIR="$(swift build -c release "${ARCHS[@]}" --show-bin-path)"
assemble_app "$BIN_DIR/Clip" "$APP"
codesign --force --options runtime "${TIMESTAMP[@]}" --sign "$IDENTITY" "$APP"
codesign --verify --strict "$APP"

if [ "$NOTARIZE" = 1 ]; then
    ditto -c -k --keepParent "$APP" "$OUT/$APP_NAME.zip"
    notarize "$OUT/$APP_NAME.zip" "$APP"
    rm "$OUT/$APP_NAME.zip"
fi

STAGE="$OUT/dmg"
mkdir -p "$STAGE"
ditto "$APP" "$STAGE/$APP_NAME.app"
ln -s /Applications "$STAGE/Applications"
hdiutil create -quiet -volname "$APP_NAME" -srcfolder "$STAGE" -ov -format UDZO "$DMG"
rm -rf "$STAGE"
codesign --force "${TIMESTAMP[@]}" --sign "$IDENTITY" "$DMG"
codesign --verify --strict "$DMG"

if [ "$NOTARIZE" = 1 ]; then
    notarize "$DMG" "$DMG"
    # The Homebrew cask downloads this DMG, so its version and checksum follow each release.
    SHA="$(shasum -a 256 "$DMG" | cut -d " " -f 1)"
    sed -i '' -e "s|^  version \".*\"|  version \"$VERSION\"|" -e "s|^  sha256 .*|  sha256 \"$SHA\"|" \
        packaging/homebrew/clip.rb
fi

shasum -a 256 "$DMG"
if [ "$NOTARIZE" = 1 ]; then
    echo "Built $APP and $DMG, notarized. packaging/homebrew/clip.rb now has this version and checksum."
else
    echo "Built $APP and $DMG, signed with $IDENTITY, not notarized."
fi
