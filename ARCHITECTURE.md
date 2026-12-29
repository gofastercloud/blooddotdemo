# Architecture — Cutaway (`cutaway`)

`Cutaway` (`cutaway`) is a standalone, pure-Blood (`0.0.25`) multi-agent Product Demo studio CLI built around a **Shared Whiteboard** architecture (`.cutaway/whiteboard.db`). The legacy v0 single-binary 2.5D engine (legacy v0) is archived at git tag `archive/v0-legacy`.

For locked product requirements see [SPEC.md](SPEC.md). For security controls and risk analysis see [SECURITY.md](SECURITY.md) and [docs/THREAT_MODEL.md](docs/THREAT_MODEL.md).

## Dual-Toolchain Layered Architecture

```mermaid
flowchart TD
  Main["src/main.blood (CLI dispatch & provide Host)"]
  CLI["src/cli/{args,doctor}.blood (parser, demo.toml, host preflight)"]
  BoardSchema["src/board/schema.blood (WAL DDL, open_board_ro / open_board_rw)"]
  BoardStore["src/board/store.blood (single-writer MPSC actor + expected_rev CAS)"]
  BoardCAS["src/board/cas.blood (SHA-256 CAS, O_NOFOLLOW, film/ confine)"]
  BoardMCP["src/board/mcp_{server,stdio,tools,validate}.blood (cutaway mcp-board)"]
  Harness["src/harness/{driver,claude_driver,prompts}.blood (agy ACP planned)"]
  Media["src/media/{capture_ingest,fal_client,wav_mux}.blood"]
  Pipeline["Planned: src/pipeline/{orchestrator,verifier,runner}.blood"]
  WS023["Isolated Blood 0.0.23 Bloodshot WS (blood-0.0.23-f3fc22cb0)"]

  Main --> CLI
  Main --> BoardMCP
  BoardMCP --> BoardSchema
  BoardMCP --> BoardStore
  BoardMCP --> BoardCAS
  BoardMCP --> WS023
  Harness --> BoardCAS
  Harness --> BoardStore
  Pipeline -.-> Harness
  Pipeline -.-> Media
  Pipeline -.-> WS023
```

*Solid arrows* denote implemented module relationships on `main`; *dashed arrows* denote Wave 2–3 orchestration modules still to be wired (`build`, `preview`, and `render` currently fail closed with exit status `2` in `src/main.blood`).

## Key Architectural Decisions

1. **Dual-Toolchain Isolation ([ADR-001](docs/adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md)):**
   - The `cutaway` orchestrator compiles on **Blood `0.0.25`** using first-party packages (`bsqlite`, `toml`, `mcp`, `mcp.stdio`, `jsonrpc`, `http`).
   - Generated film packages (`film/*.blood`) and `bloodwright` capture scripts execute strictly inside the isolated **Blood `0.0.23`** Bloodshot workspace (`~/.cache/cutaway/bloodshot/.toolchain/blood-0.0.23-f3fc22cb0`).
   - `cutaway mcp-board` invokes `./scripts/bloodshot catalog` (`30 s` timeout) and `./scripts/bloodshot verify <slug>` (`120 s` timeout) as bounded subprocesses with `<= 8 KiB` per-stream output caps (`CMD_OUTPUT_MAX_BYTES = 8192`).
2. **RO/RW SQLite WAL Split ([ADR-001](docs/adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md)):**
   - Read paths (`board_get_lease`, `board_check_module`, commit preconditions) open `.cutaway/whiteboard.db` strictly read-only via `open_board_ro` (`bsqlite.Database.open`, `busy_timeout = 5000 ms`, never creating files or running migrations).
   - Write paths (`board_register_asset`, `board_commit_receipt`) submit `WriteCmd` messages through a bounded MPSC channel (`QUEUE_CAPACITY = 64`) drained by `open_board_rw` (`PRAGMA journal_mode = WAL`, `synchronous = NORMAL`, `foreign_keys = ON`, `busy_timeout = 5000 ms`).
   - Every slot mutation uses an optimistic compare-and-swap on `expected_rev` inside a `BEGIN IMMEDIATE` transaction; mismatches return `StaleRevision` without modifying state.
3. **Prefix-Stable `<= 8 KiB` 5-Field Receipts ([ADR-001](docs/adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md)):**
   - Downstream workers never receive upstream LLM chat logs. Both `board_get_lease` (`LEASE_CONTEXT_MAX_BYTES = 8192`) and `harness.prompts.build_prompt` (`PROMPT_MAX_BYTES = 8192`) exchange compact, single-line 5-field receipts in fixed key order: `shot_id`, `domain`, `artifact_sha256`, `metrics_json` (`<= 1024` bytes), and `verdict` (`Ready`, `Clean`, `ParamTuned`, `BounceSlot`).
   - Fixed key ordering and deterministic `ORDER BY ordinal ASC` / `ORDER BY receipt_id ASC` ordering preserve prompt-prefix stability for LLM KV-cache efficiency.
