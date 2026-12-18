"""media-tools: a small command runner for n8n.

n8n sends a shell command (and optional environment variables) to POST /sh.
Everything else (ffmpeg, edge-tts, yt-dlp, mkdir, mv, rm ...) is just a command.
This service must only be reachable from n8n (private Docker network, never
through the Cloudflare tunnel).
"""
import importlib.metadata
import os
import re
import signal
import subprocess
import threading
import time
from pathlib import Path
from typing import Any, Dict, List

from fastapi import FastAPI, HTTPException
from pydantic import BaseModel

app = FastAPI()

# The shared folder. n8n sees the same folder at the same path: /files.
MEDIA = Path(os.environ.get("MEDIA_DIR", "/files")).resolve()

# Heavy jobs (ffmpeg) run one at a time by default: this server has little RAM.
JOB_SLOTS = threading.Semaphore(int(os.environ.get("SH_MAX_JOBS", "1")))

ENV_NAME = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")


class ShRequest(BaseModel):
    cmd: str  # shell script to run (can be many lines)
    cwd: str = ""  # working folder: relative to /files, or an absolute path under /files
    timeout: int = 3600  # seconds; the whole process group is killed after this
    # Values handed to the script as environment variables ($POST_ID, $TEXT, ...).
    # Use this for everything that comes from outside instead of pasting it into cmd.
    env: Dict[str, Any] = {}
    # true: wait for the single heavy-job slot. false: run right away (quick commands
    # such as ls, mkdir, mv, rm) even while a long ffmpeg job is running.
    lock: bool = True


def safe_media_path(rel: str) -> Path:
    """Resolve a path and make sure it stays inside the shared folder."""
    p = (MEDIA / rel).resolve()
    if p != MEDIA and MEDIA not in p.parents:
        raise HTTPException(status_code=400, detail=f"path must stay inside {MEDIA}")
    return p


def first_line(cmd: List[str]) -> str:
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=30)
        out = (r.stdout or r.stderr).strip().splitlines()
        return out[0] if out else ""
    except Exception as e:  # noqa: BLE001
        return f"error: {e}"


def run_command(req: ShRequest, cwd: Path, env: Dict[str, str]) -> Dict[str, Any]:
    started = time.monotonic()
    proc = subprocess.Popen(
        ["sh", "-c", req.cmd],
        cwd=str(cwd),
        env=env,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        start_new_session=True,  # own process group, so a timeout can kill ffmpeg too
    )
    timed_out = False
    try:
        stdout, stderr = proc.communicate(timeout=req.timeout)
    except subprocess.TimeoutExpired:
        timed_out = True
        try:
            os.killpg(proc.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        stdout, stderr = proc.communicate()
    return {
        "ok": (proc.returncode == 0) and not timed_out,
        "returncode": proc.returncode,
        "timed_out": timed_out,
        "duration_seconds": round(time.monotonic() - started, 2),
        "stdout": (stdout or "")[-20000:],
        "stderr": (stderr or "")[-5000:],
    }


@app.get("/health")
def health():
    return {"ok": True}


@app.get("/versions")
def versions():
    return {
        "yt-dlp": first_line(["yt-dlp", "--version"]),
        "ffmpeg": first_line(["ffmpeg", "-version"]),
        "deno": first_line(["deno", "--version"]),
        "edge-tts": importlib.metadata.version("edge-tts"),
        "media_dir": str(MEDIA),
        "max_heavy_jobs": os.environ.get("SH_MAX_JOBS", "1"),
    }


@app.post("/sh")
def sh(req: ShRequest):
    cwd = safe_media_path(req.cwd)
    if not cwd.is_dir():
        raise HTTPException(status_code=404, detail=f"cwd folder not found: {cwd}")
    extra: Dict[str, str] = {}
    for key, value in req.env.items():
        if not ENV_NAME.match(key):
            raise HTTPException(status_code=400, detail=f"bad environment variable name: {key}")
        extra[key] = "" if value is None else str(value)
    env = {**os.environ, **extra}

    if req.lock:
        with JOB_SLOTS:
            return run_command(req, cwd, env)
    return run_command(req, cwd, env)