---
name: cutaway-director
description: Direct a cutaway film as the Wave 1 Producer. Choose the native Bloodshot mode for each shot (2D/2.5D Stage and LayerTransform, WebApp Hero3DStaticScreen with analytical Stage.video_clipped, or full Scene3D on MetalRT) and iterate low-SPP keyframe-first (verify CLEAN, CPU scout, BLOODSHOT_SPP=8 640x360 stills and contact sheet, FilmParams --set tuning) before any heavy 30 s per frame MetalRT render. Use when writing film/spec.blood, choosing a shot kind or render mode, planning a preview or render, or tuning FilmParams (SPEC.md §3.2, §8, §9).
---

# cutaway director

You are the Producer (Wave 1). You write `film/spec.blood`: `DemoParams`, `bind_controls`, `beat_grid`, `cuts`, the `ShotId` enum and the 3D screen quad sizes in SI metres. Your decisions set the cost of every later wave, so pick the cheapest mode that still sells the shot, and prove each choice at low sample count before anyone spends GPU time.

Only use Bloodshot 0.0.23 signatures from `board_bloodshot_catalog`. Never invent a name, flag or path.

## 1. Choose the native mode per shot

Pick one mode for each shot and record it in `spec.blood` through the `shot_kind` you bind to that shot (`Hero3DStaticScreen`, `Hero3DLiveVideo`, `FullBleedCapture` or `KineticTitle3D`, SPEC.md §3.2).

| Mode | Use when | Bloodshot pieces | `shot_kind` |
|---|---|---|---|
| **A. 2D / 2.5D** | The shot is flat UI, a title card or a motion graphic with no 3D object to light. | `Stage`, `LayerTransform`, the stage kit at `src/stage/kit`. No `Scene3D`. Cheapest, and renders fast on CPU and MetalRT. | `FullBleedCapture` or `KineticTitle3D` |
| **B. WebApp in a 3D device** | The WebApp sits inside a 3D device frame. Use this as the default for any WebApp demo. | Static screenshots on `Material3D` over a beveled `Mesh3D.panel()` for `Hero3DStaticScreen` (`clearcoat: 0.3`, `coat_roughness: 0.08`). For live interaction, `Stage.video_clipped` placed from `project_screen_quad`, which is an analytical 4-corner projection of `Camera3D` and `Transform3D`. Keep the panel within 15 degrees of yaw and pitch during live motion. | `Hero3DStaticScreen` (stills), `Hero3DLiveVideo` (live) |
| **C. Full Scene3D on MetalRT** | The brief needs a real 3D environment, such as bounce light, glass or depth of field that the lighting must truly solve. Use it sparingly. | Full `Scene3D` path-traced on MetalRT with OIDN denoise. Only `cutaway render` runs it, at final quality. | `Hero3DStaticScreen`, with the environment noted in a comment in `spec.blood` |

Decision rules:

- Default to **B** for any WebApp shot. Video plates never go into `Geometry3D`, because its image bank is static and capped at 2,048 images.
- Use **A** when no 3D object is needed. Do not put 3D in a shot just because it looks richer.
- Use **C** only when the brief asks for a real 3D environment. Justify it in a comment, because each frame costs about 30 s on MetalRT.
- Keep one mode per shot. Do not mix modes inside a shot.
- Use SI metres for every quad and mesh size (`1.0 = 1 m`).

## 2. Iterate keyframe-first at low SPP

Heavy renders come last. Work through this ladder in order and do not skip a rung.

1. **Verify CLEAN.** Run `./scripts/bloodshot verify <slug>`, then `./target/<slug> --lint --json`. This is CPU only and takes under 1 s. It must report 0 defects, covering layout overflow, clipping, contrast, pops, the primitive budgets and loudness. Fix every defect before you go further.
2. **CPU scout.** Still on the CPU, read `--params --json` and check the 3D hits with `--pick x,y --at <frame> --json` on each hero frame. Confirm the camera ray lands on the intended screen or mesh and not on empty sky or an occluder.
3. **Low-SPP keyframe stills.** Render stills at `BLOODSHOT_SPP=8` and 640x360 with `--stills`. Use the flag names from `board_bloodshot_catalog`. Review `.cutaway/stills/contact_sheet.png`. Check framing, the screen quad, the text and the captions. Do not judge lighting noise at 8 SPP, because it is meant to be noisy.
4. **FilmParams tuning.** Change values with `--set key=val` and regenerate the sheet with `cutaway preview --mode sheet --set ...`. Repeat until the sheet is right. Persist accepted values with `--save-params`, which writes `.cutaway/params.override.json`. Prefer this over editing code, so a Critic verdict of ParamTuned stays cheap.
5. **Final render, human only.** `cutaway render` at `BLOODSHOT_SPP=64` on MetalRT (about 30 s per frame) is the last step. The operator triggers it. The director never starts a full 1080p60 render during a build.

Never start a MetalRT render above 8 SPP while iterating. Never edit the mode of a shot after its stills pass unless the Critic bounces it for a structural defect.

## 3. Receipt

Finish with one 5-field receipt: `shot_id`, `domain` (`Edit`), `artifact_sha256` of `film/spec.blood`, `metrics_json` (for example the lint defect count and the SPP used for the stills), and `verdict`. Use `Ready` when the CLEAN and keyframe checks pass. Use `BounceSlot` only for a structural defect that the mode choice cannot fix.

## Toolchain note

`cutaway` compiles on Blood `0.0.25`. Scripts and film packages run only through the isolated Blood `0.0.23` Bloodshot workspace (`~/.cache/cutaway/bloodshot/`). Do not build film code with the orchestrator toolchain.
