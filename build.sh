#!/bin/bash
# Builds PhoneHeadset.app (macOS 13+).
# Usage:
#   ./build.sh                 Build native app into ./build/PhoneHeadset.app
#   ./build.sh --install       Build and install into /Applications/PhoneHeadset.app
#   ./build.sh --universal     Build Universal Binary (Apple Silicon + Intel)
#   ./build.sh --dmg           Also package into ./build/PhoneHeadset-<version>-macOS.dmg & .zip
#   (Flags can be combined, e.g. ./build.sh --universal --dmg)

set -euo pipefail
cd "$(dirname "$0")"

if ! command -v swiftc >/dev/null 2>&1; then
  echo "Error: swiftc not found. Install Xcode Command Line Tools:" >&2
  echo "  xcode-select --install" >&2
  exit 1
fi

INSTALL=false
UNIVERSAL=false
MAKE_DMG=false
VERSION="${VERSION:-$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)}"

for arg in "$@"; do
  case "$arg" in
    --install)   INSTALL=true ;;
    --universal) UNIVERSAL=true ;;
    --dmg)       MAKE_DMG=true ;;
    *) echo "Unknown flag: $arg" >&2; exit 1 ;;
  esac
done

APP="build/PhoneHeadset.app"
rm -rf build
mkdir -p "$APP/Contents/MacOS"

SOURCES=(Sources/Core.swift Sources/UI.swift Sources/main.swift)
FRAMEWORKS=(-framework AppKit -framework SwiftUI -framework AVFoundation)

if [[ "$UNIVERSAL" == "true" ]]; then
  echo "Compiling Universal Binary (arm64 + x86_64)..."
  swiftc -O -target arm64-apple-macosx13.0 -o build/PhoneHeadset-arm64 "${SOURCES[@]}" "${FRAMEWORKS[@]}"
  swiftc -O -target x86_64-apple-macosx13.0 -o build/PhoneHeadset-x86_64 "${SOURCES[@]}" "${FRAMEWORKS[@]}"
  lipo -create build/PhoneHeadset-arm64 build/PhoneHeadset-x86_64 -output "$APP/Contents/MacOS/PhoneHeadset"
  rm -f build/PhoneHeadset-arm64 build/PhoneHeadset-x86_64
else
  swiftc -O -o "$APP/Contents/MacOS/PhoneHeadset" "${SOURCES[@]}" "${FRAMEWORKS[@]}"
fi

cp Info.plist "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$APP/Contents/Info.plist"
codesign --force --deep --sign - "$APP"

echo "Built $APP (v$VERSION)"

if [[ "$MAKE_DMG" == "true" ]]; then
  STAGE="build/dmg-stage"
  rm -rf "$STAGE"
  mkdir -p "$STAGE"
  cp -R "$APP" "$STAGE/"
  ln -s /Applications "$STAGE/Applications"

  DMG="build/PhoneHeadset-${VERSION}-macOS.dmg"
  ZIP="build/PhoneHeadset-${VERSION}-macOS.zip"

  hdiutil create -volname "Phone Headset" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
  (cd build && zip -qry "$(basename "$ZIP")" "PhoneHeadset.app")
  (cd build && shasum -a 256 "$(basename "$DMG")" "$(basename "$ZIP")" > checksums.txt)
  rm -rf "$STAGE"

  echo "Packaged: $DMG"
  echo "Packaged: $ZIP"
fi

if [[ "$INSTALL" == "true" ]]; then
  rm -rf "/Applications/PhoneHeadset.app"
  cp -R "$APP" "/Applications/PhoneHeadset.app"
  echo "Installed to /Applications/PhoneHeadset.app"
  echo "Run:  open /Applications/PhoneHeadset.app"
else
  echo "Run:  open $APP"
fi
