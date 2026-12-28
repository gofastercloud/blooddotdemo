# WASMShark launch film (bloodshot, 24.0s)

`wasmshark_launch_24s.json` is a 1920x1080, 60 fps, 1440-frame project built from five staged
Nano Banana 3 plates (`~/.local/share/blooddotdemo/assets/wasmshark/`). Zero SVGs, zero narration.

| Act | Frames | Content |
| --- | --- | --- |
| I | 0-390 | `act1_ampoule_drop`: slow zoom into the blood drop in the Cherenkov-blue ampoule, blue halo pulse |
| II | 300-690 | `act2_fin_wake`: titanium fin wake, directional-blur whip-in, drifting spray particles |
| III | 600-1110 | `act3_mechanical_breach` slow-mo breach, then `act4_midair_turn` mid-air orbit (rotation + zoom) |
| IV | 1020-1440 | `act5_ripple_wordmark`: plunge into the circular splash, embossed crimson "WASMShark" ripple wordmark, crimson droplets, fade out |

A grade plus `film_grain` adjustment layer covers the whole film. Audio is synthesised by ffmpeg: Jaws-like
low string ostinato (E1/F1 at 90 BPM) under swelling saw strings, normalised to -14 LUFS, no narration.

## Build

```sh
showcase/wasmshark/build_wasmshark_film.sh --preflight-only   # audio, validate, preflight, 5 stills
showcase/wasmshark/build_wasmshark_film.sh                    # full render (run once, post-merge, on main)
```

Audio and renders are cached under `~/.cache/blooddotdemo/wasmshark-bloodshot/`, keyed by SHA-256 of
the project, plates and audio spec. The full render writes `dist/wasmshark-launch-24s-bloodshot.mp4`,
a contact sheet and a loudness QA JSON.

## Verification record

- `bloodshot project validate showcase/wasmshark/wasmshark_launch_24s.json` (run from `/tmp`): ok,
  1440 frames, rate 60, 1920x1080, 10 clips, markers act1..act4.
- Audio: 24.000 s track (ffprobe), built by the script into `dist/wasmshark_score.wav`.
- `project validate --preflight` and `project still --at f60|f420|f720|f900|f1260`: **not passable on
  this host.** The installed `/Users/dave/.local/bin/bloodshot` exits with
  `cannot run <cwd>/scripts/bloodshot` from any cwd (same as the Pacemaker and Jugular films). No stills
  were produced. Run `build_wasmshark_film.sh --preflight-only` where the bloodshot checkout provides
  `scripts/bloodshot`; stills go to `/tmp/wasmshark-stills/`.
- `blood test`: `wasmshark_film_tests.blood` decodes the project with `std.Json` into typed structs.

## Deviation: optical glow

The scene-level `optical_glow` op needs `--engine linear`, which rejects PNG plates and clip
transforms. The project uses the per-clip `glow` effect on the default engine instead.
