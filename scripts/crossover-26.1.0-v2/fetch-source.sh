#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

: "${CROSSOVER_VERSION:=26.1.0}"
: "${BUILD_NAME:=crossover-${CROSSOVER_VERSION}-v2}"

# shellcheck source=../common/env.sh
. "$SCRIPT_DIR/../common/env.sh"

archive="$CACHE_DIR/crossover-sources-${CROSSOVER_VERSION}.tar.gz"
tmp="$CACHE_DIR/extract-crossover-${CROSSOVER_VERSION}.$$"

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
mkdir -p "$tmp"
tar -xzf "$archive" -C "$tmp"

extracted="$tmp/sources"
[ -d "$extracted/wine" ] || die "unexpected CrossOver source archive layout"

rm -rf "$SOURCE_DIR"
mv "$extracted" "$SOURCE_DIR"
rm -rf "$tmp"

echo "source ready: $SOURCE_DIR"
