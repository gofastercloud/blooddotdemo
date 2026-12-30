# Architecture — Cutaway (`cutaway`)

`Cutaway` (`cutaway` `0.1.0`) is a standalone, pure-Blood (**`0.0.28`**) multi-agent Product Demo studio CLI built around a **Shared Whiteboard** architecture (`.cutaway/whiteboard.db`) for **Apple Silicon macOS 15+ (`arm64`, MetalRT + AVFoundation)**. The legacy v0 single-binary 2.5D engine is archived at git tag `archive/v0-legacy`.

For locked product requirements see [SPEC.md](SPEC.md). For security controls and risk analysis see [SECURITY.md](SECURITY.md) and [docs/THREAT_MODEL.md](docs/THREAT_MODEL.md).

## Dual-Toolchain Layered Architecture

```mermaid
flowchart TD
  Main["src/main.blood (CLI dispatch & provide Host/PoolTasks)"]
  CLI["src/cli/{args,config,doctor}.blood (parser, demo.toml, 11 host checks)"]
  Board["src/board/{schema,store,cas,seed,catalog_batch,mcp_catalog_cache,mcp_server,mcp_stdio,mcp_tools,mcp_validate}.blood"]
  Harness["src/harness/{driver,acp_driver,acp_transport,acp_critic,claude_driver,prompts}.blood"]
  Pipeline["src/pipeline/{bloodshot_path,orchestrator,orchestrator_part2,orchestrator_staging,orchestrator_verify,prelint,verifier,verifier_stage,runner,runner_preview,runner_render}.blood"]
  Telemetry["src/telemetry/telltale.blood (optional UDS metrics)"]
  Media["Staged (unwired) libs: src/media/{bloodcap_client,bloodsynth_client,capture_ingest,fal_client,wav_mux}.blood"]
  CamRig["Staged (unwired) lib: src/pipeline/camera_rig.blood"]
  WS023["Isolated Blood 0.0.23 Bloodshot WS (blood-0.0.23-f3fc22cb0)"]

  Main --> CLI
  Main --> Board
  Main --> Pipeline
  CLI -->|"doctor path/version resolvers"| Media
  Pipeline --> Harness
  Pipeline --> Board
  Pipeline --> Telemetry
  Pipeline --> WS023
  Board --> WS023
  Harness --> Board
  Pipeline -.-> Media
  Pipeline -.-> CamRig
```

*Solid arrows* denote **Shipped (wired)** runtime edges on `main`. *Dashed arrows* denote **Staged (unwired)** libraries that are implemented and unit-tested in `src/` but not yet invoked directly by `orchestrator.blood` during `cutaway build`.

## Key Architectural Decisions & Trade-Offs

