#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

: "${WINE_VERSION:=11.0}"
: "${BUILD_NAME:=winehq-11}"
: "${SOURCE_SHA256:=}"
: "${PATCH_SET:=winehq-11}"

# shellcheck source=../common/env.sh
. "$SCRIPT_DIR/../common/env.sh"

require_source

if [ "${APPLY_WINEBUILD_PATCHES:-1}" = "0" ]; then
    echo "skipping Wine patch set: APPLY_WINEBUILD_PATCHES=$APPLY_WINEBUILD_PATCHES"
    exit 0
fi

apply_patch_once() {
    local patch_file="$1"
    local marker="$2"
    local target_file="$3"

    [ -f "$patch_file" ] || die "missing patch: $patch_file"

    if [ -f "$target_file" ] && grep -Fq -- "$marker" "$target_file"; then
        echo "patch already present: $patch_file"
        return 0
    fi

    patch -p1 --dry-run < "$patch_file" >/dev/null || die "patch does not apply cleanly: $patch_file"
    patch -p1 < "$patch_file"

    grep -Fq -- "$marker" "$target_file" || die "patch marker not found after applying: $marker"
    echo "applied: $patch_file"
}

patch_markers_present() {
    while [ "$#" -gt 0 ]; do
        local target_file="$1"
        local marker="$2"
        shift 2

        [ -f "$target_file" ] && grep -Fq -- "$marker" "$target_file" || return 1
    done
}

apply_patch_once_all() {
    local patch_file="$1"
    shift

    [ -f "$patch_file" ] || die "missing patch: $patch_file"

    if patch_markers_present "$@"; then
        echo "patch already present: $patch_file"
        return 0
    fi

    patch -p1 --dry-run < "$patch_file" >/dev/null || die "patch does not apply cleanly: $patch_file"
    patch -p1 < "$patch_file"

    patch_markers_present "$@" || die "patch markers not found after applying: $patch_file"
    echo "applied: $patch_file"
}

PATCH_DIR="${PATCH_DIR:-$ROOT/patches/$PATCH_SET}"
COMMON_PATCH_DIR="$ROOT/patches/common"
HOYO_PATCH_DIR="$PATCH_DIR/hoyo"
STEAM_PATCH_DIR="$PATCH_DIR/steam"
MACOS_PATCH_DIR="$PATCH_DIR/macos"
cd "$(wine_source_dir)"

apply_patch_once_all \
    "$COMMON_PATCH_DIR/0001-server-bdih-process-telemetry.patch" \
    "server/process.c" "bdih.wine.process.v1" \
    "server/process.h" "bdih_emit_server_event" \
    "server/main.c" "bdih_emit_server_event( \"server_start\" )" \
    "server/request.c" "bdih_emit_server_event( \"server_stop\" )"

apply_patch_once \
    "$HOYO_PATCH_DIR/0001-ws2_32-hoyo-timeout-fix.patch" \
    "hoyo_fix_curl_timeout" \
    "dlls/ws2_32/socket.c"

apply_patch_once \
    "$HOYO_PATCH_DIR/0009-ws2_32-hoyo-disconnect-gate.patch" \
    "hoyo_disconnect_gate_connect" \
    "dlls/ws2_32/socket.c"

if [ "${APPLY_D3DMETAL_HOOKS:-1}" = "1" ]; then
    apply_patch_once \
        "$MACOS_PATCH_DIR/0005-winemac-dxmt-d3dmetal-hooks.patch" \
        "macdrv_functions" \
        "dlls/winemac.drv/d3dmetal.c"

    apply_patch_once \
        "$MACOS_PATCH_DIR/0006-winemac-update-d3dmetal-surfaces-on-resize.patch" \
        "update_d3dmetal_client_surfaces" \
        "dlls/winemac.drv/window.c"

else
    echo "skipping D3DMetal winemac hooks: APPLY_D3DMETAL_HOOKS=$APPLY_D3DMETAL_HOOKS"
fi

apply_patch_once \
    "$MACOS_PATCH_DIR/0012-winevulkan-enable-portability-enumeration.patch" \
    "enable_portability_enumeration" \
    "dlls/winevulkan/vulkan.c"

apply_patch_once \
    "$MACOS_PATCH_DIR/0013-makedep-build-cxx-unix-sources-with-host-cxx.patch" \
    "FLAG_C_CXX" \
    "tools/makedep.c"

apply_patch_once \
    "$MACOS_PATCH_DIR/0014-winbase-guard-wcsncpy-poison-for-libcxx.patch" \
    "#ifdef __WINE_WCHAR_H" \
    "include/winbase.h"

apply_patch_once \
    "$HOYO_PATCH_DIR/0007-kernelbase-route-hoyoplay-children-through-stub.patch" \
    "WINE_HOYO_CHILD_STUB" \
    "dlls/kernelbase/process.c"

apply_patch_once \
    "$HOYO_PATCH_DIR/0008-kernelbase-fix-hoyoplay-stub-target.patch" \
    "get_hoyo_child_target" \
    "dlls/kernelbase/process.c"

