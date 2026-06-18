#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

APP_NAME="Island"
BUILD_DIR="$ROOT/.build/release"
APP_BUNDLE="$ROOT/build/Island.app"

echo "Building $APP_NAME (release)..."
swift build -c release

echo "Packaging $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$BUILD_DIR/$APP_NAME" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp "$ROOT/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

if [[ -f "$ROOT/Resources/AppIcon.icns" ]]; then
    cp "$ROOT/Resources/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
elif [[ -f "$ROOT/Resources/AppIcon.png" ]]; then
    "$ROOT/scripts/build_icon.sh"
    cp "$ROOT/Resources/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
fi

if [[ -f "$ROOT/Resources/MenuBarIcon.png" ]]; then
    cp "$ROOT/Resources/MenuBarIcon.png" "$APP_BUNDLE/Contents/Resources/MenuBarIcon.png"
fi

codesign --force --deep --sign - "$APP_BUNDLE" 2>/dev/null || true

echo "Done: $APP_BUNDLE"

if [[ "${1:-}" == "--run" ]]; then
    pkill -f "Island.app/Contents/MacOS" 2>/dev/null || true
    sleep 0.3
    open "$APP_BUNDLE"
fi
