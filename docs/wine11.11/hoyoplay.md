# HoYoPlay Launch Architecture On WineHQ 11.11

This page defines the launcher-facing architecture for routing HoYoverse games
from HoYoPlay into a separate Wine prefix. It describes a runtime backend, not
a finished end-user workflow. BDIH must orchestrate prefix creation, runtime
assets, event validation, launch, and cleanup.

Game-specific requirements are documented in [`hoyo.md`](hoyo.md). Environment
variables are indexed in [`env.md`](env.md).

## Architecture

The maintained direction is a dual-prefix launch:

```text
launcher prefix
  -> runs HoYoPlay and retains login/update state
  -> HoYoPlay attempts CreateProcess(game.exe)

patched kernelbase
  -> recognizes an eligible HoYoPlay game child
  -> resolves the game executable and original arguments
  -> emits a route event
  -> optionally cancels the original CreateProcess

BDIH supervisor
  -> validates the event and launch session
  -> prepares a game-specific prefix
  -> launches the real game in that prefix
  -> tracks the game through Wine process telemetry

game prefix
  -> owns DXMT, media, protection, and game-specific settings
```

This separation prevents launcher updates, CEF state, and launcher wineserver
configuration from becoming part of the game runtime. It also allows different
msync policies for the launcher and the game.

The prototype baseline was `LAUNCHER_WINEMSYNC=0`, `GAME_WINEMSYNC=1`, and a
short delay before game launch. These are profile defaults, not universal Wine
requirements.

## Tracked Components

| Path | Responsibility |
| --- | --- |
| `patches/winehq-11.11/hoyo/0007-kernelbase-route-hoyoplay-children-through-stub.patch` | Detection, route events, log-only mode, and stub execution. |
| `patches/winehq-11.11/hoyo/0008-kernelbase-fix-hoyoplay-stub-target.patch` | Replay compatibility for earlier target-resolution changes. |
| `patches/winehq-11.11/hoyo/0010-kernelbase-append-genshin-launch-args.patch` | Explicit Genshin/YuanShen argument injection. |
| `patches/winehq-11.11/hoyo/0015-hoyoprotect-service-and-device-stubs.patch` | HoYoProtect service, driver, device, and IOCTL compatibility. |
| `BDIH-HelperProgram/hoyoplay-proxy/` | Low-CPU process handle returned to HoYoPlay during external routing. |
| `patches/common/0001-server-bdih-process-telemetry.patch` | Prefix-wide process lifecycle events used by BDIH. |
| `metadata/bdhi-launcher-options.winehq-11.11.json` | Capability and launcher-option contract. |

Local scripts below `artifacts/` are development prototypes and are ignored by
Git. They may be useful for experiments, but they are not the release API or a
documentation source of truth.

## Child Detection

The hook acts only when the current process is below a HoYoPlay path. It skips
a current process or target named `steam.exe` or `hoyorun.exe`, and it skips a
current process that is already recognized as a game.

Detection uses the resolved child target. It does not classify a launch by
searching arbitrary updater command-line payloads, because HoYoPlay updater JSON
can contain identifiers such as `hk4e_global` without launching a game.

Recognized targets include:

| Game | Target patterns |
| --- | --- |
| ZZZ | `ZenlessZoneZero.exe`, `ZenlessZoneZero Game` |
| Star Rail | `StarRail.exe`, `Star Rail`, `hkrpg` |
| Genshin | `GenshinImpact.exe`, `YuanShen.exe`, `Genshin Impact`, `hk4e` |

ZZZ routing is enabled when its default or configured stub exists. Star Rail
and Genshin routing additionally require `WINE_HOYO_CHILD_STUB=1`. Set
`WINE_HOYO_CHILD_STUB_DISABLE=1` to disable every route.

Target resolution follows this order:

1. Use `app_name` when it is a recognized game target.
2. Use the matching executable argument from the command line.
3. Resolve a relative target against the supplied current directory.
4. Preserve the remaining command line as game arguments unless the profile
   explicitly drops them.

## Route Modes

The normal launcher-supervised mode is log-only routing:

```text
WINE_HOYO_STUB_LOG_ONLY=1
WINE_HOYO_STUB_REPORT_DISABLE=1
```

The hook emits the route event and returns `STATUS_CANCELLED` for the original
game `CreateProcess`. HoYoPlay remains alive. A Win32 error reported as
`CreateProcessW failed: 995` is therefore expected in this mode; it means the
original child was cancelled and the supervisor must launch the routed target.

