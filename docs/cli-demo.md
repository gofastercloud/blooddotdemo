# `cutaway demo` — Archived Legacy v0 Reference

> **Status: Archived (Legacy v0 — git tag `archive/v0-legacy`).**
> The `cutaway demo` subcommand described below belonged to the legacy single-binary 2.5D engine archived at `archive/v0-legacy`. It does **not** exist in Cutaway `0.1.0` (`src/cli/args.blood` accepts only `doctor`, `build`, `preview`, `render`, and `mcp-board`, and `examples/hero-launch.json` / `src/verify` are no longer in the repository).

For the live MVP v0.1 CLI and workflow on **Blood `0.0.28`**, see:

- [QUICKSTART.md](../QUICKSTART.md) — Current `doctor`, `build`, `preview`, `render`, and `mcp-board` guide
- [SPEC.md](../SPEC.md) — Locked MVP v0.1 technical specification
- [README.md](../README.md) — Project overview

## Historical Summary (Legacy v0)

In legacy v0 (`archive/v0-legacy`), `cutaway demo [--out <path>] [--preset <name>] [--force] [--json]` rendered a built-in 16:9 `hero-launch` showcase completely offline with procedural beat-synced Foley (`-14.0 LUFS` / `-1.0 dBTP`) and synced `.vtt`/`.srt` captions:

- **`--out <path>`:** Output video path (defaulted to `cutaway-launch.mp4`), rejecting empty, directory-only, control-character, and `..` traversal paths.
- **`--preset <name>`:** Delivery preset override (`master`, `web`, `social-9x16`, `prores`).
- **`--force`:** Permitted overwriting an existing target file.
- **`--json`:** Emitted structured `RenderTelemetry` JSON on stdout.

It ran a zero-render `src/verify` preflight before encoding, evaluated deterministic pure frames (`t_ns -> Frame`), and published artefacts atomically without clobbering existing targets unless `--force` was supplied.
