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

# Wait for it to actually go away. Replacing the bundle while the old process
# is still dying leaves LaunchServices confused about what is running.
for _ in 1 2 3 4 5 6 7 8 9 10; do
	pgrep -x Tuck >/dev/null 2>&1 || break
	sleep 0.5
done

echo "==> Installing to $DEST"
rm -rf "$DEST"
cp -R "$APP" "$DEST"

echo "==> Launching"
open "$DEST"
echo "Done. Look for the chevron next to your clock."
