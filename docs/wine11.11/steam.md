# Steam On WineHQ 11.11 macOS

This page defines the maintained Steam CEF baseline for
`wine-winehq-11.11`. It separates Steam UI startup, overlay behavior, crash
reporting, and game-specific failures so they can be tested independently.

## Baseline

```text
wine steam.exe
  -> steam.exe
  -> steamwebhelper.exe --no-sandbox --in-process-gpu --disable-gpu
  -> renderer and utility steamwebhelper children with the same baseline
  -> crashpad and host-resolver helpers without injected arguments
```

The runtime policy is:

- Do not append GPU arguments to `steam.exe` itself.
- Append `--no-sandbox --in-process-gpu --disable-gpu` to eligible
  `steamwebhelper.exe` processes.
- Include renderer and utility children even when their parent is another
  webhelper.
- Exclude `--type=crashpad-handler` and command lines containing
  `--host-resolver-rules=`.
- Let Steam/CEF create its own `--use-angle` and `--use-gl` child arguments.
- Keep the bundled MoltenVK ICD opt-in through
  `WINE_ENABLE_BUNDLED_VULKAN=1`.
- Keep DXMT external by default so it can be replaced without rebuilding Wine.

Steam overlay DLL overrides are not part of the Wine patch. Apply them
explicitly when testing overlay behavior; do not assume they are disabled by
the packaged runtime.

The Eternal Return wineserver timer load is tracked independently in
[`eternal-return.md`](eternal-return.md).

## Patch Behavior

The primary patch is:

```text
patches/winehq-11.11/steam/0012-kernelbase-steamwebhelper-default-in-process-gpu.patch
```

It adjusts the command line in the `kernelbase` process-creation path:

```text
CreateProcessInternalW
  -> append_steamwebhelper_args(imagepath, cmdline)
  -> append_configured_process_args(imagepath, cmdline)
  -> RtlCreateProcessParametersEx(...)
```

Detection uses the executable path or command line and does not require the
parent to be `steam.exe`. This is why renderer and utility descendants receive
the same baseline. The Steam helper check runs before the generic HoYo process
argument logic, so one process is not modified by both branches.

The following processes receive the baseline:

```text
top-level steamwebhelper.exe
steamwebhelper.exe --type=renderer ...
steamwebhelper.exe --type=utility ...
```

The following processes do not:

```text
steam.exe
steamwebhelper.exe --type=crashpad-handler ...
steamwebhelper.exe ... --host-resolver-rules=...
```

`WINE_STEAMWEBHELPER_ARGS` replaces the default string. If an override contains
`--use-angle` or `--use-gl`, the patch falls back to full3 because those values
conflicted with Steam/CEF's own child arguments in this runtime.

Set `WINE_STEAMWEBHELPER_ARGS_DISABLE=1` to disable injection for an A/B test.

## Crash Reporter Guard

The secondary Steam patch is:

```text
patches/winehq-11.11/steam/0014-dbghelp-dwarf-div-zero-guard.patch
```

It prevents Wine's DWARF evaluator from crashing on invalid divide, modulo, or
shift expressions while `steamerrorreporter64.exe` analyzes a dump. It does not
fix the original game or Steam assertion; it prevents a second Wine debugger
failure while processing that assertion.

For example, the following sequence can still produce a valid game dump:

```text
game or SteamNetworkingSockets assertion
  -> steamerrorreporter64.exe -pid=<game-pid>
  -> dump analysis
  -> original assert dump remains available
```

A non-empty dump means the reporter path completed further than it did before
the guard. It does not prove that the original assertion is resolved.

## Launch

Run from the repository root:

```bash
WINE_ROOT="$PWD/artifacts/wine-winehq-11.11/wine-winehq-11.11"
WINEPREFIX="$PWD/artifacts/testrun-program"

env \
  WINEPREFIX="$WINEPREFIX" \
  WINEDEBUG=-all \
  WINEMSYNC=1 \
  "$WINE_ROOT/bin/wine" \
  'C:\Program Files (x86)\Steam\steam.exe'
```

