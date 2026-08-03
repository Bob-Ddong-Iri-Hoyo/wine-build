#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

: "${WINE_VERSION:=11.11}"
: "${BUILD_NAME:=winehq-${WINE_VERSION}}"
: "${SOURCE_SHA256:=}"
: "${PATCH_SET:=winehq-${WINE_VERSION}}"
: "${DWPROTON_REPO:=https://dawn.wine/dawn-winery/dwproton.git}"
: "${DWPROTON_TAG:=dwproton-11.0-4}"
: "${DWPROTON_COMMIT:=3701fbbb958ce5b309958538be41ef03b12895c9}"

ROOT="$(cd -- "$SCRIPT_DIR/../.." && pwd)"
: "${CACHE_DIR:=$ROOT/.cache}"
: "${DWPROTON_WORK_DIR:=$CACHE_DIR/$DWPROTON_TAG-macos}"
: "${BUNDLE_PROTON_EXTRAS:=1}"
: "${BUNDLE_DXMT_RUNTIME:=0}"
: "${DXMT_RUNTIME_DIR:=$ROOT/artifacts/dxmt-runtime}"
: "${HOYOPLAY_PROXY_EXE:=$ROOT/BDIH-HelperProgram/hoyoplay-proxy/build/hoyoplay-proxy.exe}"
: "${APPLY_D3DMETAL_HOOKS:=1}"
: "${APPLY_IME_PROCESS_KEY:=1}"
: "${APPLY_MSYNC:=1}"

export WINE_VERSION BUILD_NAME SOURCE_SHA256 PATCH_SET
export CACHE_DIR DWPROTON_REPO DWPROTON_TAG DWPROTON_COMMIT DWPROTON_WORK_DIR
export PROTON_LSTEAMCLIENT_SOURCE_DIR="${PROTON_LSTEAMCLIENT_SOURCE_DIR:-$DWPROTON_WORK_DIR/lsteamclient}"
export PROTON_STEAM_SOURCE_DIR="${PROTON_STEAM_SOURCE_DIR:-$DWPROTON_WORK_DIR/steam_helper}"
export BUNDLE_PROTON_EXTRAS BUNDLE_DXMT_RUNTIME
export DXMT_RUNTIME_DIR HOYOPLAY_PROXY_EXE
export APPLY_D3DMETAL_HOOKS APPLY_IME_PROCESS_KEY APPLY_MSYNC

"$SCRIPT_DIR/../common/fetch-toolchain.sh"
"$ROOT/BDIH-HelperProgram/hoyoplay-proxy/build.sh"
"$SCRIPT_DIR/fetch-source.sh"
"$SCRIPT_DIR/apply-patches.sh"
if [ "$BUNDLE_PROTON_EXTRAS" = "1" ]; then
    "$SCRIPT_DIR/fetch-dwproton-source.sh"
    "$SCRIPT_DIR/prepare-dwproton-lsteamclient.sh"
else
    echo "skipping dwproton/lsteamclient preparation: BUNDLE_PROTON_EXTRAS=$BUNDLE_PROTON_EXTRAS"
fi
"$SCRIPT_DIR/configure.sh"
"$SCRIPT_DIR/../common/build.sh"
if [ "$BUNDLE_PROTON_EXTRAS" = "1" ]; then
    "$SCRIPT_DIR/build-proton-steam.sh"
else
    echo "skipping proton steam helper build: BUNDLE_PROTON_EXTRAS=$BUNDLE_PROTON_EXTRAS"
fi
"$SCRIPT_DIR/../common/install.sh"
"$SCRIPT_DIR/../common/package.sh"
