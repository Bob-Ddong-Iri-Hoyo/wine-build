#!/usr/bin/env bash
set -euo pipefail

BREW_BIN="${BREW_BIN:-}"

if [ -z "$BREW_BIN" ]; then
    if [ -x /usr/local/bin/brew ]; then
        BREW_BIN=/usr/local/bin/brew
    elif command -v brew >/dev/null 2>&1; then
        BREW_BIN="$(command -v brew)"
    else
        echo "error: Homebrew is required" >&2
        echo "Install x86_64 Homebrew under /usr/local, then rerun this script." >&2
        exit 1
    fi
fi

BREW_PREFIX="$("$BREW_BIN" --prefix)"

case "$BREW_PREFIX" in
    /usr/local)
        BREW=(arch -x86_64 "$BREW_BIN")
        ;;
    *)
        BREW=("$BREW_BIN")
        echo "warning: using Homebrew prefix $BREW_PREFIX" >&2
        echo "CrossOver build scripts default to BREW_PREFIX=/usr/local for x86_64 builds." >&2
        ;;
esac

FORMULAE=(
    autoconf
    automake
    bison
    brotli
    cmake
    ffmpeg
    fontconfig
    freetype
    gettext
    gmp
    gnutls
    gst-libav
    gst-plugins-bad
    gst-plugins-base
    gst-plugins-good
    gst-plugins-ugly
    gstreamer
    libffi
    libidn2
    libpcap
    libpng
    libtasn1
    libtool
    libunistring
    molten-vk
    nettle
    ninja
    p11-kit
    pcsc-lite
    pkg-config
    sdl2
    vulkan-loader
    zstd
)

"${BREW[@]}" update
"${BREW[@]}" install "${FORMULAE[@]}"

cat <<EOF

Homebrew dependencies are ready.

Use this prefix with the build scripts:
  export BREW_PREFIX="$BREW_PREFIX"
EOF
