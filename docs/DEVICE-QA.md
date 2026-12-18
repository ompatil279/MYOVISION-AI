# Hardware acceptance checklist

These checks are pending. Use test accounts, disposable data and volunteers who agreed to the recordings. Keep references outside source control. Record build and certificate hashes, phone, OS, camera, resolution, ambient temperature, power state and OS settings. Run on at least an older supported device and a current device per platform.

| Scenario | Procedure and evidence |
|---|---|
| Permissions | Fresh install, allow, deny, deny permanently and recover via Settings. Verify no microphone, phone or storage prompts. Document Android and iOS separately. |
| Camera | Both lenses, rotation, mirror test with one raised wrist, interruptions, rapid switches, face-down and blocked lens. Verify stale overlays and cues clear, partial reps cancel, camera indicator turns off at rest and exit. |
| Offline | Cold launch in airplane mode, run capture and replay, save two sets, restart and export locally. Repeat with optional speech unavailable. Monitor traffic in a separate connected run with no consent. |
| Recognition | Record ten labelled sets per exercise, unknown activities, short partial movements, transitions, different grips and multiple speeds. Compare manual, automatic and abstained decisions. Include loaded and unloaded movements and held planks. |
| Tracking | Side, front, diagonal, slight roll and low/high camera positions. Repeat with dim, even and backlit scenes. Compare against synchronized reference joints and manual timestamps. Log dropout, latency p50/p95, count error and false cue rate. |
| Persistence | On a disposable installation, upgrade a populated v2 journal using the same signer. Check identical summaries and replays. Verify values are opaque at rest. Lock, unlock, reboot, repeat save and simulate corrupt data only on a copy. Verify failure without reset. |
| Optional sync | On a private HTTPS server verify no request before consent, rejected invalid certificates and redirects, one request per action, no token retained after dismissal, unreadable copy from a second key and deletion independent of local history. |
| Accessibility | Largest text size, small display, portrait, landscape, screen readers, focus, contrast, theme changes, one-handed start and pause, reduced motion and haptics. |

## Power, rendering and memory

Measure profile builds without the debugger attached. Keep screen brightness, radios, room temperature and charge level comparable. Use wireless debugging or an external meter for unplugged Android checks. Never infer battery use from a charging phone.

1. Record ten minutes idle with the app open, then ten minutes of live tracking, then ten minutes alternating 3D and camera. Repeat three times with cooldowns. Report the median and range. Compare charge counter deltas where available and subtract the matched baseline. Scope estimates to the whole device unless the profiler can isolate the app.
2. On Android run `bash scripts/device-audit.sh 600` during each interval. It samples battery, package memory, graphics and battery statistics without resetting them. Compare first and last diagnostics. Retain local output privately. Use Perfetto for frame timing and Android Studio for heap and native allocations.
3. On iPhone capture Instruments Energy Log or Power Profiler, Allocations, Leaks and Core Animation traces. Compare persistent allocations after a repeatable cooldown and after 30 lens switches, workout exits and replay cycles. Investigate nonrecovering growth, OS kills, interruptions, heat warnings or missed frames.
4. Note percent per hour, mAh if available, peak and steady memory, time to first pose, capture-to-overlay p95, dropped frames and thermal state separately. Record unavailable readings as missing. Approve performance targets on actual supported hardware before distribution.
