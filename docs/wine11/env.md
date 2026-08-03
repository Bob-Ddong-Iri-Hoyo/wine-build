# WineHQ 11.0 Configuration Reference

The WineHQ 11.0 flavor intentionally exposes the same launcher-facing runtime
contract as WineHQ 11.11. Its machine-readable source of truth is:

```text
metadata/bdhi-launcher-options.winehq-11.json
```

This page records the 11.0 build identity, artifact paths, and the shared
runtime controls without carrying local machine paths or test-only variables.

## Quick Start

```bash
# Build
./scripts/winehq-11/build-all.sh

# Clean build
./scripts/winehq-11/clean.sh
./scripts/winehq-11/build-all.sh
```

Launch Steam directly:

```bash
WINE_ROOT="$PWD/artifacts/wine-winehq-11/wine-winehq-11"
WINEPREFIX="$PWD/artifacts/testrun-program"

env \
  WINEPREFIX="$WINEPREFIX" \
  WINEDEBUG=-all \
  WINEMSYNC=1 \
  "$WINE_ROOT/bin/wine" \
  'C:\Program Files (x86)\Steam\steam.exe'
```

## Build Inputs

| Variable | Default | Purpose |
| --- | --- | --- |
| `WINE_VERSION` | `11.0` | Wine tag to fetch. |
| `BUILD_NAME` | `winehq-11` | Source and artifact flavor name. |
| `PATCH_SET` | `winehq-11` | Directory below `patches/`. |
| `SOURCE_URL` | Wine GitHub tag archive | Source archive URL. |
| `SOURCE_SHA256` | unset | Optional source archive checksum. |
| `WINE_SOURCE_SHA256` | `SOURCE_SHA256` | Wine-specific checksum override. |
| `FORCE_REFETCH` | `0` | Replace an existing source tree when set to `1`. |
| `SOURCE_DIR` | `sources/winehq-11` | Wrapper directory containing `wine/`. |
| `FLAVOR_DIR` | `artifacts/wine-winehq-11` | Root for generated 11.0 outputs. |
| `BUILD_DIR` | `$FLAVOR_DIR/wine-winehq-11-build` | Out-of-tree build directory. |
| `PREFIX_DIR` | `$FLAVOR_DIR/wine-winehq-11-install` | `make install` destination. |
| `PACKAGE_DIR` | `$FLAVOR_DIR/wine-winehq-11` | Runnable packaged runtime. |
| `PACKAGE_TARBALL` | `$FLAVOR_DIR/wine-winehq-11.tar.gz` | Release archive. |
| `PACKAGE_SIDECAR_JSON` | `$FLAVOR_DIR/wine-winehq-11.json` | Launcher metadata sidecar. |

Patch and bundle switches match WineHQ 11.11:

| Variable | Default | Purpose |
| --- | --- | --- |
| `APPLY_WINEBUILD_PATCHES` | `1` | Apply the complete local patch set. |
| `APPLY_D3DMETAL_HOOKS` | `1` | Apply D3DMetal/DXMT hooks. |
| `APPLY_IME_PROCESS_KEY` | `1` | Apply macOS IME routing. |
| `APPLY_MSYNC` | `1` | Include msync support. |
| `BUNDLE_PROTON_EXTRAS` | `1` | Package DWProton `steam.exe` and `lsteamclient`. |
| `BUNDLE_DXMT_RUNTIME` | `0` | Package an external DXMT runtime. |
| `BUNDLE_GSTREAMER` | `1` | Package GStreamer and selected plugins. |

The DWProton tag and commit are also shared with WineHQ 11.11:

```text
DWPROTON_TAG=dwproton-11.0-4
DWPROTON_COMMIT=3701fbbb958ce5b309958538be41ef03b12895c9
```

WineHQ 11.0 has two additional source backports for host-C++
`lsteamclient` compilation. They do not add runtime environment variables. See
[`patches.md`](patches.md).

## Runtime Options

The following launcher-facing controls are intentionally identical to the
WineHQ 11.11 manifest.

### Core And Wrapper

| Option | Default | Notes |
| --- | --- | --- |
| `WINEMSYNC` | `1` | Enables msync for a new prefix session; restart wineserver after changes. |
| `WINEMSYNC_QLIMIT` | unset | Optional msync Mach-port queue limit. |
| `WINEDEBUG` | `-all` | Wine debug-channel selection. |
| `WINEDLLOVERRIDES` | unset | Standard Wine DLL override list. |
| `WINE_ENABLE_BUNDLED_VULKAN` | `0` | Exposes the packaged MoltenVK ICD when set to `1`. |
| `WINE_GST_REGISTRY_DIR` | unset | Prefix-specific GStreamer registry directory. |

