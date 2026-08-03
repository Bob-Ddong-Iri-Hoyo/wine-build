#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

: "${WINE_VERSION:=11.0}"
: "${BUILD_NAME:=winehq-11}"

# shellcheck source=../common/env.sh
. "$SCRIPT_DIR/../common/env.sh"

setup_build_env

need_file() {
    [ -e "$1" ] || die "missing $1"
}

need_file "$BUILD_DIR/Makefile"
need_file "$BUILD_DIR/tools/winegcc/winegcc"
need_file "$PROTON_STEAM_SOURCE_DIR/steam.c"

mkdir -p "$PROTON_STEAM_BUILD_DIR"

ensure_build_targets() {
    local target
    local missing=()

    for target in "$@"; do
        [ -e "$BUILD_DIR/$target" ] || missing+=("$target")
    done

    if [ "${#missing[@]}" -gt 0 ]; then
        arch -x86_64 make -C "$BUILD_DIR" -j"$(host_ncpu)" "${missing[@]}"
    fi

    for target in "$@"; do
        need_file "$BUILD_DIR/$target"
    done
}

build_steam() {
    local arch_name="$1"
    local triplet="$2"
    local libdir="$3"
    local subsystem="$4"
    local out="$5"
    local input
    local inputs=(
        "dlls/user32/$libdir/libuser32.a"
        "dlls/advapi32/$libdir/libadvapi32.a"
        "dlls/shlwapi/$libdir/libshlwapi.a"
        "dlls/shell32/$libdir/libshell32.a"
        "dlls/msi/$libdir/libmsi.a"
        "dlls/ole32/$libdir/libole32.a"
        "dlls/kernel32/$libdir/libkernel32.a"
        "dlls/ntdll/$libdir/libntdll.a"
        "dlls/ucrtbase/$libdir/libucrtbase.a"
        "dlls/winecrt0/$libdir/libwinecrt0.a"
        "libs/compiler-rt/$libdir/libcompiler-rt.a"
    )
    local link_inputs=()

    ensure_build_targets "${inputs[@]}"
    for input in "${inputs[@]}"; do
        link_inputs+=("$BUILD_DIR/$input")
    done

    arch -x86_64 "$BUILD_DIR/tools/winegcc/winegcc" \
        --wine-objdir "$BUILD_DIR" \
        -b "$triplet" \
        -Wl,--subsystem,windows:"$subsystem" \
        -I"$BUILD_DIR/include" \
        -I"$(wine_source_dir)/include" \
        -I"$(wine_source_dir)/include/msvcrt" \
        -D_UCRT \
        -D__WINESRC__ \
        $PE_SOURCE_MAP_FLAGS \
        -o "$out" \
        "$PROTON_STEAM_SOURCE_DIR/steam.c" \
        "${link_inputs[@]}"

    strip_pe_debug "$out"
    echo "built proton steam stub ($arch_name): $out"
}

build_steam x86_64 x86_64-w64-mingw32 x86_64-windows 5.2 "$PROTON_STEAM_BUILD_DIR/steam64.exe"
build_steam i386 i686-w64-mingw32 i386-windows 4.0 "$PROTON_STEAM_BUILD_DIR/steam32.exe"
