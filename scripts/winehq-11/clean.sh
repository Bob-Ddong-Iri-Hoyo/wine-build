#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

: "${WINE_VERSION:=11.0}"
: "${BUILD_NAME:=winehq-11}"

export WINE_VERSION BUILD_NAME

exec "$SCRIPT_DIR/../common/clean.sh" "$@"
