#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

: "${WINE_VERSION:=11.0}"
: "${BUILD_NAME:=winehq-11}"

# shellcheck source=../common/env.sh
. "$SCRIPT_DIR/../common/env.sh"

require_source
setup_build_env

[ -d "$PROTON_LSTEAMCLIENT_SOURCE_DIR" ] || die "missing lsteamclient source: $PROTON_LSTEAMCLIENT_SOURCE_DIR"
[ -f "$PROTON_LSTEAMCLIENT_SOURCE_DIR/Makefile.in" ] || die "missing lsteamclient Makefile.in"
[ -f "$PROTON_LSTEAMCLIENT_SOURCE_DIR/lsteamclient.spec" ] || die "missing lsteamclient spec"

cd "$(wine_source_dir)"

mkdir -p dlls/lsteamclient
rsync -a --delete --exclude='.git' "$PROTON_LSTEAMCLIENT_SOURCE_DIR/" dlls/lsteamclient/

if ! grep -q 'WINE_CONFIG_MAKEFILE(dlls/lsteamclient)' configure.ac; then
    perl -0pi -e 's/WINE_CONFIG_MAKEFILE\(dlls\/lz32\)/WINE_CONFIG_MAKEFILE(dlls\/lsteamclient)\nWINE_CONFIG_MAKEFILE(dlls\/lz32)/' configure.ac
    grep -q 'WINE_CONFIG_MAKEFILE(dlls/lsteamclient)' configure.ac || die "failed to register dlls/lsteamclient in configure.ac"
fi

if [ "configure.ac" -nt "configure" ]; then
    autoconf
    echo "regenerated: configure"
fi

echo "prepared: dlls/lsteamclient"
