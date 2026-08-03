# WineHQ 11.0 Documentation

This directory documents the WineHQ 11.0-based compatibility runtime. It is a
maintained comparison and fallback line, not an alias for WineHQ 11.11.

| Document | Purpose |
| --- | --- |
| [`env.md`](env.md) | Build and runtime configuration reference. |
| [`patches.md`](patches.md) | Patch order, generated files, and 11.0-specific backports. |
| [`steam.md`](steam.md) | Steam CEF baseline and troubleshooting. |
| [`eternal-return.md`](eternal-return.md) | Eternal Return performance baseline. |
| [`hoyoplay.md`](hoyoplay.md) | HoYoPlay routing and launcher integration. |
| [`hoyo.md`](hoyo.md) | HoYoverse game-runtime requirements and findings. |

Shared build, metadata, and telemetry documentation lives under
[`../build/`](../build/README.md).

## Runtime Identity

```text
WINE_VERSION=11.0
BUILD_NAME=winehq-11
PATCH_SET=winehq-11
runtime=artifacts/wine-winehq-11/wine-winehq-11
```

The Steam baseline matches WineHQ 11.11 and appends the following arguments to
eligible `steamwebhelper.exe` processes:

```text
--no-sandbox --in-process-gpu --disable-gpu
```

WineHQ 11.0 additionally needs host-C++ `makedep` support and a libc++
`wcsncpy` guard to build the DWProton `lsteamclient` sources. Those backports
are documented in [`patches.md`](patches.md).
