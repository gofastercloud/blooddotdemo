# Render-Pipeline Budgets, Verification & Audit Results

**Project:** Cutaway (`cutaway`)
**Baseline Commit:** `b6fd3c0`
**Date:** 30 December 2026
**Host Toolchain:** `blood 0.0.26 (#26b18274, store vintage #33f2e756)`
**Isolated Film Toolchain:** `blood-0.0.23-f3fc22cb0` (`~/.cache/cutaway/bloodshot/.toolchain/blood-0.0.23-f3fc22cb0`)
**Related:** [SPEC.md](../SPEC.md) | [ARCHITECTURE.md](../ARCHITECTURE.md) | [ADR Index](../docs/adr/INDEX.md) | [SDR Index](../docs/sdr/INDEX.md) | [THREAT_MODEL.md](../docs/THREAT_MODEL.md)

> [!NOTE]
> Live Apple Silicon MetalRT / OIDN 2.5.1 end-to-end render wall-clock timings have **not** yet been recorded in this worktree. This document reports verified build/test counts, exact source-configured pipeline budgets and timeouts, design targets from `SPEC.md` / `ADR-002`, and the exact naming-sweep audit snapshot at `b6fd3c0`.

## 1. Local Verification Snapshot (Measured)

Run on the isolated worktree database under Blood `0.0.26`:

| Command | Result | Details |
| :--- | :--- | :--- |
| `blood check` | Pass | `ok: check` (0 errors, 0 warnings) |
| `blood test` | Pass | `ok listed=0 picked=303 executed=303 passed=303 failed=0 skipped=0 refused=0` |

## 2. Design Cost Targets (`SPEC.md` / `ADR-002`, Not Newly Measured)

| Stage | Target / Estimate | Source |
| :--- | :--- | :--- |
| `./scripts/bloodshot verify <slug>` + `--lint --json` (CPU only) | `< 1 s`, `0` defects | `ADR-002` |
| Low-SPP keyframe stills (`640x360`, `BLOODSHOT_SPP=8`) | Fast lookdev iteration (seconds) | `ADR-002`, `SPEC.md §9.3` |
| Final MetalRT `1080p60` (`BLOODSHOT_SPP=64`, 8 bounces, OIDN 2.5.1) | `~30 s/frame` order-of-magnitude estimate (pending hardware capture) | `ADR-002`, `SPEC.md §9.4` |

## 3. Configured Render-Pipeline Budgets & Timeouts

All values below are copied directly from `pub const` declarations on `main` (`b6fd3c0`).

### Whiteboard, MCP & Confinement

| Constant | Value | Module |
| :--- | :--- | :--- |
| `QUEUE_CAPACITY` | `64` | `src/board/store.blood` |
| `METRICS_MAX_BYTES` | `1024` bytes (`1 KiB`) | `src/board/store.blood` |
| `MAX_BOUNCES` | `2` | `src/board/store.blood` |
| `CAS_MAX_BLOB_BYTES` | `268435456` bytes (`256 MiB`) | `src/board/cas.blood` |
| `FILM_MAX_FILE_BYTES` | `4194304` bytes (`4 MiB`) | `src/board/cas.blood` |
| `CMD_OUTPUT_MAX_BYTES` | `8192` bytes (`8 KiB`) | `src/board/mcp_validate.blood` |
| `LEASE_CONTEXT_MAX_BYTES` | `8192` bytes (`8 KiB`) | `src/board/mcp_validate.blood` |
| `CATALOG_LIMIT_MAX` | `100` | `src/board/mcp_validate.blood` |
| `CATALOG_TIMEOUT_NS` | `30 s` (`30000000000` ns) | `src/board/mcp_validate.blood` |
| `VERIFY_TIMEOUT_NS` | `120 s` (`120000000000` ns) | `src/board/mcp_validate.blood` |

### Agent Harness & Orchestration

