# Cutaway — Quickstart & CLI Reference

Turn a natural-language prompt and a live web app URL into a verified, 1080p60 **Apple Silicon macOS (`arm64`, MetalRT + AVFoundation)** product demo — coordinated via a shared SQLite WAL whiteboard, inspected with fast low-SPP previews, tuned with **bloodshot-moonshot** render controls, and gated by automated QA before final delivery.

- **Website:** https://cutaway.bordersquirrel.io
- **Repository:** https://github.com/gofastercloud/cutaway
- **Licence:** MIT Open Source ([LICENSE](LICENSE))
- **Version:** `0.1.0` (`package.blood`, `src/main.blood`)

---

## Prerequisites

Run on **Apple Silicon macOS 15+ (`arm64`, MetalRT + AVFoundation)** with:

- **MetalRT GPU** (Metal 3+ or Metal 4 ray tracing) and Xcode Command Line Tools (`clang` 16+ supporting `-std=c23`)
- **Isolated Bloodshot `0.0.23` workspace** at `~/.cache/cutaway/bloodshot/.toolchain/blood-0.0.23-f3fc22cb0` (or set `$CUTAWAY_BLOODSHOT_DIR`)
- **OIDN 2.5.1** at `~/.local/opt/oidn`
- **BloodCap** (`ahmedh01/bloodcap`) at `/Applications/BloodCap.app/Contents/MacOS/bloodcap` (or set `$BLOODCAP_BIN`)
- **Bloodsynth** at `~/.local/bin/bloodsynth` (or set `$BLOODSYNTH_BIN`) for offline `BeatGrid`-synced music beds, transitions, Foley, and UI SFX
- **`ffmpeg`** on `PATH` and **`/usr/bin/afconvert`**
- **`$FAL_KEY`** exported for 48 kHz voiceover TTS and `word_cues` (or full Fal audio when `--audio-backend fal`)
- At least one agent harness on `PATH`: **`agy`** (default, ACP stdio) or **`claude`** (`claude -p --setting-sources user`)

> `cutaway` itself compiles on **Blood `0.0.28`** (`package.blood`: `toolchain: "0.0.28"`). Generated `film/*.blood` modules compile and verify strictly inside the isolated **Blood `0.0.23`** Bloodshot workspace ([ADR-001](docs/adr/ADR-001-dual-toolchain-and-ro-rw-wal-board.md)).

---

## The 4-Step Workflow

### 1. Check your machine (`doctor`)

```sh
cutaway doctor
```

Runs all **11** host checks (`src/cli/doctor.blood`): `macOS 15+ arm64`, `MetalRT device`, `clang -std=c23`, `Bloodshot 0.0.23 workspace`, `OIDN 2.5.1`, `BloodCap`, `Bloodsynth` (binary presence + `--version`), `ffmpeg`, `afconvert`, `FAL_KEY`, and `agent harness` (`agy`/`claude`). Exits `0` when all pass, `1` if any fail.

### 2. Build a verified film binary (`build`)

Run from an empty project directory (or one containing `demo.toml` with `project.name` set), pointing `--url` at your running app:

```sh
cutaway build \
  --name wasmshark_demo \
  --prompt "30-second dark-mode launch demo showing packet inspection, live BPF filter typing, and sub-millisecond flamegraph zoom." \
  --url "http://127.0.0.1:4173" \
  --duration 30s \
  --harness agy \
  --audio-backend auto
```

`cutaway build` runs **Waves 1–4** autonomously — Producer, parallel Capture / 3D Geometry / Materials / Audio (in isolated `.cutaway/stage/<slot_id>/` trees), Lighting & Compositor, then static v5 pre-lint, `bloodshot verify`, CPU `--lint --json`, low-SPP keyframe stills, 5-point `--pick` ray probes, and a bounded parameter-first Critic — and stops once verification is clean. Progress emits as plain single-line structured records on `stderr`. It deliberately **does not** run a full 60 fps MetalRT movie render.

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

# Explicit path, preset, bloodshot-moonshot tuning, and denoiser
cutaway render dist/wasmshark_demo.mp4 \
  --preset print --spp 64 --bounces 8 --denoise oidn \
  --temporal-merge 1 --ris-candidates 16

# ProRes 4444 master (defaults to dist/wasmshark_demo.mov when path is omitted)
cutaway render --preset prores --spp 64 --bounces 8

