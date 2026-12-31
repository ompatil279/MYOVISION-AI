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

## Native CI evidence for c7cf6f7

[Run 52758305197](https://github.com/ompatil279/MYOVISION-AI/actions/runs/52758305197) passed the Android, iOS simulator and API jobs. The iOS 26.5 simulator log confirms Runner.app compilation, installation, launch and survival of the same process for ten seconds. No real iPhone, signing or camera access was tested. A separate run for c6ea780 built Runner.app but exceeded the 240-second simulator boot wait. A follow-up raises only the boot wait to 600 seconds. Two Python tests cover simulator selection and the mocked launch sequence. The successful run used the original timeout.

The Android debug APK from artifact 18243787611 contains the Phone test UI and native device channel. Verified the downloaded ZIP against GitHub's artifact digest and checked the APK signature, 16 KiB alignment, permissions, archive and bundled models. Debug signing differs from Phase III. Use a clean test device to avoid removing history.

APK SHA-256 `259f6f45c86998e51c89b8722dfa8edbb27bb45cd45459c0b720c68960729c3a`

## Tempo build · 31 December 2026

- In Movement Lab select Timing and a 2–6 second target. For regular sets choose a target in camera layers before starting. The target is optional and can carry over between sets during the same camera session. The timeline compares full cycles including pauses. Within 15% is a pacing preference, not an exercise safety rule. It excludes partials, holds and insufficiently tracked reps. Spoken timing feedback is English and suppressed during quiet mode or higher priority corrections.
- In a routine with consecutive sets of the same exercise, enable Hands-free repeat in camera layers or during rest. When rest ends, the camera reopens only with the app in front and workout screen visible. The countdown requires at least five seconds of clear tracking. Exercise changes, opening the saved movement report or leaving the app disable repetition of this workflow. It is off by default.
- In Phone test choose Review and optionally enter observer totals. Export phone test opens the system file picker. The readable CSV contains one test summary, no frames, profile data or joint trajectories. Blank readings mean unassessed. Test results are otherwise discarded on exit.

The local debug APK uses Flutter code at 9f9d056 and the native Android host from c7cf6f7. The signature matches the earlier Phase III debug build but differs from the Phone Test CI APK. Do not uninstall a build with important history. Use a separate clean device to test when signatures differ. Alignment, Android signatures, permissions, model files and non-signature payloads were checked. The additional verifier excludes three named signing files from ZIP inventory comparison. The Flutter suite passed 172 tests, Dart analysis was clean and three Python build-script tests passed. No phone, speech, file-picker or iOS device verification is implied.

APK SHA-256 `bd796bc4670638935968053432a6decb322ed22e6f10ed8a70ae8e9bd60c648c`

## Planner debug build

1. Schedule a draft with two sets of the same lift and different targets. Set the first rest to 90 seconds. Start it from Home and check the inter-set countdown. Check an older saved routine uses the session default.
2. Save one attempt under the first target. Check the calendar counts it as logged but short. Copy unlogged sets and confirm only the second remains. Comparisons estimate matches by local day and exercise in time order. A separate workout on that day can count toward the plan.
3. Use Week by week to navigate across a month boundary. Confirm future targets stay outside the due totals.
4. Edit the draft and choose Replace with draft from one upcoming date. Cancel first, then confirm. Check the next scheduled date and workout history after reopening.

Flutter assembly at 9d4dedb uses the existing Phone Test native host. Local package verification covered alignment, signatures, permissions, models and a 183-entry ZIP inventory with payload comparison. The debug certificate matches Tempo and differs from the Phone Test CI build. Keep existing data intact by testing on a separate phone if signatures conflict. These are manual checks pending on real devices.

APK SHA-256 `94b9fdcd0f99afcda60d648ee0d490676832c974db9be30b4606712130bd9686`

## Split timing and joint-angle comparison

1. Choose Timing in Movement Lab or open camera layers before starting a set. Set a 3 s rep with 2 s down. The optional lowering target is part of the total. It resets to Off if the total is shortened to the lowering duration or below.
2. Check regular sets with voice on and off. Full reps with landmark quality at least 0.8 use the estimated lowering time when the two phase durations are positive and sum to the cycle time. The joint-angle turning point divides phases and pauses count. The 15% tolerance is a pacing preference. Form prompts take priority. A missing phase split permits only whole-cycle timing.
3. Open the rep timeline in a saved set. Next timing miss reviews either kind of miss once per attempt. Next partial reviews incomplete attempts. Both wrap at the end.
4. Select a later eligible rep and tap Compare with rep. The dotted line shows the earliest eligible prior trace with matching side and variation label in this set. Both cycles span the chart width. Scrub to compare the nearest recorded samples and read their individual times. Phase alignment can differ even at the same cycle percentage. The comparison excludes incomplete traces and gaps above 300 ms.

Local debug APK at 44f5191 uses the Phone Test native Android host and a fresh Flutter assembly. Verified signature, alignment, permission list, models and packaged payload. Certificate matches Planner. The earlier Planner run 52850782674 passed iOS simulator compilation, installation and launch. The checks above still need physical phones.

APK SHA-256 `08412680b3e0b42c49400782f304667f133028f4019281c26e51d9669968c9fe`

## Rest and next-set review

1. Plan a squat, a curl and another squat. Give each of the first two sets at least 30 seconds of rest. After the first set, check the camera guidance for curls and expand Later sets. After curls, compare the previous squat result with the next target. Holds use seconds.
2. Enable Announce next set before 10 seconds remain. With voice available and quiet mode off, listen for the upcoming exercise and target at 8–10 seconds left. Check that backgrounding the app or opening a report suppresses the preview while away. The preview is optional for this workout and separate from automatic camera restart.
3. Extend rest, reopen the saved routine and check the remaining time against elapsed wall time. Try shortening rest and skipping it. Reopening after skip should go straight to the next camera setup. Only saved set boundaries resume. Rest edits are saved locally and the resume window is at most an hour.

Android debug build uses Flutter code at b593fb6 and the earlier Phone Test Android native host. Signature matches Split. Verified ZIP alignment, signature, model hashes, permissions and 183-entry package contents. These checks do not establish phone performance or speech behavior.

APK SHA-256 `609064e7e4a949c5ca63992d8dd307827d6c0131f999dc351eb370751ae16c9e`

## Validation update · 31 December 2026

[Run 52916260377](https://github.com/ompatil279/MYOVISION-AI/actions/runs/52916260377) passed API, Android debug APK build and artifact upload, iOS simulator compilation, installation and launch at 30a11b8. The local CPU reference check reproduced all eight table rows above, using the same photograph and source hashes. This checks software regression only. ADB listed zero attached devices. No physical results were collected.

### Phone test v2

- Select an exercise in Movement Lab, open Phone test and keep the phone unplugged. Use one view. After the countdown, start with a no-rep interval and independently count any subsequent reps. For battery evidence leave the camera running continuously for several minutes. A person may simply stand in view. Choose Review and enter the independent counts, then Export phone test. No video is needed.
- The CSV starts with phone-test-v2. The new left_usable and right_usable columns count processed frames with latency at most 300 ms, light in the app's 48–222 band, a visible torso and the selected exercise's measurable angle and required side landmarks scoring at least 0.80. Both_usable counts the intersection. Either-side coverage is (left_usable + right_usable − both_usable) / processed when processed is positive. Poor_light_on_time excludes late frames. These are coverage indicators only. A high score does not establish joint angle accuracy, exercise recognition or agreement with a human.
- Manual pauses, background stops and camera interruptions invalidate the battery comparison even within one sampling interval. Review waits for a pending poll before requesting the endpoint. Battery_status explains unavailable readings. Battery_start_pct, battery_end_pct and battery_drop_pp stay blank when the trial is invalid. Treat a zero-point change as unresolved at the OS reporting resolution. Thermal summaries remain available independently.

The locally signed validation APK uses the existing Phone Test native host with a fresh Flutter debug assembly. The signature matches Rest. Verified package alignment, signing, model hashes and the 183-entry package inventory. SHA-256 `5abe90b3d44dfb6a67cfed742da2d33116e7a41cb67f9b78fde9bdf88c347282`.

## Saved routines and circuits · 1 January 2027

1. Open My routine, add two sets, choose Saved routines and save a named copy. Reopen the app and confirm the targets and rest presets remain available. Try saving the same name again. The existing copy should stay intact.
2. Expand a saved copy, append it and use Undo. Load it again and cancel the deletion prompt. Named copies are stored separately from the active routine and history. Remove a copy through its own delete button.
3. Open a set's actions menu and choose Build a circuit. Select the last set, total rounds and rest between rounds. Confirm the preview and apply. Only the chosen block should repeat. The final round keeps its original rest preset. Applied rounds are ordinary editable sets, compatible with the calendar and resume flow. A routine can contain up to 60 sets.

The local Android debug package combines the new Flutter assembly with the existing Phone Test host. The signing certificate matches Validation. Package checks covered alignment, signature, models and the 183-entry payload inventory. Physical-device checks remain open.

APK SHA-256 `12d5fbb85d60ff423b5006028b99b22d1533e09d3628834279454d92b29680ca`
