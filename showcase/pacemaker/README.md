# Pacemaker launch film (bloodshot, 20.0s)

`pacemaker_launch_20s.json` is a 1920x1080, 60 fps, 1200-frame project built from three staged
Nano Banana 3 plates (`~/.local/share/blooddotdemo/assets/pacemaker/`). It uses zero SVGs.

| Act | Frames | Content |
| --- | --- | --- |
| I | 0-300 | `act1_crimson_heart`, 72 BPM lub-dub scale keys, additive halo pulse, glowing ECG P-QRS-T `path` trace (trim sweep) |
| II | 300-720 | Dolly-zoom reveal: heart scales out while `act2_mechanical_heart` scales 1.55 to 1.0 and fades in; tick particle ring |
| III | 720-1020 | Fast macro zoom (2.4x) into `act3_pacemaker_chip`, directional blur whip-in |
| IV | 1020-1200 | Stencilled "PACEMAKER" and "AI-FIRST METRICS ENGINE WRITTEN IN BLOOD", fade to black |

A grade plus `film_grain` adjustment layer covers the whole film. Audio is synthesised by ffmpeg:
72 BPM lub-dub, mechanical ticks from Act II, dark saw pad, normalised to -14 LUFS.

## Build

```sh
showcase/pacemaker/build_pacemaker_film.sh --preflight-only   # audio, validate, preflight, 4 stills
showcase/pacemaker/build_pacemaker_film.sh                    # full render (run once, post-merge, on main)
```

Audio and renders are cached under `~/.cache/blooddotdemo/pacemaker-bloodshot/`, keyed by SHA-256 of
the project, plates and audio spec. The full render writes `dist/pacemaker-launch-20s-bloodshot.mp4`,
a contact sheet and a loudness QA JSON.

## Verification record

- `bloodshot project validate showcase/pacemaker/pacemaker_launch_20s.json` (run from `/tmp`): ok,
  1200 frames, rate 60, 1920x1080, 10 clips, markers act1..act4.
- Audio: 20.000 s track (ffprobe).
- `project validate --preflight` and `project still --at f60|f420|f780|f1050`: **not passable on
  this host.** The installed `/Users/dave/.local/bin/bloodshot` exits with
  `cannot run <cwd>/scripts/bloodshot` from any cwd (same as the Jugular film). No stills were
  produced. Run `build_pacemaker_film.sh --preflight-only` where the bloodshot checkout provides
  `scripts/bloodshot`; stills go to `/tmp/pacemaker-stills/`.
- `blood test`: `pacemaker_film_tests.blood` decodes the project with `std.Json` into typed structs.

## Deviation: optical glow

The scene-level `optical_glow` op needs `--engine linear`, which rejects PNG plates and clip
transforms. The project uses the per-clip `glow` effect on the default engine instead.
