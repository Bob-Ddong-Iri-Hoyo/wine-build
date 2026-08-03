# Eternal Return On WineHQ 11.11

This page records a performance investigation, not a guaranteed regression or
release blocker. The captured behavior is separate from Steam CEF startup.

## Observation

Tests using the same prefix and a similar in-game scene produced this baseline:

| Runtime | Game CPU | wineserver CPU | Dominant server behavior |
| --- | --- | --- | --- |
| WineHQ 11.11 | about 230-260% | about 40% | High `set_timer` and `select` traffic. |
| WineHQ 11.0 comparison | about 230-245% | about 10% | `set_timer` did not appear among the top requests. |

The load was small in the Steam lobby and increased after entering a match.
`steamwebhelper.exe` was close to idle in the corresponding capture, and
disabling the Steam overlay did not remove the 11.11 wineserver load. The
current evidence therefore does not identify Steam CEF argument injection as
the cause.

## Captured Request Rates

The WineHQ 11.11 debug capture reported:

```text
heavy intervals: 56
average requests per 5 seconds: 335559
average requests per second: 67112

set_timer: 10246428 total, 54.53%, about 36594/s
select:     6153001 total, 32.74%, about 21975/s
```

The WineHQ 11.0 comparison reported:

```text
selected intervals after 120 seconds: 34
average requests per 5 seconds: 65462
average requests per second: 13092

select:            31.56%, about 4132/s
release_semaphore: about 1354/s
set_timer:         not present in the top list
```

These numbers came from temporary debug builds. Release sources and patches do
not contain request counters.

## Working Hypothesis

The strongest current candidate is this upstream Wine change:

```text
commit: f6c53a242aa58868ef8909f08ad919ecc3f78af6
title:  ntdll: Fix threadpool timer behavior on system time change.
author: Piotr Caban
date:   2026-02-05
```

The change is present after Wine 11.0 and changes threadpool timerqueue behavior
toward waitable timers. Eternal Return's timer pattern may therefore trigger
many more `NtSetTimer` requests on WineHQ 11.11. This remains a hypothesis; the
request-rate correlation is strong, but a controlled patch comparison is still
required to establish causality.

Current exclusions:

- The same behavior was observed with `WINEMSYNC=0`, so msync is not the leading
  cause.
- The Vulkan portability patch does not directly issue these server requests.
- No evidence currently connects HoYo patches to this game path.
- The Steam full3 patch changes webhelper command lines, not the game's
  threadpool timer implementation.

## User Impact

Frequent wineserver wakeups do not automatically imply frame drops. They may
support asynchronous callbacks, networking, or timer responsiveness. However,
on x86_64 Wine under Rosetta they can consume CPU, power, thermal headroom, and
scheduler time that would otherwise be available to render, audio, and game
threads.

Treat the issue as a CPU and thermal-headroom concern until matched frametime
data shows a gameplay regression.

## Measurement Protocol

Compare WineHQ 11.0 and 11.11 using:

- the same prefix snapshot or equivalent clean prefixes;
- the same Steam client state and helper policy;
- the same match type, map location, camera, and duration;
- average FPS, frametime distribution, 1% low, and 0.1% low;
- wineserver, game, and Steam helper CPU;
- thermal state and power behavior;
- server request statistics only in a separate debug build.

Do not leave request counters in a release build; per-request branches and
counter updates contaminate the measurement.

## Patch Policy

Do not revert the upstream timer change in a release merely because wineserver
CPU is higher. The change addresses timer correctness around system-time
changes and may affect every application.

A reasonable experiment order is:

1. Test whether identical repeated timer updates can be skipped safely.
2. Gate a narrower threadpool timerqueue optimization for comparison.
3. Use a full upstream revert only in a disposable comparison artifact.

Promote a change to the release patch set only after measurable frametime
improvement and regression tests across Steam and HoYoverse workloads.
