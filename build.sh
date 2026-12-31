#!/bin/zsh
# Builds a universal (Intel + Apple Silicon) app and DMG in dist/.
set -euo pipefail
cd "${0:A:h}"
APP="dist/Clipboard.app"
rm -rf build dist
mkdir -p build "$APP/Contents/MacOS" "$APP/Contents/Resources"
pids=()
for arch in arm64 x86_64; do
  xcrun swiftc -O -swift-version 5 -target $arch-apple-macos12.0 Sources/*.swift -o build/app-$arch &
  pids+=($!)
done
for pid in $pids; do wait $pid; done
lipo -create build/app-arm64 build/app-x86_64 -output "$APP/Contents/MacOS/Clipboard"
xcrun swift Resources/make-icon.swift build/AppIcon.iconset
iconutil -c icns build/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
mkdir build/dmg
cp -R "$APP" build/dmg/
ln -s /Applications build/dmg/Applications
hdiutil create -quiet -volname "Clipboard" -srcfolder build/dmg -format UDZO "dist/Clipboard.dmg"
lipo -archs "$APP/Contents/MacOS/Clipboard"
