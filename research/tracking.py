"""Predict the next observed marker displacement from the previous three."""

import numpy as np


def tracking(rows):
    def partition(name):
        sequences = []
        for r in rows:
            if r["split"] != name or r["filled"]:
                continue
            # Avoid even indirect future access from interpolation at gaps.
            velocity = np.diff(r["points"], axis=0)
            sequences.append(
                np.lib.stride_tricks.sliding_window_view(velocity, 4, axis=0).reshape(
                    -1, 3, 4
                )
            )
        return np.concatenate(sequences)

    tr = partition("train").reshape(-1, 4)
    x, y = tr[:, :3], tr[:, 3]
    weights = np.linalg.solve(x.T @ x + np.eye(3), x.T @ y)
    result = {"weights": weights.tolist()}
    for name in ["validation", "test"]:
        pairs = partition(name)

        def error(delta):
            return float(np.linalg.norm(pairs[:, :, 3] - delta, axis=1).mean())

        result[name] = dict(
            samples=len(pairs),
            hold_mm=error(0),
            constant_velocity_mm=error(pairs[:, :, 2]),
            learned_mm=error(pairs[:, :, :3] @ weights),
        )
    return result
