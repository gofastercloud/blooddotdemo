# Cutaway (`cutaway`) — MVP v0.1 Technical Specification

**Status:** Locked MVP Specification (Ready for Jugular DAG Decomposition)
**Date:** 29 December 2026
**Target Host:** macOS 15+ on Apple Silicon (`arm64`, MetalRT + AVFoundation)
**Implementation Language:** 100% Pure Blood (zero Python/Node runtime dependencies)
**CLI Binary:** `cutaway` (standalone project built via Jugular)
**Related Docs:** [ARCHITECTURE.md](ARCHITECTURE.md) | [SECURITY.md](SECURITY.md) | [docs/THREAT_MODEL.md](docs/THREAT_MODEL.md) | [ADR-001](docs/adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md) | [ADR-002](docs/adr/ADR-002-parameter-first-low-spp-keyframe-workflow.md) | [SDR-001](docs/sdr/SDR-001-acp-claude-confinement-and-cas-rollback.md) | [SDR-002](docs/sdr/SDR-002-fal-ssrf-and-managed-capture-subprocesses.md)

## 1. Executive Summary & Locked Architectural Decisions

`Cutaway` (`cutaway`) is a standalone, pure-Blood multi-agent Product Demo studio CLI built around a **Shared Whiteboard** architecture. Given a natural-language product demo prompt and a target WebApp URL, `cutaway` autonomously orchestrates specialist coding agents (`agy` via Agent Client Protocol or `claude -p`) to write a beat-locked script and storyboard, capture live interactions via `ahmedh01/bloodcap` MCP (native AVFoundation MP4/MOV exports + 1920x1080 PNG keyframes), author procedural 3D hardware/environment scenes, OpenPBR materials, and studio lighting in `anomalyco/bloodshot`, synthesise 48 kHz word-timed audio via `fal.ai`, and compile a verified, standalone ~5 MB native Apple Silicon film binary. Once autonomous code generation reaches `CLEAN` verification, the human operator triggers `cutaway preview` and `cutaway render` on demand to scrub or path-trace the final 1080p60 video on Mac MetalRT GPU.

| Decision Axis | Locked MVP v0.1 Choice | Rationale & Constraints |
| :--- | :--- | :--- |
| **1. Project Topology** | Standalone pure-Blood app (`cutaway`), built by **Jugular** | Ships its own embedded SQLite WAL whiteboard (`.cutaway/whiteboard.db`); enforces `<= 450 LOC` per `.blood` file to clear Jugular's `550 LOC` preflight gate. |
| **2. Agent Harness** | Pluggable **`agy` (ACP over stdio)** or **`claude -p`** | `cutaway` acts as an ACP JSON-RPC 2.0 stdio client for `agy` (or spawns `claude -p --setting-sources user`) and exposes a local stdio Whiteboard MCP server. |
| **3. Capture Target** | **Native macOS capture** (`ahmedh01/bloodcap` MCP) | Connects to `/Applications/BloodCap.app/Contents/MacOS/bloodcap mcp` (or `$BLOODCAP_BIN mcp`) over `pkg/jsonrpc` stdio (`list_screens`, `record_start` with `lead_mouse=true`, `mouse_to`, `record_pause`/`resume`/`stop`, `record_status`, `export_video`, `export_status`) and ingests native AVFoundation MP4/MOV exports + 1920x1080 PNG keyframes. |
| **4. WebApp-in-3D Strategy** | Static PNGs on 3D `Material3D` + Analytical 4-corner `Stage.video_clipped` projection | Avoids fragile KLT optical tracking: `Scene3D` renders bevelled 3D device frames on MetalRT, while live video clips project analytically from `Camera3D` pose onto `Stage`. |
| **5. 3D Modelling Stack** | **Native `bloodshot` geometry only** (`Mesh3D`, `SdfGrid`, `.glb`) | Drops `bloodscreen` (Windows 11 only) and skips `bloody3d`/`sculptis` (CPU/WASM overlap). All meshes use SI metres (`1.0 = 1 m`) with bevelled edges. |
| **6. Project Output Mode** | **Full multi-file 3D `.blood` projects only** (`Scene<Rig>`) | Every demo compiles to a standalone ~5 MB `bloodshot` binary supporting MetalRT, `ShaderStamp`, and `--set` `FilmParams`. (2.5D-only work belongs to external tools like `code-a-man/bediz`.) |
| **7. Audio & Caption Sync** | **Fal.ai REST Queue** (`elevenlabs/tts/eleven-v4` + `music/v2.5` + `sfx/v3`) | `pcm_48000` + `timestamps: true` gives zero-resample 48 kHz WAVs and exact word timings for kinetic `TextReveal` captions + Bloodshot BS.1770-4 `MixGraph` ducking. |
| **8. Human Control Loop** | **Autonomous prompt-to-verified-code**; manual `cutaway preview` & `cutaway render` | `cutaway build` runs Waves 1–4 autonomously until CPU `--lint` + Critic keyframe stills pass; operator runs `cutaway preview` and `cutaway render` explicitly. |

## 2. Non-Goals (MVP v0.1 Exclusions)

