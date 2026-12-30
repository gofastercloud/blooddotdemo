# Encode Pipeline — Archived Legacy v0 Reference

> **Status: Archived (Legacy v0 — git tag `archive/v0-legacy`).**
> The `src/encode/*` and `src/verify/*` modules described below belonged to the legacy single-binary 2.5D engine archived at `archive/v0-legacy`. They do **not** exist in Cutaway `0.1.0`.

## Current MVP v0.1 Render & Encode Pipeline

In Cutaway `0.1.0` (orchestrator on **Blood `0.0.28`**, film execution on isolated **Blood `0.0.23`**), encoding runs natively on **Apple Silicon macOS 15+ (`arm64`, MetalRT + AVFoundation)** via Bloodshot's compiled film binary and `src/pipeline/{runner,runner_preview,runner_render}.blood`:

- **Preview (`cutaway preview`):** `interactive` Metal GPU scrubber, `keyframes` (`BLOODSHOT_SPP=8`, `640x360`, contact sheet), `sheet` (re-render + open), and `draft` (`960x540 @ 30 fps` `.cutaway/preview-draft.mp4`).
- **Final Render (`cutaway render`):** Invokes MetalRT path tracing (`--spp 64`, `--bounces 8`, `--denoise oidn|builtin`, OIDN 2.5.1), **bloodshot-moonshot** tuning flags (`--temporal-merge 0..=4` defaulting to `1`, optional `--ris-candidates` exported as `BLOODSHOT_RIS_CANDIDATES`), 16-bit linear float deep AgX grading (`--deep --agx`), and native `AVAssetWriter` encoding (`print`, `master`, `social-x`, `prores`).
- **Mandatory Post-Render QA Gate:** Runs `./scripts/bloodshot qa <output> --flicker --json` (WCAG 2.3.1 flash ceiling, BS.1770-4 loudness, true peak, zero clipped samples) and hashes deliverables in `1 MiB` streaming chunks before atomically writing `.cutaway/render-receipt.json`.

See [ARCHITECTURE.md](../ARCHITECTURE.md), [QUICKSTART.md](../QUICKSTART.md), and [SPEC.md](../SPEC.md) for current details.

## Historical Summary (Legacy v0)

In legacy v0 (`archive/v0-legacy`), `src/encode/pipeline.blood` orchestrated frame rasterisation, audio/video muxing, optional companion artefacts (`webm`, `poster` PNG, `.vtt`/`.srt`), and atomic confined publishing via `cutaway.encode.bundle_rel_paths` (`src/encode/publish.blood`) and `BundleArtefactFlags`. Within legacy Layer 4, `render_storyboard_raw_frame` invoked `cutaway.verify.render_storyboard_canvas` while keeping `src/verify` free of `src/encode` imports.
