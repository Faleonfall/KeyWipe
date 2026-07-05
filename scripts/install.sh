#!/usr/bin/env bash
#
# Installs a downloaded KeyWipe build into /Applications and re-signs it with
# a personal self-made certificate, so every update keeps the same code
# signing identity and macOS keeps the Input Monitoring and Accessibility
# grants instead of treating each ad hoc release as a brand new app.
#
# One time setup per Mac (manual, Keychain Access):
#   Keychain Access -> Certificate Assistant -> Create a Certificate...
#     Name:             KeyWipe Signing
#     Identity Type:    Self-Signed Root
#     Certificate Type: Code Signing
#
# Usage:
#   scripts/install.sh                  # find the app in /Volumes or ~/Downloads
#   scripts/install.sh path/to/KeyWipe.app
#
set -euo pipefail

IDENTITY="KeyWipe Signing"
DEST="/Applications/KeyWipe.app"

# Locate the freshly downloaded app.
SRC="${1:-}"
if [ -z "$SRC" ]; then
  for candidate in "/Volumes/KeyWipe/KeyWipe.app" "$HOME/Downloads/KeyWipe.app"; do
    if [ -d "$candidate" ]; then
      SRC="$candidate"
      break
    fi
  done
fi
if [ -z "$SRC" ] || [ ! -d "$SRC" ]; then
  echo "error: KeyWipe.app not found. Mount the dmg or unzip to ~/Downloads," >&2
  echo "       or pass the path: scripts/install.sh path/to/KeyWipe.app" >&2
  exit 1
fi

# Require the personal certificate so the identity is stable across updates.
if ! security find-identity -p codesigning -v 2>/dev/null | grep -q "$IDENTITY"; then
  echo "error: code signing identity '$IDENTITY' not found." >&2
  echo "Create it once in Keychain Access -> Certificate Assistant ->" >&2
  echo "Create a Certificate... (Self-Signed Root, Code Signing)." >&2
  exit 1
fi

echo ">> installing from: $SRC"
osascript -e 'tell application "KeyWipe" to quit' 2>/dev/null || true
pkill -x KeyWipe 2>/dev/null || true
sleep 1

rm -rf "$DEST"
ditto "$SRC" "$DEST"

xattr -dr com.apple.quarantine "$DEST" 2>/dev/null || true
codesign --force --deep --sign "$IDENTITY" "$DEST"
codesign --verify --deep "$DEST"

echo ">> installed and signed as '$IDENTITY'"
echo ">> first launch after the cert change asks for permissions once, then"
echo ">> future updates installed with this script keep them"
open "$DEST"
