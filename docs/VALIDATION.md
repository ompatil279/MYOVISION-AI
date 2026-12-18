# MYOVISION AI • Model validation
18 December 2026 • Research and engineering evidence

## What changed in the app

A side-on camera can put the entire width of a squat stance along its depth axis. The previous rules could mistake that width for stepping forward. In a replay of 50 deep squats they selected lunge 38 times, squat five times and abstained seven times. The new stance test projects the ankle difference onto the direction perpendicular to the horizontal hip axis. It uses the original 0.34 m and 0.42 m depth cutoffs as provisional forward-distance thresholds. With a gap between those thresholds, missing hips or ankles, or a projected pelvis width below 0.08 m it withholds this automatic decision. The manual mode remains available.

### Replaying the app rules

Run the [research setup](../research/README.md) and restore Flutter packages. From research, run `python squat_transfer.py data`. The Python loader verifies the pinned UI-PRMD records. Dart imports the shipping feature and recognition code. We used all 50 single deep squats from ten people. Every fourth 100 Hz marker frame was used, with no endpoint padding. The twelve markers or marker midpoints were mapped to the tracked shoulder, elbow, wrist, hip, knee and ankle slots. Orthographic lab XZ, diagonal and YZ projections simulate view changes. Visible marker quality and lighting are assumed ideal. Missing marker values use the research loader's interpolation. Images, tracking noise and actual occlusion are absent.

| View | Squat identified before | Identified after | Identified and counted once after | Manual count MAE | Projected knee MAE |
|---|---:|---:|---:|---:|---:|
| Side | 5/50 | 49/50 | 49/50 | 0.02 reps | 3.40° |
| 45° from side | 30/50 | 50/50 | 47/50 | 0.06 reps | 14.72° |
| Front | 18/50 | 41/50 | 41/50 | 0.18 reps | 22.02° |

[Before](evidence/squat-before.jsonl) and [after](evidence/squat-after.jsonl) contain per-view counts and denominators. For the baseline, run the same protocol using motion.dart from commit 3fe8af1. The automatic output is the final selected class. Manual MAE averages absolute deviation from one repetition when the class is supplied. Knee error compares the app's 2D internal angle to a NumPy 3D marker angle, with pelvis markers as hip proxies. Valid side-frame counts were 6,852, 6,778 and 6,850. Invalid or degenerate samples were excluded.

These are regression results on the same clips used to diagnose the bug. The nominal test subset in the evidence is no longer independent for the rule change. The three views reuse each movement. There are no forward-lunge negatives here, so these results cannot establish specificity, continuous counting performance or live accuracy. Do not tune remaining thresholds to make these clips pass. Prefer a side view for squat knee angles and choose the exercise manually if tracking is uncertain.

## Offline pose smoke test

Linux x86-64, Python 3.12, ai-edge-litert 2.5.0, NumPy 2.5.5, Pillow 13.0.0, two inference threads. Run `python scripts/pose_smoke.py` from the repository root after restoring the pinned Flutter dependencies to the default cache. It uses a local annotated runner screenshot from tflite_flutter 0.12.1. The image already contains skeleton lines. Both packaged TFLite graphs executed with networking disabled. Presence exceeded 0.55 at original, 25% and 165% intensity and ±20° in-plane roll. A black image was rejected. The script checks output dimensions and finite coordinates, without a landmark ground truth.

After ten warmups, 100 first-frame passes of the same crop had median 20.68 ms and p95 26.54 ms. Linux reported 88,460 KiB peak RSS for the whole Python process. This includes Python and array overhead. It omits smartphone capture, rendering, thermal throttling and UI. No phone FPS, memory budget or battery life follows from this measurement.

## Research reproducibility

The [research protocol and references](../research/README.md) specify UI-PRMD provenance, PDDL terms, hashes and exact commands. A fresh run used 200 movement clips and ten people. The four source classes were deep squat, side lunge, sit to stand and shoulder abduction. Participants 1–6 trained the models, 7–8 were used for validation and 9–10 for testing. The TCN, LSTM and Transformer each classified 40/40 test clips and 200/200 pooled five-fold clips. A single midpoint frame classified 189/200 with nearest centroids. The full and INT8 ONNX graphs, input normalization, data manifest and single-frame audit reproduced byte for byte.

These presegmented four-class results are separate from the ten-class phone rules. The known-class peak counter returned 38 counts for 40 one-rep clips, missing two side lunges. A constant prediction of one would be perfect on this task. A lab projection correction reduced knee proxy MAE from 3.790° to 2.975° on 20,388 held-out side-frames. Neither the correction nor the experimental classifier replaces the app pipeline.

## Validation still required

Collect consented unseen multi-rep and rest sequences with independent labels across devices, camera positions and lighting. Include transitions, unknown activities, both curl grips and genuine forward lunges. Report precision, recall, abstentions, count MAE, per-event timing and plank duration error by person and view. Compare joint measurements against synchronized references. Validate load, stability and fatigue indicators separately. None measures muscle activation, tissue damage, physiological fatigue or injury risk.
