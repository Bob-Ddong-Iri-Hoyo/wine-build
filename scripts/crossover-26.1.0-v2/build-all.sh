#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

: "${CROSSOVER_VERSION:=26.1.0}"
: "${BUILD_NAME:=crossover-${CROSSOVER_VERSION}-v2}"
: "${PATCH_SET:=cx${CROSSOVER_VERSION}-v2}"

export CROSSOVER_VERSION BUILD_NAME PATCH_SET

export BUNDLE_PROTON_EXTRAS="${BUNDLE_PROTON_EXTRAS:-0}"
export BUNDLE_DXMT_RUNTIME="${BUNDLE_DXMT_RUNTIME:-0}"

"$SCRIPT_DIR/../common/fetch-toolchain.sh"
"$SCRIPT_DIR/fetch-source.sh"
"$SCRIPT_DIR/apply-patches.sh"
"$SCRIPT_DIR/configure.sh"
"$SCRIPT_DIR/../common/build.sh"
"$SCRIPT_DIR/../common/install.sh"
"$SCRIPT_DIR/../common/package.sh"
