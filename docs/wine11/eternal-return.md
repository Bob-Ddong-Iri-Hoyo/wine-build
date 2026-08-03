# Eternal Return On WineHQ 11.0

WineHQ 11.0 is the comparison baseline for the elevated wineserver timer
traffic observed on WineHQ 11.11.

## Observation

Tests using the same prefix and a similar in-game scene produced:

| Runtime | Game CPU | wineserver CPU | Dominant server behavior |
| --- | --- | --- | --- |
| WineHQ 11.0 | about 230-245% | about 10% | `set_timer` did not appear among the top requests. |
| WineHQ 11.11 | about 230-260% | about 40% | High `set_timer` and `select` traffic. |

The difference appeared after entering a match rather than in the Steam lobby.
This is why the Steam CEF baseline and in-game wineserver timer behavior are
tracked as separate issues.

The 11.0 debug capture reported approximately 13,092 server requests per second,
with `select` at about 4,132/s. The comparable 11.11 capture reported about
67,112 requests per second, including `set_timer` at about 36,594/s.

These values came from temporary instrumentation. The release patch set does
not include `server/request.c` counters.

## Interpretation

WineHQ 11.0 predates the upstream threadpool timerqueue change currently under
investigation:

```text
f6c53a242aa58868ef8909f08ad919ecc3f78af6
ntdll: Fix threadpool timer behavior on system time change.
```

That makes 11.0 a useful control, but it does not by itself prove the upstream
change is the root cause. The current evidence also does not identify the Steam
full3 patch, Vulkan portability support, msync, or HoYo compatibility patches as
the direct source of the request-rate difference.

Lower wineserver CPU gives WineHQ 11.0 more thermal and scheduling headroom.
Whether that produces better gameplay must be established with frametime, 1%
low, 0.1% low, input response, and thermal measurements rather than average FPS
alone.

## Launch Baseline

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

Keep the prefix state, Steam state, and in-game scene equivalent when comparing
against WineHQ 11.11.