`LeftCommandIsCtrl` and `RetinaMode` are Wine Mac Driver registry values.
`MTL_HUD_ENABLED` is a macOS process variable.

### Steam And DXMT

| Variable | Default | Purpose |
| --- | --- | --- |
| `WINE_STEAMWEBHELPER_ARGS` | unset | Overrides the Steam helper baseline. |
| `WINE_STEAMWEBHELPER_ARGS_DISABLE` | `0` | Disables automatic helper arguments. |
| `DXMT_CONFIG` | unset | Inline DXMT configuration. |
| `DXMT_CONFIG_FILE` | unset | DXMT configuration file. |
| `DXMT_ENABLE_NVEXT` | unset | Optional NV extension exposure. |
| `DXMT_LOG_LEVEL` | unset | DXMT log verbosity. |
| `DXMT_LOG_PATH` | unset | DXMT log destination. |

The default Steam baseline is:

```text
--no-sandbox --in-process-gpu --disable-gpu
```

See [`steam.md`](steam.md) for process exclusions and troubleshooting.

### HoYo Process Controls

| Variable | Default | Purpose |
| --- | --- | --- |
| `WINE_HOYOPLAY_ARGS` | `--in-process-gpu` | Arguments appended to eligible HoYoPlay processes. |
| `WINE_HOYOPLAY_ARGS_DISABLE` | `0` | Disables HoYoPlay argument injection. |
| `WINE_HOYO_GENSHIN_ARGS` | unset | Explicit Genshin or YuanShen arguments. |
| `WINE_HOYO_GENSHIN_ARGS_DISABLE` | `0` | Disables explicit Genshin argument injection. |
| `WINE_HOYO_CHILD_STUB` | `0` | Enables configured game-child routing. |
| `WINE_HOYO_CHILD_STUB_DISABLE` | `0` | Disables child routing. |
| `WINE_HOYO_STUB_LOG_ONLY` | `0` | Emits route data and cancels original process creation. |
| `WINE_HOYO_STUB_ROUTE_ONLY` | `0` | Experimental route-and-terminate mode. |
| `WINE_HOYO_STUB_DROP_ARGS` | `0` | Drops original game arguments for the stub. |
| `WINE_HOYO_STUB_REPORT_DISABLE` | `0` | Disables relay report-file creation. |
| `WINE_HOYO_EVENT_PIPE` | unset | FIFO receiving JSON route events. |
| `WINE_HOYO_EVENT_SESSION` | unset | Launcher-generated correlation token. |
| `WINE_HOYO_STUB_ZZZ` | unset | ZZZ routing stub path. |
| `WINE_HOYO_STUB_STARRAIL` | unset | Star Rail routing stub path. |
| `WINE_HOYO_STUB_GENSHIN` | unset | Genshin routing stub path. |
| `WINE_HOYO_SET_STEAM_ENV` | `0` | Enables Steam environment preservation or synthesis. |
| `WINE_HOYO_STEAM_APPID` | unset | Generic synthesized Steam app ID. |
| `WINE_ENABLE_TIMEOUT_FIX` | `0` | Enables the HoYo socket timeout workaround. |
| `WINE_ENABLE_DISCONNECT` | `0` | Enables the process-local startup disconnect gate. |
| `WINE_HOYO_DISCONNECT_SECONDS` | `15` | Disconnect gate duration. |

There is no default Genshin argument string. Injection occurs only when
`WINE_HOYO_GENSHIN_ARGS` is explicitly set.

### Dual-Prefix Profile

| Variable | Default | Purpose |
| --- | --- | --- |
| `LAUNCHER_PREFIX` | unset | HoYoPlay prefix. |
| `GAME_PREFIX` | unset | Routed game prefix. |
| `LAUNCHER_WINEMSYNC` | `0` | Launcher-prefix msync policy. |
| `GAME_WINEMSYNC` | `1` | Game-prefix msync policy. |
| `GAME_PREFIX_LAUNCH_DELAY_SECONDS` | `3` | Delay before launching the routed game. |

These are launcher/profile settings, not variables consumed directly by Wine.

## Internal Telemetry

BDIH sets `WINE_BDIH_PROCESS_TELEMETRY` and `WINE_BDIH_PROCESS_PIPE` only after
validating the packaged capability. They must not appear as user-facing
options. See [`../build/process-telemetry.md`](../build/process-telemetry.md).

## Operational Rules

- Stop the matching wineserver before changing `WINEMSYNC` or another
  prefix-scoped option.
- Keep DXMT external unless a release intentionally sets
  `BUNDLE_DXMT_RUNTIME=1`.
- Use `WINE_STEAMWEBHELPER_ARGS_DISABLE=1` only for an A/B comparison.
- Use a separate debug build for temporary wineserver request counters.
