# media-tools scripts

n8n calls `POST http://media-tools:8000/sh`. The `cmd` field is always the same short line, for
example `sh /scripts/generate-video.sh`. Everything that changes (input files, output folder,
output file name, options) goes in `env`. Inside the container the shared media folder is `/files`
(the same path n8n uses; on the host it is `/home/rabikryadav/media`).

Every script creates `OUTPUT_DIR` if needed, fails with a clear message when a required variable
or input file is missing, and prints a JSON result on its last stdout line:
`JSON.parse($json.stdout.trim().split('\n').pop())`

| Script | Required env | Optional env | Result |
|---|---|---|---|
| `generate-tts.sh` | `OUTPUT_DIR`, `BASENAME`, `TEXT` (or `TEXT_FILE`) | `VOICE`, `RATE`, `VOLUME`, `PITCH`, `FIX_SRT`, `SAVE_TEXT` | `{"mp3", "srt"}` |
| `generate-video.sh` | `IMAGE`, `AUDIO`, `OUTPUT_DIR`, `OUTPUT_FILE` | `SRT`, `OVERLAY`, `LOGO`, `WIDTH`, `HEIGHT`, `FPS`, `ZOOM`, `ZOOM_SPEED`, `ZOOM_MAX`, `LOGO_SIZE`, `LOGO_MARGIN`, `FONTS_DIR`, `FONT_NAME`, `FONT_SIZE`, `SUB_MARGIN_V`, `PRESET`, `CRF`, `LOG_FILE` | `{"video", "duration", "log"}` |
| `download-video.sh` | `URL`, `OUTPUT_DIR` | `NAME`, `MAX_HEIGHT`, `AUDIO_ONLY`, `MAX_FILESIZE`, `COOKIES` | `{"path"}` |
| `convert-media.sh` | `INPUT`, `OUTPUT_DIR`, `OUTPUT_FILE` | `FFMPEG_ARGS` | `{"output"}` |

Defaults are listed at the top of each script.

## n8n HTTP Request node (same for every script)

- Method `POST`, URL `http://media-tools:8000/sh`
- Body Content Type `JSON`, Specify Body `Using Fields Below`
- Field `cmd` (fixed text): `sh /scripts/generate-video.sh`
- Field `env` (expression, see the examples below)
- Field `lock` (optional): `true` (default) queues heavy jobs one at a time; `false` runs right away
- Options: Timeout `3600000`, Never Error on, then an IF node on `{{ $json.ok }}`

Response: `ok`, `returncode`, `timed_out`, `duration_seconds`, `stdout`, `stderr`.

## `env` examples

Text to speech (custom folder and file name):
```
{{ {
  OUTPUT_DIR: `/files/downloads/scripts/${$json.wp_post_id}`,
  BASENAME: `voice_${$json.wp_post_id}`,
  TEXT: $json.script,
  VOICE: 'ne-NP-HemkalaNeural'
} }}
```
Video with Nepali captions, overlay and logo:
```
{{ {
  IMAGE: `/files/downloads/scripts/${$json.wp_post_id}/featured_${$json.wp_post_id}.jpg`,
  AUDIO: `/files/downloads/scripts/${$json.wp_post_id}/voice_${$json.wp_post_id}.mp3`,
  SRT: `/files/downloads/scripts/${$json.wp_post_id}/voice_${$json.wp_post_id}.srt`,
  OVERLAY: '/files/assets/overlay.png',
  LOGO: '/files/assets/logo.png',
  OUTPUT_DIR: `/files/news/videos/${$json.wp_post_id}`,
  OUTPUT_FILE: `final_${$json.wp_post_id}.mp4`
} }}
```
Download a video, voice-note conversion:
```
{{ { URL: $json.video_url, OUTPUT_DIR: '/files/downloads/videos', NAME: `clip_${$json.id}`, MAX_HEIGHT: 720 } }}
{{ { INPUT: '/files/news/audio/a.mp3', OUTPUT_DIR: '/files/news/voice-notes', OUTPUT_FILE: 'a.ogg', FFMPEG_ARGS: '-vn -c:a libopus -b:a 32k' } }}
```

## Your own one-off commands

The old way still works: put any shell text in `cmd`, for example
`mkdir -p /files/news/2026-12 && ls -lah /files/news`, and pass values in `env`.
Use `lock: false` for quick file commands so they do not wait behind a long ffmpeg job.

## Changing or adding a script

Scripts are mounted read-only from this folder, so after you edit one the next call uses it. No
rebuild. Run one by hand to test:
`docker compose exec media-tools sh -c 'IMAGE=... AUDIO=... OUTPUT_DIR=... OUTPUT_FILE=t.mp4 sh /scripts/generate-video.sh'`
