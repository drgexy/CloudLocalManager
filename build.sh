#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
APP="${APP_PATH:-$ROOT/dist/CloudLocal Manager.app}"
MACOS="$APP/Contents/MacOS"
RESOURCES="$APP/Contents/Resources"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
ENTITLEMENTS="${ENTITLEMENTS:-}"

rm -rf "$APP"
mkdir -p "$MACOS" "$RESOURCES"
cp "$ROOT/Info.plist" "$APP/Contents/Info.plist"
if [[ -f "$ROOT/Assets/CloudLocalManager.icns" ]]; then
  cp "$ROOT/Assets/CloudLocalManager.icns" "$RESOURCES/CloudLocalManager.icns"
fi

swiftc \
  -parse-as-library \
  -target arm64-apple-macosx13.0 \
  -O \
  "$ROOT/Sources/CloudLocalManager.swift" \
  -o "$MACOS/CloudLocalManager" \
  -framework SwiftUI \
  -framework AppKit

xattr -cr "$APP"
if [[ -n "$ENTITLEMENTS" ]]; then
  codesign --force --deep --sign "$SIGN_IDENTITY" --entitlements "$ENTITLEMENTS" "$APP"
else
  codesign --force --deep --sign "$SIGN_IDENTITY" "$APP"
fi

echo "$APP"
