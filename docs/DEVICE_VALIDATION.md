# Device validation · 30 December 2026

## What has been run

- Flutter on Linux passed 164 tests. Static analysis of lib and test passed. These include mock channel cases for invalid battery samples, quiet periods, missing platform implementations and charging, plus observer count comparisons. They do not measure physical hardware.
- The optional reference test passed on one 1000 × 667 MediaPipe photograph. It ran both bundled model files on CPU using ai-edge-litert 2.5.0. The app's Dart functions performed input conversion, rotation, detection crop, decoding, masking and preview projection. A Python adapter invoked the models. Pillow 13.0.0 and NumPy 2.3.5 generated the camera buffers. The YUV planes are synthesized from the photograph. There was no mobile camera or live camera plugin in this test.
- An all-black BGRA frame after a visible pose cleared the tracked crop. A subsequent real image recovered the pose. Mirroring was checked mathematically, without testing a physical preview.
- The iOS simulator selection test passed. The workflow now calls scripts/ios_smoke.py after a successful simulator compilation. It installs the app, launches it and checks the original process after ten seconds. This cannot establish camera behavior or signed installation on iPhone. Check the specific GitHub Actions run before claiming a native pass.

## Reference-image result

Mean / maximum Euclidean displacement from upstream reference landmarks, in original image pixels. Twelve bilateral points (shoulders, elbows, wrists, hips, knees and ankles) exceeded the 0.45 confidence inclusion threshold in every case. The upstream reference is a software regression fixture, not independent motion capture. Multiple rotations do not increase the number of people tested.

| Input rotation | BGRA mean / max | YUV420 mean / max |
| --- | --- | --- |
| 0° | 7.64 / 17.10 | 6.38 / 14.38 |
| 90° | 7.64 / 17.10 | 5.97 / 11.47 |
| 180° | 7.64 / 17.10 | 7.13 / 12.92 |
| 270° | 7.64 / 17.10 | 7.97 / 17.92 |

Regression limits chosen for this fixture after the first run are 12 usable points, mean under 10 px and maximum under 25 px. These limits are not a validated tolerance for form coaching. No live accuracy percentage or phone inference latency follows from this test.

### Reproduce the optional check

Run from the project root with Flutter dependencies restored and a Python 3.12 virtual environment active. The test reads the numeric reference with Python AST and never imports the downloaded script. Fixture files stay outside the app. The image digest is checked. The reference source SHA-256 used here was 5d498231420942dd5b7b252cd8876b8ed002146052e8324c47388336773d8a32.

```sh
python -m pip install ai-edge-litert==2.5.0 Pillow==13.0.0 numpy==2.3.5
export POSE_FIXTURE="$(mktemp -d)"
curl -fsSL https://storage.googleapis.com/mediapipe-assets/pose.jpg -o "$POSE_FIXTURE/pose.jpg"
curl -fsSL https://raw.githubusercontent.com/google-ai-edge/mediapipe/master/mediapipe/python/solutions/pose_test.py -o "$POSE_FIXTURE/pose_test.py"
flutter test --no-pub -r expanded test/reference_pose.dart
python -m unittest scripts.test_ios_smoke
```

## Physical protocol · outstanding

1. Use a build with the new native adapters, starting at c6ea780. The earlier Phase III APK lacks the channels. On iOS configure an Apple signing team in Runner and launch on a trusted iPhone from Xcode. Use an actual Android device or iPhone for measurements. Record the commit, device, OS and build type. Profile or release mode is preferable for performance.
2. Open Movement Lab, select an exercise and choose Phone test. Use one camera and a fixed view. Start and wait for the clear-view countdown. An observer should mark full attempts, partial attempts or elapsed hold seconds independently before checking the app. End with Review. No automatic rep target or journal write is used. Results disappear after leaving review.
3. Compare counts separately. Count differences alone cannot reveal all missed or extra attempts. Use the movement timeline alongside independent observations. Repeat trials across exercises, viewpoints, lighting, occlusion and different people. Test a no-rep control. Never intentionally perform unsafe movements. Record failures as well as successful trials. This manually selected exercise trial does not evaluate automatic exercise recognition.
4. Coverage is the number of active processed results within 300 ms with at least one shoulder and one hip visible, divided by all returned active results. Frames skipped before inference are outside that denominator. The timing card uses the last 120 results after eight samples. The interval excludes display and speech latency.
5. For whole-device battery comparisons keep brightness, ambient conditions, network mode, lens, screen activity and starting thermal state similar. Use equal-duration unplugged runs with a screen-on idle control and camera test. Repeat on a cool device. A stationary subject can remain in view without performing sustained exercise. Stop on a device heat warning. Do not infer app-only energy or extrapolate a short trial to hourly consumption.
6. Samples are requested at start, roughly every 15 seconds of foreground measurement and at Review. Battery change needs at least 60 seconds and is suppressed for missing or increasing charge, power connection or gaps over 20 seconds. A short gap or charge between samples may go unnoticed. Peak refers to the highest OS thermal category sampled, never a temperature. Android thermal reporting needs API 29 or later. iOS simulator readings are omitted. Missing readings are unavailable. No identifiers, photos or test results are uploaded.

| Trial | Device / build | Exercise and lens | Observer full / partial | App full / partial | Coverage | p50 / p95 ms | Duration | Battery start / end | Peak OS state |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| No physical trials yet | — | — | — | — | — | — | — | — | — |
