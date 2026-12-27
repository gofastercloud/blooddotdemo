---
name: blood-demo
description: Author, verify, preview, and render deterministic product demos and launch videos using the native Blood `blood-demo` engine (MCP server and CLI). Replaces `demo-builder` with a two-pass Writer/Editor workflow, zero-render WCAG/layout verification, inline contact-sheet review, and native MP4/WebM/ProRes export.
---

# blood-demo Agent Skill

Use `blood-demo` to turn product workflows, CLI sessions, code diffs, live browser/window captures, and 3D assets into deterministic, beat-synced 60fps launch videos. Everything runs in native Blood (`blood.demo/v2`) with zero Python, Node.js, Playwright, or `vhs` runtime dependencies.

## Quickstart (One-Command Flagship Demo)

Generate the built-in 16:9 `hero-launch` showcase MP4, poster PNG, and `.vtt`/`.srt` caption sidecars in a single command:

```sh
blood-demo demo --out blood-demo-launch.mp4
```

Optional flags:
- `--preset <name>`: override delivery preset (`master`, `web`, `social-9x16`, `prores`).
- `--force`: overwrite an existing output file (fails closed by default).
- `--json`: emit structured JSON output.

## MCP Server Configuration

Launch the fail-closed stdio MCP server confined to an explicit output directory:

```sh
blood-demo mcp --output-dir ./demo-out
```

For macOS `ScreenCaptureKit` window scenes, pass explicit allow-listed targets (unscoped desktop enumeration is never exposed):

```sh
blood-demo mcp --output-dir ./demo-out --allow-app com.apple.Terminal --allow-window 12345
```

### MCP Resources & Prompts

| Surface | Identifier | Purpose |
| --- | --- | --- |
| Resource | `blood-demo://schema/v2` | Canonical JSON Schema for `blood.demo/v2` storyboards |
| Resource | `blood-demo://presets` | Canonical studio surfaces, camera curves, device mockups, foley kits, typing cadences, caption styles, and delivery presets |
| Resource | `blood-demo://guides/writer` | Narrative arc, beat-grid pacing, and scene authoring guide |
| Resource | `blood-demo://guides/editor` | Camera choreography, privacy blur, WCAG 2.3.1, and delivery QA guide |
| Prompt | `writer` | Pass 1 storyboarding prompt (`topic`, `audience`, `duration_seconds`, `theme`) |
| Prompt | `editor` | Pass 2 visual & pacing QA prompt (`storyboard_path`, `target_preset`, `strict_wcag`) |

## End-to-End MCP Workflow

Follow this seven-step pipeline when creating a demo via MCP:

### 1. Probe Environment & Presets
- Call `check_environment` to inspect Blood engine version, host platform, hardware/software encoders (`h264_videotoolbox`, `hevc_videotoolbox`, `prores_videotoolbox`, `libx264`, `libvpx_vp9`, `libaom_av1`), CDP Chromium readiness, and scoped `ScreenCaptureKit` permissions.
- Call `list_presets` (or read `blood-demo://presets` and `blood-demo://schema/v2`) to select valid theme, device mockup, foley kit, typing cadence, and delivery preset IDs.

### 2. Two-Pass Writer & Editor Scripting
1. **Pass 1 — Writer (`writer` prompt / [writer.md](references/personae/writer.md)):**
   - Call `scaffold_storyboard` with one of `launch-teaser`, `saas-walkthrough`, `cli-showcase`, or `vertical-reel` to produce a valid `blood.demo/v2` starter document (optionally writing atomically to `output_path` inside `--output-dir`).
   - Author the four-act arc (Hook -> Setup -> Proof -> Payoff) anchored to `beat_grid` (`120.0` BPM, `4/4` time = 2 beats/sec), keeping narration at roughly 2.0–2.5 words/sec.
2. **Pass 2 — Editor (`editor` prompt / [editor.md](references/personae/editor.md)):**
   - Refine `camera` keyframes (`spring` with `stiffness: 180`, `damping: 22`, or `ease_in_out`), ensuring >= 1.5–2.0 settle beats after zooms before cuts.
   - Add normalised `0..1` `blur` rectangles over sensitive tokens/emails (composited onto source plates **before** camera pan/zoom transforms).
   - Tune `highlights` (`spotlight`, `callout`, `ring`), `captions`, `-14.0` LUFS audio targets, and `export` preset.

