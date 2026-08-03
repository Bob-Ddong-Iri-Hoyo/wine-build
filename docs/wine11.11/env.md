# WineHQ 11.11 Configuration Reference

This page documents the maintained build inputs and runtime controls for the
`winehq-11.11` flavor. The packaged launcher manifest is the machine-readable
source of truth for user-facing runtime options:

```text
metadata/bdhi-launcher-options.winehq-11.11.json
```

Run commands from the repository root.

## Quick Start

```bash
# Build
./scripts/winehq-11.11/build-all.sh

# Clean build
./scripts/winehq-11.11/clean.sh
./scripts/winehq-11.11/build-all.sh
```

Launch Steam directly with the packaged runtime:

```bash
WINE_ROOT="$PWD/artifacts/wine-winehq-11.11/wine-winehq-11.11"
WINEPREFIX="$PWD/artifacts/testrun-program"

env \
  WINEPREFIX="$WINEPREFIX" \
  WINEDEBUG=-all \
  WINEMSYNC=1 \
  "$WINE_ROOT/bin/wine" \
  'C:\Program Files (x86)\Steam\steam.exe'
```

The Wine patch supplies the Steam CEF baseline. Do not set
`WINE_STEAMWEBHELPER_ARGS` unless intentionally overriding that behavior.

## Build Inputs

| Variable | Default | Purpose |
| --- | --- | --- |
| `WINE_VERSION` | `11.11` | Wine tag to fetch. |
| `BUILD_NAME` | `winehq-11.11` | Source and artifact flavor name. |
| `PATCH_SET` | `winehq-11.11` | Directory below `patches/`. |
| `SOURCE_URL` | Wine GitHub tag archive | Source archive URL. |
| `SOURCE_SHA256` | unset | Optional source archive checksum. |
| `WINE_SOURCE_SHA256` | `SOURCE_SHA256` | Wine-specific checksum override. |
| `FORCE_REFETCH` | `0` | Replace an existing source tree when set to `1`. |
| `CACHE_DIR` | `.cache` | Download and dependency cache. |
| `OUTPUT_ROOT` | `artifacts` | Generated output root. |
| `SOURCE_DIR` | `sources/$BUILD_NAME` | Wrapper directory containing `wine/`. |
| `FLAVOR_NAME` | `wine-$BUILD_NAME` | Runtime and package basename. |
| `FLAVOR_DIR` | `artifacts/wine-$BUILD_NAME` | Root for this flavor's outputs. |
| `BUILD_DIR` | `$FLAVOR_DIR/$FLAVOR_NAME-build` | Out-of-tree build directory. |
| `PREFIX_DIR` | `$FLAVOR_DIR/$FLAVOR_NAME-install` | `make install` destination. |
| `PACKAGE_DIR` | `$FLAVOR_DIR/$FLAVOR_NAME` | Runnable packaged runtime. |
| `PACKAGE_TARBALL` | `$FLAVOR_DIR/$FLAVOR_NAME.tar.gz` | Release archive. |
| `PACKAGE_SIDECAR_JSON` | `$FLAVOR_DIR/$FLAVOR_NAME.json` | Launcher metadata sidecar. |

### Patch Switches

| Variable | Default | Purpose |
| --- | --- | --- |
| `APPLY_WINEBUILD_PATCHES` | `1` | Apply the complete local patch set. Setting `0` skips it. |
| `APPLY_D3DMETAL_HOOKS` | `1` | Apply winemac D3DMetal/DXMT hooks and resize handling. |
| `APPLY_IME_PROCESS_KEY` | `1` | Apply the macOS `ImeProcessKey` routing patch. |
| `APPLY_MSYNC` | `1` | Include the macOS msync implementation. |

`APPLY_MSYNC=1` includes msync code; it does not enable msync for a running
prefix. Runtime activation is controlled by `WINEMSYNC=1`.

### Bundled Components

| Variable | Default | Purpose |
| --- | --- | --- |
| `BUNDLE_PROTON_EXTRAS` | `1` | Package DWProton `steam.exe` stubs and `lsteamclient` DLLs. |
| `BUNDLE_DXMT_RUNTIME` | `0` | Package an external DXMT runtime. |
| `BUNDLE_GSTREAMER` | `1` | Package the GStreamer runtime and selected plugins. |
| `DXMT_RUNTIME_DIR` | `artifacts/dxmt-runtime` | Source directory used when DXMT bundling is enabled. |
| `HOYOPLAY_PROXY_EXE` | helper build output | HoYoPlay proxy included when declared by metadata. |
| `GSTREAMER_PLUGIN_ALLOWLIST` | curated list | Plugins retained in the package; use `all` to disable pruning. |
| `GSTREAMER_PLUGIN_DIR` | auto-detected | GStreamer plugin source override. |
| `GSTREAMER_PLUGIN_SCANNER` | auto-detected | Plugin scanner override. |
| `GSTREAMER_FRAMEWORK_DIR` | auto-detected | Framework source fallback. |

