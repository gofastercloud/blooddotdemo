# Architecture Decision Records — Index

**Project:** Cutaway (`cutaway`)
**Updated:** 30 December 2026
**Related:** [SPEC.md](../../SPEC.md) | [ARCHITECTURE.md](../../ARCHITECTURE.md) | [THREAT_MODEL.md](../THREAT_MODEL.md) | [SDR Index](../sdr/INDEX.md) | [Benchmark Results](../../benchmarks/RESULTS.md)

| ID | Title | Status | Date | Current Notes |
| :--- | :--- | :--- | :--- | :--- |
| [ADR-001](ADR-001-dual-toolchain-and-ro-rw-wal-board.md) | Dual-Toolchain Isolation and RO/RW SQLite WAL Whiteboard | Accepted | 29 December 2026 | `package.blood` now targets **Blood `0.0.26`** (the ADR body still cites `0.0.25` from initial authoring); `owned_file_of` in `src/harness/prompts.blood` is now aligned to `film/`-prefixed paths and `src/board/seed.blood` seeds the 8 canonical slots. |
| [ADR-002](ADR-002-parameter-first-low-spp-keyframe-workflow.md) | Parameter-First Low-SPP Keyframe Iteration Workflow | Accepted | 29 December 2026 | `src/cli/args.blood` and `src/pipeline/runner_preview.blood` now support `--mode interactive\|keyframes\|draft\|sheet`, `--spp`, and `--size` (superseding the ADR's follow-up note). The director skill currently sits at the pre-rename path `skills/bdd-director/SKILL.md`. |

## Naming & Legacy Reference Status

At commit `b6fd3c0`, a repository sweep across non-`.git` / non-`.blood` files records the following residual naming status (this index intentionally avoids claiming zero legacy references while internal identifiers remain):

| Token | Public Docs / Config | `src/` & `tests/` | Status & Notes |
| :--- | :--- | :--- | :--- |
| `blooddotdemo` | `0` lines | `0` lines | Absent from tracked workspace files. |
| `bsq` / `bsq.*` | `11` lines (2 files) | `0` lines | Retained intentionally for the repository attestation guard schema (`.bsq/attestation-keys.pub`, `.github/workflows/bsq-issue-guard.yml`). |
| `bdd` / `bdd.*` | `4` lines (4 files) | `354` lines (50 files) | Active internal pre-rename Blood namespace (`package.blood:5` `entry: "bdd.main"`, `src/` 341 lines across 45 files, `tests/` 13 lines across 5 files), plus `.gitignore:6` (`.bdd/`), `SECURITY.md:16`, `skills/bloodcap-capture/SKILL.md:21`, and directory name `skills/bdd-director/`. [SDR-001](../sdr/SDR-001-acp-claude-confinement-and-cas-rollback.md) prose has been cleaned to cite symbol names (`snapshot`, `confine`) with a pre-rename namespace note. |

See [benchmarks/RESULTS.md](../../benchmarks/RESULTS.md) for the full audit breakdown and pipeline budget summary.
