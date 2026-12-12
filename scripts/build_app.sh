#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="KuiSheMusic"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
INSTALL_PATH="/Applications/$APP_NAME.app"

echo "==> [1/5] Building release binary (Swift + C++ ViPER DSP)..."
cd "$ROOT_DIR"
swift build -c release
BIN_PATH="$(swift build -c release --show-bin-path)/$APP_NAME"

if [[ ! -f "$BIN_PATH" ]]; then
    echo "Error: compiled binary not found at $BIN_PATH"
    exit 1
fi

echo "==> [2/5] Generating macOS AppIcon..."
ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"
ICNS_PATH="$BUILD_DIR/AppIcon.icns"
mkdir -p "$BUILD_DIR"
swift "$ROOT_DIR/scripts/generate_icon.swift" "$ICONSET_DIR"
iconutil -c icns "$ICONSET_DIR" -o "$ICNS_PATH"

echo "==> [3/5] Assembling $APP_NAME.app bundle..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp "$ROOT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
cp "$ICNS_PATH" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

echo "==> [4/5] Code signing $APP_NAME.app..."
SIGN_ID="$(security find-identity -v -p codesigning 2>/dev/null | awk -F'"' '/Apple Development/ {print $2; exit}')"
if [[ -n "$SIGN_ID" ]]; then
    echo "    Signing with identity: $SIGN_ID"
    codesign --force --deep --options runtime --sign "$SIGN_ID" "$APP_BUNDLE" 2>/dev/null \
        || codesign --force --deep --sign "$SIGN_ID" "$APP_BUNDLE"
else
    echo "    Signing with ad-hoc identity (-)"
    codesign --force --deep --sign - "$APP_BUNDLE"
fi

echo "==> [5/5] Installing to $INSTALL_PATH..."
# Quit existing running instance if any so overwrite is clean
pkill -x "$APP_NAME" 2>/dev/null || true
sleep 0.3
rm -rf "$INSTALL_PATH"
cp -R "$APP_BUNDLE" "$INSTALL_PATH"

echo "✅ Done! Installed at: $INSTALL_PATH"
