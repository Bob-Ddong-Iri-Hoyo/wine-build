#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

: "${WINE_VERSION:=11.11}"
: "${BUILD_NAME:=winehq-${WINE_VERSION}}"
: "${SOURCE_SHA256:=}"

# shellcheck source=../common/env.sh
. "$SCRIPT_DIR/../common/env.sh"

require_source
setup_build_env

mkdir -p "$BUILD_DIR" "$PREFIX_DIR" "$EXEC_PREFIX_DIR"
cd "$BUILD_DIR"

arch -x86_64 "$(wine_source_dir)/configure" \
    --prefix="$PREFIX_DIR" \
    --exec-prefix="$EXEC_PREFIX_DIR" \
    --enable-archs="i386,x86_64" \
    --disable-tests \
    --disable-winebth_sys \
    --without-alsa \
    --without-capi \
    --with-coreaudio \
    --with-cups \
    --without-dbus \
    --with-ffmpeg \
    --with-freetype \
    --with-gettext \
    --without-gettextpo \
    --without-gphoto \
    --with-gnutls \
    --without-gssapi \
    --with-gstreamer \
    --without-krb5 \
    --without-netapi \
    --with-opencl \
    --without-opengl \
    --without-oss \
    --with-pcap \
    --with-pcsclite \
    --with-pthread \
    --without-pulse \
    --without-sane \
    --with-sdl \
    --without-udev \
    --without-usb \
    --without-v4l2 \
    --with-vulkan \
    --without-wayland \
    --without-x \
    i386_CFLAGS="$i386_CFLAGS" \
    x86_64_CFLAGS="$x86_64_CFLAGS" \
    "$@"