| Decision | Choice & Rationale | Key Trade-Off |
| :--- | :--- | :--- |
| **Dual-Toolchain Isolation** ([ADR-001](docs/adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md)) | Orchestrator compiles on **Blood `0.0.28`** (`package.blood`); generated `film/*.blood` modules execute strictly via the isolated **Blood `0.0.23`** Bloodshot workspace (`blood-0.0.23-f3fc22cb0`). | Avoids forking upstream Bloodshot, at the cost of maintaining two toolchains and a subprocess verify/catalogue boundary. |
| **RO/RW SQLite WAL + MPSC Actor** ([ADR-001](docs/adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md)) | Read paths use `open_board_ro` (bounded `Busy` retry, `BOARD_OPEN_MAX_ATTEMPTS = 55`, `busy_timeout = 5000 ms`); writes funnel through `QUEUE_CAPACITY = 64` drained by `open_board_rw` (schema **v2**, `WAL`, `BEGIN IMMEDIATE`, `expected_rev` CAS). | Eliminates agent `SQLITE_BUSY` write races and silent clobbering, while requiring all access to go through `cutaway mcp-board`. |
| **Prefix-Stable `<= 8 KiB` 5-Field Receipts** ([ADR-001](docs/adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md)) | Downstream agents receive only single-line 5-field receipts (`shot_id`, `domain`, `artifact_sha256`, `metrics_json <= 1024 B`, `verdict`), never upstream chat logs; `LEASE_CONTEXT_MAX_BYTES = 8192`, `PROMPT_MAX_BYTES = 8192`. | Keeps prompt prefixes KV-cache friendly and limits cross-wave prompt injection, trading off rich free-form narrative context. |
| **Isolated Wave 2 Staging & CAS Rollback** ([SDR-001](docs/sdr/SDR-001-acp-claude-confinement-and-cas-rollback.md)) | Concurrent Wave 2 workers (`Capture`, `Geo`, `Materials`, `Audio`) run inside per-slot `.cutaway/stage/<slot_id>/` trees (`orchestrator_staging.blood`), committing only `owned_file` serially after join; pre/post `snapshot`/`confine` removes planted entries and restores out-of-scope edits. | Prevents parallel races without an OS container sandbox; relies on post-exit rollback for single-slot runs and still allows `Bash` in `claude -p`. |
| **Parameter-First Low-SPP Ladder** ([ADR-002](docs/adr/ADR-002-parameter-first-low-spp-keyframe-workflow.md)) | Static v5 `prelint.blood` → `bloodshot verify` + CPU `--lint --json` → low-SPP keyframes (`8 SPP`, `640x360`) + 5-point `--pick` → `FilmParams` overrides (`.cutaway/params.override.json`) → operator-only `cutaway render`. | Cuts autonomous iteration time sharply and protects operator GPUs; final MetalRT path tracing remains a manual command. |
| **Bloodsynth + Fal.ai Audio Split** | `--audio-backend auto` (default) uses offline **Bloodsynth** (`~/.local/bin/bloodsynth`) for music beds, transitions, Foley, and `BeatGrid`-synced UI SFX, reserving Fal/TTS for voiceover and `word_cues`; `wav_mux.float32_wav_to_pcm16` normalises stereo 48 kHz float32 WAVs to PCM16. | Cuts network reliance and cost for non-speech stems; requires Bloodsynth locally and live execution wiring in `orchestrator.blood` is still **Staged (unwired)**. |
| **Apple Silicon MetalRT + Moonshot Tuning** | `cutaway render` runs MetalRT + OIDN 2.5.1 + `--deep --agx` + native `AVAssetWriter` (`print`, `master`, `social-x`, `prores`), with `--temporal-merge 0..=4` (default `1`), `--ris-candidates` (`BLOODSHOT_RIS_CANDIDATES`), and mandatory `bloodshot qa --flicker --json`. | Targets hardware ray tracing and AVFoundation encoding cleanly on macOS 15+ `arm64`; non-macOS hosts can run unit tests but not live renders. |

## Whiteboard MCP Server (`cutaway mcp-board`)

Exposed over newline-delimited `stdio` JSON-RPC via `pkg/mcp` + `pkg/mcp/stdio` + `pkg/jsonrpc` (server name `cutaway`, version `0.1.0`, `src/board/mcp_stdio.blood`). Unsupported MCP requests (`resources/*`, `prompts/*`) return JSON-RPC `method not found`.

| Tool | Handle | Key Guards & Behaviour |
| :--- | :--- | :--- |
| `board_get_lease` | `open_board_ro` | Returns slot lease, `expected_rev`, `project_meta`, `shots`, and latest 5-field receipts per slot, capped at `8 KiB`. |
| `board_register_asset` | `open_board_rw` | Accepts project-relative paths (preferred, e.g. `film/materials.blood`) or absolute paths strictly inside `project_dir`/`work_dir`; `lstat`s every component, reads via `O_NOFOLLOW` (`<= 256 MiB`), writes atomically into `.cutaway/cas/<sha256>.<ext>`, persists `cas_assets` row (`BloodModule` added in schema **v2**). |
| `board_bloodshot_catalog` | Process (`0.0.23`) + Cache | Accepts single `query` or batched `queries` (max `CATALOG_BATCH_MAX = 16`, `CATALOG_DEFAULT_LIMIT = 10`, `CATALOG_LIMIT_MAX = 100`); `30 s` timeout, `8 KiB` output cap, fingerprint-keyed `1 h` TTL disk cache under `.cutaway/cache/bloodshot-catalog/` refusing symlinks (`mcp_catalog_cache.blood`). |
| `board_check_module` | `open_board_ro` + Process (`0.0.23`) | Validates `slot_id` and `demo_slug` (`1..=64` bytes, no leading `-`); runs `./scripts/bloodshot verify <slug>` with `120 s` timeout and `8 KiB` per-stream output caps; emits optional `cutaway_check_module_ms` to Telltale. |
| `board_commit_receipt` | `open_board_ro` + `open_board_rw` | Validates fields, `metrics_json <= 1024` bytes, `owned_file` inside `film/`, registered `cas_assets` row + on-disk regular blob; atomically advances `rev`, `status`, and `bounce_count` (`MAX_BOUNCES = 2`) inside `BEGIN IMMEDIATE`. |

