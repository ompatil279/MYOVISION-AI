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
