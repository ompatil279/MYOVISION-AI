"""Offline LiteRT bridge for the optional Flutter reference-image regression."""
import ast
import hashlib
import json
from pathlib import Path
import sys

import numpy as np


def frames(folder):
    from PIL import Image
    photo = (folder / "pose.jpg").read_bytes()
    if hashlib.sha256(photo).hexdigest() != "c8a830ed683c0276d713dd5aeda28f415f10cd6291972084a40d0d8b934ed62b":
        raise ValueError("Wrong reference photograph")
    # Read only the upstream test's numeric literal. Never import downloaded code.
    tree = ast.parse((folder / "pose_test.py").read_text())
    value = next(n.value for n in tree.body if isinstance(n, ast.Assign)
                 and getattr(n.targets[0], "id", None) == "EXPECTED_POSE_LANDMARKS")
    reference = np.array(ast.literal_eval(value.args[0]))
    assert reference.shape == (33, 2)
    rgb = np.array(Image.open(folder / "pose.jpg").convert("RGB"), dtype=float)
    for angle in range(0, 360, 90):
        image = np.rot90(rgb, angle // 90)
        r, g, b = image.transpose(2, 0, 1)
        bgra = np.stack([b, g, r, np.full_like(r, 255)], axis=2)
        bgra.astype("uint8").tofile(folder / f"{angle}.bgra")
        planes = [16 + .257*r + .504*g + .098*b,
                  128 - .148*r - .291*g + .439*b,
                  128 + .439*r - .368*g - .071*b]
        for i, values in enumerate(planes):
            stride = 1 if i == 0 else 2
            values[::stride, ::stride].round().clip(0, 255).astype("uint8").tofile(
                folder / f"{angle}.{i}")
    return reference.tolist()


def invoke(folder, model):
    from ai_edge_litert.interpreter import Interpreter
    engine = Interpreter(model_path=f"assets/{model}.tflite", num_threads=2)
    engine.allocate_tensors()
    spec = engine.get_input_details()[0]
    data = np.fromfile(folder / "input.bin", dtype=spec["dtype"])
    engine.set_tensor(spec["index"], data.reshape(spec["shape"]))
    engine.invoke()
    outputs = engine.get_output_details()
    return [engine.get_tensor(outputs[i]["index"]).flatten().tolist()
            for i in ([0] if model == "movenet" else [0, 4, 1])]


if __name__ == "__main__":
    root = Path(sys.argv[1])
    task = sys.argv[2]
    print(json.dumps(frames(root) if task == "frames" else invoke(root, task)))
