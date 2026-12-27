# `blood-demo demo` — Flagship Showcase Renderer

`blood-demo demo` renders the built-in 16:9 `hero-launch` showcase (aligned with
`examples/hero-launch.json`) completely offline with procedural beat-synced foley
audio (`-14.0 LUFS` / `-1.0 dBTP`) and synced `.vtt`/`.srt` captions.

## Usage

```sh
blood-demo demo [--out <path>] [--preset <name>] [--force] [--json]
```

## Options

- `--out <path>`: Output video path (defaults to `blood-demo-launch.mp4`). Empty,
  directory-only, control-character, and `..` traversal paths are rejected.
- `--preset <name>`: Delivery preset override (`master`, `web`, `social-9x16`,
  `prores`). Defaults to the storyboard's `master` 16:9 1080p60 preset.
- `--force`: Allow overwriting an existing target file. Without `--force`,
  existing targets fail closed with exit code `1`.
- `--json`: Emit structured `RenderTelemetry` JSON on stdout (or `{"error": ...}`
  on failure).

## Guarantees

1. **Zero-render preflight first:** Runs `src/verify` across all frames before
   encoding and fails closed with a non-zero exit code on any non-`CLEAN` defect.
2. **Deterministic pure-function rendering:** Frame evaluation (`t_ns -> Frame`)
   and procedural foley audio synthesis produce bit-identical outputs across
   repeated runs.
3. **Atomic non-destructive writes:** Stages artefacts and publishes atomically
   without clobbering existing files unless `--force` is supplied.
