#!/usr/bin/env bash
# Jarvis Shell'ni yig'ish: ./build.sh            -> build/Jarvis Shell.app
#                         ./build.sh --install  -> /Applications ga o'rnatib, ishga tushiradi
set -euo pipefail
cd "$(dirname "$0")"

ARCH="${ARCH:-$(uname -m)}"
APP="build/Jarvis Shell.app"

echo "==> Kompilyatsiya ($ARCH, release)…"
swift build -c release --arch "$ARCH"
BIN_DIR="$(swift build -c release --arch "$ARCH" --show-bin-path)"

echo "==> Ilova paketi yig'ilmoqda…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/JarvisShell" "$APP/Contents/MacOS/JarvisShell"
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP"
echo "==> Tayyor: $APP"

if [[ "${1:-}" == "--install" ]]; then
    pkill -x JarvisShell 2>/dev/null || true
    rm -rf "/Applications/Jarvis Shell.app"
    cp -R "$APP" /Applications/
    open "/Applications/Jarvis Shell.app"
    echo "==> /Applications ga o'rnatildi va ishga tushirildi."
fi
