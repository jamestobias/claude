#!/usr/bin/env bash
# Copies the built app into /Applications and launches it.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="$ROOT/build/Tuck.app"
DEST="/Applications/Tuck.app"

[[ -d "$APP" ]] || { echo "Build it first: make app" >&2; exit 1; }

echo "==> Quitting any running copy"
osascript -e 'tell application "Tuck" to quit' >/dev/null 2>&1 || true
pkill -x Tuck >/dev/null 2>&1 || true
sleep 1

echo "==> Installing to $DEST"
rm -rf "$DEST"
cp -R "$APP" "$DEST"

echo "==> Launching"
open "$DEST"
echo "Done. Look for the chevron next to your clock."
