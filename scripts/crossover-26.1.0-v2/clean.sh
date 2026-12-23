#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

: "${CROSSOVER_VERSION:=26.1.0}"
: "${BUILD_NAME:=crossover-${CROSSOVER_VERSION}-v2}"

export CROSSOVER_VERSION BUILD_NAME

exec "$SCRIPT_DIR/../common/clean.sh" "$@"
