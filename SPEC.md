# Cutaway (`cutaway`) — MVP v0.1 Technical Specification

**Status:** Locked MVP Specification (Reconciled with live `src/` and Blood `0.0.28`)
**Date:** 29 December 2026 (updated 31 December 2026)
**CLI Version:** `0.1.0` (`package.blood`, `src/main.blood`)
**Target Host:** macOS 15+ on Apple Silicon (`arm64`, MetalRT + AVFoundation)
**Implementation Language:** 100% Pure Blood `0.0.28` (zero Python/Node runtime dependencies)
**Related Docs:** [ARCHITECTURE.md](ARCHITECTURE.md) | [QUICKSTART.md](QUICKSTART.md) | [SECURITY.md](SECURITY.md) | [docs/THREAT_MODEL.md](docs/THREAT_MODEL.md) | [ADR-001](docs/adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md) | [ADR-002](docs/adr/ADR-002-parameter-first-low-spp-keyframe-workflow.md) | [SDR-001](docs/sdr/SDR-001-acp-claude-confinement-and-cas-rollback.md) | [SDR-002](docs/sdr/SDR-002-fal-ssrf-and-managed-capture-subprocesses.md)

## 1. Executive Summary & Locked Architectural Decisions

`Cutaway` (`cutaway`) is a standalone, pure-Blood multi-agent Product Demo studio CLI built around a **Shared Whiteboard** architecture. Given a natural-language product demo prompt and a target WebApp URL, `cutaway` orchestrates specialist coding agents (`agy` via Agent Client Protocol or `claude -p`) to author a beat-locked script and storyboard, capture live interactions via `ahmedh01/bloodcap` MCP (native AVFoundation MP4/MOV exports + 1920x1080 PNG keyframes), build procedural 3D scenes, OpenPBR materials, and studio lighting in `anomalyco/bloodshot`, pair offline **Bloodsynth** `BeatGrid`-synced music/SFX stems with Fal.ai 48 kHz voiceover TTS, and compile a verified standalone native Apple Silicon film binary. Once autonomous code generation reaches `CLEAN` verification, the human operator triggers `cutaway preview` and `cutaway render` on demand to scrub or path-trace the final 1080p60 video on Mac MetalRT GPU.

| Decision Axis | Locked MVP v0.1 Choice | Rationale & Constraints |
| :--- | :--- | :--- |
| **1. Project Topology** | Standalone pure-Blood app (`cutaway`) | Ships embedded SQLite WAL whiteboard (`.cutaway/whiteboard.db`, schema **v2**); targets `<= 450` non-blank LOC per `.blood` module (`<= 600` hard ceiling). |
| **2. Agent Harness** | Pluggable **`agy` (ACP v1 over stdio)** or **`claude -p`** | ACP JSON-RPC 2.0 stdio client for `agy` (or `claude -p --setting-sources user`) plus local stdio Whiteboard MCP server (`cutaway mcp-board`). |
| **3. Capture Target** | **Native macOS capture** (`ahmedh01/bloodcap` MCP) | Connects to `/Applications/BloodCap.app/Contents/MacOS/bloodcap mcp` (or `$BLOODCAP_BIN`) over `pkg/jsonrpc` stdio; ingests native AVFoundation MP4/MOV + 1920x1080 PNG keyframes. |
| **4. WebApp-in-3D Strategy** | Static PNGs on 3D `Material3D` + analytical 4-corner `Stage.video_clipped` | Avoids fragile KLT optical tracking: `Scene3D` renders bevelled 3D device frames on MetalRT, while live video clips project analytically onto `Stage`. |
| **5. 3D Modelling Stack** | **Native `bloodshot` geometry only** (`Mesh3D`, `SdfGrid`, `.glb`) | Drops `bloodscreen` (Windows 11 only) and skips `bloody3d`/`sculptis`. All meshes use SI metres (`1.0 = 1 m`) with bevelled edges. |
| **6. Project Output Mode** | **Full multi-file 3D `.blood` projects** (`Scene<Rig>`) | Compiles to a standalone `bloodshot` binary supporting MetalRT, `ShaderStamp`, `--set` `FilmParams`, and **bloodshot-moonshot** tuning flags. |
| **7. Audio & Caption Sync** | **Bloodsynth** offline stems + **Fal.ai** voiceover TTS (`--audio-backend auto\|bloodsynth\|fal`) | Default `auto` uses offline Bloodsynth (`~/.local/bin/bloodsynth`) for music beds, transitions, Foley, and `BeatGrid`-synced UI SFX, keeping Fal/TTS (`elevenlabs/tts/eleven-v4`) strictly for voiceover and `word_cues`. |
| **8. Human Control Loop** | **Autonomous prompt-to-verified-code**; manual `cutaway preview` & `cutaway render` | `cutaway build` stops after Wave 4 verification passes; operator runs `cutaway preview` and `cutaway render` explicitly. |

