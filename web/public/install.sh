#!/bin/bash
# Easy one-line installer for Phone Headset (Apple Silicon macOS)
# Usage:
#   curl -fsSL https://igotlinux.github.io/PhoneHeadset/install.sh | bash

set -euo pipefail

REPO="igotlinux/PhoneHeadset"
SITE="https://igotlinux.github.io/PhoneHeadset"
SHORTCUT_DEST="$HOME/Downloads/Call on Phone.shortcut"

echo ""
echo "  Phone Headset — Easy macOS Installer"
echo "  ------------------------------------"
echo "  Requirements: Apple Silicon Mac (M1–M4) · macOS 13+"
echo "  Note: While Headset Mode is ON, macOS pauses other Bluetooth devices"
echo "        and restores Bluetooth automatically when you disconnect or quit."
echo ""

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Error: Phone Headset is built for macOS." >&2
  exit 1
fi

if [[ "$(uname -m)" != "arm64" ]]; then
  echo "Error: Phone Headset requires an Apple Silicon Mac (M1–M4). Intel Macs are not supported." >&2
  exit 1
fi

# 1. Resolve latest release tag via GitHub redirect (avoids API rate limits)
echo "[1/4] Checking latest release..."
LATEST_URL="$(curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/${REPO}/releases/latest")"
TAG="${LATEST_URL##*/}"
VER="${TAG#v}"

if [[ -z "$TAG" || "$TAG" == "latest" ]]; then
  echo "Error: Could not resolve latest release tag from GitHub." >&2
  exit 1
fi

ZIP_NAME="PhoneHeadset-${VER}-macOS.zip"
ZIP_URL="https://github.com/${REPO}/releases/download/${TAG}/${ZIP_NAME}"
CHECKSUMS_URL="https://github.com/${REPO}/releases/download/${TAG}/checksums.txt"
SHORTCUT_URL="${SITE}/Call-on-Phone.shortcut"
echo "      Found ${TAG}"

# 2. Download & verify SHA-256 checksum
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "[2/4] Downloading ${ZIP_NAME}..."
curl -fSL --progress-bar "$ZIP_URL" -o "$TMP_DIR/$ZIP_NAME"

if curl -fsSL "$CHECKSUMS_URL" -o "$TMP_DIR/checksums.txt" 2>/dev/null; then
  EXPECTED="$(awk -v name="$ZIP_NAME" '$2 == name { print $1 }' "$TMP_DIR/checksums.txt" || true)"
  if [[ -n "$EXPECTED" ]]; then
    ACTUAL="$(shasum -a 256 "$TMP_DIR/$ZIP_NAME" | awk '{ print $1 }')"
    if [[ "$ACTUAL" != "$EXPECTED" ]]; then
      echo "Error: SHA-256 checksum mismatch! Aborting install." >&2
      echo "  Expected: $EXPECTED" >&2
      echo "  Actual:   $ACTUAL" >&2
      exit 1
    fi
    echo "      SHA-256 verified (${ACTUAL:0:12}...)"
  fi
fi

# 3. Install to /Applications (or ~/Applications if not writable)
if [[ -w "/Applications" ]]; then
  APP_DEST="/Applications/PhoneHeadset.app"
else
  mkdir -p "$HOME/Applications"
  APP_DEST="$HOME/Applications/PhoneHeadset.app"
fi

echo "[3/4] Installing to ${APP_DEST}..."
ditto -xk "$TMP_DIR/$ZIP_NAME" "$TMP_DIR/unzipped"
pkill -f "PhoneHeadset.app" >/dev/null 2>&1 || true
pkill -f "phoneheadset-bt" >/dev/null 2>&1 || true
rm -rf "$APP_DEST"
cp -R "$TMP_DIR/unzipped/PhoneHeadset.app" "$APP_DEST"
chmod +x "$APP_DEST/Contents/MacOS/PhoneHeadset"
[[ -f "$APP_DEST/Contents/MacOS/phoneheadset-bt" ]] && chmod +x "$APP_DEST/Contents/MacOS/phoneheadset-bt"
xattr -dr com.apple.quarantine "$APP_DEST" >/dev/null 2>&1 || true

# 4. Launch app
echo "[4/4] Opening Phone Headset..."
open "$APP_DEST"

# Optional guided Siri Shortcut setup (opt-in via /dev/tty)
ADD_SIRI="y"
if [[ -r /dev/tty ]]; then
  echo ""
  printf "  Also add the optional 'Call on Phone' Siri Shortcut? [Y/n]: " > /dev/tty
  read -r REPLY < /dev/tty || REPLY=""
  if [[ "$REPLY" =~ ^[Nn]$ ]]; then
    ADD_SIRI="n"
  fi
fi

if [[ "$ADD_SIRI" == "y" ]]; then
  echo "  Opening 'Call on Phone' in Apple Shortcuts..."
  if curl -fsSL "$SHORTCUT_URL" -o "$SHORTCUT_DEST"; then
    open "$SHORTCUT_DEST"
    echo "  -> Click 'Add Shortcut', then enable once:"
    echo "     Shortcuts -> Settings -> Advanced -> Allow Running Scripts"
  fi
fi

echo ""
echo "  Done! Next 3 steps:"
echo "    1. Click the phone icon in your Mac's menu bar and click Connect."
echo "    2. On your Android phone, open Bluetooth settings and tap PhoneHeadset."
echo "    3. Confirm the matching 6-digit code and allow Contact sharing."
echo ""
