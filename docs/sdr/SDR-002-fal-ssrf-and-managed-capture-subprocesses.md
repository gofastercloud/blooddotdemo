# SDR-002: Fal.ai HTTPS Host Allowlist and Managed `own_group` Capture Subprocesses

**Status:** Accepted (hardening requirements tracked for live pipeline wiring)
**Date:** 29 December 2026
**Related:** [SPEC.md §7.1, §7.2](../../SPEC.md) | [SECURITY.md](../../SECURITY.md) | [THREAT_MODEL.md](../THREAT_MODEL.md) (`TM-09`–`TM-12`)

## Context

Two runtime edges cross process or network boundaries during `cutaway build`:
1. **Fal.ai Audio Client (`src/media/fal_client.blood`):** Authenticates to `https://queue.fal.run` with `$FAL_KEY`, polls SSE status streams, parses a JSON result payload containing a temporary audio URL, and downloads up to `128 MiB` of audio bytes.
2. **Capture & Dev-Server Subprocesses (`src/media/capture_ingest.blood`):** Optionally launches a user-supplied `--start-cmd` dev server, attaches `bloodwright`/Chromium to the target WebApp (or loopback CDP), and invokes `ffmpeg`/`ffprobe` to transcode WebM captures into all-intra ProRes `.mov` blobs.

Without strict egress validation, a tampered or unexpected result URL from the Fal API can trigger SSRF against loopback, private RFC1918, or cloud metadata endpoints (or leak `$FAL_KEY` across redirects). Without managed process-group ownership, a failed, timed-out, or cancelled build can leave orphan dev servers or headless Chromium processes holding ports, memory, or GPU contexts.

## Decision

### Part A — Fal.ai HTTPS Host Allowlist & SSRF Defence

1. **Queue API Pinning:**
   - All authenticated queue calls (`submit`, `await_completed`, `fetch_result`) target only `https://queue.fal.run/<allowlisted-endpoint>` where `<endpoint>` comes strictly from the `FalModel` enum (`elevenlabs/tts/eleven-v4`, `fal-ai/kokoro/american-english`, `elevenlabs/music/v2.5`, `elevenlabs/sound-effects/v3`).
   - `$FAL_KEY` is attached only in the `Authorization: Key <key>` header on `queue.fal.run` requests and is **never** sent on CDN audio downloads, error strings, logs, or receipts.
2. **Strict Result Download URL Validation (Required Before Live Wiring):**
   - `download(url)` must parse and validate `url` fail-closed before calling `http.Client.execute`:
     - Scheme must be `https` (plaintext `http`, `file`, `data`, etc. rejected).
     - No embedded userinfo (`user:pass@host`) and port omitted or strictly `443`.
     - Hostname must match an explicit Fal media host allowlist (exact or label-bounded suffix match: `fal.media`, `*.fal.media`, `fal.run`, `*.fal.run`, plus any pinned storage host returned by Fal's documented contract — never an open wildcard).
     - Reject raw IPv4/IPv6 literals, `localhost`, loopback (`127.0.0.0/8`, `::1`), RFC1918 (`10/8`, `172.16/12`, `192.168/16`), link-local / cloud metadata (`169.254.0.0/16`, `fe80::/10`), and carrier-grade NAT (`100.64/10`).
     - Disable automatic redirects or re-validate every `Location` hop against the same HTTPS host allowlist while stripping `Authorization` headers across origins.
3. **Bounded Reads & Immediate Caching:**
   - Status streams cap at `FAL_MAX_STATUS_BYTES = 1 MiB` and `FAL_MAX_STREAM_READS = 5`.
   - Audio downloads cap at `FAL_MAX_AUDIO_BYTES = 128 MiB`, request timeout `FAL_TIMEOUT_MS = 900 s`, and persist immediately into `.cutaway/cas/<sha256>.<ext>` before temporary URLs expire.

### Part B — Managed `own_group` Capture & Dev-Server Child Lifecycle

1. **Process-Group Ownership (Required Before Live Wiring):**
   - Every spawned dev server (`--start-cmd`), `bloodwright`/Chromium capture worker, and `ffmpeg`/`ffprobe` invocation must launch in its own process group (`own_group` / `setpgid(0, 0)`).
   - Detached shell backgrounding (`sh -c "(${start_cmd}) >/dev/null 2>&1 &"`) is prohibited because it orphans grandchildren outside parent tracking.
   - `cutaway` owns a scoped teardown guard (`defer` / structured exit path): on normal completion, readiness timeout, build failure, or `SIGINT`/`SIGTERM`, it signals the entire process group (`SIGTERM` → bounded grace period → `SIGKILL` fallback) and reaps child PIDs (`waitpid`) so zero orphan servers or Chromium tabs survive.
2. **Bounded Execution & Atomic Media Ingest:**
   - `ffmpeg` and `ffprobe` run via `std.sys.argv_command` (no shell interpolation) with explicit timeouts and bounded stderr/stdout handling.
   - `.mov` normalisation writes to `<sha256>.partial.mov`, verifies `prores`, `1920x1080`, `60 fps` via `ffprobe`, and renames atomically into `<cas_dir>/<sha256>.mov` — cleaning up `.partial.mov` on any failure.
3. **Loopback CDP & Auth State Hygiene:**
   - `--cdp-url` must parse to `ws://` or `wss://` on loopback (`127.0.0.1` or `[::1]`) only; remote debug endpoints are rejected fail-closed.
   - `--storage-state` (e.g. `.cutaway/auth.json`) is passed only to the capture worker, never committed to git, and never passed to `board_register_asset` or receipts.

## Current Baseline vs Required Hardening

| Requirement | Current Code | Required Action |
| :--- | :--- | :--- |
| Queue root fixed to `https://queue.fal.run`, key omitted from errors, byte caps | `src/media/fal_client.blood` | Implemented |
| `download(url)` HTTPS-only + host allowlist + redirect/IP rejection | `src/media/fal_client.blood` (`download` passes `url` directly) | Add pure URL validator + stub tests before wiring `fal_client` into `main` |
| Replace detached `boot_argv` (`sh -c "(cmd) &"`) with `own_group` spawn/reap | `src/media/capture_ingest.blood` (`boot_argv`, `ensure_ready`) | Replace with tracked PGID handle + group teardown + deterministic unit tests |
| Timeout & output caps on `ffmpeg` / `ffprobe` | `src/media/capture_ingest.blood` (`run_ok`, `probe_csv`) | Set `timeout_ns` and `CMD_OUTPUT_MAX_BYTES`-style cap |
| Atomic `.partial.mov` + `ffprobe` verification before publish | `src/media/capture_ingest.blood` (`build_mov`, `cache_action`) | Implemented |
| Loopback-only `--cdp-url` validation | `src/cli/args.blood` | Enforce before live capture wiring |

## Verification

- **Deterministic unit tests (zero network, zero wall-clock sleeps):**
  - `fal_client` host allowlist tests covering `http://`, `127.0.0.1`, `[::1]`, `169.254.169.254`, `10.0.0.1`, `https://evil.example`, userinfo spoofing (`https://fal.media@evil.example`), non-443 ports, suffix spoofing (`https://notfal.media`), and disallowed redirects via `http.Client.Stub`.
  - Capture lifecycle tests validating `own_group` argv/config construction, teardown ordering, and `.mov` cache-action verification (`tests/wav_cue_tests.blood`, `src/media/capture_ingest_tests.blood`).
