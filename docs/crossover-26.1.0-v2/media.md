# Video playback in CrossOver 26.1.0 v2

The build applies the shared process telemetry patch first, followed by the
nine patches in `patches/cx26.1.0-v2/`. The runtime includes a copy of each
patch in `share/bdhi/patches/`.

## Running games

The default package bundles the x86_64 GStreamer core, plugin scanner, and
plugins. We tested GStreamer 1.28.3. You can play videos without installing
GStreamer Universal on the Mac or creating symbolic links.

- Check the Wine path selected by the launcher. If Steam is already running
  under another Wine build, quit Steam and restart it under CrossOver 26.1.0 v2.
- Video playback needs no extra flags. For a baseline test, remove any manual
  GStreamer paths, decoder priority settings, and `mfplat` DLL overrides.
  The notch setting is independent of video playback.
- The game decides whether to play the intro on first login. The test below
  can read the original MP4 again without resetting game preferences.

## Building and testing

The build machine needs the Intel Homebrew versions of GStreamer and the
`deinterlace`, `videofilter`, and `libav` plugins. Compiling the test program
also requires Vulkan headers. Set `VULKAN_INCLUDE_DIR` if the headers are
outside `/usr/local/include`.

The build compiles `mfplat` for i386 and x86_64 from the same source. The
playback test currently covers x86_64. Run these commands from the repository
root, replacing the sample paths with your DXMT archive and MP4 files.

```bash
./scripts/crossover-26.1.0-v2/build-all.sh
name=wine-crossover-26.1.0-v2
python3 tests/archive.py
node tests/bdih.cjs ../BDIH-Launcher "artifacts/$name/$name.json" "artifacts/$name/$name" "$name"
./tests/media.sh /path/to/dxmt-v0.81-builtin.tar.gz /path/to/pv_intro_ko.mp4 /path/to/another.mp4
```

The test extracts the runtime into a temporary directory and creates a fresh
Wine prefix and cache. It reads 120 frames from each clip and checks shared
handles and timestamps at frames 1, 30, 60, 90, and 120. A second D3D11 device
opens each sampled resource and reads its RGB pixels to check for changes.

Choose clips with at least 120 frames and visible motion in the opening
sequence. The test fails if the clip ends early or the sampled frames all
have the same RGB checksum. It does not exercise the Unity UI or audio playback.

## Checking runtime dependencies

All seven wrappers, including `bin/wine`, select the bundled GStreamer
plugins and scanner. GStreamer stores its registry in the Wine prefix at
`gstreamer-1.0/registry-media-x86_64.bin`.

The x86_64 version of `mfplat` shares textures and reuses linear buffers.
`winegstreamer` respects NV12 row padding. The build keeps the original
CrossOver implementation of `mfreadwrite`.

An application can enumerate Vulkan devices even when DXMT handles D3D11.
System driver discovery can load Homebrew builds of Mesa and LLVM. To avoid
that dependency, v2 selects the bundled MoltenVK ICD by default. On macOS,
`win32u` enables Vulkan portability enumeration when the host supports it.
Set `WINE_ENABLE_BUNDLED_VULKAN=0` only if you need an external Vulkan setup.

Packaging removes external library search paths from `libjpeg` and
`libgstrsvalidate`. To repeat the dependency check after extracting the
archive, run the following command with `name` set as above.

```bash
python3 scripts/common/check-runtime.py "artifacts/$name/$name"
```

After installing DXMT into the temporary runtime, `tests/media.sh` checks
x86_64 Mach-O dependencies and search paths, symbolic links, and the MoltenVK
manifest. The sandbox profile in `tests/media-no-external.sb` blocks reads
from `/usr/local`, `/opt/homebrew`, and `/Library/Frameworks/GStreamer.framework`.

The test disables `mscoree` only while initializing the prefix to skip the
Wine Mono installer. It then checks Vulkan devices and video output with that
override removed. Wine may prompt you to install Mono when you create a
regular bottle. These checks do not establish compatibility with .NET
applications or a complete Steam game session.

## How the playback fixes work

During format negotiation, GStreamer caps can list several raw video formats
or a range of resolutions. `wg_format_from_caps` reads video information only
after negotiation fixes the format. The test fails if the
`gst_caps_is_fixed` warning returns.

The initial tests used the Korean intro video to isolate each failure.

| Configuration | Result |
| --- | --- |
| Notch patch only | GStreamer could not create `deinterlace`. |
| Added `deinterlace` only | GStreamer could not create `videoflip`. |
| Added both `deinterlace` and `videofilter` | Decoding succeeded, but the first frame had a null shared handle. |
| Both plugins and the patched `mfplat.dll` | The first frame had a shared handle, and RGB pixels changed on the second device. |

The raw video path in `dlls/winegstreamer/wg_parser.c` creates both elements.
`libgstvideofilter.dylib` provides `videoflip`. Both plugins resolve libraries
inside the same bundle through `@loader_path/..`.

In `dlls/mfplat/sample.c`, `sample_allocator_initialize` adds
`D3D11_RESOURCE_MISC_SHARED` only when the effective texture usage is
`D3D11_USAGE_DEFAULT` and no sharing flag is already set. This applies to
all x64 applications running under this build.

The shared-texture change draws on
[FurkanDGN's patch](https://github.com/FurkanDGN/wine-mfplat-shared-textures/blob/main/mfplat-shared-textures.patch)
and [Whisky issue 308](https://github.com/frankea/Whisky/issues/308).
The repository includes the adapted patch in `patches/cx26.1.0-v2/` and the
MIT notice in `LICENSES/MIT-FurkanDGN.txt`. The release archive includes both.
