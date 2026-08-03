# Steam On WineHQ 11.0 macOS

WineHQ 11.0 uses the same maintained Steam CEF policy as WineHQ 11.11. This
page records the 11.0 patch paths and launch command; the process behavior is
intentionally equivalent.

## Baseline

Eligible `steamwebhelper.exe` processes receive:

```text
--no-sandbox --in-process-gpu --disable-gpu
```

The policy is:

- Do not modify `steam.exe`.
- Apply full3 to top-level, renderer, and utility webhelpers.
- Exclude `--type=crashpad-handler`.
- Exclude command lines containing `--host-resolver-rules=`.
- Do not inject `--use-angle` or `--use-gl`; Steam/CEF owns those child args.
- Keep DXMT and bundled Vulkan activation separate from CEF argument injection.

The patch checks the executable name rather than requiring `steam.exe` as the
direct parent. This preserves the baseline on webhelper descendants.

## Patches

```text
patches/winehq-11/steam/0012-kernelbase-steamwebhelper-default-in-process-gpu.patch
patches/winehq-11/steam/0014-dbghelp-dwarf-div-zero-guard.patch
patches/winehq-11/steam/0015-ntdll-query-directory-object-boolean-wrapper.patch
```

`0012` implements the CEF helper policy. `0014` prevents a secondary Wine
`dbghelp` failure while Steam's error reporter analyzes a dump. `0015` is the
Wine 11.0 object-directory BOOLEAN wrapper and is independent of CEF arguments.

Process command-line adjustment follows this order:

```text
CreateProcessInternalW
  -> append_steamwebhelper_args(imagepath, cmdline)
  -> append_configured_process_args(imagepath, cmdline)
  -> RtlCreateProcessParametersEx(...)
```

Steam helper handling runs before generic HoYo argument handling, so the same
process does not enter both branches.

## Overrides

| Variable | Default | Purpose |
| --- | --- | --- |
| `WINE_STEAMWEBHELPER_ARGS` | unset | Replaces full3 with an explicit helper argument string. |
| `WINE_STEAMWEBHELPER_ARGS_DISABLE` | `0` | Disables automatic injection when set to `1`. |
| `WINE_ENABLE_BUNDLED_VULKAN` | `0` | Exposes the packaged MoltenVK ICD when set to `1`. |
| `WINEMSYNC` | `1` in launcher metadata | Enables msync for a new prefix session. |

An override containing `--use-angle` or `--use-gl` falls back to full3. This
avoids conflicts with Steam/CEF-generated child arguments.

Overlay DLL overrides are not part of the Wine patch and should be applied
explicitly when testing them:

```text
gameoverlayrenderer64,gameoverlayrenderer=d
```

## Launch

Run from the repository root:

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

The patch supplies full3, so leave `WINE_STEAMWEBHELPER_ARGS` unset for the
baseline test.

For an A/B comparison:

```bash
WINE_STEAMWEBHELPER_ARGS_DISABLE=1 \
  "$WINE_ROOT/bin/wine" \
  'C:\Program Files (x86)\Steam\steam.exe'
```

## Verification

Steam logs are under:

```text
<WINEPREFIX>/drive_c/Program Files (x86)/Steam/logs/
```

Check `webhelper.txt` for full3 on top-level, renderer, and utility helpers.
Check that crashpad and host-resolver helpers do not contain injected full3.
`steamui_html.txt` should reach `BrowserReady` and `CreateMainWindow`.

If a game exits while the Steam UI remains healthy, inspect
`gameprocess_log.txt` and Steam's `dumps/` directory before attributing the
failure to CEF startup.
