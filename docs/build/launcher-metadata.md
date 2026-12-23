# BDIH Launcher Metadata

The files named `metadata/bdhi-launcher-options*.json` describe runtime
capabilities and supported launch options. BDIH should prefer the manifest
inside an unpacked Wine runtime. A release browser can read the sidecar JSON
before downloading or extracting the archive.

## Manifest Files

| File | Runtime family | Option groups | Process telemetry | HoYoPlay proxy |
| --- | --- | --- | --- | --- |
| `bdhi-launcher-options.crossover-26.1.0.json` | `crossover-26.1.0` | macOS, core, wrapper, Steam, DXMT | v1 FIFO | no |
| `bdhi-launcher-options.crossover-26.1.0-v2.json` | `crossover-26.1.0` | macOS (including notch), core, wrapper, Steam, DXMT | v1 FIFO | no |
| `bdhi-launcher-options.winehq-11.json` | `winehq-11` | macOS, core, wrapper, Steam, DXMT, HoYo, dual-prefix | v1 FIFO | packaged v1 helper |
| `bdhi-launcher-options.winehq-11.11.json` | `winehq-11.11` | macOS, core, wrapper, Steam, DXMT, HoYo, dual-prefix | v1 FIFO | packaged v1 helper |
| `bdhi-launcher-options.json` | WineHQ fallback | common WineHQ baseline | v1 FIFO | packaged v1 helper |

The package step copies the selected manifest to:

```text
<WINE_ROOT>/share/bdhi/launcher-options.json
artifacts/wine-$BUILD_NAME/wine-$BUILD_NAME.json
```

Selection order:

```text
BDHI_LAUNCHER_OPTIONS_FILE
metadata/bdhi-launcher-options.$BUILD_NAME.json
metadata/bdhi-launcher-options.$PATCH_SET.json
metadata/bdhi-launcher-options.json
```

## Capabilities

`capabilities` is an internal contract between BDIH and a packaged runtime. It
is not a user-configurable launch option and must not appear in
`groups[].options` or in the settings UI.

All maintained runtimes currently advertise this process telemetry contract:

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

BDIH should set the two named environment variables only when the capability
matches exactly. WineHQ packages also advertise the HoYoPlay proxy:

```json
{
  "hoyoPlayProxy": {
    "protocol": 1,
    "relativePath": "share/bdhi/helpers/hoyoplay-proxy.exe",
    "requiresProcessTelemetry": true
  }
}
```

Enable proxy routing only when the telemetry and proxy capabilities are valid
and the helper exists. A declared but missing helper means the runtime package
is incomplete and launch should fail with a clear error.

Editing a repository manifest does not update an existing artifact. Run the
package step again to refresh both the runtime-local manifest and its sidecar.

## Option Fields

`owner` identifies the component that consumes or implements an option.

| Owner | Meaning |
| --- | --- |
| `wine` | Read by unpatched Wine behavior. |
| `wine-mac-driver` | Stored as a Wine Mac Driver registry value. |
| `wine-patch` | Read by a local Wine patch. |
| `wrapper` | Read by the packaged `bin/wine` wrapper before execution. |
| `macos` | Read by macOS or a native framework used by the process. |
| `dxmt` | Read by the DXMT runtime. |
| `profile-script` | Read by BDIH or a launch profile and translated into process setup. |

`scope` identifies where a value has effect.

| Scope | Meaning |
| --- | --- |
| `process` | Applies to the launched process tree through its environment. |
| `prefix` | Affects the live prefix or wineserver session. |
| `launcher` | Applies to launcher-side setup, such as the HoYoPlay prefix. |
| `game` | Applies to the separately launched game profile or prefix. |

`restartWineserver` is a safety hint. If it is true and the value changes for a
live prefix, restart that prefix's wineserver before continuing. `WINEMSYNC` is
the main example.

`unsetBehavior` documents behavior that differs from simply applying a default.
The launcher should preserve an unset value when the manifest says that unset
has semantic meaning.

## Launcher Rules

- Ignore unknown top-level fields, groups, and options for forward
  compatibility.
- Use the declared type, default, enum values, and `unsetBehavior`; do not infer
  them from environment-variable names.
- Use `owner` for presentation and diagnostics, not as an authorization gate.
- Use `scope` and `restartWineserver` to decide whether a live update is safe.
- Prefer artifact-local metadata over repository fallback metadata.
- Keep internal capabilities out of the user-facing option list.
- Add `metadata/bdhi-launcher-options.$BUILD_NAME.json` for a new flavor unless
  it intentionally shares a patch-set manifest.

The process event schema, privacy rules, and fallback behavior are documented
in [`process-telemetry.md`](process-telemetry.md).
