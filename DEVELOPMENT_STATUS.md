# MYOVISION AI development status

## 27 December 2026 · audit of cfc78b0

| Feature | Evidence and limits |
| --- | --- |
| Live coaching | Implemented on-device pose pipeline, automatic selection among supported patterns, manual variations, stability and range cues, spoken instructions, full and partial counting, time targets and automatic rest. Device accuracy and speech delivery remain unverified. |
| Anatomy and body twin | Implemented illustrative 3D regions and estimated demand bands. Loading and left/right estimates require supported inputs. No EMG, measured muscle tension or clinical validation. |
| History | Implemented local encrypted reports, effort notes, weekly review, records and trend comparisons. Exercise coverage is limited to the registry in lib/vision/motion.dart. |
| Planning | Manual routines, repeat day and editable suggestions available. Partial support for equipment, goals and progression. No multiweek optimization or recovery prediction. |
| Pending | Voice commands, broad cable, band and mobility coverage, video comparison, comprehensive monthly reports, validated anatomical registration and full device benchmarks. |

## Adaptive draft

Open My routine → Suggest a routine. Choose a focus, equipment and how you feel. Rest closes without changes. Replace draft allows undo. Review before Save or Start routine. Confirm the actual load and variation in the camera. Choosing a draft does not change the resistance setting.

The planner scans at most 60 recent records within 42 days. It takes the last positive standard set per local day for matching equipment and, for paired dumbbells, matching combined kg. Body mass changes are not controlled. It starts with the latest count or an editable example target of five reps or 15 seconds. Effort ≥9/10 or a partial rep scales the target by 0.85. Lighter scales it by 0.75 again, rounding down each time with a minimum of one. On a usual day, three equal daily counts with no partials and effort 1–6 suggest adding one rep or second. Equal counts can reflect a chosen target. They do not establish a plateau.

