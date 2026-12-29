# Cutaway — 60-Second Quickstart

Turn a natural-language prompt and a live web app URL into a verified, 1080p60 Apple Silicon MetalRT product demo — built from a shared SQLite whiteboard, inspected with fast low-SPP previews, and gated by automated QA before final delivery.

- **Website:** https://cutaway.bordersquirrel.io
- **Repository:** https://github.com/gofastercloud/cutaway
- **Licence:** MIT Open Source ([LICENSE](LICENSE))

---

## Prerequisites

Run on **Apple Silicon macOS 15+ (`arm64`)** with:

- **MetalRT GPU** (Metal 3+ or Metal 4) and Xcode Command Line Tools (`clang` 16+ supporting `-std=c23`)
- **Isolated Bloodshot `0.0.23` workspace** at `~/.cache/cutaway/bloodshot/.toolchain/blood-0.0.23-f3fc22cb0` (or set `$CUTAWAY_BLOODSHOT_DIR`)
- **OIDN 2.5.1** at `~/.local/opt/oidn`
- **BloodCap** at `/Applications/BloodCap.app/Contents/MacOS/bloodcap` (or set `$BLOODCAP_BIN`)
- **`ffmpeg`** on `PATH` and **`/usr/bin/afconvert`**
- **`$FAL_KEY`** exported for 48 kHz voiceover, score, and SFX synthesis
- At least one agent harness on `PATH`: **`agy`** (default, ACP stdio) or **`claude`** (`claude -p`)

> `cutaway` itself compiles on **Blood `0.0.26`**. Generated `film/*.blood` modules compile exclusively inside the isolated **Blood `0.0.23`** workspace ([ADR-001](docs/adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md)).

---

## The 4-Step Workflow

### 1. Check your machine (`doctor`)

```sh
cutaway doctor
```

Confirms all 10 host checks (macOS 15+ `arm64`, MetalRT, `clang -std=c23`, Bloodshot `0.0.23` workspace, OIDN 2.5.1, BloodCap, `ffmpeg`, `afconvert`, `$FAL_KEY`, and `agy`/`claude`). Exits `0` when everything is ready, `1` if any check fails.

### 2. Build a verified film binary (`build`)

Run from an empty project directory (or one containing `demo.toml` with `project.name` set), pointing `--url` at your running app:

```sh
cutaway build \
  --name wasmshark_demo \
  --prompt "30-second dark-mode launch demo showing packet inspection, live BPF filter typing, and sub-millisecond flamegraph zoom." \
  --url "http://127.0.0.1:4173" \
  --duration 30s \
  --harness agy
```

`cutaway build` runs **Waves 1–4** autonomously — Producer, parallel Capture/3D Geometry/Materials/Audio, Lighting & Compositor, then CPU `--lint`, low-SPP keyframe stills, ray probes, and a bounded parameter-first critic — and stops once verification is clean. It deliberately **does not** spend GPU time on a full 60 fps movie render.

On success it prints:

```text
cutaway build: clean
  binary: .cutaway/bin/wasmshark_demo
  sheet:  .cutaway/stills/contact_sheet.png
Next:
  cutaway preview
  cutaway render
```

### 3. Preview and tune parameters (`preview`)

Inspect fast before committing to a MetalRT render:

```sh
# Open the native Metal interactive frame scrubber (default)
cutaway preview

# Render fast low-SPP per-shot keyframes + contact sheet (8 SPP, 640x360)
cutaway preview --mode keyframes --spp 8 --size 640x360

# Render a single shot and tweak parameters without recompiling .blood source
cutaway preview --mode sheet --shot S01 --spp 8 \
  --set exposure=1.15 --set dof_stop=2.8 --save-params

# Render and open a quick 960x540 @ 30 fps draft MP4 (.cutaway/preview-draft.mp4)
cutaway preview --mode draft
```

Passing `--save-params` atomically merges your `--set key=value` overrides into `.cutaway/params.override.json`, which subsequent `preview` and `render` runs pick up automatically ([ADR-002](docs/adr/ADR-002-parameter-first-low-spp-keyframe-workflow.md)).

### 4. Render the final master (`render`)

```sh
# Default high-quality MP4 (writes dist/wasmshark_demo.mp4)
cutaway render

# Explicit path, preset, path-tracing budget, and denoiser
cutaway render dist/wasmshark_demo.mp4 \
  --preset print --spp 64 --bounces 8 --denoise oidn

# ProRes 4444 master (defaults to dist/wasmshark_demo.mov when path is omitted)
cutaway render --preset prores --spp 64 --bounces 8

# Render a specific frame range for spot checks (accepts 120 or f120)
cutaway render dist/slice.mp4 --from f0 --to f180
```

`cutaway render` runs the Apple Silicon MetalRT path tracer with 16-bit linear float deep frames, AgX colour grading, and OIDN 2.5.1 denoising, then automatically runs `./scripts/bloodshot qa` before writing `.cutaway/render-receipt.json`. If any QA threshold fails, the command exits `1` without writing a receipt.

---

## Command Reference

### `cutaway build`

