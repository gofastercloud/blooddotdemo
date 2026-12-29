# Threat Model — Cutaway (`cutaway`) v0.1

**Status:** Active (MVP v0.1 Baseline)
**Date:** 29 December 2026
**Methodology:** STRIDE across trust boundaries
**Related Docs:** [SPEC.md](../SPEC.md) | [ARCHITECTURE.md](../ARCHITECTURE.md) | [SECURITY.md](../SECURITY.md) | [ADR-001](adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md) | [ADR-002](adr/ADR-002-parameter-first-low-spp-keyframe-workflow.md) | [SDR-001](sdr/SDR-001-acp-claude-confinement-and-cas-rollback.md) | [SDR-002](sdr/SDR-002-fal-ssrf-and-managed-capture-subprocesses.md)

## 1. Scope & Assets

`cutaway` orchestrates untrusted or semi-trusted coding agents (`agy`, `claude -p`), headless browser captures (`bloodwright`/Chromium), optional local dev servers (`--start-cmd`), an isolated Blood `0.0.23` Bloodshot toolchain, and optional HTTPS audio synthesis (`fal.ai`).

**Protected Assets:**
1. **Host filesystem & operator credentials** (home directory, SSH/cloud keys, `$FAL_KEY`, `.cutaway/auth.json`).
2. **Project integrity** (`film/*.blood` modules outside a worker's lease, `.cutaway/whiteboard.db`, `.cutaway/cas/` immutable blobs).
3. **Deterministic build & render integrity** (pinned `blood-0.0.23-f3fc22cb0` toolchain, SHA-256 receipts, QA metrics).
4. **Network & loopback boundary** (internal services, cloud metadata endpoints, developer Chrome CDP port).
5. **Host compute & availability** (preventing orphan Chromium/dev servers, OOM/disk-fill blobs, runaway subprocesses).

## 2. Trust Boundaries

```mermaid
flowchart LR
  Op["Operator CLI / demo.toml"] -->|"TB1: CLI args & config"| Orch["cutaway Orchestrator (Blood 0.0.25)"]
  Orch -->|"TB2: stdio JSON-RPC / ACP"| Agent["Worker Agent (agy / claude -p)"]
  Agent -->|"TB3: cutaway mcp-board stdio"| MCP["Whiteboard MCP Gate"]
  MCP -->|"open_board_ro / open_board_rw"| DB[(".cutaway/whiteboard.db + .cutaway/cas/")]
  MCP -->|"TB4: timeout + 8 KiB cap"| WS023["Blood 0.0.23 ./scripts/bloodshot"]
  Orch -->|"TB5: own_group lifecycle"| Cap["start-cmd / bloodwright / Chromium / ffmpeg"]
  Cap -->|"TB6: HTTP/CDP"| WebApp["Target WebApp (--url / loopback CDP)"]
  Orch -->|"TB7: HTTPS allowlist + $FAL_KEY"| Fal["Fal.ai Queue & Media CDN"]
```

## 3. Actors & Threat Assumptions

- **Operator (trusted):** Supplies prompts, `--url`, `--start-cmd`, optional `--cdp-url`, and `$FAL_KEY`; explicitly triggers `cutaway preview` and `cutaway render`.
- **Target WebApp / Repo (untrusted):** May contain adversarial DOM/prompt-injection text, malicious `.claude/settings.json` hooks, `.mcp.json` files, or redirects.
- **Coding Agent Workers (`agy` / `claude -p`, semi-trusted):** Subject to hallucination, prompt injection, and out-of-scope edits; must be confined per lease.
- **External Media API (`fal.ai`, semi-trusted):** Returns job statuses, temporary download URLs, and binary audio bytes that must be treated as untrusted input.
- **Local Filesystem Pre-State (potentially hostile):** May contain planted symlinks, FIFOs/devices, or tampered CAS blobs prior to worker or MCP execution.

## 4. STRIDE Threat Register

Status legend: **Implemented** (enforced in code on `main`), **Partial** (core primitive present; wiring/hardening pending), **Required** (must land before live pipeline wiring).

| ID | STRIDE | Boundary | Threat & Vector | Impact | Mitigation & Status | Ref |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **TM-01** | Tampering | TB2/TB3 | Worker edits another agent's `film/*.blood` file or writes outside `film/`. | High | `owned_files` pre/post SHA-256 `snapshot` + `confine` removes extras and restores from CAS atomically; bounces lease. **Implemented** (`src/board/cas.blood`, `src/harness/driver.blood`). | [SDR-001](sdr/SDR-001-acp-claude-confinement-and-cas-rollback.md) |
| **TM-02** | Elevation | TB2/TB5 | Malicious target repo `.claude/settings.json` hooks or `.mcp.json` auto-execute inside `claude -p`. | Critical | Mandatory `--setting-sources user`, explicit `--mcp-config .cutaway/mcp.json`, allowlisted `--allowedTools` rejecting `Bash(*)` and foreign MCP servers. **Implemented** (`src/harness/claude_driver.blood`). | [SDR-001](sdr/SDR-001-acp-claude-confinement-and-cas-rollback.md) |
| **TM-03** | Elevation | TB2 | `agy` attempts unauthorised file write or arbitrary shell command during ACP session. | High | Cooperative `session/request_permission` gate denying writes outside leased `owned_file`/`.cutaway/tmp/` and non-allowlisted commands. **Required** (`acp_driver.blood` planned). | [SDR-001](sdr/SDR-001-acp-claude-confinement-and-cas-rollback.md) |
| **TM-04** | Tampering | TB3 | Symlink swap, directory plantation, or path traversal (`..`) in `board_register_asset`, `film/`, or `.claude/skills`. | Critical | `resolve_in_project`, component-by-component `lstat`, `O_NOFOLLOW` bounded reads, post-order `remove_tree` of planted entries, `LinkState.Foreign` refusal for skills symlink. **Implemented**. | [SDR-001](sdr/SDR-001-acp-claude-confinement-and-cas-rollback.md) |
| **TM-05** | Tampering | TB3 | Concurrent agents overwrite each other's slot receipt or write corrupt SQLite state directly. | High | RO/RW handle split (`open_board_ro` vs `open_board_rw`), single-writer MPSC channel (`QUEUE_CAPACITY = 64`), `BEGIN IMMEDIATE` `expected_rev` CAS returning `StaleRevision`. **Implemented** (`src/board/store.blood`). | [ADR-001](adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md) |
| **TM-06** | Spoofing / Repudiation | TB3 | Agent commits a fabricated receipt referencing an unregistered or missing SHA-256 blob. | Medium | `check_commit_preconditions` requires `cas_assets` row + on-disk regular blob under `.cutaway/cas/` + `owned_file` inside `film/`. **Implemented** (`src/board/mcp_tools.blood`). | [ADR-001](adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md) |
| **TM-07** | Tampering / Injection | TB4 | Flag injection via leading `-` in `demo_slug` or `query` passed to `./scripts/bloodshot`. | High | `valid_slug` and `valid_catalog_query` reject leading `-` and control bytes; `std.sys.argv_command` avoids shell interpolation. **Implemented** (`src/board/mcp_validate.blood`). | [ADR-001](adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md) |
| **TM-08** | DoS | TB3/TB4 | Runaway compiler/catalogue subprocess, unbounded stdout/stderr, oversized prompt, or huge CAS blob exhausts memory/disk. | Medium | `CATALOG_TIMEOUT_NS = 30 s`, `VERIFY_TIMEOUT_NS = 120 s`, `CMD_OUTPUT_MAX_BYTES = 8 KiB`, `LEASE_CONTEXT_MAX_BYTES = 8 KiB`, `PROMPT_MAX_BYTES = 8 KiB`, `METRICS_MAX_BYTES = 1 KiB`, `FILM_MAX_FILE_BYTES = 4 MiB`, `CAS_MAX_BLOB_BYTES = 256 MiB`, `MAX_BOUNCES = 2`. **Implemented**. | [ADR-001](adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md) |
| **TM-09** | Info Disclosure | TB7 | `$FAL_KEY` leaks into stderr, receipts, MCP replies, or cross-origin HTTP redirects. | High | Sent solely in `Authorization` header to `FAL_QUEUE_BASE`; omitted from all error strings. **Partial** (redirect stripping/disabling required with host allowlist). | [SDR-002](sdr/SDR-002-fal-ssrf-and-managed-capture-subprocesses.md) |
| **TM-10** | SSRF | TB7 | Compromised or unexpected audio download URL in Fal result redirects `cutaway` to `http://169.254.169.254`, `127.0.0.1`, or RFC1918 hosts. | High | Require HTTPS-only strict host allowlist on download URLs, block IP literals/userinfo/non-443 ports/private ranges, reject disallowed redirects. **Required** (`fal_client.download` hardening). | [SDR-002](sdr/SDR-002-fal-ssrf-and-managed-capture-subprocesses.md) |
| **TM-11** | DoS / Tampering | TB5 | Detached `--start-cmd` dev server (`sh -c "(cmd) &"`) or crashed Chromium leaves orphan processes holding ports/GPU or escapes termination. | High | Spawn all capture/dev-server children in `own_group` (`setpgid`), forbid detached shell `&`, enforce timeouts, and signal/reap full process group on exit/cancel. **Required** (`capture_ingest.boot_argv` remediation). | [SDR-002](sdr/SDR-002-fal-ssrf-and-managed-capture-subprocesses.md) |
| **TM-12** | Info Disclosure | TB6 | `--cdp-url` points to a non-loopback host or `.cutaway/auth.json` leaks into git/CAS/receipts. | Medium | Restrict `--cdp-url` to loopback (`127.0.0.1` / `[::1]`); exclude `.cutaway/auth.json` from VCS, CAS ingestion, and receipts. **Required** (enforcement at CLI/pipeline wiring). | [SDR-002](sdr/SDR-002-fal-ssrf-and-managed-capture-subprocesses.md) |
| **TM-13** | DoS / Resource | TB1/TB4 | Autonomous agents trigger expensive 30 s/frame MetalRT renders during iteration loops. | Medium | Parameter-first ladder (`verify CLEAN` → CPU scout → `cutaway preview --mode keyframes --spp 8 --size 640x360` → `FilmParams`); `cutaway render` is operator-only. **Partial** (`SKILL.md` + `prompts.blood` done; CLI wiring pending). | [ADR-002](adr/ADR-002-parameter-first-low-spp-keyframe-workflow.md) |
| **TM-14** | Tampering | TB3 | Path mismatch between `prompts.blood` (`spec.blood`) and `mcp_tools.blood` (`film/spec.blood`) or stage vs `ParamDomain` confusion causes rejected commits. | Low | Lock single canonical `film/`-relative path contract and stage-to-`ParamDomain` mapping table in `SPEC.md §6`. **Partial** (spec locked; `prompts.blood` alignment tracked). | [ADR-001](adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md) |

## 5. Verification Matrix

- **Unit & regression tests:** `tests/board_cas_tests.blood`, `tests/confinement_tests.blood`, `src/board/mcp_server_tests.blood` (symlink planting & `O_NOFOLLOW`), `src/harness/claude_driver_tests.blood`, `src/harness/prompts_tests.blood`, `tests/wav_cue_tests.blood`, `src/media/capture_ingest_tests.blood`.
- **Static & capability gates:** `blood check`, `blood test`, and `bandage audit` (zero errors/warnings; explicit `needs { ... }` effects; package cap ceiling in `package.blood`).
- **Pre-live-pipeline exit criteria:** Close TM-03 (`acp_driver`), TM-10 (Fal HTTPS host allowlist + redirect tests), TM-11 (`own_group` spawn/teardown tests without wall-clock sleeps), TM-12 (loopback CDP check), and TM-14 (`film/` prefix alignment) before enabling `cutaway build` end-to-end.

## 6. Residual Risks

- `Bash` remains in the default `claude -p` worker allowlist (`--allowedTools`) because agents need compiler/media CLI access; OS-level sandboxing or tighter per-role command gating is deferred beyond MVP v0.1.
- Pre-worker `film/` snapshot/restore detects mutations after exit rather than preventing in-flight cross-process writes; concurrent Wave 2 workers therefore run under isolated per-slot leases and strict `owned_file` partitioning.
- `board_commit_receipt` validates `artifact_sha256` presence in `cas_assets` and regular-file status on disk, relying on `register_asset` digest computation at ingest rather than re-hashing up to `256 MiB` on every commit.
