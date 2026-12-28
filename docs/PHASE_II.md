# Phase II engineering plan

Base af316c5. The existing camera stream runs MoveNet and MediaPipe locally. Live already handles light, stale observations, framing, repetition states, voice output and optional sampled pose replay. Keep these paths, the encrypted journal and the default-off recording policy.

1. Estimate the camera view from agreement between shoulders and pelvis. Require multiple consecutive observations, suppress uncertain results and give setup feedback without blocking ordinary single-side use.
2. Project a reference joint arc onto the current limb. Match phase, observed segment length and user-selected range, with adjustable opacity. Hide ambiguous estimates and keep the counter independent.
3. Compare saved pose clips on a common normalized timeline. Show elapsed time and side-specific angle estimates. Use only saved samples, retain missing data and expose depth uncertainty.
4. Test geometry, interruption, view stability, replay timing and narrow screens. Package only after verifying the branch. Camera accuracy, physical performance, speech and installation need separate device evidence.

Monocular validation should separate viewpoint, exercise and joint errors. [Kahl et al.](https://pubmed.ncbi.nlm.nih.gov/41805522/) compare pose frameworks against synchronized motion capture. This project has no such reference dataset. Thresholds are engineering choices, not benchmark results.
