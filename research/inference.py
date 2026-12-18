"""Research only. No automatic app connection, labels, telemetry or model promotion."""

import argparse
import json
from hashlib import sha256
from pathlib import Path
import sqlite3
import numpy as np
import onnxruntime as ort
from features import features


def predictor(directory):
    meta = json.loads((directory / "report.json").read_text())

    def checked(name, expected):
        data = (directory / name).read_bytes()
        if sha256(data).hexdigest() != expected:
            raise ValueError("Model bundle mismatch")
        return data

    config = json.loads(checked("input.json", meta["normalization_sha256"]))
    graph = checked("quantized.onnx", meta["exports"]["quantized.onnx"]["sha256"])
    session = ort.InferenceSession(graph, providers=["CPUExecutionProvider"])

    def predict(points):
        seq = (features(points) - np.array(config["mean"])) / np.array(config["std"])
        scores = session.run(None, {"sequence": seq[None].astype("float32")})[0][0]
        return config["labels"][scores.argmax()]

    return predict


def from_clip(frames):
    if len(frames) < 8:
        raise ValueError("Insufficient frames")
    ts = np.diff([row[0] for row in frames])
    if (ts <= 0).any() or (ts > 350).any():
        raise ValueError("Noncontinuous clip")
    x = np.asarray([r[1] for r in frames], dtype=float)
    if x.shape != (len(frames), 36) or not np.isfinite(x).all():
        raise ValueError("Incomplete landmarks")
    return x.reshape(-1, 12, 3)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(
        description="Offline research on a consented local SQLite copy"
    )
    cli.add_argument("journal", type=Path)
    cli.add_argument("set_id", type=int)
    cli.add_argument("rep", type=int)
    cli.add_argument("--bundle", type=Path, default=Path("ui-prmd-v1"))
    args = cli.parse_args()
    with sqlite3.connect(args.journal.resolve().as_uri() + "?mode=ro", uri=True) as db:
        if db.execute("PRAGMA user_version").fetchone()[0] != 2:
            cli.error("Only legacy v2 copies are supported. Keep encrypted v3 journals on device.")
        record = db.execute(
            "SELECT metrics FROM sessions WHERE id=?", (args.set_id,)
        ).fetchone()
    if not record or not record[0]:
        cli.error("No metrics")
    clip = (json.loads(record[0]).get("heat") or {}).get("clips", {}).get(str(args.rep))
    if not clip or args.rep <= 0:
        cli.error("No retained movement clip")
    print("Exploratory four-class match only. Camera transfer unvalidated.")
    print(predictor(args.bundle)(from_clip(clip)))