# Render a specific frame range for spot checks (accepts 120 or f120)
cutaway render dist/slice.mp4 --from f0 --to f180
```

`cutaway render` invokes the Apple Silicon MetalRT path tracer with 16-bit linear float deep frames (`--deep --agx`), AgX colour grading, OIDN 2.5.1 denoising, and native `AVAssetWriter` hardware encoding, then automatically runs `./scripts/bloodshot qa <output> --flicker --json` before atomically writing `.cutaway/render-receipt.json`. If any QA threshold fails, the command exits `1` without writing a receipt.

---

## Audio Backends (`--audio-backend`)

| Value | Behaviour | Live Wiring Status |
| :--- | :--- | :--- |
| `auto` *(default)* | Directs Wave 2 `Audio` to use offline **Bloodsynth** for music beds, transitions, Foley, and `BeatGrid`-synced UI SFX, keeping Fal/TTS strictly for voiceover and `word_cues`. | Directive & `doctor` check **Shipped (wired)**; `bloodsynth_client`, `fal_client`, and `wav_mux` execution wrappers **Staged (unwired)**. |
| `bloodsynth` | Directs Wave 2 `Audio` to synthesise all music beds, transitions, Foley, and `BeatGrid`-synced UI SFX offline via Bloodsynth (48 kHz stereo float32 converted to PCM16 by `wav_mux.float32_wav_to_pcm16`). | Same as above. |
| `fal` | Directs Wave 2 `Audio` to use Fal.ai stems and TTS while keeping 48 kHz PCM16 output and mastering targets (`-16.5 LUFS`, `-1.6 dBTP`). | Same as above. |

> **Note:** In Wave 2 staged fan-out (`src/pipeline/orchestrator_staging.blood`), `prepare_wave2_inputs_staged` and `run_live_slot_retries_staged` currently call `build_prompt` directly rather than `slot_prompt_for` (`src/pipeline/orchestrator_part2.blood`), so staged `Audio` workers receive the base `Auto` directive from `src/harness/prompts.blood`.

---

## Command Reference

### `cutaway doctor`

Takes no flags. Runs all 11 host checks and exits `0` or `1`.

### `cutaway build`

| Flag | Default | Status | Notes |
| :--- | :--- | :--- | :--- |
| `--prompt <text>` | *(required)* | Shipped (wired) | Natural-language brief for the product demo |
| `--url <url>` | *(required)* | Shipped (wired) | Running target web app URL |
| `--name <slug>` | `demo.toml` / DB | Shipped (wired) | Demo slug; falls back to `project.name` in `demo.toml`, then `.cutaway/whiteboard.db` |
| `--duration <n\|ns>` | `30` | Shipped (wired) | Whole seconds (`30` or `30s`) at `60 fps` |
| `--harness <driver>` | `agy` | Shipped (wired) | `agy` (ACP v1 stdio) or `claude` (`claude -p --setting-sources user`) |
| `--audio-backend <mode>` | `auto` | Shipped (wired) | `auto`, `bloodsynth`, or `fal` (also `[audio].backend` in `demo.toml`) |
| `--concurrency <n>` | `4` | Shipped (wired) | Wave 2 parallel worker limit (clamped to `1..=4`) |
| `--cdp-url <url>` | `""` | Staged (parsed only) | Parsed without loopback validation (`TM-12`) and not yet forwarded to `OrchestratorConfig` |
| `--storage-state <path>` | `""` | Staged (parsed only) | Parsed only; not yet forwarded to `OrchestratorConfig` |
| `--draft-audio[=bool]` | `false` | Staged (parsed only) | Switch accepting optional `true\|false\|1\|0\|yes\|no\|on\|off`; not yet forwarded to `OrchestratorConfig` |
| `--telltale-uds <path>` | `""` | Shipped (wired) | Optional Telltale Unix-domain socket path (overrides `$TELLTALE_UDS`) |
| `--no-telltale[=bool]` | `false` | Shipped (wired) | Disables optional Telltale UDS metric emission |

> **`demo.toml` schema note:** `src/cli/config.blood` reads `[project]` (`name`, `prompt`, `webapp_url`, `start_cmd` — parsed only, no CLI `--start-cmd` flag — `duration_s`), `[harness]` (`driver`, `concurrency`), `[audio]` (`backend`), and `[render]` (`preset`, `spp`, `bounces`, `denoise`, `temporal_merge`, `ris_candidates`). [demo.example.toml](demo.example.toml) currently still lists `[audio].mode` instead of `[audio].backend` and omits `temporal_merge` / `ris_candidates`.

### `cutaway preview`

| Mode | Output | Behaviour |
| :--- | :--- | :--- |
| `interactive` *(default)* | Native Metal window | Live GPU frame scrubber loading `.cutaway/params.override.json` |
| `keyframes` | `.cutaway/stills/contact_sheet.png` | Clears stale stills, renders low-SPP stills (`--spp 8`, `--size 640x360`), builds contact sheet |
| `sheet` | `.cutaway/stills/contact_sheet.png` | Same as `keyframes`, then opens the contact sheet on macOS |
| `draft` | `.cutaway/preview-draft.mp4` | Fast `960x540 @ 30 fps` draft MP4, then opens it on macOS |

Optional flags: `--shot <S01>`, `--spp <n>` (default `8`), `--size <WIDTHxHEIGHT>` (default `640x360`), repeatable `--set <key=value>`, `--save-params[=bool]`, `--telltale-uds <path>`, and `--no-telltale[=bool]`.

### `cutaway render [output]`

| Flag | Default | Allowed / Notes |
| :--- | :--- | :--- |
| `[output]` | `dist/<slug>.<ext>` | `.mp4` for H.264/HEVC presets; `.mov` for `prores` |
| `--preset` | `print` | `print` (recommended for dark gradients), `master`, `social-x`, `prores` |
| `--spp` | `64` | Samples per pixel (positive whole number) |
| `--bounces` | `8` | Path-tracer bounce limit (positive whole number) |
| `--denoise` | `oidn` | `oidn` (Metal OIDN 2.5.1) or `builtin` |
| `--temporal-merge` | `1` | **bloodshot-moonshot:** temporal merge frame radius (`0..=4`; also `[render].temporal_merge`) |
| `--ris-candidates` | *(unset)* | **bloodshot-moonshot:** positive ReSTIR DI candidate count, exported as `BLOODSHOT_RIS_CANDIDATES=<n>` (also `[render].ris_candidates`) |
| `--from` / `--to` | full film | Inclusive frame indices (`120` or `f120`); `--from` must not exceed `--to` |
| `--telltale-uds` / `--no-telltale` | *(optional)* | Optional Telltale UDS render/QA metrics (`$TELLTALE_UDS` fallback) |

### `cutaway mcp-board`

```sh
cutaway mcp-board --project /abs/path/to/project
```

Serves the 5 Whiteboard MCP tools (`board_get_lease`, `board_register_asset`, `board_bloodshot_catalog`, `board_check_module`, `board_commit_receipt`) over newline-delimited `stdio` JSON-RPC (`--project` defaults to `.`). Routed before the strict CLI parser in `src/main.blood`.

### Post-Render QA Gates

Every `cutaway render` runs `./scripts/bloodshot qa <output> --flicker --json` and enforces:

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
├── whiteboard.db             # SQLite WAL shared whiteboard (schema v2: slots, shots, receipts, CAS index)
├── bin/<name>                # Verified standalone native Bloodshot binary symlink -> ../../target/<name>
├── cas/                      # Content-addressed captures, 48 kHz WAVs, modules, and stills (SHA-256)
├── cache/bloodshot-catalog/  # Fingerprint-keyed, 1 h TTL disk cache for board_bloodshot_catalog
├── stage/<slot_id>/          # Transient isolated Wave 2 staging trees (removed after join)
├── logs/                     # Worker stderr/stdout transcripts (ACP Critic verdict extracted here)
├── stills/contact_sheet.png  # Latest low-SPP keyframe contact sheet
├── params.override.json      # Saved --set / Tier 3 parameter overrides (applied without recompiling)
├── preview-draft.mp4         # Output of `cutaway preview --mode draft`
└── render-receipt.json       # SHA-256 digests, GPU timings, phase timings, and QA metrics after render
```

