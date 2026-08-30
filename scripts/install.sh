#!/usr/bin/env bash
#
# Installs a downloaded KeyWipe build into /Applications and re-signs it with
# a personal self-made certificate, so every update keeps the same code
# signing identity and macOS keeps the Accessibility grant instead of treating
# each ad hoc release as a brand new app.
#
# One time setup per Mac (manual, Keychain Access):
#   Keychain Access -> Certificate Assistant -> Create a Certificate...
#     Name:             KeyWipe Signing
#     Identity Type:    Self-Signed Root
#     Certificate Type: Code Signing
#
# Usage:
#   scripts/install.sh                  # find a mounted app, or mount the dmg in ~/Downloads
#   scripts/install.sh path/to/KeyWipe.app
#
set -euo pipefail

IDENTITY="KeyWipe Signing"
DEST="/Applications/KeyWipe.app"

MOUNTED_DMG=""
STAGE="$DEST.new"
cleanup() {
  rm -rf "$STAGE"
  if [ -n "$MOUNTED_DMG" ]; then
    hdiutil detach "$MOUNTED_DMG" -quiet 2>/dev/null || true
  fi
}
trap cleanup EXIT

# Locate the freshly downloaded app.
SRC="${1:-}"
if [ -z "$SRC" ]; then
  for candidate in /Volumes/*/KeyWipe.app "$HOME/Downloads/KeyWipe.app"; do
    if [ -d "$candidate" ]; then
      SRC="$candidate"
      break
    fi
  done
fi
if [ -z "$SRC" ]; then
  # Nothing unpacked yet: mount the newest KeyWipe dmg from ~/Downloads ourselves.
  DMG=$(ls -t "$HOME/Downloads"/KeyWipe*.dmg 2>/dev/null | head -n1 || true)
  if [ -n "$DMG" ]; then
    echo ">> mounting: $DMG"
    MOUNT_POINT=$(hdiutil attach "$DMG" -nobrowse -readonly | tail -1 | awk -F'\t' '{print $NF}')
    MOUNTED_DMG="$MOUNT_POINT"
    if [ -d "$MOUNT_POINT/KeyWipe.app" ]; then
      SRC="$MOUNT_POINT/KeyWipe.app"
    fi
  fi
fi
if [ -z "$SRC" ] || [ ! -d "$SRC" ]; then
  echo "error: KeyWipe.app not found. Download the dmg to ~/Downloads," >&2
  echo "       or pass the path: scripts/install.sh path/to/KeyWipe.app" >&2
  exit 1
fi

# Require the personal certificate so the identity is stable across updates.
if ! security find-certificate -c "$IDENTITY" login.keychain-db >/dev/null 2>&1; then
  echo "error: code signing identity '$IDENTITY' not found." >&2
  echo "Create it once in Keychain Access -> Certificate Assistant ->" >&2
  echo "Create a Certificate... (Self-Signed Root, Code Signing)." >&2
  exit 1
fi

echo ">> installing from: $SRC"
osascript -e 'tell application "KeyWipe" to quit' 2>/dev/null || true
pkill -x KeyWipe 2>/dev/null || true
sleep 1

# Stage, sign and verify beside the target, and only swap in once it is known
# good. Signing straight into place leaves a broken app installed whenever
# codesign fails, e.g. when the keychain prompt is dismissed.
rm -rf "$STAGE"
ditto "$SRC" "$STAGE"

xattr -dr com.apple.quarantine "$STAGE" 2>/dev/null || true
codesign --force --sign "$IDENTITY" "$STAGE"
codesign --verify --deep --strict "$STAGE"

rm -rf "$DEST"
mv "$STAGE" "$DEST"

echo ">> installed and signed as '$IDENTITY'"
echo ">> first launch after the cert change asks for Accessibility once, then"
echo ">> future updates installed with this script keep it"
open "$DEST"
