# BDIH Wine Process Telemetry

BDIH runtimes can report the Wine server process table as lifecycle events.
This is a prefix-wide facility, not a HoYoPlay-specific hook. It covers Steam,
installers, updaters, ordinary applications, and games created in the same
prefix.

The shared patch is:

```text
patches/common/0001-server-bdih-process-telemetry.patch
```

It is applied to WineHQ 11.0, WineHQ 11.11, and CrossOver 26.1.0 before each
flavor's compatibility patches.

## Responsibility Boundary

```text
Wine server process table
  -> prefix-scoped FIFO
  -> BDIH WineProcessMonitor
  -> BottleExecutionManager
  -> profile/strategy classification and UI state
```

Wine reports process facts only. It does not decide whether an executable is a
launcher, updater, game, or Steam component, and it does not own launch or
termination policy. BDIH performs that interpretation so new applications and
user strategies do not require application-specific Wine patches.

## Capability Contract

The packaged manifest declares:

```json
{
  "capabilities": {
    "bdihProcessTelemetry": {
      "protocol": 1,
      "transport": "fifo",
      "activationEnvironment": "WINE_BDIH_PROCESS_TELEMETRY",
      "pipeEnvironment": "WINE_BDIH_PROCESS_PIPE"
    }
  }
}
```

BDIH activates telemetry only for a matching contract and sets:

```text
WINE_BDIH_PROCESS_TELEMETRY=1
WINE_BDIH_PROCESS_PIPE=/absolute/native/path/to/process-events.fifo
```

These are internal variables, not launcher settings. The first wineserver reads
them, so they must be present before a prefix session starts.

## Protocol

The current JSON Lines schema is `bdih.wine.process.v1`.

| Event | Meaning |
| --- | --- |
| `server_start` | Wineserver initialization completed. |
| `start` | A Windows process completed initialization. |
| `system` | A process became a Wine system process. |
| `exit` | The process's final thread exited. |
| `server_stop` | A normal wineserver shutdown is about to complete. |

Every event contains `serverPid` and a server-local `sequence`. Process events
also include the Wine PID, parent Wine PID, Unix PID, system-process flag,
start time, image path, command line, and working directory. If the Windows
environment contains `SteamAppId` or `SteamGameId`, the event includes
`steamAppId`. An `exit` event also includes the exit code.

On `server_start`, BDIH discards the previous server's process map. A temporary
count of zero non-system processes may only be a handoff gap, so it does not end
the prefix session. End the session on `server_stop` or confirmation from the
existing wineserver observer.

## Reliability And Privacy

The Wine server opens the FIFO with `O_WRONLY | O_NONBLOCK` for each event. If
there is no reader, the pipe is full, or a write fails, only that event is
dropped. Telemetry must never delay or fail process creation, process exit, or
the Wine server.

BDIH should create the FIFO with mode `0600`. Command lines may contain tokens,
paths, or user data. They may be used for in-process classification but must not
be copied into general logs. Do not log the raw payload of malformed JSON.

If the capability is absent or valid events do not arrive, BDIH falls back to
its existing prefix and wineserver observer.

WineHQ packages include `share/bdhi/helpers/hoyoplay-proxy.exe`, which uses
telemetry as its lifecycle source. CrossOver does not bundle this
HoYoPlay-specific helper by default.

## Rebuild

Telemetry uses the regular flavor build pipeline; there is no separate debug or
telemetry build wrapper.

```bash
./scripts/winehq-11.11/clean.sh
./scripts/winehq-11.11/build-all.sh
```

Repeat with the other flavor scripts as needed. The package step refreshes
`share/bdhi/launcher-options.json` and the artifact sidecar with the current
capability metadata.
