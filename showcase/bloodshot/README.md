# Jugular launch film (bloodshot, 30.0s)

`jugular_launch_30s.json` is a 1920x1080, 60 fps, 1800-frame film-noir project built from four
staged Nano Banana 3 plates (`~/.local/share/blooddotdemo/assets/jugular/`). It uses zero SVGs.

| Act | Frames | Plate | Motion |
| --- | --- | --- | --- |
| I | 0-300 | `act1_vein_floor` | Low fly-in (scale and ty keys), glow |
| II | 300-1110 | `act2_control_station` | Three whip-zoom station cuts with directional blur |
| III | 1110-1500 | `act3_topdown_jugular` | Crane pull-out (scale and rotation keys) |
| IV | 1500-1800 | `act4_blood_ripple` | Turbulent-displace ripple, fade to black |

Overlays: additive ember particles, and a grade plus `film_grain` adjustment layer. Audio is a
124 BPM dark-electro theme synthesised with ffmpeg and normalised to -14 LUFS.

## Build

```sh
showcase/bloodshot/build_bloodshot_film.sh --preflight-only   # audio, validate, preflight, 4 stills
showcase/bloodshot/build_bloodshot_film.sh                    # full render (run once, post-merge, on main)
```

Audio and renders are cached under `~/.cache/blooddotdemo/jugular-bloodshot/`, keyed by SHA-256 of the
project, plates and audio spec, so unchanged inputs never re-render. The full render writes
`dist/jugular-launch-30s-bloodshot.mp4`, a contact sheet and a loudness QA JSON.

## Verification record

- `bloodshot project validate showcase/bloodshot/jugular_launch_30s.json`: ok, 1800 frames,
  rate 60, 1920x1080, 9 clips, markers act1..act4.
- Audio: 30.000 s synthesised track.
- `project validate --preflight` and `project still --at f60|f540|f1260|f1650`: **not passable on
  this host.** From the repo root the installed `/Users/dave/.local/bin/bloodshot` exits with
  `cannot run <cwd>/scripts/bloodshot`. With a `scripts/bloodshot` shim in a scratch cwd
  (`/tmp/bs-run`) both commands get further and fail with `unknown command '_project-render'`,
  because the installed binary lacks the internal render subcommand. No stills were produced.
  Run `build_bloodshot_film.sh --preflight-only` where the bloodshot checkout provides
  `scripts/bloodshot`; stills go to `/tmp/jugular-stills/`.
- `blood test`: the four `bloodshot_render_tests.blood` tests decode the project with `std.Json`
  into typed structs, so malformed JSON or a missing field fails them.

## Deviation: optical glow

The scene-level `optical_glow` op requires `--engine linear`, which accepts only EXR stills and
rejects PNG plates and clip transforms. The project instead uses the per-clip `glow` effect on the
default engine.
