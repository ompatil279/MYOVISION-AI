# Phase III implementation and acceptance plan

## Baseline and integration

On 30 December 2026 main was af316c5. The development branch starts at f409a20 to retain Phase II. Tracking recovery a857b91 has common ancestor bb05162. The tracking library and its test at f409a20 match that ancestor byte for byte. Integrate the two files and recovery notes, then validate nonfinite inputs, incomplete tensors, bad crops and re-acquisition. Keep stock MoveNet and MediaPipe models, camera plugin, local vault and optional replay policy. No new hardware, services or accounts.

The Flutter client uses material_ui, camera, tflite_flutter and SQLite. Live owns capture and set state. ExerciseEngine owns counts, while performance windows are independent and must never be relabeled as individual valid reps. Journal owns encrypted preferences and transactional set writes. Exercise registry keys and old report fields remain stable.

## Work packages and acceptance gates

| Area | Delivery and evidence required |
| --- | --- |
| Design | Shared adaptive surfaces and selectors. Test small and large screens, contrast, both themes and motion preferences. |
| Dashboard | Give camera start first priority. Show only local records, configurable cards, practice and resume when eligible. Reopen saved preferences. |
| Live | Switch focus, anatomy and technical views without remounting capture. Keep pause and stop reachable. Verify state continuity and overlay settings. |
| Rep events | Store versioned derived fields at counter transitions. Handle partial reversals, side deduplication and gaps. Never invent phase splits or legacy measurements. |
| Timeline | Render the event stream, comparisons and available replay links. Test empty and partial-only sets. |
| Movement Lab | Use Live with practice-only feedback, no workout history or records. Test exit and repeat. |
| Personal baseline | Require enough high-confidence comparable history with matching variation, view and resistance. Return no baseline on missing context. |
| Recovery | Commit next routine position atomically with completed sets in encrypted storage. Restore paused at a set boundary. Verify interruption and duplicate handling. |
| Discovery | Extend existing equipment search with persistent favourites, recent activity, anatomy and exercise guidance. Verify empty states. |
| Programs | Build an editable calendar over the routine model. Verify substitutions, dates and plan versus completion without prescribing weight changes. |
| Analytics | Use compatible samples only. Expose observed range and timing with units, denominators and missing data. |
| Languages | Separate translated cues from device speech availability. Test English, Hindi and Marathi fallback without listening. |
| Onboarding | Offer optional first-set guidance and camera setup without identity or sensor dependencies. |
| Reliability | Run targeted regressions per change and full Flutter tests, static analysis, actual UI capture and Android package verification at release. Measure performance on devices separately. |

For every independent change inspect staged status, diff and tests, update DEVELOPMENT_STATUS.md and publish on the development branch only if the parent is unchanged. The status file records actual scope. Physical-device validation is separate from widget execution and synthetic inputs.
