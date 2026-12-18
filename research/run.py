"""Run from research/ with Python 3.12. See README for the fixed protocol."""

import argparse
import copy
import hashlib
import json
import platform
import time
from pathlib import Path

import numpy as np
import onnxruntime as ort
import torch
from onnxruntime.quantization import QuantType, quantize_dynamic
from torch import nn

from features import count, extract, features, knee_projection
from fetch import MOVES, REV, paths, verify
from tracking import tracking

SEED = 1201
SPLITS = {"train": [1, 2, 3, 4, 5, 6], "validation": [7, 8], "test": [9, 10]}
ARCH = ["TCN", "LSTM", "Transformer"]
VERSION = "ui-prmd-v1"


def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def split(s):
    return next(k for k, v in SPLITS.items() if s in v)


def dataset(root):
    tree = json.loads((root / "tree.json").read_bytes())
    if tree["sha"] != REV:
        raise ValueError("Wrong revision")
    expected = {e["path"]: e["sha"] for e in tree["tree"]}
    rows = []
    seen = set()
    for path in paths():
        f = root / Path(path).name
        verify(f.read_bytes(), expected[path])
        h = sha(f)
        if h in seen:
            raise ValueError("Duplicate recording")
        seen.add(h)
        m, s, e = [int(x[1:]) for x in f.stem.split("_")[:3]]
        p, v, n = extract(f)
        rows.append(
            dict(
                file=f.name,
                sha256=h,
                movement=m,
                subject=s,
                episode=e,
                split=split(s),
                frames=len(p),
                filled=n,
                points=p,
                valid=v,
            )
        )
    return rows


class Model(nn.Module):
    def __init__(self, arch):
        super().__init__()
        self.arch = arch
        if arch == "TCN":
            self.core = nn.Sequential(
                nn.Conv1d(22, 32, 5, padding=2),
                nn.ReLU(),
                nn.Conv1d(32, 32, 5, dilation=2, padding=4),
                nn.ReLU(),
                nn.Conv1d(32, 32, 5, dilation=4, padding=8),
                nn.ReLU(),
            )
        elif arch == "LSTM":
            self.core = nn.LSTM(22, 32, batch_first=True)
        else:
            self.embed = nn.Linear(22, 32)
            self.pos = nn.Parameter(torch.randn(1, 48, 32) * 0.02)
            self.core = nn.TransformerEncoderLayer(
                32, 4, 64, dropout=0.1, batch_first=True
            )
        self.output = nn.Linear(32, 4)

    def forward(self, x):
        if self.arch == "TCN":
            x = self.core(x.transpose(1, 2)).transpose(1, 2)
        elif self.arch == "LSTM":
            x = self.core(x)[0]
        else:
            x = self.core(self.embed(x) + self.pos)
        return self.output(x.mean(1))


def train(arch, x, y, ids):
    torch.manual_seed(SEED)
    model = Model(arch)
    optimizer = torch.optim.AdamW(model.parameters(), lr=0.003)
    best = float("inf")
    history = []
    for epoch in range(1, 26):
        model.train()
        for batch in ids["train"][torch.randperm(len(ids["train"]))].split(24):
            optimizer.zero_grad()
            loss = nn.functional.cross_entropy(model(x[batch]), y[batch])
            loss.backward()
            optimizer.step()
        model.eval()
        with torch.no_grad():
            i = ids["validation"]
            loss = nn.functional.cross_entropy(model(x[i]), y[i]).item()
            history.append(loss)
            if loss < best:
                best = loss
                saved = copy.deepcopy(model)
                selected = epoch
    return saved, dict(epoch=selected, validation_loss=best, curve=history)


def latency(fn):
    for _ in range(20):
        fn()
    ts = []
    for _ in range(300):
        t = time.perf_counter_ns()
        fn()
        ts.append((time.perf_counter_ns() - t) / 1e6)
    return dict(zip(["p50_ms", "p95_ms"], np.percentile(ts, [50, 95]).tolist()))


def evaluate(pred, true, users):
    cm = np.zeros((4, 4), dtype=int)
    np.add.at(cm, (true, pred), 1)
    return dict(
        accuracy=float((pred == true).mean()),
        macro_f1=float((2 * cm.diagonal() / (cm.sum(0) + cm.sum(1))).mean()),
        per_subject={
            str(s): float((pred[users == s] == true[users == s]).mean())
            for s in np.unique(users)
        },
        confusion=cm.tolist(),
        predictions=pred.tolist(),
    )


def biomechanics(rows):
    def matrices(part, alpha):
        pairs = [
            knee_projection(r["points"], r["valid"], alpha)
            for r in rows
            if r["split"] == part
        ]
        return [np.concatenate(group) for group in zip(*pairs)]

    def fit(alpha):
        x, y = matrices("train", alpha)
        design = np.column_stack([np.ones(len(x)), x])
        return np.linalg.solve(
            design.T @ design + np.diag([0, 0.1, 0.1, 0.1, 0.1]), design.T @ y
        )

    def score(part, alpha, beta):
        x, y = matrices(part, alpha)
        est = (beta[0] + x @ beta[1:]).clip(0, 180)
        return dict(
            samples=len(y),
            projection_mae_deg=float(abs(x[:, 0] - y).mean()),
            regression_mae_deg=float(abs(est - y).mean()),
        )

    candidates = []
    for alpha in [1.0, 0.65, 0.35]:
        beta = fit(alpha)
        candidates.append(
            dict(alpha=alpha, beta=beta.tolist(), **score("validation", alpha, beta))
        )
    chosen = min(candidates, key=lambda c: c["regression_mae_deg"])
    return dict(
        validation=candidates,
        selected_alpha=chosen["alpha"],
        raw_test=score("test", 1.0, candidates[0]["beta"]),
        test=score("test", chosen["alpha"], chosen["beta"]),
    )