## Bloodshot-Moonshot Tuning & Verification Pipeline

- **Static Pre-Lint (`src/pipeline/prelint.blood`):** Runs before `bloodshot verify`, checking for: (1) `Smoothstep`/`smootherstep`/`smoother(` easing, (2) default `roughness: 0.55`, (3) missing `CinemaGrade`/AgX in `film/main.blood`, (4) un-bevelled `Mesh3D.box`/`cube`, (5) double shutter tap (`SubSamples > 1` with `Scene3D`), (6) chromatic `dispersion` on liquid/blood materials, (7) `Mesh3D.obj` without `creased_normals`, and (8) non-zero `emission` without `emissive_map`.
- **Bloodshot Staging (`src/pipeline/verifier_stage.blood`):** Validates `demo_slug`, refuses symlinks and non-regular files, and atomically copies `project_dir/film/*.blood` into `<bloodshot_root>/src/examples/studies/<demo_slug>/` before Tier 1 `bloodshot verify`.
- **Prompt Cheatsheet (`src/harness/prompts.blood`):** Injects a compact Bloodshot `0.0.23` v5 cheatsheet into Wave 1–2 prompts (`<= PROMPT_MAX_BYTES = 8192`), covering `thin_thickness`, `Weathering`, `creased_normals`, `AirBox3D`, `s.silk`, `moving_instance_trs`, `SubSamples(1u8)`, `agx_ocio`, `anamorphic_stretch`, `diffraction`, `print_65mm`, `Ember3D`, `DbmArc`, `Discharge3D`, and `Trace3D { candidates, neighbours }` (ReSTIR DI).
- **Render Controls (`src/pipeline/runner_render.blood`):** Passes `--temporal-merge <0..=4>` (default `1`), optional `BLOODSHOT_RIS_CANDIDATES=<n>` via `--ris-candidates`, `--deep --agx`, `BLOODSHOT_SPP`, `BLOODSHOT_BOUNCES`, `BLOODSHOT_DENOISE`, and `BLOODSHOT_GPU_INFO=1`. Uses streaming merged output capture (so verbose exit-0 logs past `64 KiB` never fail) and `1 MiB` chunked streaming SHA-256.
- **Mandatory Post-Render QA:** Runs `./scripts/bloodshot qa <output> --flicker --json` (`<= 2.0` flashes/s, ceiling `3.0`/s; `-24.0..-12.0 LUFS`; `<= -1.0 dBTP`; `0` clipped samples) before atomically writing `.cutaway/render-receipt.json`.
- **Director Skill Path:** The local director skill currently sits at the pre-rename path [skills/bdd-director/SKILL.md](skills/bdd-director/SKILL.md); the capture skill sits at [skills/bloodcap-capture/SKILL.md](skills/bloodcap-capture/SKILL.md).

## Control & Subsystem Status: Shipped (wired) vs Staged (unwired)