## 2. Non-Goals (MVP v0.1 Exclusions)

1. **Windows Desktop Recording:** `tuancookiez-hub/bloodscreen` is excluded permanently (Windows 11 Win32/DXGI/MediaFoundation only). macOS capture uses `ahmedh01/bloodcap` MCP.
2. **External 3D / 2.5D Engines:** `sylvanismm/bloody3d`, `QromaDigital/sculptis`, `bloodshot project` JSON-only timelines, and `code-a-man/bediz` are excluded from MVP v0.1.
3. **Interactive Mid-Pipeline Prompts During `cutaway build`:** Wave 1–4 execution runs headlessly without blocking on TTY approvals.
4. **Multi-Aspect Auto-Reflow:** MVP v0.1 targets `16:9` HD (`960x540 pt` at `2x` = `1920x1080 px @ 60 fps`). Vertical `9:16` and square `1:1` reflows are v0.2.

## 3. System Architecture & Toolchain Isolation

### 3.1 Compiler Pin Bridging (`0.0.28` Orchestrator vs. `0.0.23` Film Workspace)

- **Orchestrator Binary (`cutaway`):** Compiles on **Blood `0.0.28`** (`package.blood`: `toolchain: "0.0.28"`, entry `cutaway.main`) using first-party packages `bsqlite`, `toml`, `mcp`, `mcp.stdio`, `jsonrpc`, and `http`.
- **Film Workspace (`~/.cache/cutaway/bloodshot/`):** Provisioned with Bloodshot's pinned `.toolchain/blood-0.0.23-f3fc22cb0/` toolchain (`scripts/BLOOD_SHA = f3fc22cb0beab5bef698feaf274a7d472deb61af`, overridable via `$CUTAWAY_BLOODSHOT_DIR`). Generated modules (`film/*.blood`) are staged atomically into `<bloodshot_root>/src/examples/studies/<demo_slug>/` (`src/pipeline/verifier_stage.blood`) before `./scripts/bloodshot verify`.
- **`0.0.23` Verify & Catalogue Boundary:** Subprocess calls from `cutaway mcp-board` into `./scripts/bloodshot` validate arguments strictly (no leading `-`, no control bytes), enforce timeouts (`30 s` for `catalog`, `120 s` for `verify`), cap captured `stdout`/`stderr` at `8 KiB` (`8192` bytes) per stream, and cache catalogue responses under `.cutaway/cache/bloodshot-catalog/` (`1 h` TTL, fingerprint-keyed, symlink-safe; [ADR-001](docs/adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md)).

### 3.2 End-to-End Execution Flow