| Flag | Default | Notes |
| :--- | :--- | :--- |
| `--prompt <text>` | *(required)* | Natural-language brief for the product demo |
| `--url <url>` | *(required)* | Running target web app URL |
| `--name <slug>` | `demo.toml` / DB | Demo slug; falls back to `project.name` in `demo.toml`, then `.cutaway/whiteboard.db` |
| `--duration <n\|ns>` | `30` | Whole seconds (`30` or `30s`) at `60 fps` |
| `--harness <driver>` | `agy` | `agy` (ACP stdio) or `claude` (`claude -p --setting-sources user`) |
| `--concurrency <n>` | `4` | Wave 2 parallel worker limit (clamped to `1..=4`) |

See [demo.example.toml](demo.example.toml) for the full configuration schema.

### `cutaway preview`

| Mode | Output | Behaviour |
| :--- | :--- | :--- |
| `interactive` *(default)* | Native Metal window | Live GPU frame scrubber loading `.cutaway/params.override.json` |
| `keyframes` | `.cutaway/stills/contact_sheet.png` | Clears stale stills, renders low-SPP stills (`--spp 8`, `--size 640x360`), builds contact sheet |
| `sheet` | `.cutaway/stills/contact_sheet.png` | Same as `keyframes`, then opens the contact sheet on macOS |
| `draft` | `.cutaway/preview-draft.mp4` | Fast `960x540 @ 30 fps` draft MP4, then opens it on macOS |

Optional flags: `--shot <S01>`, `--spp <n>`, `--size <WIDTHxHEIGHT>`, repeatable `--set <key=value>`, and `--save-params`.

### `cutaway render [output]`

| Flag | Default | Allowed / Notes |
| :--- | :--- | :--- |
| `[output]` | `dist/<slug>.<ext>` | `.mp4` for H.264/HEVC presets; `.mov` for `prores` |
| `--preset` | `print` | `print` (recommended for dark gradients), `master`, `social-x`, `prores` |
| `--spp` | `64` | Samples per pixel (positive whole number) |
| `--bounces` | `8` | Path-tracer bounce limit (positive whole number) |
| `--denoise` | `oidn` | `oidn` (OIDN 2.5.1) or `builtin` |
| `--from` / `--to` | full film | Inclusive frame indices (`120` or `f120`); `--from` must not exceed `--to` |

### Post-Render QA Gates

Every `cutaway render` runs `./scripts/bloodshot qa <output> --json` and enforces:

- **Photosensitive flashes (WCAG 2.3.1):** `<= 2.0` flashes/s (hard ceiling `3.0`/s)
- **Integrated loudness (BS.1770-4):** `-24.0` to `-12.0 LUFS`
- **True peak:** `<= -1.0 dBTP`
- **Clipped samples:** `0`

### Exit Codes

| Code | Meaning |
| :--- | :--- |
| `0` | Success (all checks passed, build clean, preview finished, or render + QA passed) |
| `1` | Runtime failure (`doctor` check failed, build slot failed, preview/render error, or QA gate failed) |
| `2` | Invalid CLI arguments, missing required flag, or invalid `demo.toml` |

---

## Project Artefacts (`.cutaway/`)

```text
.cutaway/
├── whiteboard.db             # SQLite WAL shared whiteboard (slots, shots, receipts, CAS index)
├── bin/<name>                # Verified standalone native Bloodshot binary symlink
├── cas/                      # Content-addressed captures, 48 kHz WAVs, and stills (SHA-256)
├── stills/contact_sheet.png  # Latest low-SPP keyframe contact sheet
├── params.override.json      # Saved --set parameter overrides (applied without recompiling)
├── preview-draft.mp4         # Output of `cutaway preview --mode draft`
└── render-receipt.json       # SHA-256 digests, GPU timings, and QA metrics after `cutaway render`
```

---

## Troubleshooting

| Symptom | Fix |
| :--- | :--- |
| `BloodCap` check fails in `doctor` | Install `BloodCap.app` in `/Applications/` or export `BLOODCAP_BIN=/abs/path/to/bloodcap` |
| `Bloodshot 0.0.23 workspace` missing | Provision `~/.cache/cutaway/bloodshot/` or export `CUTAWAY_BLOODSHOT_DIR=/abs/path/to/bloodshot` |
| `FAL_KEY` not set | Export `FAL_KEY` in your shell before running `cutaway build` |
| `demo name required` | Pass `--name <slug>` or define `name` under `[project]` in `demo.toml` |
| Dark-gradient banding in H.264 output | Keep the default `--preset print` or render `--preset prores` for a ProRes 4444 master |
| Iterating on lookdev feels slow | Use `cutaway preview --mode keyframes --spp 8 --shot <S01>` and `--set ... --save-params` instead of full renders |

---

## Next Steps

- [README.md](README.md) — Project overview and repository links
- [SPEC.md](SPEC.md) — Locked MVP v0.1 technical specification
- [ARCHITECTURE.md](ARCHITECTURE.md) — Shared whiteboard, dual-toolchain design, and MCP tool contracts
- [SECURITY.md](SECURITY.md) — Capability boundaries, confinement, and security policy
- [demo.example.toml](demo.example.toml) — Canonical demo configuration template

## Licence

Released under the **MIT Licence**. Copyright (c) 2026 Dave Barton (`gofastercloud`). See [LICENSE](LICENSE).
