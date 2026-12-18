"""Desktop first-frame smoke check. Run from project root on Linux."""
from pathlib import Path
import math
import resource
import time

from ai_edge_litert.interpreter import Interpreter
import numpy as np
from PIL import Image, ImageEnhance


def load(name):
    model = Interpreter(model_path=f'assets/{name}.tflite', num_threads=2)
    model.allocate_tensors()
    return model


def run(model, pixels):
    model.set_tensor(model.get_input_details()[0]['index'], pixels[None])
    model.invoke()
    return [model.get_tensor(item['index']).flatten()
            for item in model.get_output_details()]


def sample(image, n, x=.5, y=.5, size=1., tilt=0.):
    a = ((np.arange(n)+.5)/n-.5)*size
    u, v = np.meshgrid(a, a)
    c, s = math.cos(tilt), math.sin(tilt)
    h, w = image.shape[:2]
    scale = max(h, w)
    i = np.floor((x+c*u-s*v-.5)*scale+w/2).astype(int)
    j = np.floor((y+s*u+c*v-.5)*scale+h/2).astype(int)
    good = (i >= 0) & (i < w) & (j >= 0) & (j < h)
    out = np.zeros((n, n, 3), dtype=np.uint8)
    out[good] = image[j[good], i[good]]
    return out


def locate(points):
    if min(points[[5, 6, 11, 12], 2]) < .22:
        return ()
    hip = points[11:13, :2].mean(axis=0)
    dy, dx = points[5:7, :2].mean(axis=0)-hip
    radius = math.hypot(dx, dy)*1.75
    if radius < .09:
        return ()
    for y, x, score in points:
        if score >= .3:
            radius = max(radius, math.hypot(y-hip[0], x-hip[1]))
    return hip[1], hip[0], np.clip(2.45*radius, .32, 1.65), math.atan2(dx, -dy)


def infer(image):
    points = run(detector, sample(image, 192))[0].reshape(17, 3)
    crop = sample(image, 256, *locate(points)).astype('float32')/255
    raw, presence, _, _, world = run(landmarks, crop)
    assert raw.size == 195 and world.size == 117
    assert np.isfinite(raw[:165]).all() and np.isfinite(world[:99]).all()
    return float(presence[0])


if __name__ == '__main__':
    source = Path.home()/'.pub-cache/hosted/pub.dev/tflite_flutter-0.12.1/example/pose_estimation/screenshots/android_screenshot.jpg'
    img = Image.open(source).convert('RGB').crop((0, 68, 300, 445))
    detector, landmarks = load('movenet'), load('pose_landmarks_detector')
    for brightness, angle in [(1, 0), (.25, 0), (1.65, 0), (1, -20), (1, 20), (0, 0)]:
        frame = ImageEnhance.Brightness(img).enhance(brightness).rotate(angle, expand=True)
        prob = infer(np.asarray(frame))
        print(brightness, angle, round(prob, 5), prob >= .55)
        assert (prob >= .55) == (brightness > 0)
    frame = np.asarray(img)
    for _ in range(10):
        infer(frame)
    elapsed = []
    for _ in range(100):
        start = time.perf_counter()
        infer(frame)
        elapsed.append((time.perf_counter()-start)*1000)
    print('first-frame p50/p95 ms', np.percentile(elapsed, [50, 95]))
    print('Python process peak RSS KiB', resource.getrusage(resource.RUSAGE_SELF).ru_maxrss)
