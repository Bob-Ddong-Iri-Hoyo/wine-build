#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

: "${WINE_VERSION:=11.0}"
: "${BUILD_NAME:=winehq-11}"

# shellcheck source=../common/env.sh
. "$SCRIPT_DIR/../common/env.sh"

: "${DWPROTON_REPO:=https://dawn.wine/dawn-winery/dwproton.git}"
: "${DWPROTON_TAG:=dwproton-11.0-4}"
: "${DWPROTON_COMMIT:=3701fbbb958ce5b309958538be41ef03b12895c9}"
: "${DWPROTON_CACHE_DIR:=$CACHE_DIR/$DWPROTON_TAG}"
: "${DWPROTON_WORK_DIR:=$CACHE_DIR/$DWPROTON_TAG-macos}"

apply_macos_compat() {
    local work_dir="$1"
    local makefile="$work_dir/lsteamclient/Makefile.in"
    local input_manual="$work_dir/lsteamclient/unix_steam_input_manual.cpp"
    local unixlib="$work_dir/lsteamclient/unixlib.cpp"

    [ -f "$makefile" ] || die "missing lsteamclient Makefile.in in $work_dir"
    [ -f "$input_manual" ] || die "missing unix_steam_input_manual.cpp in $work_dir"
    [ -f "$unixlib" ] || die "missing unixlib.cpp in $work_dir"

    if ! grep -q '^UNIX_LIBS = -lc++ -lc++abi$' "$makefile"; then
        perl -0pi -e 's/(IMPORTS[^\n]*\n)/$1UNIX_LIBS = -lc++ -lc++abi\n/' "$makefile"
        grep -q '^UNIX_LIBS = -lc++ -lc++abi$' "$makefile" || die "failed to patch $makefile"
    fi

    if grep -q '#error You must implement VK<->Native keysym conversion for this platform\.' "$input_manual"; then
        perl -0pi -e 's/#error You must implement VK<->Native keysym conversion for this platform\./uint32_t manual_convert_nNativeKeyCode( uint32_t win_vk )\n{\n    return win_vk;\n}/' "$input_manual"
    fi

    if ! grep -q '#include <wine/unixlib.h>' "$unixlib"; then
        perl -0pi -e 's/(#include <winnls.h>\n)/$1#include <wine\/unixlib.h>\n/' "$unixlib"
        grep -q '#include <wine/unixlib.h>' "$unixlib" || die "failed to patch $unixlib"
    fi

    perl -0pi -e 's/std::max\( 1u, mark \)/(mark > 1u ? mark : 1u)/g' "$unixlib"
}

mkdir -p "$CACHE_DIR"

if [ ! -d "$DWPROTON_CACHE_DIR/.git" ]; then
    rm -rf "$DWPROTON_CACHE_DIR"
    git clone --filter=blob:none --sparse "$DWPROTON_REPO" "$DWPROTON_CACHE_DIR"
fi

git -C "$DWPROTON_CACHE_DIR" remote set-url origin "$DWPROTON_REPO"
git -C "$DWPROTON_CACHE_DIR" fetch --force --depth 1 origin "refs/tags/$DWPROTON_TAG:refs/tags/$DWPROTON_TAG"
git -C "$DWPROTON_CACHE_DIR" checkout -q "$DWPROTON_TAG"
git -C "$DWPROTON_CACHE_DIR" sparse-checkout set lsteamclient steam_helper

actual_commit="$(git -C "$DWPROTON_CACHE_DIR" rev-parse HEAD)"
if [ -n "$DWPROTON_COMMIT" ] && [ "$actual_commit" != "$DWPROTON_COMMIT" ]; then
    die "dwproton commit mismatch for $DWPROTON_TAG: expected $DWPROTON_COMMIT, got $actual_commit"
fi

tmp="$DWPROTON_WORK_DIR.tmp"
rm -rf "$tmp"
mkdir -p "$tmp"
rsync -a --delete "$DWPROTON_CACHE_DIR/lsteamclient" "$DWPROTON_CACHE_DIR/steam_helper" "$tmp/"
apply_macos_compat "$tmp"

rm -rf "$DWPROTON_WORK_DIR"
mv "$tmp" "$DWPROTON_WORK_DIR"

echo "dwproton source ready: $DWPROTON_WORK_DIR"
echo "dwproton tag: $DWPROTON_TAG"
echo "dwproton commit: $actual_commit"