DWProton is pinned by these values:

| Variable | Default |
| --- | --- |
| `DWPROTON_REPO` | `https://dawn.wine/dawn-winery/dwproton.git` |
| `DWPROTON_TAG` | `dwproton-11.0-4` |
| `DWPROTON_COMMIT` | `3701fbbb958ce5b309958538be41ef03b12895c9` |
| `DWPROTON_WORK_DIR` | `.cache/dwproton-11.0-4-macos` |
| `PROTON_LSTEAMCLIENT_SOURCE_DIR` | `$DWPROTON_WORK_DIR/lsteamclient` |
| `PROTON_STEAM_SOURCE_DIR` | `$DWPROTON_WORK_DIR/steam_helper` |

### Toolchain

| Variable | Default | Purpose |
| --- | --- | --- |
| `BREW_PREFIX` | `/usr/local` | x86_64 Homebrew prefix. |
| `SDKROOT` | Xcode macOS SDK | macOS SDK path. |
| `LLVM_MINGW_ROOT` | `toolchains/llvm-mingw` | Local LLVM-MinGW root. |
| `LLVM_MINGW_VERSION` | `20260407` | Toolchain release. |
| `LLVM_MINGW_RUNTIME` | `ucrt` | Windows C runtime flavor. |
| `LLVM_MINGW_HOST` | `macos-universal` | Toolchain archive flavor. |
| `CC`, `CXX` | `/usr/bin/clang`, `/usr/bin/clang++` | Host compilers. |
| `CFLAGS`, `CXXFLAGS` | `-O2` | Host build flags. |
| `i386_CFLAGS`, `x86_64_CFLAGS` | `-g -O2` plus path maps | PE build flags. |
| `STRIP_PE_DEBUG` | `1` | Strip PE debug data during packaging. |

## Core Runtime Options

| Option | Default | Notes |
| --- | --- | --- |
| `WINEMSYNC` | `1` | Enables msync for a new prefix session. Restart wineserver after changing it. |
| `WINEMSYNC_QLIMIT` | unset | Optional msync Mach-port queue limit. Leave unset unless diagnosing msync. |
| `WINEDEBUG` | `-all` | Wine debug-channel selection. |
| `WINEDLLOVERRIDES` | unset | Standard Wine DLL override list. |
| `WINE_ENABLE_BUNDLED_VULKAN` | `0` | Makes the packaged wrapper expose its bundled MoltenVK ICD when set to `1`. |
| `WINE_GST_REGISTRY_DIR` | unset | Prefix-specific GStreamer registry directory. |

`LeftCommandIsCtrl` and `RetinaMode` are Wine Mac Driver registry values, not
process environment variables. `MTL_HUD_ENABLED` is a macOS process variable.
They appear in launcher metadata because BDIH can manage them as options.

When changing `WINEMSYNC`, terminate the matching prefix session first:

```bash
WINEPREFIX=/path/to/prefix \
  artifacts/wine-winehq-11.11/wine-winehq-11.11/bin/wineserver -k
```

## Steam Options

| Variable | Default | Purpose |
| --- | --- | --- |
| `WINE_STEAMWEBHELPER_ARGS` | unset | Overrides the patched helper baseline. |
| `WINE_STEAMWEBHELPER_ARGS_DISABLE` | `0` | Disables automatic helper arguments when set to `1`. |

When the override is unset, eligible `steamwebhelper.exe` processes receive:

```text
--no-sandbox --in-process-gpu --disable-gpu
```

The patch does not modify `steam.exe`, crashpad helpers, or helpers containing
`--host-resolver-rules=`. Renderer and utility children receive the baseline.
An override containing `--use-angle` or `--use-gl` is rejected in favor of the
baseline because those switches conflict with CEF's child-generated ANGLE
arguments in this runtime.

See [`steam.md`](steam.md) for the full process policy and diagnostics.

## DXMT Options

DXMT is external by default and can be replaced without rebuilding Wine.

| Variable | Default | Purpose |
| --- | --- | --- |
| `DXMT_CONFIG` | unset | Inline DXMT configuration. |
| `DXMT_CONFIG_FILE` | unset | Path to a DXMT configuration file. |
| `DXMT_ENABLE_NVEXT` | unset | Enables NVIDIA extension exposure when supported. |
| `DXMT_LOG_LEVEL` | unset | DXMT log verbosity. |
| `DXMT_LOG_PATH` | unset | DXMT log destination. |

Use `HelperScript.sh/cpDXMT.sh` to install an external runtime into a Wine root
and prefix. See `HelperScript.sh/README.MD` for its exact file mapping.

## HoYoPlay Process Arguments

