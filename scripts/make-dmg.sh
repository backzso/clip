#!/bin/bash
# Packs an app into a DMG whose window shows the app, an arrow and the Applications folder.
# usage: scripts/make-dmg.sh <Clip.app> <volume name> <output.dmg>
# Finder lays the window out, so macOS asks once to let the terminal control Finder.
set -euo pipefail
APP="$1"; NAME="$2"; DMG="$3"
cd "$(dirname "$0")/.."
VOLUME="/Volumes/$NAME"
if [ -e "$VOLUME" ]; then echo "Eject $VOLUME first." >&2; exit 1; fi

WORK="$(mktemp -d)"
cleanup() { hdiutil detach -quiet "$VOLUME" 2>/dev/null || true; rm -rf "$WORK"; }
trap cleanup EXIT

mkdir -p "$WORK/stage/.background"
ditto "$APP" "$WORK/stage/$(basename "$APP")"
ln -s /Applications "$WORK/stage/Applications"
cp packaging/dmg/background.tiff "$WORK/stage/.background/"
cp Resources/AppIcon.icns "$WORK/stage/.VolumeIcon.icns"
hdiutil create -quiet -volname "$NAME" -srcfolder "$WORK/stage" -fs HFS+ -format UDRW -ov "$WORK/rw.dmg"
hdiutil attach -quiet -readwrite -noverify -noautoopen "$WORK/rw.dmg"
SetFile -a C "$VOLUME"

osascript <<APPLESCRIPT
with timeout of 120 seconds
tell application "Finder"
    tell disk "$NAME"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set bounds of container window to {200, 160, 860, 608}
        set options to icon view options of container window
        set arrangement of options to not arranged
        set icon size of options to 128
        set text size of options to 13
        set background picture of options to file ".background:background.tiff"
        set position of item "$(basename "$APP")" of container window to {170, 210}
        set position of item "Applications" of container window to {490, 210}
        close
        open
        update without registering applications
        delay 2
        close
    end tell
end tell
end timeout
APPLESCRIPT

rm -rf "$VOLUME/.fseventsd"
sync
for _ in 1 2 3 4 5; do hdiutil detach -quiet "$VOLUME" && break; sleep 2; done
hdiutil convert -quiet "$WORK/rw.dmg" -format UDZO -imagekey zlib-level=9 -ov -o "$DMG"