apply_patch_once \
    "$HOYO_PATCH_DIR/0010-kernelbase-append-genshin-launch-args.patch" \
    "WINE_HOYO_GENSHIN_ARGS" \
    "dlls/kernelbase/process.c"

apply_patch_once \
    "$STEAM_PATCH_DIR/0012-kernelbase-steamwebhelper-default-in-process-gpu.patch" \
    "static const WCHAR default_args[] = L\" --no-sandbox --in-process-gpu --disable-gpu\";" \
    "dlls/kernelbase/process.c"

apply_patch_once \
    "$STEAM_PATCH_DIR/0014-dbghelp-dwarf-div-zero-guard.patch" \
    "Invalid DW_OP_div by zero" \
    "dlls/dbghelp/dwarf.c"

apply_patch_once \
    "$STEAM_PATCH_DIR/0015-ntdll-query-directory-object-boolean-wrapper.patch" \
    "wrap_NtQueryDirectoryObject" \
    "dlls/ntdll/unix/loader.c"

if [ "${APPLY_IME_PROCESS_KEY:-1}" = "1" ]; then
    if grep -Fq "WINE_IME_PROCESS_KEY" "dlls/imm32/ime.c" 2>/dev/null &&
       grep -Fq "static BOOL is_ime_hkl" "dlls/imm32/ime.c" 2>/dev/null; then
        die "stale IME patch detected: refresh source before applying updated $MACOS_PATCH_DIR/0011-imm32-winemac-route-ime-process-key.patch"
    fi
    if grep -Fq "WINE_IME_PROCESS_KEY" "dlls/win32u/imm.c" 2>/dev/null &&
       grep -Fq "data->ime_process_scan = LOWORD(lparam);" "dlls/win32u/imm.c" 2>/dev/null; then
        die "stale IME patch detected: refresh source before applying updated $MACOS_PATCH_DIR/0011-imm32-winemac-route-ime-process-key.patch"
    fi
    apply_patch_once_all \
        "$MACOS_PATCH_DIR/0011-imm32-winemac-route-ime-process-key.patch" \
        "dlls/imm32/ime.c" "WINE_IME_PROCESS_KEY" \
        "dlls/winemac.drv/gdi.c" ".pImeProcessKey = macdrv_ImeProcessKey" \
        "dlls/winemac.drv/keyboard.c" "macdrv_ImeProcessKey" \
        "dlls/winemac.drv/cocoa_window.m" "macdrv_reset_ime_context"
else
    echo "skipping direct ImeProcessKey route: APPLY_IME_PROCESS_KEY=${APPLY_IME_PROCESS_KEY:-1}"
fi

dw_sentinel="$(wine_source_dir)/.wine-build-dwproton-applied"
if [ -f "$dw_sentinel" ] || { grep -Fq "WdfDriverMiniportUnload" "dlls/wdfldr.sys/wdfldr_main.c" 2>/dev/null && grep -Fq "walk_frame_chain_handler" "dlls/ntdll/signal_x86_64.c"; }; then
    echo "dwproton patch series already present"
    touch "$dw_sentinel"
else
    for patch_file in "$PATCH_DIR"/dwproton/*.patch; do
        [ -e "$patch_file" ] || continue
        patch -p1 --dry-run < "$patch_file" >/dev/null || die "patch does not apply cleanly: $patch_file"
        patch -p1 < "$patch_file"
        echo "applied: $patch_file"
    done
    touch "$dw_sentinel"
fi

apply_patch_once_all \
    "$HOYO_PATCH_DIR/0015-hoyoprotect-service-and-device-stubs.patch" \
    "dlls/kernelbase/file.c" "returning fake HoYoProtect device handle" \
    "dlls/ntdll/unix/system.c" "pretending to load unsupported HoYoProtect driver" \
    "dlls/ntoskrnl.exe/ntoskrnl.c" "pretending to load unsupported HoYoProtect driver" \
    "programs/services/services.c" "pretending HoYoProtect service is running"

if [ "${APPLY_MSYNC:-1}" = "1" ]; then
    msync_sentinel="$(wine_source_dir)/.wine-build-msync-applied"
    if [ -f "$msync_sentinel" ] || { [ -f "dlls/ntdll/unix/msync.c" ] && [ -f "server/msync.c" ]; }; then
        echo "msync patch series already present"
        touch "$msync_sentinel"
    else
        for patch_file in "$PATCH_DIR"/msync/*.patch; do
            [ -e "$patch_file" ] || continue
            patch -p1 --dry-run < "$patch_file" >/dev/null || die "patch does not apply cleanly: $patch_file"
            patch -p1 < "$patch_file"
            echo "applied: $patch_file"
        done
        ./tools/make_requests
        touch "$msync_sentinel"
    fi
else
    echo "skipping msync patch series: APPLY_MSYNC=$APPLY_MSYNC"
fi

if [ "configure.ac" -nt "configure" ]; then
    autoconf
    echo "regenerated: configure"
fi
