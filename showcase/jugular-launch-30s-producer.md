# JUGULAR Launch - 30s Producer Treatment

Shared by native bloodshot and blood.demo. Canonical storyboard: `showcase/jugular-launch-30s.storyboard.json` (schema `blood.demo/director/v1`).

## Spec
- Duration 30.0s = 1800 frames @ 1920x1080, 60 fps. Every act boundary is frame-aligned.
- Look: FILM NOIR + DARK ELECTRO. Obsidian, rain-slicked factory floor; production lines are pulsing crimson arterial veins. Palette: black, obsidian, crimson, dark red; no pacemaker imagery.
- Audio: 124 BPM dark electro, mastered to -14 LUFS. 1 beat = 29.03 frames; 1 bar (4 beats) = 116.1 frames. Vein pulse and cuts ride the kick.
- Determinism: fixed per-shot seeds; no wall-clock inputs.

## Timeline
| Act | Time | Frames | Shot ids |
|---|---|---|---|
| I | 0-5s | 0-300 | a1-fly-in |
| II | 5-18.5s | 300-1110 | a2-vein-flight, a2-station-spine, a2-station-critic, a2-station-deck |
| III | 18.5-25s | 1110-1500 | a3-crane-pullout, a3-jugular-type |
| IV | 25-30s | 1500-1800 | a4-blood-wave, a4-fade-black |

## Act I (0-5s): Low noir fly-in
Camera skims low over wet obsidian, rain streaking, veins pulsing crimson on each kick. Slow dolly forward, shallow depth of field, a sub-bass drone builds.

## Act II (5-18.5s): Vein flight and three stations
- 5-8s: high-speed flight along the main vein, it splits into three branches.
- 8-11.5s Station 1, Event Spine / Parallel DAG: screencap of events fanning out across parallel DAG lanes.
- 11.5-15s Station 2, Adversarial Critic + Attestation: screencap of the critic rejecting a draft, then an attested pass.
- 15-18.5s Station 3, BloodHeroUI Control Deck: screencap of the control deck driving a render.
Each station is an industrial glass control room entered by a whip-zoom on a snare hit, with a 6-frame motion-blur smear.

## Act III (18.5-25s): Crane pull-out and title
- 18.5-22s: vertical crane pull-out, camera rises and pitches to 90 degrees top-down.
- 22-25s: the pulsing vein lines resolve into JUGULAR in sharp gothic typography, held for the final bar.

## Act IV (25-30s): Blood wave
- 25-28.5s: glossy crimson wave sweeps the floor, leaving a sea of dark red ripples.
- 28.5-30s: ripples fade to black; audio tails out.

## Acceptance
The storyboard parses with `parse_director`, shot durations sum to 30000 ms, and act boundaries land on frames 300, 1110, 1500. Checked by `src/studio/producer_storyboard_tests.blood`.
