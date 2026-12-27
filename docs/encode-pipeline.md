# Encode Pipeline & Layer 4 Boundaries

`src/encode/pipeline.blood` orchestrates frame rasterisation, audio/video muxing, optional companion artefacts (WebM transcode, poster PNG, `.vtt`/`.srt` captions), and atomic confined publishing.

## Canonical Bundle Artefact Paths

Bundle relative paths are computed centrally via `blooddotdemo.encode.bundle_rel_paths` (`src/encode/publish.blood`) using `BundleArtefactFlags`:

- `video`: `<bundle_name><container_ext>`
- `webm` (when `BundleArtefactFlags.webm` is `true`): `<bundle_name>.webm`
- `poster` (when `BundleArtefactFlags.poster` is `true`): `<bundle_name>.png`
- `vtt` (when `BundleArtefactFlags.vtt` is `true`): `<bundle_name>.vtt`
- `srt` (when `BundleArtefactFlags.srt` is `true`): `<bundle_name>.srt`

`render_bundle_with_service_and_fn` passes these canonical paths through `stage_optional_artefact` so every enabled companion artefact goes through the same confined `stage_path_for` check and cleanup list before any staging directory is created or published.

## `Verify -> Encode` Layer 4 DAG Edge

Within Layer 4 of [ARCHITECTURE.md](../ARCHITECTURE.md), `src/encode` may invoke pure storyboard canvas helpers from `src/verify`:

- `render_storyboard_raw_frame` (`src/encode/pipeline.blood`) calls `blooddotdemo.verify.render_storyboard_canvas` to evaluate a deterministic `Storyboard` frame at `(frame_index, t_ns)` and then grades it with `blooddotdemo.render.grade_canvas(..., tone_map, .BlueNoise)` into an `Rgba8` `RawFrame`.
- `src/verify` never imports `src/encode`, keeping the module dependency graph strictly acyclic.