| Constant | Value | Module |
| :--- | :--- | :--- |
| `DEFAULT_CONCURRENCY` / `MAX_CONCURRENCY` | `4` | `src/pipeline/orchestrator.blood` |
| `MAX_CRITIC_CYCLES` | `2` | `src/pipeline/orchestrator.blood` |
| `ACP_PROMPT_MAX_BYTES` | `65536` bytes (`64 KiB`) | `src/harness/acp_driver.blood` |
| `ACP_MAX_LINE_BYTES` | `1048576` bytes (`1 MiB`) | `src/harness/acp_transport.blood` |
| `ACP_MAX_STDERR_BYTES` | `65536` bytes (`64 KiB`) | `src/harness/acp_transport.blood` |
| `ACP_MAX_STDOUT_LOG_BYTES` | `262144` bytes (`256 KiB`) | `src/harness/acp_transport.blood` |
| `ACP_READ_TIMEOUT_NS` | `180 s` (`180000000000` ns) | `src/harness/acp_transport.blood` |
| `ACP_SESSION_TIMEOUT_NS` | `900 s` (`900000000000` ns) | `src/harness/acp_transport.blood` |
| `ACP_EXIT_WAIT_NS` | `5 s` (`5000000000` ns) | `src/harness/acp_transport.blood` |

### Capture, Media & Audio

| Constant | Value | Module |
| :--- | :--- | :--- |
| `BLOODCAP_MCP_PROTOCOL_VERSION` | `"2025-11-25"` | `src/media/bloodcap_client.blood` |
| `BLOODCAP_MAX_LINE_BYTES` | `1048576` bytes (`1 MiB`) | `src/media/bloodcap_client.blood` |
| `BLOODCAP_RPC_TIMEOUT_NS` | `30 s` (`30000000000` ns) | `src/media/bloodcap_client.blood` |
| `MOV_WIDTH` / `MOV_HEIGHT` / `MOV_FPS` | `1920` × `1080` @ `60 fps` | `src/media/capture_ingest.blood` |
| `READY_TIMEOUT_MS` | `2000 ms` | `src/media/capture_ingest.blood` |
| `FFPROBE_TIMEOUT_NS` | `30 s` (`30000000000` ns) | `src/media/capture_ingest.blood` |
| `FFMPEG_TIMEOUT_NS` | `300 s` (`300000000000` ns) | `src/media/capture_ingest.blood` |
| `PROBE_MAX_OUTPUT_BYTES` | `65536` bytes (`64 KiB`) | `src/media/capture_ingest.blood` |
| `FAL_TIMEOUT_MS` | `900000 ms` (`900 s`) | `src/media/fal_client.blood` |
| `FAL_MAX_STATUS_BYTES` | `1048576` bytes (`1 MiB`) | `src/media/fal_client.blood` |
| `FAL_MAX_AUDIO_BYTES` | `134217728` bytes (`128 MiB`) | `src/media/fal_client.blood` |
| `FAL_MAX_STREAM_READS` | `5` | `src/media/fal_client.blood` |

### Verifier, Preview, Final Render & QA Gates

| Constant | Value | Module |
| :--- | :--- | :--- |
| `DEFAULT_STILL_SPP` / `WIDTH` × `HEIGHT` | `8` SPP, `640` × `360` | `src/pipeline/verifier.blood` |
| `MAX_PROBE_CLIP_RATIO` | `0.25` | `src/pipeline/verifier.blood` |
| `OVERRIDE_MAX_BYTES` | `8192` bytes (`8 KiB`) | `src/pipeline/verifier.blood` |
| `LINT_TIMEOUT_NS` / `STILL_TIMEOUT_NS` / `PICK_TIMEOUT_NS` | `60 s` / `120 s` / `30 s` | `src/pipeline/verifier.blood` |
| `PREVIEW_TIMEOUT_NS` / `DRAFT_TIMEOUT_NS` | `600 s` / `300 s` | `src/pipeline/runner.blood` |
| `RENDER_TIMEOUT_NS` / `QA_TIMEOUT_NS` | `3600 s` / `120 s` | `src/pipeline/runner.blood` |
| `RUNNER_MAX_OUTPUT_BYTES` / `HASH_CHUNK_BYTES` | `64 KiB` / `1 MiB` | `src/pipeline/runner.blood` |
| `DEFAULT_RENDER_SPP` / `DEFAULT_RENDER_BOUNCES` | `64` SPP / `8` bounces | `src/pipeline/runner_render.blood` |
| `DEFAULT_LUFS_MIN` .. `DEFAULT_LUFS_MAX` | `-24.0` .. `-12.0` LUFS | `src/pipeline/runner_render.blood` |
| `DEFAULT_TRUE_PEAK_MAX_DB` | `-1.0` dBTP | `src/pipeline/runner_render.blood` |
| `DEFAULT_FLASH_HZ_MAX` / `HARD_FLASH_HZ_CEILING` | `2.0` / `3.0` flashes/s | `src/pipeline/runner_render.blood` |

