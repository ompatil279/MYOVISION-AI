"""Exploratory blocked CV after the fixed pilot. No retuning or promotion."""

from pathlib import Path
import sys
import torch
import numpy as np
from features import features
from fetch import MOVES
from run import ARCH, SEED, train, dataset, evaluate, sha, save


def main(root, out):
    torch.set_num_threads(1)
    torch.set_num_interop_threads(1)
    torch.use_deterministic_algorithms(True)
    torch.backends.mha.set_fastpath_enabled(False)
    rows = dataset(root)
    users = np.array([r["subject"] for r in rows])
    x = torch.from_numpy(np.stack([features(r["points"]) for r in rows]))
    y = torch.tensor([list(MOVES).index(r["movement"]) for r in rows])
    folds = []
    for f in range(5):
        group = (users - 1) // 2
        mask = group == f
        val = group == (f - 1) % 5
        ids = {
            k: torch.from_numpy(np.flatnonzero(m))
            for k, m in {
                "train": ~(mask | val),
                "validation": val,
                "test": mask,
            }.items()
        }
        tr = x[ids["train"]]
        z = (x - tr.mean((0, 1))) / tr.std((0, 1)).clamp_min(0.001)
        result = {
            "users": {k: np.unique(users[v.numpy()]).tolist() for k, v in ids.items()},
            "models": {},
        }
        for arch in ARCH:
            model, info = train(arch, z, y, ids)
            with torch.no_grad():
                scores = evaluate(
                    model(z[mask]).argmax(1).numpy(), y[mask].numpy(), users[mask]
                )
            result["models"][arch] = {
                "epoch": info["epoch"],
                "validation_loss": info["validation_loss"],
                **scores,
            }
        print(
            f,
            result["users"],
            [result["models"][a]["accuracy"] for a in ARCH],
            flush=True,
        )
        folds.append(result)
    save(out, dict(seed=SEED, code=sha(Path(__file__)), folds=folds))


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
