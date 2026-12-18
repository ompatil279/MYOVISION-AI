"""Check whether a simple single-frame classifier can already solve the task."""

import json
from pathlib import Path
import sys

import numpy as np

from features import angles
from run import dataset, sha

rows = dataset(Path(sys.argv[1]))
directory = Path(sys.argv[2])
folds = json.loads((directory / "cv.json").read_text())["folds"]
results = {"code": sha(Path(__file__))}
for position in ("first", "midpoint"):
    x = np.stack(
        [
            angles(r["points"])[0 if position == "first" else len(r["points"]) // 2]
            for r in rows
        ]
    )
    y = np.array([r["movement"] for r in rows])
    labels = np.unique(y)
    scores = []
    for f in folds:

        def indices(key):
            return np.array([r["subject"] in f["users"][key] for r in rows])

        train = indices("train")
        test = indices("test")
        means = np.stack([x[train & (y == k)].mean(0) for k in labels])
        distances = np.linalg.norm(x[test, None, :] - means, axis=-1)
        pred = labels[distances.argmin(1)]
        scores.append(int((pred == y[test]).sum()))
    results[position] = scores
print(json.dumps(results, indent=2))