| Variable | Default | Purpose |
| --- | --- | --- |
| `WINE_HOYOPLAY_ARGS` | `--in-process-gpu` | Arguments appended to eligible top-level HoYoPlay processes. |
| `WINE_HOYOPLAY_ARGS_DISABLE` | `0` | Disables automatic HoYoPlay argument injection. |
| `WINE_HOYO_GENSHIN_ARGS` | unset | Explicit arguments appended to Genshin or YuanShen. |
| `WINE_HOYO_GENSHIN_ARGS_DISABLE` | `0` | Disables explicit Genshin argument injection. |

There is no default Genshin argument string. Arguments are appended only when
`WINE_HOYO_GENSHIN_ARGS` is explicitly set. Existing arguments are not appended
again.

## HoYo Child Routing

These options are consumed by the patched `kernelbase` process path.

| Variable | Default | Purpose |
| --- | --- | --- |
| `WINE_HOYO_CHILD_STUB` | `0` | Enables configured HoYo game-child routing. |
| `WINE_HOYO_CHILD_STUB_DISABLE` | `0` | Disables all child routing. |
| `WINE_HOYO_STUB_LOG_ONLY` | `0` | Emits route data and cancels the original game process creation. |
| `WINE_HOYO_STUB_ROUTE_ONLY` | `0` | Experimental route-and-terminate mode. |
| `WINE_HOYO_STUB_DROP_ARGS` | `0` | Drops original game arguments when launching a stub. |
| `WINE_HOYO_STUB_REPORT_DISABLE` | `0` | Disables relay report-file creation. |
| `WINE_HOYO_EVENT_PIPE` | unset | Native/FIFO path receiving one JSON route event per line. |
| `WINE_HOYO_EVENT_SESSION` | unset | Launcher-generated correlation token. |
| `WINE_HOYO_STUB_ZZZ` | unset | Windows path to the ZZZ routing stub. |
| `WINE_HOYO_STUB_STARRAIL` | unset | Windows path to the Star Rail routing stub. |
| `WINE_HOYO_STUB_GENSHIN` | unset | Windows path to the Genshin routing stub. |
| `WINE_HOYO_SET_STEAM_ENV` | `0` | Preserves or synthesizes Steam environment values when enabled. |
| `WINE_HOYO_STEAM_APPID` | unset | Generic app ID used only with Steam environment synthesis. |

The patch also uses internal relay variables such as `WINE_HOYO_GAME`,
`WINE_HOYO_STUB_REPORT`, and `WINE_HOYO_STUB_WAIT_PARENT_PID`. BDIH should not
expose those as user settings.

## HoYo Network Gates

| Variable | Default | Purpose |
| --- | --- | --- |
| `WINE_ENABLE_TIMEOUT_FIX` | `0` | Enables the HoYo socket timeout workaround. |
| `WINE_ENABLE_DISCONNECT` | `0` | Enables the process-local startup disconnect gate. |
| `WINE_HOYO_DISCONNECT_SECONDS` | `15` | Duration of the startup disconnect gate. |

These are opt-in process controls. They are not global macOS network controls.

## Dual-Prefix Profile Options

The launcher, not Wine, consumes these values:

| Variable | Default | Purpose |
| --- | --- | --- |
| `LAUNCHER_PREFIX` | unset | Prefix used by HoYoPlay. |
| `GAME_PREFIX` | unset | Prefix used by the routed game. |
| `LAUNCHER_WINEMSYNC` | `0` | msync policy for the launcher prefix. |
| `GAME_WINEMSYNC` | `1` | msync policy for the game prefix. |
| `GAME_PREFIX_LAUNCH_DELAY_SECONDS` | `3` | Delay between route detection and game launch. |

See [`hoyoplay.md`](hoyoplay.md) for the execution model.

## Internal Telemetry Variables

BDIH sets these only when the runtime advertises a matching capability:

| Variable | Purpose |
| --- | --- |
| `WINE_BDIH_PROCESS_TELEMETRY` | Enables wineserver process events when exactly `1`. |
| `WINE_BDIH_PROCESS_PIPE` | Absolute native FIFO path owned by BDIH. |

They are not user options. See
[`../build/process-telemetry.md`](../build/process-telemetry.md).

## Debugging

```bash
# Process and loader diagnostics
WINEDEBUG='-all,+timestamp,+pid,+tid,+process,+seh,+loaddll' \
  "$WINE_ROOT/bin/wine" program.exe

# Compare without msync after stopping the prefix session
WINEMSYNC=0 "$WINE_ROOT/bin/wine" program.exe

# Disable Steam CEF argument injection for an A/B test
WINE_STEAMWEBHELPER_ARGS_DISABLE=1 \
  "$WINE_ROOT/bin/wine" \
  'C:\Program Files (x86)\Steam\steam.exe'
```

Do not add request counters or tracing code to release patches. Use a separate
debug build for temporary wineserver instrumentation.
