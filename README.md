# MYOVISION AI

A local-first Flutter workout journal with an optional Python summary service. The Android debug build targets Android 7.0 or later. The iOS project targets iOS 15 or later.

## Start

For Android testing, install MYOVISION-AI-debug.apk on a test device. The app runs without a Python server, account or API key.

For development, install Flutter 3.50.3 and check `flutter doctor`. Use JDK 21 and Android SDK 36 for Android. For iOS use macOS with Xcode, CocoaPods and a configured signing team for physical devices. Attach an authorized device or start an emulator. Double-click **START-MYOVISION.cmd** on Windows or run **./Start.command** on macOS. Both restore locked dependencies and launch Flutter. With multiple targets, select one or pass `-d DEVICE_ID`.

## First set

1. Select an exercise in Library. Drag the illustrated figure to see the highlighted muscle groups. Double-tap to reset the angle.
2. Tap Start workout, allow camera access and place the phone side-on with a clear view of one person. Choose the default lens under Settings or use the camera switch in the top bar. Switching pauses the set. The live overlay and light check start before counting. Mint indicates scores of at least 75%, amber 45–74%. Lower scores hide joints and adjoining lines. Scores are model estimates, not measured accuracy.
3. Tap Start. The counter looks for two consecutive frames at each phase of a straight, bent, straight cycle. Start at the extended position. Knee or elbow angle estimates disappear when confidence is low.
4. Pause or save the set. History shows the estimated reps in each circle and elapsed time on the right. Use Settings to clear all sets.

## Architecture

- lib/main.dart owns initialization, appearance and notification wiring.
- lib/ui contains the dashboard, navigation, search, history, profile, settings, live session and rotatable muscle guide. The guide projects schematic volumes in 3D. Highlights come from exercise metadata.
- lib/vision/pose.dart converts YUV420 or BGRA frames on a worker isolate. MoveNet locates the person at 192 × 192 on acquisition. The MediaPipe Lite landmark network processes a rotated 256 × 256 crop and supplies the next crop. Only one frame is in flight. Preview analysis is throttled, while counting targets up to 33 updates per second depending on hardware.
- lib/vision/tracking.dart decodes 33 landmarks and filters image and hip-relative world coordinates with a time- and speed-sensitive exponential filter. The overlay and rep angles use the projected positions. Depth is a monocular estimate, not calibrated distance. Exposure hints use sampled frame brightness and can be misleading in backlight. The app processes one person and keeps frames and landmarks in memory only.
- lib/vision/motion.dart contains six exercise definitions, joint-angle geometry, confidence filtering and the rep counter. A gap longer than 800 ms resets the motion phase.
- lib/data/journal.dart owns SQLite schema version 1. The local database holds a display name, settings and set summaries. No frames or audio are stored by the app. Storage uses OS protection without additional database encryption.
- service is a standalone, stateless FastAPI process. The mobile client does not send data to it.

MoveNet SinglePose Lightning int8 v4 is included unchanged under Apache 2.0. Model source [TensorFlow Hub](https://tfhub.dev/google/lite-model/movenet/singlepose/lightning/tflite/int8/4). SHA-256 is cd7cc22fa946e5d146a7b98d496853e1923e22828d3972d579973f27f91bb105. See assets/Apache-2.0.txt.

The second bundled asset is pose_landmarks_detector.tflite from the [MediaPipe Pose Landmarker Lite task](https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_lite/float16/1/pose_landmarker_lite.task). Its SHA-256 is ad6cfd3c903eb31a4ee788b809e45ecf9fa69923b69b9f3f2d9ae616ff433e58. This app uses a custom LiteRT pipeline with the landmark model, without the MediaPipe Tasks runtime.

## Verification

Run from the repository root. Linux tests need libsqlite3-dev. Use Python 3.12 for the optional API.

```sh
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub
flutter build apk --debug --no-pub
python -m pip install -r service/requirements.txt
python -m unittest service.test_api
python -m uvicorn service.main:app --host 127.0.0.1 --port 8000
```

The API exposes GET /health and POST /v1/summary. Open http://127.0.0.1:8000/docs to test. Keep it on localhost. It has no authentication.

On macOS run `flutter build ios --simulator --debug`. GitHub Actions defines Android, iOS simulator and API jobs. GitHub may bill private macOS runner usage beyond the account allowance. The Windows SETUP-GITHUB.cmd uses Git and GitHub CLI to create a private ompatil279/MYOVISION-AI repository from a fresh source archive. It checks the active login, stops if origin already exists and never force-pushes.

## Release checklist

The Android debug APK built and passed signature verification. Flutter analysis, twelve Flutter tests and three API tests passed. Tests use synthetic landmarks, pixel buffers, a camera-unavailable scenario and actual SQLite. The model was separately smoke-tested on synthetic inputs. No live hardware validation or iOS build was performed here.

Before distribution, test both lenses, permission denial and recovery, orientation, background interruption and saved history after a restart on Android and iOS. Compare counts with manually annotated sets for every exercise and validate latency and heat on target phones. The thresholds are provisional. Occlusions, perspective and tempo affect the estimates. This software cannot measure muscle tension, activation or injury risk. Replace template icons, finalize application identifiers and configure production signing before store submission.


### Camera validation

Automated tests cover mock camera denial and retry, orientation transforms, projection, visibility, lighting thresholds, smoothing, loss, and 3D coordinate decoding. A desktop LiteRT smoke check used the cropped runner screenshot from tflite_flutter 0.12.1, which already has annotation lines. The models detected a person at normal, 25% and 165% brightness and ±20 degrees of simulated roll. A black image was rejected. These checks do not measure joint accuracy or real camera viewpoints.

Device checks pending on both platforms. In airplane mode, deny permission, retry, enable permission in settings and reopen. Test both lenses in portrait and landscape. Raise one wrist to check mirror alignment. Repeat a ten-rep set from the side, front and 45 degrees under even light, dim light and glare. Compare against hand-labelled joint positions and counts. Record missed joints, false detections, tracking rate and sustained latency after ten minutes. Cover the lens, return to view, switch cameras and background the app. Confirm the skeleton clears and no extra rep is counted.
