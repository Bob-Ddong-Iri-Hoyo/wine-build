#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=env.sh
. "$SCRIPT_DIR/env.sh"

REMOVE_SOURCE=1
DRY_RUN=0

usage() {
    cat <<EOF
Usage: $(basename "$0") [--keep-source] [--dry-run]

Remove generated files for BUILD_NAME=$BUILD_NAME.

By default this removes:
  source dir       $SOURCE_DIR
  build dir        $BUILD_DIR
  install dir       $PREFIX_DIR
  package dir      $PACKAGE_DIR
  package tarball  $PACKAGE_TARBALL
  launcher json     ${PACKAGE_SIDECAR_JSON:-}

Shared caches, downloaded source archives, toolchains, DXMT runtime, and
protonextras cache artifacts are kept.

Options:
  --keep-source    keep $SOURCE_DIR
  --dry-run        print targets without deleting
  -h, --help       show this help
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --keep-source)
            REMOVE_SOURCE=0
            ;;
        --dry-run)
            DRY_RUN=1
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            die "unknown clean option: $1"
            ;;
    esac
    shift
done

normalize_path() {
    local path="$1"
    local dir base

    case "$path" in
        /*) ;;
        *) path="$PWD/$path" ;;
    esac

    dir="$(dirname "$path")"
    base="$(basename "$path")"
    if [ -d "$dir" ]; then
        (cd "$dir" && printf '%s/%s\n' "$(pwd -P)" "$base")
    else
        printf '%s\n' "$path"
    fi
}

assert_removable_path() {
    local path="$1"
    local abs_root abs_path

    abs_root="$(normalize_path "$ROOT")"
    abs_path="$(normalize_path "$path")"

    case "$abs_path" in
        "$abs_root"/*) ;;
        *) die "refusing to remove path outside repository root: $path" ;;
    esac

    case "$abs_path" in
        "$abs_root"|"$abs_root/"|"$abs_root/sources"|"$abs_root/build"|"$abs_root/artifacts"|"$abs_root/.cache"|"$abs_root/toolchains")
            die "refusing to remove broad repository path: $path"
            ;;
    esac
}

remove_target() {
    local label="$1"
    local path="$2"

    [ -n "$path" ] || return 0
    assert_removable_path "$path"

    if [ -e "$path" ] || [ -L "$path" ]; then
        if [ "$DRY_RUN" = "1" ]; then
            echo "would remove $label: $path"
        else
            echo "removing $label: $path"
            rm -rf "$path"
        fi
    else
        echo "skip missing $label: $path"
    fi
}

if [ "$REMOVE_SOURCE" = "1" ]; then
    remove_target "source dir" "$SOURCE_DIR"
else
    echo "keeping source dir: $SOURCE_DIR"
fi

remove_target "build dir" "$BUILD_DIR"
remove_target "install dir" "$PREFIX_DIR"
remove_target "package dir" "$PACKAGE_DIR"
remove_target "package temp dir" "$PACKAGE_DIR.tmp"
if [ -n "$PACKAGE_TARBALL" ]; then
    remove_target "package tarball" "$PACKAGE_TARBALL"
    remove_target "package sha256" "$PACKAGE_TARBALL.sha256"
fi
if [ -n "${PACKAGE_SIDECAR_JSON:-}" ]; then
    remove_target "launcher json" "$PACKAGE_SIDECAR_JSON"
fi

if [ "$DRY_RUN" != "1" ] && [ -n "${FLAVOR_DIR:-}" ] && [ -d "$FLAVOR_DIR" ]; then
    rmdir "$FLAVOR_DIR" 2>/dev/null || true
fi

if [ "$DRY_RUN" = "1" ]; then
    echo "dry-run complete: $BUILD_NAME"
else
    echo "clean complete: $BUILD_NAME"
fi
