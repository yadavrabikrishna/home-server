#!/bin/sh
# Vertical video from an image + audio, with optional overlay, logo and burned-in subtitles.
#
# Required env:  IMAGE   AUDIO   OUTPUT_DIR   OUTPUT_FILE (for example final_123.mp4)
# Optional env:  SRT       subtitles file (SRT)
#                OVERLAY   PNG laid over the bottom of the video
#                LOGO      PNG placed top right
#                WIDTH (1080) HEIGHT (1920) FPS (25)
#                ZOOM (1 = slow zoom, 0 = still image)  ZOOM_SPEED (0.0015)  ZOOM_MAX (1.3)
#                LOGO_SIZE (180) LOGO_MARGIN (40)
#                FONTS_DIR (/files/assets/fonts)  FONT_NAME (Noto Sans Devanagari)
#                FONT_SIZE (20)  SUB_MARGIN_V (60)
#                PRESET (veryfast) CRF (23)  LOG_FILE (OUTPUT_DIR/<name>.log)
# Last stdout line is JSON: {"video": "...", "duration": 12.3, "log": "..."}
set -eu

: "${IMAGE:?IMAGE is required}"
: "${AUDIO:?AUDIO is required}"
: "${OUTPUT_DIR:?OUTPUT_DIR is required}"
: "${OUTPUT_FILE:?OUTPUT_FILE is required}"

SRT="${SRT:-}"
OVERLAY="${OVERLAY:-}"
LOGO="${LOGO:-}"
WIDTH="${WIDTH:-1080}"
HEIGHT="${HEIGHT:-1920}"
FPS="${FPS:-25}"
ZOOM="${ZOOM:-1}"
ZOOM_SPEED="${ZOOM_SPEED:-0.0015}"
ZOOM_MAX="${ZOOM_MAX:-1.3}"
LOGO_SIZE="${LOGO_SIZE:-180}"
LOGO_MARGIN="${LOGO_MARGIN:-40}"
FONTS_DIR="${FONTS_DIR:-/files/assets/fonts}"
FONT_NAME="${FONT_NAME:-Noto Sans Devanagari}"
FONT_SIZE="${FONT_SIZE:-20}"
SUB_MARGIN_V="${SUB_MARGIN_V:-60}"
PRESET="${PRESET:-veryfast}"
CRF="${CRF:-23}"

for f in "$IMAGE" "$AUDIO" "$SRT" "$OVERLAY" "$LOGO"; do
  if [ -n "$f" ] && [ ! -f "$f" ]; then
    echo "file not found: $f" >&2
    exit 1
  fi
done

mkdir -p "$OUTPUT_DIR"
OUT="${OUTPUT_DIR}/${OUTPUT_FILE}"
LOG="${LOG_FILE:-${OUTPUT_DIR}/${OUTPUT_FILE%.*}.log}"

DURATION=$(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$AUDIO")
TOTAL_FRAMES=$(echo "$DURATION * $FPS" | bc | cut -d'.' -f1)
[ -n "$TOTAL_FRAMES" ] || TOTAL_FRAMES=1

# Inputs: 0 = image, 1 = audio, then optional overlay and logo
set -- -y -loop 1 -i "$IMAGE" -i "$AUDIO"
IDX=2
OVERLAY_IDX=""
LOGO_IDX=""
if [ -n "$OVERLAY" ]; then
  set -- "$@" -loop 1 -i "$OVERLAY"
  OVERLAY_IDX=$IDX
  IDX=$((IDX + 1))
fi
if [ -n "$LOGO" ]; then
  set -- "$@" -loop 1 -i "$LOGO"
  LOGO_IDX=$IDX
  IDX=$((IDX + 1))
fi

# Filter graph
FC="[0:v]scale=${WIDTH}:${HEIGHT}:force_original_aspect_ratio=increase,crop=${WIDTH}:${HEIGHT}"
if [ "$ZOOM" = "1" ]; then
  FC="${FC},zoompan=z='min(zoom+${ZOOM_SPEED},${ZOOM_MAX})':d=${TOTAL_FRAMES}:s=${WIDTH}x${HEIGHT}:fps=${FPS}"
else
  FC="${FC},fps=${FPS}"
fi
FC="${FC}[bg]"
LAST="bg"

if [ -n "$OVERLAY_IDX" ]; then
  FC="${FC};[${LAST}][${OVERLAY_IDX}:v]overlay=0:H-h[with_overlay]"
  LAST="with_overlay"
fi
if [ -n "$LOGO_IDX" ]; then
  FC="${FC};[${LOGO_IDX}:v]scale=${LOGO_SIZE}:${LOGO_SIZE}[scaled_logo];[${LAST}][scaled_logo]overlay=main_w-overlay_w-${LOGO_MARGIN}:${LOGO_MARGIN}[with_logo]"
  LAST="with_logo"
fi
if [ -n "$SRT" ]; then
  # Copy to a plain temporary name so odd characters in the real path cannot break the filter
  TMPD=$(mktemp -d)
  trap 'rm -rf "$TMPD"' EXIT
  cp "$SRT" "$TMPD/sub.srt"
  FC="${FC};[${LAST}]subtitles=${TMPD}/sub.srt:fontsdir=${FONTS_DIR}:force_style='FontName=${FONT_NAME},FontSize=${FONT_SIZE},PrimaryColour=&H00FFFFFF,OutlineColour=&H00000000,Outline=2,Bold=1,Alignment=2,MarginV=${SUB_MARGIN_V},MarginL=40,MarginR=40,WrapStyle=0'[with_subs]"
  LAST="with_subs"
fi
FC="${FC};[${LAST}]null[v]"

set -- "$@" -filter_complex "$FC" -map "[v]" -map 1:a \
  -c:v libx264 -preset "$PRESET" -crf "$CRF" -c:a aac -pix_fmt yuv420p \
  -movflags +faststart -shortest "$OUT"

if ! ffmpeg -nostdin "$@" > "$LOG" 2>&1; then
  tail -n 30 "$LOG" >&2
  exit 1
fi

python3 -c 'import json,sys; print(json.dumps({"video": sys.argv[1], "duration": float(sys.argv[2]), "log": sys.argv[3]}))' "$OUT" "$DURATION" "$LOG"
