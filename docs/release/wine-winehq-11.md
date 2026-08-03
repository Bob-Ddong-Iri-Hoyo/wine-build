# wine-winehq-11

WineHQ 11.0 based macOS Wine runtime for BDIH Launcher.

This build carries the Stable.app-style Steam CEF helper baseline. The patched
`kernelbase` process creation path appends:

```text
--no-sandbox --in-process-gpu --disable-gpu
```

to `steamwebhelper.exe` helper processes while leaving `steam.exe`, crashpad, and
host-resolver helper processes alone. This keeps Steam UI startup usable without
forcing the ANGLE/SwiftShader arguments that caused regressions in our WineHQ
builds.

The build also includes DWProton `steam.exe`/`lsteamclient` integration,
CrossOver-style macOS msync, winemac D3DMetal/DXMT hooks, MoltenVK portability
enumeration, macOS IME routing, and the current HoYoPlay child-routing backend.
DXMT runtime files are intentionally not bundled by default so they can be
updated or injected separately.

WineHQ 11.0 needs two extra compatibility backports compared with WineHQ 11.11:
the `makedep` C++ Unix-object path for DWProton `lsteamclient`, and a libc++
`wcsncpy` guard matching newer Wine behavior.

## What's New

- Added native process lifecycle reporting for more reliable installer,
  launcher, updater, and game handoff detection in BDIH Launcher.
- Added the HoYoPlay launch proxy used by BDIH to track separately routed
  HoYoverse game sessions and prevent duplicate launches.

## Availability

- **Verified On**
  - Eternal Return
  - Steam Client
- **Experimental / Backend**
  - HoYoPlay / HoYoverse child routing
  - Genshin / Star Rail / ZZZ dual-prefix launch supervision
