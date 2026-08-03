# Licensing and Release Compliance

The runtime archives contain third-party binaries, so the repository's own
license and the runtime's third-party obligations are separate concerns.

## Generated License Bundle

`scripts/common/package.sh` writes the following directory into every runtime:

```text
<WINE_ROOT>/share/licenses/
  README.md
  BUILD-PROVENANCE.txt
  source/
  homebrew/
  dwproton/                 WineHQ flavors with Proton extras only
  dxmt/                     explicit DXMT bundles only
```

`source/` preserves license and notice files from the exact patched source
tree. `homebrew/COMPONENTS.tsv` is generated from the actual dylib origins,
not from the dependency installation list. Each recorded Homebrew component
also carries its available SPDX SBOM, formula recipe, sanitized installation
receipt, and installed license files. Host-specific `source.path` values are
removed from receipts before packaging.

The WineHQ flavors additionally include all three relevant DWProton files:

```text
LICENSE
LICENSE.proton
LICENSE.lsteamclient
```

`LICENSE.lsteamclient` contains the Steamworks SDK terms and must not be
described as the Proton BSD license.

Packaging fails on a Homebrew `NOASSERTION` by default. The
`ALLOW_LICENSE_NOASSERTION=1` escape hatch is intended only for local
investigation while the missing metadata is being resolved, not for a public
release.

## Important Multimedia Detail

The x86_64 Homebrew GStreamer runtime currently pulls in `gst-libav`, FFmpeg,
`x264`, and `x265`. The installed Homebrew FFmpeg formula is built with GPL
features and reports its effective license in its SPDX SBOM. Do not describe
the complete multimedia bundle as LGPL-only merely because GStreamer itself
uses the LGPL.

The exact formula version, effective license expression, source URL, and
source checksum are recorded in the packaged Homebrew SPDX files. Recheck
these records after every Homebrew upgrade.

## DXMT

DXMT remains external by default. When `BUNDLE_DXMT_RUNTIME=1` is used,
packaging requires either a license file in `DXMT_RUNTIME_DIR` or an explicit
path:

```bash
BUNDLE_DXMT_RUNTIME=1 \
DXMT_RUNTIME_DIR=/path/to/dxmt-runtime \
DXMT_LICENSE_FILE=/path/to/dxmt/LICENSE \
./scripts/winehq-11.11/build-all.sh
```

Packaging stops if no DXMT license can be found.

The primary file and its sibling `LICENSE*`, `COPYING*`, `NOTICE*`,
`COPYRIGHT*`, and `THIRD_PARTY_NOTICES.md` files are copied together. If the
runtime supplies `share/licenses/`, that exact nested component bundle is
preserved under `share/licenses/dxmt/runtime/`. Packaging also stops when a
short DXMT license notice references `COPYING.LIB` but the full text is
missing.

## Public Release Checklist

1. Build from a clean source replay.
2. Inspect `<WINE_ROOT>/share/licenses/homebrew/COMPONENTS.tsv` for
   `NOASSERTION` entries and resolve them before release.
3. Verify that every bundled component has the required license and copyright
   notices.
4. Publish the complete corresponding source and build instructions required
   by Wine, FFmpeg, GStreamer, and every other copyleft component alongside
   the binary artifact.
5. Keep the binary archive, SHA-256 sidecar, launcher metadata, and matching
   source archives together in the release.
6. Review codec patent and distribution requirements for every target
   jurisdiction separately from copyright-license compliance.

Source URLs or Homebrew bottle links are useful provenance, but they do not
automatically satisfy every corresponding-source obligation. Review the final
release with qualified counsel when distributing publicly or commercially.

## Repository License

Original BDIH build scripts, metadata, documentation, helper programs, and
generated runtime wrappers are licensed under MIT. Wine-derived patches and
modified Wine/CrossOver source are excluded from that MIT grant and retain
`LGPL-2.1-or-later` or a more specific upstream license.

The authoritative path-based scope is [`../../LICENSES/README.md`](../../LICENSES/README.md).
Do not remove original patch authorship or third-party notices when copying a
patch into another tree.
