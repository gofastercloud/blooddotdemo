#!/usr/bin/env bash
# Idempotent, SHA-256-cached build for the 24.0s WASMShark bloodshot film.
# Usage: build_wasmshark_film.sh [--preflight-only]
# Caches audio and renders under ~/.cache/blooddotdemo/ keyed by input hashes.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
PROJECT="$HERE/wasmshark_launch_24s.json"
CACHE="${BLOODDEMO_CACHE:-$HOME/.cache/blooddotdemo}/wasmshark-bloodshot"
DIST="$ROOT/dist"
STILLS="${WASMSHARK_STILLS_DIR:-/tmp/wasmshark-stills}"
ASSETS="${WASMSHARK_ASSETS:-$HOME/.local/share/blooddotdemo/assets/wasmshark}"
MODE="render"
[ "${1:-}" = "--preflight-only" ] && MODE="preflight"

mkdir -p "$CACHE" "$DIST" "$STILLS"

sha() { shasum -a 256 | cut -d' ' -f1; }

# --- Audio: Jaws-like low string ostinato + swelling strings, 24.0s, -14 LUFS --
# Ostinato alternates E1/F1 (41.2/43.7 Hz) every half beat at 90 BPM, saw-ish
# with a plucked envelope; the swell is a detuned saw chord rising from 4 s.
AUDIO_SPEC="dur=24;lufs=-14;ostinato=E1F1@90;swell=saw-chord;v1"
AUDIO_KEY="$(printf '%s' "$AUDIO_SPEC" | sha)"
AUDIO="$CACHE/score-$AUDIO_KEY.wav"
if [ ! -f "$AUDIO" ]; then
  ffmpeg -v error -y \
    -f lavfi -i "aevalsrc='0.9*(2*mod((41.2+2.5*lt(mod(t,1.3333),0.6667))*t,1)-1)*exp(-5*mod(t,0.6667))*min(1,t/2)':s=48000:d=24" \
    -f lavfi -i "aevalsrc='0.25*((2*mod(110*t,1)-1)+(2*mod(110.7*t,1)-1)+(2*mod(138.6*t,1)-1)+(2*mod(165*t,1)-1))*min(1,max(t-4,0)/16)':s=48000:d=24" \
    -filter_complex "[0:a]lowpass=f=220[ost];[1:a]lowpass=f=1200[sw];[ost][sw]amix=inputs=2:normalize=0,loudnorm=I=-14:TP=-1.5:LRA=7,aresample=48000,atrim=0:24,asetpts=N/SR/TB" \
    -ac 2 -c:a pcm_s16le "$AUDIO.tmp.wav"
  mv "$AUDIO.tmp.wav" "$AUDIO"
fi
cp -f "$AUDIO" "$DIST/wasmshark_score.wav"

# --- Preflight: fast gates only ----------------------------------------------
bloodshot project validate "$PROJECT" --preflight
if [ "$MODE" = "preflight" ]; then
  for f in 60 420 720 900 1260; do
    bloodshot project still "$PROJECT" --at "f$f" -o "$STILLS/act_f$f.png"
  done
  echo "preflight-only: ok (stills in $STILLS)"
  exit 0
fi

# --- Full render, cached by project + plate + audio hashes -------------------
RENDER_KEY="$( { cat "$PROJECT" "$ASSETS"/*.png; printf '%s' "$AUDIO_KEY"; } | sha)"
RENDER="$CACHE/render-$RENDER_KEY.mp4"
OUT="$DIST/wasmshark-launch-24s-bloodshot.mp4"
if [ ! -f "$RENDER" ]; then
  bloodshot project render "$PROJECT" -o "$RENDER.tmp.mp4"
  mv "$RENDER.tmp.mp4" "$RENDER"
fi
cp -f "$RENDER" "$OUT"

# --- Contact sheet + QA --------------------------------------------------------
ffmpeg -v error -y -i "$OUT" -vf "fps=1/2.4,scale=480:-1,tile=5x2" -frames:v 1 "$DIST/wasmshark-launch-24s-bloodshot-sheet.png"
bloodshot project loudness "$PROJECT" --target -14 > "$DIST/wasmshark-launch-24s-bloodshot-qa.json"
echo "rendered: $OUT"
