#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../common/env.sh
. "$SCRIPT_DIR/../common/env.sh"

require_source

: "${PATCH_SET:=cx${CROSSOVER_VERSION}}"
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
