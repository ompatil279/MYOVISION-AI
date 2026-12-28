# Phase II engineering plan

Base af316c5. The existing camera stream runs MoveNet and MediaPipe locally. Live already handles light, stale observations, framing, repetition states, voice output and optional sampled pose replay. Keep these paths, the encrypted journal and the default-off recording policy.

1. Estimate the camera view from agreement between shoulders and pelvis. Require multiple consecutive observations, suppress uncertain results and give setup feedback without blocking ordinary single-side use.
2. Project a reference joint arc onto the current limb. Match phase, observed segment length and user-selected range, with adjustable opacity. Hide ambiguous estimates and keep the counter independent.
3. Compare saved pose clips on a common normalized timeline. Show elapsed time and side-specific angle estimates. Use only saved samples, retain missing data and expose depth uncertainty.
4. Test geometry, interruption, view stability, replay timing and narrow screens. Package only after verifying the branch. Camera accuracy, physical performance, speech and installation need separate device evidence.

Monocular validation should separate viewpoint, exercise and joint errors. [Kahl et al.](https://pubmed.ncbi.nlm.nih.gov/41805522/) compare pose frameworks against synchronized motion capture. This project has no such reference dataset. Thresholds are engineering choices, not benchmark results.

## Implemented architecture

The camera still sends only one frame at a time to the local worker. Cadence measures successful active worker calls with a monotonic clock. The next submission interval uses 1.12 times an exponentially weighted mean with smoothing weight 0.18 and bounds of 30–100 ms. This is backpressure on inference, not camera hardware rate selection. The existing 300 ms stale cutoff still interrupts assessment.

ViewCheck compares shoulder and pelvic lines in estimated camera space. For each pair, tilt is atan2 of absolute depth difference and the length of the projection into the image plane. Scores below 0.75, insufficient separation or disagreement above 20 degrees reject the estimate. Four matching classifications are required. Boundaries are 25 and 65 degrees. A gap above 500 ms resets the estimate. A frontal plane can include facing away. No intrinsic calibration is inferred.

GhostPainter shares the live mirror and screen transforms. It anchors a single segment to the current joint, chooses the bend direction by the projected cross product and scales its reference to the visible limb. The movement phase determines the endpoint. The slider modifies reference excursion only. Hidden points, near-straight ambiguous limbs, unsupported holds and completed excursions produce no guide.

TwinView offers same-exercise sets with retained poses. Compare loads two selected local reports on demand. PoseClip indexes frames by monotonic time, binary searches the nearest sample at each normalized playback fraction, and shows gaps over 350 ms. Span needs at least three angles and coverage of at least half the clip. A shared display profile makes anatomy proportions comparable. This is sampled model playback, not raw camera video.

Gear indexes existing movements for manual discovery. Ask provides six local answers, combining the registry and existing technique rules with a bounded history lookup. No network calls, model downloads, schema migrations or new permissions are required.

## Verification and compatibility

On 28 December 2026 the Linux Flutter test run passed 139 tests and Dart analysis reported no issues. Run the following from the repository root with dependencies installed.

```sh
dart analyze lib test
flutter test --no-pub -j 4 -r expanded
flutter test --no-pub test/capture_phase.dart
```

The last command is a separate explicit rendering check. It passed and writes six PNG screens and 61 replay frames under build/phase-ii. It uses the Flutter SDK fonts, an empty in-memory journal and labeled synthetic pose sequences with different durations. The demonstration joins real widget captures and 20 fps sampled playback. It contains no human workout footage. Test values are confined to test code.

Android debug packaging used the existing Phase 14 Android host and a freshly compiled Flutter debug payload with the original offline assets. Alignment, v2/v3 signatures, archive integrity, manifest and asset checks passed. The debug certificate matches the previous Coach build. No physical installation was tested. Existing iOS Runner settings include iOS 15 deployment and a camera usage description. No native changes were needed. Xcode signing and execution remain unverified.

The implemented paths require only a phone. Bodyweight discovery is available without gym equipment. No sensor peripherals, subscriptions, microphone or connection are required for these features. Device-level offline testing is pending.

## Outstanding work

- Camera and movement validation still requires consented, independently labeled examples across viewpoints, occlusion, devices, exercise variations and lighting. Report classification confusion, count errors, angle errors, false cues and abstentions separately. No participant accuracy is inferred from unit tests.
- Hardware acceleration selection, thermal response, peak memory, battery and processing performance need instrumented devices. Compare the old fixed submission interval with adaptive pacing on the same prerecorded input.
- No trained equipment detector, whole-body reference animation, bar path detector, external AI provider, free-form chat, voice commands, social collaboration, recording or highlight exporter was added. Broader readiness, per-rep scoring, anatomy, workout modes and program progression remain partial or pending.
