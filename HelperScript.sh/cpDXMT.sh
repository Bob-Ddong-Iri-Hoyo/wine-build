#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 3 ]; then
    echo "usage: $0 DXMTPATH WINE_ROOT WINEPREFIX" >&2
    echo "example: $0 /path/to/dxmt-runtime /path/to/wine-root /path/to/wineprefix" >&2
    exit 1
fi

DXMTPATH="$1"
WINE_ROOT="$2"
WINEPREFIX="$3"

if [ ! -d "$DXMTPATH" ]; then
    echo "missing DXMTPATH: $DXMTPATH" >&2
    exit 1
fi

if [ ! -d "$WINE_ROOT" ]; then
    echo "missing WINE_ROOT: $WINE_ROOT" >&2
    exit 1
fi

if [ ! -d "$WINEPREFIX" ]; then
    echo "missing WINEPREFIX: $WINEPREFIX" >&2
    exit 1
fi

mkdir -p "$WINE_ROOT/lib/wine/x86_64-unix"
mkdir -p "$WINE_ROOT/lib/wine/x86_64-windows"
mkdir -p "$WINEPREFIX/drive_c/windows/system32"

cp -p "$DXMTPATH/x86_64-unix/winemetal.so" \
      "$WINE_ROOT/lib/wine/x86_64-unix/winemetal.so"

cp -p "$DXMTPATH/x86_64-windows/winemetal.dll" \
      "$WINE_ROOT/lib/wine/x86_64-windows/winemetal.dll"

cp -p "$DXMTPATH/x86_64-windows/winemetal.dll" \
      "$WINEPREFIX/drive_c/windows/system32/winemetal.dll"

cp -p "$DXMTPATH/x86_64-windows/d3d11.dll" \
      "$WINE_ROOT/lib/wine/x86_64-windows/d3d11.dll"

cp -p "$DXMTPATH/x86_64-windows/dxgi.dll" \
      "$WINE_ROOT/lib/wine/x86_64-windows/dxgi.dll"

echo "copied DXMT from $DXMTPATH"
echo "wine root: $WINE_ROOT"
echo "wineprefix: $WINEPREFIX"
