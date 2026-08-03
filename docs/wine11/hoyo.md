# HoYoverse Runtime Notes On WineHQ 11.0

WineHQ 11.0 is a comparison and fallback runtime for the same HoYoPlay backend
used by WineHQ 11.11. The architecture is documented in
[`hoyoplay.md`](hoyoplay.md); this page records the game-facing baseline.

## Shared Direction

The maintained launch model uses separate prefixes:

```text
HoYoPlay in launcher prefix
  -> route event from patched kernelbase
  -> cancel original game child in log-only mode
  -> BDIH launches the real game in a game-specific prefix
```

This keeps launcher login and update state separate from DXMT, media,
HoYoProtect, msync, and game process state.

## Runtime Payload

- DXMT remains external by default and must be installed consistently in the
  selected Wine root and game prefix.
- GStreamer is bundled by default for games that require media playback.
- DWProton `steam.exe` and `lsteamclient` are packaged under
  `share/protonextras`.
- HoYoProtect service and device compatibility is included in the patch set.
- The HoYoPlay proxy and process telemetry capabilities are included in WineHQ
  packages.

WineHQ 11.0 needs the host-C++ `makedep` and libc++ `wcsncpy` backports to build
DWProton `lsteamclient`. These are build-only differences from WineHQ 11.11.

## Game Profiles

| Game | Direction | Notes |
| --- | --- | --- |
| ZZZ | Launch through `C:\windows\system32\steam.exe` in a separate game prefix. | Primary working prototype; avoid Steam environment synthesis. |
| Star Rail | Route into a separate prefix and launch through Jadeite. | Experimental; GStreamer/H.264 and HoYoProtect setup may be required. |
| Genshin / YuanShen | Preserve routed arguments and launch from a separate prefix. | Experimental; configured cloud arguments must be appended only once. |

The ZZZ prototype used launcher msync off and game msync on. A game prefix with
msync off was associated with `[1105,0,0]` failures. Treat this as a profile
finding and restart both wineserver sessions before changing msync.

Genshin has no built-in default argument string. Set
`WINE_HOYO_GENSHIN_ARGS` explicitly when the profile requires:

```text
-platform_type CLOUD_THIRD_PARTY_PC -is_cloud 1
```

The process-local timeout and disconnect workarounds are opt-in. They do not
modify macOS network state and should be enabled only by a verified game
profile.

## Troubleshooting

- Error 995 is expected only after log-only routing emitted a valid matching
  event.
- `[1105,0,0]` warrants checking prefix separation, msync, the DWProton pair,
  and accidental `WINE_HOYO_SET_STEAM_ENV=1`.
- An msync Mach bootstrap lookup error warrants stopping both prefixes and
  restarting them with stable per-prefix msync values.
- Missing PyGObject is not automatically a media failure; diagnose GStreamer
  through the native plugin scanner and registry cache.
- `Failed to set Metal cache path` indicates fallback to the system cache, not
  necessarily failed Metal initialization.

Use the WineHQ 11.0 runtime explicitly for comparisons:

```text
artifacts/wine-winehq-11/wine-winehq-11
```
