# Tracking input recovery

The decoder rejects undersized landmark buffers, invalid crop geometry, invalid aspect ratios and out-of-range pose presence. Invalid individual coordinates are replaced with finite placeholders and zero confidence. Loss of torso visibility clears the previous pose and crop; the next worker frame can reacquire using the detector. This is not a guarantee of successful reacquisition or accurate rep counts.

Run `flutter test test/tracking_test.dart` and the full Flutter suite, formatting and analysis before integration. New synthetic cases cover truncated buffers, invalid geometry and presence, nonfinite landmarks and detector fallback. Physical Android and iOS tests must cover occlusion, lens switching and false counts after reacquisition. Muscle loading and fatigue remain movement-based estimates, not direct physiological measurements.

The branch diverged from main; reconcile with current main without overwriting newer features and verify the integrated revision before release. Prior CI run 52356843034 had successful Linux mobile and API jobs but a cancelled macOS job. New regression results are not yet established.
