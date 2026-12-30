# Phase III engineering and validation report

30 December 2026 · Development build · See [acceptance plan](../PHASE_III_PLAN.md) and [change log](../DEVELOPMENT_STATUS.md).

Phase II f409a20 is the parent. The tracking decoder and tests were reconciled from a857b91. Main was left unchanged. No new model, subscription, external sensor or microphone dependency. Retain the existing on-device pose pipeline. Comparative model selection, clinical validation and field accuracy measurements remain open.

## Feature status

| Area | Implemented and exercised in software | Remaining or unverified |
| --- | --- | --- |
| Design | Adaptive training surfaces, responsive mode controls, dark and light layouts, large-text and reduced-motion cases | Device contrast, screen readers, complete shared transitions |
| Home | Custom order, hide modules, pinned lifts, recent groups, last results, scheduled day, routine continuation | Best counts can span different conditions. No cross-load quality rankings |
| Live | Camera layers select Focus, Anatomy and Technical without replacing the keyed preview. Heat opacity and latest rep details | Focus expands the preview. Edge-to-edge mode and a full in-camera timeline remain open. Sensor continuity unverified |
| Rep events | Versioned full and partial attempts, duration, tracking quality, side, cues, extrema, estimated phase splits | Timed holds remain holds. Cue issuance does not prove that speech played |
| Timeline | Tap bars, inspect cues, scrub angles, compare first and last full efforts, open retained clips | No reconstruction of old or lost attempts. No causal scoring of cue effectiveness |
| Movement Lab | Select drill and exercise, review guide and prior cue, practise three reps or ten seconds without a workout entry | Drill selection changes guidance. No independent drill classifiers or longitudinal practice archive |
| Personal references | Digital twin requires at least three comparable earlier sets for a median. Full attempts must share side and have quality at least 0.8 | View is inferred, resistance is user supplied. No individualized retraining or explicit matching by cadence |
| Recovery | Store the routine, targets, achieved counts and rest deadline with the completed set. Reopening and stale writes tested | Planned sets only. Later rest edits, interrupted reps and unsaved free sets are excluded |
| Discovery | Search by name or muscle, equipment, exact muscle roles, pins, last six distinct lifts, existing guide and camera launch | No comprehensive difficulty or goal taxonomy, automatic variation coverage or new full-body 3D demonstrations |
| Programs | Planner calendar, seven editable templates, copies for 1, 2, 4 or 8 weeks, move or remove individual dates, open today's draft | One scheduled session per date. No automatic completion reconciliation. Removing a date leaves saved history intact |
| Analysis | Sampled angle plot, per-attempt timing, ranges and previous session comparisons | No comprehensive program filter or matched cue outcome analysis |
| Coach | English, Hindi and Marathi correction text. Quiet mode spaces technique prompts by 12 seconds and omits praise | Speech and setup remain English. Voice rate, volume, language and commands are pending. Native translation review needed |
| First workout | Optional focus, equipment and experience choices feed an editable draft and practice route | Choices apply to the current draft. Framing and countdown need hardware checks |
| Reliability | Decoder checks, shared deadline logic, camera denial, rendering and journal regressions | No measured device latency, battery, thermal or memory claims |

## Reading the measurements

ExerciseEngine emits events from the same side-specific cycles used for counting. A return after a qualifying excursion may register a partial. Interruption resets the cycle. Event v1 stores elapsed milliseconds and derived angles, without pixels. Range is maximum minus minimum measured angle. The largest excursion defines the estimated turning point. Exercise direction determines the phase labels and pauses can inflate either duration. Sparse or poorly lit tracking can suppress the trace. New traces retain rounded angles spaced at least 80 ms apart plus an optional last point. The plot connects observations for readability. The slider selects samples only.

Comparable history requires exercise, view, variation, loading setup, resistance and matching recorded body mass where available. Bodyweight comparisons require mass. Timed holds use usable tracking observations instead of repetitions. A frequent personal movement never overrides the exercise rules. **Estimated Muscle Activation** is a movement-based visualization. It cannot establish electrical activity, muscle tension, precise force, injury risk or medical status.