4. **`film/` Path & Slot-Domain Contracts:**
   - Every writable slot owns exactly one `film/`-relative path (`film/spec.blood`, `film/captures.blood`, `film/geo.blood`, `film/materials.blood`, `film/audio.blood`, `film/lighting.blood`, `film/main.blood`); read-only roles (Visual Critic) own `""`.
   - Paths must be relative, `/`-separated, free of `.`, `..`, backslashes, and empty segments, and carry an allowlisted extension (`.blood`, `.json`, `.toml`, `.md`).
   - The schema separates **slot pipeline stages** (`slots.domain`: `Spec`, `Capture`, `Geo`, `Materials`, `Audio`, `Lighting`, `Composite`, `Verify`) from **receipt parameter domains** (`receipts.domain` / `ParamDomain`: `Edit`, `Geo`, `Look`, `Audio`, `Camera`, `All`). See [SPEC.md §4.2 & §6](SPEC.md) for the canonical mapping table and current code alignment notes.
5. **Parameter-First Low-SPP Keyframe Workflow ([ADR-002](docs/adr/ADR-002-parameter-first-low-spp-keyframe-workflow.md)):**
   - Wave 1 Director (`skills/cutaway-director/SKILL.md`) selects the cheapest native Bloodshot mode per shot (`2D/2.5D` `Stage`, WebApp `Hero3DStaticScreen` + analytical `Stage.video_clipped`, or full `Scene3D` MetalRT).
   - Iteration follows a strict ladder: `./scripts/bloodshot verify` + CPU `--lint --json` (`0` defects) → CPU `--params` / `--pick` ray scout → low-SPP keyframe stills (`cutaway preview --mode keyframes --spp 8 --size 640x360`) + contact sheet → `FilmParams` `--set` / `--save-params` (`.cutaway/params.override.json`) → human-triggered `cutaway render` (`BLOODSHOT_SPP=64`, MetalRT + OIDN 2.5.1 + `bloodshot qa`).
   - Visual Critic bounces are capped at `MAX_BOUNCES = 2` before a slot transitions to `Failed`.

## Whiteboard MCP Server (`cutaway mcp-board`)

Exposed over newline-delimited `stdio` JSON-RPC via `pkg/mcp` + `pkg/mcp/stdio` + `pkg/jsonrpc` (server name `cutaway`, `src/board/mcp_stdio.blood`). Unsupported MCP requests (`resources/*`, `prompts/*`) return JSON-RPC `method not found`.

| Tool | Handle | Key Guards & Behaviour |
| :--- | :--- | :--- |
| `board_get_lease` | `open_board_ro` | Returns slot lease, `expected_rev`, `project_meta`, `shots`, and latest 5-field receipts per slot, capped at `8 KiB`. |
| `board_register_asset` | `open_board_rw` | Confines `local_path` inside project root, `lstat`s every component (refuses symlinks/non-regular files), reads via `O_NOFOLLOW` (`<= 256 MiB`), writes atomically into `.cutaway/cas/<sha256>.<ext>`, persists `cas_assets` row. |
| `board_bloodshot_catalog` | Process (`0.0.23`) | Validates `query` (`1..=200` bytes, no leading `-` or controls) and `limit` (`1..=100`); runs `./scripts/bloodshot catalog` with `30 s` timeout and `8 KiB` output cap. |
| `board_check_module` | `open_board_ro` + Process (`0.0.23`) | Validates `slot_id` and `demo_slug` (`1..=64` bytes, no leading `-`); runs `./scripts/bloodshot verify <slug>` with `120 s` timeout and `8 KiB` per-stream output caps. |
| `board_commit_receipt` | `open_board_ro` + `open_board_rw` | Validates fields, `metrics_json <= 1024` bytes, `owned_file` inside `film/`, registered `cas_assets` row + on-disk regular blob; atomically advances `rev`, `status`, and `bounce_count` inside `BEGIN IMMEDIATE`. |

## Module & Capability Boundaries

- Every `.blood` module targets `<= 450` non-blank LOC, cognitive complexity `<= 25`, explicit `needs { ... }` effects, and deterministic unit tests without wall-clock sleeps.
- Package capability ceiling in `package.blood`: `[.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler, .Stdio]`.
- Mechanical gates: `blood check`, `blood test`, and `bandage audit` must pass with 0 errors and 0 warnings.

## Related Documents

- [SPEC.md](SPEC.md) — Locked MVP v0.1 specification
- [SECURITY.md](SECURITY.md) — Security policy, boundaries, and vulnerability reporting
- [docs/THREAT_MODEL.md](docs/THREAT_MODEL.md) — STRIDE threat model and risk register
- [ADR-001](docs/adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md) — Dual-toolchain isolation & RO/RW WAL board
- [ADR-002](docs/adr/ADR-002-parameter-first-low-spp-keyframe-workflow.md) — Parameter-first low-SPP keyframe workflow
- [SDR-001](docs/sdr/SDR-001-acp-claude-confinement-and-cas-rollback.md) — ACP/Claude confinement & CAS rollback
- [SDR-002](docs/sdr/SDR-002-fal-ssrf-and-managed-capture-subprocesses.md) — Fal HTTPS host allowlist & managed `own_group` capture children
