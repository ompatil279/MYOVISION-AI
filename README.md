# MYOVISION AI

A local-first Flutter workout journal with optional, manual sync of encrypted totals. The Android debug build targets Android 7.0 or later. The iOS project targets iOS 15 or later.

## Camera coaching • December 2026

[Setup, camera controls and biomechanics](docs/CAMERA_COACH.md) · [Test evidence and Android artifact](docs/CAMERA_TESTS.md)

The camera now supports 15 exercise families plus a separate hammer curl variation. Open Layers for the optional goal, muscle estimates and independent overlays. The following phase notes preserve the development history. The camera guide supersedes older colour bands and recognition limits.

## Phase 14 of 14 · Engineering audit

[User guide](docs/USER.md) · [Build and privacy design](docs/TECHNICAL.md) · [Audit and release gates](docs/AUDIT.md) · [Model validation](docs/VALIDATION.md)

This is a test build. Workouts run locally. In Settings, Private cloud copy can send encrypted lifetime totals to your own HTTPS origin with one-time consent. This feature does not recover a lost journal. CSV exports are readable files. Retain the original installation until you have exported anything you need.

## Start

For Android testing, install the debug APK built from the current branch on a test device. The app runs without a Python server, account or API key.

For development, install Flutter 3.50.3 and check `flutter doctor`. Use JDK 21 and Android SDK 36 for Android. For iOS use macOS with Xcode, CocoaPods and a configured signing team for physical devices. Attach an authorized device or start an emulator. Double-click **START-MYOVISION.cmd** on Windows or run **./Start.command** on macOS. Both restore locked dependencies and launch Flutter. With multiple targets, select one or pass `-d DEVICE_ID`.

## First set

1. Start workout from Home for automatic recognition. For manual tracking, tap the play icon in Library. Tap the exercise name for the interactive guide. The live title menu also switches modes.
2. Allow camera access and frame one person. Use a side or diagonal view for lower-body and floor movements. Face the camera for lateral raises and overhead movements. Keep hands and feet visible. Mint dots indicate landmark scores of at least 75%, amber 45–74%.
3. Tap Start. Perform one complete cycle. For shoulder presses begin with elbows bent. For lateral raises begin with arms down. For deadlifts begin standing. For planks hold for at least 2.5 seconds. The match percentage is a heuristic based on pose quality and movement checks. It is uncalibrated. Choosing a grip manually can recover the first ambiguous curl count.
4. Use one exercise per set. The selected exercise stays locked until you save or change selection. A sustained high plank may resolve to a push-up on completion of the first rep. Pause and lens switching cancel partial reps. Planks record tracked hold time. Other sets record active duration and estimated reps.
5. Save set writes to local history, releases the camera and starts a 60-second rest. Choose 30, 60, 90 or 120 seconds to restart the countdown. Skip rest or start the next set when ready. Finish workout opens History.

## Phase 13 of 14 · Workout interface

Home shows first-set instructions until a set has been saved. No sign-up, measurements or equipment configuration is required for basic camera analysis. Optional resistance details unlock supported loading estimates. After a set, Home shows active time for each of the last seven local days with accessible date and duration labels.

The camera and muscle viewer use high-contrast surfaces in either theme. Pause and Save set stay outside the scrolling readings. Tap the status card for a snapshot of landmark visibility, confidence, lighting, calibration and estimates. The snapshot does not pause recording. Use the report icon to pause and inspect the current set. The rest screen shows a countdown ring and shortcuts for another set or the report.

Choose system, light or dark appearance in Settings. Navigation, workout actions and counted repetitions request platform haptics. Reduced motion disables custom transitions and haptic requests. The exercise library and Home cards reflow with space and text size.

Widget tests cover both themes at 320×568, 390×844, 844×390, 1024×768 and 360×740, including 1.4× and 2× text at selected sizes. They use a placeholder lens surface for layout and camera mocks for permission failures. Check camera framing, haptics, screen readers and frame pacing separately on physical phones.

## Phase 12 of 14 · Machine learning research

See the [reproducible experiments](research/README.md) for landmark preparation, participant splits, training, tracking and joint-angle evaluation, and the quantized ONNX research model. The four-class motion-capture pilot is separate from the live phone recognizer.

## Phase 11 of 14 · Personal digital twin

Open **Home → Digital twin**. In **Body**, enter measurements, then set upper arm, forearm, thigh and shin lengths between 85% and 115% of the atlas proportions. Both sides share the same settings. Save proportions and range edits with **Save**. The measurements sheet has its own save button. Settings persist in local SQLite independently of set deletion. Reset proportions, disable custom ranges per exercise and clear measurements separately to return to defaults.

