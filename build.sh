#!/bin/bash
# Builds PhoneHeadset.app v2.0.0 (macOS 13+, Pure Bluetooth HFP + PBAP).
# Usage:
#   ./build.sh                 Build native app into ./build/PhoneHeadset.app
#   ./build.sh --install       Build and install into /Applications/PhoneHeadset.app
#   ./build.sh --universal     Build Universal Binary (Apple Silicon + Intel)
#   ./build.sh --dmg           Also package into styled ./build/PhoneHeadset-<version>-macOS.dmg & .zip
#   (Flags can be combined, e.g. ./build.sh --universal --dmg)

set -euo pipefail
cd "$(dirname "$0")"

if ! command -v swiftc >/dev/null 2>&1; then
  echo "Error: swiftc not found. Install Xcode Command Line Tools:" >&2
  echo "  xcode-select --install" >&2
  exit 1
fi

if ! command -v cmake >/dev/null 2>&1; then
  echo "Error: cmake not found. Install with: brew install cmake" >&2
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
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

SOURCES=(Sources/Core.swift Sources/Transcription.swift Sources/TranscriptsWindow.swift Sources/UI.swift Sources/main.swift)
FRAMEWORKS=(-framework AppKit -framework SwiftUI -framework AVFoundation -framework UniformTypeIdentifiers)

if [[ "$UNIVERSAL" == "true" ]]; then
  echo "Compiling Universal Binary (arm64 + x86_64)..."
  swiftc -O -target arm64-apple-macosx13.0 -o build/PhoneHeadset-arm64 "${SOURCES[@]}" "${FRAMEWORKS[@]}"
  swiftc -O -target x86_64-apple-macosx13.0 -o build/PhoneHeadset-x86_64 "${SOURCES[@]}" "${FRAMEWORKS[@]}"
  lipo -create build/PhoneHeadset-arm64 build/PhoneHeadset-x86_64 -output "$APP/Contents/MacOS/PhoneHeadset"
  rm -f build/PhoneHeadset-arm64 build/PhoneHeadset-x86_64
else
  swiftc -O -target "$(uname -m)-apple-macosx13.0" -o "$APP/Contents/MacOS/PhoneHeadset" "${SOURCES[@]}" "${FRAMEWORKS[@]}"
fi

cp Info.plist "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$APP/Contents/Info.plist"
if [[ -f "Assets/AppIcon.icns" ]]; then
  cp "Assets/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi
if [[ -f "Assets/Call-on-Phone.shortcut" ]]; then
  cp "Assets/Call-on-Phone.shortcut" "$APP/Contents/Resources/Call-on-Phone.shortcut"
  chmod 644 "$APP/Contents/Resources/Call-on-Phone.shortcut"
fi

# Build Skywalk + BTstack Bluetooth HFP/PBAP helper (phoneheadset-bt)
if [[ ! -d "third_party/btstack" ]]; then
  echo "Fetching BlueKitchen BTstack (personal / non-commercial license; see LICENSE)..."
  mkdir -p third_party
  git clone --depth 1 https://github.com/bluekitchen/btstack.git third_party/btstack >/dev/null
fi

BT_CMAKE_ARGS=(-DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_DEPLOYMENT_TARGET=13.0)
if [[ "$UNIVERSAL" == "true" ]]; then
  BT_CMAKE_ARGS+=(-DCMAKE_OSX_ARCHITECTURES="arm64;x86_64")
fi

echo "Building Bluetooth HFP/PBAP helper (phoneheadset-bt)..."
cmake -S Sources/BTHelper -B build/bt-helper "${BT_CMAKE_ARGS[@]}" >/dev/null
cmake --build build/bt-helper -j >/dev/null
cp build/bt-helper/phoneheadset-bt "$APP/Contents/MacOS/phoneheadset-bt"
chmod +x "$APP/Contents/MacOS/phoneheadset-bt"

# Build local whisper.cpp Metal transcription helper (phoneheadset-whisper, MIT license)
if [[ ! -d "third_party/whisper.cpp" ]]; then
  echo "Fetching whisper.cpp v1.9.6 (MIT license)..."
  mkdir -p third_party
  git clone --depth 1 --branch v1.9.6 https://github.com/ggml-org/whisper.cpp.git third_party/whisper.cpp >/dev/null
fi

echo "Building local Whisper Metal helper (phoneheadset-whisper)..."
cmake -S Sources/WhisperHelper -B build/whisper-helper "${BT_CMAKE_ARGS[@]}" >/dev/null
cmake --build build/whisper-helper -j >/dev/null
cp build/whisper-helper/phoneheadset-whisper "$APP/Contents/MacOS/phoneheadset-whisper"
chmod +x "$APP/Contents/MacOS/phoneheadset-whisper"

codesign --force --deep --sign - "$APP"

echo "Built $APP (v$VERSION)"

if [[ "$MAKE_DMG" == "true" ]]; then
  DMG="build/PhoneHeadset-${VERSION}-macOS.dmg"
  ZIP="build/PhoneHeadset-${VERSION}-macOS.zip"

  if command -v create-dmg >/dev/null 2>&1 && [[ -f "Assets/dmg-background.png" ]]; then
    STAGE="build/dmg-src"
    rm -rf "$STAGE"
    mkdir -p "$STAGE"
    cp -R "$APP" "$STAGE/"
    create-dmg \
      --volname "Phone Headset" \
      --volicon "Assets/AppIcon.icns" \
      --background "Assets/dmg-background.png" \
      --window-pos 200 120 \
      --window-size 660 420 \
      --icon-size 96 \
      --icon "PhoneHeadset.app" 180 205 \
      --hide-extension "PhoneHeadset.app" \
      --app-drop-link 480 205 \
      --no-internet-enable \
      "$DMG" \
      "$STAGE"
    rm -rf "$STAGE"
  else
    STAGE="build/dmg-stage"
    rm -rf "$STAGE"
    mkdir -p "$STAGE"
    cp -R "$APP" "$STAGE/"
    ln -s /Applications "$STAGE/Applications"
    hdiutil create -volname "Phone Headset" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
    rm -rf "$STAGE"
  fi

  (cd build && zip -qry "$(basename "$ZIP")" "PhoneHeadset.app")
  (cd build && shasum -a 256 "$(basename "$DMG")" "$(basename "$ZIP")" > checksums.txt)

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
