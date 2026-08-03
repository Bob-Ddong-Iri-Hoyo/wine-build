# CrossOver 26.1.0 Patch Set

The CrossOver build applies the shared BDIH process telemetry patch before its
flavor-specific compatibility patches.

## Apply Order

`scripts/crossover-26.1.0/apply-patches.sh` applies:

| Patch | Purpose |
| --- | --- |
| `patches/common/0001-server-bdih-process-telemetry.patch` | Sends prefix-wide process lifecycle events to the BDIH FIFO without blocking wineserver. |
| `patches/cx26.1.0/crossover-ntdll-query-directory-object-boolean-wrapper.patch` | Zero-extends BOOLEAN syscall arguments and prevents the 64-bit object-directory enumeration rewind seen during Steam initialization. |
| `patches/cx26.1.0/crossover-kernelbase-process-steam-cef-args.patch` | Applies the Steam CEF helper argument baseline. |
| `patches/cx26.1.0/crossover-dbghelp-dwarf-div-zero-guard.patch` | Guards invalid DWARF divide, modulo, and shift operations while processing crash dumps. |

Telemetry is not Steam- or HoYoPlay-specific. Its protocol, security rules, and
fallback behavior are documented in
[`../build/process-telemetry.md`](../build/process-telemetry.md).

## Metadata

`metadata/bdhi-launcher-options.crossover-26.1.0.json` declares the version 1
FIFO telemetry capability and the CrossOver launch options. Packaging copies it
into the runtime and writes an adjacent artifact sidecar.

## Rebuild

```bash
./scripts/crossover-26.1.0/clean.sh
./scripts/crossover-26.1.0/build-all.sh
```

The resulting runtime is:

```text
artifacts/wine-crossover-26.1.0/wine-crossover-26.1.0
```