| Subsystem / Control | Status | Live Location / Notes |
| :--- | :--- | :--- |
| CLI dispatch (`doctor`, `build`, `preview`, `render`, `mcp-board`) | **Shipped (wired)** | `src/main.blood`, `src/cli/{args,config}.blood` |
| Host preflight (`doctor`, 11 checks incl. Bloodsynth) | **Shipped (wired)** | `src/cli/doctor.blood` |
| Whiteboard schema v2, MPSC store, CAS, seed, MCP server & catalogue cache | **Shipped (wired)** | `src/board/*.blood` |
| 4-wave orchestrator, Wave 2 isolated staging & plain stderr progress | **Shipped (wired)** | `src/pipeline/orchestrator*.blood` (no `pkg/tui`) |
| `owned_files` CAS snapshot/rollback, `claude -p` & `agy acp` confinement | **Shipped (wired)** | `src/harness/*.blood` (`run_acp_slot` wired; `run_acp_worker` wrapper unwired) |
| Static v5 pre-lint, `verifier_stage`, Tier 1/2/3 verification, preview, render & QA | **Shipped (wired)** | `src/pipeline/{prelint,verifier,verifier_stage,runner*}.blood` |
| Optional Telltale UDS telemetry (`cutaway_*`, silent no-op) | **Shipped (wired)** | `src/telemetry/telltale.blood` |
| `--audio-backend` CLI/`demo.toml` parsing & `Role.Audio` prompt directive | **Shipped (wired)** | `src/cli/{args,config}.blood`, `src/pipeline/orchestrator_part2.blood` *(Wave 2 staged path uses base prompt)* |
| `bloodsynth_client` synthesis calls (`sound_list/sheet/measure`, `place_cue`) | **Staged (unwired)** | `src/media/bloodsynth_client.blood` *(path/version probe wired in `doctor.blood`)* |
| `fal_client` HTTPS queue & URL allowlist / `wav_mux` float32→PCM16 | **Staged (unwired)** | `src/media/{fal_client,wav_mux}.blood` *(unit-tested only)* |
| `bloodcap_client` MCP stdio client | **Staged (unwired)** | `src/media/bloodcap_client.blood` *(path resolver wired in `doctor.blood`)* |
| `capture_ingest` `own_group` dev-server & ProRes/AVFoundation ingest | **Staged (unwired)** | `src/media/capture_ingest.blood` *(unit-tested only)* |
| `camera_rig` analytical spring-damped 3D rig helpers | **Staged (unwired)** | `src/pipeline/camera_rig.blood` *(unit-tested only)* |
| `--cdp-url`, `--storage-state`, `--draft-audio`, `[project].start_cmd` | **Staged (parsed only)** | Parsed in `src/cli/{args,config}.blood`; loopback check (`TM-12`) not yet implemented |

## Module & Capability Boundaries

- Target `<= 450` non-blank LOC per `.blood` module (hard ceiling `<= 600` production, `<= 800` tests with zero `pub` items), cognitive complexity `<= 25` (`bandage.toml`), explicit `needs { ... }` effects, and deterministic unit tests without wall-clock sleeps.
- Package capability ceiling in `package.blood`: `[.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler, .Stdio]` with deps `bsqlite`, `toml`, `mcp`, `mcp.stdio`, `jsonrpc`, `http`.
- Mechanical gates: `blood check`, `blood test`, and `bandage audit` must pass with 0 errors and 0 warnings.

## Related Documents

- [SPEC.md](SPEC.md) — Locked MVP v0.1 specification
- [QUICKSTART.md](QUICKSTART.md) — Setup, CLI flags, Bloodsynth, and moonshot render tuning
- [SECURITY.md](SECURITY.md) — Security policy, boundaries, and vulnerability reporting
- [docs/THREAT_MODEL.md](docs/THREAT_MODEL.md) — STRIDE threat model and risk register
- [ADR-001](docs/adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md) — Dual-toolchain isolation & RO/RW WAL board
- [ADR-002](docs/adr/ADR-002-parameter-first-low-spp-keyframe-workflow.md) — Parameter-first low-SPP keyframe workflow
- [SDR-001](docs/sdr/SDR-001-acp-claude-confinement-and-cas-rollback.md) — ACP/Claude confinement & CAS rollback
- [SDR-002](docs/sdr/SDR-002-fal-ssrf-and-managed-capture-subprocesses.md) — Fal HTTPS host allowlist & managed `own_group` capture subprocesses
- [benchmarks/RESULTS.md](benchmarks/RESULTS.md) — Pipeline budgets and historical audit snapshot