**Model** previews a retained pose and replays sampled reps or holds using current proportions. The history report uses the saved proportions for new sets and default proportions for older sets. Both retain the original estimated loading colours. Missing coordinates can leave a limb in its rest orientation. Gaps are shortened and a record without a pose clip has no replay. The same segment adjustments apply to the live 3D view.

**Patterns** compares each metric with the median of at least three usable measurements among up to 12 earlier sets of the same exercise. An optional comfortable range overrides the comparison reference for that exercise. This has no effect on counting or technique thresholds. Changes in equipment, resistance, camera angle or exercise variation can affect comparisons.

Height scales approximate segment lengths against a nominal 175 cm atlas with adjustments for edited leg lengths. The viewer fits the model to the available space. Body weight informs supported body-weight loading estimates. For dumbbells, the existing relative demand calculation uses a forearm or full-arm reach multiplier capped at 0.70–1.30. This experimental adjustment leaves grip demand and the separately calibrated projected external moment unchanged. Missing resistance remains unavailable. The twin is a simplified movement visualisation with no clinical reconstruction or muscle-force validation.

**Future inputs** use the optional SensorAdapter stream in lib/vision/sensors.dart. Each camera, EMG channel, IMU or equipment source needs an ID and timestamps in microseconds on the workout clock. The validator checks dimensions, finite values and timestamp order per device and signal. Physical drivers, calibration, time synchronisation and fusion remain future work. No external hardware is required or activated.

## Phase 10 of 14 · Workout analytics

Open **Workout analytics** from Home or History. Filter by exercise and date, choose Reps, Time, Range or More, switch between lines and bars, then tap or drag over a set. Choose a rep to inspect its recorded measurements and estimated muscle demand. Compare two workouts, exercises, sets, reps or side-specific cycles. Tap radar axes for values. Compare like movements and similar resistance and camera positions when interpreting changes.

Saved sets remain in local SQLite. Sets saved during one live workout share an ID. Each older set without an ID appears separately. The activity strip counts distinct local training days (last 28 days for All time). Duration excludes rest. Grouped totals sum counts, duration and available estimated load time. Other metrics average available set values equally. Missing data appears as a dash or an empty CSV cell, so partial totals can understate time under load.

Form averages the percentage of tracked time without technique flags across scored cycles. Paired symmetry scales the largest observed joint angle difference from 100% at 0° to 0% at 180°. Both are experimental. Set speed uses side-specific cycle data. Counted rep speed approximates a round trip as twice the tracked angular range divided by rep duration. Low tracking quality can suppress these details. Side cycles may include partial returns and do not determine rep totals. Retained replay clips provide sampled duration when counter details are absent. Heatmaps show estimated demand, using the larger available side per muscle per clip frame averaged over samples. No physiological measurement is implied.

Tap **CSV** and select a destination in the Android or iOS file picker. The filtered export includes set summaries, rep and hold records, muscle estimates and separate cycle rows. Use only set rows to total the workout. Camera images and raw pose coordinates are excluded.

## Phase 9 of 14 · Movement-based fatigue indicators

Open Movement report during a pause, during rest or from a saved set. Choose a side when both are available. Tap a metric to change the chart and tap a bar for a cycle or hold window. Mint marks the first three usable samples and lavender marks the last three. Middle samples remain visible. With fewer than six usable samples on that side, the app shows measurements and withholds the comparison.

These are changes in visible movement. They do not establish physiological fatigue or indicate failure or remaining repetitions. Technique choices, viewing angle, resistance changes, pauses and tracking errors can produce similar patterns. Compare like movements within one set.

