#!/usr/bin/env bash

set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"

: "${CROSSOVER_VERSION:=26.1.0}"
: "${BUILD_NAME:=crossover-${CROSSOVER_VERSION}}"
if [ "$BUILD_NAME" = crossover-26.1.0-v2 ]; then
    : "${PATCH_SET:=cx26.1.0-v2}"
    : "${BUILD_JOBS:=2}"
    if ! [[ "$BUILD_JOBS" =~ ^[1-9][0-9]*$ ]]; then
        echo "BUILD_JOBS must be a positive integer" >&2
        exit 2
    fi
fi
: "${SOURCE_URL:=https://media.codeweavers.com/pub/crossover/source/crossover-sources-${CROSSOVER_VERSION}.tar.gz}"
: "${SOURCE_SHA256:=e4ec87d5821a009dd1f1d2e36ffe2e24b8fcbae9516375ea42f95a16928ab8fa}"

: "${OUTPUT_ROOT:=$ROOT/artifacts}"
: "${FLAVOR_NAME:=wine-${BUILD_NAME}}"
: "${FLAVOR_DIR:=$OUTPUT_ROOT/${FLAVOR_NAME}}"
: "${SOURCE_DIR:=$ROOT/sources/${BUILD_NAME}}"
: "${BUILD_DIR:=$FLAVOR_DIR/${FLAVOR_NAME}-build}"
: "${PREFIX_DIR:=$FLAVOR_DIR/${FLAVOR_NAME}-install}"
: "${EXEC_PREFIX_DIR:=$PREFIX_DIR}"
: "${PACKAGE_DIR:=$FLAVOR_DIR/${FLAVOR_NAME}}"
: "${PACKAGE_TARBALL:=$FLAVOR_DIR/${FLAVOR_NAME}.tar.gz}"
: "${PACKAGE_SIDECAR_JSON:=$FLAVOR_DIR/${FLAVOR_NAME}.json}"
: "${CACHE_DIR:=$ROOT/.cache}"
: "${DWPROTON_TAG:=dwproton-11.0-4}"
: "${DWPROTON_WORK_DIR:=$CACHE_DIR/$DWPROTON_TAG-macos}"
: "${PROTON_EXTRAS_DIR:=$OUTPUT_ROOT/protonextras}"
: "${PROTON_STEAM_SOURCE_DIR:=$DWPROTON_WORK_DIR/steam_helper}"
: "${PROTON_STEAM_BUILD_DIR:=$BUILD_DIR/protonextras}"
: "${PROTON_LSTEAMCLIENT_SOURCE_DIR:=$DWPROTON_WORK_DIR/lsteamclient}"

: "${SDKROOT:=/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk}"
: "${BREW_PREFIX:=/usr/local}"
: "${LLVM_MINGW_ROOT:=$ROOT/toolchains/llvm-mingw}"

die() {
    echo "error: $*" >&2
    exit 1
}

host_ncpu() {
    if [ "$BUILD_NAME" = crossover-26.1.0-v2 ]; then
        printf '%s\n' "$BUILD_JOBS"
        return
    fi
    sysctl -n hw.ncpu 2>/dev/null || printf '4\n'
}

wine_source_dir() {
    printf '%s/wine\n' "$SOURCE_DIR"
}

pe_source_map_flags() {
    local wine_src

    wine_src="$(wine_source_dir)"
    printf '%s' "-ffile-prefix-map=$wine_src/dlls/lsteamclient=../src-lsteamclient -fmacro-prefix-map=$wine_src/dlls/lsteamclient=../src-lsteamclient -ffile-prefix-map=$wine_src=../wine -fmacro-prefix-map=$wine_src=../wine -ffile-prefix-map=$ROOT=. -fmacro-prefix-map=$ROOT=."
}

require_source() {
    [ -x "$(wine_source_dir)/configure" ] || die "missing Wine source. Run the matching fetch source script first."
}

setup_build_env() {
    export SDKROOT
    export PATH="$LLVM_MINGW_ROOT/bin:$BREW_PREFIX/opt/bison/bin:$BREW_PREFIX/bin:$BREW_PREFIX/sbin:/opt/homebrew/opt/bison/bin:/opt/homebrew/bin:/opt/homebrew/sbin:$PATH"
    export CC="${CC:-/usr/bin/clang}"
    export CXX="${CXX:-/usr/bin/clang++}"
    export BISON="${BISON:-$BREW_PREFIX/opt/bison/bin/bison}"

    export CROSSCC="${CROSSCC:-$LLVM_MINGW_ROOT/bin/i686-w64-mingw32-clang}"
    export CROSSCC64="${CROSSCC64:-$LLVM_MINGW_ROOT/bin/x86_64-w64-mingw32-clang}"
    export i386_CC="${i386_CC:-$CROSSCC}"
    export x86_64_CC="${x86_64_CC:-$CROSSCC64}"

    export CFLAGS="${CFLAGS:--O2}"
    export CXXFLAGS="${CXXFLAGS:--O2}"
    export PE_SOURCE_MAP_FLAGS="${PE_SOURCE_MAP_FLAGS:-$(pe_source_map_flags)}"
    export i386_CFLAGS="${i386_CFLAGS:--g -O2 $PE_SOURCE_MAP_FLAGS}"
    export x86_64_CFLAGS="${x86_64_CFLAGS:--g -O2 $PE_SOURCE_MAP_FLAGS}"
    export LIBRARY_PATH="${LIBRARY_PATH:-$BREW_PREFIX/lib}"
    export LDFLAGS="${LDFLAGS:--L$BREW_PREFIX/lib}"
    export CPPFLAGS="${CPPFLAGS:--I$BREW_PREFIX/include -I$(wine_source_dir)/libs/tomcrypt/src/headers}"
    export PKG_CONFIG_PATH="$BREW_PREFIX/lib/pkgconfig:$BREW_PREFIX/share/pkgconfig:${PKG_CONFIG_PATH:-}"
}

strip_pe_debug() {
    local file="$1"
    local stripper

    [ "${STRIP_PE_DEBUG:-1}" = "1" ] || return 0
    [ -f "$file" ] || die "missing PE file to strip: $file"

    stripper="${PE_STRIP:-}"
    if [ -z "$stripper" ]; then
        stripper="$(command -v llvm-strip || true)"
    fi
    [ -n "$stripper" ] || die "missing llvm-strip in PATH"

    "$stripper" --strip-debug "$file"
}
