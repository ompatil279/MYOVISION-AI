"""Replay real UI-PRMD deep squats through the app rules. No training."""
from pathlib import Path
import json
import subprocess
import sys

from features import angles
from run import dataset

rows = dataset(Path(sys.argv[1]))
# Vicon X = sagittal direction, Y = lateral, Z = vertical. Sample at 25 Hz.
clips = [
    dict(subject=r["subject"], split=r["split"], file=r["file"],
         points=r["points"][::4].tolist(),
         knees=angles(r["points"][::4])[:, 6:8].tolist(),
         valid=r["valid"][::4].tolist())
    for r in rows if r["movement"] == 1
]
assert len(clips) == 50
subprocess.run(["dart", str(Path(__file__).with_name("squat_transfer.dart"))],
               input=json.dumps(clips, allow_nan=False), text=True, check=True)
