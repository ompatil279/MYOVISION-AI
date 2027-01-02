# Phase IV • Movement intelligence

## Baseline and boundaries

Reviewed main 85bfdcc978d7c423441d8c2109d5db307a8af27c. Camera Intelligence, Premium Coach and tracking recovery were 64, 44 and 77 commits behind with no unique commits. Work proceeds on feat/phase-iv-movement-intelligence. Read DEVELOPMENT_STATUS.md, docs/PHASE_III.md, docs/MOTION_STUDIO.md and existing UI, model, data and regression sources.

Live uses one camera, on-device pose inference, view and quality gates, coaching rules, phase and tempo feedback. Motion Studio compares a single normalized angle. HeatTape optionally retains sampled poses, without feet or detailed evidence. The encrypted journal holds versioned reports. Movement Lab does not save practice as workouts. Planner handles routines, circuits, a single calendar plan per date and checkpoint recovery. The 3D atlas already supports rotation, zoom and named regions. Device validation, transferable backups and open-ended exercise recognition remain limitations.

## Architecture and acceptance gates

| Stage | Deliverable and acceptance |
|---|---|
| P01 | Subscribe to existing pose results only. Version and bound optional samples, retain both sides, synchronize phase, skeleton and angle charts, suppress gaps and incompatible comparisons. |
| P02 | Capture actual coach evidence with set-relative time and joints. Navigate from an event to the corresponding trace without inventing legacy evidence. |
| P03 | Group history by exercise and matched conditions. Show longitudinal coverage, spread, observed differences, cue history, reference and guided practice. Keep practice distinct. |
| P04 | Separate experimental angle calibration and timed holds from built-in and manual logging. Save editable definitions and notes locally. Test coverage of cable, band, unilateral and mobility templates. |
| P05 | Persist blocks, days, sessions, structured sets and substitutions. Compare planned targets with logged results. Exertion-driven edits require confirmation. |
| P06 | Reuse local atlas geometry. Distinguish educational roles, frequency, observed phase and estimated demand. Test isolation and layer controls. |
| P07 | Keep camera primary. Preserve clear-view checks, pauses, voice, priority cues and manual alternatives. No microphone without consent and local support. |
| P08 | Filter actual reports, compare matched sets and drill down. Confirm exports, avoid hidden telemetry. |
| P09 | Shared accessible components and themes, narrow and wide layouts, reduced motion, real empty states. |
| P10 | Use established authenticated encryption, independent keys, bounded validation, selection and duplicate-safe transactional restore. No silent export or overwrite. |
| P11–12 | Benchmark local processing with repeatable inputs, bound CPU and storage, avoid additional camera streams. Run analysis, regression suite and native CI. Document gaps separately from device results. |

## Release discipline

Format and inspect each focused change, run relevant checks and push with a branch-head lease. Intermediate locally tested commits may skip redundant native builds. Final branch CI must run. Use no fabricated sensor measurements, no injury predictions and no hidden recording. Preserve main. See DEVELOPMENT_STATUS.md for actual progress.
