#!/bin/sh
# Convert or process any audio/video file with ffmpeg.
#
# Required env:  INPUT   OUTPUT_DIR   OUTPUT_FILE (the extension decides the format)
# Optional env:  FFMPEG_ARGS   extra ffmpeg options placed before the output file, for example
#                              "-ar 16000 -ac 1"             (16 kHz mono wav)
#                              "-vn -c:a libopus -b:a 32k"   (voice note, use .ogg)
#                              "-ss 10 -t 30 -c copy"        (cut 30 s from second 10)
#                              "-vf scale=-2:720"            (resize video to 720p)
# Last stdout line is JSON: {"output": "..."}
set -eu

: "${INPUT:?INPUT is required}"
: "${OUTPUT_DIR:?OUTPUT_DIR is required}"
: "${OUTPUT_FILE:?OUTPUT_FILE is required}"
FFMPEG_ARGS="${FFMPEG_ARGS:-}"

[ -f "$INPUT" ] || { echo "file not found: $INPUT" >&2; exit 1; }
mkdir -p "$OUTPUT_DIR"
OUT="${OUTPUT_DIR}/${OUTPUT_FILE}"

LOGF=$(mktemp)
trap 'rm -f "$LOGF"' EXIT

# FFMPEG_ARGS is split into separate words on purpose
# shellcheck disable=SC2086
if ! ffmpeg -nostdin -y -hide_banner -i "$INPUT" $FFMPEG_ARGS "$OUT" > "$LOGF" 2>&1; then
  tail -n 30 "$LOGF" >&2
  exit 1
fi

python3 -c 'import json,sys; print(json.dumps({"output": sys.argv[1]}))' "$OUT"
