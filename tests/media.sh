#!/usr/bin/env bash
# Usage: tests/media.sh dxmt-v0.81-builtin.tar.gz /path/to/clip.mp4 [...]
set -euo pipefail
root="$(cd -- "$(dirname -- "$0")/.." && pwd)"
name=wine-crossover-26.1.0-v2
archive="${OUTPUT_ROOT:-$root/artifacts}/$name/$name.tar.gz"
[ "$#" -ge 2 ] || { echo "Expected DXMT archive and one or more MP4s" >&2; exit 1; }
dxmt="$(realpath "$1")"
shift
mkdir -p "$root/.cache"
work="$(mktemp -d "$root/.cache/media-test.XXXXXXXX")"
runtime="$work/$name"
export WINEPREFIX="$work/prefix"
cleanup() {
    if [ -d "$WINEPREFIX" ]; then
        "$runtime/bin/wineserver" -k 2>/dev/null || true
        "$runtime/bin/wineserver" -w || true
    fi
    rm -rf "$work"
}
trap cleanup EXIT
tar -xzf "$archive" -C "$work"
[ ! -e "$runtime/lib/GStreamer.framework" ] && [ ! -L "$runtime/lib/GStreamer.framework" ] || exit 1
for module in deinterlace videofilter; do
    plugin="$runtime/lib/gstreamer-1.0/libgst$module.dylib"
    codesign --verify "$plugin"
    lipo "$plugin" -verify_arch x86_64
done
# Install DXMT only into the disposable runtime, before Wine creates system32.
tar -xzf "$dxmt" -C "$runtime/lib/wine" --strip-components 1 \
    '*/x86_64-windows/*' '*/x86_64-unix/*'
test -f "$runtime/lib/wine/x86_64-unix/winemetal.so"
python3 "$root/scripts/common/check-runtime.py" "$runtime"
"$root/toolchains/llvm-mingw/bin/x86_64-w64-mingw32-clang" -O2 -static \
    -idirafter "${VULKAN_INCLUDE_DIR:-/usr/local/include}" "$root/tests/media-vulkan.c" -o "$work/vulkan.exe"
"$root/toolchains/llvm-mingw/bin/x86_64-w64-mingw32-clang++" -O2 -static -municode \
    "$root/tests/media.cpp" -o "$work/media.exe" -lmfplat -lmfreadwrite -lmfuuid -ld3d11 -ldxguid -lole32
run_isolated() (
    cd "$work"
    env -i WINEDLLOVERRIDES="${boot_overrides:-}" PATH=/usr/bin:/bin:/usr/sbin:/sbin HOME="$HOME" TMPDIR="$TMPDIR" \
        XDG_CACHE_HOME="$work/cache" WINEPREFIX="$WINEPREFIX" WINEDEBUG=-all,err+all \
        /usr/bin/sandbox-exec -f "$root/tests/media-no-external.sb" "$runtime/bin/wine" "$@"
)
# No .NET installer or pre-existing Wine Mono cache during prefix creation.
boot_overrides="mscoree=" run_isolated cmd.exe /c exit 0
run_isolated vulkan.exe
for clip in "$@"; do
    file="$(realpath "$clip")"
    echo "Testing $(basename "$file")"
    run_isolated media.exe "Z:$file" 2>&1 | tee "$work/clip.log"
    if grep -Fq 'gst_caps_is_fixed' "$work/clip.log"; then
        echo "Unexpected unfixed caps warning for $file" >&2
        exit 1
    fi
    cmp "$WINEPREFIX/drive_c/windows/system32/mfplat.dll" "$runtime/lib/wine/x86_64-windows/mfplat.dll"
done
