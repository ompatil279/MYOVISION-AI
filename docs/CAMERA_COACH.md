# MYOVISION AI • Camera coaching

Test build, 18 December 2026. Read [verification and limits](CAMERA_TESTS.md) before use. No external electronics, sign-in or server are required. A phone camera cannot verify resistance, effort or muscle activity. Tracking works with no body measurements. For an estimated demand map, open **Body & resistance** before starting and specify a supported setup. Do not add resistance just to obtain a display.

## First set

1. Open Library and select the movement for a diagram of the tracked joint. Use the play icon for manual tracking. Auto mode waits for a full cycle or a steady plank. Select the exercise yourself if the match is unclear.
2. Set the phone on a stable surface. Use one person, even light and a clear view including feet and hands. Verify left and right. For optional calibration, stand naturally with arms down for 15 accepted frames. Do not move the phone after calibration. Recheck alignment after a lens change.
3. Open the layers icon. Choose skeleton, estimated muscle regions and visual cues independently. The speaker controls speech separately. Set a goal to save automatically and begin rest. The number counts full reps or seconds for a plank. Off keeps manual saving. Use the movement variation menu for alternating, paused or partial sets.
4. Start and move within a comfortable range. Arrows show observed motion. Rings identify joints involved in a cue. The projected joint angle may differ from the true 3D angle. The live form number is an experimental stability score. The historical form percentage instead counts tracked time without technique flags.
5. Save and open Movement report for findings, range, timing and replay when enough data exists. Adjust rest from 30 to 120 seconds. Stop if pain, discomfort or dizziness occurs. Seek care if symptoms persist. Do not push through symptoms for a score.

## What runs locally

The worker samples the phone camera in upright padded coordinates. MoveNet locates a crop and MediaPipe Pose Lite supplies 33 image and world landmarks through TFLite. Smoothing and visibility checks feed independent left and right state machines. These are rules, not a trained 16-class classifier. The overlay and skeleton share the same aspect and mirror transform. Frames older than 300 ms at inference completion are discarded. A stalled stream clears the active overlay after 550 ms. The app never needs video files to coach. Saved sets can contain derived joint coordinates. See [storage and sync](TECHNICAL.md).

The existing two-model pipeline supplies both the crop and detailed foot and hand landmarks without shipping another runtime. The bundled notices remain intact. The research ONNX models cover different activities. OpenCV, extra runtimes and hardware delegates were not added without a measured advantage. CPU, GPU and neural accelerator comparisons on phones, license review for redistribution and energy tradeoffs remain open.

## Movement definitions

Numbers below are projected internal angles in degrees used to recognise a cycle, never a prescription. Return to the first endpoint for a full count. One visible side needs shoulder and hip plus the indicated chain. Elbow includes wrist, knee includes ankle. Floor support also requires elbow, wrist, knee and ankle. Calf raises require a visible heel and toe. Hip hinges require knee, ankle and wrist. Automatic stride discrimination needs both hips and ankles.

| Exercise | View | Joint and endpoints | Outward and return | Key check |
|---|---|---|---|---|
| Squat | Side | Knee 155 → 112 | Down and stand | Shoulder descent and stance |
| Lunge | Side | Knee 150 → 115 | Down and rise | Forward split stance |
| Push-up | Side | Elbow 150 → 105 | Lower and press | Horizontal line, wrists below shoulders |
| Pull-up | Front | Elbow 150 → 95 | Pull and lower | Shoulder rises relative to hand |
| Bench press | Side | Elbow 150 → 105 | Lower and press | Supine-like trunk, wrists above shoulders |
| Deadlift | Side | Hip 156 → 115 | Hinge and stand | Trunk inclination with limited knee bend |
| Biceps and hammer curls | Diagonal | Elbow 148 → 80 | Curl and lower | Upper arm drift, grip landmarks |
| Overhead triceps extension | Side | Elbow 150 → 85 | Bend and extend | Elbow above shoulder, limited torso travel |
| Shoulder press | Front | Elbow 100 → 152 | Press and lower | Hands rise more than trunk |
| Lateral raise | Front | Shoulder 28 → 76 | Raise and lower | Arms extended, sideways reach |
| Bent-over row | Side | Elbow 148 → 96 | Row and lower | Hand travel with steady inclined torso |
| Plank | Side | Timed | Hold | Visible support and hip alignment |
| Seated leg extension | Side | Knee 108 → 153 | Extend and lower | Thigh approximately level |
| Prone leg curl | Side | Knee 155 → 108 | Curl and lower | Ankle rises with thigh in line |
| Calf raise | Side | Ankle 101 → 117 | Rise and lower | Heel rises, toe remains near start |

The registry in lib/vision/motion.dart, role table in loading.dart, stability profiles and pathTip in coach.dart are authoritative. Counting requires visibility ≥0.45, two observations at each endpoint and a cycle of at least 300 ms. Auto confirmation needs a match score ≥0.71. It is a heuristic, not a calibrated probability. A selected exercise can record a partial after at least two samples at ≥35% of target excursion, a return without sustained target completion, two home samples and high-quality tracking. Missing data never creates a partial. Bilateral events within 380 ms merge. Unfinished movements at stop are discarded. Very fast alternating reps may merge. Shortened range mode suppresses the range cue but retains the same count thresholds.

## Biomechanical interpretation

