#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PACKAGE_TARBALL_WAS_SET="${PACKAGE_TARBALL+x}"
PACKAGE_SIDECAR_JSON_WAS_SET="${PACKAGE_SIDECAR_JSON+x}"
# shellcheck source=env.sh
. "$SCRIPT_DIR/env.sh"

OUT="${1:-$PACKAGE_DIR}"
TMP="$OUT.tmp"
TARBALL="${PACKAGE_TARBALL:-}"
if [ -z "$PACKAGE_TARBALL_WAS_SET" ] && [ "$OUT" != "$PACKAGE_DIR" ]; then
    TARBALL=""
fi
if [ -z "$PACKAGE_SIDECAR_JSON_WAS_SET" ] && [ "$OUT" != "$PACKAGE_DIR" ]; then
    PACKAGE_SIDECAR_JSON=""
fi
DEFAULT_DXMT_RUNTIME_DIR="$ROOT/artifacts/dxmt-runtime"
: "${BUNDLE_PROTON_EXTRAS:=0}"
: "${BUNDLE_DXMT_RUNTIME:=0}"
: "${BUNDLE_GSTREAMER:=1}"
: "${ALLOW_LICENSE_NOASSERTION:=0}"
: "${DXMT_RUNTIME_DIR:=$DEFAULT_DXMT_RUNTIME_DIR}"
: "${HOYOPLAY_PROXY_EXE:=$ROOT/BDIH-HelperProgram/hoyoplay-proxy/build/hoyoplay-proxy.exe}"
GSTREAMER_PLUGIN_ALLOWLIST_DEFAULT="libgstapplemedia.dylib libgstapp.dylib libgstaudioconvert.dylib libgstaudioparsers.dylib libgstaudioresample.dylib libgstautodetect.dylib libgstcoreelements.dylib libgstflac.dylib libgstid3demux.dylib libgstisomp4.dylib libgstlibav.dylib libgstmatroska.dylib libgstogg.dylib libgstplayback.dylib libgstrawparse.dylib libgstsubparse.dylib libgsttheora.dylib libgsttypefindfunctions.dylib libgstvideoconvertscale.dylib libgstvideoparsersbad.dylib libgstvideorate.dylib libgstvolume.dylib libgstvorbis.dylib libgstvpx.dylib libgstwavparse.dylib"
: "${GSTREAMER_PLUGIN_ALLOWLIST:=$GSTREAMER_PLUGIN_ALLOWLIST_DEFAULT}"
BDHI_LAUNCHER_METADATA_USED=""
LICENSE_COMPONENTS="$TMP/.homebrew-license-components.tsv"
LICENSE_DIR="$TMP/share/licenses"

setup_build_env

bundled_vulkan=0
if [ "$BUILD_NAME" = crossover-26.1.0-v2 ]; then
    bundled_vulkan=1
    if [ "$GSTREAMER_PLUGIN_ALLOWLIST" != all ]; then
        GSTREAMER_PLUGIN_ALLOWLIST="$GSTREAMER_PLUGIN_ALLOWLIST libgstdeinterlace.dylib libgstvideofilter.dylib"
    fi
fi

need_file() {
    [ -e "$1" ] || die "missing $1"
}

display_path() {
    local path="$1"

    if [ "$path" = "$ROOT" ]; then
        printf '.\n'
        return 0
    fi
    case "$path" in
        "$ROOT"/*) printf '%s\n' "${path#$ROOT/}" ;;
        *) printf '%s\n' "$path" ;;
    esac
}

copy_dir() {
    local src="$1"
    local dst="$2"
    [ -d "$src" ] || return 0
    mkdir -p "$(dirname "$dst")"
    rsync -a --exclude='.DS_Store' "$src/" "$dst/"
}

canonical_path() {
    local path="$1"
    local resolved

    resolved="$(realpath "$path" 2>/dev/null || true)"
    printf '%s\n' "${resolved:-$path}"
}

record_homebrew_component() {
    local path="$1"
    local resolved cellar rest formula version

    [ -e "$path" ] || return 0
    resolved="$(canonical_path "$path")"

    for cellar in "$BREW_PREFIX/Cellar" /usr/local/Cellar /opt/homebrew/Cellar; do
        case "$resolved" in
            "$cellar"/*)
                rest="${resolved#$cellar/}"
                formula="${rest%%/*}"
                rest="${rest#*/}"
                version="${rest%%/*}"
                [ -n "$formula" ] && [ -n "$version" ] || return 0
                printf '%s\t%s\t%s/%s\n' "$formula" "$version" "$cellar" "$formula/$version" >> "$LICENSE_COMPONENTS"
                return 0
                ;;
        esac
    done
}

copy_named_license_files() {
    local src_root="$1"
    local dst_root="$2"
    local file rel

    [ -d "$src_root" ] || return 0
    while IFS= read -r -d '' file; do
        rel="${file#$src_root/}"
        mkdir -p "$dst_root/$(dirname "$rel")"
        cp -p "$file" "$dst_root/$rel"
    done < <(find "$src_root" -type f \( \
        -iname 'LICENSE*' -o \
        -iname 'COPYING*' -o \
        -iname 'NOTICE*' -o \
        -iname 'COPYRIGHT*' \
    \) -print0)
}

