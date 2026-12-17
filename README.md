# MYOVISION AI

A local-first Flutter workout journal with an optional Python summary service. The Android debug build targets Android 7.0 or later. The iOS project targets iOS 15 or later.

## Start

For Android testing, install MYOVISION-AI-debug.apk on a test device. The app runs without a Python server, account or API key.

For development, install Flutter 3.50.3 and check `flutter doctor`. Use JDK 21 and Android SDK 36 for Android. For iOS use macOS with Xcode, CocoaPods and a configured signing team for physical devices. Attach an authorized device or start an emulator. Double-click **START-MYOVISION.cmd** on Windows or run **./Start.command** on macOS. Both restore locked dependencies and launch Flutter. With multiple targets, select one or pass `-d DEVICE_ID`.

## First set

1. Select an exercise in Library. Drag the illustrated figure to see the highlighted muscle groups. Double-tap to reset the angle.
2. Tap Start workout, allow camera access and place the phone side-on with a clear view of one person. Set the preferred camera under Settings.
3. Tap Start. The counter looks for two consecutive frames at each phase of a straight, bent, straight cycle. Start at the extended position. Knee or elbow angle estimates disappear when confidence is low.
4. Pause or save the set. History shows the estimated reps in each circle and elapsed time on the right. Use Settings to clear all sets.

## Architecture

- lib/main.dart owns initialization, appearance and notification wiring.
- lib/ui contains the dashboard, navigation, search, history, profile, settings, live session and rotatable muscle guide. The guide projects schematic volumes in 3D. Highlights come from exercise metadata.
- lib/vision/pose.dart converts YUV420 or BGRA frames into padded 192 × 192 RGB input. A worker isolate owns the interpreter. Only one frame is in flight at a time.
- lib/vision/motion.dart contains six exercise definitions, joint-angle geometry, confidence filtering and the rep counter. A gap longer than 800 ms resets the motion phase.
- lib/data/journal.dart owns SQLite schema version 1. The local database holds a display name, settings and set summaries. No frames or audio are stored by the app. Storage uses OS protection without additional database encryption.
- service is a standalone, stateless FastAPI process. The mobile client does not send data to it.

MoveNet SinglePose Lightning int8 v4 is included unchanged under Apache 2.0. Model source [TensorFlow Hub](https://tfhub.dev/google/lite-model/movenet/singlepose/lightning/tflite/int8/4). SHA-256 is cd7cc22fa946e5d146a7b98d496853e1923e22828d3972d579973f27f91bb105. See assets/Apache-2.0.txt.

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

The Android debug APK built and passed signature verification. Flutter analysis, six Flutter tests and three API tests passed. Tests use synthetic landmarks, pixel buffers, a camera-unavailable scenario and actual SQLite. The model was separately smoke-tested on synthetic inputs. No live hardware validation or iOS build was performed here.

Before distribution, test both lenses, permission denial and recovery, orientation, background interruption and saved history after a restart on Android and iOS. Compare counts with manually annotated sets for every exercise and validate latency and heat on target phones. The thresholds are provisional. Occlusions, perspective and tempo affect the estimates. This software cannot measure muscle tension, activation or injury risk. Replace template icons, finalize application identifiers and configure production signing before store submission.
