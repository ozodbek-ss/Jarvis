#!/usr/bin/env bash
# Shisha'ni yig'ish: ./build.sh            -> build/Shisha.app
#                    ./build.sh --install  -> ~/Applications ga o'rnatib, ishga tushiradi
set -euo pipefail
cd "$(dirname "$0")"

ARCH="${ARCH:-$(uname -m)}"
APP="build/Shisha.app"

echo "==> Kompilyatsiya ($ARCH, release)…"
swift build -c release --arch "$ARCH"
BIN_DIR="$(swift build -c release --arch "$ARCH" --show-bin-path)"

echo "==> Ilova paketi yig'ilmoqda…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Shisha" "$APP/Contents/MacOS/Shisha"
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP"
echo "==> Tayyor: $APP"

if [[ "${1:-}" == "--install" ]]; then
    DEST="$HOME/Applications"
    mkdir -p "$DEST"
    pkill -x Shisha 2>/dev/null || true
    rm -rf "$DEST/Shisha.app"
    cp -R "$APP" "$DEST/"
    open "$DEST/Shisha.app"
    echo "==> $DEST ga o'rnatildi va ishga tushirildi."
fi