is_macho() {
    file "$1" 2>/dev/null | grep -q 'Mach-O'
}

add_rpath() {
    local file="$1"
    local rpath="$2"
    otool -l "$file" 2>/dev/null | grep -Fq "path $rpath " && return 0
    install_name_tool -add_rpath "$rpath" "$file" 2>/dev/null || true
}

fix_macho() {
    local file="$1"
    is_macho "$file" || return 0

    case "$file" in
        "$TMP/bin/"*)
            add_rpath "$file" '@executable_path/../lib'
            add_rpath "$file" '@executable_path/../lib/wine/x86_64-unix'
            ;;
        "$TMP/libexec/gstreamer-1.0/"*)
            add_rpath "$file" '@executable_path/../../lib'
            add_rpath "$file" '@executable_path/../../lib/GStreamer.framework/Versions/1.0/lib'
            add_rpath "$file" '@executable_path/../../lib/GStreamer.framework/Libraries'
            ;;
        "$TMP/lib/gstreamer-1.0/"*)
            add_rpath "$file" '@loader_path/..'
            add_rpath "$file" '@loader_path/../GStreamer.framework/Versions/1.0/lib'
            add_rpath "$file" '@loader_path/../GStreamer.framework/Libraries'
            ;;
        "$TMP/lib/wine/x86_64-unix/"*)
            add_rpath "$file" '@loader_path'
            add_rpath "$file" '@loader_path/../..'
            add_rpath "$file" '@loader_path/../../gstreamer-1.0'
            add_rpath "$file" '@loader_path/../../GStreamer.framework/Versions/1.0/lib'
            add_rpath "$file" '@loader_path/../../GStreamer.framework/Libraries'
            ;;
        "$TMP/lib/"*)
            add_rpath "$file" '@loader_path'
            ;;
    esac
}

resolve_dylib_dep() {
    local dep="$1"
    local ref="$2"
    local ref_dir rel name candidate

    case "$dep" in
        /usr/lib/*|/System/*)
            return 1
            ;;
        /usr/local/*|/opt/homebrew/*)
            [ -f "$dep" ] || return 1
            printf '%s\n' "$dep"
            return 0
            ;;
        @loader_path/*)
            ref_dir="$(dirname "$ref")"
            rel="${dep#@loader_path/}"
            candidate="$ref_dir/$rel"
            if [ -f "$candidate" ]; then
                printf '%s\n' "$candidate"
                return 0
            fi
            name="$(basename "$dep")"
            ;;
        @executable_path/*|@rpath/*)
            name="$(basename "$dep")"
            ;;
        *)
            return 1
            ;;
    esac

    for candidate in \
        "$TMP/lib/$name" \
        "$BREW_PREFIX/lib/$name" \
        "/usr/local/lib/$name" \
        "/opt/homebrew/lib/$name" \
        "$BREW_PREFIX/Cellar"/*/*/lib/"$name" \
        "/usr/local/Cellar"/*/*/lib/"$name" \
        "/opt/homebrew/Cellar"/*/*/lib/"$name"; do
        [ -f "$candidate" ] || continue
        printf '%s\n' "$candidate"
        return 0
    done

    return 1
}

copy_dylib_closure() {
    local queue=("$@")
    local item dep resolved name dst

    while [ "${#queue[@]}" -gt 0 ]; do
        item="${queue[0]}"
        queue=("${queue[@]:1}")
        is_macho "$item" || continue

        while IFS= read -r dep; do
            resolved="$(resolve_dylib_dep "$dep" "$item" || true)"
            [ -n "$resolved" ] || continue

            name="$(basename "$resolved")"
            dst="$TMP/lib/$name"
            record_homebrew_component "$resolved"
            if [ "$resolved" != "$dst" ] && [ ! -e "$dst" ]; then
                cp -p "$resolved" "$dst"
                chmod u+w "$dst" || true
                queue+=("$dst")
            fi

            install_name_tool -change "$dep" "@rpath/$name" "$item" 2>/dev/null || true
        done < <(otool -L "$item" 2>/dev/null | awk 'NR > 1 {print $1}')
    done
}

copy_runtime_dylib() {
    local name="$1"
    local src=""
    local candidate

    for candidate in \
        "$BREW_PREFIX/lib/$name" \
        "$BREW_PREFIX/opt/vulkan-loader/lib/$name" \
        "/opt/homebrew/lib/$name" \
        "/opt/homebrew/opt/vulkan-loader/lib/$name"; do
        if [ -f "$candidate" ] && file "$candidate" 2>/dev/null | grep -q 'x86_64'; then
            src="$candidate"
            break
        fi
    done

    [ -n "$src" ] || return 0
    record_homebrew_component "$src"
    mkdir -p "$TMP/lib"
    cp -pL "$src" "$TMP/lib/$name"
    chmod u+w "$TMP/lib/$name" || true
}

