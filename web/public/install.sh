#!/bin/bash
# Optional one-line installer for Phone Headset (Apple Silicon macOS)
# Usage:
#   curl -fsSL https://igotlinux.github.io/PhoneHeadset/install.sh | bash

set -euo pipefail

REPO="igotlinux/PhoneHeadset"
SITE="https://igotlinux.github.io/PhoneHeadset"
SHORTCUT_DEST="$HOME/Downloads/Call on Phone.shortcut"

echo ""
echo "  Phone Headset — Apple Silicon macOS Installer"
echo "  ---------------------------------------------"
echo "  Note: While Headset Mode is ON, macOS system Bluetooth pauses."
echo "  This will install:"
echo "    • PhoneHeadset.app -> /Applications"
echo "    • Optional 'Call on Phone' Siri Shortcut"
echo ""

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Error: Phone Headset is for macOS only." >&2
  exit 1
fi

# 1. Resolve latest release tag via GitHub redirect (avoids api.github.com 403 rate limits)
echo "[1/3] Finding latest Phone Headset release..."
LATEST_URL="$(curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/${REPO}/releases/latest")"
TAG="${LATEST_URL##*/}"
VER="${TAG#v}"

if [[ -z "$TAG" || "$TAG" == "latest" ]]; then
  echo "Error: Could not resolve latest release tag from GitHub." >&2
  exit 1
fi

ZIP_URL="https://github.com/${REPO}/releases/download/${TAG}/PhoneHeadset-${VER}-macOS.zip"
SHORTCUT_URL="${SITE}/Call-on-Phone.shortcut"
echo "      Latest version: ${TAG}"

# 2. Download & install PhoneHeadset.app (falls back to ~/Applications if /Applications isn't writable)
if [[ -w "/Applications" ]]; then
  APP_DEST="/Applications/PhoneHeadset.app"
else
  mkdir -p "$HOME/Applications"
  APP_DEST="$HOME/Applications/PhoneHeadset.app"
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "[2/3] Downloading & installing PhoneHeadset.app to ${APP_DEST}..."
curl -fSL --progress-bar "$ZIP_URL" -o "$TMP_DIR/PhoneHeadset.zip"
ditto -xk "$TMP_DIR/PhoneHeadset.zip" "$TMP_DIR/unzipped"

pkill -f "PhoneHeadset.app" >/dev/null 2>&1 || true
pkill -f "phoneheadset-bt" >/dev/null 2>&1 || true
rm -rf "$APP_DEST"
cp -R "$TMP_DIR/unzipped/PhoneHeadset.app" "$APP_DEST"
chmod +x "$APP_DEST/Contents/MacOS/PhoneHeadset"
[[ -f "$APP_DEST/Contents/MacOS/phoneheadset-bt" ]] && chmod +x "$APP_DEST/Contents/MacOS/phoneheadset-bt"
xattr -dr com.apple.quarantine "$APP_DEST" >/dev/null 2>&1 || true

# 3. Launch app
echo "[3/3] Launching Phone Headset..."
open "$APP_DEST"

# Optional guided Siri Shortcut install (opt-in via /dev/tty so curl | bash stays interactive)
ADD_SIRI="y"
if [[ -r /dev/tty ]]; then
  echo ""
  printf "  Add the 'Call on Phone' Siri Shortcut now? [Y/n]: " > /dev/tty
  read -r REPLY < /dev/tty || REPLY=""
  if [[ "$REPLY" =~ ^[Nn]$ ]]; then
    ADD_SIRI="n"
  fi
fi

if [[ "$ADD_SIRI" == "y" ]]; then
  echo "  Downloading & opening 'Call on Phone' in Apple Shortcuts..."
  if curl -fsSL "$SHORTCUT_URL" -o "$SHORTCUT_DEST"; then
    open "$SHORTCUT_DEST"
    echo "  -> Click 'Add Shortcut', then enable once:"
    echo "     Shortcuts -> Settings -> Advanced -> Allow Running Scripts"
  fi
else
  echo "  Skipped Siri Shortcut (download anytime at ${SITE})."
fi

echo ""
echo "  All set! Click the phone icon in your Mac's menu bar -> Connect,"
echo "  then pair 'PhoneHeadset' in your phone's Bluetooth settings."
echo ""