def export(model, x, ids, out, y, users):
    # Dynamic quantization for LSTM / linear. For TCN use static calibration on train only.
    from onnxruntime.quantization import (
        CalibrationDataReader,
        QuantFormat,
        quantize_static,
    )

    class Calibration(CalibrationDataReader):
        def __init__(self):
            self.it = iter(ids["train"].tolist())

        def get_next(self):
            i = next(self.it, None)
            return None if i is None else {"sequence": x[i : i + 1].numpy()}

    full = out / "model.onnx"
    small = out / "quantized.onnx"
    torch.onnx.export(
        model,
        x[:1],
        full,
        opset_version=17,
        dynamo=False,
        input_names=["sequence"],
        output_names=["logits"],
    )
    if model.arch == "TCN":
        quantize_static(
            str(full),
            str(small),
            Calibration(),
            quant_format=QuantFormat.QDQ,
            activation_type=QuantType.QUInt8,
            weight_type=QuantType.QInt8,
        )
    else:
        quantize_dynamic(
            str(full),
            str(small),
            weight_type=QuantType.QInt8,
            op_types_to_quantize=["LSTM", "MatMul", "Gemm"],
        )
    results = {}
    opts = ort.SessionOptions()
    opts.intra_op_num_threads = opts.inter_op_num_threads = 1
    for f in [full, small]:
        sess = ort.InferenceSession(str(f), opts, providers=["CPUExecutionProvider"])

        def infer(i):
            return sess.run(None, {"sequence": x[i : i + 1].numpy()})[0][0]

        metrics = dict(bytes=f.stat().st_size, sha256=sha(f))
        for part in ("validation", "test"):
            ix = ids[part].numpy()
            logits = np.stack([infer(int(i)) for i in ix])
            if f == full:
                np.testing.assert_allclose(
                    logits, model(x[ix]).detach().numpy(), atol=1e-4, rtol=1e-4
                )
            metrics[part] = evaluate(logits.argmax(1), y[ix].numpy(), users[ix])
        metrics.update(latency(lambda: infer(int(ix[0]))))
        results[f.name] = metrics
    return results


def save(path, obj):
    path.write_text(json.dumps(obj, indent=2, allow_nan=False) + "\n")


def main(root, out):
    torch.set_num_threads(1)
    torch.set_num_interop_threads(1)
    torch.use_deterministic_algorithms(True)
    torch.backends.mha.set_fastpath_enabled(False)
    rows = dataset(root)
    out.mkdir(parents=True, exist_ok=False)
    save(
        out / "manifest.json",
        [{k: v for k, v in r.items() if k not in ("points", "valid")} for r in rows],
    )
    ids = {
        k: torch.tensor([i for i, r in enumerate(rows) if r["split"] == k])
        for k in SPLITS
    }
    users = np.array([r["subject"] for r in rows])
    x = torch.from_numpy(np.stack([features(r["points"]) for r in rows]))
    y = torch.tensor([list(MOVES).index(r["movement"]) for r in rows])
    train_x = x[ids["train"]]
    mean = train_x.mean((0, 1))
    std = train_x.std((0, 1)).clamp_min(0.001)
    x = (x - mean) / std
    save(
        out / "input.json",
        dict(mean=mean.tolist(), std=std.tolist(), labels=list(MOVES.values())),
    )
    report = dict(
        version=VERSION,
        source=REV,
        seed=SEED,
        subjects=SPLITS,
        classes=MOVES,
        environment=[
            platform.platform(),
            platform.machine(),
            platform.python_version(),
            torch.__version__,
            np.__version__,
            ort.__version__,
        ],
        counts={k: len(v) for k, v in ids.items()},
        models={},
        manifest=sha(out / "manifest.json"),
        code={
            f.name: sha(f)
            for f in map(Path, ["run.py", "features.py", "fetch.py", "tracking.py"])
        },
    )
    models = {}
    for arch in ARCH:
        model, stats = train(arch, x, y, ids)
        models[arch] = model
        file = out / (arch + ".pt")
        torch.save(model.state_dict(), file)
        stats.update(
            checkpoint_sha256=sha(file),
            parameters=sum(p.numel() for p in model.parameters()),
        )
        report["models"][arch] = stats
    winner = min(ARCH, key=lambda a: report["models"][a]["validation_loss"])
    report["selected"] = winner
    with torch.no_grad():
        for arch, model in models.items():
            stats = report["models"][arch]
            for part in ("validation", "test"):
                ix = ids[part]
                stats[part] = evaluate(
                    model(x[ix]).argmax(1).numpy(), y[ix].numpy(), users[ix.numpy()]
                )
            stats.update(latency(lambda: model(x[:1])))
        report["exports"] = export(models[winner], x, ids, out, y, users)
    test = [rows[i] for i in ids["test"].tolist()]
    counts = [count(r["points"], r["movement"]) for r in test]
    report["segmented_reps"] = dict(
        counts=counts, mae=float(np.mean(abs(np.array(counts) - 1)))
    )
    report["knee"] = biomechanics(rows)
    report["tracking"] = tracking(rows)
    report["normalization_sha256"] = sha(out / "input.json")
    report["feature_latency"] = latency(lambda: features(test[0]["points"]))
    save(out / "report.json", report)
    print(winner, {a: report["models"][a]["test"]["accuracy"] for a in ARCH})


if __name__ == "__main__":
    cli = argparse.ArgumentParser()
    cli.add_argument("root", type=Path)
    cli.add_argument("out", type=Path)
    args = cli.parse_args()
    main(args.root, args.out)
