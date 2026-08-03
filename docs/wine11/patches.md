# WineHQ 11.0 Patch Set

The `winehq-11` flavor carries the same functional groups as WineHQ 11.11 plus
three compatibility patches required by the 11.0 base. Runtime options are
documented in [`env.md`](env.md).

## Source Inputs

| Input | Source of truth |
| --- | --- |
| Wine | WineHQ tag `wine-11.0`, fetched by `scripts/winehq-11/fetch-source.sh` |
| Shared BDIH patch | `patches/common/` |
| Flavor patches | `patches/winehq-11/` |
| DWProton source | `dwproton-11.0-4` at commit `3701fbbb958ce5b309958538be41ef03b12895c9` |
| HoYoPlay proxy | `BDIH-HelperProgram/hoyoplay-proxy/` |

DWProton `lsteamclient` and `steam_helper` are fetched into a cache worktree.
Tracked scripts adapt and build those sources; they are not vendored under
`third_party/`.

## Apply Order

`scripts/winehq-11/apply-patches.sh` applies:

| Order | Patch or series | Default | Purpose |
| --- | --- | --- | --- |
| 1 | `common/0001-server-bdih-process-telemetry.patch` | on | Prefix-wide non-blocking process lifecycle events. |
| 2 | `hoyo/0001-ws2_32-hoyo-timeout-fix.patch` | on | Opt-in HoYo socket timeout workaround. |
| 3 | `hoyo/0009-ws2_32-hoyo-disconnect-gate.patch` | on | Opt-in startup disconnect gate. |
| 4 | `macos/0005-winemac-dxmt-d3dmetal-hooks.patch` | on | D3DMetal/DXMT winemac hooks. |
| 5 | `macos/0006-winemac-update-d3dmetal-surfaces-on-resize.patch` | on | D3DMetal resize handling. |
| 6 | `macos/0012-winevulkan-enable-portability-enumeration.patch` | on | MoltenVK portability enumeration. |
| 7 | `macos/0013-makedep-build-cxx-unix-sources-with-host-cxx.patch` | on | Builds C++ Unix sources with the host C++ compiler. |
| 8 | `macos/0014-winbase-guard-wcsncpy-poison-for-libcxx.patch` | on | Prevents the Wine `wcsncpy` poison macro from breaking libc++ headers. |
| 9 | `hoyo/0007-kernelbase-route-hoyoplay-children-through-stub.patch` | on | HoYo game-child routing and event emission. |
| 10 | `hoyo/0008-kernelbase-fix-hoyoplay-stub-target.patch` | compatibility marker | Retained for replay compatibility. |
| 11 | `hoyo/0010-kernelbase-append-genshin-launch-args.patch` | on | Explicit Genshin/YuanShen argument injection. |
| 12 | `steam/0012-kernelbase-steamwebhelper-default-in-process-gpu.patch` | on | Steam CEF full3 baseline. |
| 13 | `steam/0014-dbghelp-dwarf-div-zero-guard.patch` | on | Guards invalid DWARF arithmetic. |
| 14 | `steam/0015-ntdll-query-directory-object-boolean-wrapper.patch` | on | Zero-extends BOOLEAN syscall arguments for object-directory enumeration. |
| 15 | `macos/0011-imm32-winemac-route-ime-process-key.patch` | on | macOS IME routing and input-context reset. |
| 16 | `dwproton/*.patch` | on | ntoskrnl, wdfldr, and ntdll compatibility series. |
| 17 | `hoyo/0015-hoyoprotect-service-and-device-stubs.patch` | on | HoYoProtect service and device stubs. |
| 18 | `msync/*.patch` | on | CrossOver-style macOS msync. |

## Wine 11.0-Specific Backports

Wine 11.0's `makedep` does not have the newer host-C++ path required by
DWProton's C++ Unix sources. Without patch `0013`, `lsteamclient` Unix objects
can be sent through the wrong compiler path and fail on C++ standard headers.

Patch `0014` prevents Wine's C-header poison macro for `wcsncpy` from affecting
libc++ headers included by those C++ sources. These are build-system
compatibility fixes and do not alter runtime behavior.

Patch `steam/0015` mirrors the working CrossOver object-directory BOOLEAN
wrapper. It is part of the 11.0 compatibility baseline and is separate from the
Steam CEF argument policy.

## Generated Files

The patch set does not store generated protocol output. After applying msync,
the script runs `tools/make_requests`. It runs `autoconf` after changes to
`configure.ac`.

```text
configure
include/wine/server_protocol.h
server/request_trace.h
server/request_handlers.h
```

## Maintained Source State

- Release patches contain no request counters or temporary debug tracing.
- Steam argument injection, IME routing, and HoYoProtect changes are fully
  represented by patch files.
- DWProton source adaptation is performed by tracked fetch and preparation
  scripts.
- `*.orig` files and generated caches are not release inputs.

## Clean Replay

```bash
./scripts/winehq-11/clean.sh
./scripts/winehq-11/build-all.sh
```

For patch application without compiling:

```bash
./scripts/winehq-11/clean.sh
./scripts/winehq-11/fetch-source.sh
./scripts/winehq-11/apply-patches.sh
./scripts/winehq-11/fetch-dwproton-source.sh
./scripts/winehq-11/prepare-dwproton-lsteamclient.sh
```

The resulting source tree is `sources/winehq-11/wine`.