pkg_config_var() {
    local variable="$1"
    local package="$2"

    command -v pkg-config >/dev/null 2>&1 || return 1
    pkg-config --variable="$variable" "$package" 2>/dev/null
}

first_existing_dir() {
    local path

    for path in "$@"; do
        [ -n "$path" ] || continue
        [ -d "$path" ] || continue
        printf '%s\n' "$path"
        return 0
    done

    return 1
}

first_existing_file() {
    local path

    for path in "$@"; do
        [ -n "$path" ] || continue
        [ -f "$path" ] || continue
        printf '%s\n' "$path"
        return 0
    done

    return 1
}

prune_gstreamer_plugins() {
    local plugin_dir="$1"
    local plugin base

    rm -f "$plugin_dir/libgstpython.dylib"
    [ "$GSTREAMER_PLUGIN_ALLOWLIST" = "all" ] && return 0

    for plugin in "$plugin_dir"/libgst*.dylib; do
        if [ ! -e "$plugin" ]; then
            # v2 also prunes dangling links before checking the relocated runtime.
            [ "$BUILD_NAME" = crossover-26.1.0-v2 ] && [ -L "$plugin" ] || continue
        fi
        base="$(basename "$plugin")"
        case " $GSTREAMER_PLUGIN_ALLOWLIST " in
            *" $base "*) ;;
            *) rm -f "$plugin" ;;
        esac
    done
}

copy_gstreamer_runtime() {
    local plugin_dir scanner_dir scanner framework_dir

    [ "$BUNDLE_GSTREAMER" = "1" ] || return 0

    plugin_dir="${GSTREAMER_PLUGIN_DIR:-$(first_existing_dir \
        "$(pkg_config_var pluginsdir gstreamer-1.0 || true)" \
        "$BREW_PREFIX/lib/gstreamer-1.0" \
        "/opt/homebrew/lib/gstreamer-1.0" \
        "/usr/local/lib/gstreamer-1.0" || true)}"
    scanner_dir="$(pkg_config_var pluginscannerdir gstreamer-1.0 || true)"
    scanner="${GSTREAMER_PLUGIN_SCANNER:-$(first_existing_file \
        "$scanner_dir/gst-plugin-scanner" \
        "$BREW_PREFIX/libexec/gstreamer-1.0/gst-plugin-scanner" \
        "/opt/homebrew/libexec/gstreamer-1.0/gst-plugin-scanner" \
        "/usr/local/libexec/gstreamer-1.0/gst-plugin-scanner" \
        "/opt/homebrew/Cellar/gstreamer/1.28.3/libexec/gstreamer-1.0/gst-plugin-scanner" \
        "/usr/local/Cellar/gstreamer/1.28.3/libexec/gstreamer-1.0/gst-plugin-scanner" || true)}"

    if [ -n "$plugin_dir" ]; then
        need_file "$plugin_dir/libgstlibav.dylib"
        if [ "$BUILD_NAME" = crossover-26.1.0-v2 ]; then
            need_file "$plugin_dir/libgstdeinterlace.dylib"
            need_file "$plugin_dir/libgstvideofilter.dylib"
        fi
        need_file "$scanner"
        echo "bundling GStreamer plugins: $plugin_dir"
        record_homebrew_component "$plugin_dir"
        record_homebrew_component "$scanner"
        copy_dir "$plugin_dir" "$TMP/lib/gstreamer-1.0"
        prune_gstreamer_plugins "$TMP/lib/gstreamer-1.0"
        mkdir -p "$TMP/libexec/gstreamer-1.0"
        cp -p "$scanner" "$TMP/libexec/gstreamer-1.0/gst-plugin-scanner"
        chmod u+w "$TMP/libexec/gstreamer-1.0/gst-plugin-scanner" || true
        return 0
    fi

    [ "$BUILD_NAME" != crossover-26.1.0-v2 ] || die "CrossOver requires x86_64 GStreamer plugins and scanner"
    framework_dir="${GSTREAMER_FRAMEWORK_DIR:-$(first_existing_dir \
        "$BREW_PREFIX/Frameworks/GStreamer.framework" \
        "/Library/Frameworks/GStreamer.framework" || true)}"
    [ -n "$framework_dir" ] || die "missing GStreamer plugins. Install gst-libav/gstreamer or set BUNDLE_GSTREAMER=0."

    need_file "$framework_dir/Versions/1.0/lib/gstreamer-1.0/libgstlibav.dylib"
    need_file "$framework_dir/Versions/1.0/libexec/gstreamer-1.0/gst-plugin-scanner"
    echo "bundling GStreamer.framework: $framework_dir"
    copy_dir "$framework_dir" "$TMP/lib/GStreamer.framework"
    prune_gstreamer_plugins "$TMP/lib/GStreamer.framework/Versions/1.0/lib/gstreamer-1.0"
}