These are transparent product heuristics. The percentages, thresholds and starter targets have no clinical validation. Design background includes [ACSM on individualized training](https://acsm.org/resistance-training-guidelines-update-2026/) and [research on subjective effort](https://pubmed.ncbi.nlm.nih.gov/22873691/). The app's effort input is a simple self-report.

Run flutter test test/adaptive_test.dart test/routine_test.dart for matching, adjustments, draft editing and persistence.
The six planner and adaptive tests passed, including small-screen suggestion, replacement, undo and encrypted routine reopening.

## Private pose replay

Before starting, enable Save 3D replay for this workout in camera options. The switch resets on leaving Live. The default engine only draws the live pose and stores ordinary metrics. Opting in adds bounded samples to encrypted set reports. No microphone or video capture is enabled. Prior clips remain accessible. In Movement report, open Replay muscle heatmap. Step between stored samples or select quarter, half or normal playback speed. Large tracking gaps are shortened. Angles use the last stored sample, even while the illustration interpolates.

The 3D estimate uses the angle between two adjacent world-coordinate vectors. Missing coordinates, segments shorter than 50 model mm and absent foot points suppress values. The live counter uses projected geometry and can differ. The 16 combined planner, adaptive and atlas tests passed, including a 320 × 640 replay widget, opt-in storage, angle geometry and half speed controls. Static analysis passed. No physical camera validation yet.

## Live targets and coaching timeline

Set a rep or hold goal in camera options or start a planned set. The animated ring uses full reps or accumulated tracked hold seconds. It caps progress at the goal and respects reduced motion. The count and target are exposed together for assistive technology. Partial attempts remain separate.

Opt in to 3D replay before starting to review coaching cues. Under the selected clip, tap a flag to pause and jump to the exact retained sample. The timestamp is the moment the coach issued guidance, which may follow the start of the movement. The same feature records positive feedback. It uses the existing coaching priority, confidence and cooldown rules. No audio is stored. Dropped samples, incomplete repetitions and old clips can lack markers. The optional fourth field of a pose sample contains the cue string. The first three fields preserve legacy timestamp, coordinates and estimated bands.
The atlas and layout tests passed with sample jumps, both themes, five viewport sizes including landscape, and text scales through 2×.

## Monthly review

From Weekly review, select Month. Use the arrows to navigate, expand Primary muscle days for frequency and open a date for the original set reports. Local calendar dates are indexed independently of daylight saving. For the current month, the previous period ends on the equivalent calendar day or the last available day. Historical views compare full months. The current day may still be in progress. Active days include any saved set. Muscle days count a group once per date with a positive full count or timed hold, using the exercise library's primary category. They do not imply measured activation or muscle recovery.

## Verification scope

The automated suite uses synthetic pose fixtures, local database tests and Flutter widgets. It does not measure human exercise recognition accuracy, coaching quality, physical alignment, speech output, device latency, thermal limits, battery or memory. On Android and iOS, repeat the camera checklist in docs/CAMERA_TESTS.md with airplane mode on, test both cameras and rotate during a set. Check that an opted-out set has no new replay, an opted-in set has markers only for retained cues, and leaving Live resets consent. Compare human-labeled repetitions, cue timing and occlusions with reports. Record device, model revision, frame-time percentiles, memory and battery under fixed conditions before claiming performance.

Android packaging for this cycle uses Flutter debug assembly and the unchanged Phase 14 native host, with alignment, local debug signing and scripts/verify_apk.py. No native dependency changes. A clean release build and device installation remain unverified. The existing iOS Runner targets iOS 15 and declares camera usage. Signing and iOS runtime tests require a Mac and physical devices.

Monthly review passed five focused tests including leap month boundaries, repeated dates, year transitions and a 320 × 640 UI walkthrough. The widget test scrolls the list before tapping the group summary. Android debug package verification passed zip alignment, v2 and v3 signatures, manifest checks, ZIP integrity, model and atlas hashes. The signer matches MYOVISION-Routines-debug.apk.

APK SHA-256 `48d4ca1275a43c15a6ad2a749cd2b1e736ae01afb2ad21e8fb9f62002a01eb9e`

## Voice feasibility

Spoken coaching is output only. The debug manifest contains no microphone permission. The [Android recognizer reference](https://developer.android.com/reference/android/speech/SpeechRecognizer) cautions against continuous listening and possible remote processing. [Apple's offline recognition capability](https://developer.apple.com/documentation/speech/sfspeechrecognizer/supportsondevicerecognition) depends on the device and recognizer. For future voice controls, gate an explicit command window behind microphone consent and verified local availability. Disable network fallback, suspend recognition while the coach speaks, and test unintended commands under gym noise. Keep camera countdown and goal-based stopping available independently.

## Final local checks

Flutter 3.50.3 and Dart 3.14.3 on Linux. All 129 tests passed in a single final run of `flutter test --no-pub -j 4 -r expanded`. `dart analyze lib test` reported no issues. These are automated checks only.

## Phase II · 28 December 2026

Audited main at af316c5, including tracking, calibration, counting, replay and tests. No open GitHub issues returned. The [implementation plan](docs/PHASE_II.md) separates planned changes from verified work. Earlier APK and test results above apply to the previous release.

### Camera view check · implemented

Four agreeing frames classify side, diagonal or frontal plane using estimated shoulder and hip depth relative to image-plane spread. Frontal plane includes facing away. Labels reset on glare, occlusion, disagreement, rotation and gaps. The suggestion uses the exercise setup text and can speak during a start delay of at least five seconds. Uncertain view estimates are withheld. Existing single-side counting stays available. Ten synthetic view, countdown and tracking tests passed. Angle boundaries and voice timing remain unverified on phones.

### Ghost trainer · partial

Enable Ghost trainer under camera layers. A white marker follows the visible endpoint. The teal arc and reference segment track the projected limb length and change direction at the return phase. Opacity and reference range are adjustable. The guide requires confident tracking, a recognized phase and a resolvable bend direction. It hides for holds, ambiguous straight limbs, glare and overshoot. It is a single joint reference, not a whole-body simulation or a mobility diagnosis. Six ghost and lens tests passed including mirrored geometry. Physical alignment remains unverified.

### Digital twin comparison · sampled poses implemented

Save two opted-in sets of the same exercise. In Digital twin, select a set, choose Compare recordings, choose the other set and select clips independently. Drag each model to rotate. The shared control aligns elapsed fractions and shows separate clip durations, estimated side angles and observed angular spans. Half speed is relative to the longer clip. Intervals above 350 ms blank out between samples. Unusable clips are skipped. Clip length can include setup or pauses. The comparison does not infer improvement or reconstruct missing frames. Nine comparison and twin tests passed, including a 320-pixel-wide synchronized playback test. No raw video is stored.

### Frame scheduling and timing · implemented

The camera still permits one inference at a time. After eight active observations a smoothed worker duration controls the minimum interval between submissions, bounded from 30 to 100 ms. Idle preview stays at 95 ms. Tracking snapshot and saved reports show median and nearest-rank 95th percentile over up to 120 recent completed worker calls. The stale count covers the full set. This includes worker overhead and excludes camera capture and rendering. Ten timing, frame and tracking tests passed with controlled inputs. No real phone latency, thermal or energy claims.

### Equipment discovery · manual selection implemented

The library intersects exercise or muscle search with nine equipment choices. Use a card to see its existing motion demonstration, coaching tip and camera recommendation. Selecting gear changes discovery only. Confirm actual resistance separately. This is a curated movement list, not equipment or mass recognition. No object detector is bundled. Four discovery and app navigation tests passed including 320 and 820 widths.

### Offline exercise questions and memory · implemented

Open an exercise under Muscles and tap Ask about this exercise. Six guided questions use the exercise registry, technique rules and equipment table. The review question decrypts at most eight recent reports for the exercise, filters to standard sets with usable observations and surfaces one recurring cue. A cue counts once per set and requires two separate sets. This does not infer cause or successful correction. No free-form chatbot, external provider or new data store. Unit tests cover repeated flags, unsupported variations and unavailable observations.

### Phase II verification

At fcd6b13 the app passed all 139 automated tests. Static analysis also passed after adding the separate rendering harness. Its explicit run passed and produced six screenshots plus labeled synthetic comparison frames. The [architecture and validation report](docs/PHASE_II.md) documents scope, commands, offline behavior, remaining gaps and device tests. Android debug package verification passed. Existing iOS 15 configuration was inspected only.

MYOVISION-Phase-II-debug.apk SHA-256 `0af6b2aede31ab6c64bec2f12c15ff3d3c3a569fdce45acfc70fa6db00dedf4b`

## Phase III · 30 December 2026

The [Phase III plan](PHASE_III_PLAN.md) records the audited branch relationship, architecture and acceptance gates. Implementation will be tracked below.

Tracking recovery integrated from a857b91. The decoder rejects malformed buffers, bad geometry and nonfinite coordinates before downstream use. All 143 tests passed with this integration and analysis was clean. Physical re-acquisition remains unverified.

Design foundation implemented with high-contrast surfaces, tabular headline numerals and wrapping selectors. Six layout tests passed including 2× text and reduced motion. No device contrast certification.

Home customization and library pins implemented. Choose Customize home to hide or move sections. The previous set and best count come from saved entries across load and variation conditions. Primary groups reflect recent exercise categories. Nine persistence, navigation and layout tests passed.

Focus, Anatomy and Technical presets are available in camera layers. Focus expands the preview with one message. Anatomy includes heat opacity. Technical turns on the reference guide and shows latest available range, duration and side flags. Nine widget/layout tests passed including keyed preview preservation. Native camera continuity is unverified.

Rep event v1 stores accepted attempts, side, elapsed times, minimum landmark quality, variation and coach-issued cues. The angular extreme estimates the phase split, with any hold included. Unreliable extrema and phase splits are omitted. Superseded partials are removed. No new frame storage. Twenty-nine event, recognition and lens tests passed.

Movement reports include an interactive v1 timeline, cue list, duration bars, first and last full rep comparison and direct replay for retained full clips. Legacy reports remain unchanged. Eight event, timeline and analytics tests passed.

Lab uses the existing demonstration, coach, clear-view countdown and technical overlay for three reps or ten hold seconds. Review skips journal writes, recording and records. Drill selection changes the pre-practice guidance, not the underlying detection rules. Four navigation tests passed using a camera stub. Practice completion with real frames remains unverified.

Digital twin pattern medians now require three comparable prior sets and reject mismatched view, variation, side, setup and recorded load. Missing v1 context and mixed detected views are excluded. Eight comparison and twin tests passed. Personal references do not change coaching rules.

Routine recovery • 10 focused tests passed and analysis clean. Planned workouts resume at the next set with original rest deadline. Mid-set work and subsequent rest edits are not restored. Device termination and vault behavior need phone tests.

Discovery • Verified exact primary and secondary matches, recent ordering and empty pins with search, equipment and narrow/wide navigation. Recent shows the last six distinct recorded exercises.

Training calendar • 11 focused tests passed including year rollover, collisions and bodyweight template. Encrypted dated copies, one session per day, scheduled today shortcut. Completion is not automatically reconciled with the calendar.

Angle inspection • Focused recognition, report, chart and analytics tests passed. New tracked attempts retain rounded angular samples with timestamps, at most 152 per attempt. Slider steps between observations. No backfill or interpolation of missing attempts.

Coach settings • Technique tips in English, Hindi and Marathi. Quiet mode increases correction interval and suppresses praise. Automated mapping, speech channel and UI tests passed. Speech and setup remain English. Native audio tuning, language review and device accessibility checks outstanding.

First workout • Optional guided entry for empty history. Uses adaptive starter drafts, no weight inference or permanent profile changes. Verified upper-body dumbbell selection opens row practice with no journal record, plus adaptive, Lab and navigation tests. Real framing still requires camera testing.

Frame deadlines • Reuse the current wakeup instead of allocating two timers per accepted frame. 19 timing, tracking, camera fallback, live layout and countdown tests passed. Energy and latency impact unmeasured.

Accessibility • Initial full run exposed four layout failures after adding coach settings. Restored Appearance to the top, allowed an expanded variable-height caption selector and added explicit scrolling to the new controls. All five layout cases passed in both themes, including 2× text and landscape.

Regression • All 160 Flutter tests passed and dart analyze lib test reported no issues. Separate screenshot harness passed with 10 rendered PNGs and 61 synthetic playback frames. SQLite preferences tested with TestVault. No physical-device results implied.

Validation report • See [Phase III coverage, measurement definitions and phone checklist](docs/PHASE_III.md). Partial features and native validation gaps remain open.

Android build • Phase III debug APK verified against assembly and reused Phase II native host. New debug key, clean installation required. Hash and checks in docs/PHASE_III.md. Physical installation, native rebuild and iOS remain unverified.

Device validation • Simulator installation and 10-second app process check added after iOS compilation. Simulator selection unit test passed on Linux. Native execution and physical iPhone installation still pending.

Phone test • Manual exercise selection, no automatic target, processed-frame coverage and observer count differences for full and partial reps or hold seconds. Separate from journal and scores. Flutter tests exercise count errors and stale results. Physical accuracy remains unmeasured.

Device telemetry • Android and iOS adapters sample only during Phone test. Battery drop is suppressed for short, charging, incomplete or rising readings. Thermal categories are platform-specific. 164 Flutter tests passed with clean analysis including simulated channel errors. Native CI and unplugged phone measurements are separate gates.

[Validation evidence](docs/DEVICE_VALIDATION.md) • Real photograph, synthetic camera buffers, two bundled models and eight format/rotation cases passed. Mean displacement 5.97–7.97 px against one upstream software fixture. Blank frame and recovery passed. No physical accuracy or battery claim.

Native CI • [c7cf6f7 run](https://github.com/ompatil279/MYOVISION-AI/actions/runs/52758305197) passed Android build and iOS 26.5 simulator build, install, launch and ten-second process check. Verified the Android debug artifact and native channel. Separate simulator boot timeout on c6ea780 led to a 600-second boot allowance. Two Python script tests passed. Physical measurements and signed iPhone testing remain open.

Phone test export • Explicit CSV save includes observer counts, camera inputs, coverage, timing and valid device measurements. Missing values remain blank. Seven focused tests passed with a mocked file picker. Physical file delivery remains unverified.

Tempo • Select 2–6 seconds before a set in Layers or practise Timing in Movement Lab. Whole-cycle duration includes pauses. ±15% is a coaching preference. Full tracked reps with minimum quality ≥0.8 qualify. Holds, partials and low-confidence attempts are excluded. English pacing feedback yields to technique cues. 24 focused tests passed. Live audio timing needs phone confirmation.

Hands-free repeat • Optional for adjacent identical exercises in a plan. Rest expiry reopens the camera only on the current foreground route and arms at least five seconds of clear tracking. Defaults off and disarms on exercise changes, leaving the app or opening a saved report. Rest semantics now use a numeric progress value. 17 focused tests passed with camera stubs, including background and opt-out paths.

Tempo debug build • 172 Flutter tests and three Python script tests passed. Static analysis clean. Verified signed payload with the Phone Test native host and a fresh Flutter assembly. Android file picker, live coaching and hands-free behavior still require device validation. See docs/DEVICE_VALIDATION.md.

Calendar comparisons • Estimated one-to-one matching by local date and exercise in time order. Uses recorded seconds for holds, reps otherwise. Each saved attempt counts once, even when short. Copy unlogged sets creates a draft without changing history. Ten focused tests passed. Separate same-day sessions can contribute.

Weekly view • A Monday–Sunday navigator shows matched days and target totals through today. Home links to the next scheduled day and can copy today's unlogged sets when no checkpoint is active. Week rollover and five layout cases passed.

Per-set rest is available in the routine editor and live inter-set timer. Older two-field plans keep the session default. Static analysis clean and 19 focused tests passed including small-screen editing and rest persistence. Device timing remains unverified.

Calendar date options now support replacing today or a future session with a different draft. Confirmation and cancellation, saved rest and preservation of the following week covered by widget testing. 12 focused tests passed and analysis clean. Physical device checks pending.

Planner debug build • 179 Flutter tests and three Python tests passed. Dart analysis clean. Signed Flutter payload verified against the Phone Test host, with the same signing certificate as Tempo. See docs/DEVICE_VALIDATION.md. Physical camera accuracy, battery and thermal testing, and iPhone installation remain unverified.

Lowering target • Optional whole seconds within the full rep target. Uses estimated eccentric time including pauses. Low-quality and partial reps are skipped. Missing splits retain whole-cycle feedback. Fifteen focused tests passed and analysis clean. Spoken output and phase accuracy on phones remain unverified.

Timeline review • Saved lowering splits have their own eligible count and per-attempt comparison. Next partial and Next timing miss wrap around and scroll into view. Nine focused tests passed including narrow-screen testing. Static analysis clean.

Angle comparison • Select a later rep and compare its recorded joint-angle samples with the first eligible earlier rep for that side and variation. Time normalized within each cycle. No new recording required. All 184 Flutter tests passed and Dart analysis clean. Camera angle accuracy remains unverified.

Split debug APK • 184 Flutter tests and three Python tests passed. Static analysis clean. Local Android package checked against the native host. Physical camera accuracy, speech, thermal behavior, battery use and iPhone installation remain pending. Prior Planner iOS simulator launch succeeded in run 52850782674.

Rest preview • Enable Announce next set during routine rest. One preview at 8–10 seconds remaining on intervals of at least 15 seconds. Requires voice, foreground and non-quiet mode. Timer, rep and hold unit tests passed. Device speech unverified.

Next set card • Displays the latest completed result for the same exercise in this routine, camera positioning when changing exercises and an expandable list of upcoming sets. Tested with large text, simulated resume and hands-free transitions. Fifteen focused tests passed and analysis clean.

Routine resume • Save adjusted deadlines locally in order. Reject stale checkpoints and clear remaining rest on skip. Adjusted routine rest is limited to the existing one-hour resume window. 13 focused tests passed including SQLite reopen and simulated camera transitions. Analysis clean.

Rest debug build • 189 Flutter tests and three Python tests passed. Analysis clean. Android package and payload verified. Phone speech, physical camera accuracy, battery, thermal behavior and physical iOS installation remain unverified.

Phone test • Even brief manual pauses and camera interruptions invalidate the battery comparison. Review waits for in-flight polling. 11 focused tests passed and analysis clean. Previous main run 52916260377 passed Android build, iOS simulator build/install/launch and API checks. Physical measurements still unavailable.

Phone test v2 • Side-specific coverage, lighting exclusions, battery endpoints and eligibility reason. 192 Flutter tests, three Python checks and the optional eight-case pose fixture passed. Analysis clean. Local APK checked. No connected phone or physical trial data. See docs/DEVICE_VALIDATION.md.

Named routines • Storage and reopen tested with SQLite and a test vault. Copies retain targets and rest settings, duplicate names are rejected and deleting a copy leaves the active routine intact. Nine focused tests passed. Library UI integration follows.

Saved routines • Save a named copy, inspect its targets and rest presets, load or append it to a draft, and confirm deletion. Undo checks for intervening edits. Nine focused tests and analysis passed, including small-screen editing, append, undo and cancellation.

Circuit builder • Choose 2–6 rounds, preserve outside sets and preview the total. Adjustable rest applies only between rounds. All 197 Flutter tests and three Python checks passed. Dart analysis clean. Local signed APK verified. See docs/DEVICE_VALIDATION.md for physical checks still pending.

Rep rhythm • Shared tracking eligibility, consecutive target matches and median duration comparisons using non-overlapping groups of three. A partial or uncertain attempt breaks the streak. Seven timing tests passed. No fatigue or force inference.

Camera deck • Latest attempt status, timing when assessed and an eight-attempt history in guided workouts. No additional camera inference. Checked light and dark layouts across five viewport and text scale combinations including landscape. Physical camera alignment still pending.

Set rhythm report • Color and icon coded attempts, median after three eligible reps, change between first and last three after six, and a drill-down for consecutive timing hits. Includes pauses. Review works with event summaries alone, without video or pose recording. Eight focused tests passed and analysis clean. No physical device test.

Pace history • Select up to eight qualifying sets among the latest 20 for one exercise. At least three well-tracked full reps per set. Compare medians only with matching variation, recorded load and view. No additional frame storage. Eligibility and timing tests passed.

Movement Lab → Timing • Interactive local chart with median duration, within-set consistency and comparison context. Applying a compatible whole-second target clears the optional lowering target. SQLite filtering, bar selection on a narrow screen and practice navigation passed. Device validation pending.

Movement Lab • Choose Timing, set the full cycle and optional lowering phase, then preview three reps before starting the camera. Pause, scrub or restart the guide. Backgrounding pauses playback. 87 local Flutter tests passed and analysis clean, including squat and curl order and practice launch. Physical phone feedback and timing remain unverified.

Phase Lens • Added phase comparison logic and regression cases. Compare the last two splits with the preceding three-rep median on the same side. The 20% and 200 ms cutoffs are display heuristics. CI pending. No fatigue inference.

Phase Lens • Passive two-second camera readout when guides are on, tempo is off and coaching checks allow. In the rep timeline, jump to a sustained shift or pin a rep and compare lowering and lifting on the same side and variation. Bars share a duration scale. No new storage or voice interruptions. Corrected Dart formatting after first CI failure. Four local Dart logic checks passed. Widget tests and builds await CI, physical camera timing unverified.

Phase Lens validation • Formatting passed in CI. Corrected the remaining Flutter lint for the multiline eligibility guard and reran all four local checks successfully. Full CI results are tracked in GitHub Actions for this revision.

### Motion Studio • comparison engine

Implemented 41-point interpolation, pointwise quartiles, median recorded excursion and timing, angle gaps and context matching over up to 20 sets. Requires three complete same-side traces with minimum quality 0.80, no gaps over 300 ms, known camera view and explicit equipment. Five logic cases passed in a local Dart harness. Fractional elapsed time is not anatomical phase. Angular differences are descriptive only. Device accuracy unverified.

Motion Studio • Open from Home or Movement Lab. Select a qualifying set and matched reference, inspect an individual attempt, scrub or play synchronized angle curves and locate peak separation. Camera practice uses the selected set median, shows descriptive rep differences behind form and tempo cues, and offers an unsaved comparison after three matching reps. Stores the equipment label with normal reports. No video. Added UI and report compatibility tests. Physical phone validation pending.

Motion Studio validation • Initial engine CI passed on Android. Fixed the speed label analyzer finding in the UI integration. Standalone replay analysis clean. See docs/MOTION_STUDIO.md for interpretation, capture requirements, controls and device validation limits. Full revision checks run in Actions.

Motion Studio replay • Inspected a Flutter-rendered simulated comparison and replaced font-dependent line markers. Local harness passed five model tests, three widget tests and a rendering check including 320-pixel width, rotation and double text scale. CI covers report compatibility and the repository suite. No physical device results claimed.

Phase IV P01 • 19 focused tests passed and Dart analysis clean. Six projected angles per side, sampled phase and skeletal points share the set clock. Pose retention uses the existing per-workout replay opt-in and stops at 900 frames. Coach evidence is separate. No new inference calls or camera frames saved. Phone accuracy pending.

Phase IV P02 • Five focused tests and static analysis passed. History → Movement report → Form Investigator. Tap or scrub joints, compare bilateral peak times, inspect cue timestamps, highlight regions and open the corresponding exercise in Lab. No poses are reconstructed from old summaries.

Phase IV P03 / P08 • Passport scans up to 120 journal sets per exercise in 30, 90 or 365 days. Scrub median range or timing, see median absolute deviation, drill into prompts, compare matched attempts and explicitly export CSV. Practice summaries require a separate save and never count as workouts. Five focused tests passed, analysis clean. Physical controls unverified.

Phase IV P04 • Exercise Creator supports user-defined experimental single-axis repetitions or timed holds with a live preview, optional angle reference, editable copies and separate confirmed or manual logs. Four templates cover cable, band, unilateral and mobility practice. 37 tests passed including endpoint and tracking gap fixtures. These are not validated automatic exercise classes.

Phase IV P05 • Schedule planner or circuit copies by block, date and session. Per-set substitutions, roles, confirmed load and effort. Camera results reconcile by workout ID and plan index. Only matched exercise and confirmed external load inform optional working targets. Other conditions may differ. Six tests passed, analysis clean. No automatic load changes.

Phase IV P06 • Side view, selectable mesh isolation, rig overlay and 28-day unique training-day coloring from exercise roles. Tap search to discover matching exercises including stabilizers. Uses the bundled atlas. No force or engagement inferred from frequency. 13 tests passed with static analysis clean. Full exercise-specific 3D demonstrations remain open.

Phase IV P07 • Gym launch starts Focus with five-second ready check, set and goal context, haptics and voice controls. Hindi and Marathi technique corrections request supported local voices with English fallback. Setup and other announcements stay English. 13 focused tests passed including mocked channels. Physical TTS and interruption checks pending. No microphone access or commands.

Phase IV P08 • User-confirmed Passport PDF export includes only the selected group, with timing and range medians, spread, counts and explicit units. Six analytics tests passed including multi-page offsets. Analyzer clean. Device save and cancel paths await native validation.

Phase IV P09 • Camera-first dashboard with scalable shortcuts, interactive first-session anatomy, shared spacing, type, motion, input focus and warm light surfaces. 10 tests passed including 320–1024 widths, landscape and 2× text. Existing screens inherit the common system. Individual screen redesigns remain partial.

Phase IV P10 • Settings → Workout vault transfers selected journal exercises with reports and notes. File format v1 uses an independent random key per export. Restore checks version and integrity, previews missing sets, and rechecks inside the write transaction. Tests cover same-time duplicates, selective merge, wrong key, edited data, rollback and cancelling picker consent. Seven targeted tests and analysis passed. Plans, custom logs, practice, blocks and settings are excluded. Native file pickers still require device testing.

Phase IV P11 • 242 local Flutter tests passed. Clean analysis and formatting. During one host Dart run, 5,000 three-second frame queries over 900 synthetic frames took a median 40,662 µs by scan and 1,400 µs with the index. Two warmups, seven measured batches, matching checksums. This measures timeline lookup only. Stale camera completions are isolated, in-flight orientation changes discarded, mixed views excluded and eight missing poses trigger backoff. Physical latency, battery, memory and thermal testing pending.

Phase IV P06 follow-up • The exercise guide now opens a rotatable, zoomable 3D teaching model for all 16 built-in lifts. Play or scrub movement paths, inspect muscle roles or hold a plank. No engagement numbers or athlete samples are generated. Sixteen tests passed including mesh projection, joint direction and controls. These are illustrative paths. Equipment, exact contacts and grip rotation are omitted.

Phase IV P01 / P08 follow-up • Compare two compatible attempts at the same elapsed percentage, retaining distinct phases, timestamps and bilateral readings. Missing or incompatible samples cannot create a reference. 245 local Flutter tests passed, all 172 Dart files formatted and static analysis clean. Native workflow requested for this source revision.

Phase IV visual verification • Inspecting rendered screens revealed that the foot loft followed the shin through the squat. Articulated the display model at the ankle to keep standing feet level, preserve calf-raise motion and retain the lunge trailing foot. The creator form now reserves space for floating labels. All 246 local tests passed including pivot continuity on both sides, with clean analysis and formatting. See the mobile workflow for native checks.
