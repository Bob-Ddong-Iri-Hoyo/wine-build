#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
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

build_steam() {
    local arch_name="$1"
    local triplet="$2"
    local cc="$3"
    local libdir="$4"
    local subsystem="$5"
    local out="$6"

    arch -x86_64 "$BUILD_DIR/tools/winegcc/winegcc" \
        --wine-objdir "$BUILD_DIR" \
        --cc-cmd="$cc" \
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
        "$BUILD_DIR/dlls/user32/$libdir/libuser32.a" \
        "$BUILD_DIR/dlls/advapi32/$libdir/libadvapi32.a" \
        "$BUILD_DIR/dlls/shlwapi/$libdir/libshlwapi.a" \
        "$BUILD_DIR/dlls/shell32/$libdir/libshell32.a" \
        "$BUILD_DIR/dlls/msi/$libdir/libmsi.a" \
        "$BUILD_DIR/dlls/ole32/$libdir/libole32.a" \
        "$BUILD_DIR/dlls/kernel32/$libdir/libkernel32.a" \
        "$BUILD_DIR/dlls/ntdll/$libdir/libntdll.a" \
        "$BUILD_DIR/dlls/ucrtbase/$libdir/libucrtbase.a" \
        "$BUILD_DIR/libs/winecrt0/$libdir/libwinecrt0.a" \
        "$BUILD_DIR/libs/compiler-rt/$libdir/libcompiler-rt.a"

    strip_pe_debug "$out"
    echo "built proton steam stub ($arch_name): $out"
}

build_steam x86_64 x86_64-w64-mingw32 "$CROSSCC64" x86_64-windows 5.2 "$PROTON_STEAM_BUILD_DIR/steam64.exe"
build_steam i386 i686-w64-mingw32 "$CROSSCC" i386-windows 4.0 "$PROTON_STEAM_BUILD_DIR/steam32.exe"
