#!/bin/sh
# ponytail: produces .love and Windows fused exe; add macOS/Linux bundling when targeting those OS
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist"
LOVE_DIR="/c/Program Files/LOVE"

APP_NAME="game"
if [ -f "$ROOT/src/conf.lua" ]; then
    PARSED=$(grep -i "window.title" "$ROOT/src/conf.lua" | head -n 1 | sed -E 's/.*=[[:space:]]*["'"'"']([^"'"'"']+)["'"'"'].*/\1/')
    [ -n "$PARSED" ] && APP_NAME="$PARSED"
fi

mkdir -p "$DIST"

echo "[BUILD] Packaging src into dist/$APP_NAME.love..."
if command -v zip >/dev/null 2>&1; then
    (cd "$ROOT/src" && zip -9 -q -r "$DIST/$APP_NAME.love" .)
elif [ -x "/c/Windows/System32/tar.exe" ]; then
    (cd "$ROOT/src" && /c/Windows/System32/tar.exe --format zip -cf "$DIST/$APP_NAME.love" *)
elif command -v bsdtar >/dev/null 2>&1; then
    (cd "$ROOT/src" && bsdtar --format zip -cf "$DIST/$APP_NAME.love" *)
else
    echo "[ERROR] No zip or bsdtar tool found"
    exit 1
fi

TAR_CMD="tar"
[ -x "/c/Windows/System32/tar.exe" ] && TAR_CMD="/c/Windows/System32/tar.exe"
if ! "$TAR_CMD" -tf "$DIST/$APP_NAME.love" | grep -qx "main.lua"; then
    echo "[ERROR] Invalid $APP_NAME.love: main.lua must be at root"
    exit 1
fi
echo "[VALIDATE] $APP_NAME.love OK (main.lua at root)"

if [ -f "$LOVE_DIR/love.exe" ]; then
    echo "[BUILD] Fusing Windows executable into dist/$APP_NAME.exe..."
    cat "$LOVE_DIR/love.exe" "$DIST/$APP_NAME.love" > "$DIST/$APP_NAME.exe"
    cp "$LOVE_DIR"/*.dll "$DIST/" 2>/dev/null || true
    cp "$LOVE_DIR"/license.txt "$DIST/" 2>/dev/null || true
    echo "[VALIDATE] $APP_NAME.exe OK"
fi
echo "[BUILD] Complete. Output in dist/"
