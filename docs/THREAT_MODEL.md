# Threat Model — Cutaway (`cutaway`) v0.1

**Status:** Active (MVP v0.1 — Reconciled against live `src/` and Blood `0.0.28`)
**Date:** 29 December 2026 (updated 31 December 2026)
**Methodology:** STRIDE across trust boundaries
**Related Docs:** [SPEC.md](../SPEC.md) | [ARCHITECTURE.md](../ARCHITECTURE.md) | [SECURITY.md](../SECURITY.md) | [ADR Index](adr/INDEX.md) | [SDR Index](sdr/INDEX.md) | [Benchmark Results](../benchmarks/RESULTS.md) | [ADR-001](adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md) | [ADR-002](adr/ADR-002-parameter-first-low-spp-keyframe-workflow.md) | [SDR-001](sdr/SDR-001-acp-claude-confinement-and-cas-rollback.md) | [SDR-002](sdr/SDR-002-fal-ssrf-and-managed-capture-subprocesses.md)

## 1. Scope & Assets

`cutaway` (`0.1.0`, **Blood `0.0.28`**) orchestrates semi-trusted coding agents (`agy acp`, `claude -p`), an isolated **Blood `0.0.23`** Bloodshot toolchain on **Apple Silicon macOS 15+ (`arm64`, MetalRT + AVFoundation)**, and optional local/remote media helpers (`ahmedh01/bloodcap` MCP, offline **Bloodsynth**, optional local dev servers via `[project].start_cmd`, and optional HTTPS audio synthesis via `fal.ai`).

