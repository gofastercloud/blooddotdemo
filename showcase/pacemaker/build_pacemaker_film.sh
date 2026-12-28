#!/usr/bin/env bash
# Idempotent, SHA-256-cached build for the 20.0s Pacemaker bloodshot film.
# Usage: build_pacemaker_film.sh [--preflight-only]
# Caches audio and renders under ~/.cache/blooddotdemo/ keyed by input hashes.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
PROJECT="$HERE/pacemaker_launch_20s.json"
CACHE="${BLOODDEMO_CACHE:-$HOME/.cache/blooddotdemo}/pacemaker-bloodshot"
DIST="$ROOT/dist"
STILLS="${PACEMAKER_STILLS_DIR:-/tmp/pacemaker-stills}"
ASSETS="${PACEMAKER_ASSETS:-$HOME/.local/share/blooddotdemo/assets/pacemaker}"
MODE="render"
[ "${1:-}" = "--preflight-only" ] && MODE="preflight"

mkdir -p "$CACHE" "$DIST" "$STILLS"

sha() { shasum -a 256 | cut -d' ' -f1; }

# --- Audio: 72 BPM lub-dub, mechanical ticks, dark synth, 20.0s, -14 LUFS ------
AUDIO_SPEC="bpm=72;dur=20;lufs=-14;lubdub+ticks+pad;v1"
AUDIO_KEY="$(printf '%s' "$AUDIO_SPEC" | sha)"
AUDIO="$CACHE/score-$AUDIO_KEY.wav"
if [ ! -f "$AUDIO" ]; then
  # Beat period 60/72 s. Lub at 0, dub at +0.30 s (low sine thumps), 8 Hz-ish ticks
  # from Act II (t >= 5.5 s), detuned dark saw pad underneath.
  ffmpeg -v error -y \
    -f lavfi -i "aevalsrc='(0.9*sin(2*PI*55*mod(t,60/72))*exp(-18*mod(t,60/72)))+(0.6*sin(2*PI*48*max(mod(t,60/72)-0.3,0))*exp(-22*max(mod(t,60/72)-0.3,0))*gte(mod(t,60/72),0.3))':s=48000:d=20" \
    -f lavfi -i "anoisesrc=d=20:c=white:r=48000:a=0.3" \
    -f lavfi -i "aevalsrc='0.2*((2*mod(55*t,1)-1)+(2*mod(55.4*t,1)-1))*(0.6+0.4*sin(2*PI*t/10))':s=48000:d=20" \
    -filter_complex "[1:a]highpass=f=5000,volume='if(gte(t,5.5)*lt(mod(t,0.25),0.012),1,0)':eval=frame[tick];[2:a]lowpass=f=300[pad];[0:a][tick][pad]amix=inputs=3:normalize=0,loudnorm=I=-14:TP=-1.5:LRA=7,aresample=48000,atrim=0:20,asetpts=N/SR/TB" \
    -ac 2 -c:a pcm_s16le "$AUDIO.tmp.wav"
  mv "$AUDIO.tmp.wav" "$AUDIO"
fi
cp -f "$AUDIO" "$DIST/pacemaker_score.wav"

# --- Preflight: fast gates only ----------------------------------------------
bloodshot project validate "$PROJECT" --preflight
if [ "$MODE" = "preflight" ]; then
  for f in 60 420 780 1050; do
    bloodshot project still "$PROJECT" --at "f$f" -o "$STILLS/act_f$f.png"
  done
  echo "preflight-only: ok (stills in $STILLS)"
  exit 0
fi

# --- Full render, cached by project + plate + audio hashes -------------------
RENDER_KEY="$( { cat "$PROJECT" "$ASSETS"/*.png; printf '%s' "$AUDIO_KEY"; } | sha)"
RENDER="$CACHE/render-$RENDER_KEY.mp4"
OUT="$DIST/pacemaker-launch-20s-bloodshot.mp4"
if [ ! -f "$RENDER" ]; then
  bloodshot project render "$PROJECT" -o "$RENDER.tmp.mp4"
  mv "$RENDER.tmp.mp4" "$RENDER"
fi
cp -f "$RENDER" "$OUT"

# --- Contact sheet + QA --------------------------------------------------------
ffmpeg -v error -y -i "$OUT" -vf "fps=1/2,scale=480:-1,tile=5x2" -frames:v 1 "$DIST/pacemaker-launch-20s-bloodshot-sheet.png"
bloodshot project loudness "$PROJECT" --target -14 > "$DIST/pacemaker-launch-20s-bloodshot-qa.json"
echo "rendered: $OUT"