---

## Troubleshooting

| Symptom | Fix |
| :--- | :--- |
| `BloodCap` check fails in `doctor` | Install `BloodCap.app` in `/Applications/` or export `BLOODCAP_BIN=/abs/path/to/bloodcap` |
| `Bloodsynth` check fails in `doctor` | Install Bloodsynth at `~/.local/bin/bloodsynth` or export `BLOODSYNTH_BIN=/abs/path/to/bloodsynth` (must answer `--version`) |
| `Bloodshot 0.0.23 workspace` missing | Provision `~/.cache/cutaway/bloodshot/` or export `CUTAWAY_BLOODSHOT_DIR=/abs/path/to/bloodshot` |
| `FAL_KEY` not set | Export `FAL_KEY` in your shell before running `cutaway build` with Fal/TTS voiceover |
| `demo name required` | Pass `--name <slug>` or define `name` under `[project]` in `demo.toml` |
| Dark-gradient banding in H.264 output | Keep the default `--preset print` or render `--preset prores` for a ProRes 4444 master |
| Iterating on lookdev feels slow | Use `cutaway preview --mode keyframes --spp 8 --shot <S01>` and `--set ... --save-params` instead of full renders |

---

## Next Steps

- [README.md](README.md) — Project overview and repository links
- [SPEC.md](SPEC.md) — Locked MVP v0.1 technical specification
- [ARCHITECTURE.md](ARCHITECTURE.md) — Shared whiteboard, dual-toolchain design, and Shipped vs Staged status
- [SECURITY.md](SECURITY.md) — Capability boundaries, confinement, and security policy
- [demo.example.toml](demo.example.toml) — Demo configuration example *(see `[audio].backend` note above)*

## Licence

Released under the **MIT Licence**. Copyright (c) 2026 Dave Barton (`gofastercloud`). See [LICENSE](LICENSE).