**Protected Assets:**
1. **Host filesystem & operator credentials** (home directory, SSH/cloud keys, `$FAL_KEY`, `.cutaway/auth.json`).
2. **Project integrity** (`film/*.blood` modules outside a worker's lease, `.cutaway/whiteboard.db`, `.cutaway/cas/` immutable blobs, `.cutaway/cache/bloodshot-catalog/`).
3. **Deterministic build & render integrity** (pinned `blood-0.0.23-f3fc22cb0` toolchain, SHA-256 receipts, QA metrics).
4. **Network & loopback boundary** (internal services, cloud metadata endpoints, developer Chrome CDP port, optional local Telltale UDS socket).
5. **Host compute & availability** (preventing orphan capture/dev-server subprocesses, OOM/disk-fill blobs, runaway compiles or MetalRT renders).

## 2. Trust Boundaries

```mermaid
flowchart LR
  Op["Operator CLI / demo.toml"] -->|"TB1: CLI args & config"| Orch["cutaway Orchestrator (Blood 0.0.28)"]
  Orch -->|"TB2: stdio JSON-RPC / ACP"| Agent["Worker Agent (agy / claude -p)"]
  Agent -->|"TB3: cutaway mcp-board stdio"| MCP["Whiteboard MCP Gate"]
  MCP -->|"open_board_ro / open_board_rw"| DB[(".cutaway/whiteboard.db + cas/ + cache/")]
  MCP -->|"TB4: timeout + 8 KiB cap"| WS023["Blood 0.0.23 ./scripts/bloodshot"]
  Orch -.->|"TB5 (Staged): own_group lifecycle"| Cap["start-cmd / bloodcap mcp / ffmpeg"]
  Orch -.->|"TB5b (Staged): direct argv"| Synth["Bloodsynth ~/.local/bin/bloodsynth"]
  Cap -.->|"TB6: HTTP / loopback CDP"| WebApp["Target WebApp (--url / --cdp-url)"]
  Orch -.->|"TB7 (Staged): HTTPS allowlist + $FAL_KEY"| Fal["Fal.ai Queue & Media CDN"]
  Orch -->|"TB8: local UDS (optional no-op)"| TT["Telltale UDS (/v1/ingest)"]
```

*Solid arrows* indicate **Shipped (wired)** boundaries; *dashed arrows* indicate **Staged (unwired)** boundaries implemented in `src/media/*` (path/version probes only in `doctor.blood`).

## 3. Actors & Threat Assumptions

- **Operator (trusted):** Supplies prompts, `--url`, optional `demo.toml` keys (`start_cmd`), optional `--cdp-url`, and `$FAL_KEY`; explicitly triggers `cutaway preview` and `cutaway render`.
- **Target WebApp / Repo (untrusted):** May contain adversarial DOM/prompt-injection text, malicious `.claude/settings.json` hooks, `.mcp.json` files, or redirects.
- **Coding Agent Workers (`agy` / `claude -p`, semi-trusted):** Subject to hallucination, prompt injection, and out-of-scope edits; must be confined per lease.
- **External Media API (`fal.ai`, semi-trusted):** Returns job statuses, temporary download URLs, and binary audio bytes treated as untrusted input.
- **Local Filesystem Pre-State (potentially hostile):** May contain planted symlinks, FIFOs/devices, or tampered CAS/cache blobs prior to worker or MCP execution.

## 4. STRIDE Threat Register

Status legend: **Shipped (wired)** (enforced in live execution paths on `main`), **Staged (unwired)** (implemented and unit-tested in `src/`, not yet invoked by live `orchestrator.blood`), **Not implemented (Required)** (hardening not yet written).

| ID | STRIDE | Boundary | Threat & Vector | Impact | Mitigation & Status | Ref |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **TM-01** | Tampering | TB2/TB3 | Worker edits another agent's `film/*.blood` file or writes outside `film/`. | High | `owned_files` pre/post SHA-256 `snapshot` + `confine` removes extras and restores from CAS atomically; Wave 2 runs in isolated `.cutaway/stage/<slot_id>/` trees and commits only `owned_file` serially. **Shipped (wired)** (`src/board/cas.blood`, `src/harness/driver.blood`, `src/pipeline/orchestrator_staging.blood`). | [SDR-001](sdr/SDR-001-acp-claude-confinement-and-cas-rollback.md) |
| **TM-02** | Elevation | TB2/TB5 | Malicious target repo `.claude/settings.json` hooks or `.mcp.json` auto-execute inside `claude -p`. | Critical | Mandatory `--setting-sources user`, explicit `--mcp-config .cutaway/mcp.json`, allowlisted `--allowedTools` rejecting `Bash(*)` and foreign MCP servers, `own_group: true`, `300 s` timeout. **Shipped (wired)** (`src/harness/claude_driver.blood`). | [SDR-001](sdr/SDR-001-acp-claude-confinement-and-cas-rollback.md) |
| **TM-03** | Elevation | TB2 | `agy` attempts unauthorised file write or arbitrary shell command during ACP session. | High | Cooperative `session/request_permission` gate (`decide_permission_fs`) unwrapping `call_mcp_tool` envelopes (incl. `kind: "execute"`) strictly for the 5 `cutaway_whiteboard` `board_*` tools, checking path keys incl. `rawInput.Path` against symlink escapes, denying out-of-scope writes/commands, with `abort_live` teardown. **Shipped (wired)** in `orchestrator.blood:run_acp_slot` (`src/harness/{acp_driver,acp_transport,acp_critic}.blood`). | [SDR-001](sdr/SDR-001-acp-claude-confinement-and-cas-rollback.md) |
| **TM-04** | Tampering | TB3/TB4 | Symlink swap, directory plantation, or path traversal (`..`) in `board_register_asset`, `film/`, `.claude/skills`, catalogue cache, or Bloodshot staging. | Critical | `resolve_asset_in_project`, component `lstat`, `O_NOFOLLOW` bounded reads, post-order `remove_tree` of planted entries, `LinkState.Foreign` refusal, `cache_dirs_safe`, and `verifier_stage.blood` symlink checks. **Shipped (wired)**. | [SDR-001](sdr/SDR-001-acp-claude-confinement-and-cas-rollback.md) |
| **TM-05** | Tampering | TB3 | Concurrent agents overwrite each other's slot receipt or corrupt SQLite directly. | High | RO/RW handle split (`open_board_ro` with bounded `Busy` retry vs `open_board_rw` schema **v2**), single-writer MPSC channel (`QUEUE_CAPACITY = 64`), `BEGIN IMMEDIATE` `expected_rev` CAS returning `StaleRevision`. **Shipped (wired)** (`src/board/{schema,store}.blood`). | [ADR-001](adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md) |
| **TM-06** | Spoofing / Repudiation | TB3 | Agent commits a fabricated receipt referencing an unregistered or missing SHA-256 blob. | Medium | `board_commit_receipt` requires `cas_assets` row + on-disk regular blob under `.cutaway/cas/` + `film/`-prefixed `owned_file`. **Shipped (wired)** (`src/board/mcp_tools.blood`). | [ADR-001](adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md) |
| **TM-07** | Tampering / Injection | TB4 | Flag injection via leading `-` in `demo_slug`, `query`, or `queries` passed to `./scripts/bloodshot`. | High | `valid_slug` and `valid_catalog_query` reject leading `-` and control bytes (`CATALOG_BATCH_MAX = 16`); `std.sys.argv_command` avoids shell interpolation. **Shipped (wired)** (`src/board/{mcp_validate,catalog_batch}.blood`). | [ADR-001](adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md) |
| **TM-08** | DoS | TB3/TB4 | Runaway subprocess, unbounded output, oversized prompt, or huge CAS blob exhausts memory/disk. | Medium | `CATALOG_TIMEOUT_NS = 30 s`, `VERIFY_TIMEOUT_NS = 120 s`, `CATALOG_CACHE_TTL_NS = 1 h`, `ACP_READ_TIMEOUT_NS = 180 s`, `ACP_SESSION_TIMEOUT_NS = 900 s`, `ACP_EXIT_WAIT_NS = 5 s`, `ACP_MAX_STDOUT_LOG_BYTES = 2 MiB`, `ACP_MAX_STDERR_BYTES = 64 KiB`, `CLAUDE_TIMEOUT_NS = 300 s`, `CLAUDE_MAX_STDOUT_BYTES = 8 MiB`, `CMD_OUTPUT_MAX_BYTES = 8 KiB`, `LEASE_CONTEXT_MAX_BYTES = 8 KiB`, `PROMPT_MAX_BYTES = 8 KiB`, `METRICS_MAX_BYTES = 1 KiB`, `FILM_MAX_FILE_BYTES = 4 MiB`, `CAS_MAX_BLOB_BYTES = 256 MiB`, `PRELINT_MAX_FILE_BYTES = 1 MiB`, `MAX_BOUNCES = 2`, `RUNNER_MAX_OUTPUT_BYTES = 64 KiB`, `HASH_CHUNK_BYTES = 1 MiB`. **Shipped (wired)**. | [ADR-001](adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md) |
| **TM-09** | Info Disclosure | TB7 | `$FAL_KEY` leaks into stderr, receipts, MCP replies, or cross-origin HTTP redirects. | High | Sent solely in `Authorization` header to `FAL_QUEUE_BASE` (`https://queue.fal.run`); omitted from errors; `download(url)` omits `Authorization` and does not follow redirects. **Staged (unwired)** (`src/media/fal_client.blood`). | [SDR-002](sdr/SDR-002-fal-ssrf-and-managed-capture-subprocesses.md) |
| **TM-10** | SSRF | TB7 | Unexpected audio download URL redirects `cutaway` to `http://169.254.169.254`, `127.0.0.1`, or RFC1918 hosts. | High | `validate_download_url` enforces HTTPS-only, no userinfo/control/backslash bytes, optional port `443` only, valid DNS labels blocking IP literals, and `fal.media`/`*.fal.media`/`fal.run`/`*.fal.run` allowlist; non-2xx fails closed without following redirects. **Staged (unwired)** (`src/media/fal_client.blood`). | [SDR-002](sdr/SDR-002-fal-ssrf-and-managed-capture-subprocesses.md) |
| **TM-11** | DoS / Tampering | TB5 | Detached dev server or crashed capture child leaves orphan processes holding ports/GPU or escapes termination. | High | `start_options` (`own_group: true`, `detached: false`, null stdio), direct-argv `start_argv` (no shell metacharacters), `ensure_ready`/`stop_server` (`child.abort()`), `FFPROBE_TIMEOUT_NS = 30 s`, `FFMPEG_TIMEOUT_NS = 300 s`, `PROBE_MAX_OUTPUT_BYTES = 64 KiB`, and `bloodcap_client` `own_group` spawn / `30 s` RPC timeout. **Staged (unwired)** (`src/media/{capture_ingest,bloodcap_client}.blood`). | [SDR-002](sdr/SDR-002-fal-ssrf-and-managed-capture-subprocesses.md) |
| **TM-12** | Info Disclosure | TB6 | `--cdp-url` points to a non-loopback host or `.cutaway/auth.json` leaks into git/CAS/receipts. | Medium | Restrict `--cdp-url` to loopback (`127.0.0.1` / `[::1]`); exclude `.cutaway/auth.json` from VCS, CAS ingestion, and receipts. **Not implemented (Required)** (`--cdp-url` is parsed in `src/cli/args.blood` without a loopback validator or orchestrator forwarding). | [SDR-002](sdr/SDR-002-fal-ssrf-and-managed-capture-subprocesses.md) |
| **TM-13** | DoS / Resource | TB1/TB4 | Autonomous agents trigger expensive MetalRT renders during iteration loops. | Medium | Parameter-first ladder (`prelint` → `verify CLEAN` → CPU scout/`--pick` → `cutaway preview --mode keyframes --spp 8 --size 640x360` → `FilmParams`); `cutaway render` is operator-only. **Shipped (wired)** (`src/cli/args.blood`, `src/pipeline/{prelint,verifier,runner_preview,runner_render}.blood`). | [ADR-002](adr/ADR-002-parameter-first-low-spp-keyframe-workflow.md) |
| **TM-14** | Tampering | TB3 | Path mismatch between `prompts.blood` and `mcp_tools.blood` or stage vs `ParamDomain` confusion causes rejected commits. | Low | Canonical `film/`-relative path contract enforced across `owned_file_of` (`src/harness/prompts.blood`), `src/board/seed.blood`, `src/harness/driver.blood`, and `src/board/mcp_tools.blood`, with explicit `param_domain_of_slot`. **Shipped (wired)**. | [ADR-001](adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md) |
| **TM-15** | Tampering / Injection | TB5b | Path traversal, option injection, or runaway output when invoking local Bloodsynth binary. | Medium | `validate_bloodsynth_path` rejects `..`, leading `-`, backslashes, empty/`.` segments, and control bytes; direct `argv` execution with `60 s`/`10 s` timeouts and `1 MiB` stdout cap. **Staged (unwired)** (`src/media/bloodsynth_client.blood`; only `resolve_bloodsynth_bin` / `bloodsynth_version_from` are **Shipped (wired)** in `src/cli/doctor.blood`). | [SPEC.md §7.2](../SPEC.md) |
| **TM-16** | DoS / Tampering | TB8 | Control bytes or invalid `NaN`/`±inf` metric values corrupt optional Telltale UDS `/v1/ingest` batch. | Low | `valid_socket_path` rejects control bytes and oversized paths; `encode_ingest_json` restricts to `cutaway_*` finite values; `MAX_RESPONSE_BYTES = 1024`; silent no-op on error or disconnect. **Shipped (wired)** (`src/telemetry/telltale.blood`). | [ARCHITECTURE.md](../ARCHITECTURE.md) |

## 5. Verification Matrix

- **Unit & regression tests:** `tests/board_cas_tests.blood`, `tests/confinement_tests.blood`, `tests/acp_protocol_tests.blood`, `tests/wav_cue_tests.blood`, `src/board/{catalog_batch_tests,mcp_catalog_tests,mcp_server_tests,mcp_uds_mock_tests,seed_tests}.blood`, `src/cli/{args_tests,doctor_tests}.blood`, `src/harness/{acp_transport_tests,claude_driver_tests,prompts_tests}.blood`, `src/media/{bloodcap_client_tests,bloodsynth_client_tests,capture_ingest_tests}.blood`, `src/pipeline/{camera_rig_tests,orchestrator_board_tests,orchestrator_staging_tests,orchestrator_tests,prelint_tests,runner_tests,verifier_critic_tests,verifier_tests}.blood`, `src/telemetry/telltale_tests.blood`, `src/main_tests.blood`.
- **Static & capability gates:** `blood check`, `blood test`, and `bandage audit` (zero errors/warnings; explicit `needs { ... }` effects; package cap ceiling in `package.blood`).
- **Remaining hardening exit criteria:** Enforce loopback-only validation for `--cdp-url` before forwarding (`TM-12`); wire `src/media/*` clients into `orchestrator.blood` when activating live capture and audio execution.

## 6. Residual Risks

- `Bash` remains in the default `claude -p` worker allowlist (`--allowedTools`) because agents may need compiler/media CLI access; OS-level sandboxing or tighter per-role command gating is deferred beyond MVP v0.1.
- Pre-worker `film/` snapshot/restore detects mutations after exit rather than preventing in-flight cross-process writes; concurrent Wave 2 workers run under isolated `.cutaway/stage/<slot_id>/` staging trees with serial `owned_file` commit on join.
- `board_commit_receipt` validates `artifact_sha256` presence in `cas_assets` and regular-file status on disk, relying on `register_asset` digest computation at ingest rather than re-hashing up to `256 MiB` on every commit.
