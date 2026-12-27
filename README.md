# blood.demo (`blooddotdemo`)

**Blazing-fast, AAA-quality product demo and launch experience engine — written natively in [Blood](https://github.com/anomalyco/blood), presenting as a first-class MCP server and standalone CLI.**

`blood.demo` moves past flat, sluggish screen recordings into deterministic, frame-exact visual and audio product experiences: kinetic typography, 2.5D perspective device stages, spring-physics cameras with shutter motion blur, 16-bit deep linear-light compositing with AgX grading, privacy blur masks that track zooms, native PTY/VT100 terminal worlds, live native window & CDP browser capture, sample-accurate beat-grid foley & BS.1770-4 audio mastering, millisecond zero-render frame verification, and hardware-accelerated 60 FPS VideoToolbox/H.264/HEVC/WebM delivery.

Zero Python runtime. Zero Node/Electron runtime. Zero Playwright or `vhs` wrappers. One tiny native Blood binary.

## Why `blood.demo`

- **Pure-function deterministic engine (`t_ns -> Frame`):** Every frame renders independently and bit-identically across parallel threads. Scrub, inspect, verify, or render keyframes in milliseconds before encoding a single second of video.
- **AAA studio visuals:** 16-bit deep linear-light compositing + filmic/AgX tone-mapping (zero H.264 gradient banding), spring/ballistic camera physics (no mushy smoothstep glides), velocity-matched 180° shutter motion blur, spotlight/callout focus pulls, glass/brushed/sculpted stage surfaces, animated cursor + click rings, and zoom-tracked privacy blur regions.
- **Beat-synced audio & mastering:** Picture and sound share one sample-accurate beat grid. Synthesises tactile mechanical keystrokes, UI clicks, velocity-mapped whooshes, sub-bass impacts, and ambient harmonic beds 100% offline — plus deterministic SHA-256 manifests for BYO or optional `fal.ai` MCP voiceover/music with sidechain ducking, BS.1770-4 (`-14 LUFS`) mastering, and synced `.vtt`/`.srt` + burned captions.
- **Four composable visual worlds:**
  1. **Kinetic Motion & Title Studio** — pure native Blood typography, launch cards, metric reveals, and split-screen comparisons (zero `ffmpeg drawtext` dependency).
  2. **Native Terminal/PTY World** — Blood `pkg/pty` + `pkg/vt` + `pkg/ansi` with realistic typing cadences (`smooth`, `brisk`, `human`, `typewriter`) and HiDPI rendering (zero `vhs`).
  3. **Live Browser & Native Window Capture** — direct Chrome DevTools Protocol (CDP) capture over Blood HTTP/WebSocket + macOS ScreenCaptureKit scoped window capture with hardware Metal/VideoToolbox pipelines.
  4. **Media Plates** — drop existing stills, logos, or clips onto 2.5D hardware/browser slabs with reflections and dynamic lighting.
- **Zero-render agent QA loop:** `blood-demo verify` checks every frame on CPU in milliseconds for overlapping copy, clipping, out-of-frame crops, WCAG 2.3.1 flash safety (`<= 2` flashes/s), and audio headroom before rendering; `--still`, `--beats`, and `--sheet` contact strips let agents visually verify keyframes instantly.
- **First-class native MCP server (`blood-demo mcp`):** Built directly in Blood on `pkg/mcp` (dual-era `2025-11-25` & `2026-07-28` stdio JSON-RPC) with `notifications/progress`, structured outputs, inline poster/contact-sheet previews, and strict path/window scoping.

## Connect as an MCP Server

```sh
# Claude Code
claude mcp add --transport stdio blood-demo -- blood-demo mcp --output-dir "$HOME/Movies/demos"

# Codex
codex mcp add blood-demo -- blood-demo mcp --output-dir "$HOME/Movies/demos"
```

Or in `mcp_config.json` (Antigravity / Cursor / generic MCP clients):

```json
{
  "mcpServers": {
    "blood-demo": {
      "command": "blood-demo",
      "args": ["mcp", "--output-dir", "./demos"]
    }
  }
}
```

## Quickstart (Development)

Requires [Blood `0.0.23`](https://github.com/anomalyco/blood/releases) and Clang 16+ (macOS 15+ Apple Silicon or Linux x86-64-v3/arm64).

```sh
blood check
blood lint
blood test
blood build blooddotdemo.main -o target/blood-demo
./target/blood-demo doctor
./target/blood-demo demo --out blood-demo-launch.mp4
```

`blood-demo demo --out blood-demo-launch.mp4` runs zero-render `src/verify` preflight, synthesises beat-synced procedural foley mastered to `-14.0 LUFS`, emits `.vtt`/`.srt` caption sidecars and a poster PNG, and renders the flagship 1080p60 showcase atomically without overwriting existing files unless `--force` is passed.

## MCP Tool Reference (`blood-demo mcp`)

`blood-demo mcp` exposes 13 deterministic tools over stdio JSON-RPC 2.0 (`2025-11-25` and `2026-07-28`), confining all file writes to `--output-dir` and desktop capture to explicit `--allow-window` / `--allow-app` allowlists:

| Tool | Purpose | Key Parameters |
|---|---|---|
| `check_environment` | Report Blood engine version, host platform, video encoders, CDP Chromium readiness, and ScreenCaptureKit permission state | _(none)_ |
| `list_presets` | Return canonical studio surfaces, camera curves, device mockups, foley kits, typing cadences, caption styles, and delivery presets | `category` (`all`, `studio_surfaces`, `camera_curves`, `device_mockups`, `foley_kits`, `typing_cadences`, `caption_styles`, `delivery_presets`) |
| `validate_storyboard` | Validate a `blood.demo/v2` or `demo-builder/v1` storyboard and return structured schema/semantic diagnostics | `storyboard_json` or `path` |
| `scaffold_storyboard` | Generate a valid `blood.demo/v2` starter storyboard, optionally writing atomically inside `--output-dir` | `template` (`launch-teaser`, `saas-walkthrough`, `cli-showcase`, `vertical-reel`), `title`, `theme`, `output_path`, `overwrite` |
| `verify_frames` | Run zero-render layout, pacing, transition, and WCAG 2.3.1 flash verification across all frames | `storyboard_json` or `path`, `safe_title_margin_ratio`, `dead_air_threshold_ns`, `max_defects` |
| `inspect_frame` | Inspect a deterministic frame by selector with bounding boxes, beat/scene metadata, camera telemetry, and optional pixel sampling | `storyboard_json` or `path`, `at` (`fN`, `1.5s`, `1500ms`, `MM:SS.mmm`), `pick` (`x,y`), `tone_map` |
| `render_stills` | Render a deterministic keyframe PNG still or tiled contact sheet PNG inside `--output-dir` | `storyboard_json` or `path`, `output_path`, `at`, `sheet`, `columns`, `overwrite`, `include_png`, `tone_map` |
| `plan_media` | Plan deterministic SHA-256 narration and music manifests inside `--output-dir` without embedded credentials | `storyboard_json` or `path`, `cache_dir`, `narration_model`, `narration_voice`, `narration_speed`, `music_model`, `music_prompt`, `music_duration_sec`, `output_path`, `overwrite` |
| `render_demo` | Render a storyboard into an MP4 (and optional WebM) movie with poster PNG and `.vtt`/`.srt` sidecars inside `--output-dir` | `storyboard_json` or `path`, `bundle_name`, `preset` (`web`, `master`, `social-9x16`, `prores`), `include_webm`, `overwrite`, `emit_poster`, `export_vtt`, `export_srt`, `tone_map`, `poster_at` |
| `session_open` | Open a stateful in-memory storyboard editing session | `storyboard_json` or `path` |
| `session_set` | Atomically mutate a typed dotted field path on an active session (returns `revision` and `undo_depth`) | `session_id`, `path`, `value` |
| `session_undo` | Undo the most recent mutation on an active storyboard editing session | `session_id` |
| `session_render` | Render a deterministic session frame or crop with dirty-tile telemetry and optional base64 PNG preview | `session_id`, `at`, `include_preview`, `crop` (`x`, `y`, `w`, `h`), `crop_to_dirty` |

## Benchmark Numbers

Measured with the native Blood benchmark suite ([bench/suite.blood](bench/suite.blood)) targeting the flagship 1080p60 showcase ([examples/hero-launch.json](examples/hero-launch.json): `1920x1080 @ 60 fps`, `600` frames / `10.0 s`, fixed seeds `frame_seed=1`, `audio_seed=4777280506601358405`):

- **Toolchain:** Blood `0.0.23` (`#d1b78d0b`, `--release`)
- **Platform:** `macos` `arm64` (`arm64-apple-darwin`, Apple Silicon)
- **Encoder:** `ffmpeg` (`h264_videotoolbox` / `libx264`, `2,071,801` bytes MP4 output)

| Metric | Median | p95 | Workload & Configuration |
|---|---:|---:|---|
| Frame rasterisation throughput | **8.374 FPS** (`119.412 ms/frame`) | **7.538 FPS** (`132.660 ms/frame`) | `60` strided `1920x1080` frames/iter, `4` workers, `1` warmup + `5` measured iters |
| Zero-render `src/verify` latency | **0.077 ms** | **0.106 ms** | Full `600`-frame `CLEAN` check (`0` errors, `0` warnings), `1` warmup + `7` measured iters |
| Procedural audio DSP + BS.1770-4 mastering | **104.437 ms** | **126.944 ms** | `10,000.0 ms` (`480,000` stereo frames @ `48,000 Hz`, `-14.0 LUFS`), `1` warmup + `5` measured iters |
| End-to-end 1080p60 render | **103.625 s** (`0.097x realtime`) | **105.010 s** (`0.095x realtime`) | Full `600`-frame `1080p60` pipeline + `ffmpeg` muxing + poster/captions, `1` warmup + `3` measured iters |

Reproduce locally:

```sh
blood run --release blooddotdemo.bench.main
blood run --release blooddotdemo.bench.main -- --json
```

## Inspiration & Ecosystem

Standing on the shoulders of the Blood ecosystem:

- [`anomalyco/bloodshot`](https://github.com/anomalyco/bloodshot) — code-first deterministic film studio, `t_ns -> Frame`, deep compositing, CPU verifier, and beat-grid sound design.
- [`isthisben/clot`](https://github.com/isthisben/clot) — sub-MB native Blood + ObjC macOS ScreenCaptureKit/Metal/VideoToolbox recorder, zoom-tracked privacy blur, and scoped MCP server design.
- [`Mail-0/BloodUI`](https://github.com/Mail-0/BloodUI) — high-throughput immediate-mode Blood UI layout & arena rendering.
- [`luizsdev/BloodKit`](https://github.com/luizsdev/BloodKit) — clean native Blood kernels and measured benchmark discipline.
- [`Entelligence-AI/blood-difflib`](https://github.com/Entelligence-AI/blood-difflib) — flat-array Blood speedups (35x–47x over Python) inspiring kinetic code-diff reveals and fast frame/text diffing.

## Built with BorderSquirrel

`blooddotdemo` is developed autonomously from Day 1 using BorderSquirrel (`bsq`), with Ed25519-attested CTO specifications, isolated builder worktrees, adversarial critic review, and universal pre-push verification. See [AGENTS.md](AGENTS.md) and [ARCHITECTURE.md](ARCHITECTURE.md).

## Licence

[MIT](LICENSE)
