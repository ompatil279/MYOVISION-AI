# Phase 5 of 14 · Relative muscle demand

This offline model uses exercise anatomy and simplified rigid-body geometry to describe changes in demand within a set. A camera cannot directly measure muscle tension, electrical activation, internal tissue stress or muscle damage. The app does not diagnose injury, infer fatigue or estimate maximum safe loads.

## Using the model

Open Body & resistance from Profile or the ruler before starting a set. Check the saved defaults before every new exercise. Choose the setup that matches the movement.

| Setup | Supported estimates |
|---|---|
| Unspecified, bands, machines | Muscle roles only. The app lacks a reliable line of action and resistance curve. |
| Two equal dumbbells | Enter combined kg for curls, hammer curls, presses, lateral raises or overhead triceps extensions. Squats, lunges and deadlifts also require body weight. |
| Body weight only | Enter body weight and leave resistance empty or zero. Use standard floor push-ups, planks, unassisted pull-ups, squats or lunges. |
| Added free weight | Enter body weight and total added kg for squats, lunges, deadlifts or weighted pull-ups. |

For arm moments, confirm a level camera with fixed distance and both weights moving parallel to the image. Enter height and finish standing calibration. Alignment confirmation expires after a set, a lens change or orientation change. Use manual exercise selection if the exercise is uncertain. Check the score during a set and open the movement report from History for the phases and chart. The chart shows up to 180 loaded samples at most ten per second. Gaps are omitted. The report stores summaries locally without saving video.

## Scope of the model

The [OpenSim workflow](https://opensimconfluence.atlassian.net/wiki/spaces/OpenSim/pages/53088203) uses kinematics and external forces in inverse dynamics. [Static optimization](https://opensimconfluence.atlassian.net/wiki/spaces/OpenSim/pages/53089619) adds assumptions to apportion the resulting demand across muscles. The [Arm26 model](https://github.com/opensim-org/opensim-models/blob/master/Models/Arm26/arm26.osim) is a useful reference for elbow and shoulder actuators. The [Rajagopal model](https://pmc.ncbi.nlm.nih.gov/articles/PMC9626388/) uses detailed lower-limb muscles and simplified upper-body torque actuators. Neither reference supplies individual forces for a phone user. No OpenSim runtime, force-plate measurements or static optimization results are embedded in the app.

The registry in lib/vision/loading.dart assigns primary, secondary and stabilising roles. Groups can share a driver and score. These assignments describe typical execution and cannot resolve co-contraction or distinguish individual muscle contributions. Role weights 1.0, 0.60 and 0.30 and the display references below are transparent engineering choices. No fitted physiological scale is implied.

- For each visible side, demand index = 100 × (1 − exp(−role weight × driver)). A 100 score is the display ceiling. Scores are neither activation percentages nor comparable across exercises. The higher available side supplies each instantaneous score. Means are weighted by accepted elapsed time.
- Arm drivers use per-hand kg divided by 5 kg times the horizontal wrist offset divided by projected segment length. The pivot is the elbow for curls and extensions, the shoulder for raises and presses. Press triceps use the elbow separately. Grip and trunk bracing use lower-specificity proxies. A zero gravity lever arm can give zero external demand while muscles remain active.
- Lower-body drivers combine total mass relative to 70 kg with flexion and projected trunk or shin inclination. The direction of this choice follows [squat moment research](https://doi.org/10.1016/j.ptsp.2025.03.008). The coefficients are provisional. The app does not infer foot force distribution. Pull-ups use elbow position and suspended mass. Planks use projected body span. Push-ups use an interpolated static support fraction and elbow progress. These are descriptive heuristics.
- Movement phase comes from changes in exercise-specific angle progress. The same position can have the same gravity moment in either direction. No arbitrary eccentric discount is applied. A hold can still contribute. Time under load counts visible, eligible intervals and excludes the first 6% of movement from home except for presses, push-ups, pull-ups and planks. It is an exposure proxy, not a contraction timer. A missing pose, side change, pause or gap above 350 ms breaks integration. Automatic selection can replay up to 12 seconds or 360 frames from memory. Changing a confirmed exercise resets loading history.
- Required landmark confidence is at least 0.60. Under 0.3 seconds of eligible samples suppresses set scores. Confidence is qualitative. Moderate is reserved for manually selected primary arm groups with mean quality at least 0.80 and confirmed calibrated geometry. All other available scores are low confidence.
- The only dimensional joint output is the magnitude of the projected gravitational moment of a dumbbell, in N·m = combined kg / 2 × 9.81 × horizontal wrist offset in metres. It requires landmark quality at least 0.75. It excludes segment weight, inertia, contact forces and all internal loading. Bilateral comparisons require at least one second of simultaneous valid observations and summed mean moment above 1 N·m. The signed difference is 100 × (L − R)/(L + R). A difference can reflect viewpoint or intentionally alternating motion. No lower-limb joint moments are inferred.

## Validation and remaining uncertainty

The reference fixtures in test/loading_test.dart run with flutter test. They check calculations, missing inputs, side matching, replay, time gaps, equipment selection, report rendering and all eleven exercise profiles.

| Reference | Result | Interpretation |
|---|---|---|
| [University of New Mexico external torque example](https://www.unm.edu/~lkravitz/Extras2/Bio3aab.pdf) | 1.5 kg at 0.35 m gives 5.15025 N·m against 5.15 N·m | Reproduced through synthetic calibrated coordinates. Checks the lever equation only. |
| [Suprak et al.](https://pubmed.ncbi.nlm.nih.gov/20179649/) and [published review table](https://bretcontreras.com/wp-content/uploads/The-Biomechanics-of-the-Push-up-Implications-for-Resistance-Training-Programs.pdf) | 69% at the top and 75% at the bottom | Calibration anchors for standard push-ups. 170° and 90° are assumed interpolation endpoints. |
| [Ebben et al., Table 1](https://olimpictraining.com/wp-content/uploads/2020/04/kinetic_analysis_of_several_variations_of_push_ups.31-2.pdf) | Regular push-up peak coefficient 0.64 ± 0.04, versus the model's 0.75 bottom anchor | 11 percentage points apart. Protocols differ. This discrepancy limits transfer to dynamic motion. |

No independent human measurements validate the muscle indices or time under load. A future validation should synchronise phone frames, measured loads, motion capture and force plates, compare external moments against appropriate instrumented references, and assess phase ordering and temporal trends against held-out musculoskeletal simulations. EMG can provide separate timing evidence and cannot directly establish muscle force. Report errors and withheld-frame rates separately for each movement, device and view.
