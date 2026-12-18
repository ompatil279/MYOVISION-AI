"""Optional aggregate API and single-owner encrypted snapshot."""
from fastapi import FastAPI
from pydantic import BaseModel, ConfigDict, Field

app = FastAPI(title="MYOVISION AI", version="0.1.0")


class Session(BaseModel):
    model_config = ConfigDict(extra="forbid", strict=True)
    seconds: int = Field(ge=1, le=86400)
    reps: int = Field(ge=0, le=10000)


@app.get("/health")
def health():
    return {"status": "ok"}


@app.post("/v1/summary")
def summary(sessions: list[Session]):
    return {"sessions": len(sessions), "seconds": sum(s.seconds for s in sessions),
            "reps": sum(s.reps for s in sessions)}


import hmac
import os
import re
import tempfile
from pathlib import Path
from fastapi import HTTPException, Request, Response


@app.api_route("/v1/snapshot", methods=["GET", "PUT", "DELETE"])
async def snapshot(request: Request):
    token = os.environ.get("MYOVISION_SYNC_TOKEN", "")
    if not re.fullmatch(r"[A-Za-z0-9_-]{32,128}", token):
        raise HTTPException(503)
    if not hmac.compare_digest(request.headers.get("authorization", "").encode(),
                               f"Bearer {token}".encode()):
        raise HTTPException(401)
    root = Path(os.environ.get("MYOVISION_DATA", "/data"))
    path = root / "snapshot.bin"
    if request.method == "GET":
        try:
            return Response(path.read_bytes(), media_type="application/octet-stream",
                            headers={"Cache-Control": "no-store"})
        except FileNotFoundError:
            raise HTTPException(404)
    if request.method == "DELETE":
        path.unlink(missing_ok=True)
    else:
        if request.headers.get("content-type") != "application/octet-stream":
            raise HTTPException(415)
        body = bytearray()
        async for chunk in request.stream():
            if len(body) + len(chunk) > 2048:
                raise HTTPException(413)
            body.extend(chunk)
        if len(body) < 28:
            raise HTTPException(400)
        with tempfile.NamedTemporaryFile(dir=root, delete=False) as tmp:
            try:
                tmp.write(body)
                tmp.close()
                os.replace(tmp.name, path)
            finally:
                Path(tmp.name).unlink(missing_ok=True)
    return Response(status_code=204)