1. **Windows Desktop Recording**: `tuancookiez-hub/bloodscreen` is excluded permanently (Windows 11 Win32/DXGI/MediaFoundation only). macOS capture is handled exclusively via `ahmedh01/bloodcap` MCP.
2. **External 3D / 2.5D Engines**: `sylvanismm/bloody3d` (untested on macOS, CPU-only), `QromaDigital/sculptis` (single-threaded Node WASM on macOS), `bloodshot project` JSON-only NLE timelines, and `code-a-man/bediz` (CPU Node Canvas 2D/Lottie engine) are excluded from MVP v0.1.
3. **Interactive Mid-Pipeline Prompts During `cutaway build`**: Wave 1–4 execution runs headlessly from prompt + URL to a verified binary without blocking on interactive TTY approvals.
4. **Multi-Aspect Auto-Reflow**: MVP v0.1 targets `16:9` HD (`960x540 pt` at `2x` = `1920x1080 px @ 60fps`). Vertical `9:16` and square `1:1` layout reflows are v0.2.

## 3. System Architecture & Toolchain Isolation

### 3.1 Compiler Pin Bridging (`0.0.26` Orchestrator vs. `0.0.23` Film Workspace)

As of 29 December 2026, Jugular builds pure-Blood projects on **Blood `0.0.26`**, whereas `anomalyco/bloodshot` (`v0.1.1`) pins **Blood `0.0.23`** (`scripts/BLOOD_SHA = f3fc22cb0beab5bef698feaf274a7d472deb61af`). To prevent compiler version skew:

- **Orchestrator Binary (`cutaway`)**: Compiles on **Blood `0.0.26`** using first-party packages (`bsqlite`, `toml`, `mcp`, `mcp.stdio`, `jsonrpc`, `http`, plus planned `tui`/`diff` where needed). Capture runs via the external `ahmedh01/bloodcap` MCP binary over `pkg/jsonrpc` stdio.
- **Film Workspace (`.cutaway/bloodshot-ws/`)**: `cutaway doctor` / `cutaway init` provisions a cached Bloodshot workspace symlinked to `~/.cache/cutaway/bloodshot/` with its pinned `.toolchain/blood-0.0.23-f3fc22cb0/` toolchain (`scripts/BLOOD_SHA = f3fc22cb0beab5bef698feaf274a7d472deb61af`). All generated demo modules (`film/*.blood`) compile exclusively through that isolated toolchain subprocess until `anomalyco/bloodshot` merges its upstream `0.0.26` bump.
- **`0.0.23` Verify & Catalogue Boundary**: Subprocess calls from `cutaway mcp-board` into `./scripts/bloodshot` run with strict argument validation (no leading `-`, no control bytes), explicit timeouts (`30 s` for `catalog`, `120 s` for `verify`), and `<= 8 KiB` (`8192` bytes) per-stream stdout/stderr capture caps ([ADR-001](docs/adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md)).

### 3.2 End-to-End Execution Flow

```
User Prompt + WebApp URL (`demo.toml` or `cutaway build`)
  │
  ▼
[cutaway Orchestrator (Blood 0.0.26)] ◄══► [.cutaway/whiteboard.db (SQLite WAL + CAS)]
  │                                            ▲
  ├──► Wave 1: Producer Agent ─────────────────┤ (Writes `film/spec.blood` + shot slots)
  │
  ├──► Wave 2 (Parallel Fan-Out via Structured Concurrency):
  │      ├─► Capture Agent (`bloodcap mcp` -> AVFoundation `.mp4`/`.mov` + `.png` + `film/captures.blood`)
  │      ├─► 3D Geometry Agent (`Mesh3D` / `SdfGrid` SI metres -> `film/geo.blood`)
  │      ├─► Materials Agent (OpenPBR `Material3D` / `Weathering` -> `film/materials.blood`)
  │      └─► Audio Agent (`fal.ai` 48 kHz WAV + word timestamps -> `film/audio.blood`)
  │
  ├──► Wave 3 (Sequential Scene Wiring):
  │      ├─► Lighting & Camera Agent (3-point rig + HDRI + `Camera3D` -> `film/lighting.blood`)
  │      └─► Compositor Agent (`Scene<Rig>`, `Stage.video_clipped`, `TextReveal`, AgX -> `film/main.blood`)
  │
  ├──► Wave 4 (Deterministic Verification & Parameter-First Visual Critic):
  │      ├─► `./scripts/bloodshot verify <slug>` + `./target/<slug> --lint --json` (CPU, < 1s, 0 defects)
  │      ├─► Keyframe stills (`--stills`) + 3D surface ray probes (`--pick x,y --json`)
  │      └─► Visual Critic (`--set` `FilmParams` tuning first; max 2 targeted slot bounces)
  │
  ▼
Verified ~5 MB Native Binary (`.cutaway/bin/<slug>`) + `.cutaway/stills/contact_sheet.png`
  │
  ├──► Human Command: `cutaway preview` (Metal GPU interactive scrubber / `--session` or `--draft`)
  └──► Human Command: `cutaway render`  (Apple Silicon MetalRT + OIDN 2.5.1 + `AVAssetWriter` + `bloodshot qa`)
```

## 4. Shared Whiteboard Specification (`.cutaway/whiteboard.db`)

### 4.1 Concurrency & Anti-Contention Invariants

