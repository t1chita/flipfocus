#!/bin/bash
# Builds FlipFocus.app into ./build and (optionally) opens it.
set -euo pipefail
cd "$(dirname "$0")"

# Universal binary: runs natively on Apple Silicon and Intel Macs.
swift build -c release --arch arm64 --arch x86_64
BIN=.build/apple/Products/Release/FlipFocus
APP=build/FlipFocus.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/FlipFocus"
cp Resources/Info.plist "$APP/Contents/Info.plist"

if [ ! -f Resources/AppIcon.icns ]; then
  TMP=$(mktemp -d)
  swift Scripts/make-icon.swift "$TMP/icon.png"
  mkdir "$TMP/AppIcon.iconset"
  for s in 16 32 128 256 512; do
    sips -z $s $s "$TMP/icon.png" --out "$TMP/AppIcon.iconset/icon_${s}x${s}.png" >/dev/null
    sips -z $((s*2)) $((s*2)) "$TMP/icon.png" --out "$TMP/AppIcon.iconset/icon_${s}x${s}@2x.png" >/dev/null
  done
  iconutil -c icns "$TMP/AppIcon.iconset" -o Resources/AppIcon.icns
fi
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

codesign --force --deep --sign - "$APP" >/dev/null
echo "Built $APP"
if [ "${1:-}" = "--zip" ]; then
  VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Resources/Info.plist)
  ditto -c -k --sequesterRsrc --keepParent "$APP" "build/FlipFocus-$VERSION.zip"
  echo "Packaged build/FlipFocus-$VERSION.zip"
fi
[ "${1:-}" = "--open" ] && open "$APP" || true
