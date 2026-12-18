"""Render a results card from actual experiment logs."""

import json
from pathlib import Path
import sys
import numpy as np
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch

root = Path(sys.argv[1])
r = json.loads((root / "report.json").read_text())
folds = json.loads((root / "cv.json").read_text())["folds"]
ink = "#f2f7ff"
teal = "#60f0c1"
lav = "#bbafff"
dim = "#b1c7d8"
bg = "#08141e"
panel = "#122736"
fig = plt.figure(figsize=(12, 8.3), dpi=120, facecolor=bg)


def label(x, y, text, size=12, color=ink, bold=False, align="left"):
    fig.text(
        x,
        y,
        text,
        color=color,
        fontsize=size,
        fontweight="bold" if bold else "normal",
        ha=align,
        va="center",
    )


def card(x, y, w, h):
    fig.add_artist(
        FancyBboxPatch(
            (x, y),
            w,
            h,
            boxstyle="round,pad=0.008,rounding_size=.018",
            fc=panel,
            ec="none",
            zorder=-2,
        )
    )


label(
    0.042,
    0.952,
    "MYOVISION    /    PHASE 12                                   RESEARCH",
    12,
    teal,
    True,
)
label(0.957, 0.952, "UI-PRMD    /    VICON    /    v1", 11, dim, True, "right")
label(0.04, 0.881, "How well did the models recognise movement?", 23, ink, True)
label(
    0.042,
    0.825,
    "200 segmented clips   •   10 participants   •   Deep squat, side lunge, sit to stand and shoulder abduction",
    12,
    dim,
)
card(0.044, 0.434, 0.528, 0.332)
label(0.062, 0.73, "Recognition across five participant splits", 15, ink, True)
label(
    0.062,
    0.682,
    "Each participant appears in one test fold. Each fold has 40 clips.",
    10.5,
    dim,
)
for i, f in enumerate(folds):
    label(
        0.238 + 0.061 * i,
        0.628,
        " + ".join(map(str, f["users"]["test"])),
        10,
        dim,
        False,
        "center",
    )
label(0.539, 0.628, "Overall", 10, dim, True, "center")
for i, a in enumerate(r["models"]):
    y = 0.581 - 0.052 * i
    label(0.062, y, a, 11, ink, True)
    values = [f["models"][a]["accuracy"] for f in folds]
    for k, v in enumerate(values):
        label(
            0.238 + 0.061 * k,
            y,
            f"{round(v * 40)}/40",
            10.5,
            teal if v == 1 else "#ffc77e",
            True,
            "center",
        )
    label(0.539, y, f"{np.mean(values):.1%}", 11, ink, True, "center")
card(0.609, 0.434, 0.347, 0.332)
label(0.628, 0.73, "Knee-angle error", 15, ink, True)
label(0.628, 0.683, "Mean absolute difference from 3D geometry", 10.5, dim)
for i, (name, key) in enumerate(
    [
        ("Side projection", "projection_mae_deg"),
        ("Ridge correction", "regression_mae_deg"),
    ]
):
    v = r["knee"]["test"][key]
    y = 0.626 - i * 0.092
    label(0.628, y, name, 11)
    label(0.936, y, f"{v:.2f}°", 12, [lav, teal][i], True, "right")
    fig.add_artist(
        plt.Rectangle((0.628, y - 0.037), 0.306 * v / 4, 0.014, color=[lav, teal][i])
    )
label(0.628, 0.463, "Same markers in 2D and 3D • Pilot test only", 10, dim)
label(0.042, 0.38, "Fixed pilot    /    Participants 9 and 10 held out", 14, ink, True)
q = r["exports"]["quantized.onnx"]
rep = r["segmented_reps"]
size = 1 - q["bytes"] / r["exports"]["model.onnx"]["bytes"]
for i, (name, value, desc) in enumerate(
    [
        ("Rep counting", f"{rep['mae']:.2f}", "Mean absolute error per clip"),
        (
            "Quantized TCN",
            f"{q['bytes'] / 1024:.0f} KiB",
            f"{size:.1%} smaller than FP32",
        ),
        (
            "CPU inference",
            f"{q['p50_ms'] * 1000:.1f} µs",
            "Median per clip • Model only",
        ),
    ]
):
    x = 0.044 + i * 0.317
    card(x, 0.158, 0.281, 0.166)
    label(x + 0.015, 0.293, name, 12, dim, True)
    label(x + 0.015, 0.247, value, 21, teal, True)
    label(x + 0.015, 0.193, desc, 10.5, ink)
label(
    0.042,
    0.103,
    "Scope    /    Motion-capture pilot on an x86 CPU. Phone camera accuracy and device latency remain untested.",
    11,
    dim,
)
label(
    0.042,
    0.057,
    "Source    /    Vakanski et al. (2018), UI-PRMD     •     PDDL 1.0     •     Counts use known exercises and single-rep clips.",
    10,
    dim,
)
fig.savefig(sys.argv[2])
