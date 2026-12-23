#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

: "${CROSSOVER_VERSION:=26.1.0}"
: "${BUILD_NAME:=crossover-${CROSSOVER_VERSION}-v2}"
: "${PATCH_SET:=cx${CROSSOVER_VERSION}-v2}"

# shellcheck source=../common/env.sh
. "$SCRIPT_DIR/../common/env.sh"

require_source

: "${PATCH_DIR:=$ROOT/patches/$PATCH_SET}"

apply_patch_once() {
    local patch_file="$1"
    local marker="$2"
    local target_file="$3"

    [ -f "$patch_file" ] || die "missing patch: $patch_file"
    [ -f "$target_file" ] || die "missing target: $target_file"

    if grep -Fq -- "$marker" "$target_file"; then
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

cd "$(wine_source_dir)"

apply_patch_once_all \
    "$ROOT/patches/common/0001-server-bdih-process-telemetry.patch" \
    "server/process.c" "bdih.wine.process.v1" \
    "server/process.h" "bdih_emit_server_event" \
    "server/main.c" "bdih_emit_server_event( \"server_start\" )" \
    "server/request.c" "bdih_emit_server_event( \"server_stop\" )"

apply_patch_once \
    "$PATCH_DIR/crossover-ntdll-query-directory-object-boolean-wrapper.patch" \
    "wrap_NtQueryDirectoryObject" \
    "dlls/ntdll/unix/loader.c"

apply_patch_once \
    "$PATCH_DIR/crossover-kernelbase-process-steam-cef-args.patch" \
    "--no-sandbox --in-process-gpu --disable-gpu" \
    "dlls/kernelbase/process.c"

apply_patch_once \
    "$PATCH_DIR/crossover-dbghelp-dwarf-div-zero-guard.patch" \
    "Invalid DW_OP_div by zero" \
    "dlls/dbghelp/dwarf.c"

apply_patch_once_all \
    "$PATCH_DIR/crossover-notch-safe-area.patch" \
    "dlls/winemac.drv/cocoa_display.m" "WINEMAC_EXCLUDE_NOTCH" \
    "dlls/winemac.drv/macdrv_cocoa.h" "macdrv_screen_point_from_quartz" \
    "dlls/winemac.drv/cocoa_main.m" "macdrv_refresh_notch();" \
    "dlls/winemac.drv/cocoa_app.m" "macdrv_screen_point_to_quartz" \
    "dlls/winemac.drv/cocoa_app.h" "flipWineRect" \
    "dlls/winemac.drv/cocoa_window.m" "flipWineRect" \
    "dlls/winemac.drv/cocoa_event.m" "macdrv_screen_point_from_quartz" \
    "dlls/winemac.drv/cocoa_status_item.m" "macdrv_screen_point_from_quartz" \
    "dlls/winemac.drv/display.c" "macdrv_notch_top()" \
    "dlls/winemac.drv/gdi.c" "macdrv_notch_top()"

apply_patch_once \
    "$PATCH_DIR/crossover-mfplat-shared-textures.patch" \
    "allocator->frame_desc.miscflags & (D3D11_RESOURCE_MISC_SHARED | D3D11_RESOURCE_MISC_SHARED_KEYEDMUTEX)" \
    "dlls/mfplat/sample.c"

apply_patch_once \
    "$PATCH_DIR/crossover-mfplat-reuse-linear-buffers.patch" \
    "linear_pool_free(buffer->_2d.linear_buffer, buffer->_2d.plane_size);" \
    "dlls/mfplat/buffer.c"

apply_patch_once \
    "$PATCH_DIR/crossover-winegstreamer-nv12-stride.patch" \
    "sample->size == native_info.size && sample->size > video_info.size" \
    "dlls/winegstreamer/wg_transform.c"

apply_patch_once \
    "$PATCH_DIR/crossover-winegstreamer-fixed-video-caps.patch" \
    "gst_caps_is_fixed(caps) && gst_video_info_from_caps(&info, caps)" \
    "dlls/winegstreamer/wg_format.c"

apply_patch_once \
    "$PATCH_DIR/crossover-win32u-moltenvk-enumeration.patch" \
    "info->flags |= VK_INSTANCE_CREATE_ENUMERATE_PORTABILITY_BIT_KHR;" \
    "dlls/win32u/vulkan.c"
