# Camera coaching verification • 18 December 2026

**Decision** — debug testing only. The source and artifact were checked on Linux. No Android handset, iPhone, Xcode or physical reference instruments were used.

| Check | Observed result | Scope |
|---|---|---|
| Static analysis | No issues in lib and test | Flutter 3.50.3, Dart 3.14.3 |
| Flutter suite | 107 passed | Includes synthetic movement, partial returns, wrong-exercise negatives, plank timing, tracking gaps, low light, storage, consent, layout and speech channel tests |
| Camera graphics | Mirror and normal pixel probes passed, hidden torso cleared heat | Synthetic tracked curl rendered on a square canvas. Real lens registration is unverified |
| Model execution | Both bundled TFLite graphs executed. One runner screenshot, brightness changes and ±20° roll passed presence checks. Black image rejected | Existing screenshot contains skeletal markings. No landmark accuracy or exercise precision follows |
| Desktop timing | 10.18 ms median and 13.19 ms p95 for 100 first-frame passes after 10 warmups. Process peak RSS 82,264 KiB | Linux Python 3.12, LiteRT 2.5.0, two threads, XNNPACK, repeated crop. Excludes camera and mobile UI |
| Package | Android v2 and v3 signatures, archive CRC, zip alignment, asset hashes and manifest checks passed | No install, camera session or launch verified |
| iOS | Runner deployment target 15.0 and camera usage description checked | No new simulator or signed device build |
| Device performance | Unmeasured | No battery, thermal, sustained memory or camera latency result |

The Flutter packages were restored from SHA-256 checked locked archives and resolved offline. Run flutter test --no-pub and dart analyze lib test after setup. Run python scripts/pose_smoke.py with LiteRT and the cached example. See [device protocol](DEVICE-QA.md) for outstanding work. Earlier benchmark results belong to earlier revisions.

## Android artifact

MYOVISION-Camera-Coach-debug.apk, 184,360,797 bytes. SHA-256 `dbbbcfad4f6c8552e7cc31e23f5af9a610ced746116eb67ca28894351ecc257f`. Package ai.myovision.myovision, minimum API 24, target API 36. This is a new debug signature. A different installed certificate blocks an in-place upgrade. Keep the old installation until important records have been exported. Uninstalling can lose the journal key. CSV is read-only.

Flutter assemble compiled the updated debug Android application. The native host comes from the previously audited Phase 14 APK with SHA-256 `a78e539ff3c6cce32c748c315edeb85b0acd0119c7dd9ba78df4764562fc017b`. No native code or dependency changes were required. All assembled Flutter assets matched the packaged files byte for byte. Comparing common ZIP entries against the original found only the Dart kernel changed. The package was realigned and debug signed locally. Use a fresh Gradle build with a stable private signer for distribution.

The manifest allows camera, network state, internet and the app receiver permission. Backup and cleartext are disabled. No microphone or shared-storage permission was found. Encrypted totals sync remains optional. Device packet capture, airplane-mode voice availability, sensor privacy indicators and native key handling require real hardware.

Before release collect independently labelled multi-rep sets and unfamiliar activities across devices, views, body proportions and lighting. Measure count errors, false or missed corrections, mistaken recognitions, abstentions, left/right swaps and response times. Validate each exercise and load proxy separately. Current tests cannot establish clinical validity, accurate muscle segmentation or real-world tracking accuracy.
