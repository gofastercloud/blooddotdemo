# Security Policy — Cutaway (`cutaway`)

`Cutaway` (`cutaway`) is a local-first, pure-Blood (`0.0.27`) orchestrator with zero telemetry and zero Python or Node runtime dependencies. Only the optional Fal.ai audio client initiates outbound internet requests (when `$FAL_KEY` is configured), and capture targets are explicitly supplied by the operator.

For the full STRIDE threat analysis see [docs/THREAT_MODEL.md](docs/THREAT_MODEL.md). Detailed security decisions live in [SDR-001](docs/sdr/SDR-001-acp-claude-confinement-and-cas-rollback.md) and [SDR-002](docs/sdr/SDR-002-fal-ssrf-and-managed-capture-subprocesses.md).

## Security Boundaries & Guarantees

### 1. Shared Whiteboard & CAS Filesystem Integrity
- **No Direct Agent DB Access:** Specialist agents never open `.cutaway/whiteboard.db` directly; all queries and mutations pass through `cutaway mcp-board` over `stdio`.
- **RO/RW Split & Optimistic Locking:** Read handlers open the database strictly read-only (`open_board_ro`). Writes execute through the single-writer MPSC actor (`open_board_rw`) with `foreign_keys = ON`, `expected_rev` compare-and-swap inside `BEGIN IMMEDIATE`, and a `1024`-byte ceiling on `metrics_json`.
- **Symlink & Size Hardening:** `board_register_asset` enforces project-root containment, `lstat`s every path component below the project root (refusing symlinks and non-regular files), reads via `O_NOFOLLOW` with hard byte caps (`CAS_MAX_BLOB_BYTES = 256 MiB`, `FILM_MAX_FILE_BYTES = 4 MiB`), and writes blobs atomically to `.cutaway/cas/<sha256>.<ext>`.
- **Commit Preconditions:** `board_commit_receipt` rejects receipts unless `owned_file` stays inside `film/`, `artifact_sha256` exists in `cas_assets`, and the referenced `.cutaway/cas/` blob is a regular file on disk.

### 2. Agent Confinement & CAS Rollback ([SDR-001](docs/sdr/SDR-001-acp-claude-confinement-and-cas-rollback.md))
- **Pre/Post `owned_files` Guard:** `bdd.harness.guard_begin` snapshots every regular file under `film/` into CAS before launching a worker (failing closed if unsafe entries already exist). After the worker exits, `bdd.board.confine` removes planted symlinks, non-regular entries, unsafe extensions, and unapproved subdirectories without aborting early, and atomically restores every modified out-of-scope file from CAS. Any violation bounces the lease.
- **Headless Claude (`claude -p`) Isolation:** Always passes `--setting-sources user` so untrusted `.claude/settings.json` hooks or `.mcp.json` files inside target WebApp repositories never auto-execute. Tool access is allowlisted to `Read,Edit,Write,Bash,mcp__cutaway_whiteboard__*` (`scoped_tools` rejects `Bash(*)` and foreign MCP servers). `.claude/skills` is staged strictly as a relative symlink to `../.agents/skills`, refusing to replace foreign files, directories, or symlinks. Prompts are bounded to `65536` bytes.
- **ACP (`agy`) Policy Gate (Planned Driver):** Cooperative `session/request_permission` handling will auto-approve only workspace/skills reads, writes matching the leased `owned_file` or `.cutaway/tmp/`, and allowlisted commands (`blood`, `./scripts/bloodshot`, `ffmpeg`, `afconvert`), denying all other requests fail-closed.

### 3. Isolated `0.0.23` Bloodshot Subprocess Boundary ([ADR-001](docs/adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md))
- Film compilation and catalogue lookups invoke `./scripts/bloodshot` inside the pinned Blood `0.0.23` workspace (`blood-0.0.23-f3fc22cb0`), never mixing compiler versions with the `0.0.27` orchestrator.
- `board_bloodshot_catalog` (`30 s` timeout) and `board_check_module` (`120 s` timeout) validate `demo_slug` and `query` against leading `-` option injection and control bytes, and cap captured `stdout`/`stderr` at `8192` bytes per stream (`CMD_OUTPUT_MAX_BYTES`).

### 4. Fal.ai HTTPS Host Allowlist & SSRF Defence ([SDR-002](docs/sdr/SDR-002-fal-ssrf-and-managed-capture-subprocesses.md))
- **Credential Protection:** `$FAL_KEY` is transmitted only in the `Authorization` header to `https://queue.fal.run` and is never written into error messages, receipts, or logs.
- **Required Host Allowlist & SSRF Controls:** Before production wiring, `src/media/fal_client.blood` must enforce HTTPS-only requests and a strict host allowlist on all result download URLs (rejecting plaintext HTTP, IP literals, userinfo, non-443 ports, loopback/RFC1918/link-local/metadata ranges, and cross-origin redirects carrying credentials). Response sizes are bounded (`FAL_MAX_STATUS_BYTES = 1 MiB`, `FAL_MAX_AUDIO_BYTES = 128 MiB`).

### 5. Managed `own_group` Capture & Dev-Server Subprocesses ([SDR-002](docs/sdr/SDR-002-fal-ssrf-and-managed-capture-subprocesses.md))
- **Required Child Lifecycle Contract:** Local dev servers (`--start-cmd`), `bloodwright`/Chromium capture processes, and media workers must be spawned in their own process group (`own_group` / `setpgid`) without detached shell `(&)` backgrounding, under explicit timeouts, and torn down cleanly via group signal (`SIGTERM` → grace → `SIGKILL` + reap) on exit, error, or cancellation.
- **Loopback CDP & Auth Hygiene:** Remote CDP attachment (`--cdp-url`) is restricted to loopback endpoints (`127.0.0.1` / `[::1]`). Auth storage files (`--storage-state .cutaway/auth.json`) must never be committed to version control or registered into receipts/CAS.
- **Privacy Note:** Visual blurring or cropping is defence-in-depth only; redact real secrets and credentials at the source before capturing a WebApp.

## Known Hardening Backlog (Pre-Live-Pipeline)

| Item | Current State | Tracking |
| :--- | :--- | :--- |
| Fal download URL HTTPS host allowlist & redirect guard | Queue base is fixed to `https://queue.fal.run`, but `fal_client.download` does not yet validate the result URL host/scheme | [SDR-002](docs/sdr/SDR-002-fal-ssrf-and-managed-capture-subprocesses.md) |
| Replace detached `sh -c "(cmd) &"` in `capture_ingest.boot_argv` with managed `own_group` spawn/reap | `boot_argv` currently detaches without a tracked PGID | [SDR-002](docs/sdr/SDR-002-fal-ssrf-and-managed-capture-subprocesses.md) |
| Wire `acp_driver.blood` cooperative permission gate | Planned Wave 1 driver | [SDR-001](docs/sdr/SDR-001-acp-claude-confinement-and-cas-rollback.md) |
| Align `owned_file_of` in `src/harness/prompts.blood` to `film/`-prefixed paths | Currently returns bare filenames (e.g. `spec.blood`) | [SPEC.md §6](SPEC.md) |

## Reporting a Vulnerability

Please report security vulnerabilities privately via [GitHub Private Vulnerability Reporting](https://github.com/gofastercloud/cutaway/security/advisories/new). Do not open public issues for undisclosed security defects.