Journal uses the existing vault for calendar, captions, plan recovery and derived reports. A transactional comparison of the stored checkpoint and expected exercise protects the set insert from duplicate submissions. Rest recovery uses wall-clock time, so a device clock change can change remaining rest. Clear sets removes the pending checkpoint. Calendar and settings remain separate preferences. The app requests no microphone permission in this APK. Optional network features still exist. Runtime traffic inspection is outstanding.

## Reproduction and regression evidence

Linux, Flutter 3.50.3, Dart 3.14.3. Run from the project root after restoring dependencies.

```sh
dart analyze lib test
flutter test --no-pub -j 4 -r expanded
flutter test --no-pub -r expanded test/capture_phase.dart
```

Analysis reported no issues. The initial expanded run had 156 passes and four layout failures. Moving appearance controls back to the top and allowing the caption field to expand fixed the regressions. The final suite passed all 160 tests. The separate rendering test also passed. Five layout cases included 320×568, 390×844 at 1.4×, 844×390, 1024×768 and 360×740 at 2× in both themes. Camera stubs, synthetic landmarks and a test vault exercise application logic. They do not establish native inference accuracy or production encryption behavior.

The capture harness renders ten PNG screens and 61 comparison frames in build/phase-iii. The silent 22.85-second demo uses nine rendered screens and the animated comparison. The angle chart and replay use labelled synthetic data. No phone footage or user workout was used.

## Phone acceptance checklist

- [ ] On clean Android and iOS installs, verify offline launch, deny and restore permission, switch lenses, test portrait and landscape, then interrupt with calls and backgrounding.
- [ ] Check skeleton and heat alignment, mirroring, poor lighting, crop, occlusion and reacquisition across supported exercises. Compare counts, partials, cue timing and angles to independent annotations. Include holds and left/right variations.
- [ ] Change display modes mid-rep. Confirm one inference stream, continuous counts, short cues, quiet mode, readable Devanagari and offline English voice or fallback.
- [ ] Kill the app during a set and during rest. Reboot, unlock the vault and resume. Expect a fresh tracking check, no restored half-rep and exactly one record per saved set.
- [ ] Verify practice leaves no history. Review replay consent, deletion, exported data, network traffic with optional sync off, platform vault and backups.
- [ ] Record device, OS, lighting and session length. Measure frame timing percentiles, camera-to-cue delay, memory, battery change and thermal throttling. Repeat under sustained load.
- [ ] On macOS restore the iOS dependencies, configure Runner signing in Xcode and run on an iPhone. Runner keeps deployment target 15.0 and NSCameraUsageDescription. No iOS build or signing was performed here.

## Android debug build receipt

MYOVISION-Phase-III-debug.apk · 184,500,061 bytes
SHA-256 `9e427a4f594466c9b1827d9c2d8c56f9bc6fdeb3493381b59c3258441fe1b594`

The Flutter debug assembly was built from application revision 694aad0. This package reuses the existing Phase II Android host (SHA-256 `0af6b2aede31ab6c64bec2f12c15ff3d3c3a569fdce45acfc70fa6db00dedf4b`) with its Flutter asset entries replaced from the new assembly. The native project was not rebuilt through Gradle. The archive was realigned and signed with a new debug certificate. It cannot update the Phase II APK in place. Use a clean test device or emulator. Uninstalling can erase history. No installation, launch or release signing was tested.

```sh
zipalign -c -P 16 4 "$APK"
python scripts/verify_apk.py "$APK"
python scripts/verify_debug_payload.py "$APK" "$PHASE_II_APK" build/android-out
```

Verified v2/v3 signatures, archive integrity, camera and network permission allowlist, disabled backup and cleartext, bundled anatomy and both model files. The additional check compared all 183 ZIP names, each non-signature entry against its source and the changed kernel. The original Phase II APK failed the new-kernel comparison as expected. Run these checks against the exact build output. A fresh compilation can differ in debug paths.