The patch already supplies full3. A normal launch should leave
`WINE_STEAMWEBHELPER_ARGS` unset.

Explicit baseline override:

```bash
env \
  WINEPREFIX="$WINEPREFIX" \
  WINEDEBUG=-all \
  WINEMSYNC=1 \
  WINE_STEAMWEBHELPER_ARGS='--no-sandbox --in-process-gpu --disable-gpu' \
  "$WINE_ROOT/bin/wine" \
  'C:\Program Files (x86)\Steam\steam.exe'
```

Disable injection for comparison:

```bash
WINE_STEAMWEBHELPER_ARGS_DISABLE=1 \
  "$WINE_ROOT/bin/wine" \
  'C:\Program Files (x86)\Steam\steam.exe'
```

Disable the Steam overlay explicitly for a separate comparison:

```bash
WINEDLLOVERRIDES='gameoverlayrenderer64,gameoverlayrenderer=d' \
  "$WINE_ROOT/bin/wine" \
  'C:\Program Files (x86)\Steam\steam.exe'
```

Reusing an existing prefix is supported, but old DXMT DLLs, registry overrides,
CEF caches, and an already-running wineserver can invalidate comparisons. Use
the same controlled prefix state when comparing runtimes.

## Argument Forms

Observed behavior for the tested Steam client:

| Form | Result |
| --- | --- |
| `-in-process-gpu` | Worked in direct tests. |
| `--in-process-gpu` | Worked and is used by the maintained baseline. |
| `-cef-in-process-gpu` | Did not produce the required helper behavior. |
| full3 | Matched the working Stable.app helper timeline. |

The build therefore injects full3 and does not inject ANGLE or SwiftShader
arguments itself.

## Verify The Result

Steam writes its logs below the prefix:

```text
<WINEPREFIX>/drive_c/Program Files (x86)/Steam/logs/
```

| File | What to inspect |
| --- | --- |
| `webhelper.txt` | Top-level and child webhelper command lines. |
| `steamui_html.txt` | `BrowserReady`, `CreateMainWindow`, and helper restarts. |
| `console_log.txt` | Steam startup, API messages, and game launch. |
| `gameprocess_log.txt` | Tracked game PIDs and exit codes. |
| `cef_log.txt` | CEF, ANGLE, GPU, and network warnings. |

Expected success markers include:

```text
steamui_html.txt: BrowserReady
steamui_html.txt: CreateMainWindow
webhelper.txt: SP Desktop_uid0-'Steam': WasHidden 0
```

Expected command-line patterns:

```text
steamwebhelper.exe ... --no-sandbox --in-process-gpu --disable-gpu
steamwebhelper.exe --type=renderer ... --no-sandbox --in-process-gpu --disable-gpu
steamwebhelper.exe --type=utility ... --no-sandbox --in-process-gpu --disable-gpu
```

The crashpad helper must not contain arguments injected by this patch.

## Troubleshooting

If the Steam window does not appear:

1. Check `steamui_html.txt` for `BrowserReady` and `CreateMainWindow`.
2. Check `webhelper.txt` for full3 on top-level, renderer, and utility helpers.
3. Confirm crashpad and host-resolver helpers were excluded.
4. Confirm that a stale environment override did not replace the baseline.
5. Compare with `WINE_STEAMWEBHELPER_ARGS='--in-process-gpu'` only as a narrow
   diagnostic, not as the release default.

If Wine starts a debugger:

1. Search the Wine log for `Unhandled division by zero`.
2. Check whether `steamerrorreporter64.exe` and `winedbg --auto` overlap.
3. Map the reported PID through `gameprocess_log.txt`.
4. Inspect the newest `assert_*.dmp` or `crash_*.dmp` under Steam's `dumps/`
   directory.

If only the game exits, inspect the game exit code and dump first. Do not treat
that as a Steam CEF startup failure without matching webhelper evidence.
