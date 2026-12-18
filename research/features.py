"""Canonical order matches MYOVISION HeatFrame (each joint left then right)."""

import numpy as np
from scipy.signal import find_peaks

# Table 2 in Vakanski et al. (2018), zero-based. Wrist = marker midpoint.
MARKERS = [
    [9],
    [16],
    [11],
    [18],
    [13, 14],
    [20, 21],
    [23],
    [24],
    [28],
    [34],
    [30],
    [36],
]
TRIPLES = [(0, 2, 4), (6, 0, 2), (0, 6, 8), (6, 8, 10)]


def extract(path):
    pts = np.loadtxt(path, delimiter=",", ndmin=2)
    if pts.shape[1] != 117 or len(pts) < 8:
        raise ValueError(path)
    pts = pts.reshape(-1, 39, 3)
    missing = (pts == 0).all(2) | ~np.isfinite(pts).all(2)
    filled = 0
    for k in {i for group in MARKERS for i in group}:
        mask = missing[:, k]
        if not mask.any():
            continue
        t = np.flatnonzero(~mask)
        if len(t) < 2 or mask.mean() > 0.2:
            raise ValueError(f"Too few valid samples: {path} marker {k}")
        for d in range(3):
            pts[mask, k, d] = np.interp(np.flatnonzero(mask), t, pts[t, k, d])
        filled += int(mask.sum())
    valid = ~missing[:, [23, 24, 28, 34, 30, 36]].any(1)
    return np.stack([pts[:, g].mean(1) for g in MARKERS], 1), valid, filled


def angles(points):
    result = []
    for a, b, c in TRIPLES:
        for side in (0, 1):
            u = points[:, a + side] - points[:, b + side]
            v = points[:, c + side] - points[:, b + side]
            denom = np.linalg.norm(u, axis=1) * np.linalg.norm(v, axis=1)
            if (denom < 1e-8).any():
                raise ValueError("Coincident points")
            result.append(np.degrees(np.arccos(np.clip((u * v).sum(1) / denom, -1, 1))))
    return np.stack(result, axis=1)


def smooth(x, alpha):
    y = x.copy()
    for t in range(1, len(y)):
        y[t] = alpha * x[t] + (1 - alpha) * y[t - 1]
    return y


def features(points):
    if points.shape[1:] != (12, 3) or not np.isfinite(points).all():
        raise ValueError("Require complete [T,12,3] landmark sequence")
    a = angles(smooth(points, 0.45))
    # Distances and internal angles are independent of origin and axis conventions.
    hip = points[:, 6:8].mean(1)
    scale = np.median(np.linalg.norm(points[:, :2].mean(1) - hip, axis=1))
    if scale <= 0:
        raise ValueError("Empty torso")
    distances = np.stack(
        [
            np.linalg.norm(points[:, k] - points[:, k + 1], axis=1) / scale
            for k in (4, 8, 10)
        ],
        1,
    )
    raw = np.column_stack((a / 180, distances))
    t = np.linspace(0, len(raw) - 1, 48)
    seq = np.stack([np.interp(t, np.arange(len(raw)), v) for v in raw.T], 1)
    return np.column_stack((seq, np.diff(seq, axis=0, prepend=seq[:1]))).astype(
        "float32"
    )


def count(points, movement):
    # Known exercise. No fixed one-rep fallback or clipping to the reference count.
    a = angles(smooth(points, 0.3))
    signal = a[:, 2:4].max(1) if movement == 7 else 180 - a[:, 6:8].min(1)
    return len(find_peaks(signal, prominence=25, distance=25)[0])


def knee_projection(points, valid, alpha):
    # Orthographic side view in the original lab XZ plane. No camera noise added.
    projected = smooth(points[:, :, [0, 2]], alpha)
    angle = angles(projected)[:, 6:8]
    ref = angles(points)[:, 6:8]
    # Scale-free foreshortening cues available from the projected landmarks alone.
    torso = np.linalg.norm(projected[:, 0:2] - projected[:, 6:8], axis=2)
    cues = [
        np.linalg.norm(projected[:, j : j + 2] - projected[:, j + 2 : j + 4], axis=2)
        / np.maximum(torso, 1)
        for j in (6, 8)
    ]
    return np.stack([angle, angle**2 / 180, *cues], 2)[valid].reshape(-1, 4), ref[
        valid
    ].ravel()
