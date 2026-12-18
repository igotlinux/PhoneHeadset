#!/bin/bash
# One-line installer for Phone Headset (macOS 13+, Apple Silicon & Intel)
# Usage:
#   curl -fsSL https://igotlinux.github.io/PhoneHeadset/install.sh | bash

set -euo pipefail

REPO="igotlinux/PhoneHeadset"
APP_DEST="/Applications/PhoneHeadset.app"
SHORTCUT_DEST="$HOME/Downloads/Call on Phone.shortcut"

echo ""
echo "  Phone Headset — macOS Installer"
echo "  --------------------------------"
echo "  This will install:"
echo "    • PhoneHeadset.app -> /Applications"
echo "    • scrcpy & adb (via Homebrew, if needed)"
echo "    • Optional 'Call on Phone' Siri Shortcut"
echo ""

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Error: Phone Headset is for macOS only." >&2
  exit 1
fi

# 1. Ensure Homebrew + helper tools (scrcpy, adb)
if ! command -v brew >/dev/null 2>&1; then
  echo "Homebrew is required to install scrcpy and adb."
  echo "Install Homebrew first, then re-run this command:"
  echo '  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"'
  exit 1
fi

MISSING=()
command -v scrcpy >/dev/null 2>&1 || MISSING+=(scrcpy)
command -v adb    >/dev/null 2>&1 || MISSING+=(android-platform-tools)

if [[ ${#MISSING[@]} -gt 0 ]]; then
  echo "[1/4] Installing helper tools (${MISSING[*]})..."
  brew install "${MISSING[@]}"
else
  echo "[1/4] Helper tools (scrcpy & adb) already installed."
fi

# 2. Fetch latest release assets from GitHub
echo "[2/4] Fetching latest Phone Headset release..."
RELEASE_JSON="$(curl -fsSL "https://api.github.com/repos/${REPO}/releases/latest")"
ZIP_URL="$(echo "$RELEASE_JSON" | grep -oE 'https://[^"]+PhoneHeadset-[^"]+-macOS\.zip' | head -n 1)"
SHORTCUT_URL="$(echo "$RELEASE_JSON" | grep -oE 'https://[^"]+Call-on-Phone\.shortcut' | head -n 1 || true)"

if [[ -z "$ZIP_URL" ]]; then
  echo "Error: Could not find latest macOS release archive on GitHub." >&2
  exit 1
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "[3/4] Installing PhoneHeadset.app to /Applications..."
curl -fsSL "$ZIP_URL" -o "$TMP_DIR/PhoneHeadset.zip"
ditto -xk "$TMP_DIR/PhoneHeadset.zip" "$TMP_DIR/unzipped"

pkill -f "PhoneHeadset.app" >/dev/null 2>&1 || true
rm -rf "$APP_DEST"
cp -R "$TMP_DIR/unzipped/PhoneHeadset.app" "$APP_DEST"
xattr -dr com.apple.quarantine "$APP_DEST" >/dev/null 2>&1 || true

# 3. Launch app
echo "[4/4] Launching Phone Headset..."
open "$APP_DEST"

# 4. Optional guided Siri Shortcut install (opt-in UX via /dev/tty so curl | bash stays interactive)
if [[ -n "$SHORTCUT_URL" ]]; then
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
    echo "  Opening 'Call on Phone' in Apple Shortcuts..."
    curl -fsSL "$SHORTCUT_URL" -o "$SHORTCUT_DEST"
    open "$SHORTCUT_DEST"
    echo "  -> Click 'Add Shortcut', then enable once:"
    echo "     Shortcuts -> Settings -> Advanced -> Allow Running Scripts"
  else
    echo "  Skipped Siri Shortcut (you can download it anytime from the website)."
  fi
fi

echo ""
echo "  All set! Look for the phone icon in your Mac's menu bar."
echo "  Next: enable USB or Wireless debugging on Android, plug in once,"
echo "        and click Audio -> USB -> Wi-Fi to go completely wireless."
echo ""
