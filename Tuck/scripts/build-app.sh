#!/usr/bin/env bash
# Builds Tuck.app into ./build.
#
# A universal (arm64 + x86_64) binary needs the full Xcode toolchain, because
# SwiftPM shells out to xcbuild for multi-arch builds. With only the Command
# Line Tools installed we quietly build for this Mac's own architecture, which
# is all you need to run it here.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

APP_NAME="Tuck"
APP="$ROOT/build/$APP_NAME.app"

# Kept as one non-empty array: macOS still ships bash 3.2, which trips over
# expanding an empty array while `set -u` is on.
BUILD=(swift build -c release)
UNIVERSAL=1

if [[ "${TUCK_NATIVE_ONLY:-0}" == "1" ]]; then
	UNIVERSAL=0
elif [[ "$(xcode-select -p 2>/dev/null || true)" == *CommandLineTools* ]]; then
	echo "==> Command Line Tools only: building for $(uname -m) instead of universal"
	UNIVERSAL=0
fi

if [[ "$UNIVERSAL" == "1" ]]; then
	BUILD+=(--arch arm64 --arch x86_64)
fi

echo "==> Compiling"
if ! "${BUILD[@]}"; then
	if [[ "$UNIVERSAL" == "1" ]]; then
		echo "==> Universal build failed, retrying for $(uname -m) only"
		BUILD=(swift build -c release)
		"${BUILD[@]}"
	else
		exit 1
	fi
fi

BIN_DIR="$("${BUILD[@]}" --show-bin-path)"
BIN="$BIN_DIR/$APP_NAME"
[[ -x "$BIN" ]] || { echo "Build produced no binary at $BIN" >&2; exit 1; }

echo "==> Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$APP_NAME"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"

echo "==> Signing (ad hoc)"
codesign --force --sign - "$APP"

echo "Done: $APP"
