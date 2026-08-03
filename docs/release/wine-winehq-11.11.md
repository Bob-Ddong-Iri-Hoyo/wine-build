# wine-winehq-11.11

WineHQ 11.11 based macOS Wine runtime for BDIH Launcher.

This is the current WineHQ runtime line. It carries the Stable.app-style Steam
CEF helper baseline. The patched `kernelbase` process creation path appends:

```text
--no-sandbox --in-process-gpu --disable-gpu
```

to `steamwebhelper.exe` helper processes while leaving `steam.exe`, crashpad, and
host-resolver helper processes alone. Renderer and utility webhelper children
also receive the same baseline, matching the Steam behavior that avoided the
CEF/wineserver CPU churn seen with GPU-enabled helper defaults.

The build includes DWProton `steam.exe`/`lsteamclient` integration,
CrossOver-style macOS msync, winemac D3DMetal/DXMT hooks, MoltenVK portability
enumeration, macOS IME routing, Steam error-reporter crash guards, and the
current HoYoPlay child-routing backend. HoYoProtect service/device stubs,
Genshin launch argument injection, and HoYo network gates are included for the
launcher-supervised HoYoverse path.

DXMT runtime files are intentionally not bundled by default so they can be
updated or injected separately. The packaged wrapper exposes bundled Vulkan only
when `WINE_ENABLE_BUNDLED_VULKAN=1` is set.

## What's New

- Added native process lifecycle reporting for more reliable installer,
  launcher, updater, Steam game, HoYoverse game, and regular application state
  tracking in BDIH Launcher.
- Added the HoYoPlay launch proxy used by BDIH to track separately routed game
  sessions and prevent duplicate launches.
- Improved HoYoPlay self-update handling so updater payload identifiers are not
  mistaken for an actual game executable launch.

## Availability

- **Verified On**
  - Eternal Return
  - Steam Client
- **Experimental / Backend**
  - HoYoPlay / HoYoverse child routing
  - Genshin / Star Rail / ZZZ dual-prefix launch supervision
