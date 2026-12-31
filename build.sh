#!/bin/zsh
# Builds into dist/:
#   Clipboard.app, Clipboard.dmg    universal (Intel + Apple Silicon)
#   Clipboard-Apple-Silicon.dmg     release download
#   Clipboard-Intel.dmg             release download
set -euo pipefail
cd "${0:A:h}"
rm -rf build dist
mkdir -p build dist

pids=()
for arch in arm64 x86_64; do
  xcrun swiftc -O -swift-version 5 -target $arch-apple-macos12.0 Sources/*.swift -o build/app-$arch &
  pids+=($!)
done
xcrun swift Resources/make-icon.swift build/AppIcon.iconset
iconutil -c icns build/AppIcon.iconset -o build/AppIcon.icns
for pid in $pids; do wait $pid; done
lipo -create build/app-arm64 build/app-x86_64 -output build/app-universal

# package <binary in build/> <dmg name>
package() {
  local folder="build/$1-dmg" app="build/$1-dmg/Clipboard.app"
  mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
  cp "build/$1" "$app/Contents/MacOS/Clipboard"
  cp build/AppIcon.icns "$app/Contents/Resources/"
  cp Resources/Info.plist "$app/Contents/"
  codesign --force --sign - "$app"
  codesign --verify --strict "$app"
  ln -s /Applications "$folder/Applications"
  hdiutil create -quiet -volname Clipboard -srcfolder "$folder" -format UDZO "dist/$2"
  echo "$2: $(lipo -archs "$app/Contents/MacOS/Clipboard")"
}
package app-universal Clipboard.dmg
package app-arm64 Clipboard-Apple-Silicon.dmg
package app-x86_64 Clipboard-Intel.dmg
cp -R build/app-universal-dmg/Clipboard.app dist/
