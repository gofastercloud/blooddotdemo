# ADR-002: Parameter-First Low-SPP Keyframe Iteration Workflow

**Status:** Accepted
**Date:** 29 December 2026
**Deciders:** `cutaway` maintainers
**Related:** [SPEC.md §3.2, §8, §9.3, §9.4](../../SPEC.md) | [skills/cutaway-director/SKILL.md](../../skills/cutaway-director/SKILL.md) | [ARCHITECTURE.md](../../ARCHITECTURE.md)

## Context

Full 1080p60 MetalRT path-traced renders (`BLOODSHOT_SPP=64`, 8 bounces, OIDN 2.5.1) cost roughly `30 s` per frame on Apple Silicon. Allowing autonomous Wave 1–4 agents to re-render full sequences or high-SPP frames during layout, framing, or look-development iterations would waste hours of GPU time and make CI/build loops unusable.

In addition, many shots (flat UI, title cards, motion graphics) do not need a full path-traced `Scene3D`, and many lookdev adjustments (exposure, camera distance, DOF `stop`, `roughness`, `clearcoat`, key-light angle) can be solved via `FilmParams` overrides without recompiling `.blood` source.

## Decision

1. **Per-Shot Native Mode Selection (Cheapest Mode That Sells the Shot):**
   - **Mode A (2D/2.5D):** `Stage` + `LayerTransform` + `src/stage/kit` for flat UI, title cards, and motion graphics (`FullBleedCapture` or `KineticTitle3D`). No `Scene3D`.
   - **Mode B (Default for WebApps):** `Hero3DStaticScreen` (static 1920x1080 PNG on `Material3D` over bevelled `Mesh3D.panel()`, `clearcoat: 0.3`, `coat_roughness: 0.08`) and `Hero3DLiveVideo` (analytical 4-corner `Stage.video_clipped` via `project_screen_quad`, keeping yaw/pitch `<= 15°`). Video plates never enter `Geometry3D`'s static 2,048-image bank.
   - **Mode C (Sparing):** Full `Scene3D` on MetalRT only when real bounce light, glass, or physical DOF is explicitly required by the brief (justified in a comment in `film/spec.blood`).

2. **Mandatory Five-Rung Keyframe-First Ladder:**
   1. **Verify `CLEAN`:** `./scripts/bloodshot verify <slug>` + `./target/<slug> --lint --json` (CPU only, `< 1 s`, `0` defects).
   2. **CPU Scout:** Inspect `--params --json` and run `--pick x,y --at <frame> --json` on hero frames to verify camera rays strike the intended screen/mesh rather than empty sky or occluders.
   3. **Low-SPP Keyframe Stills:** Run `cutaway preview --mode keyframes --spp 8 --size 640x360` (wrapping `BLOODSHOT_SPP=8` `--stills` at 640x360, 2 stills per shot) and assemble `.cutaway/stills/contact_sheet.png`. Judge framing, screen quad alignment, text, and captions — never lighting noise at 8 SPP.
   4. **Zero-Recompile `FilmParams` Tuning:** Adjust values via `--set key=val` and regenerate the sheet (`cutaway preview --mode sheet --set ...`), persisting accepted tweaks to `.cutaway/params.override.json` with `--save-params`.
   5. **Operator-Only Final Render:** `cutaway render` (`BLOODSHOT_SPP=64`, MetalRT + OIDN 2.5.1 + `AVAssetWriter` + mandatory `bloodshot qa`) runs only when explicitly invoked by the human operator.

3. **Bounded Critic Loop:**
   - The Wave 4 Visual Critic is read-only (`owned_file = ""`), prefers `ParamTuned` (`.cutaway/params.override.json`) over code edits, and may emit `BounceSlot` only for structural defects.
   - `MAX_BOUNCES = 2` (`src/board/store.blood`): a third bounce transitions the slot to `Failed` to prevent infinite loops.

## Alternatives Considered

- **Full-resolution 64 SPP stills during Wave 4:** Rejected; orders of magnitude slower without catching framing/layout/quad bugs any earlier than `640x360 @ 8 SPP`.
- **Autonomous `cutaway render` at the end of `cutaway build`:** Rejected; violates the human control loop (`SPEC.md §1` axis 8) and locks operator GPUs unexpectedly.
- **KLT optical tracking for live WebApp screens inside 3D:** Rejected; fragile under motion blur and dark UI, whereas analytical `project_screen_quad` + `Stage.video_clipped` is exact.

## Consequences

- **Positive:** Sub-second defect detection; fast visual iteration in seconds at `8 SPP / 640x360`; zero wasted MetalRT render time during autonomous builds; deterministic, reviewable `.cutaway/params.override.json` diffs.
- **Negative / Follow-up:** `src/cli/args.blood` currently accepts `--mode interactive|draft|sheet` and must be updated (in the CLI wiring task) to accept `--mode keyframes`, `--spp`, and `--size` matching `SPEC.md §9.3`.
