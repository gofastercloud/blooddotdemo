# Architecture — blood.demo (`blooddotdemo`)

`blood.demo` is structured as a strict, acyclic layered Blood engine so every stage can be tested deterministically in isolation and compiled into a single fast native binary.

## Layered DAG

```mermaid
flowchart TD
  Schema["Layer 1: src/schema (v2 IR + demo-builder v1 compat)"]
  Timeline["Layer 1: src/timeline (ns beat-grid, springs, scheduler)"]
  Render["Layer 2: src/render (16-bit deep linear FB, AgX, surfaces, PNG)"]
  Typo["Layer 2: src/typography (native vector/bitmap kinetic type & cards)"]
  Audio["Layer 2: src/audio (beat-grid DSP foley, mixer, sidechain, BS.1770-4)"]
  Stage["Layer 3: src/stage & src/camera (2.5D rig, spring cam, 180° blur, privacy blur)"]
  Capture["Layer 3: src/capture/{terminal,browser,plate,window} (PTY/VT, CDP, SCK)"]
  Media["Layer 3: src/media & src/captions (SHA-256 manifest, padding, VTT/SRT)"]
  Verify["Layer 4: src/verify (ms CPU linter, WCAG 2.3.1 flash, stills, contact sheet, --pick)"]
  Encode["Layer 4: src/encode (parallel rasteriser + VideoToolbox/H.264/HEVC/WebM muxer)"]
  CLI["Layer 5: src/cli (blood-demo subcommands & JSON output)"]
  MCP["Layer 5: src/mcp (native pkg/mcp stdio server + progress + inline previews)"]

  Schema --> Stage
  Schema --> Audio
  Schema --> Media
  Schema --> Capture
  Timeline --> Stage
  Timeline --> Audio
  Timeline --> Media
  Render --> Stage
  Typo --> Stage
  Stage --> Verify
  Audio --> Verify
  Capture --> Encode
  Stage --> Encode
  Audio --> Encode
  Media --> Encode
  Verify --> Encode
  Verify --> CLI
  Verify --> MCP
  Encode --> CLI
  Encode --> MCP
  Schema --> CLI
  Schema --> MCP
```

Lower layers **never** import higher layers. Within Layer 4, `src/encode` may invoke pure storyboard canvas helpers in `src/verify` (for example, `render_storyboard_raw_frame` calling `blooddotdemo.verify.render_storyboard_canvas`), while `src/verify` **never** imports `src/encode` so the DAG remains strictly acyclic. Shared pure math/types belong in Layer 1 (`src/schema/`, `src/timeline/`) or official Blood packages (`pkg/math`, `pkg/color`, `pkg/motion`, `pkg/timeline`).

## Core Engine Guarantees

1. **Deterministic Frame Purity (`t_ns -> Frame`):**
   - Given a compiled `DemoPlan`, frame index `f`, and seed, `render_frame(plan, t_ns)` is a pure function with zero wall-clock or cross-frame side effects.
   - Enables embarrassingly parallel multi-threaded frame rendering across all CPU/GPU cores and instant single-frame `--still` / `--beats` / `--sheet` inspection.
2. **16-Bit Deep Linear-Light Compositing:**
   - All studio gradients, glass/brushed surfaces, shadows, optical glows, and shutter-blur accumulation happen in linear-light float/16-bit buffers before AgX/filmic tone-mapping and dithered 8-bit/10-bit output — eliminating dark-gradient H.264 banding.
3. **Physical Camera & Privacy Blur Order:**
   - Source plates (terminal, browser, native window, image/video) have privacy blur masks applied in source coordinates **first**, then are projected onto 2.5D hardware/window slabs, followed by spring-physics camera transforms, spotlight/callout overlays, animated cursor/click rings, and velocity-matched 180° Hann shutter blur.
4. **Beat-Grid Audio-Visual Lock:**
   - Visual beats (`0..N` on the BPM/nanosecond clock) and audio events (procedural keystroke/click/whoosh/impact foley, narration cues, ducked music bed) derive from the exact same `Timeline` timestamps, mastered to `-14 LUFS` (BS.1770-4) with true-peak limiting (`-1.0 dBTP`).

## Native MCP Server Surface (`blood-demo mcp`)

Built natively in Blood on `pkg/mcp` + `pkg/mcp/stdio` (supporting both `2025-11-25` handshake and `2026-07-28` modern MCP):

| Tool | Purpose |
| :--- | :--- |
| `check_environment` | Report Blood engine version, hardware encoders (VideoToolbox/x264/VP9), local browser/CDP & macOS ScreenCaptureKit readiness. |
| `list_presets` | Return studio surface themes, camera motion curves, device mockups, audio foley kits, caption styles, and delivery presets (`master`, `web`, `social-9x16`, `prores`). |
| `scaffold_storyboard` | Generate idiomatic `blood.demo/v2` starter storyboards (`launch-teaser`, `saas-walkthrough`, `cli-showcase`, `vertical-reel`). |
| `validate_storyboard` | Offline schema + semantic validation for `blood.demo/v2` and legacy `demo-builder/v1` JSON storyboards. |
| `verify_frames` | Zero-render millisecond CPU QA audit (clipping, text overlap, out-of-frame crops, WCAG 2.3.1 flash safety, pacing, audio headroom). |
| `render_stills` | Render specific timestamps (`--at f0,f60`) or beat contact strips (`--sheet`) and return PNG paths / inline base64 previews for rapid visual sign-off. |
| `inspect_frame` | Dump layout bounding boxes, active beats, camera state, and optional `--pick x,y` RGBA/linear pixel sample at any frame. |
| `plan_media` | Emit deterministic SHA-256 media manifest for narration cues and music (supporting offline BYO audio or optional `fal.ai` MCP synthesis). |
| `render_demo` | Render final MP4/WebM/ProRes + poster PNG + `.vtt`/`.srt` captions with live `notifications/progress` updates and timing/size telemetry. |

Resources expose the JSON Schema (`blood-demo://schema/v2`), preset catalogue (`blood-demo://presets`), and creative Writer/Editor production guides (`blood-demo://guides/writer`, `blood-demo://guides/editor`).
