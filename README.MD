# wine-build

Reproducible macOS build and packaging pipelines for the Wine runtimes used by
BDIH Launcher.

## License

Original BDIH build scripts, metadata, documentation, helpers, and generated
runtime wrappers are available under the [MIT License](LICENSE). Wine-derived
patches and modified Wine/CrossOver source remain under
`LGPL-2.1-or-later` or their more specific upstream terms. See
[`LICENSES/README.md`](LICENSES/README.md) for the exact path-based scope.

## Maintained Runtimes

| Runtime | Build command | Packaged output |
| --- | --- | --- |
| WineHQ 11.11 | `./scripts/winehq-11.11/build-all.sh` | `artifacts/wine-winehq-11.11/wine-winehq-11.11` |
| WineHQ 11.0 compatibility line | `./scripts/winehq-11/build-all.sh` | `artifacts/wine-winehq-11/wine-winehq-11` |
| CrossOver 26.1.0 | `./scripts/crossover-26.1.0/build-all.sh` | `artifacts/wine-crossover-26.1.0/wine-crossover-26.1.0` |
| [CrossOver 26.1.0 v2](docs/crossover-26.1.0-v2/patches.md) | `./scripts/crossover-26.1.0-v2/build-all.sh` | `artifacts/wine-crossover-26.1.0-v2/wine-crossover-26.1.0-v2` |

The WineHQ flavors include DWProton `steam.exe` and `lsteamclient`, macOS
msync, D3DMetal/DXMT hooks, Vulkan portability support, macOS IME routing,
Steam CEF compatibility, HoYoPlay routing, GStreamer, process telemetry, and
the BDIH HoYoPlay proxy.

CrossOver carries its own Steam and object-directory compatibility patches and
the shared BDIH process telemetry patch. It does not bundle DWProton extras or
the HoYoPlay proxy by default.

DXMT is external by default for every flavor so it can be updated without
rebuilding Wine.

## Quick Start

Run commands from the repository root:

```bash
./scripts/common/install-brew-deps.sh
./scripts/winehq-11.11/build-all.sh
```

For a clean rebuild:

```bash
./scripts/winehq-11.11/clean.sh
./scripts/winehq-11.11/build-all.sh
```

The package step creates the build tree, install tree, runnable runtime,
archive, SHA-256 sidecar, and launcher metadata sidecar below one flavor
directory:

```text
artifacts/wine-$BUILD_NAME/
  wine-$BUILD_NAME-build/
  wine-$BUILD_NAME-install/
  wine-$BUILD_NAME/
  wine-$BUILD_NAME.tar.gz
  wine-$BUILD_NAME.tar.gz.sha256
  wine-$BUILD_NAME.json
```

## Documentation

Start with [`docs/README.md`](docs/README.md).

| Topic | Document |
| --- | --- |
| Build, clean, package, and artifact layout | [`docs/build/README.md`](docs/build/README.md) |
| Licensing and release compliance | [`docs/build/licensing.md`](docs/build/licensing.md) |
| Launcher metadata | [`docs/build/launcher-metadata.md`](docs/build/launcher-metadata.md) |
| Process telemetry | [`docs/build/process-telemetry.md`](docs/build/process-telemetry.md) |
| WineHQ 11.11 | [`docs/wine11.11/README.md`](docs/wine11.11/README.md) |
| WineHQ 11.0 | [`docs/wine11/README.md`](docs/wine11/README.md) |
| CrossOver 26.1.0 | [`docs/crossover-26.1.0/README.md`](docs/crossover-26.1.0/README.md) |
| CrossOver 26.1.0 v2 | [`docs/crossover-26.1.0-v2/README.md`](docs/crossover-26.1.0-v2/README.md) |
| Release body templates | [`docs/release/README.md`](docs/release/README.md) |

## Repository Layout

```text
scripts/                         build, clean, install, and package pipelines
patches/common/                  patches shared by all maintained runtimes
patches/winehq-11/               WineHQ 11.0 patch set
patches/winehq-11.11/            WineHQ 11.11 patch set
patches/cx26.1.0/                CrossOver 26.1.0 patch set
patches/cx26.1.0-v2/             CrossOver 26.1.0 v2 patch set
metadata/                        BDIH launcher option manifests
LICENSES/                        third-party notice templates and policy
BDIH-HelperProgram/              source for packaged BDIH helpers
HelperScript.sh/                 local runtime maintenance helpers
docs/                            maintained documentation
```

The redistributable source inputs are the tracked scripts, patches, metadata,
helper source, and documentation. The following directories are generated or
local caches and are not sources of truth:

```text
sources/
.cache/
toolchains/
artifacts/
third_party/
```

## Runtime Baselines

The WineHQ Steam patch appends this baseline to eligible
`steamwebhelper.exe` processes:

```text
--no-sandbox --in-process-gpu --disable-gpu
```

Renderer and utility helpers receive it; `steam.exe`, crashpad, and
host-resolver helpers do not. Override it with `WINE_STEAMWEBHELPER_ARGS`, or
disable injection with `WINE_STEAMWEBHELPER_ARGS_DISABLE=1` for an A/B test.

The packaged wrapper exposes bundled Vulkan only when:

```text
WINE_ENABLE_BUNDLED_VULKAN=1
```

msync is included at build time by default and enabled per prefix session with:

```text
WINEMSYNC=1
```

Stop the matching wineserver before changing a prefix-scoped option such as
`WINEMSYNC`.

## Reproducibility

Required Wine source changes belong in the patch sets. Temporary request
counters, tracing, and local source-only edits must not be part of a release
build. DWProton source is fetched at a pinned tag and commit, then adapted by
tracked scripts.

Use the flavor's `clean.sh` followed by `build-all.sh` to verify a complete
source replay and package build.