copy_proton_extras() {
    local extras="$PROTON_EXTRAS_DIR"
    local steam="$PROTON_STEAM_BUILD_DIR"
    local steam_source_built=0
    local lsteam64="$TMP/lib/wine/x86_64-windows/lsteamclient.dll"
    local lsteam32="$TMP/lib/wine/i386-windows/lsteamclient.dll"

    if [ -d "$PROTON_STEAM_SOURCE_DIR" ]; then
        need_file "$steam/steam64.exe"
        need_file "$steam/steam32.exe"
        steam_source_built=1
    elif [ -f "$extras/steam64.exe" ] && [ -f "$extras/steam32.exe" ]; then
        steam="$extras"
    else
        die "missing source-built steam stubs. Run the matching build-proton-steam script first."
    fi

    mkdir -p "$TMP/lib/wine/x86_64-windows" "$TMP/lib/wine/i386-windows" "$TMP/share/protonextras"
    cp -p "$steam/steam64.exe" "$TMP/lib/wine/x86_64-windows/steam.exe"
    cp -p "$steam/steam32.exe" "$TMP/lib/wine/i386-windows/steam.exe"
    cp -p "$steam/steam64.exe" "$steam/steam32.exe" "$TMP/share/protonextras/"
    if [ "$steam_source_built" = "1" ]; then
        strip_pe_debug "$TMP/lib/wine/x86_64-windows/steam.exe"
        strip_pe_debug "$TMP/lib/wine/i386-windows/steam.exe"
        strip_pe_debug "$TMP/share/protonextras/steam64.exe"
        strip_pe_debug "$TMP/share/protonextras/steam32.exe"
    fi

    if [ -f "$lsteam64" ] && [ -f "$lsteam32" ]; then
        strip_pe_debug "$lsteam64"
        strip_pe_debug "$lsteam32"
        cp -p "$lsteam64" "$TMP/share/protonextras/lsteamclient64.dll"
        cp -p "$lsteam32" "$TMP/share/protonextras/lsteamclient32.dll"
    else
        [ -d "$extras" ] || return 0
        need_file "$extras/lsteamclient64.dll"
        need_file "$extras/lsteamclient32.dll"
        cp -p "$extras/lsteamclient64.dll" "$lsteam64"
        cp -p "$extras/lsteamclient32.dll" "$lsteam32"
        cp -p "$extras/lsteamclient64.dll" "$extras/lsteamclient32.dll" "$TMP/share/protonextras/"
    fi
}

dxmt_runtime_file() {
    local arch="$1"
    local name="$2"

    if [ -f "$DXMT_RUNTIME_DIR/$arch/$name" ]; then
        printf '%s\n' "$DXMT_RUNTIME_DIR/$arch/$name"
    else
        printf '%s\n' "$DXMT_RUNTIME_DIR/$name"
    fi
}

copy_dxmt_runtime() {
    local name src license_file license_source_dir sibling

    [ "$BUNDLE_DXMT_RUNTIME" = "1" ] || return 0
    [ -d "$DXMT_RUNTIME_DIR" ] || die "missing DXMT runtime: $DXMT_RUNTIME_DIR"

    license_file="${DXMT_LICENSE_FILE:-$(first_existing_file \
        "$DXMT_RUNTIME_DIR/LICENSE" \
        "$DXMT_RUNTIME_DIR/LICENSE.txt" \
        "$DXMT_RUNTIME_DIR/COPYING" \
        "$DXMT_RUNTIME_DIR/COPYING.LIB" || true)}"
    [ -n "$license_file" ] || die "DXMT bundling requires DXMT_LICENSE_FILE or a license file in $DXMT_RUNTIME_DIR"

    echo "bundling DXMT runtime: $DXMT_RUNTIME_DIR"
    mkdir -p "$LICENSE_DIR/dxmt"
    cp -p "$license_file" "$LICENSE_DIR/dxmt/$(basename "$license_file")"
    license_source_dir="$(dirname "$license_file")"
    for sibling in \
        "$license_source_dir"/LICENSE \
        "$license_source_dir"/LICENSE.* \
        "$license_source_dir"/COPYING \
        "$license_source_dir"/COPYING.* \
        "$license_source_dir"/NOTICE \
        "$license_source_dir"/NOTICE.* \
        "$license_source_dir"/COPYRIGHT \
        "$license_source_dir"/COPYRIGHT.* \
        "$license_source_dir"/THIRD_PARTY_NOTICES.md; do
        [ -f "$sibling" ] || continue
        cp -p "$sibling" "$LICENSE_DIR/dxmt/$(basename "$sibling")"
    done
    if [ -d "$DXMT_RUNTIME_DIR/share/licenses" ]; then
        copy_dir "$DXMT_RUNTIME_DIR/share/licenses" "$LICENSE_DIR/dxmt/runtime"
    fi
    if grep -Fq 'COPYING.LIB' "$license_file" && \
       [ ! -f "$LICENSE_DIR/dxmt/COPYING.LIB" ] && \
       [ ! -f "$LICENSE_DIR/dxmt/runtime/dxmt/COPYING.LIB" ]; then
        die "DXMT license references COPYING.LIB but the file was not supplied"
    fi
    mkdir -p "$TMP/lib/wine/x86_64-windows" "$TMP/lib/wine/x86_64-unix"
    for name in d3d10core.dll d3d11.dll dxgi.dll winemetal.dll; do
        src="$(dxmt_runtime_file x86_64-windows "$name")"
        need_file "$src"
        cp -p "$src" "$TMP/lib/wine/x86_64-windows/$name"
    done

    src="$(dxmt_runtime_file x86_64-unix winemetal.so)"
    need_file "$src"
    cp -p "$src" "$TMP/lib/wine/x86_64-unix/winemetal.so"

    if [ -d "$DXMT_RUNTIME_DIR/i386-windows" ]; then
        mkdir -p "$TMP/lib/wine/i386-windows"
        for name in d3d10core.dll d3d11.dll dxgi.dll winemetal.dll; do
            src="$DXMT_RUNTIME_DIR/i386-windows/$name"
            [ -f "$src" ] || continue
            cp -p "$src" "$TMP/lib/wine/i386-windows/$name"
        done
    fi
}

