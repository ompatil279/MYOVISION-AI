# Movement stability · experimental v1

Use a stationary phone. Frame the working side, including hand and foot. Choose a side view for floor exercises and a frontal view for paired raises. The live value describes recent movement. History averages scored time only. Orange rings indicate checks at or above 30% of their penalty range. Inspect the movement before interpreting a flag. Deliberate tempo changes or different techniques can trigger the same signals.

## Reading the number

Each available check has a relative weight. Divide its weight by the sum of available weights, multiply by 100 and then by severity to get points lost. Severity is the excess over the dead band divided by the ramp width, clipped to 0–1. Subtract all losses from 100. The report averages each contribution by elapsed scored milliseconds with zero contribution while unavailable. Rounding can affect displayed totals. Scores with different coverage are not interchangeable. A perfect result only means no thresholds were crossed on the available checks.

| Check | Weight | Dead band | Ramp width |
|---|---:|---|---|
| Primary angle reversals after 6° hysteresis | 18 | 2 per window, 0 for planks | 3 turns |
| Upper quartile of absolute angular velocity changes | 15 | 65°/s, 28°/s for planks | 110°/s |
| Horizontal path span relative to anchor | 20 | lane | 0.35 torso lengths |
| Trunk angle span or floor hip bend span | 14 | tilt | 22° |
| Median absolute trunk inclination or floor hip bend | 18 | tilt | 25° |
| Hip displacement span relative to support | 12 | lane + 0.06 | 0.42 torso lengths |
| Median paired angle difference | 16 | 15° | 30° |
| Rep duration coefficient of variation | 10 | 10% | 25 percentage points |

| Exercise | Path | Lane in projected torso lengths | Tilt in degrees | Paired |
|---|---|---:|---:|---|
| Biceps and hammer curls | Elbow relative to shoulder | .10 | 10 | No |
| Triceps extension | Elbow relative to shoulder | .13 | 12 | No |
| Squat | Knee relative to ankle | .16 | 12 | Yes |
| Lunge | Knee relative to ankle | .22 | 16 | No |
| Deadlift | Wrist relative to ankle | .22 | 14 | Yes |
| Shoulder press | Wrist relative to shoulder | .24 | 12 | Yes |
| Pull-up | Shoulder relative to hip | .14 | 14 | Yes |
| Lateral raise | Shoulder relative to hip | .12 | 10 | Yes |
| Push-up | Shoulder relative to wrist | .20 | 14 | No |
| Plank | Hip relative to wrist | .08 | 9 | No |

A wide projected shoulder and hip separation is a rough frontal-view check. Paired checks require this view and both sides throughout the window. For nonfrontal squats and lunges, knee advance is expected. Use the median absolute deviation from linear interpolation two samples either side, half the lane dead band and a 0.20 ramp. Omit lower-body trunk penalties outside frontal views. Hip drift uses the visible ankle in frontal views or wrist on floor and hanging movements. It describes motion relative to support, without estimating ground forces, pressure or actual balance. Timing needs three rep endpoints and uses up to six intervals.

## Reliability and validation

The rolling window retains 1.25 seconds, samples at least 75 ms apart and requires nine samples spanning at least 850 ms. Reject exposure outside 48–222, primary landmark confidence below .72, torso length below .09 of the padded frame, jumps above 60°, gaps above 180 ms and incompatible poses. Keep one working side per uninterrupted window. Use three-sample median angles and trim one extreme from each end of spans. Exclude dynamic windows with less than 10° excursion. Require at least three checks. Pauses clear live evidence. A new exercise or set clears totals.

These filters reduce sensitivity to isolated outliers and camera translation. Persistent tracking error, changes in perspective and low sampling rates can mimic or hide movement. Fast shaking can be missed. Speed variation is a heuristic for smoothness, sensitive to cadence. Checks can be correlated. The model cannot identify intent, assess physiological muscle stability, diagnose conditions or establish injury risk.

Synthetic regression tests verify arithmetic and response to controlled perturbations. There is no validated clinical threshold or calibrated composite here. For validation, collect synchronized phone and reference motion capture across exercise, camera, lighting and participant groups. Annotate technique variations and intended tempo independently. Compare angle, trajectory and timing errors with the reference, measure false flags on repeated clean trials and tracking failures, and evaluate score agreement and repeatability on held-out participants before setting cutoffs. Validate any balance interpretation separately with force plates.

[Mobile movement screening review](https://pubmed.ncbi.nlm.nih.gov/40416048/) and [movement smoothness methodology](https://doi.org/10.1186/s12984-015-0090-9) inform these limitations. Neither validates this weighting scheme.
