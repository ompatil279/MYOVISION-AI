# MYOVISION research · Phase 12

**Status** — Offline research candidate. No production model swap. All results below come from recorded Vicon movements. No generated training examples, labels from the app or test-set tuning were used.

## Evidence and data selection

- [Vakanski, Jun, Paul and Baker (2018)](https://doi.org/10.3390/data3010002) describe UI-PRMD, its 100 Hz marker recordings and Table 2 marker ordering. The [authors' site](https://www.idahofallshighered.org/vakanski/ui-prmd.html) releases the data under [PDDL 1.0](https://opendatacommons.org/licenses/pddl/1-0/). Fetch only the segmented Vicon position files from a [pinned mirror](https://github.com/jkaethee/UI-PRMD_Exercise_Model/tree/475c66aba07731adbe1c90a15462fd30be564593/Segmented%20Movements/Vicon/Positions). Exclude third-party source, pretrained weights and demographic metadata. The manifest records exact bytes by SHA-256. The host's Git blob hashes verify mirror integrity, not independent equivalence to the original archive.
- [MHEALTH](https://archive.ics.uci.edu/dataset/319/mhealth+dataset) is a CC BY 4.0 wearable dataset. Its sensor channels cannot supply camera landmarks. [REHAB24-6](https://zenodo.org/records/13305826) restricts use to noncommercial academic or nonprofit research. Neither dataset contributed to these weights.
- [Bai et al.](https://arxiv.org/abs/1803.01271) motivate comparing temporal convolution with recurrent models. [Vaswani et al.](https://arxiv.org/abs/1706.03762) motivate the attention comparison. [OpenCapBench](https://arxiv.org/abs/2406.09788) motivates evaluating biomechanics separately from recognition. No published accuracy was copied into the results.

## Reproduce on x86-64 Linux

Run from this directory with Python 3.12.16. Installation and initial download require internet. A cached data directory supports offline runs.

```bash
python3.12 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
python fetch.py data
python -m unittest -v test_pipeline
python run.py data runs/repeat01
python cross_validate.py data runs/repeat01/cv.json
python audit.py data runs/repeat01 > runs/repeat01/audit.json
python preview.py runs/repeat01 runs/repeat01/preview.png
```

Use a fresh run directory for every experiment. The checked-in ui-prmd-v1 bundle contains the manifest, architecture comparison, per-subject metrics, predictions in filtered manifest order, confusion matrices (true rows), validation curves, model and code hashes, normalization, tracking and knee coefficients, and both ONNX graphs. Repeat runs also write three local PyTorch checkpoints. Bump VERSION and archive a new bundle for changes to data, features or protocol. Do not overwrite the original results. Seed 1201, deterministic CPU kernels and one inference thread are used. Device and timing variation is expected.

## Protocol

Five correct segmented repetitions per subject for movements 01, 04, 05 and 07. Parse movement, person and episode from filenames. Reject duplicate recordings. The four labels follow the source taxonomy exactly. Use the first six people for training, 7–8 for validation and 9–10 for final testing (120/40/40 clips). Filter and resample within each clip. Never supply file names, subject IDs, labels, frame count or resistance to the classifier.

Extract paired shoulder, elbow, wrist midpoint, anterior pelvis, knee and ankle markers. Replace zero triplets or nonfinite samples within a recording by linear interpolation with endpoint extension. Reject more than 20% missing for a required marker. This preprocessing and duration normalization require a complete clip. Compute eight internal angles after exponential smoothing and three normalized bilateral distances. Resample to 48 time points and append first differences for 22 channels. Fit mean and standard deviation on training clips only.

Train each architecture for 25 epochs with AdamW, learning rate 0.003, batches of 24 and cross-entropy. Choose the epoch and architecture with lowest validation loss. The TCN has three convolutions with dilations 1, 2 and 4. The LSTM has 32 hidden units. The Transformer has one 4-head encoder block, learned positions and a 64-unit feed-forward layer. All use temporal mean pooling. Fit a new model and normalization for every exploratory cross-validation fold. Each fold holds out two participants and validates on the preceding pair cyclically. This follow-up reuses the pilot participants and supplies no independent external validation.

## Measured results

| Model | Pilot correct | Macro F1 | Five-fold correct | CPU median / p95, ms |
|---|---:|---:|---:|---:|
| TCN | 40/40 | 1.00 | 200/200 | 0.172 / 0.310 |
| LSTM | 40/40 | 1.00 | 200/200 | 0.126 / 0.308 |
| Transformer | 40/40 | 1.00 | 200/200 | 0.212 / 0.601 |

Only ten people contributed. The results cannot resolve accuracy differences between architectures. In the exploratory audit, nearest class centroids using eight angles from a single frame achieved 169/200 at onset and 189/200 at midpoint. The small closed set is easy to distinguish even without a sequence. There is no unknown class, transition, fatigue, incorrect execution or full workout stream in this experiment.

- Counting uses the known movement and 25° peak prominence on smoothed shoulder elevation or knee flexion, separated by at least 25 frames. The 40 single-rep test clips yielded 38 counts. Both misses were side lunges by subject 9, episodes 2 and 3. MAE was 0.05 reps per clip. A trivial constant one would be perfect on this design. Continuous-set counting still needs independent event annotations.
- Tracking predicts one marker step ahead (10 ms) using three previous displacements. A shared ridge fit excludes recordings with any required marker gaps. Mean Euclidean errors over 120,408 held-out landmark steps were 2.998 mm holding position, 0.125 mm using constant velocity and 0.012 mm using learned extrapolation. These values describe short-horizon predictability of smooth marker signals. They cannot establish image tracking precision or robust occlusion recovery.
- Knee-angle testing projects the same markers onto the lab XZ plane. Fit ridge regression with angle, squared angle and projected limb-to-torso ratios to the 3D internal angle using an anterior pelvis marker as a hip proxy. Choose smoothing on validation (alpha 1.0 won). Exclude frames with missing knee-chain markers. MAE over 20,388 test side-frames changed from 3.790° to 2.975°. This measures projection error against a geometric proxy. There is no independent clinical joint-angle reference or real camera in this comparison.
- The TCN had lowest validation loss. Static training-only QDQ calibration reduced its ONNX file from 57,484 to 21,504 bytes. Full and quantized graphs both classified all 40 pilot test clips correctly. CPU ONNX Runtime median / p95 was 0.030 / 0.136 ms for FP32 and 0.018 / 0.032 ms for INT8. Each timing uses 20 warmups and 300 single-clip trials on one fixed input. Feature extraction measured separately at 1.462 / 3.448 ms. No capture, phone pose inference, network, display or accelerator timing is included.

## App compatibility and release criteria

For an optional offline transfer check on a consented, local **legacy v2** copy of a MYOVISION journal, use `python inference.py /path/to/journal.db SET_ID REP_NUMBER`. It opens SQLite read-only, uses only the selected clip's XYZ samples and timestamps, rejects missing points and long gaps, and checks model and normalization hashes. It always picks one of four classes for accepted input. No app predictions are used as reference labels. Never commit journals or identifiable footage.

Keep the existing phone recognizer active until evaluation on unseen, consented phone recordings with independently annotated rep boundaries, synchronized joint references, multiple camera angles, devices, lighting conditions, exercise variants, unknown activities and transitions. Compare with the deployed rules on identical streams and profile latency, memory and thermal behavior on actual phones. Vicon and phone pose landmarks have different anatomical definitions, sampling rates and failure modes. This research cannot support medical conclusions.
