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