```text
User Prompt + WebApp URL (`demo.toml` or `cutaway build`)
  │
  ▼
[cutaway Orchestrator (Blood 0.0.28)] ◄══► [.cutaway/whiteboard.db (SQLite WAL v2 + CAS)]
  │                                            ▲
  ├──► Wave 1: Producer Agent ─────────────────┤ (Writes `film/spec.blood` + shot slots)
  │
  ├──► Wave 2 (Parallel Fan-Out in `.cutaway/stage/<slot_id>/`, serial atomic commit):
  │      ├─► Capture Agent (`bloodcap mcp` idioms -> `film/captures.blood`)
  │      ├─► 3D Geometry Agent (`Mesh3D` / `SdfGrid` SI metres -> `film/geo.blood`)
  │      ├─► Materials Agent (OpenPBR `Material3D` / `Weathering` -> `film/materials.blood`)
  │      └─► Audio Agent (Bloodsynth cue sheets + Fal TTS `word_cues` -> `film/audio.blood`)
  │
  ├──► Wave 3 (Sequential Scene Wiring):
  │      ├─► Lighting & Camera Agent (3-point rig + HDRI + `Camera3D` -> `film/lighting.blood`)
  │      └─► Compositor Agent (`Scene<Rig>`, `Stage.video_clipped`, `TextReveal`, AgX -> `film/main.blood`)
  │
  ├──► Wave 4 (Deterministic Verification & Parameter-First Visual Critic):
  │      ├─► `prelint.blood` (v5 craft rules) + `verifier_stage.blood` + `bloodshot verify` + `--lint --json`
  │      ├─► Low-SPP keyframe stills (`8 SPP`, `640x360`), `probe`, `scout`, 5-point parallel `--pick`
  │      └─► Visual Critic (Tier 3 staged `.cutaway/params.override.tmp.json`; max 2 slot bounces)
  │
  ▼
Verified Native Binary (`.cutaway/bin/<slug>`) + `.cutaway/stills/contact_sheet.png`
  │
  ├──► Human Command: `cutaway preview` (`interactive` | `keyframes` | `draft` | `sheet`)
  └──► Human Command: `cutaway render`  (Mac MetalRT + OIDN 2.5.1 + `--temporal-merge` / `--ris-candidates` + `qa --flicker --json`)
```

## 4. Shared Whiteboard Specification (`.cutaway/whiteboard.db`)

### 4.1 Concurrency & Anti-Contention Invariants

1. **RO/RW SQLite WAL Split & Single-Writer Actor:** Read paths use `open_board_ro` (`busy_timeout = 5000 ms`, bounded `Busy` retry up to `BOARD_OPEN_MAX_ATTEMPTS = 55`, never creating files or running migrations). Write paths funnel through `open_board_rw` (`WAL`, `synchronous = NORMAL`, `foreign_keys = ON`, `busy_timeout = 5000 ms`, schema **v2**) via a bounded MPSC channel (`QUEUE_CAPACITY = 64`). Agents access the board strictly via `cutaway mcp-board`.
2. **Optimistic Compare-and-Swap (`expected_rev`):** Commits verify `slots.rev = expected_rev` inside `BEGIN IMMEDIATE`; mismatches return `StaleRevision`.
3. **Prefix-Stable `<= 8 KiB` 5-Field Receipts:** Both `board_get_lease` (`LEASE_CONTEXT_MAX_BYTES = 8192`) and prompts (`PROMPT_MAX_BYTES = 8192`) exchange single-line 5-field receipts (`shot_id`, `domain`, `artifact_sha256`, `metrics_json <= 1024 B`, `verdict`) in fixed key order with deterministic SQL sorting.
4. **Strict 1-Agent-Per-File Ownership (`owned_files`) & `film/` Path Contract:** Every writable slot owns one `film/`-relative path (`.blood`, `.json`, `.toml`, `.md`); read-only Critic owns `""`. `guard_begin` snapshots `film/` via `O_NOFOLLOW` (`FILM_MAX_FILE_BYTES = 4 MiB`, `CAS_MAX_BLOB_BYTES = 256 MiB`); `guard_end` removes planted symlinks/non-regular entries/unsafe extensions and restores out-of-scope files atomically.

### 4.2 SQLite Schema (v2 — `src/board/schema.blood`)

