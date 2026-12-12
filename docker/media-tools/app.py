import os, shlex, shutil, subprocess, tempfile, uuid
import edge_tts
from fastapi import FastAPI, File, Form, HTTPException, UploadFile
from fastapi.responses import FileResponse
from pydantic import BaseModel
from starlette.background import BackgroundTask

app = FastAPI()


class TTSRequest(BaseModel):
    text: str
    voice: str = "en-US-AriaNeural"
    rate: str = "+0%"
    volume: str = "+0%"
    pitch: str = "+0Hz"


def remove_file(path):
    try:
        os.remove(path)
    except FileNotFoundError:
        pass


@app.get("/health")
def health():
    return {"ok": True}


@app.post("/tts")
async def tts(req: TTSRequest):
    out = os.path.join(tempfile.gettempdir(), f"{uuid.uuid4()}.mp3")
    try:
        await edge_tts.Communicate(
            req.text, req.voice, rate=req.rate, volume=req.volume, pitch=req.pitch
        ).save(out)
    except Exception as e:
        remove_file(out)
        raise HTTPException(status_code=500, detail=f"edge-tts failed: {e}")
    return FileResponse(out, media_type="audio/mpeg", filename="speech.mp3",
                        background=BackgroundTask(remove_file, out))


@app.post("/ffmpeg")
def run_ffmpeg(file: UploadFile = File(...), args: str = Form(""), ext: str = Form("mp3")):
    if not ext.isalnum():
        raise HTTPException(status_code=400, detail="ext must be letters/numbers only")
    work = tempfile.mkdtemp()
    inp = os.path.join(work, "input")
    out = os.path.join(work, f"output.{ext}")
    with open(inp, "wb") as f:
        shutil.copyfileobj(file.file, f)
    cmd = ["ffmpeg", "-y", "-i", inp, *shlex.split(args), out]
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=600)
    except subprocess.TimeoutExpired:
        shutil.rmtree(work, ignore_errors=True)
        raise HTTPException(status_code=504, detail="ffmpeg timed out")
    if r.returncode != 0:
        shutil.rmtree(work, ignore_errors=True)
        raise HTTPException(status_code=400, detail=r.stderr[-1500:])
    return FileResponse(out, filename=f"output.{ext}",
                        background=BackgroundTask(shutil.rmtree, work, ignore_errors=True))