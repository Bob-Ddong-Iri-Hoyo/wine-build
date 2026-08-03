# HoYoverse Runtime Notes On WineHQ 11.11

This page records game-specific runtime findings for ZZZ, Star Rail, and
Genshin. The shared HoYoPlay routing protocol is documented in
[`hoyoplay.md`](hoyoplay.md).

## Current Status

| Game | Maintained direction | Status |
| --- | --- | --- |
| ZZZ | Route HoYoPlay's child and launch through the DWProton `steam.exe` stub in a separate game prefix. | Working prototype and primary dual-prefix reference. |
| Star Rail | Route into a separate prefix and launch through Jadeite with media support. | Experimental; profile-specific validation required. |
| Genshin / YuanShen | Route into a separate prefix, preserve original arguments, and append configured cloud arguments once. | Experimental backend. |

These are compatibility findings, not claims of universal support across every
game or launcher update.

## Shared Runtime Components

### DXMT

DXMT is not bundled by default. Install it separately so the runtime can be
updated without rebuilding Wine. A complete x86_64 setup requires:

```text
winemetal.so  -> <wine>/lib/wine/x86_64-unix/winemetal.so
winemetal.dll -> <wine>/lib/wine/x86_64-windows/winemetal.dll
winemetal.dll -> <prefix>/drive_c/windows/system32/winemetal.dll
d3d11.dll     -> <wine>/lib/wine/x86_64-windows/d3d11.dll
dxgi.dll      -> <wine>/lib/wine/x86_64-windows/dxgi.dll
```

`HelperScript.sh/cpDXMT.sh` performs the repository's literal copy layout. A
launcher should version the external DXMT payload and avoid mixing old
prefix-local DLLs with a new Wine root.

`Failed to set Metal cache path, fallback to system default` means the custom
cache location was rejected and the runtime used the system default. It is not
by itself evidence that Metal initialization failed.

### DWProton Steam Stub

WineHQ packages source-built DWProton extras under `share/protonextras`:

```text
steam64.exe
steam32.exe
lsteamclient64.dll
lsteamclient32.dll
```

Profiles that use the stub install the 64-bit pair in `system32` and the 32-bit
pair in `syswow64`. Do not synthesize Steam environment variables unless a
profile explicitly requires them. Earlier ZZZ tests associated
`WINE_HOYO_SET_STEAM_ENV=1` with `lsteamclient` initialization and assertion
failures, so the baseline leaves it disabled.

### GStreamer

GStreamer is bundled by default. Star Rail testing produced H.264 support
errors and a `cri_ware_unity.dll` failure when the media path was incomplete.
The package therefore includes a curated plugin set and the plugin scanner.

Use a prefix-specific registry directory and, when needed, prefer the available
H.264 decoders through `GST_PLUGIN_FEATURE_RANK`. GStreamer plugins are
discovered by the scanner; they are not registered with `regsvr32`.

### HoYoProtect

`HoYoKProtect.sys` comes from the game installation, not from Wine. A launcher
that needs the file should copy it into the game prefix and create an idempotent
service registration only after validating the game path.

The Wine patch handles the corresponding service, driver, device, and IOCTL
compatibility paths:

```text
patches/winehq-11.11/hoyo/0015-hoyoprotect-service-and-device-stubs.patch
```

Do not use `regsvr32` for a driver, DXMT, or GStreamer. It is for COM DLL
registration and is unrelated to these components.

Prefix-local kernel DLL copies should remain an opt-in fallback. The patched
Wine runtime is the primary source of kernel compatibility behavior.

## Network Workarounds

The timeout patch and startup disconnect gate are opt-in:

```text
WINE_ENABLE_TIMEOUT_FIX=1
WINE_ENABLE_DISCONNECT=1
WINE_HOYO_DISCONNECT_SECONDS=15
```

The disconnect gate fails `connect` and `ConnectEx` with `WSAENETUNREACH` only
inside recognized HoYoverse game processes during the configured startup
window. It does not disconnect macOS or other applications and is not proven to
replace every manual network-cut workaround.

Keep it disabled unless the selected game profile has a verified need.

## ZZZ

The key failure was:

```text
driverError.log:
initDriver Failed: Error [1105,0,0]
```

The unstable paths were:

