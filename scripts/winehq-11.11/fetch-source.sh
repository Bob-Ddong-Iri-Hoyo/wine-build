#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

: "${WINE_VERSION:=11.11}"
: "${BUILD_NAME:=winehq-${WINE_VERSION}}"
: "${SOURCE_URL:=https://github.com/wine-mirror/wine/archive/refs/tags/wine-${WINE_VERSION}.tar.gz}"
: "${SOURCE_SHA256:=}"
WINEHQ_SOURCE_SHA256="${WINE_SOURCE_SHA256:-$SOURCE_SHA256}"

# shellcheck source=../common/env.sh
. "$SCRIPT_DIR/../common/env.sh"

SOURCE_SHA256="$WINEHQ_SOURCE_SHA256"

archive="$CACHE_DIR/wine-${WINE_VERSION}.tar.gz"
tmp="$CACHE_DIR/extract-winehq-${WINE_VERSION}.$$"

mkdir -p "$CACHE_DIR" "$(dirname "$SOURCE_DIR")"

if [ ! -f "$archive" ]; then
    echo "downloading: $SOURCE_URL"
    curl -fL "$SOURCE_URL" -o "$archive"
fi

if [ -n "$SOURCE_SHA256" ]; then
    actual="$(shasum -a 256 "$archive" | awk '{print $1}')"
    [ "$actual" = "$SOURCE_SHA256" ] || die "sha256 mismatch for $archive: $actual"
fi

if [ -d "$SOURCE_DIR" ] && [ "${FORCE_REFETCH:-0}" != 1 ]; then
    echo "source already exists: $SOURCE_DIR"
    exit 0
fi

rm -rf "$tmp"
mkdir -p "$tmp" "$SOURCE_DIR"
tar -xzf "$archive" -C "$tmp"

extracted="$(find "$tmp" -mindepth 1 -maxdepth 1 -type d | head -1)"
[ -n "$extracted" ] || die "unexpected WineHQ source archive layout"
[ -x "$extracted/configure" ] || die "missing configure in extracted WineHQ source"

rm -rf "$SOURCE_DIR"
mkdir -p "$SOURCE_DIR"
mv "$extracted" "$SOURCE_DIR/wine"
rm -rf "$tmp"

echo "source ready: $SOURCE_DIR"