## 4. Naming-Sweep Audit Snapshot (`b6fd3c0`)

This snapshot records actual matches across non-`.git` / non-`.blood` files (it intentionally does **not** claim zero residual legacy references while pre-rename internal identifiers remain):

| Scope | Files with Matches | Matching Lines | Classification |
| :--- | :--- | :--- | :--- |
| `blooddotdemo` (anywhere) | `0` | `0` | Absent from tracked workspace files. |
| `src/` (`bdd` / `bdd.*`) | `45` | `341` | Active pre-rename internal Blood namespaces, `bdd_bin` fields, and comments. Zero `.bdd/` directory strings. |
| `tests/` (`bdd` / `bdd.*`) | `5` | `13` | Active pre-rename internal Blood namespaces and test fixture prefix (`acp-bdd-bin`). Zero `.bdd/` directory strings. |
| `.bsq/` & `.github/workflows/bsq-issue-guard.yml` | `2` | `11` | Intentional CI attestation guard schema (`bsq.attestation_keys.v1`, `bsq.cto_spec_receipt.v1`). |
| `package.blood:5` | `1` | `1` | Manifest entry point (`entry: "bdd.main"`), paired with `src/` namespace. |
| `.gitignore:6` | `1` | `1` | Legacy directory ignore rule (`.bdd/`). |
| `SECURITY.md:16` | `1` | `1` | Historical/pre-rename symbol references (`bdd.harness.guard_begin`, `bdd.board.confine`). |
| `skills/bloodcap-capture/SKILL.md:21` | `1` | `1` | Pre-rename symbol reference (`bdd.media.exchange_action`). |
| `skills/bdd-director/` | `1` (dir) | — | Pre-rename directory name (referenced as `skills/cutaway-director/SKILL.md` in `SPEC.md` and `ADR-002`). |
| `docs/sdr/SDR-001-acp-claude-confinement-and-cas-rollback.md` | `0` (`bdd.board.*`) | `0` | Updated in this change to cite symbol names (`snapshot`, `confine`) with a pre-rename internal-namespace note. |

## 5. Reproducing Hardware Render Benchmarks

On an Apple Silicon macOS 15+ (`arm64`) host with the isolated Blood `0.0.23` Bloodshot workspace and OIDN 2.5.1 installed:

```sh
cutaway doctor
cutaway preview --mode keyframes --spp 8 --size 640x360
BLOODSHOT_GPU_INFO=1 cutaway render dist/demo.mp4 --preset print --spp 64 --bounces 8 --denoise oidn
```

Inspect `.cutaway/render-receipt.json` for `gpu_info`, `qa` (`flashes_per_s`, `integrated_lufs`, `true_peak_db`, `clipped_samples`), and SHA-256 digests (`output_sha256`, `binary_sha256`, `params_override_sha256`, `cas_digests`). When optional Telltale UDS metrics are enabled, `src/telemetry/telltale.blood` emits `cutaway_wave_duration_ms`, `cutaway_render_frame_ms`, `cutaway_render_spp`, `cutaway_qa_lufs`, and `cutaway_qa_flashes_per_s`.
