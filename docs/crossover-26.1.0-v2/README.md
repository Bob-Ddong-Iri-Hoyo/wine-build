# CrossOver 26.1.0 v2 Documentation

| Document | Purpose |
| --- | --- |
| [`patches.md`](patches.md) | Patch order, behavior, and rebuild command. |
| [`media.md`](media.md) | v2 video pipeline, DXMT test and native runtime checks. |
| [`notch.md`](notch.md) | v2 safe area option and display tests. |
| [`../build/process-telemetry.md`](../build/process-telemetry.md) | Process telemetry protocol shared with WineHQ. |
| [`../build/launcher-metadata.md`](../build/launcher-metadata.md) | Package manifest and capability schema. |

CrossOver 26.1.0 v2 uses the same `bdih.wine.process.v1` FIFO protocol as the two
WineHQ runtimes. Wine reports process facts; BDIH classifies applications and
owns execution state.
