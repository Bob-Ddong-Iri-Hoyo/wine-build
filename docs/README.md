# Documentation

This directory contains the maintained documentation for the Wine runtimes
built by this repository. Run commands from the repository root unless a page
explicitly says otherwise.

## Start Here

| Topic | Document |
| --- | --- |
| Build, clean, package, and artifact layout | [`build/README.md`](build/README.md) |
| Licensing and public release compliance | [`build/licensing.md`](build/licensing.md) |
| Launcher option manifests and capabilities | [`build/launcher-metadata.md`](build/launcher-metadata.md) |
| Wine process telemetry protocol | [`build/process-telemetry.md`](build/process-telemetry.md) |
| WineHQ 11.0 runtime | [`wine11/README.md`](wine11/README.md) |
| WineHQ 11.11 runtime | [`wine11.11/README.md`](wine11.11/README.md) |
| CrossOver 26.1.0 runtime | [`crossover-26.1.0/README.md`](crossover-26.1.0/README.md) |
| GitHub release body templates | [`release/README.md`](release/README.md) |

## Document Roles

- `README.md` files are concise indexes and state the supported baseline.
- `env.md` files are environment-variable references.
- `patches.md` files describe source inputs, patch order, and reproducibility.
- `steam.md` files document Steam-specific behavior and troubleshooting.
- `hoyoplay.md` files describe launcher integration and dual-prefix routing.
- `hoyo.md` files record game-runtime requirements and compatibility findings.
- `eternal-return.md` files contain performance observations, not guaranteed
  performance targets.

Generated directories such as `sources/`, `.cache/`, `toolchains/`, and
`artifacts/` are not documentation sources of truth. When a command or path in
these pages disagrees with a tracked script, the tracked script wins.
