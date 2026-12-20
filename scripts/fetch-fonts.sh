#!/bin/bash
# Downloads the Ubuntu fonts (Ubuntu Font Licence 1.0) into Resources/Fonts for the Aubergine theme.
# Without them the theme uses the system fonts. Run once before building; the build scripts bundle the folder.
set -euo pipefail
cd "$(dirname "$0")/.."
base=https://raw.githubusercontent.com/google/fonts/main/ufl
mkdir -p Resources/Fonts
for file in ubuntu/Ubuntu-Regular.ttf ubuntu/Ubuntu-Medium.ttf ubuntu/Ubuntu-Bold.ttf \
            ubuntumono/UbuntuMono-Regular.ttf ubuntu/UFL.txt; do
    name=$(basename "$file")
    curl -fsSL "$base/$file" -o "Resources/Fonts/$name"
    echo "$name: $(wc -c < "Resources/Fonts/$name") bytes"
done
