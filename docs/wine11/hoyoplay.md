# HoYoPlay Launch Architecture On WineHQ 11.0

WineHQ 11.0 implements the same dual-prefix routing contract as WineHQ 11.11.
This page records the version-specific paths and the launcher rules that must
remain equivalent.

## Flow

```text
launcher prefix
  -> HoYoPlay attempts to create a supported game child

patched kernelbase
  -> validates the resolved child target
  -> emits bdhi.hoyo.launch.v1
  -> optionally returns STATUS_CANCELLED for the original child

BDIH supervisor
  -> validates schema, session, game, and target path
  -> prepares and launches the game in a separate prefix
  -> tracks the target through Wine process telemetry
```

The launcher prefix preserves HoYoPlay login and updater state. The game prefix
owns DXMT, media, protection, and game-specific settings. They must not share a
wineserver.

The prototype defaults were `LAUNCHER_WINEMSYNC=0`, `GAME_WINEMSYNC=1`, and a
short route delay. Treat them as profile defaults rather than hard-coded Wine
behavior.

## Version-Specific Components

| Path | Responsibility |
| --- | --- |
| `patches/winehq-11/hoyo/0007-kernelbase-route-hoyoplay-children-through-stub.patch` | HoYoPlay child routing and events. |
| `patches/winehq-11/hoyo/0010-kernelbase-append-genshin-launch-args.patch` | Explicit Genshin/YuanShen arguments. |
| `patches/winehq-11/hoyo/0015-hoyoprotect-service-and-device-stubs.patch` | HoYoProtect compatibility. |
| `patches/winehq-11/hoyo/0001-ws2_32-hoyo-timeout-fix.patch` | Opt-in timeout workaround. |
| `patches/winehq-11/hoyo/0009-ws2_32-hoyo-disconnect-gate.patch` | Opt-in process-local startup disconnect gate. |
| `patches/winehq-11/macos/0013-makedep-build-cxx-unix-sources-with-host-cxx.patch` | Wine 11.0 host-C++ build backport. |
| `patches/winehq-11/macos/0014-winbase-guard-wcsncpy-poison-for-libcxx.patch` | Wine 11.0 libc++ compatibility backport. |

The last two patches only make DWProton `lsteamclient` build correctly on the
11.0 base. They do not change the route protocol.

## Detection And Modes

The hook requires a HoYoPlay current process, skips `steam.exe` and
`hoyorun.exe`, and classifies the resolved game target rather than arbitrary
updater command-line text.

| Game | Activation |
| --- | --- |
| ZZZ | Automatic when the default or configured stub exists. |
| Star Rail | Requires `WINE_HOYO_CHILD_STUB=1`. |
| Genshin / YuanShen | Requires `WINE_HOYO_CHILD_STUB=1`. |

With `WINE_HOYO_STUB_LOG_ONLY=1`, the hook emits a route event and cancels only
the original game child. A reported Win32 error 995 is expected after a valid
matching event. HoYoPlay should remain alive.

## Event Contract

The hook emits one JSON line with schema `bdhi.hoyo.launch.v1`. Important fields
include `session`, `game`, `targetWin`, `cwdWin`, `originalCmdline`, `stubArgs`,
and `sourcePid`.

BDIH must reject an event unless:

- the schema and launch session match;
- the game matches the selected profile;
- the target resolves to an allowed executable inside the selected install;
- path conversion between the launcher and game prefixes is safe;
- the event is not stale or duplicated.

Use the packaged `hoyoplay-proxy.exe` only when the runtime advertises both the
proxy and process telemetry capabilities.

## Launcher Responsibilities

1. Validate the runtime manifest.
2. Bootstrap or update separate launcher and game prefixes.
3. Prepare game-specific DXMT, GStreamer, steam-stub, and HoYoProtect state.
4. Create a private FIFO and unique route session.
5. Start HoYoPlay with route variables.
6. Validate a matching event and launch the game in its own prefix.
7. Track the exact target through process telemetry.
8. Clean up the proxy, FIFO, and temporary files after the target exits.

Environment variables are documented in [`env.md`](env.md). Game-specific
runtime findings are documented in [`hoyo.md`](hoyo.md).

Local scripts under `artifacts/` are ignored development prototypes. When using
one for an 11.0 comparison, explicitly set:

```text
WINE_ROOT=<repo>/artifacts/wine-winehq-11/wine-winehq-11
```
