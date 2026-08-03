#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

: "${WINE_VERSION:=11.11}"
: "${BUILD_NAME:=winehq-${WINE_VERSION}}"

export WINE_VERSION BUILD_NAME

exec "$SCRIPT_DIR/../common/clean.sh" "$@"
