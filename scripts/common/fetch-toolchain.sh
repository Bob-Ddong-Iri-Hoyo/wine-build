#!/usr/bin/env bash
set -euo pipefail

LLVM_MINGW_VERSION="${LLVM_MINGW_VERSION:-20260407}"
LLVM_MINGW_RUNTIME="${LLVM_MINGW_RUNTIME:-ucrt}"
LLVM_MINGW_HOST="${LLVM_MINGW_HOST:-macos-universal}"

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd -- "$SCRIPT_DIR/../.." && pwd)"
TOOLCHAIN_DIR="${TOOLCHAIN_DIR:-"$ROOT/toolchains"}"

ARCHIVE_NAME="llvm-mingw-${LLVM_MINGW_VERSION}-${LLVM_MINGW_RUNTIME}-${LLVM_MINGW_HOST}.tar.xz"
EXTRACTED_DIR="llvm-mingw-${LLVM_MINGW_VERSION}-${LLVM_MINGW_RUNTIME}-${LLVM_MINGW_HOST}"
DOWNLOAD_URL="https://github.com/mstorsjo/llvm-mingw/releases/download/${LLVM_MINGW_VERSION}/${ARCHIVE_NAME}"

ARCHIVE_PATH="$TOOLCHAIN_DIR/$ARCHIVE_NAME"
EXTRACTED_PATH="$TOOLCHAIN_DIR/$EXTRACTED_DIR"
CURRENT_LINK="$TOOLCHAIN_DIR/llvm-mingw"

download() {
    mkdir -p "$TOOLCHAIN_DIR"

    if [[ -f "$ARCHIVE_PATH" ]]; then
        echo "Using existing archive: $ARCHIVE_PATH"
        return
    fi

    echo "Downloading $DOWNLOAD_URL"
    if command -v curl >/dev/null 2>&1; then
        curl -fL --retry 3 --connect-timeout 20 -o "$ARCHIVE_PATH.tmp" "$DOWNLOAD_URL"
    elif command -v wget >/dev/null 2>&1; then
        wget -O "$ARCHIVE_PATH.tmp" "$DOWNLOAD_URL"
    else
        echo "error: curl or wget is required" >&2
        exit 1
    fi

    mv "$ARCHIVE_PATH.tmp" "$ARCHIVE_PATH"
}

extract() {
    if [[ -d "$EXTRACTED_PATH" ]]; then
        echo "Using existing toolchain: $EXTRACTED_PATH"
    else
        echo "Extracting $ARCHIVE_PATH"
        tar -xJf "$ARCHIVE_PATH" -C "$TOOLCHAIN_DIR"
    fi

    ln -sfn "$EXTRACTED_DIR" "$CURRENT_LINK"
}

verify() {
    "$CURRENT_LINK/bin/x86_64-w64-mingw32-clang" --version
}

download
extract
verify

cat <<EOF

LLVM-MinGW is ready:
  $CURRENT_LINK

Use it in this shell with:
  export PATH="$CURRENT_LINK/bin:\$PATH"
EOF