```sql
CREATE TABLE project_meta (
    demo_slug TEXT PRIMARY KEY, prompt TEXT NOT NULL, webapp_url TEXT NOT NULL,
    fps INTEGER NOT NULL DEFAULT 60, width_pt INTEGER NOT NULL DEFAULT 960,
    height_pt INTEGER NOT NULL DEFAULT 540, dpi_scale INTEGER NOT NULL DEFAULT 2,
    bpm REAL NOT NULL DEFAULT 120.0, duration_frames INTEGER NOT NULL,
    lufs_target REAL NOT NULL DEFAULT -16.5, created_at_ms INTEGER NOT NULL
);
CREATE TABLE shots (
    shot_id TEXT PRIMARY KEY, ordinal INTEGER NOT NULL UNIQUE,
    start_frame INTEGER NOT NULL, end_frame INTEGER NOT NULL,
    shot_kind TEXT NOT NULL CHECK (shot_kind IN ('Hero3DStaticScreen', 'Hero3DLiveVideo', 'FullBleedCapture', 'KineticTitle3D')),
    ui_route TEXT NOT NULL, narration_script TEXT NOT NULL, visual_brief TEXT NOT NULL,
    camera_brief TEXT NOT NULL, rev INTEGER NOT NULL DEFAULT 1
);
CREATE TABLE slots (
    slot_id TEXT PRIMARY KEY, shot_id TEXT,
    domain TEXT NOT NULL CHECK (domain IN ('Spec', 'Capture', 'Geo', 'Materials', 'Audio', 'Lighting', 'Composite', 'Verify')),
    owned_file TEXT NOT NULL,
    status TEXT NOT NULL CHECK (status IN ('Pending', 'Leased', 'Ready', 'Verified', 'Bounced', 'Failed')),
    lease_owner TEXT, artifact_sha256 TEXT, bounce_count INTEGER NOT NULL DEFAULT 0,
    last_error TEXT, rev INTEGER NOT NULL DEFAULT 1
);
CREATE TABLE receipts (
    receipt_id INTEGER PRIMARY KEY AUTOINCREMENT,
    slot_id TEXT NOT NULL REFERENCES slots(slot_id), shot_id TEXT,
    domain TEXT NOT NULL, artifact_sha256 TEXT NOT NULL,
    metrics_json TEXT NOT NULL,
    verdict TEXT NOT NULL CHECK (verdict IN ('Ready', 'Clean', 'ParamTuned', 'BounceSlot')),
    created_at_ms INTEGER NOT NULL
);
CREATE TABLE cas_assets (
    sha256 TEXT PRIMARY KEY,
    kind TEXT NOT NULL CHECK (kind IN ('ScreenshotPng', 'CaptureMov', 'CaptureWebm', 'AudioWav', 'TimestampsJson', 'StillPng', 'BloodModule')),
    rel_path TEXT NOT NULL, byte_size INTEGER NOT NULL, meta_json TEXT NOT NULL
);
```

### 4.3 Whiteboard MCP Tools (`cutaway mcp-board`)

Exposed over newline-delimited `stdio` via `pkg/mcp` + `pkg/mcp/stdio` + `pkg/jsonrpc`:

- `board_get_lease(slot_id)` — **Shipped (wired):** read-only WAL query returning lease, `expected_rev`, `project_meta`, `shots`, and latest 5-field receipts (`<= 8 KiB`).
- `board_register_asset(local_path, kind, meta_json?)` — **Shipped (wired):** accepts project-relative paths (e.g. `film/materials.blood`) or absolute paths strictly inside `project_dir`/`work_dir`; component `lstat`, `O_NOFOLLOW` read (`<= 256 MiB`), atomic write to `.cutaway/cas/<sha256>.<ext>`, inserts `cas_assets` row (v2 kinds include `BloodModule`).
- `board_bloodshot_catalog(query | queries, limit?)` — **Shipped (wired):** single `query` or batched `queries` (max `16`/call, `limit` `1..=100`, default `10`); `30 s` timeout, `8 KiB` cap, fingerprint-keyed `1 h` TTL disk cache.
- `board_check_module(slot_id)` — **Shipped (wired):** runs isolated `0.0.23` `./scripts/bloodshot verify <slug>` (`120 s` timeout, `8 KiB` per-stream cap); emits optional `cutaway_check_module_ms` to Telltale.
- `board_commit_receipt(slot_id, expected_rev, artifact_sha256, metrics_json, verdict)` — **Shipped (wired):** verifies `film/` ownership, `cas_assets` row + regular blob on disk, `metrics_json <= 1024 B`, and atomic `expected_rev` CAS (`MAX_BOUNCES = 2`).

