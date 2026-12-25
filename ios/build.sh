#!/bin/bash
# Builds the iPhone app without an Xcode project or a signature: ios/build.sh <iphoneos|iphonesimulator> <output folder>
set -euo pipefail
sdk=$1
app=$2/Nunu.app
here=$(cd "$(dirname "$0")" && pwd)
case $sdk in
  iphoneos) target=arm64-apple-ios15.0 platform=iPhoneOS ;;
  iphonesimulator) target=arm64-apple-ios15.0-simulator platform=iPhoneSimulator ;;
  *) echo "unknown sdk: $sdk" >&2; exit 1 ;;
esac

mkdir -p "$app"
xcrun --sdk "$sdk" swiftc -parse-as-library -swift-version 5 -O -target "$target" "$here/App.swift" -o "$app/Nunu"
cp "$here/Info.plist" "$app/Info.plist"
plutil -insert CFBundleSupportedPlatforms -json "[\"$platform\"]" "$app/Info.plist"
plutil -convert binary1 "$app/Info.plist"
icon=$here/../app/public/maskable-icon-512x512.png
sips -z 120 120 "$icon" --out "$app/AppIcon60x60@2x.png" >/dev/null
sips -z 180 180 "$icon" --out "$app/AppIcon60x60@3x.png" >/dev/null
printf 'APPL????' > "$app/PkgInfo"
