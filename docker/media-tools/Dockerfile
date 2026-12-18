FROM python:3.12-slim

# ffmpeg: audio/video. fontconfig: lets ffmpeg subtitles find fonts (and gives you fc-scan).
# nodejs is no longer used by yt-dlp (Debian's Node 20 is too old for it). It stays in this
# line only so Docker can reuse the cached layer; on a future full rebuild you can delete it
# and move bc (below) into this line.
RUN apt-get update && apt-get install -y --no-install-recommends \
      ffmpeg nodejs fontconfig \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt \
 && pip install --no-cache-dir -U --pre "yt-dlp[default]"

# Deno: the JavaScript runtime recommended by yt-dlp for YouTube (needs 2.3.0 or newer).
# Downloaded with Python so no extra apt packages are needed.
RUN python -c "import io,os,urllib.request,zipfile; d=urllib.request.urlopen('https://github.com/denoland/deno/releases/latest/download/deno-x86_64-unknown-linux-gnu.zip').read(); zipfile.ZipFile(io.BytesIO(d)).extract('deno','/usr/local/bin'); os.chmod('/usr/local/bin/deno',0o755)" \
 && deno --version

# Deno is enabled by default in yt-dlp; this line only makes it explicit.
RUN echo "--js-runtimes deno" > /etc/yt-dlp.conf

# Extra shell tools for your scripts (bc is used by generate-video.sh).
# Kept as its own layer so the big layers above stay cached.
# Add more here the same way (for example: bc curl jq).
RUN apt-get update && apt-get install -y --no-install-recommends bc \
    && rm -rf /var/lib/apt/lists/* \
 && echo "12.34 * 25" | bc

COPY app.py .
CMD ["uvicorn", "app:app", "--host", "0.0.0.0", "--port", "8000"]