## 5. Agent Harness Drivers (`agy` ACP & `claude -p`)

### 5.1 Driver A: Google Antigravity (`agy`) via ACP v1 (`src/harness/acp_{driver,transport,critic}.blood`) — **Shipped (wired)**

1. **Framing:** UTF-8 single-line JSON-RPC 2.0 on `stdin`/`stdout` (`ACP_MAX_LINE_BYTES = 1 MiB`); transcripts buffered boundedly under `.cutaway/logs/` (`ACP_MAX_STDOUT_LOG_BYTES = 2 MiB`, `ACP_MAX_STDERR_BYTES = 64 KiB`).
2. **Lifecycle (`orchestrator.blood:run_acp_slot`):** Sends `initialize` (`protocolVersion: 1`) → `session/new` (`cutaway_whiteboard` MCP pointing at `cutaway mcp-board --project <dir>`) → `session/prompt`. *(Note: the standalone `run_acp_worker` convenience wrapper in `acp_driver.blood` is **Staged (unwired)**.)*
3. **Permission Gate & Critic Extraction:** `decide_permission_fs` unwraps `call_mcp_tool` envelopes (including `kind: "execute"`) strictly for the 5 `cutaway_whiteboard` `board_*` tools, validates paths via `lstat` (`has_no_symlink_below`), restricts writes to leased `owned_file`/`.cutaway/tmp/`, allows only vetted read-only CLI invocations (`blood`, `./scripts/bloodshot`, `ffmpeg`, `afconvert`), and tears down via `abort_live` on failure. `acp_critic.blood` extracts structured Critic verdicts from `agent_message_chunk` (never treating `stopReason: "end_turn"` as a verdict).

### 5.2 Driver B: Headless Claude Code (`claude -p`, `src/harness/claude_driver.blood`) — **Shipped (wired)**

- Spawns `claude -p "<prompt>" --output-format stream-json --verbose --setting-sources user --mcp-config .cutaway/mcp.json --allowedTools "Read,Edit,Write,Bash,mcp__cutaway_whiteboard__*"` inside `own_group: true`, `detached: false`, `CLAUDE_TIMEOUT_NS = 300 s`, `CLAUDE_MAX_STDOUT_BYTES = 8 MiB`.
- `--setting-sources user` blocks untrusted target-repo `.claude/settings.json` hooks and `.mcp.json` files.
- `.cutaway/work/.claude/skills` is symlinked relatively to `../.agents/skills` (refusing `LinkState.Foreign`).

## 6. Generated Bloodshot Film Package Contract (`film/`)

Every slot writes one file under `film/`, staged atomically into `<bloodshot_root>/src/examples/studies/<demo_slug>/` (`src/pipeline/verifier_stage.blood`) for Bloodshot `0.0.23` compilation. Wave 2–3 private helpers/consts use slot prefixes (`cap_`, `geo_`, `mat_`, `aud_`, `lit_`, `comp_`) to avoid collisions in the shared `film` namespace.

