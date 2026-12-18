#!/bin/sh
# Speech (mp3) + timed subtitles (srt) with edge-tts.
#
# Required env:  OUTPUT_DIR   BASENAME   and TEXT (or TEXT_FILE)
# Optional env:  VOICE (ne-NP-HemkalaNeural)  RATE (+0%)  VOLUME (+0%)  PITCH (+0Hz)
#                FIX_SRT (1 = close gaps between subtitle cues)   SAVE_TEXT (1 = keep BASENAME.txt)
# Output files:  OUTPUT_DIR/BASENAME.mp3   OUTPUT_DIR/BASENAME.srt   (and BASENAME.txt)
# Last stdout line is JSON: {"mp3": "...", "srt": "..."}
set -eu

: "${OUTPUT_DIR:?OUTPUT_DIR is required}"
: "${BASENAME:?BASENAME is required}"
VOICE="${VOICE:-ne-NP-HemkalaNeural}"
RATE="${RATE:-+0%}"
VOLUME="${VOLUME:-+0%}"
PITCH="${PITCH:-+0Hz}"
FIX_SRT="${FIX_SRT:-1}"
SAVE_TEXT="${SAVE_TEXT:-1}"

mkdir -p "$OUTPUT_DIR"
MP3="${OUTPUT_DIR}/${BASENAME}.mp3"
SRT="${OUTPUT_DIR}/${BASENAME}.srt"
TXT="${OUTPUT_DIR}/${BASENAME}.txt"

if [ -n "${TEXT_FILE:-}" ]; then
  [ -f "$TEXT_FILE" ] || { echo "TEXT_FILE not found: $TEXT_FILE" >&2; exit 1; }
  [ "$TEXT_FILE" = "$TXT" ] || cp "$TEXT_FILE" "$TXT"
elif [ -n "${TEXT:-}" ]; then
  printf '%s' "$TEXT" > "$TXT"
else
  echo "TEXT or TEXT_FILE is required" >&2
  exit 1
fi

edge-tts --voice "$VOICE" --rate="$RATE" --volume="$VOLUME" --pitch="$PITCH" \
  --file "$TXT" --write-media "$MP3" --write-subtitles "$SRT"

# Exact timestamp overlap/gap fix: each cue ends exactly where the next one starts
if [ "$FIX_SRT" = "1" ]; then
python3 - "$SRT" <<'PY'
import re, sys

srt_path = sys.argv[1]
with open(srt_path, "r", encoding="utf-8") as f:
    content = f.read()

pattern = r"(\d{2}:\d{2}:\d{2},\d{3}) --> (\d{2}:\d{2}:\d{2},\d{3})"
matches = list(re.finditer(pattern, content))

new_content = content
for i in range(len(matches) - 1):
    curr_end_str = matches[i].group(2)
    next_start_str = matches[i + 1].group(1)
    if curr_end_str != next_start_str:
        old_timeframe = matches[i].group(0)
        new_timeframe = f"{matches[i].group(1)} --> {next_start_str}"
        new_content = new_content.replace(old_timeframe, new_timeframe)

with open(srt_path, "w", encoding="utf-8") as f:
    f.write(new_content)
PY
fi

[ "$SAVE_TEXT" = "1" ] || rm -f "$TXT"
python3 -c 'import json,sys; print(json.dumps({"mp3": sys.argv[1], "srt": sys.argv[2]}))' "$MP3" "$SRT"
