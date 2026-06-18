#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SOURCE="${1:-$ROOT/Resources/AppIcon.png}"
ICONSET="$ROOT/Resources/AppIcon.iconset"
OUTPUT="$ROOT/Resources/AppIcon.icns"

if [[ ! -f "$SOURCE" ]]; then
    echo "Missing icon source: $SOURCE"
    echo "Add a 1024x1024 PNG at Resources/AppIcon.png, then run:"
    echo "  ./scripts/build_icon.sh"
    exit 1
fi

rm -rf "$ICONSET"
mkdir -p "$ICONSET"

make_icon() {
    local size="$1"
    local name="$2"
    sips -z "$size" "$size" "$SOURCE" --out "$ICONSET/$name" >/dev/null
}

make_icon 16  icon_16x16.png
make_icon 32  icon_16x16@2x.png
make_icon 32  icon_32x32.png
make_icon 64  icon_32x32@2x.png
make_icon 128 icon_128x128.png
make_icon 256 icon_128x128@2x.png
make_icon 256 icon_256x256.png
make_icon 512 icon_256x256@2x.png
make_icon 512 icon_512x512.png
make_icon 1024 icon_512x512@2x.png

iconutil -c icns "$ICONSET" -o "$OUTPUT"
rm -rf "$ICONSET"

echo "Wrote $OUTPUT"