| File | Wave / Owner | `slots.domain` | `ParamDomain` | Exported Symbols & Invariants |
| :--- | :--- | :--- | :--- | :--- |
| `film/spec.blood` | Wave 1: Producer | `Spec` | `Edit` | `DemoParams`, `bind_controls`, `beat_grid()`, `cuts()`, `ShotId`, `960x540 pt` (`2x` → `1920x1080`), SI-metre quad dimensions. |
| `film/captures.blood` | Wave 2a: Capture | `Capture` | `Edit` | `CapturePlates` (`VideoSource` handles + static `1920x1080` PNGs), click timestamps `(t_ns, u, v)`; prefix `cap_`. |
| `film/geo.blood` | Wave 2b: Geometry | `Geo` | `Geo` | `DemoGeo`, `build_geometry` in SI metres (`Mesh3D.beveled`, `creased_normals`, `decimated`, `Ember3D`/`DbmArc`/`Discharge3D`); prefix `geo_`. |
| `film/materials.blood` | Wave 2c: Materials | `Materials` | `Look` | `DemoMaterials`, `build_materials`: OpenPBR `Material3D` (`clearcoat`, `thin_thickness`, `Weathering`, `emissive_map`, avoids default `roughness: 0.55`); prefix `mat_`. |
| `film/audio.blood` | Wave 2d: Audio | `Audio` | `Audio` | `WordCue`, `word_cues()`, `build_mix`: 48 kHz PCM16 stems (Bloodsynth offline cue sheets + Fal TTS `word_cues` under `auto`), `MixGraph`, `-16.5 LUFS`, `-1.6 dBTP`; prefix `aud_`. |
| `film/lighting.blood` | Wave 3a: Lighting | `Lighting` | `Camera` | `pose_camera`, `light_scene` (3-point rig + HDRI + optional `AirBox3D` + `Trace3D { candidates, neighbours }` ReSTIR DI), `project_screen_quad`, no `Smoothstep`; prefix `lit_`. |
| `film/main.blood` | Wave 3b: Compositor | `Composite` | `All` | `Rig` (`Painter`), `CanvasSpec { deep: true, shutter_samples: SubSamples(1u8) }` for 3D (`8u8` for 2D), `Stage.video_clipped`, `TextReveal`, AgX `CinemaGrade` (`studio_neutral`/`apple_dark`/`agx_ocio`/`print_65mm`), `run_parametric_cli`; prefix `comp_`. |
| *(read-only: `""`)* | Wave 4: Visual Critic | `Verify` | `All` | Inspects contact sheet, `--pick`, `--dump-layout`, `--params`; emits `Clean`, `ParamTuned` (`override_json`), or `BounceSlot`. |

`owned_file_of` in `src/harness/prompts.blood` is aligned to `film/`-prefixed paths, matching `src/board/seed.blood`, `src/harness/driver.blood`, and `src/board/mcp_tools.blood`. Slot stage → `ParamDomain` mapping lives in `param_domain_of_slot`.

### 6.1 MVP WebApp-in-3D Strategy

1. **Static Hero & Macro Shots (`Hero3DStaticScreen`):** High-DPI `1920x1080` PNG keyframes uploaded into `Geometry3D` via `encoded_image` and bound to `Material3D` (`clearcoat: 0.3`, `coat_roughness: 0.08`) on bevelled `Mesh3D.panel()`.
2. **Live Interactive Workflow Shots (`Hero3DLiveVideo` & `FullBleedCapture`):** Analytical 4-corner `project_screen_quad` + `Stage.video_clipped` (`VideoSource.open`), keeping video plates out of `Geometry3D`'s static image bank and eliminating fragile KLT tracking.

## 7. Capture & Audio Pipelines

### 7.1 Native Capture Pipeline (`ahmedh01/bloodcap` MCP) — **Staged (unwired)**

