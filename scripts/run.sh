#!/bin/sh
# ponytail: Windows default install ceiling; add multi-OS detection when targeting macOS/Linux
LOVE="C:/Program Files/LOVE/lovec.exe"
[ -f "$LOVE" ] || LOVE="love"
echo "[RUN] Launching Love2D..."
cd "$(dirname "$0")/../src" && exec "$LOVE" . "$@"
