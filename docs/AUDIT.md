# MYOVISION AI • Engineering audit
18 December 2026 • Phase 14

**Decision — controlled device testing only.** The application has working local analysis, a persisted journal and an optional single-owner encrypted totals copy. Physical-device acceptance, external validation and distribution signing remain open.

[Mobile source b496d46](https://github.com/ompatil279/MYOVISION-AI/tree/b496d463e8bd68430e71b2940faedd770b912aa9) · [Build run 17](https://github.com/ompatil279/MYOVISION-AI/actions/runs/50278596067) · [Model validation](VALIDATION.md) · [Hardware acceptance](DEVICE-QA.md)

## Verified Android package

`MYOVISION-Phase14-debug.apk` • 188,686,070 bytes • package ai.myovision.myovision • Android debug certificate • APK Signature Scheme v2 verified

SHA-256 `a78e539ff3c6cce32c748c315edeb85b0acd0119c7dd9ba78df4764562fc017b`

The archive passed CRC checks. Both TFLite files and the GLB matched the checked-out assets byte for byte. The merged manifest declares camera, internet, network state and the app-specific receiver permission. Backup and cleartext traffic are disabled. The original package failed the new permission check. The rebuilt package passed. [Verification output](evidence/package.txt)

## Findings and fixes

- The v2 journal stored measurements and replay data in plaintext. SQLite v3 encrypts values using native AES-GCM and a device key. Migration preserves report IDs and handles identical timestamps. Failed reads offer retry without resetting history.
- The original summary service had no protected sync path. A new opt-in HTTPS operation sends only encrypted totals for sets, repetitions and seconds. Every action requires consent. Origin changes, token edits and action changes clear the checkbox. Data can be read on the same installation or deleted remotely. This is a single overwriteable snapshot.
- The worker startup failure path could leave the isolate running. Failed startup now stops the isolate. Camera initialization checks cancellation and missing cameras.
- The first audited APK inherited unnecessary permissions. The manifest excludes microphone, phone-state and shared-storage access. An automated package inspection rejects an unexpected permission, a changed model or an invalid signature. Android release builds no longer default to the debug signer.
- A camera-relative ankle test mislabeled wide squats as lunges. Forward separation now uses the horizontal hip axis. In the recorded side-view replay, 49/50 squats were identified and counted once, with one unresolved clip. Front views still performed worse. The data used to find this issue do not independently validate the fix.

## Verification matrix

| Area | Evidence | Remaining limits |
|---|---|---|
| Android | Debug APK built and verified. Minimum API 24, target 36. ARM64, ARMv7 and x86-64 libraries bundled | No install, launch or sensor test on an Android phone |
| iOS | iOS 15.0 deployment target. Xcode built Runner.app for the simulator on macOS | No signed IPA, physical device, Keychain runtime or App Store acceptance |
| Camera and pose | Mock permission denial and retry, conversion, orientation, visibility, gaps, lighting, smoothing and 33-point decoding. Both models ran offline on desktop | Real lenses, glare, handheld shake, perspective and tracking accuracy unmeasured |
| Recognition and counting | Controlled state transitions for the ten exercise types including plank timing, unilateral cycles, interruptions and rest. Recorded squat replay in three projections | No broad camera confusion matrix, multi-rep ground truth or forward-lunge specificity |
| Biomechanics | Analytical angles, constant acceleration, rotation, calibration, two-link inverse kinematics and invalid observations. Recorded marker comparison for knee projection | No synchronized clinical reference |
| Anatomy and analytics | GLB validator reported 0 errors, 0 warnings, 12,288 triangles. Tested selection, rotation, zoom, heat replay, history totals, missing values, timeline, comparison and CSV generation | GPU frame pacing, platform file pickers and large histories need profiling |
| Offline | TFLite checks ran in a network-isolated namespace. Flutter suite passed with dependencies cached and HTTP proxies pointing to a closed local port | Full Flutter isolation prevented the runner from opening its own loopback socket. No airplane-mode phone session |
| Storage and privacy | v1/v2 migration, populated records, duplicate times, locked read and consent resets, server auth, oversized bodies and deletion | Mobile cryptography was compiled. SQLite tests used a reversible test double. Hardware key loss, backup behavior and packet capture remain open |
| Optional service | Four API tests. Local HTTPS PUT 204, GET 200, DELETE 204 and GET 404 with the Dart client and disposable certificate. Compose YAML and shell syntax checked | No Docker daemon, deployed reverse proxy or multi-user account system. A server operator sees request metadata |
| Power and memory | Desktop process measurements below | No phone power, sustained native memory, thermal or leak certification |

## Test evidence

Dart analysis found no issues. The core suite passed 96 Flutter tests. Four FastAPI tests and seven research tests passed separately. The HTTPS probe used a test vault, so it checks transport and interoperability only. A fresh experiment reproduced both ONNX files byte for byte. The [technical guide](TECHNICAL.md) lists runnable commands. The test APK is debuggable and intended for disposable test data.

The Linux Flutter tester completed 600 mount, rotate, zoom and dispose cycles at 390 × 844. Resident memory increased from 246.2 to 334.5 MiB. A two-button control with the same mount and tap schedule increased from 224.0 to 292.0 MiB. The observed increases were 88.3 and 68.0 MiB. Weak references showed that earlier screen states were being collected, but the process did not demonstrate a stable memory plateau. Investigate native allocations and retained memory on devices. These are independent debug runs, so the difference cannot be attributed solely to the renderer.

[Atlas samples](evidence/atlas-memory.txt) · [Control samples](evidence/control-memory.txt). Set MYOVISION_CONTROL=1 when running the memory probe to use the control screen.

## Release gates

1. Run the hardware checklist on Android and iPhone, including upgrade with stable signing, native key handling, offline operation, permissions, network capture and interrupted saves.
2. Profile battery, memory, thermal response, accessibility, launch, inference latency and rendering during sustained workouts. Resolve persistent growth or excessive power use.
3. Evaluate unseen participants and independent labels for all exercises. Recognition confidence, inferred muscle loading, form, movement stability, fatigue indicators and digital twin calibration remain experimental. No direct physiological measurement is supported.
4. Build and test the optional container with a private TLS endpoint before enabling it. Keep the phone local-only unless a user opts in. Complete store metadata, production signing and privacy review separately.