- The first three cycles establish separate personal reference medians per side. The same summaries are calculated for the last three cycles. Variability uses the population standard deviation divided by the mean of each group, expressed as a percentage. Three observations are descriptive only.
- A median over three frames filters the primary projected angle. Analysis starts near the exercise's usual starting position and follows the turn and return. A cycle can finish short of the exercise counter's nominal target. Excursions below 35% of nominal range and cycles outside 0.4–12 seconds are excluded. Usable cycles and counted reps can differ.
- Movement speed divides the summed outward and return angular excursions by their moving time. Concentric and eccentric labels are inferred from the exercise and direction. Squats, lunges, deadlifts, push-ups and triceps extensions start with lowering in this app. Still periods within a cycle use an angle tolerance of 2.5 degrees for at least 300 ms. These are proxies for holds. Camera data cannot confirm isometric contraction.
- For planks, the report sums contiguous tracked time and compares full windows of about two seconds. Hip angle span describes the range in each window. Partial windows contribute only to total time.
- Stability averages the experimental window scores by time. Technique flags show the percentage of scored time with any alignment, sway, support, path or eligible bilateral flag. The two measures share inputs and should not be treated as independent evidence. Both require at least 300 ms and half the cycle or window scored on the same side, with full coverage of the three summaries in each group.
- Automatic identification below .78, landmark quality below .80, incompatible postures, poor exposure and frame gaps over 220 ms interrupt samples. Pauses preserve completed observations. Exercise and set changes reset the reference. The report stores scalar summaries locally. Historical sessions without this feature still open.

Run `flutter test test/performance_test.dart` for controlled regression cases. Physical-device validation against annotated movements remains necessary.

## Phase 8 of 14 · Workout coach

Choose a movement variation from the sliders beside Coach before pressing Start. Standard uses the exercise defaults. Alternating sides suppresses simultaneous symmetry cues. Planned pauses suppresses tempo cues. Partial range suppresses shortening cues. These choices affect coach feedback only. The original counter and experimental stability report keep their own definitions.

The camera view shows a mint ring for the current cue. The speaker toggles English speech during the workout. Android selects an installed voice declared to work offline. iOS uses system speech synthesis. If a voice cannot be prepared, read the on-screen cue. Only short cue text goes to speech synthesis. Saving a set stores the technique summary locally alongside the existing motion report. Tap Movement report during rest or open the saved session to review it.

### How the coach decides

- The existing on-device pose networks feed deterministic coaching rules. These use the projected view and cannot determine intent. Automatic matches below .78, exercise-specific joint scores below .80, poor lighting, incomplete geometry and stale frames suppress guidance. Manual selection skips only the automatic match gate.
- The [stability engine](STABILITY.md) supplies typed torso, alignment, path, support and bilateral events. The coach waits for 850 ms of clear tracking and at least 320 ms of sustained signal. It displays one cue for up to 3.5 seconds and allows at least 6.5 seconds between spoken cues. Pause, tracking loss and session changes clear active feedback.
- Each side learns its own median excursion and movement duration from the first three qualifying cycles in this set. A three-sample median filters landmark jitter. A cycle starts after 15% of the exercise's nominal excursion and ends after two observations back within 10% of the start. The reference requires at least 85% of the nominal excursion. Shorter returns can be analysed without changing the rep count. Holds have no rep baseline.
- A shortening cue needs a drop greater than 24% and 12 degrees. A tempo cue needs a duration change greater than 32% and 350 ms. These are experimental sensitivity settings. Use the same camera position. Intentional changes, occlusion and projection can affect comparisons.
- The review ranks cue episodes by frequency. A continuous signal counts once until it has been absent for four seconds. The report includes the first observation for each episode type's latest occurrence and a next-set suggestion. No cue does not establish good technique. The app cannot diagnose conditions or guarantee injury prevention.

Run `flutter test test/coach_test.dart` for synthetic checks. On phones, check installed English speech in airplane mode, volume and mute, interruptions, camera occlusion, lens changes, automatic recognition and stored reports. Test expected variations against annotated exercise recordings before relying on the thresholds.

## Phase 7 of 14 · Interactive muscle atlas

Open Muscles to inspect exercise targets. Drag to turn, pinch or tap +/− to zoom, pan with two fingers and double-tap to reset. Front and Back orient to the torso at the time of the tap. Tap a visible region or choose its name to read the function and exercise role. The guide uses role colours.

During a set, tap the 3D cube to switch from preview to live pose. Camera analysis continues locally. Tap the camera icon to return. Open the movement report after a completed repetition or hold and choose Replay muscle heatmap. Select a rep, play, pause or scrub. Earlier sets without pose samples retain their original reports.

| Estimated relative demand | Index |
|---|---|
| Grey | Unassessed |
| Blue · low | 0–29 |
| Green · moderate | 30–49 |
| Yellow · high | 50–69 |
| Orange · very high | 70–100 |

The bands are display choices. They cannot indicate muscle tension, activation, injury or damage. A group value paints both sides with the highest available estimate and does not establish symmetry. Separate left and right values require a calibrated and aligned equal-dumbbell exercise with bilateral moment estimates, confidence at least .75 and combined estimated moment above 1 Nm for a continuous second. Only main and elbow drivers qualify. See [model assumptions](LOADING.md).

