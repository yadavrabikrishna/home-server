#!/bin/sh
# Download one video (or its audio) with yt-dlp. Only download content you own or may reuse.
#
# Required env:  URL   OUTPUT_DIR
# Optional env:  NAME          file name without extension (default: the video id)
#                MAX_HEIGHT    (720)
#                AUDIO_ONLY    (0; 1 = save an mp3 instead of a video)
#                MAX_FILESIZE  (500M)
#                COOKIES       path to a cookies.txt (only if really needed)
# Last stdout line is JSON: {"path": "..."}
set -eu

: "${URL:?URL is required}"
: "${OUTPUT_DIR:?OUTPUT_DIR is required}"
NAME="${NAME:-%(id)s}"
MAX_HEIGHT="${MAX_HEIGHT:-720}"
AUDIO_ONLY="${AUDIO_ONLY:-0}"
MAX_FILESIZE="${MAX_FILESIZE:-500M}"
COOKIES="${COOKIES:-}"

mkdir -p "$OUTPUT_DIR"
RESULT=$(mktemp)
trap 'rm -f "$RESULT"' EXIT

set -- --no-playlist --no-progress --max-filesize "$MAX_FILESIZE" \
  -P "$OUTPUT_DIR" -o "${NAME}.%(ext)s" --print "after_move:%(filepath)s"
if [ "$AUDIO_ONLY" = "1" ]; then
  set -- "$@" -f "bestaudio/best" -x --audio-format mp3
else
  set -- "$@" -t mp4 -f "bv*[height<=?${MAX_HEIGHT}]+ba/b[height<=?${MAX_HEIGHT}]"
fi
if [ -n "$COOKIES" ]; then
  set -- "$@" --cookies "$COOKIES"
fi

yt-dlp "$@" -- "$URL" > "$RESULT"

OUT=$(tail -n 1 "$RESULT")
[ -n "$OUT" ] || { echo "yt-dlp printed no file path" >&2; exit 1; }
python3 -c 'import json,sys; print(json.dumps({"path": sys.argv[1]}))' "$OUT"