### 3. Validate Storyboard (`validate_storyboard`)
- Call `validate_storyboard` with either `storyboard_json` or a confined `path` inside `--output-dir`.
- Supports both `blood.demo/v2` and legacy `demo-builder/v1` storyboards.
- Confirm `valid: true` and `diagnostics: []` before proceeding.

### 4. Zero-Render Verification (`verify_frames` & `inspect_frame`)
- Call `verify_frames` (`storyboard_json` or `path`, optional `safe_title_margin_ratio`, `dead_air_threshold_ns`, `max_defects` up to 64) to run deterministic layout clipping, overlap, pacing, transition, and WCAG 2.3.1 flash checks in milliseconds.
- Confirm `CLEAN` status before rendering pixels.
- Use `inspect_frame` (`at`: `fN`, `1.5s`, `1500ms`, or `MM:SS.mmm`; optional `pick`: `"x,y"`, `tone_map`: `agx` | `filmic` | `linear_clamp`) to inspect layout bounding boxes, active beat/scene metadata, camera telemetry, and linear-light / 8-bit sRGB RGBA pixel values.

### 5. Inline Contact-Sheet Review (`render_stills` & Session Tools)
- Call `render_stills` with `sheet: true`, `output_path` (confined inside `--output-dir`), `columns` (1..16), and `include_png: true` to review a tiled contact sheet inline via `ToolContent.image` (<= 2 MiB), or pass `at` for a single keyframe still.
- Existing files are never clobbered unless `overwrite: true`.
- For rapid iterative tweaks, open an in-memory session with `session_open`, apply typed dotted-path edits with `session_set` (or revert with `session_undo`), and preview dirty-tile crops with `session_render`.

### 6. Plan Media (`plan_media`)
- Call `plan_media` (`storyboard_json` or `path`, optional `cache_dir`, `narration_model`, `narration_voice`, `narration_speed`, `music_model`, `music_prompt`, `music_duration_sec`, `output_path`, `overwrite`) to generate a deterministic SHA-256 narration and music manifest inside `--output-dir` without embedded credentials.

### 7. Render Final Demo (`render_demo`)
- Call `render_demo` (`storyboard_json` or `path`, `bundle_name`, `preset` [`web` | `master` | `social-9x16` | `prores`], `include_webm`, `overwrite`, `emit_poster`, `export_vtt`, `export_srt`, `tone_map`, `poster_at`) to produce the final MP4 (and optional WebM), poster PNG, and `.vtt`/`.srt` caption sidecars atomically inside `--output-dir`.

## CLI Parity Reference

Every MCP stage has a direct `blood-demo` CLI counterpart:

```sh
blood-demo doctor [--json]
blood-demo presets [--json]
blood-demo validate <storyboard.json> [--json]
blood-demo verify <storyboard.json> [--json]
blood-demo inspect <storyboard.json> [--at <selector>] [--pick <x,y>] [--json]
blood-demo still <storyboard.json> [--output-dir <dir>] [--at <selector>] [--out <path>] [--overwrite] [--json]
blood-demo beats <storyboard.json> [--output-dir <dir>] [--out-dir <subdir>] [--overwrite] [--json]
blood-demo sheet <storyboard.json> [--output-dir <dir>] [--out <path>] [--columns <n>] [--overwrite] [--json]
blood-demo plan-media <storyboard.json> [--output-dir <dir>] [--out <path>] [--overwrite] [--json]
blood-demo render <storyboard.json> [--output-dir <dir>] [--name <bundle>] [--preset <preset>] [--poster-at <selector>] [--no-poster] [--no-vtt] [--no-srt] [--overwrite] [--json]
blood-demo scaffold <template> [--out <path>] [--force] [--json]
blood-demo demo [--out <path>] [--preset <name>] [--force] [--json]
blood-demo mcp [--output-dir <dir>] [--allow-window <id>]... [--allow-app <bundle>]...
```

## References

- [Storyboard Schema v2 & Presets](references/storyboard-schema-v2.md)
- [Writer Persona Guide](references/personae/writer.md)
- [Editor Persona Guide](references/personae/editor.md)
