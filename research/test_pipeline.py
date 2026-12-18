"""Tests use real records only. Run after fetch.py."""

from pathlib import Path
import os, json, unittest
import numpy as np
from inference import predictor, from_clip
from run import dataset, sha, SPLITS
from features import count, features
from fetch import MOVES


class ResearchTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.rows = dataset(Path(os.getenv("POSES", "data")))
        cls.bundle = Path("ui-prmd-v1")
        cls.report = json.loads((cls.bundle / "report.json").read_text())
        cls.testrows = [r for r in cls.rows if r["split"] == "test"]

    def test_integrity(self):
        for f, digest in self.report["code"].items():
            self.assertEqual(sha(Path(f)), digest)
        manifest = self.bundle / "manifest.json"
        self.assertEqual(sha(manifest), self.report["manifest"])
        for r, m in zip(self.rows, json.loads(manifest.read_text()), strict=True):
            self.assertEqual({k: r[k] for k in m}, m)

    def test_partition(self):
        self.assertEqual(len(self.rows), 200)
        self.assertEqual(len({r["sha256"] for r in self.rows}), 200)
        self.assertEqual(sorted(sum(SPLITS.values(), [])), list(range(1, 11)))
        for s in range(1, 11):
            own = [r for r in self.rows if r["subject"] == s]
            self.assertEqual(len({r["split"] for r in own}), 1)
            for label in MOVES:
                self.assertEqual(sum(r["movement"] == label for r in own), 5)

    def test_preprocessing(self):
        train = [features(r["points"]) for r in self.rows if r["split"] == "train"]
        config = json.loads((self.bundle / "input.json").read_text())
        self.assertEqual(np.shape(train), (120, 48, 22))
        np.testing.assert_allclose(
            np.mean(train, axis=(0, 1), dtype=float), config["mean"], atol=1e-5
        )
        with self.assertRaises(ValueError):
            from_clip([])

    def test_export(self):
        infer = predictor(self.bundle)
        y = [list(MOVES.values()).index(infer(r["points"])) for r in self.testrows]
        self.assertEqual(
            y, self.report["exports"]["quantized.onnx"]["test"]["predictions"]
        )
        correct = sum(list(MOVES)[p] == r["movement"] for p, r in zip(y, self.testrows))
        self.assertEqual(
            correct / len(y),
            self.report["exports"]["quantized.onnx"]["test"]["accuracy"],
        )

    def test_count(self):
        counts = [count(r["points"], r["movement"]) for r in self.testrows]
        self.assertEqual(counts, self.report["segmented_reps"]["counts"])
        self.assertEqual(
            float(np.mean(abs(np.array(counts) - 1))),
            self.report["segmented_reps"]["mae"],
        )

    def test_rotations(self):
        cv = json.loads((self.bundle / "cv.json").read_text())
        self.assertEqual(cv["code"], sha(Path("cross_validate.py")))
        held = []
        for fold in cv["folds"]:
            users = fold["users"]
            self.assertEqual(sorted(sum(users.values(), [])), list(range(1, 11)))
            held += users["test"]
            actual = [
                list(MOVES).index(r["movement"])
                for r in self.rows
                if r["subject"] in users["test"]
            ]
            for result in fold["models"].values():
                matches = [
                    a == b for a, b in zip(actual, result["predictions"], strict=True)
                ]
                self.assertEqual(sum(matches) / len(matches), result["accuracy"])
        self.assertEqual(sorted(held), list(range(1, 11)))

    def test_tracking_and_projection(self):
        from tracking import tracking
        from run import biomechanics

        for key, fn in [("tracking", tracking), ("knee", biomechanics)]:
            measured = fn(self.rows)["test"]
            for metric, value in measured.items():
                self.assertAlmostEqual(
                    value, self.report[key]["test"][metric], places=6
                )
