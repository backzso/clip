# Shared by build-app.sh and release.sh. Source scripts/app-config.sh first.

# assemble_app <built binary> <path of the .app to create>
# Puts the binary, Info.plist, icon and translations into a fresh app bundle.
assemble_app() {
    local binary="$1" app="$2"
    rm -rf "$app"
    mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
    cp "$binary" "$app/Contents/MacOS/Clip"
    sed -e "s|@APP_NAME@|$APP_NAME|g" \
        -e "s|@BUNDLE_ID@|$BUNDLE_ID|g" \
        -e "s|@VERSION@|$VERSION|g" \
        -e "s|@BUILD@|$BUILD|g" \
        -e "s|@RELEASES_URL@|$RELEASES_URL|g" \
        Config/Info.plist.in > "$app/Contents/Info.plist"
    cp -R Resources/*.lproj "$app/Contents/Resources/"
    cp Resources/AppIcon.icns "$app/Contents/Resources/"
    # The Ubuntu fonts of the Aubergine theme, when scripts/fetch-fonts.sh has downloaded them.
    if [ -d Resources/Fonts ]; then cp -R Resources/Fonts "$app/Contents/Resources/"; fi
}
