#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=env.sh
. "$SCRIPT_DIR/env.sh"

setup_build_env
[ -f "$BUILD_DIR/Makefile" ] || die "missing configured build dir. Run the matching configure script first."

exec arch -x86_64 make -C "$BUILD_DIR" install -j"$(host_ncpu)" "$@"
