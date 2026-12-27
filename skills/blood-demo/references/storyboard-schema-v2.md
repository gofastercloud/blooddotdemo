# `blood.demo/v2` Storyboard Schema & Invariants

Canonical reference for the `blood.demo/v2` intermediate representation (IR), `demo-builder/v1` compatibility, preset catalogue, beat-grid audio cues, and WCAG 2.3.1 / privacy-blur invariants.

Mirrors the live MCP resources `blood-demo://schema/v2` and `blood-demo://presets`.

## Root Document (`blood.demo/v2`)

| Field | Type | Default | Bounds / Notes |
| --- | --- | --- | --- |
| `schema` | `string` | *(required)* | Must be `"blood.demo/v2"` (or legacy `"demo-builder/v1"`). |
| `title` | `string \| null` | `null` | Optional human-readable project title. |
| `canvas` | `object` | `1920x1080 @ 60fps` | `width`: `1..3840`, `height`: `1..2160`, `fps`: `1..120`, `deep`: `true`, `aspect`: `"16:9"`. |
| `theme` | `string` | `"midnight"` | Studio surface: `catppuccin`, `midnight`, `sunset`, `aurora`, `blood`, `minimal`. |
| `beat_grid` | `object` | `120.0` BPM, `"4/4"` | `bpm`: `20.0..300.0`, `time_signature`: `"4/4"`. |
| `export` | `string` | `"web"` | Delivery preset: `master`, `web`, `social-9x16`, `prores`. |
| `audio` | `object` | `studio-crisp`, `-14.0` LUFS | Foley kit, narration, music bed, and loudness target. |
| `captions` | `object` | `enabled: true` | `style` (`clean`, `high_contrast`, `minimal`), `position` (`"bottom"`), `burn_in` (`false`), `export_vtt` (`true`), `export_srt` (`true`). |
| `scenes` | `array` | *(non-empty)* | `1..128` scenes; total storyboard duration `<= 600,000` ms (10 minutes). |

Maximum JSON payload size is `1,048,576` bytes (1 MiB).

## Scene Object (`scenes[i]`)

| Field | Type | Default | Notes |
| --- | --- | --- | --- |
| `id` | `string \| null` | `null` | Optional scene identifier. |
| `duration_beats` | `number` | `4.0` | Must be finite and `> 0.0`. |
| `narration` | `string \| null` | `null` | Spoken voiceover / caption text for this scene. |
| `kind` | `object` | *(required)* | Discriminated by `kind.type` (see below). |
| `stage` | `object` | `floating_slab` | `device`, `tilt_x_deg` (`-180..180`), `tilt_y_deg` (`-180..180`), `elevation` (`>= 0`, default `24.0`), `corner_radius` (`>= 0`, default `16.0`), `shadow` (`true`). |
| `camera` | `array` | `[]` | Up to `256` keyframes (`at_beat >= 0`, `zoom > 0`, `pan_x`, `pan_y`, `dolly`, `motion`, `stiffness > 0`, `damping >= 0`, default `22.0`). |
| `blur` | `array` | `[]` | Up to `8` privacy blur rectangles (`x`, `y`, `width`, `height`, `radius` `0..64`, default `18.0`). |
| `highlights` | `array` | `[]` | Up to `256` overlays (`kind`: `spotlight` \| `callout` \| `ring`, `x`, `y`, `width`, `height`, `label`, `at_beat >= 0`, `duration_beats > 0`). |
| `cursor` | `array` | `[]` | Up to `256` waypoints (`at_beat >= 0`, `x` `0..1`, `y` `0..1`, `action`: `move` \| `click` \| `double_click` \| `drag`, `duration_beats >= 0`). |
| `transition` | `object` | `cut`, `0.5` beats | `kind`: `cut` \| `whip` \| `dissolve` \| `morph`; `duration_beats >= 0.0`. |
| `pip` | `object \| null` | `null` | `source`, `corner` (`"bottom_right"`), `scale` (`(0.0, 1.0]`, default `0.24`), `margin` (`0.0..0.5`, default `0.04`), `rounded` (`true`). |

### Scene Kind Variants (`kind.type`)

- **`card`**: `title` *(required)*, `subtitle`, `badge`, `body`.
- **`terminal`**: `command`, `lines` (`string[]`), `shell` (default `"zsh"`), `cwd`.
- **`browser`**: `url` *(required)*, `viewport_width` (`1..7680`, default `1440`), `viewport_height` (`1..4320`, default `900`), `scroll_y` (`>= 0`, default `0.0`).
- **`window`**: `app` *(required)*, `title` (scoped to `--allow-app` / `--allow-window` in live capture).
- **`plate`**: `path` *(required)*, `alt`.
- **`code_diff`**: `before` *(required)*, `after` *(required)*, `language` (default `"blood"`), `filename`.
- **`scene3d`**: `model_path` (relative `.glb` path under asset root; no leading `/`, drive prefix, control chars, or `..` traversal), `preset` (non-empty, default `"hero_studio"`), `samples_per_pixel` (`1..256`, default `16`), `camera_orbit_deg` (`-360.0..360.0`, default `0.0`), `exposure` (`0.05..8.0`, default `1.0`).