copy_source_licenses() {
    local wine_src

    wine_src="$(wine_source_dir)"
    need_file "$wine_src/LICENSE"
    need_file "$wine_src/COPYING.LIB"
    copy_named_license_files "$SOURCE_DIR" "$LICENSE_DIR/source"
}

copy_proton_licenses() {
    local proton_root="$CACHE_DIR/$DWPROTON_TAG"

    [ "$BUNDLE_PROTON_EXTRAS" = "1" ] || return 0
    need_file "$proton_root/LICENSE"
    need_file "$proton_root/LICENSE.proton"
    need_file "$PROTON_LSTEAMCLIENT_SOURCE_DIR/LICENSE"

    mkdir -p "$LICENSE_DIR/dwproton"
    cp -p "$proton_root/LICENSE" "$LICENSE_DIR/dwproton/LICENSE"
    cp -p "$proton_root/LICENSE.proton" "$LICENSE_DIR/dwproton/LICENSE.proton"
    cp -p "$PROTON_LSTEAMCLIENT_SOURCE_DIR/LICENSE" "$LICENSE_DIR/dwproton/LICENSE.lsteamclient"
}

copy_homebrew_licenses() {
    local component_file="$LICENSE_DIR/homebrew/COMPONENTS.tsv"
    local formula version formula_root dst sbom formula_file license source

    mkdir -p "$LICENSE_DIR/homebrew"
    printf 'formula\tversion\tlicense\tsource\n' > "$component_file"

    sort -u "$LICENSE_COMPONENTS" | while IFS=$'\t' read -r formula version formula_root; do
        [ -n "$formula" ] || continue
        [ -d "$formula_root" ] || die "missing recorded Homebrew formula: $formula_root"

        dst="$LICENSE_DIR/homebrew/$formula/$version"
        mkdir -p "$dst"
        copy_named_license_files "$formula_root" "$dst/files"

        sbom="$formula_root/sbom.spdx.json"
        if [ -f "$sbom" ]; then
            cp -p "$sbom" "$dst/sbom.spdx.json"
            license="$(/usr/bin/plutil -extract packages.0.licenseConcluded raw "$sbom" 2>/dev/null || true)"
            source="$(/usr/bin/plutil -extract packages.0.downloadLocation raw "$sbom" 2>/dev/null || true)"
        else
            license="NOASSERTION"
            source="NOASSERTION"
        fi

        if [ -f "$formula_root/INSTALL_RECEIPT.json" ]; then
            cp -p "$formula_root/INSTALL_RECEIPT.json" "$dst/INSTALL_RECEIPT.json"
            /usr/bin/plutil -remove source.path "$dst/INSTALL_RECEIPT.json" 2>/dev/null || true
        fi
        for formula_file in "$formula_root"/.brew/*.rb; do
            [ -f "$formula_file" ] || continue
            mkdir -p "$dst/formula"
            cp -p "$formula_file" "$dst/formula/"
        done

        printf '%s\t%s\t%s\t%s\n' \
            "$formula" "$version" "${license:-NOASSERTION}" "${source:-NOASSERTION}" >> "$component_file"
    done

    if [ "$ALLOW_LICENSE_NOASSERTION" != "1" ] && grep -Fq 'NOASSERTION' "$component_file"; then
        die "Homebrew license inventory contains NOASSERTION; inspect $component_file or set ALLOW_LICENSE_NOASSERTION=1"
    fi
}

copy_license_bundle() {
    local artifact_notice="$ROOT/LICENSES/ARTIFACT-README.md"
    local bdhi_license="$ROOT/LICENSE"
    local license_scope="$ROOT/LICENSES/README.md"

    need_file "$artifact_notice"
    need_file "$bdhi_license"
    need_file "$license_scope"
    mkdir -p "$LICENSE_DIR"
    cp -p "$artifact_notice" "$LICENSE_DIR/README.md"
    cp -p "$bdhi_license" "$LICENSE_DIR/MIT-BDIH.txt"
    cp -p "$license_scope" "$LICENSE_DIR/BDIH-LICENSE-SCOPE.md"
    copy_source_licenses
    copy_proton_licenses
    copy_homebrew_licenses

    cat > "$LICENSE_DIR/BUILD-PROVENANCE.txt" <<EOF
Runtime: $FLAVOR_NAME
Build name: $BUILD_NAME
Patch set: ${PATCH_SET:-none}
Wine version: ${WINE_VERSION:-CrossOver $CROSSOVER_VERSION}

The source/ directory contains license and notice files copied from the exact
patched source tree used for this build. Homebrew component versions and source
locations are recorded in homebrew/COMPONENTS.tsv and the accompanying SPDX
SBOM files.
EOF

    if [ -n "${HOME:-}" ] && grep -R -Fq "$HOME/" "$LICENSE_DIR"; then
        die "generated license bundle contains a private home-directory path"
    fi
}

copy_bdhi_helper_programs() {
    [ -n "$BDHI_LAUNCHER_METADATA_USED" ] || return 0
    grep -Fq '"hoyoPlayProxy"' "$BDHI_LAUNCHER_METADATA_USED" || return 0

    need_file "$HOYOPLAY_PROXY_EXE"
    mkdir -p "$TMP/share/bdhi/helpers"
    cp -p "$HOYOPLAY_PROXY_EXE" "$TMP/share/bdhi/helpers/hoyoplay-proxy.exe"
    echo "bundling HoYoPlay proxy: $(display_path "$HOYOPLAY_PROXY_EXE")"
}

copy_bdhi_launcher_metadata() {
    local metadata="${BDHI_LAUNCHER_OPTIONS_FILE:-}"
    local candidate

    if [ -z "$metadata" ]; then
        for candidate in \
            "$ROOT/metadata/bdhi-launcher-options.$BUILD_NAME.json" \
            "$ROOT/metadata/bdhi-launcher-options.${PATCH_SET:-}.json" \
            "$ROOT/metadata/bdhi-launcher-options.json"; do
            [ -n "$candidate" ] || continue
            [ -f "$candidate" ] || continue
            metadata="$candidate"
            break
        done
    fi

    [ -n "$metadata" ] || return 0
    [ -f "$metadata" ] || die "missing BDHI launcher metadata: $metadata"
    mkdir -p "$TMP/share/bdhi"
    cp -p "$metadata" "$TMP/share/bdhi/launcher-options.json"
    BDHI_LAUNCHER_METADATA_USED="$metadata"
    echo "bundling BDHI launcher options: $(display_path "$metadata")"
}

copy_bdhi_launcher_sidecar() {
    local sidecar_src="${BDHI_LAUNCHER_METADATA_USED:-}"

    [ -n "${PACKAGE_SIDECAR_JSON:-}" ] || return 0
    if [ -z "$sidecar_src" ] && [ -f "$OUT/share/bdhi/launcher-options.json" ]; then
        sidecar_src="$OUT/share/bdhi/launcher-options.json"
    fi
    [ -n "$sidecar_src" ] || return 0
    [ -f "$sidecar_src" ] || return 0

    mkdir -p "$(dirname "$PACKAGE_SIDECAR_JSON")"
    cp -p "$sidecar_src" "$PACKAGE_SIDECAR_JSON"
    echo "launcher metadata sidecar: $(display_path "$PACKAGE_SIDECAR_JSON")"
}

copy_moltenvk_icd() {
    [ -f "$TMP/lib/libMoltenVK.dylib" ] || return 0

    mkdir -p "$TMP/share/vulkan/icd.d"
    cat > "$TMP/share/vulkan/icd.d/MoltenVK_icd.json" <<'EOF'
{
    "file_format_version" : "1.0.0",
    "ICD": {
        "library_path": "../../../lib/libMoltenVK.dylib",
        "api_version" : "1.4.0",
        "is_portability_driver" : true
    }
}
EOF
}

make_wrapper() {
    local name="$1"
    local target="${2-}"
    cat > "$TMP/bin/$name" <<EOF
#!/bin/sh
HERE="\$(CDPATH= cd -- "\$(dirname -- "\$0")" && pwd)"
ROOT="\$(CDPATH= cd -- "\$HERE/.." && pwd)"

export WINELOADER="\${WINELOADER:-\$HERE/wine.bin}"
export WINESERVER="\${WINESERVER:-\$HERE/wineserver}"
export WINEDLLPATH="\${WINEDLLPATH:-\$ROOT/lib/wine/x86_64-unix}"
export WINEDATADIR="\${WINEDATADIR:-\$ROOT/share/wine}"
export DYLD_LIBRARY_PATH="\$ROOT/lib\${DYLD_LIBRARY_PATH:+:\$DYLD_LIBRARY_PATH}"
export DYLD_FALLBACK_LIBRARY_PATH="\$ROOT/lib\${DYLD_FALLBACK_LIBRARY_PATH:+:\$DYLD_FALLBACK_LIBRARY_PATH}"
if [ "\${WINE_ENABLE_BUNDLED_VULKAN:-$bundled_vulkan}" = "1" ] && [ -f "\$ROOT/share/vulkan/icd.d/MoltenVK_icd.json" ]; then
EOF
    if [ "$bundled_vulkan" = 1 ]; then
        cat >> "$TMP/bin/$name" <<'EOF'
    export VK_DRIVER_FILES="$ROOT/share/vulkan/icd.d/MoltenVK_icd.json"
    export VK_ICD_FILENAMES="$VK_DRIVER_FILES"
EOF
    else
        cat >> "$TMP/bin/$name" <<'EOF'
    export VK_ICD_FILENAMES="${VK_ICD_FILENAMES:-$ROOT/share/vulkan/icd.d/MoltenVK_icd.json}"
    export VK_DRIVER_FILES="${VK_DRIVER_FILES:-$VK_ICD_FILENAMES}"
EOF
    fi
    cat >> "$TMP/bin/$name" <<EOF
fi

if [ -d "\$ROOT/lib/GStreamer.framework" ]; then
    export GST_PLUGIN_SYSTEM_PATH_1_0="\${GST_PLUGIN_SYSTEM_PATH_1_0:-\$ROOT/lib/GStreamer.framework/Versions/1.0/lib/gstreamer-1.0}"
    export GST_PLUGIN_PATH="\${GST_PLUGIN_PATH:-\$GST_PLUGIN_SYSTEM_PATH_1_0}"
    export GST_PLUGIN_SCANNER="\${GST_PLUGIN_SCANNER:-\$ROOT/lib/GStreamer.framework/Versions/1.0/libexec/gstreamer-1.0/gst-plugin-scanner}"
elif [ -d "\$ROOT/lib/gstreamer-1.0" ]; then
    export GST_PLUGIN_SYSTEM_PATH_1_0="\${GST_PLUGIN_SYSTEM_PATH_1_0:-\$ROOT/lib/gstreamer-1.0}"
    export GST_PLUGIN_PATH="\${GST_PLUGIN_PATH:-\$GST_PLUGIN_SYSTEM_PATH_1_0}"
    export GST_PLUGIN_SCANNER="\${GST_PLUGIN_SCANNER:-\$ROOT/libexec/gstreamer-1.0/gst-plugin-scanner}"
fi
if [ -n "\${GST_PLUGIN_SYSTEM_PATH_1_0:-}" ]; then
    if [ -z "\${WINE_GST_REGISTRY_DIR:-}" ]; then
        if [ -n "\${WINEPREFIX:-}" ]; then
            export WINE_GST_REGISTRY_DIR="\$WINEPREFIX/gstreamer-1.0"
        else
            export WINE_GST_REGISTRY_DIR="\${HOME:-/tmp}/.cache/wine-gstreamer-1.0"
        fi
    fi
    mkdir -p "\$WINE_GST_REGISTRY_DIR" 2>/dev/null || true
EOF
    if [ "$BUILD_NAME" = crossover-26.1.0-v2 ] && [ "$BUNDLE_GSTREAMER" = 1 ]; then
        cat >> "$TMP/bin/$name" <<'EOF'
    export GST_PLUGIN_SYSTEM_PATH_1_0="$ROOT/lib/gstreamer-1.0"
    export GST_PLUGIN_PATH_1_0="$GST_PLUGIN_SYSTEM_PATH_1_0"
    export GST_PLUGIN_PATH="$GST_PLUGIN_SYSTEM_PATH_1_0"
    export GST_PLUGIN_SCANNER="$ROOT/libexec/gstreamer-1.0/gst-plugin-scanner"
    export GST_PLUGIN_SCANNER_1_0="$GST_PLUGIN_SCANNER"
    export GST_REGISTRY_1_0="${GST_REGISTRY_1_0:-$WINE_GST_REGISTRY_DIR/registry-media-x86_64.bin}"
EOF
    fi
    cat >> "$TMP/bin/$name" <<EOF
fi

if [ -n "$target" ]; then
    exec "\$WINELOADER" "$target" "\$@"
fi

exec "\$WINELOADER" "\$@"
EOF
    chmod +x "$TMP/bin/$name"
}

need_file "$EXEC_PREFIX_DIR/bin/wine"
need_file "$EXEC_PREFIX_DIR/bin/wineserver"
need_file "$EXEC_PREFIX_DIR/lib/wine"
need_file "$PREFIX_DIR/share/wine"

rm -rf "$TMP"
mkdir -p "$TMP/bin" "$TMP/lib" "$TMP/share"
: > "$LICENSE_COMPONENTS"

cp -p "$EXEC_PREFIX_DIR/bin/wine" "$TMP/bin/wine.bin"
cp -p "$EXEC_PREFIX_DIR/bin/wineserver" "$TMP/bin/wineserver"
copy_dir "$EXEC_PREFIX_DIR/lib/wine" "$TMP/lib/wine"
copy_dir "$PREFIX_DIR/share/wine" "$TMP/share/wine"
copy_dir "$EXEC_PREFIX_DIR/library/lib" "$TMP/lib"
copy_dir "$EXEC_PREFIX_DIR/library/share" "$TMP/share"

copy_runtime_dylib libvulkan.1.dylib
copy_runtime_dylib libvulkan.dylib
copy_runtime_dylib libMoltenVK.dylib
copy_moltenvk_icd
copy_runtime_dylib libfreetype.6.dylib
copy_runtime_dylib libfontconfig.1.dylib
copy_runtime_dylib libgnutls.30.dylib
copy_runtime_dylib libp11-kit.0.dylib
copy_runtime_dylib libtasn1.6.dylib
copy_runtime_dylib libnettle.8.dylib
copy_runtime_dylib libhogweed.6.dylib
copy_runtime_dylib libgmp.10.dylib
copy_runtime_dylib libidn2.0.dylib
copy_runtime_dylib libunistring.5.dylib
copy_runtime_dylib libffi.8.dylib
copy_runtime_dylib libinotify.0.dylib
copy_runtime_dylib libSDL2-2.0.0.dylib
copy_runtime_dylib libpng16.16.dylib
copy_runtime_dylib libzstd.1.dylib
copy_runtime_dylib libbrotlicommon.1.dylib
copy_runtime_dylib libbrotlidec.1.dylib
copy_runtime_dylib libbrotlienc.1.dylib
copy_runtime_dylib libbz2.1.0.dylib
copy_runtime_dylib libz.1.dylib
copy_runtime_dylib libiconv.2.dylib
copy_runtime_dylib libpcap.A.dylib
copy_gstreamer_runtime
[ "$BUNDLE_PROTON_EXTRAS" = "1" ] && copy_proton_extras
copy_dxmt_runtime
copy_bdhi_launcher_metadata
copy_bdhi_helper_programs

make_wrapper wine
make_wrapper wineboot wineboot
make_wrapper winecfg winecfg
make_wrapper regedit regedit
make_wrapper wineconsole wineconsole
make_wrapper winedbg winedbg
make_wrapper winegdb winedbg

MACHO_LIST="$TMP/.macho-files"
find "$TMP/bin" "$TMP/lib" "$TMP/libexec" -type f -print 2>/dev/null | while IFS= read -r file; do
    if is_macho "$file"; then
        printf '%s\n' "$file"
    fi
done > "$MACHO_LIST"

copy_dylib_closure $(cat "$MACHO_LIST")
copy_license_bundle

find "$TMP/bin" "$TMP/lib" "$TMP/libexec" -type f -print 2>/dev/null | while IFS= read -r file; do
    if is_macho "$file"; then
        printf '%s\n' "$file"
    fi
done > "$MACHO_LIST"

while IFS= read -r file; do
    fix_macho "$file"
    install_name_tool -id "@rpath/$(basename "$file")" "$file" 2>/dev/null || true
done < "$MACHO_LIST"

find "$TMP" -name '.DS_Store' -delete
rm -f "$MACHO_LIST" "$LICENSE_COMPONENTS"
xattr -cr "$TMP" 2>/dev/null || true
codesign --force --sign - "$TMP/bin/wine.bin" "$TMP/bin/wineserver" >/dev/null 2>&1 || true

if [ "$BUILD_NAME" = crossover-26.1.0-v2 ]; then
    mkdir -p "$TMP/share/bdhi/patches"
    cp "$ROOT/patches/common/0001-server-bdih-process-telemetry.patch" \
        "${PATCH_DIR:-$ROOT/patches/$PATCH_SET}"/*.patch "$TMP/share/bdhi/patches/"
    cp "$ROOT/LICENSES/MIT-FurkanDGN.txt" "$LICENSE_DIR/"
    cp "$ROOT/docs/crossover-26.1.0-v2/notch.md" "$ROOT/docs/crossover-26.1.0-v2/media.md" "$TMP/share/bdhi/"
    if [ "$BUNDLE_GSTREAMER" = 1 ]; then
        python3 "$ROOT/scripts/common/check-runtime.py" --relocate "$TMP"
    fi
fi

rm -rf "$OUT"
mv "$TMP" "$OUT"
copy_bdhi_launcher_sidecar

echo "packaged: $(display_path "$OUT")"
if [ -n "$TARBALL" ]; then
    mkdir -p "$(dirname "$TARBALL")"
    rm -f "$TARBALL"
    tar -C "$(dirname "$OUT")" -czf "$TARBALL" "$(basename "$OUT")"

    # compute sha256
    (
        cd "$(dirname "$TARBALL")"
        shasum -a 256 "$(basename "$TARBALL")"
    ) > "$TARBALL.sha256"
    SHA256="$(cut -d ' ' -f1 < "$TARBALL.sha256")" 


    echo "artifact: $(display_path "$TARBALL")"
    echo "sha256 file : $(display_path "$TARBALL.sha256")"
    echo "sha256 hash : $SHA256"
fi
echo "try from repo root: WINEPREFIX=/tmp/wine-foss-prefix '$(display_path "$OUT")/bin/wineboot' -u"
