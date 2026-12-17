"""Optional stateless aggregate API. No images or identity fields."""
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