1. **Readiness & Managed `own_group` Lifecycle (`src/media/capture_ingest.blood`):** `validate_http_url`, `poll_ready`, direct-argv `start_argv` (no shell metacharacters), `start_options` (`own_group: true`, `detached: false`), `ensure_ready`/`stop_server` (`IoChild.abort()`), `verify_capture_info` (`h264`/`hevc`/`prores` 1080p60), `verify_png_1080p`, and optional `ingest_mov` (all-intra ProRes 422 HQ `.partial.mov` + `ffprobe` + atomic rename).
2. **MCP Driver (`src/media/bloodcap_client.blood`):** Drives `/Applications/BloodCap.app/Contents/MacOS/bloodcap mcp` (or `$BLOODCAP_BIN`) over `pkg/jsonrpc` stdio (`1 MiB` frame cap, `30 s` RPC timeout): `list_screens`, `record_start` (`lead_mouse: true`), `mouse_to`, `record_pause`/`resume`/`stop`, `record_status`, `export_video` (`mp4`/`mov`), `export_status`. Only `resolve_bloodcap_bin` is **Shipped (wired)** in `src/cli/doctor.blood`.

### 7.2 Bloodsynth Offline Audio & Fal.ai Voiceover (`--audio-backend`)

- **Bloodsynth (`src/media/bloodsynth_client.blood`, `src/media/wav_mux.blood`):** Standalone binary at `~/.local/bin/bloodsynth` (or `$BLOODSYNTH_BIN`). Supports `sound list`, `sound sheet <cue_json> <out_wav> [--master]`, `sound measure <cue_json> [--master]`, and `place <project_json> <place_json>` via direct `argv` with strict path validation (`60 s`/`10 s` timeouts, `1 MiB` stdout cap). `wav_mux.float32_wav_to_pcm16` converts stereo 48 kHz IEEE float32 WAVs (format tag 3) into canonical 44-byte-header PCM16 WAVs (format tag 1) for Bloodshot `load_wav`. Path/version detection is **Shipped (wired)** in `doctor.blood`; synthesis calls are **Staged (unwired)**.
- **Fal.ai Queue (`src/media/fal_client.blood`) — Staged (unwired):** Calls `https://queue.fal.run/<endpoint>` (`elevenlabs/tts/eleven-v4` with `pcm_48000` + `timestamps: true`, `fal-ai/kokoro/american-english`, `elevenlabs/music/v2.5`, `elevenlabs/sound-effects/v3`). `validate_download_url` enforces HTTPS-only, port `443`, DNS labels (blocking IP literals), and `fal.media`/`*.fal.media`/`fal.run`/`*.fal.run` allowlist; `download(url)` omits `Authorization` and does not follow redirects. Response caps: `1 MiB` status, `128 MiB` audio.

## 8. Wave 4 Verification & Bloodshot-Moonshot Tuning

1. **Tier 1 — Static Pre-Lint & Compiler Gate (`Shipped (wired)`):** `prelint.blood` scans `film/*.blood` (symlink-safe, `1 MiB` cap) for 8 v5 craft rules (`prelint_smoothstep_camera`, `prelint_default_roughness`, `prelint_missing_cinemagrade`, `prelint_unbeveled_box`, `prelint_double_shutter_tap`, `prelint_liquid_dispersion`, `prelint_flat_obj_normals`, `prelint_unmapped_emission`), then `verifier_stage.blood` stages files into `<bloodshot_root>/src/examples/studies/<demo_slug>/`, followed by `./scripts/bloodshot verify <slug>` and `./target/<slug> --lint --json`.
2. **Tier 2 — Low-SPP Keyframes & Parallel 5-Point Probes (`Shipped (wired)`):** Renders `BLOODSHOT_SPP=8` `640x360` stills (`--scale 1`), assembles `.cutaway/stills/contact_sheet.png`, runs `bloodshot probe` and `scout`, and sweeps 5 `--pick` rays in parallel on 3D shots.
3. **Tier 3 — Parameter-First Visual Critic (`Shipped (wired)`, max 2 bounces):** Stages `ParamTuned` overrides in `.cutaway/params.override.tmp.json`, verifies via `--params-json` still render, and promotes atomically to `.cutaway/params.override.json` only on exit 0. Structural defects emit `BounceSlot` (`MAX_BOUNCES = 2`).

## 9. CLI Specification (`src/cli/{args,config,doctor}.blood`)

