# WineHQ 11.11 Patch Set

This page describes the reproducible source inputs and patch order for the
`winehq-11.11` flavor. Runtime options are documented in [`env.md`](env.md).

## Source Inputs

| Input | Source of truth |
| --- | --- |
| Wine | WineHQ tag `wine-11.11`, fetched by `scripts/winehq-11.11/fetch-source.sh` |
| Shared BDIH patch | `patches/common/` |
| Flavor patches | `patches/winehq-11.11/` |
| DWProton source | `dwproton-11.0-4` at commit `3701fbbb958ce5b309958538be41ef03b12895c9` |
| HoYoPlay proxy | `BDIH-HelperProgram/hoyoplay-proxy/` |

The DWProton fetch script creates a macOS-adjusted cache worktree containing
`lsteamclient` and `steam_helper`. `prepare-dwproton-lsteamclient.sh` copies the
module into `dlls/lsteamclient` and registers it in `configure.ac`. The source is
not vendored under `third_party/` and is not represented as one giant patch.

## Apply Order

`scripts/winehq-11.11/apply-patches.sh` applies:

| Order | Patch or series | Default | Purpose |
| --- | --- | --- | --- |
| 1 | `common/0001-server-bdih-process-telemetry.patch` | on | Prefix-wide non-blocking process lifecycle events. |
| 2 | `hoyo/0001-ws2_32-hoyo-timeout-fix.patch` | on | Opt-in HoYo socket timeout workaround. |
| 3 | `hoyo/0009-ws2_32-hoyo-disconnect-gate.patch` | on | Opt-in process-local startup disconnect gate. |
| 4 | `macos/0005-winemac-dxmt-d3dmetal-hooks.patch` | on | D3DMetal/DXMT winemac hooks. |
| 5 | `macos/0006-winemac-update-d3dmetal-surfaces-on-resize.patch` | on | D3DMetal surface updates after resize. |
| 6 | `macos/0012-winevulkan-enable-portability-enumeration.patch` | on | Enables `VK_KHR_portability_enumeration` for MoltenVK. |
| 7 | `hoyo/0007-kernelbase-route-hoyoplay-children-through-stub.patch` | on | HoYo game-child detection, routing, log, and FIFO events. |
| 8 | `hoyo/0008-kernelbase-fix-hoyoplay-stub-target.patch` | compatibility marker | Retained for replay compatibility; current behavior is largely absorbed by `0007`. |
| 9 | `hoyo/0010-kernelbase-append-genshin-launch-args.patch` | on | Explicit opt-in Genshin/YuanShen argument injection. |
| 10 | `steam/0012-kernelbase-steamwebhelper-default-in-process-gpu.patch` | on | Steam CEF full3 baseline with crashpad and host-resolver exclusions. |
| 11 | `steam/0014-dbghelp-dwarf-div-zero-guard.patch` | on | Guards invalid DWARF arithmetic while processing dumps. |
| 12 | `macos/0011-imm32-winemac-route-ime-process-key.patch` | on | Routes IME process keys through winemac and resets Cocoa input context. |
| 13 | `dwproton/*.patch` | on | ntoskrnl, wdfldr, and ntdll compatibility series. |
| 14 | `hoyo/0015-hoyoprotect-service-and-device-stubs.patch` | on | HoYoProtect service, driver, device, and IOCTL stubs. |
| 15 | `msync/*.patch` | on | CrossOver-style macOS msync implementation. |

`APPLY_D3DMETAL_HOOKS=0`, `APPLY_IME_PROCESS_KEY=0`, or `APPLY_MSYNC=0`
disables the corresponding optional group. `APPLY_WINEBUILD_PATCHES=0` skips
the entire local patch set.

## Generated Files

Generated files are rebuilt instead of stored in patches:

```text
configure
include/wine/server_protocol.h
server/request_trace.h
server/request_handlers.h
```

After the msync patches, `apply-patches.sh` runs `tools/make_requests`. If
`configure.ac` changed, it runs `autoconf`.

## Maintained Source State

- Release patches contain no wineserver request counters or temporary tracing.
- The Steam patch owns the current full3 helper policy; no source-only Steam
  argument edits are required.
- The IME behavior is fully represented by
  `0011-imm32-winemac-route-ime-process-key.patch`.
- HoYoProtect source changes are represented by
  `0015-hoyoprotect-service-and-device-stubs.patch`.
- `lsteamclient` is copied from the pinned DWProton cache by a tracked script.
- `*.orig` patch backups are not part of the maintained source state.

The IME patch intentionally avoids calling `pImeToAsciiEx()` a second time
after `ImeProcessKey` has already delivered the key to the Cocoa input source.
It also resets the Cocoa input context when switching to an IME layout to reduce
raw-jamo leakage on the first Hangul input.

## Clean Replay

Use the regular clean build to verify that no required edit exists only in a
working source tree:

```bash
./scripts/winehq-11.11/clean.sh
./scripts/winehq-11.11/build-all.sh
```

For a patch-only replay before compiling:

```bash
./scripts/winehq-11.11/clean.sh
./scripts/winehq-11.11/fetch-source.sh
./scripts/winehq-11.11/apply-patches.sh
./scripts/winehq-11.11/fetch-dwproton-source.sh
./scripts/winehq-11.11/prepare-dwproton-lsteamclient.sh
```

The resulting source tree is `sources/winehq-11.11/wine`.
