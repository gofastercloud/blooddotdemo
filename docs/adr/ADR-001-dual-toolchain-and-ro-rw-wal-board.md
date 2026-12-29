# ADR-001: Dual-Toolchain Isolation and RO/RW SQLite WAL Whiteboard

**Status:** Accepted
**Date:** 29 December 2026
**Deciders:** `cutaway` maintainers
**Related:** [SPEC.md §3.1, §4, §6](../../SPEC.md) | [ARCHITECTURE.md](../../ARCHITECTURE.md) | [SDR-001](../sdr/SDR-001-acp-claude-confinement-and-cas-rollback.md)

## Context

`Cutaway` (`cutaway`) is built with Jugular on **Blood `0.0.25`**, while its upstream rendering and capture engines — `anomalyco/bloodshot` (`v0.1.1`) and `collective-sw/bloodwright` (`v0.1.1`) — pin **Blood `0.0.23`** (`scripts/BLOOD_SHA = f3fc22cb0beab5bef698feaf274a7d472deb61af`).

At the same time, Wave 2 runs up to four specialist coding agents (`Capture`, `Geo`, `Materials`, `Audio`) in parallel against a single project whiteboard (`.cutaway/whiteboard.db`). Allowing multiple agents to open SQLite directly, mix compiler toolchains, or pass raw upstream LLM transcripts between waves introduces version skew, SQLite lock contention, silent clobbering, and unbounded prompt growth.

## Decision

1. **Dual-Toolchain Isolation (`0.0.25` Orchestrator vs `0.0.23` Bloodshot Workspace):**
   - `cutaway` compiles strictly on **Blood `0.0.25`**.
   - All generated film modules (`film/*.blood`) and `bloodwright` capture scripts compile and execute strictly inside the isolated **Blood `0.0.23`** Bloodshot workspace (`~/.cache/cutaway/bloodshot/.toolchain/blood-0.0.23-f3fc22cb0`).
   - `cutaway mcp-board` exposes `./scripts/bloodshot catalog` (`30 s` timeout) and `./scripts/bloodshot verify <slug>` (`120 s` timeout) as validated subprocesses (`std.sys.argv_command`, no leading `-` or control bytes) with hard `<= 8 KiB` (`CMD_OUTPUT_MAX_BYTES = 8192`) per-stream output caps.

2. **RO/RW SQLite WAL Split & Single-Writer CAS:**
   - Agents never touch `.cutaway/whiteboard.db` directly; all access routes through `cutaway mcp-board` over `stdio`.
   - Read-only MCP paths (`board_get_lease`, `board_check_module`, commit preconditions) open the database via `open_board_ro` (`bsqlite.Database.open`, `busy_timeout = 5000 ms`, never creating directories/files or running migrations).
   - Write paths (`board_register_asset`, `board_commit_receipt`) submit `WriteCmd` messages into a bounded MPSC channel (`QUEUE_CAPACITY = 64`, returning `BoardError.Backpressure` when full) drained by `open_board_rw` (`WAL`, `synchronous = NORMAL`, `foreign_keys = ON`, `busy_timeout = 5000 ms`).
   - Every receipt commit executes inside `BEGIN IMMEDIATE` with optimistic compare-and-swap on `slots.rev = expected_rev`; mismatches return `StaleRevision` without mutating rows.

3. **Prefix-Stable `<= 8 KiB` 5-Field Receipts:**
   - Inter-agent handoffs carry only compact, single-line 5-field JSON receipts in canonical key order: `shot_id`, `domain`, `artifact_sha256`, `metrics_json` (`<= 1024` bytes), and `verdict` (`Ready`, `Clean`, `ParamTuned`, `BounceSlot`).
   - `board_get_lease` caps its combined context at `8192` bytes (`LEASE_CONTEXT_MAX_BYTES`), and `harness.prompts.build_prompt` caps full worker prompts at `8192` bytes (`PROMPT_MAX_BYTES`).
   - Deterministic SQL ordering (`ORDER BY ordinal ASC` for `shots`, `ORDER BY receipt_id ASC` for latest receipts per slot) preserves prompt-prefix stability across iterations.

4. **`film/` Path & Two-Tier Domain Contract:**
   - Every writable slot owns exactly one `film/`-relative path (`film/spec.blood`, `film/captures.blood`, `film/geo.blood`, `film/materials.blood`, `film/audio.blood`, `film/lighting.blood`, `film/main.blood`); read-only roles own `""`.
   - Slot pipeline stages (`slots.domain`: `Spec`, `Capture`, `Geo`, `Materials`, `Audio`, `Lighting`, `Composite`, `Verify`) are explicitly mapped to receipt `ParamDomain` values (`Edit`, `Geo`, `Look`, `Audio`, `Camera`, `All`) in `SPEC.md §6`.

## Alternatives Considered

- **Force `bloodshot`/`bloodwright` onto Blood `0.0.25` locally:** Rejected; forks upstream dependencies and breaks reproducibility before upstream merges `0.0.25`.
- **Direct SQLite access by agents with advisory locks:** Rejected; bypasses `expected_rev` CAS, `cas_assets` verification, and RO/RW isolation, and risks `SQLITE_BUSY` failures or corrupt writes.
- **Forward full upstream agent transcripts:** Rejected; explodes token cost, leaks prompt-injection payloads across waves, and defeats KV-cache prefix reuse.

## Consequences

- **Positive:** Zero toolchain skew; zero `SQLITE_BUSY` write races inside `cutaway`; bounded, cache-friendly context handoffs; fail-closed compiler/catalogue subprocess calls.
- **Negative / Follow-up:** Requires `cutaway doctor` to verify both host toolchains (`blood-0.0.23-f3fc22cb0` present alongside `0.0.25` build); `src/harness/prompts.blood` (`owned_file_of`) must be aligned to `film/`-prefixed paths and `slots.domain` → `ParamDomain` mapping made explicit when wiring the orchestrator.

## Implementation References

- `src/board/schema.blood` (`open_board_ro`, `open_board_rw`, `ddl_statements`)
- `src/board/store.blood` (`submit`, `drain`, `commit_receipt`, `next_slot_state`, `QUEUE_CAPACITY`, `METRICS_MAX_BYTES`, `MAX_BOUNCES`)
- `src/board/mcp_tools.blood` (`get_lease`, `check_module`, `bloodshot_catalog`, `tool_commit_receipt`)
- `src/board/mcp_validate.blood` (`CMD_OUTPUT_MAX_BYTES`, `LEASE_CONTEXT_MAX_BYTES`, `CATALOG_TIMEOUT_NS`, `VERIFY_TIMEOUT_NS`)
- `src/cli/doctor.blood` (`BLOODSHOT_TOOLCHAIN_DIR = "blood-0.0.23-f3fc22cb0"`)