- **`cutaway doctor`:** 11 checks (`macOS 15+ arm64`, `MetalRT device`, `clang -std=c23`, `Bloodshot 0.0.23 workspace`, `OIDN 2.5.1`, `BloodCap`, `Bloodsynth`, `ffmpeg`, `afconvert`, `FAL_KEY`, `agent harness`).
- **`cutaway build`:** `--prompt`, `--url`, `--name`, `--duration`, `--harness agy|claude`, `--audio-backend auto|bloodsynth|fal`, `--concurrency`, `--telltale-uds`, `--no-telltale` (plus parsed-only `--cdp-url`, `--storage-state`, `--draft-audio`). Progress emits as plain single-line `stderr` records (no `pkg/tui`).
- **`cutaway preview`:** `--mode interactive|keyframes|draft|sheet`, `--shot`, `--spp` (default `8`), `--size` (default `640x360`), `--set <key=value>`, `--save-params`, `--telltale-uds`, `--no-telltale`.
- **`cutaway render [output]`:** `--preset print|master|social-x|prores`, `--spp` (default `64`), `--bounces` (default `8`), `--denoise oidn|builtin`, `--temporal-merge <0..=4>` (default `1`), `--ris-candidates <n>` (`BLOODSHOT_RIS_CANDIDATES`), `--from`/`--to`, `--telltale-uds`, `--no-telltale`. Runs mandatory `./scripts/bloodshot qa <output> --flicker --json` (`<= 2.0` flashes/s, ceiling `3.0`/s; `-24.0..-12.0 LUFS`; `<= -1.0 dBTP`; `0` clips) and writes `.cutaway/render-receipt.json` atomically.
- **`cutaway mcp-board --project <dir>`:** Serves the 5 Whiteboard MCP tools over `stdio` JSON-RPC.

## 10. Live Repository Layout & Implementation Status

```text
cutaway/
├── package.blood                     # Blood 0.0.28 manifest (bsqlite, toml, mcp, mcp.stdio, jsonrpc, http)
├── demo.example.toml                 # Demo config example (check [audio].backend note in QUICKSTART.md)
├── skills/
│   ├── bdd-director/SKILL.md         # Pre-rename director skill path
│   └── bloodcap-capture/SKILL.md     # ahmedh01/bloodcap MCP stdio skill
├── src/
│   ├── main.blood                    # CLI entry & capability wiring (`Shipped (wired)`)
│   ├── cli/{args,config,doctor}.blood          # Parser, demo.toml, 11 host checks (`Shipped (wired)`)
│   ├── board/{schema,store,cas,seed,catalog_batch,mcp_catalog_cache,mcp_server,mcp_stdio,mcp_tools,mcp_validate}.blood # (`Shipped (wired)`)
│   ├── harness/{driver,acp_driver,acp_transport,acp_critic,claude_driver,prompts}.blood # (`Shipped (wired)`; `run_acp_worker` wrapper unwired)
│   ├── media/{bloodcap_client,bloodsynth_client,capture_ingest,fal_client,wav_mux}.blood # (`Staged (unwired)`, except doctor path/version resolvers)
│   ├── pipeline/{bloodshot_path,orchestrator,orchestrator_part2,orchestrator_staging,orchestrator_verify,prelint,verifier,verifier_stage,runner,runner_preview,runner_render}.blood # (`Shipped (wired)`)
│   ├── pipeline/camera_rig.blood               # Analytical spring-damped 3D rig helpers (`Staged (unwired)`)
│   └── telemetry/telltale.blood                # Optional UDS `/v1/ingest` metrics (`Shipped (wired)`)
└── tests/                                      # Integration & unit tests (plus sibling `*_tests.blood` in `src/`)
```

See [ARCHITECTURE.md](ARCHITECTURE.md#control--subsystem-status-shipped-wired-vs-staged-unwired) and [SECURITY.md](SECURITY.md) for the complete control-by-control **Shipped (wired)** vs **Staged (unwired)** table.