```text
HoYoPlay -> ZenlessZoneZero.exe
HoYoPlay -> steam.exe -> ZenlessZoneZero.exe in the launcher prefix
game launch while sharing HoYoPlay's wineserver state
```

The working prototype used:

```text
launcher prefix: HoYoPlay, WINEMSYNC=0
route mode:      log-only or FIFO event, keep HoYoPlay alive
game prefix:     WINEMSYNC=1
launch:          C:\windows\system32\steam.exe -> ZenlessZoneZero.exe
delay:           approximately 3 seconds after route detection
Steam env spoof: disabled
```

With `GAME_WINEMSYNC=0`, the game sometimes appeared briefly and then produced
`[1105,0,0]`. Running both prefix bootstraps with msync enabled also produced
Mach bootstrap lookup failures in some tests. These are prototype observations,
so BDIH should keep the values profile-configurable and restart both wineserver
sessions before changing them.

ZZZ is routed automatically when its default or configured steam stub exists.
The launcher must still validate the target path and event session.

## Star Rail

The current experimental direction is:

```text
HoYoPlay route event
  -> cancel original StarRail child
  -> prepare a separate game prefix
  -> launch Jadeite
  -> Jadeite launches StarRail.exe
```

Observed profile requirements include:

- Jadeite and `JADEITE_ALLOW_UNKNOWN=1` in the prototype;
- optional `-disable-gpu-skinning` game argument;
- bundled GStreamer with working H.264 decode;
- game-prefix HoYoProtect setup when `HoYoKProtect.sys` exists;
- an experimental 15-second process-local disconnect gate;
- no inherited `DXMT_CONFIG`, `DXMT_CONFIG_FILE`, or `DXMT_ENABLE_NVEXT` unless
  deliberately selected by the profile.

The disconnect gate and Jadeite requirement are experimental profile choices,
not global Wine defaults.

## Genshin And YuanShen

The current backend routes the original child into a separate game prefix and
preserves HoYoPlay's original arguments. Jadeite is not used in this path.

The tested default argument set was:

```text
-platform_type CLOUD_THIRD_PARTY_PC -is_cloud 1
```

Wine does not inject this string by default. Set
`WINE_HOYO_GENSHIN_ARGS` explicitly or append the arguments in the supervisor,
then deduplicate them against `stubArgs`. Use one authoritative layer whenever
possible; keeping both paths active is a compatibility fallback, not the ideal
launcher design.

If `targetWin` is under the launcher prefix's `C:` drive, resolve it through
that prefix and pass an equivalent path to the game prefix. Preserve the
working directory and original arguments.

The process-local disconnect gate is off by default for Genshin. Register
HoYoProtect only when the validated game installation contains the driver.

## Troubleshooting

### No route event

Confirm that:

- the packaged `kernelbase.dll` contains the current routing patch;
- the process really runs below a HoYoPlay installation path;
- the resolved target is a supported executable rather than updater metadata;
- `WINE_HOYO_CHILD_STUB=1` is set for Star Rail or Genshin;
- the FIFO path is accessible from Wine and the session token matches.

### `CreateProcessW failed: 995`

This is expected only in log-only mode after a valid event was emitted. It is
`ERROR_OPERATION_ABORTED`, reflecting the deliberate `STATUS_CANCELLED` result
for HoYoPlay's original child.

### `[1105,0,0]`

Check whether the game was launched directly by HoYoPlay, whether the launcher
and game share a wineserver, whether the game prefix unexpectedly used
`WINEMSYNC=0`, whether Steam environment synthesis was enabled, and whether the
steam stub and `lsteamclient` came from the same DWProton payload.

### `err:sync:msync_init Failed bootstrap_look_up`

Stop both prefix sessions, keep the launcher and game prefixes distinct, then
start them with their intended msync values. Do not change `WINEMSYNC` while a
matching wineserver is alive.

### GStreamer or `pygobject` messages

Missing Python `gi`/PyGObject affects optional GStreamer Python integration and
is not automatically the cause of a game launch failure. The package removes
`libgstpython.dylib` and relies on native plugins. Diagnose video playback with
the plugin scanner, registry cache, and decoder logs instead.

## Release Policy

The Wine artifact supplies patches, GStreamer, DWProton extras, metadata, and
the HoYoPlay proxy. It intentionally does not encode local game paths or bundle
DXMT by default. BDIH profiles must own those mutable assets and game-specific
choices.
