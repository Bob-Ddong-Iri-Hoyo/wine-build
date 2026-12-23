# Build Guide

This is the canonical guide for building, cleaning, and packaging the runtimes
in `wine-build`. Run all commands from the repository root.

## Prerequisites

The build targets x86_64 macOS. Install the Homebrew dependencies and fetch the
local LLVM-MinGW toolchain once:

```bash
./scripts/common/install-brew-deps.sh
./scripts/common/fetch-toolchain.sh
```

Each `build-all.sh` also calls `fetch-toolchain.sh`, so a normal build only
requires the flavor-specific command below.

## Build A Runtime

```bash
# CrossOver 26.1.0
./scripts/crossover-26.1.0/build-all.sh

# CrossOver 26.1.0 v2 (isolated sources, output, and metadata)
./scripts/crossover-26.1.0-v2/build-all.sh

# WineHQ 11.0-based compatibility runtime
./scripts/winehq-11/build-all.sh

# WineHQ 11.11 runtime
./scripts/winehq-11.11/build-all.sh
```

Each command fetches source, applies common and flavor-specific patches,
configures, builds, installs, and packages the selected runtime.

## Clean Build

Run the matching clean script before `build-all.sh` when source patches,
generated protocol files, toolchain flags, or package contents changed:

```bash
./scripts/winehq-11.11/clean.sh
./scripts/winehq-11.11/build-all.sh
```

Equivalent commands exist for `winehq-11` and `crossover-26.1.0`.

To rebuild all maintained runtimes:

```bash
./scripts/winehq-11.11/clean.sh
./scripts/winehq-11.11/build-all.sh
./scripts/winehq-11/clean.sh
./scripts/winehq-11/build-all.sh
./scripts/crossover-26.1.0/clean.sh
./scripts/crossover-26.1.0/build-all.sh
./scripts/crossover-26.1.0-v2/clean.sh
./scripts/crossover-26.1.0-v2/build-all.sh
```

The clean script removes the selected flavor's source tree and generated
outputs. It keeps shared downloads and toolchains.

```text
Removed by default:
  sources/$BUILD_NAME
  artifacts/wine-$BUILD_NAME/wine-$BUILD_NAME-build
  artifacts/wine-$BUILD_NAME/wine-$BUILD_NAME-install
  artifacts/wine-$BUILD_NAME/wine-$BUILD_NAME
  artifacts/wine-$BUILD_NAME/wine-$BUILD_NAME.tar.gz
  artifacts/wine-$BUILD_NAME/wine-$BUILD_NAME.tar.gz.sha256
  artifacts/wine-$BUILD_NAME/wine-$BUILD_NAME.json

Kept by default:
  .cache
  toolchains
  artifacts/dxmt-runtime
  artifacts/protonextras
```

Preview the targets without deleting anything:

```bash
./scripts/winehq-11.11/clean.sh --dry-run
```

Keep the patched source tree while removing build and package outputs:

```bash
./scripts/winehq-11.11/clean.sh --keep-source
```

Do not use `--keep-source` when validating a clean patch replay.

## Artifact Layout

All outputs for one flavor live below one artifact directory:

```text
artifacts/wine-$BUILD_NAME/
  wine-$BUILD_NAME-build/       out-of-tree build directory
  wine-$BUILD_NAME-install/     make install destination
  wine-$BUILD_NAME/             runnable packaged runtime
    share/licenses/             generated third-party license bundle
  wine-$BUILD_NAME.tar.gz       release archive
  wine-$BUILD_NAME.tar.gz.sha256
  wine-$BUILD_NAME.json         launcher metadata sidecar
```

| Runtime | `BUILD_NAME` | Packaged runtime |
| --- | --- | --- |
| CrossOver 26.1.0 | `crossover-26.1.0` | `artifacts/wine-crossover-26.1.0/wine-crossover-26.1.0` |
| CrossOver 26.1.0 v2 | `crossover-26.1.0-v2` | `artifacts/wine-crossover-26.1.0-v2/wine-crossover-26.1.0-v2` |
| WineHQ 11.0 base | `winehq-11` | `artifacts/wine-winehq-11/wine-winehq-11` |
| WineHQ 11.11 | `winehq-11.11` | `artifacts/wine-winehq-11.11/wine-winehq-11.11` |

The SHA-256 sidecar contains only the archive basename, so release files do
not expose a local checkout path.

Every packaged runtime includes source-tree notices and a component inventory
for copied Homebrew libraries. See [`licensing.md`](licensing.md) before
publishing a binary release.

## Pipeline

Both CrossOver releases use the same stages. The version directory is
`crossover-26.1.0` or `crossover-26.1.0-v2`. Each has its own `build-all.sh`
and `clean.sh`. The v2 packaging step runs `common/check-runtime.py` to verify
the bundled macOS libraries.

```text
common/fetch-toolchain.sh
<version>/fetch-source.sh
<version>/apply-patches.sh
<version>/configure.sh
common/build.sh
common/install.sh
common/package.sh
```

WineHQ adds the BDIH HoYoPlay proxy and DWProton source preparation:

```text
common/fetch-toolchain.sh
BDIH-HelperProgram/hoyoplay-proxy/build.sh
winehq-*/fetch-source.sh
winehq-*/apply-patches.sh
winehq-*/fetch-dwproton-source.sh
winehq-*/prepare-dwproton-lsteamclient.sh
winehq-*/configure.sh
common/build.sh
winehq-*/build-proton-steam.sh
common/install.sh
common/package.sh
```

WineHQ packages DWProton `lsteamclient`, Proton-style `steam.exe` stubs, and
the HoYoPlay proxy by default. CrossOver does not bundle those components by
default. DXMT is not bundled by any maintained flavor unless explicitly
enabled. GStreamer is bundled by default.

All maintained flavors apply
`patches/common/0001-server-bdih-process-telemetry.patch` before their own
patches. See [`process-telemetry.md`](process-telemetry.md) for the protocol.

## Launcher Metadata

`scripts/common/package.sh` selects one metadata manifest in this order:

```text
BDHI_LAUNCHER_OPTIONS_FILE
metadata/bdhi-launcher-options.$BUILD_NAME.json
metadata/bdhi-launcher-options.$PATCH_SET.json
metadata/bdhi-launcher-options.json
```

It writes the selected manifest to both locations:

```text
<WINE_ROOT>/share/bdhi/launcher-options.json
artifacts/wine-$BUILD_NAME/wine-$BUILD_NAME.json
```

See [`launcher-metadata.md`](launcher-metadata.md) before changing the schema or
adding a flavor.

## Common Overrides

```bash
# Experimental build name
BUILD_NAME=winehq-11-test ./scripts/winehq-11/build-all.sh

# Different Homebrew prefix
BREW_PREFIX="$(brew --prefix)" ./scripts/crossover-26.1.0/build-all.sh

# WineHQ without DWProton extras
BUNDLE_PROTON_EXTRAS=0 ./scripts/winehq-11/build-all.sh

# Explicitly bundle an external DXMT runtime
BUNDLE_DXMT_RUNTIME=1 \
DXMT_RUNTIME_DIR=/path/to/dxmt-runtime \
./scripts/winehq-11.11/build-all.sh
```

For version-specific patch switches and runtime variables, use the matching
`env.md` page under `docs/wine11/` or `docs/wine11.11/`.
