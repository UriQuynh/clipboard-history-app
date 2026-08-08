#!/bin/bash
set -e

APP_NAME="ClipboardHistory"
BINARY_NAME="ClipboardHistoryApp"

cd "$(dirname "$0")"

echo "==> Building (release)..."
swift build -c release

APP_DIR="$APP_NAME.app"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"

cp ".build/release/$BINARY_NAME" "$APP_DIR/Contents/MacOS/$BINARY_NAME"
cp Info.plist "$APP_DIR/Contents/Info.plist"

echo "==> Ad-hoc code signing..."
codesign --force --deep -s - "$APP_DIR"

echo "==> Installing to /Applications..."
rm -rf "/Applications/$APP_NAME.app"
mv "$APP_DIR" "/Applications/"

echo "==> Xong! Da cai vao /Applications/$APP_NAME.app"
echo "==> Dang mo app..."
open "/Applications/$APP_NAME.app"
