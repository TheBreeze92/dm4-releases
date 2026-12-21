#!/bin/bash
# DM4 installer: curl -fsSL https://raw.githubusercontent.com/TheBreeze92/dm4-releases/main/install.sh | bash
# Downloads the latest DM4, puts it in Applications and opens it.
# With a key (the welcome page after payment adds it: ... | bash -s DM4-...), DM4 opens already unlocked.
# A file fetched by curl never gets macOS's "downloaded from the internet" flag, so there's no warning to click through.
set -euo pipefail

DEST="${DM4_DEST:-/Applications}"
# Apple silicon gets DM4.dmg; Intel Macs (macOS 10.15 Catalina or later) get DM4-intel.dmg
DMG="DM4.dmg"; [ "$(uname -m)" = "x86_64" ] && DMG="DM4-intel.dmg"
URL="https://github.com/TheBreeze92/dm4-releases/releases/latest/download/$DMG"
KEY="${1:-}"
if [ -n "$KEY" ] && ! [[ "$KEY" =~ ^DM4-[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$ ]]; then
  echo "That key doesn't look right. Copy the whole line from your welcome page again."; exit 1
fi

if [ "$(uname -s)" != "Darwin" ]; then
  echo "This installer is for Macs."; exit 1
fi
if [ "$(sw_vers -productVersion | awk -F. '{ printf "%d%03d", $1, $2 }')" -lt 10015 ]; then
  echo "DM4 needs macOS 10.15 Catalina or later."; exit 1
fi
[ -w "$DEST" ] || DEST="$HOME/Applications"
mkdir -p "$DEST"

TMP="$(mktemp -d)"; MNT="$TMP/mnt"
cleanup() { hdiutil detach -quiet "$MNT" 2>/dev/null || true; rm -rf "$TMP"; }
trap cleanup EXIT

echo "Downloading DM4..."
curl -fL --progress-bar -o "$TMP/DM4.dmg" "$URL"

osascript -e 'tell application "DM4" to quit' >/dev/null 2>&1 || true
hdiutil attach -quiet -nobrowse -readonly -mountpoint "$MNT" "$TMP/DM4.dmg"
rm -rf "$DEST/DM4.app"
ditto "$MNT/DM4.app" "$DEST/DM4.app"
xattr -dr com.apple.quarantine "$DEST/DM4.app" 2>/dev/null || true

if [ -n "$KEY" ]; then
  LIC="${DM4_LICENCE_DIR:-$HOME/Library/Application Support/DM4}"
  mkdir -p "$LIC" && printf '%s' "$KEY" > "$LIC/licence.txt"
  echo "Your key is in. DM4 opens unlocked."
fi

echo "DM4 is in $DEST. Opening it now."
[ -n "${DM4_NO_OPEN:-}" ] || open "$DEST/DM4.app"