1. **RO/RW SQLite WAL Split & Single-Writer Actor**: Read-only operations (`board_get_lease`, `board_check_module`, commit preconditions) open `.cutaway/whiteboard.db` strictly read-only via `open_board_ro` (`bsqlite.Database.open`, `busy_timeout = 5000`, never creating files or running migrations). All SQLite mutations pass through `open_board_rw` (`PRAGMA journal_mode = WAL`, `synchronous = NORMAL`, `foreign_keys = ON`, `busy_timeout = 5000`) via an in-process bounded MPSC writer channel (`QUEUE_CAPACITY = 64`). Agents never open `.cutaway/whiteboard.db` directly; they query and commit strictly via `cutaway`'s stdio MCP server (`cutaway mcp-board`).
2. **Optimistic Compare-and-Swap (`expected_rev`)**: Every `slots` row carries a monotonically increasing integer `rev`. An agent committing a receipt must supply `expected_rev` from its lease inside a `BEGIN IMMEDIATE` transaction; mismatches return `StaleRevision`, preventing silent clobbering.
3. **Prefix-Stable `<= 8 KiB` 5-Field Receipts**: Downstream agents never ingest upstream LLM chat logs. Both `board_get_lease` (`LEASE_CONTEXT_MAX_BYTES = 8192`) and worker prompts (`PROMPT_MAX_BYTES = 8192`) exchange single-line JSON receipts with fields in canonical fixed order: `shot_id`, `domain`, `artifact_sha256`, `metrics_json` (`<= 1024` bytes), and `verdict`. Deterministic query ordering (`ORDER BY ordinal ASC` for `shots`, `ORDER BY receipt_id ASC` for latest receipts per slot) keeps prompt prefixes stable across iterations for KV-cache efficiency.
4. **Strict 1-Agent-Per-File Ownership (`owned_files`) & `film/` Path Contract**: Every writable slot owns exactly one `film/`-relative path (`film/<module>.blood`), validated with no leading `/`, no `..` or `.` segments, no `\`, no empty segments, and an allowlisted extension (`.blood`, `.json`, `.toml`, `.md`); read-only roles (Visual Critic) own `""`. Before spawning any `agy` or `claude -p` worker, `cutaway` hashes every regular file under `film/` into `.cutaway/cas/` using `O_NOFOLLOW` bounded reads (`FILM_MAX_FILE_BYTES = 4 MiB`, `CAS_MAX_BLOB_BYTES = 256 MiB`) and atomic writes. After the worker exits, `cutaway` removes any planted symlinks, non-regular entries, unsafe extensions, or unapproved subdirectories, restores out-of-scope files from CAS, and bounces the lease.

### 4.2 SQLite Schema

```sql
CREATE TABLE project_meta (
    demo_slug        TEXT PRIMARY KEY,
    prompt           TEXT NOT NULL,
    webapp_url       TEXT NOT NULL,
    fps              INTEGER NOT NULL DEFAULT 60,
    width_pt         INTEGER NOT NULL DEFAULT 960,
    height_pt        INTEGER NOT NULL DEFAULT 540,
    dpi_scale        INTEGER NOT NULL DEFAULT 2,
    bpm              REAL NOT NULL DEFAULT 120.0,
    duration_frames  INTEGER NOT NULL,
    lufs_target      REAL NOT NULL DEFAULT -16.5,
    created_at_ms    INTEGER NOT NULL
);

