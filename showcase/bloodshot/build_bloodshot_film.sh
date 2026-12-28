#!/usr/bin/env bash
# Idempotent, SHA-256-cached build for the 30.0s Jugular bloodshot film.
# Usage: build_bloodshot_film.sh [--preflight-only]
# Caches audio and renders under ~/.cache/blooddotdemo/ keyed by input hashes.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
PROJECT="$HERE/jugular_launch_30s.json"
CACHE="${BLOODDEMO_CACHE:-$HOME/.cache/blooddotdemo}/jugular-bloodshot"
DIST="$ROOT/dist"
STILLS="${JUGULAR_STILLS_DIR:-/tmp/jugular-stills}"
ASSETS="${JUGULAR_ASSETS:-$HOME/.local/share/blooddotdemo/assets/jugular}"
MODE="render"
[ "${1:-}" = "--preflight-only" ] && MODE="preflight"

mkdir -p "$CACHE" "$DIST" "$STILLS"

sha() { shasum -a 256 | cut -d' ' -f1; }

# --- Audio: 124 BPM dark electro, 30.0s, normalised to -14 LUFS --------------
AUDIO_SPEC="bpm=124;dur=30;lufs=-14;v1"
AUDIO_KEY="$(printf '%s' "$AUDIO_SPEC" | sha)"
AUDIO="$CACHE/theme-$AUDIO_KEY.wav"
if [ ! -f "$AUDIO" ]; then
  # Beat period 60/124 s. Kick on every beat, offbeat hat, saw bassline.
  ffmpeg -v error -y \
    -f lavfi -i "aevalsrc='0.9*sin(2*PI*(48+90*exp(-30*mod(t,60/124)))*mod(t,60/124))*exp(-6*mod(t,60/124))':s=48000:d=30" \
    -f lavfi -i "anoisesrc=d=30:c=white:r=48000:a=0.25" \
    -f lavfi -i "aevalsrc='0.35*(2*mod(55*t,1)-1)*(0.6+0.4*sin(2*PI*t*124/60/2))':s=48000:d=30" \
    -filter_complex "[1:a]highpass=f=7000,volume='if(lt(mod(t+30/124,60/124),0.04),1,0)':eval=frame[hat];[2:a]lowpass=f=240[bass];[0:a][hat][bass]amix=inputs=3:normalize=0,loudnorm=I=-14:TP=-1.5:LRA=7,aresample=48000,atrim=0:30,asetpts=N/SR/TB" \
    -ac 2 -c:a pcm_s16le "$AUDIO.tmp.wav"
  mv "$AUDIO.tmp.wav" "$AUDIO"
fi
cp -f "$AUDIO" "$DIST/jugular_theme.wav"

# --- Preflight: fast gates only ----------------------------------------------
bloodshot project validate "$PROJECT" --preflight
if [ "$MODE" = "preflight" ]; then
  for f in 60 540 1260 1650; do
    bloodshot project still "$PROJECT" --at "f$f" -o "$STILLS/act_f$f.png"
  done
  echo "preflight-only: ok (stills in $STILLS)"
  exit 0
fi

# --- Full render, cached by project + plate + audio hashes -------------------
RENDER_KEY="$( { cat "$PROJECT" "$ASSETS"/*.png; printf '%s' "$AUDIO_KEY"; } | sha)"
RENDER="$CACHE/render-$RENDER_KEY.mp4"
OUT="$DIST/jugular-launch-30s-bloodshot.mp4"
if [ ! -f "$RENDER" ]; then
  bloodshot project render "$PROJECT" -o "$RENDER.tmp.mp4"
  mv "$RENDER.tmp.mp4" "$RENDER"
fi
cp -f "$RENDER" "$OUT"

# --- Contact sheet + QA --------------------------------------------------------
ffmpeg -v error -y -i "$OUT" -vf "fps=1/3,scale=480:-1,tile=5x2" -frames:v 1 "$DIST/jugular-launch-30s-bloodshot-sheet.png"
bloodshot project loudness "$PROJECT" --target -14 > "$DIST/jugular-launch-30s-bloodshot-qa.json"
echo "rendered: $OUT"