Movement angle comes from the dot product of adjacent projected segments. Tempo and velocity use sample timestamps. Stability compares local trajectory, trunk orientation, oscillations and eligible frontal differences. Body proportions, height calibration and earlier per-side excursions inform specific metrics. The coach requires recognition ≥0.78, adequate light and landmarks ≥0.80. A repeated deviation can produce one cue, followed by a 6.5 s cooldown. A sustained clear window can trigger encouragement only while the original indicator is assessable.

**Estimated Muscle Activation** shows a relative movement-demand proxy. The model gates on setup, visibility, posture, phase, normalized excursion rate and frame continuity. It uses the projected horizontal wrist offset for paired dumbbells, segment orientation for legs and body-weight geometry for supported patterns. Optional external moment is half the combined dumbbell mass times 9.81 times calibrated horizontal offset in metres. This omits acceleration, contact forces and internal muscle leverage. Machine and band resistance are unknown. Seated extensions and prone curls estimate only unresisted movement. Their shank angle proxy omits machine mechanics. Calf movement uses projected ankle-to-toe leverage, without force-plate data.

Role-weighted demand d maps to 100 × (1 − exp(−d)). The primary, secondary and stabiliser factors 1, 0.6 and 0.3 are display heuristics. Grey means unassessed, blue below 30, green 30–49, yellow 50–69 and orange 70–100. The camera uses tapered segment regions, combining overlapping groups by maximum. These are approximate regions, not anatomical segmentation. The interactive atlas provides more detail. Shared scores use the larger visible estimate. Separate main and elbow values require bilateral calibrated dumbbell moments above 1 N·m combined for one continuous second. No colour proves physiological activation, muscle tension, injury, EMG or a safe load.

## Builds

Use the pinned Flutter 3.50.3 SDK and locked packages. From the checkout run bash scripts/check.sh android with JDK 21 and SDK 36. For iOS 15+ use macOS with Xcode, run bash scripts/check.sh simulator or bash scripts/check.sh device, then sign Runner in ios/Runner.xcworkspace with your own team. The device script compiles without signing. The local Android test package uses the unchanged native host described in the report. A clean build will have a different digest and may have a different signer.

## References and limits

[ACE bent-over row](https://www.acefitness.org/resources/everyone/exercise-library/12/bent-over-row/) provides movement context. [NHS exercise guidance](https://www.cpft.nhs.uk/download.cfm?doc=docm93jijm4n5166.pdf&ver=6961) informs symptom precautions. Neither source validates the numeric thresholds. See [experimental model history](VALIDATION.md) for prior work.

## Solo workout controls

Open the layers icon before the set. These choices last for the current workout.

* **Start delay** defaults to Immediate. Choose 3, 5 or 10 seconds, then tap Start or Resume. Auto mode waits for full framing. Manual mode checks visibility and the selected movement posture on either side. Losing the view, a long gap, a camera rotation or poor light resets the countdown. Cancel keeps the set paused. The delay contributes no workout time.
* **Spoken goal milestones** uses the existing speaker switch. With an automatic goal set, the coach can announce halfway, and for goals of at least ten, two reps or five plank seconds remaining. Short goals may have overlapping milestones. Only one message is played at a time. Low confidence, technique issues and a 4.5-second spacing rule can suppress announcements. Missed cues are discarded.
* **Rest adjustments** subtract 15 seconds or add 30 seconds to this break. The next break uses the selected preset. A foreground haptic and optional voice cue mark expiry. Returning to the app after expiry can trigger the cue then. No background notification permission or automatic camera restart is required.

Design references include [Apple camera timers](https://support.apple.com/en-ie/guide/iphone/iph3dc593597/ios), [workout voice feedback](https://support.apple.com/en-euro/guide/watch/apdd16e8761a/watchos) and [Hevy timer preferences](https://www.hevyapp.com/features/workout-settings/). The visibility gates and cue timing are MYOVISION design choices.

## Routines and workout review

Open **Home → My routine**. Add an exercise and enter your own target in full reps or plank seconds. Tap a row to edit it. The row menu duplicates, moves or removes a set. Save keeps one reusable routine in encrypted local settings. Remove every row and save to clear it. Clearing history leaves the routine intact.

**Repeat a training day** copies all eligible sets on the selected local calendar date, including multiple workouts that day. The draft uses recorded results in chronological order. It ignores zero values and results beyond 999. Days with more than 60 eligible sets cannot be copied. Review the draft before saving. It does not restore weight, camera alignment or equipment. The copy is a convenience, not a recommendation to repeat a load.

**Start routine** saves the draft and opens the first exercise. Check Body & resistance before each set. The exercise and target are locked to the plan. Reaching a target saves automatically. Saving early advances to rest with the actual count. Choose Next set when ready and press Start after repositioning. The last screen compares actual results with your targets. Finishing early preserves sets already saved. Reopening a routine starts at its first set.

**History** includes exercise filters, 7-, 30- and 90-day windows, chronological sorting, filtered totals and more sets in batches of 20. The note icon opens a private journal entry for any set with an existing report. Rate effort from 1 to 10 or leave it blank. Select the same number again to clear. Notes and self-ratings stay in the encrypted report. They are excluded from CSV and optional cloud totals. The camera does not infer effort.

**Weekly review** compares local Monday–Sunday periods. During a partial week it compares through the same weekday, including the entire comparison day. Expand a day for reports. Best sets use full rep counts or plank seconds across saved history. Equipment, loads, range and technique may differ. Ties show the earliest result.
