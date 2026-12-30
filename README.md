# Cutaway (`cutaway`)

Standalone, pure-Blood multi-agent Product Demo studio CLI built around a **Shared Whiteboard** architecture (`.cutaway/whiteboard.db`) for **Apple Silicon macOS 15+ (`arm64`, MetalRT + AVFoundation)**, using **`ahmedh01/bloodcap`** over MCP stdio for native macOS AVFoundation MP4/MOV capture and PNG keyframes, **Bloodsynth** for offline `BeatGrid`-synced music/SFX stems, and **`anomalyco/bloodshot`** for MetalRT path-traced rendering and automated QA.

- **Website:** https://cutaway.bordersquirrel.io
- **Repository:** https://github.com/gofastercloud/cutaway
- **Licence:** MIT Open Source ([LICENSE](LICENSE))
- **Version:** `0.1.0` (`package.blood`, `src/main.blood`)

## Documentation

- **Quickstart & CLI Reference:** [QUICKSTART.md](QUICKSTART.md)
- **Locked MVP v0.1 Specification:** [SPEC.md](SPEC.md)
- **Architecture & Key Trade-Offs:** [ARCHITECTURE.md](ARCHITECTURE.md)
- **Security Policy & Control Status:** [SECURITY.md](SECURITY.md) | [docs/THREAT_MODEL.md](docs/THREAT_MODEL.md)
- **Decision Records:** [docs/adr/INDEX.md](docs/adr/INDEX.md) | [docs/sdr/INDEX.md](docs/sdr/INDEX.md)
- **Benchmarks & Pipeline Budgets:** [benchmarks/RESULTS.md](benchmarks/RESULTS.md)
- **Contributing & Agent Rules:** [CONTRIBUTING.md](CONTRIBUTING.md) | [AGENTS.md](AGENTS.md)
- **Example Config:** [demo.example.toml](demo.example.toml) *(note: check `[audio].backend` and `[render]` keys in [QUICKSTART.md](QUICKSTART.md))*
- **Legacy v0 Archive:** git tag `archive/v0-legacy` (archived notes: [docs/cli-demo.md](docs/cli-demo.md), [docs/encode-pipeline.md](docs/encode-pipeline.md))

## Dual-Toolchain Design

`cutaway` compiles on **Blood `0.0.28`** (`package.blood`: `toolchain: "0.0.28"`, entry `cutaway.main`). Generated Bloodshot film packages (`film/*.blood`) compile and verify strictly inside the isolated **Blood `0.0.23`** Bloodshot workspace (`~/.cache/cutaway/bloodshot/.toolchain/blood-0.0.23-f3fc22cb0`, overridable via `$CUTAWAY_BLOODSHOT_DIR`).

## Key Capabilities & Status

- **Apple Silicon macOS (`arm64`, MetalRT + AVFoundation):** Native MetalRT path tracing (`--spp`, `--bounces`, `--denoise oidn|builtin`, OIDN 2.5.1), 16-bit linear float AgX grading (`--deep --agx`), native `AVAssetWriter` encoding, and `bloodshot qa --flicker --json` gating — **Shipped (wired)** in `cutaway preview` and `cutaway render`.
- **Bloodsynth + Fal.ai Audio Split:** `--audio-backend auto|bloodsynth|fal` (default `auto`) directs Wave 2 `Audio` to emit offline Bloodsynth cue sheets for music beds, transitions, Foley, and `BeatGrid`-synced UI SFX while reserving Fal/TTS for voiceover and `word_cues`. Binary detection (`doctor`) and prompt directives are **Shipped (wired)**; live subprocess/network execution (`src/media/{bloodsynth_client,fal_client,wav_mux}.blood`) is **Staged (unwired)**.
- **Bloodshot-Moonshot Render Tuning:** `--temporal-merge <0..=4>` (default `1`), `--ris-candidates <n>` (`BLOODSHOT_RIS_CANDIDATES`), ReSTIR DI (`Trace3D { candidates, neighbours }`), mandatory `--flicker` QA checks, and v5 static pre-lint craft rules (`src/pipeline/prelint.blood`) — **Shipped (wired)**.
- **Shared Whiteboard & Confinement:** Schema v2 SQLite WAL whiteboard, single-writer MPSC store, SHA-256 CAS, `owned_files` rollback, isolated Wave 2 staging, and `cutaway mcp-board` — **Shipped (wired)**.

See [ARCHITECTURE.md](ARCHITECTURE.md) and [SECURITY.md](SECURITY.md) for the complete **Shipped (wired)** vs **Staged (unwired)** breakdown.

## Quick Commands

```sh
cutaway doctor
cutaway build --name my_demo --prompt "..." --url "http://127.0.0.1:4173" --harness agy --audio-backend auto
cutaway preview --mode keyframes --spp 8 --size 640x360
cutaway render dist/my_demo.mp4 --preset print --spp 64 --bounces 8 --denoise oidn --temporal-merge 1
cutaway mcp-board --project /abs/path/to/project
```
