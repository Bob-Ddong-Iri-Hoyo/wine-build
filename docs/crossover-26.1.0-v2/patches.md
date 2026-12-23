# CrossOver 26.1.0 v2

Run these commands from the repository root. To remove only v2 outputs and
sources before rebuilding, run `./scripts/crossover-26.1.0-v2/clean.sh`.
Use `--dry-run` to preview the paths first.

```bash
./scripts/crossover-26.1.0-v2/clean.sh --dry-run
./scripts/crossover-26.1.0-v2/build-all.sh
python3 tests/geometry.py
python3 tests/archive.py
```

The v2 build uses two parallel jobs by default. Set `BUILD_JOBS` to a positive
integer to override this. It extracts the same verified upstream archive to
`sources/crossover-26.1.0-v2`. The shared FIFO telemetry patch in `patches/common/` runs first.
The following nine files are owned by `patches/cx26.1.0-v2/` and applied in order.

| Patch | Purpose |
| --- | --- |
| `crossover-ntdll-query-directory-object-boolean-wrapper.patch` | Zero-extends BOOLEAN syscall arguments and prevents the 64-bit object-directory enumeration rewind seen during Steam initialization. |
| `crossover-kernelbase-process-steam-cef-args.patch` | Applies the Steam CEF helper argument baseline. |
| `crossover-dbghelp-dwarf-div-zero-guard.patch` | Guards invalid DWARF divide, modulo, and shift operations while processing crash dumps. |
| `crossover-notch-safe-area.patch` | Adds opt-in [notch handling](notch.md) and screen coordinate conversion. |
| `crossover-mfplat-shared-textures.patch` | Makes eligible D3D11 sample textures shareable across devices. |
| `crossover-mfplat-reuse-linear-buffers.patch` | Reuses linear buffers in mfplat. The original mfreadwrite copy path stays in place. |
| `crossover-winegstreamer-nv12-stride.patch` | Copies NV12 rows using the correct pitches. |
| `crossover-winegstreamer-fixed-video-caps.patch` | Checks that caps are fixed before reading video information. |
| `crossover-win32u-moltenvk-enumeration.patch` | Enables portability device enumeration on supported hosts. |

Packaging reads `metadata/bdhi-launcher-options.crossover-26.1.0-v2.json`.
The runtime, archive, SHA-256 file and launcher JSON share the basename
`wine-crossover-26.1.0-v2` under `artifacts/wine-crossover-26.1.0-v2/`.
The default package includes the x86_64 GStreamer scanner and plugins,
including deinterlace and videofilter. The packager checks native dependencies
after relocation. DXMT is installed separately by BDIH. See the
[isolated video test](media.md) for validation with DXMT and local MP4 files.