The original 154,568-byte GLB has 6,360 vertices and 12,288 triangles. Run `python3 tools/build_anatomy.py` from the project root to regenerate it. It represents 27 paired muscles or groups using simplified surface regions, including projected locations for deeper structures. Regions in mesh extras bind to torso and limb transforms in the Flutter renderer. Generic viewers display the rest mesh. The torso and eight rigid limb segments use 12 filtered world landmarks. Occluded segments can follow a parent or return to neutral. Hand, foot, head and muscle deformation are approximate. Depth ordering uses sorted triangle buckets, so intersections can show small artefacts.

Saved sets include up to 900 local pose and load samples with a maximum of 240 pending samples per rep. Older clips or hold samples roll off when full. Playback interpolates adjacent visible coordinates, keeps sampled colour bands and shortens gaps over 350 ms. No camera image is saved. Run `flutter test test/atlas_test.dart` for mesh coverage, hit testing, pose transforms, heat bands, bilateral gating, storage and replay. Check frame pacing, temperature, occlusions and lens orientation on physical phones before release.

## Phase 6 of 14 · Movement stability

During a set, watch for orange rings on the skeleton. Open the movement report to see the experimental score, scored duration and segment contributions. [Scoring details and limitations](STABILITY.md) explain when the app withholds a score. This camera estimate cannot measure physiological muscle stability.

## Phase 5 of 14 · Relative muscle demand

Select the resistance setup before starting. See [Loading model and validation](LOADING.md) for the supported exercises, input requirements, confidence rules and evidence limits.

## Phase 4 of 14 • Biomechanics

Enter height in centimetres, weight and total external resistance in kilograms under Profile → Body & resistance or the ruler icon before each set. Fields are optional. Each report retains the values used for that set. Weight and resistance are inputs to the optional relative loading model. Clearing defaults leaves existing reports intact. Clearing sets deletes reports and trajectory samples.

Before Start, stand upright in frame with straight arms and knees. Keep the camera fixed. Calibration takes the median of 15 qualifying samples of the nose-to-ankle span and bilateral limb lengths. Moving the camera or changing subject distance invalidates the scale assumption. Start a fresh set to recalibrate. Calibration is optional for 2D analysis. Tap the chart icon during tracking to pause and inspect the report. After saving, open Movement report on the rest screen or tap the set in History. Earlier sets remain readable but have no report.

### Calculation references

- Observations include sampled camera brightness and monotonic arrival times of processed frames. The interval excludes pauses and gaps above 350 ms. It is not the sensor frame rate.
- Camera-plane angles use the dot product of two projected segments after upright rotation, crop inversion and speed-adaptive landmark smoothing. One distance unit equals the longer frame dimension. A joint needs all three scores at or above 0.55. ROM is max minus min of valid angles. Angular velocity is signed angle change divided by elapsed seconds. Segment angular speed uses the shortest wrapped heading change. Alignment is trunk tilt from image vertical. Symmetry is the largest simultaneous left/right angle difference, with no assumption that asymmetry is harmful.
- Wrist, hip and ankle paths sum consecutive displacements. Vector velocity uses consecutive positions. Acceleration uses the velocity difference divided by the separation between the two interval midpoints. Pauses and missing points break derivatives. Each trace stores up to 120 recent continuous positions. Peaks can exaggerate noise.
- Model depth supplies shoulder and pelvis headings in the horizontal XZ plane. Their wrapped difference estimates twist about the camera vertical, which is less useful when lying down. Two-link inverse kinematics estimates included elbow and knee angles from endpoint separation and calibrated 3D segment lengths via the cosine law. Small reach violations clamp to end range. Larger violations are discarded. The metre conversion assumes nose-to-ankle span equals 85% of entered height, a provisional approximation that varies with proportions and perspective.
- Timing consistency is 100 times one minus population standard deviation divided by mean interval, floored at zero. It requires at least two uninterrupted completion intervals. It measures tempo variation only.
- test/biomechanics_test.dart uses analytical fixtures, including a 3–4–5 triangle, a 90° turn over 250 ms, a 45° torso twist, constant acceleration at unequal time steps, invalid landmarks, calibration and database migration. These validate software calculations. Physical accuracy against motion capture and performance on phones are unverified.

## Recognition and extension

The offline pose networks supply landmarks. Exercise classification uses temporal rules. The small Vicon benchmark in research does not establish a superior live camera classifier. Before replacing rules, compare subject-disjoint videos using per-class precision and recall, abstention rate, rep count error, hold error and phone latency. Include unfamiliar movements and empty frames.