CREATE TABLE shots (
    shot_id          TEXT PRIMARY KEY, -- e.g. 'S01', 'S02'
    ordinal          INTEGER NOT NULL UNIQUE,
    start_frame      INTEGER NOT NULL,
    end_frame        INTEGER NOT NULL,
    shot_kind        TEXT NOT NULL CHECK (shot_kind IN ('Hero3DStaticScreen', 'Hero3DLiveVideo', 'FullBleedCapture', 'KineticTitle3D')),
    ui_route         TEXT NOT NULL,    -- URL path or interaction flow ID
    narration_script TEXT NOT NULL,
    visual_brief     TEXT NOT NULL,
    camera_brief     TEXT NOT NULL,
    rev              INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE slots (
    slot_id          TEXT PRIMARY KEY, -- '<domain>' or '<shot_id>:<domain>'
    shot_id          TEXT,             -- NULL for film-wide modules
    domain           TEXT NOT NULL CHECK (domain IN ('Spec', 'Capture', 'Geo', 'Materials', 'Audio', 'Lighting', 'Composite', 'Verify')),
    owned_file       TEXT NOT NULL,
    status           TEXT NOT NULL CHECK (status IN ('Pending', 'Leased', 'Ready', 'Verified', 'Bounced', 'Failed')),
    lease_owner      TEXT,
    artifact_sha256  TEXT,
    bounce_count     INTEGER NOT NULL DEFAULT 0,
    last_error       TEXT,
    rev              INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE receipts (
    receipt_id       INTEGER PRIMARY KEY AUTOINCREMENT,
    slot_id          TEXT NOT NULL REFERENCES slots(slot_id),
    shot_id          TEXT,
    domain           TEXT NOT NULL,
    artifact_sha256  TEXT NOT NULL,
    metrics_json     TEXT NOT NULL,    -- bounded <= 1024 bytes (e.g. duration_ns, bbox_m, lufs, defect_count)
    verdict          TEXT NOT NULL CHECK (verdict IN ('Ready', 'Clean', 'ParamTuned', 'BounceSlot')),
    created_at_ms    INTEGER NOT NULL
);

CREATE TABLE cas_assets (
    sha256           TEXT PRIMARY KEY,
    kind             TEXT NOT NULL CHECK (kind IN ('ScreenshotPng', 'CaptureMov', 'CaptureWebm', 'AudioWav', 'TimestampsJson', 'StillPng')),
    rel_path         TEXT NOT NULL,
    byte_size        INTEGER NOT NULL,
    meta_json        TEXT NOT NULL
);
```

### 4.3 Whiteboard MCP Tools (`cutaway mcp-board`)

Exposed over `stdio` via Blood's `pkg/mcp` + `pkg/mcp/stdio` + `pkg/jsonrpc` to every `agy` and `claude -p` worker:

- `board_get_lease(slot_id)` -> read-only WAL query returning leased `owned_file`, `expected_rev`, `project_meta`, `shots`, and latest 5-field `receipts` (one per slot), bounded to `<= 8 KiB` (`LEASE_CONTEXT_MAX_BYTES = 8192`).
- `board_register_asset(local_path, kind, meta_json)` -> confines `local_path` inside the project root, `lstat`s every component (refusing symlinks and non-regular files), copies via `O_NOFOLLOW` bounded read (`<= 256 MiB`) and atomic write into `.cutaway/cas/<sha256>.<ext>`, and persists its `cas_assets` row.
- `board_bloodshot_catalog(query, limit)` -> validates `query` (`1..=200` bytes, no leading `-`/controls) and `limit` (`1..=100`); runs `./scripts/bloodshot catalog <query> --limit N --json` with a `30 s` timeout and `8 KiB` output cap.
- `board_check_module(slot_id)` -> validates `slot_id` and `demo_slug` (`1..=64` bytes, no leading `-`); runs the isolated `0.0.23` `./scripts/bloodshot verify <slug>` with a `120 s` timeout and `<= 8 KiB` per-stream output caps.
- `board_commit_receipt(slot_id, expected_rev, artifact_sha256, metrics_json, verdict)` -> verifies `owned_file` stays inside `film/`, `artifact_sha256` is registered in `cas_assets` with a regular blob on disk, `metrics_json <= 1024` bytes, and `expected_rev` matches atomically before advancing slot state (`Ready`, `Verified`, `Bounced`, or `Failed` after `bounce_count > 2`).

## 5. Agent Harness Drivers (`agy` ACP & `claude -p`)

### 5.1 Driver A: Google Antigravity (`agy`) via Agent Client Protocol (ACP)

`cutaway` implements an ACP v1 JSON-RPC 2.0 `stdio` client (`src/harness/acp_driver.blood`) launching the unmodified `agy` binary:

1. **Framing**: UTF-8 single-line JSON-RPC 2.0 messages delimited by `\n` on `stdin`/`stdout`; `stderr` is captured asynchronously to `.cutaway/logs/<slot_id>.stderr.log`.
2. **Session Lifecycle**:
   - Send `initialize` declaring client capabilities (`fs`, `terminal`, `mcpCapabilities: { stdio: true }`, absolute path enforcement, 1-based line numbers).
   - Send `session/new` passing `cwd` (isolated `.cutaway/work/` workspace) and `mcpServers: [{ name: "cutaway_whiteboard", command: "/abs/path/to/cutaway", args: ["mcp-board", "--project", "/abs/path"] }]`.
   - Send `session/prompt` containing the role brief, target `slot_id`, and references to staged `.agents/skills/bloodshot/SKILL.md` (and `.agents/skills/bloodcap-capture/SKILL.md` for Capture).
3. **Cooperative Permission Gate**: When `agy` emits `session/request_permission`, `cutaway`'s policy handler auto-approves reads inside the workspace/skills tree, writes strictly matching the leased `owned_file` or `.cutaway/tmp/`, and allowlisted commands (`blood`, `./scripts/bloodshot`, `ffmpeg`, `afconvert`), and rejects everything else.

### 5.2 Driver B: Headless Claude Code (`claude -p`)

`cutaway` implements a headless stream-JSON driver (`src/harness/claude_driver.blood`):

- Spawns `claude -p "<slot_prompt>" --output-format stream-json --verbose --setting-sources user --mcp-config .cutaway/mcp.json --allowedTools "Read,Edit,Write,Bash,mcp__cutaway_whiteboard__*"`.
- Passing `--setting-sources user` is mandatory so untrusted `.claude/settings.json` hooks or `.mcp.json` files inside a target WebApp directory never auto-execute.
- `.cutaway/work/.claude/skills/` is symlinked to `.cutaway/work/.agents/skills/` so both `agy` and `claude -p` load identical `blood`, `bloodshot`, and `bloodcap-capture` skills.

## 6. Generated Bloodshot Film Package Contract (`film/`)

Every demo generates a self-contained multi-file Bloodshot film package under `src/examples/demos/<demo_slug>/` (symlinked as `film/` in the project folder). Each specialist agent owns exactly one `.blood` file:

| File | Owner Agent | Slot Stage (`slots.domain`) | Receipt `ParamDomain` (`receipts.domain`) | Exported Blood Symbols & Invariants |
| :--- | :--- | :--- | :--- | :--- |
| `film/spec.blood` | Wave 1: Producer | `Spec` | `Edit` | `pub struct DemoParams`, `pub fn bind_controls(...)`, `pub fn beat_grid() -> bloodshot.BeatGrid`, `pub fn cuts() -> Slice<bloodshot.Cut>`, `ShotId` enum, frame/nanosecond constants, and 3D screen quad dimensions in SI metres (`width_m`, `height_m`). |
| `film/captures.blood` | Wave 2a: Capture | `Capture` | `Edit` | `pub struct CapturePlates` holding opened `bloodshot.VideoSource` handles (`S02_flow.mov`, etc.) and static `1920x1080` PNG byte/path references (`S01_hero.png`), plus click-event timestamps (`t_ns`, normalised `u, v`) for callout/zoom synchronisation. |
| `film/geo.blood` | Wave 2b: 3D Geometry | `Geo` | `Geo` | `pub struct DemoGeo` + `pub fn build_geometry(params: DemoParams, png_screens: ...) -> bloodshot.Geometry3D ! bloodshot.Error`: builds bevelled SI-metre 3D laptop/browser monolith, environment plinths, and procedural hero props (`Mesh3D.beveled`, `creased_normals`, `SdfGrid`), uploading static PNG screen textures into `Geometry3D`. |
| `film/materials.blood` | Wave 2c: Materials | `Materials` | `Look` | `pub struct DemoMaterials` + `pub fn build_materials(params: DemoParams, geo: &bloodshot.Geometry3D) -> DemoMaterials`: OpenPBR `Material3D` definitions (brushed/anodised metal, anti-reflective glass `clearcoat`, UV-free `Weathering`, emissive screen surfaces; forbids default `roughness: 0.55`). |
| `film/audio.blood` | Wave 2d: Audio | `Audio` | `Audio` | `pub struct WordCue { word: Str, start_ns: i64, end_ns: i64 }`, `pub fn word_cues() -> Slice<WordCue>`, and `pub fn build_mix(grid: bloodshot.BeatGrid) -> bloodshot.audio.Buffer ! bloodshot.Error`: loads 48 kHz Fal.ai WAV stems via `load_wav`, adds procedural `SampleKit` UI clicks on capture timestamps, mixes through 3-bus `MixGraph` (`voice` −18 dBFS RMS ducking `music` & `foley`), and masters to BS.1770-4 (`-16.5 LUFS`, `-1.6 dBTP`). |
| `film/lighting.blood` | Wave 3a: Lighting & Camera | `Lighting` | `Camera` (`Look` overrides) | `pub fn pose_camera(shot: ShotId, t_ns: i64, params: DemoParams) -> bloodshot.Camera3D`, `pub fn light_scene(mut s: &mut bloodshot.Scene3D, shot: ShotId, params: DemoParams)`, and `pub fn project_screen_quad(cam: bloodshot.Camera3D, screen_trs: bloodshot.Transform3D) -> [ui.Pt; 4]`. Enforces 3-point rig (`area_light`/`softbox` key, `bounce_card` fill, `silk` rim) + `Environment3D` HDRI and physical `Camera3D.photograph` DOF (no `Smoothstep` on spatial camera glides). |
| `film/main.blood` | Wave 3b: Compositor | `Composite` | `All` | `namespace bloodshot.<demo_slug>`, `Rig` implementing `bloodshot.Painter`, `CanvasSpec { deep: true, .. }`, `CinemaGrade` (AgX 16-bit), Pass 0 `Scene3D`, Pass 2 `LayerComp` + `Stage.video_clipped` mapped to `project_screen_quad(...)` corners for live video shots, `TextReveal` captions driven by `word_cues()`, and `main()` calling `provide { bloodshot.FilmHost } { run_parametric_cli(...) }`. |
| *(read-only: `""`)* | Wave 4: Visual Critic | `Verify` | `All` | Read-only review of `.cutaway/stills/contact_sheet.png`, `--pick` JSON, and `--params --json`; emits `ParamTuned` or `BounceSlot`. |

> **Canonical Path & Domain Contract Note:** `slots.owned_file` and `board_commit_receipt` require the `film/` prefix (e.g. `film/spec.blood`). `src/harness/prompts.blood` (`owned_file_of`) must be aligned to return `film/`-prefixed paths so prompts, `driver.open_driver`, `board.confine`, and `mcp_tools.check_commit_preconditions` share one identical path base. Note also that `receipts.domain` in SQLite currently copies `slots.domain` (pipeline stage), whereas compact prompt receipts in `harness/prompts.blood` validate against `ParamDomain` (`Edit`/`Geo`/`Look`/`Audio`/`Camera`/`All`); the orchestrator maps strictly via the table above.

### 6.1 MVP WebApp-in-3D Strategy (Zero Optical Tracking Fragility)

Because Bloodshot's `Scene3D` `Geometry3D` image bank is immutable (static textures only, capped at 2,048 images) while `Stage` plays streaming `.mov`/`.mp4` plates natively:

1. **Static Hero & Angled Macro Shots (`Hero3DStaticScreen`)**: High-DPI `1920x1080` PNG keyframes exported alongside `bloodcap` captures are uploaded into `Geometry3D` via `encoded_image` and bound to `Material3D { albedo_map, emissive_map, clearcoat: 0.3, coat_roughness: 0.08 }` on a bevelled 3D display `Mesh3D.panel()`. MetalRT renders full 3D depth-of-field, area-light reflections, and grazing-angle glass specularity natively.
2. **Live Interactive Workflow Shots (`Hero3DLiveVideo` & `FullBleedCapture`)**: For animated WebApp captures, `film/lighting.blood` keeps the 3D screen panel gently angled (`<= 15 deg` yaw/pitch) or square-on during motion interactions and computes the exact 2D screen-space quad/rect analytically from `Camera3D` + `Transform3D` (`project_screen_quad`). `film/main.blood` renders the lit 3D hardware chassis and environment in Pass 0 (`Scene3D`), then composites `Stage.video_clipped` (`VideoSource::open`) into the screen aperture in Pass 2 (`LayerComp` with `LayerTransform`) before Pass 3 (`MacroLens`), Pass 4 (`Shutter` 8x Hann), and Pass 5 (`CinemaGrade` AgX). This eliminates KLT tracking failures while keeping every shot inside one unified 3D world.

## 7. WebApp Capture & Fal.ai Audio Pipelines

### 7.1 Native Capture Pipeline (`ahmedh01/bloodcap` MCP)

1. **Pre-Capture Readiness Probe & Managed `own_group` Lifecycle**: `cutaway` verifies the target `--url` responds (`HTTP 200..399`) or, if `--start-cmd "<cmd>"` is set in `demo.toml`, spawns the local dev server in its own managed process group (`own_group` / `setpgid`, no detached `sh -c "... &"` backgrounding), polls until ready, and terminates/reaps the entire process group on completion, timeout, error, or cancellation ([SDR-002](docs/sdr/SDR-002-fal-ssrf-and-managed-capture-subprocesses.md)). The `bloodcap mcp` child shares the same managed `own_group` teardown contract.
2. **MCP Capture Driver (`src/media/bloodcap_client.blood`)**: Launches `/Applications/BloodCap.app/Contents/MacOS/bloodcap mcp` (or safe absolute `$BLOODCAP_BIN` override) over newline-delimited `pkg/jsonrpc` stdio (`1 MiB` frame cap, `30 s` per-call timeout). After `initialize` -> `notifications/initialized`, it drives `list_screens`, `record_start` (`lead_mouse: true` by default), `mouse_to`, `record_pause`/`record_resume`/`record_stop`, `record_status`, `export_video` (`mp4` or `mov`), and `export_status`.
3. **Native AVFoundation Export & Keyframe Ingest (`src/media/capture_ingest.blood`)**:
   - Ingests native AVFoundation `.mp4`/`.mov` exports (`h264`, `hevc`, or `prores` at `1920x1080` and `60 fps`), verified via `ffprobe` (`verify_capture_info`, `capture_cache_action`) and cached at `.cutaway/cas/<sha256>.mp4` or `.mov`.
   - Verifies hero and macro PNG keyframes are exact `1920x1080` (`verify_png_1080p`) alongside scripted cursor/click timestamps `{ action, label, t_offset_ns, x_px, y_px }`.
   - Retains optional `ingest_mov` transcode (`ffmpeg -i raw -c:v prores_ks -profile:v 3 -pix_fmt yuv422p10le -r 60` via staged `.partial.mov` + `ffprobe` check + atomic rename) when all-intra seekability is required by Bloodshot's macOS `AVFoundation` `VideoSource`.

### 7.2 Fal.ai Audio Pipeline (`src/media/fal_client.blood`)

`cutaway` calls Fal.ai directly over HTTPS (`http.Client`) using `$FAL_KEY` (`POST https://queue.fal.run/<endpoint>`, streaming `/requests/{id}/status/stream` until `COMPLETED`, and immediately caching outputs into `.cutaway/cas/` before temporary Fal URLs expire). All outbound requests must enforce an HTTPS-only host allowlist covering `queue.fal.run` and approved Fal CDN download hosts, rejecting plaintext HTTP, IP literals, loopback/RFC1918/link-local/metadata addresses, and untrusted cross-origin redirects; `$FAL_KEY` is sent only in the `Authorization` header and never emitted in errors or logs ([SDR-002](docs/sdr/SDR-002-fal-ssrf-and-managed-capture-subprocesses.md)).

| Audio Bus | Fal.ai Endpoint | Request Configuration | Pure-Blood Post-Processing (`cutaway`) |
| :--- | :--- | :--- | :--- |
| **Voiceover (Default)** | `elevenlabs/tts/eleven-v4` | `output_format: "pcm_48000"`, `timestamps: true` (USD 0.08 / 1k chars) | Prepends canonical 44-byte RIFF `WAVE` header (`48000 Hz`, 16-bit LE PCM) so `bloodshot` `load_wav` ingests with zero resampling; converts `timestamps` JSON into `WordCue` slices in `film/audio.blood`. |
| **Voiceover (`--draft-audio`)** | `fal-ai/kokoro/american-english` | Default WAV output (USD 0.02 / 1k chars) | Resamples to 48 kHz 16-bit PCM WAV; uses proportional character-length interpolation per sentence for draft captions. |
| **Background Score** | `elevenlabs/music/v2.5` | `instrumental: true`, duration matched to `duration_frames / 60` + `2.0s` tail | Decodes/normalises to 48 kHz stereo 16-bit PCM WAV via `afconvert` / `ffmpeg` on ingest into `.cutaway/cas/<sha256>.wav`. (Fallback `--music native` uses Bloodshot `audio.Score`.) |
| **Foley & UI SFX** | Bloodshot `SampleKit` + `elevenlabs/sound-effects/v3` | `SampleKit` (`click.wav`, `thock.wav`, `swoosh.wav`, `confirm.wav`) for UI actions; Fal `sound-effects/v3` for hero 3D transitions | Sample-accurate placement on `BeatGrid` and capture click `t_ns` timestamps; sidechain-ducked automatically under `MixGraph.add_voice`. |

## 8. Wave 4 Automated Verification & Parameter-First Critic

To prevent expensive full-video renders during autonomous agent iteration, Wave 4 enforces a strict three-tier ratchet:

1. **Tier 1 — Compiler & Millisecond CPU Verifier (Hard Mechanical Gate)**:
   - Runs `./scripts/bloodshot verify <demo_slug>` (compiles `target/<demo_slug>`) and `./target/<demo_slug> --lint --json`.
   - Checks all frames on CPU for layout overflow, text clipping, low contrast, abrupt pops/jumps, UI primitive budget overruns (`<= 4,096` quads/tris/strokes per frame, `<= 256` shader rects per pass), and audio loudness/clipping.
   - Any defect bounces immediately to the owning module agent with the exact JSON defect record (`frame`, `time_ns`, `kind`, `detail`).
2. **Tier 2 — Low-SPP Per-Shot Keyframe Stills & 3D Ray Probes**:
   - Renders keyframe stills at `BLOODSHOT_SPP=8` and `640x360` (2 stills per shot: midpoint + hero settle frame) via `cutaway preview --mode keyframes --spp 8 --size 640x360` (wrapping `./target/<demo_slug> --stills .cutaway/stills --at f30,f90,... --json`) and assembles `.cutaway/stills/contact_sheet.png` via `./scripts/bloodshot sheet` ([ADR-002](docs/adr/ADR-002-parameter-first-low-spp-keyframe-workflow.md)).
   - Runs `--pick 960,540 --at <hero_frame> --json` on 3D shots to verify the camera ray actually hits the intended mesh/screen (not empty background sky or occluded geometry) and logs surface normal, material roughness, and key-light share.
3. **Tier 3 — Parameter-First Visual Critic (Bounded to 2 Cycles)**:
   - A Critic session (`agy` or `claude -p`) inspects `.cutaway/stills/contact_sheet.png`, `--pick` JSON, and `--params --json`.
   - **Rule 1 (Zero-Recompile Tuning First)**: If exposure, camera distance, DOF `stop`, material `roughness`/`clearcoat`, or key-light angle needs refinement, the Critic writes `.cutaway/params.override.json` and verifies a re-rendered still via `--params-json .cutaway/params.override.json` without recompiling `.blood` source.
   - **Rule 2 (Targeted Slot Bounce)**: Only on structural defects (wrong UI capture state, clipped 3D mesh, overlapping callout) may the Critic mark a specific `slot_id` as `Bounced` (capped at `bounce_count <= 2`). Once clean, `.cutaway/bin/<demo_slug>` is linked and `cutaway build` exits `0`.

## 9. CLI Specification (`cutaway`)

### 9.1 `cutaway doctor`
Verifies macOS 15+ `arm64`, MetalRT device availability, Xcode CLT (`clang -std=c23`), cached Bloodshot `0.0.23` workspace + OIDN 2.5.1 (`~/.local/opt/oidn`), BloodCap binary (`/Applications/BloodCap.app/Contents/MacOS/bloodcap` or `$BLOODCAP_BIN`), `ffmpeg`/`afconvert`, `$FAL_KEY`, and at least one configured agent harness (`agy` or `claude`).

### 9.2 `cutaway build` (Autonomous Prompt-to-Code)
```
cutaway build \
  --prompt "Create a 30-second dark-mode launch demo for WASMShark showing packet inspection, live BPF filter typing, and sub-millisecond flamegraph zoom." \
  --url "http://localhost:4173" \
  [--name wasmshark_demo] \
  [--duration 30s] \
  [--harness agy|claude] \
  [--cdp-url ws://127.0.0.1:9222/...] \
  [--storage-state .cutaway/auth.json] \
  [--draft-audio] \
  [--concurrency 4]
```
- Scaffolds `.cutaway/` and `demo.toml` if absent, executes Waves 1–4 autonomously with live TUI slot progress (`pkg/tui`), compiles `.cutaway/bin/<name>`, generates `.cutaway/stills/contact_sheet.png`, and prints the ready-to-run `cutaway preview` and `cutaway render` commands. Does **not** run a full 60fps MetalRT movie render.

### 9.3 `cutaway preview` (Human-Triggered Fast Lookdev & Scrubber)
```
cutaway preview [--mode interactive|keyframes|draft|sheet] [--shot <S01>] [--spp 8] [--size 640x360] [--set <key=val> ...] [--save-params]
```
- **`--mode interactive` (Default)**: Launches `.cutaway/bin/<name> --preview --params-json .cutaway/params.override.json` (plus any `--set` flags), opening Bloodshot's native Metal GPU interactive frame scrubber with live `--session` partial dirty-region re-rendering.
- **`--mode keyframes --spp 8 --size 640x360`**: Fast lookdev keyframe pass rendering low-SPP per-shot stills (default `BLOODSHOT_SPP=8`, `640x360`) and assembling `.cutaway/stills/contact_sheet.png` for rapid framing, quad, text, and caption checks before committing to any heavy MetalRT render ([ADR-002](docs/adr/ADR-002-parameter-first-low-spp-keyframe-workflow.md), `skills/cutaway-director/SKILL.md`).
- **`--mode draft`**: Runs `.cutaway/bin/<name> --draft` (`960x540 @ 30fps`, 1 shutter tap, `0 deg` shutter) + muxes cached 48 kHz audio mix into `.cutaway/preview-draft.mp4` in seconds, then opens it via `open .cutaway/preview-draft.mp4`.
- **`--mode sheet`**: Regenerates and opens `.cutaway/stills/contact_sheet.png` reflecting any new `--set` overrides (persisting accepted `--set` tweaks to `.cutaway/params.override.json` when `--save-params` is passed).

### 9.4 `cutaway render` (Human-Triggered Mac MetalRT Final Delivery)
```
cutaway render [dist/<name>.mp4] \
  [--preset print|master|social-x|prores] \
  [--spp 64] \
  [--bounces 8] \
  [--denoise oidn|builtin] \
  [--from f0 --to f1800]
```
- **GPU Execution Path**: Invokes Bloodshot's macOS arm64 MetalRT path tracer (`pathtrace_mac.m`) + `BsDualTex` GPU-resident Metal canvas + `BLOODSHOT_DENOISE=oidn` (Metal OIDN 2.5.1) + `BLOODSHOT_SPP=<spp>` + 16-bit linear float `CanvasSpec { deep: true }` + 8x Hann motion-blur shutter + AgX `CinemaGrade` + native `AVAssetWriter` hardware encoding (defaults to `--preset print` to prevent dark-gradient H.264 banding; `--preset prores` outputs ProRes 4444 `.mov`).
- **Mandatory Post-Render QA Gate**: Automatically runs `./scripts/bloodshot qa` on the rendered output, asserting WCAG 2.3.1 photosensitive flash compliance (`<= 2` flashes/s, hard ceiling `3`/s), BS.1770-4 integrated loudness (`-24..-12 LUFS`, default `-16.5 LUFS`), true peak `<= -1.0 dBTP`, and `0` clipped samples. Writes `.cutaway/render-receipt.json` containing SHA-256 digests of the binary, `params.override.json`, CAS assets, render timings (`BLOODSHOT_GPU_INFO=1`), and QA metrics.

## 10. Repository Layout & Jugular Build Plan (`<= 450 LOC` per Module)

Every source module in `Cutaway` is scoped below `450 LOC` with explicit capability declarations (`needs { ... }`) and deterministic unit tests (`MemFs`, `Clock.Fixed`, mock JSON-RPC transports) so Jugular can build the repository cleanly in four waves:

```
cutaway/
├── package.blood                     # Blood 0.0.26 manifest (pkg/bsqlite, http, jsonrpc, mcp, toml, tui)
├── demo.example.toml                 # Canonical demo config schema
├── skills/
│   └── bloodcap-capture/SKILL.md     # Local skill teaching agents ahmedh01/bloodcap MCP stdio API
├── src/
│   ├── main.blood                    # CLI entry & capability wiring (`provide`)
│   ├── cli/
│   │   ├── args.blood                # `doctor`, `build`, `preview`, `render`, `mcp-board` parser
│   │   └── doctor.blood              # Toolchain, MetalRT, OIDN, BloodCap, Fal, & harness preflight
│   ├── board/
│   │   ├── schema.blood              # SQLite WAL DDL & migrations (`pkg/bsqlite`)
│   │   ├── store.blood               # Single-writer MPSC actor + CAS `expected_rev` mutations
│   │   ├── cas.blood                 # SHA-256 content-addressed asset ingestion & snapshots
│   │   └── mcp_server.blood          # `cutaway mcp-board` stdio MCP server (`pkg/mcp` + `pkg/jsonrpc`)
│   ├── harness/
│   │   ├── driver.blood              # Unified `AgentDriver` interface & `owned_files` SHA-256 guard
│   │   ├── acp_driver.blood          # `agy` ACP v1 JSON-RPC 2.0 stdio client & permission gate
│   │   ├── claude_driver.blood       # `claude -p` stream-json client (`--setting-sources user`)
│   │   └── prompts.blood             # Wave 1–4 role prompt templates & compact receipt formatters
│   ├── media/
│   │   ├── bloodcap_client.blood     # `ahmedh01/bloodcap` MCP `pkg/jsonrpc` stdio driver
│   │   ├── capture_ingest.blood      # Native AVFoundation MP4/MOV + ProRes verification & PNG checks
│   │   ├── fal_client.blood          # Fal.ai queue REST/SSE client (`eleven-v4`, `kokoro`, `music/v2.5`)
│   │   └── wav_mux.blood             # Pure-Blood 48 kHz RIFF WAV header writer & `WordCue` generator
│   └── pipeline/
│       ├── orchestrator.blood        # Wave 1 -> Wave 2 (parallel) -> Wave 3 -> Wave 4 DAG runner
│       ├── verifier.blood            # Wraps `bloodshot verify`, `--lint --json`, `--stills`, `--pick`
│       └── runner.blood              # `cutaway preview` & `cutaway render` MetalRT + OIDN + `qa` launcher
└── tests/
    ├── board_cas_tests.blood         # Optimistic `expected_rev` conflict & 5-field receipt unit tests
    ├── confinement_tests.blood       # `owned_files` rollback & unauthorized-touch rejection tests
    ├── acp_protocol_tests.blood      # Mock stdio JSON-RPC `agy` session + permission callback tests
    ├── wav_cue_tests.blood           # `pcm_48000` RIFF header & Fal word-timestamp -> `WordCue` tests
    └── e2e_canary_tests.blood        # Local static fixture WebApp -> compiled Bloodshot `--lint CLEAN` canary
```

### Jugular Implementation Waves

1. **Wave 0 — Core Spine, Whiteboard & Confinement (`board/*`, `cli/doctor.blood`)**: SQLite WAL single-writer store, `expected_rev` compare-and-swap tests, SHA-256 CAS store, `owned_files` snapshot/rollback guard, and `cutaway mcp-board` stdio MCP server.
2. **Wave 1 — Agent Harness & Fal/Capture Media Ingest (`harness/*`, `media/*`)**: `agy` ACP v1 JSON-RPC stdio client, `claude -p` stream-json fallback, `pcm_48000` RIFF WAV + `WordCue` builder for Fal.ai, `skills/bloodcap-capture/SKILL.md`, `bloodcap_client.blood`, and native AVFoundation MP4/MOV + ProRes normaliser.
3. **Wave 2 — 4-Wave Multi-Agent Film Pipeline (`pipeline/orchestrator.blood`, `pipeline/verifier.blood`)**: Producer -> parallel Capture/Geo/Materials/Audio -> Lighting/Compositor -> CPU `--lint` + `--stills`/`--pick` + 2-cycle Parameter-First Visual Critic.
4. **Wave 3 — `cutaway preview`, `cutaway render` & End-to-End MetalRT Canary (`pipeline/runner.blood`, `tests/e2e_canary_tests.blood`)**: Interactive Metal scrubber/draft/sheet preview modes, MetalRT + OIDN + `AVAssetWriter` `--preset print` render path, post-render `bloodshot qa` gate, and a live localhost WebApp canary asserting `CLEAN` verification + deterministic frame hashes.