## Beat-Grid & Audio Cues

- Timing is anchored to `beat_grid.bpm` (default `120.0` BPM = 2 beats/sec, `500 ms` per beat) and `beat_grid.time_signature` (`"4/4"`).
- `audio.foley_kit`: `studio-crisp`, `mechanical-tactile`, `minimal-soft`, or `silent`.
- `audio.lufs_target`: `-36.0..-6.0` LUFS (default `-14.0` LUFS).
- `audio.narration`: `path`, `text`, `voice`, `gain_db` (`-96.0..24.0`, default `0.0`).
- `audio.music`: `path`, `gain_db` (`-96.0..24.0`, default `-12.0`), `duck_db` (`-96.0..0.0`, default `-6.0`), `fade_in_ms` (`500`), `fade_out_ms` (`1000`).

## Canonical Presets (`blood-demo://presets`)

- **Studio Surfaces (`theme`):** `midnight`, `catppuccin`, `sunset`, `aurora`, `blood`, `minimal` (finishes: `sculpted_vignette`, `glass`, `brushed_metal`).
- **Camera Motion Curves (`camera[].motion`):** `spring` (preset `stiffness` `180`, preset `default_damping` `20`; `CameraKeyframe` schema default `damping` `22.0`), `ballistic` (stiffness `320`, damping `24`), `ease_in_out` (cubic Hermite `3u^2 - 2u^3`), `linear` (constant rate), `step` (instantaneous hold; MCP preset catalogue). Note: `blood.demo/v2` scene camera keyframes validate `spring`, `ballistic`, `linear`, and `ease_in_out`.
- **Device Mockups (`stage.device`):** `floating_slab`, `macbook_pro`, `studio_display`, `iphone`, `browser_window`, `terminal_window`, `none`.
- **Typing Cadences:** `smooth` (`42 ms`, jitter `4 ms`), `brisk` (`24 ms`, jitter `5 ms`), `human` (`58 ms`, jitter `22 ms`), `typewriter` (`85 ms`, jitter `10 ms`).
- **Caption Styles (`captions.style`):** `clean`, `high_contrast`, `minimal`.
- **Delivery Presets (`export`):**
  - `web`: 1080p60 fast-start MP4 optimised under the 5 MB web delivery budget.
  - `master`: 10-bit 1080p60 archival MP4.
  - `social-9x16`: 1080x1920 vertical 60fps MP4.
  - `prores`: 10-bit 4:2:2 QuickTime ProRes mezzanine master.

## `demo-builder/v1` Compatibility Notes

Legacy `demo-builder/v1` storyboards (with `"schema": "demo-builder/v1"` or implicit v1 root keys `mode`, `scenes`, `steps`, `frame`, or `terminal`) normalise automatically into the `blood.demo/v2` IR:
- Enforces the same `1 MiB` payload limit, max nesting depth `16`, and max array length `256`.
- Maps top-level `bpm`, `theme`, `export`, `frame`, `narration`, `music`, `captions`, `zoom`, and `highlight`/`highlights` into v2 equivalents.
- Maps `scenes` or `steps` (`browser`, `terminal`, and `card` modes) into `blood.demo/v2` scenes.

## WCAG 2.3.1 & Privacy-Blur Invariants

### WCAG 2.3.1 Flash Safety (`verify_frames`)
- Evaluates frame relative-luminance and linear-RGB sequences over a `1,000,000,000 ns` (1 second) sliding window.
- **General flash threshold:** at most `3` opposing flash pairs per second where luminance delta `>= 0.1` and the darker state has relative luminance `<= 0.8`.
- **Saturated-red threshold:** at most `3` opposing flash pairs per second where red chromaticity `R / (R + G + B) >= 0.8` and scaled `(R - G - B)` delta `>= 20.0`.

### Privacy Blur Hygiene
- Every `blur` rectangle must use normalised `0..1` source plate coordinates with `x >= 0`, `y >= 0`, `width in (0.0, 1.0]`, `height in (0.0, 1.0]`, `x + width <= 1.0`, and `y + height <= 1.0` (max `8` regions per scene, `radius` `0..64`).
- Privacy blurs are composited onto source plates **before** camera pan, zoom, and 2.5D stage transforms so sensitive tokens, emails, and keys remain masked across every camera move.