The Lift registry in lib/vision/motion.dart defines stable storage keys, target muscles, angle metrics, posture patterns, thresholds and phases. Add a row using an existing pattern or extend Features for a new posture. Add a positive sequence and a confusable negative sequence in test/recognition_test.dart. The picker, guide and per-side state machines use the registry. Triceps extension supports both manual and automatic selection.

Automatic candidates include both curls, push-ups, squats, lunges, shoulder presses, lateral raises, deadlifts, pull-ups, planks, triceps extensions, bench presses, bent-over rows, seated leg extensions, prone leg curls and calf raises. The engine compares shoulder and wrist travel for overhead movements and forward foot separation relative to the hip axis for lunges. Grip estimates use thumb and pinky projections and are sensitive to camera viewpoint. A hidden ankle or hip can prevent automatic squat or lunge selection. Choose manually when uncertain. No equipment detection is performed.

## Architecture

- lib/main.dart owns initialization, appearance and notification wiring.
- lib/ui contains the dashboard, navigation, search, history, profile, settings, live session and rotatable muscle guide. The guide projects schematic volumes in 3D. Highlights come from exercise metadata.
- lib/vision/pose.dart converts YUV420 or BGRA frames on a worker isolate. MoveNet locates the person at 192 × 192 on acquisition. The MediaPipe Lite landmark network processes a rotated 256 × 256 crop and supplies the next crop. Only one frame is in flight. Preview analysis is throttled, while counting targets up to 33 updates per second depending on hardware.
- lib/vision/tracking.dart decodes 33 landmarks and filters image and hip-relative world coordinates with a time- and speed-sensitive exponential filter. The overlay and rep angles use the projected positions. Depth is a monocular estimate, not calibrated distance. Exposure hints use sampled frame brightness and can be misleading in backlight. The app processes one person and keeps camera images in memory only.
- lib/vision/recognition.dart runs independent side-specific state machines. Endpoints require two observations. Cycles shorter than 300 ms are rejected, completions within 380 ms are merged, and gaps over 550 ms invalidate partial cycles. Hold samples separated by over 350 ms do not accrue time.
- lib/data/journal.dart migrates SQLite v1/v2 journals into v3 with encrypted values. The journal stores preferences, optional measurements, set metadata, short trajectories and sampled replay data. Camera images and microphone recordings are excluded.
- service offers a local aggregate endpoint and an optional authenticated single-owner snapshot. The mobile app contacts only the snapshot route after explicit consent.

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

Keep unauthenticated /health, /docs and /v1/summary on loopback. See the technical guide for deployment. /v1/snapshot is disabled without a token.

On macOS run `flutter build ios --simulator --debug`. GitHub Actions defines Android, iOS simulator and API jobs. GitHub may bill private macOS runner usage beyond the account allowance. The Windows SETUP-GITHUB.cmd uses Git and GitHub CLI to create a private ompatil279/MYOVISION-AI repository from a fresh source archive. It checks the active login, stops if origin already exists and never force-pushes.

## Release checklist

Before distribution, test both lenses, permission denial and recovery, orientation, background interruption and saved history after a restart on Android and iOS. Compare counts with manually annotated sets for every exercise and validate latency and heat on target phones. The thresholds are provisional. Occlusions, perspective and tempo affect the estimates. This software cannot measure muscle tension, activation or injury risk. Replace template icons, finalize application identifiers and configure production signing before store submission.


### Camera validation

Automated tests cover mock camera denial and retry, orientation transforms, projection, visibility, lighting thresholds, smoothing, loss, and 3D coordinate decoding. A desktop LiteRT smoke check used the cropped runner screenshot from tflite_flutter 0.12.1, which already has annotation lines. The models detected a person at normal, 25% and 165% brightness and ±20 degrees of simulated roll. A black image was rejected. These checks do not measure joint accuracy or real camera viewpoints.

Device checks pending on both platforms. In airplane mode, deny permission, retry, enable permission in settings and reopen. Test both lenses in portrait and landscape. Raise one wrist to check mirror alignment. Repeat a ten-rep set from the side, front and 45 degrees under even light, dim light and glare. Compare against hand-labelled joint positions and counts. Record missed joints, false detections, tracking rate and sustained latency after ten minutes. Cover the lens, return to view, switch cameras and background the app. Confirm the skeleton clears and no extra rep is counted.