`WINE_HOYO_STUB_ROUTE_ONLY=1` also terminates the current process and remains an
experimental diagnostic mode. Direct stub mode replaces the game child with a
configured stub and may create a relay report file. BDIH should prefer its
packaged HoYoPlay proxy and process telemetry when that capability is present.

## FIFO Event

Set a unique session and a native FIFO path before starting HoYoPlay:

```text
WINE_HOYO_EVENT_PIPE=<Wine-accessible path to FIFO>
WINE_HOYO_EVENT_SESSION=<unique launch token>
```

The hook writes one JSON object per line:

```json
{
  "schema": "bdhi.hoyo.launch.v1",
  "session": "launch-token",
  "game": "genshin",
  "targetWin": "C:\\Program Files\\...\\GenshinImpact.exe",
  "cwdWin": "C:\\Program Files\\...",
  "current": "C:\\Program Files\\HoYoPlay\\launcher.exe",
  "originalApp": "...",
  "originalCmdline": "...",
  "originalCurdir": "...",
  "stub": "C:\\windows\\system32\\steam.exe",
  "stubCmdline": "...",
  "stubArgs": "...",
  "explicitEnv": "yes",
  "sourcePid": "123"
}
```

The FIFO is a launch signal, not trusted input. BDIH must validate:

- `schema` is exactly `bdhi.hoyo.launch.v1`;
- `session` matches the active request;
- `game` matches the profile selected by the user;
- `targetWin` resolves to an allowed executable inside the selected game
  installation;
- the event is not a duplicate or stale updater event;
- `stubArgs` and original arguments are preserved without duplicate defaults.

When `targetWin` is a `C:` path from the launcher prefix, resolve it through
that prefix's `drive_c`. If the game runs in another prefix, pass an equivalent
`Z:` path or another path that resolves correctly there. Never interpret an
unvalidated Wine path as an arbitrary native path.

## Prefix Setup

The launcher prefix contains HoYoPlay, login state, and updater state. Bootstrap
it with the selected runtime, set its Wine Mac Driver values, then stop the
bootstrap wineserver before applying a different session-level configuration.

The game prefix is profile-specific and owns:

- Wine version and prefix schema marker;
- msync policy;
- DXMT installation and DLL overrides;
- GStreamer registry/cache when required;
- DWProton steam stub and `lsteamclient` when required;
- HoYoProtect setup when the game ships `HoYoKProtect.sys`;
- game arguments and process-local network gates.

Store a prefix marker that includes the runtime build, DXMT version, media
bundle version, and game setup schema. Re-run only the idempotent preparation
steps affected by a version change.

## BDIH Launch Sequence

1. Validate the selected runtime's launcher manifest and required capabilities.
2. Create or update the launcher prefix.
3. Create or update the game prefix and game-specific assets.
4. Create a mode-`0600` FIFO and a unique session token.
5. Start HoYoPlay with route variables and the configured HoYoPlay arguments.
6. Read and validate one matching route event.
7. Cancel or proxy the original child according to the selected route mode.
8. Launch the real game in the game prefix.
9. Use process telemetry to follow the exact target process and descendants.
10. Terminate the matching proxy after the target exits, then clean up the FIFO
    and temporary files.

Do not infer that a prefix session ended merely because the non-system process
count briefly reached zero. Use telemetry `server_stop` or the wineserver
observer as documented in
[`../build/process-telemetry.md`](../build/process-telemetry.md).

## Error Handling

The launcher should surface distinct errors for:

- missing HoYoPlay executable;
- launcher or game prefix bootstrap failure;
- missing runtime component such as DXMT, GStreamer, or a steam stub;
- FIFO timeout, malformed event, or session mismatch;
- unsupported or unsafe target path;
- game preparation failure;
- game process exit code;
- telemetry or proxy capability mismatch.

`CreateProcessW` error 995 is expected only when log-only routing produced a
valid matching event. Without an event, treat it as a launch failure.

## Cleanup

Close and remove the FIFO, restore any game-local DLLs temporarily moved by the
profile, and stop the game-prefix wineserver according to user policy. Keep the
launcher prefix alive unless the user requested a full launcher shutdown.

The launcher and game prefixes must never share a wineserver. Always pair
`WINEPREFIX` with the `wineserver` from the selected Wine runtime.
