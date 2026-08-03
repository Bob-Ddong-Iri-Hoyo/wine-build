# WineHQ 11.11 Documentation

This directory documents the current WineHQ runtime line.

| Document | Purpose |
| --- | --- |
| [`env.md`](env.md) | Build and runtime configuration reference. |
| [`patches.md`](patches.md) | Patch order, generated files, and reproducibility. |
| [`steam.md`](steam.md) | Steam CEF baseline and troubleshooting. |
| [`eternal-return.md`](eternal-return.md) | Eternal Return wineserver timer observations. |
| [`hoyoplay.md`](hoyoplay.md) | HoYoPlay routing and launcher integration. |
| [`hoyo.md`](hoyo.md) | HoYoverse game-runtime requirements and findings. |

Shared build, metadata, and telemetry documentation lives under
[`../build/`](../build/README.md).

## Runtime Identity

```text
WINE_VERSION=11.11
BUILD_NAME=winehq-11.11
PATCH_SET=winehq-11.11
runtime=artifacts/wine-winehq-11.11/wine-winehq-11.11
```

The Steam baseline appends the following arguments to eligible
`steamwebhelper.exe` processes:

```text
--no-sandbox --in-process-gpu --disable-gpu
```

The elevated wineserver timer traffic observed in Eternal Return is tracked
separately from the Steam CEF policy. See
[`eternal-return.md`](eternal-return.md) for the evidence and current scope.
