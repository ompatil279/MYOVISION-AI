# Building and operating MYOVISION AI

From a private checkout use Flutter 3.50.3 with locked packages, JDK 21 and Android SDK 36. Run flutter doctor before setup. Windows and macOS launchers are in the repository root. Linux tests need libsqlite3-dev. Initial downloads require connectivity.

```sh
bash scripts/check.sh tests
bash scripts/check.sh android
# On macOS with Xcode and CocoaPods
bash scripts/check.sh simulator
bash scripts/check.sh device
```

The Android output is build/app/outputs/flutter-apk/app-debug.apk. Use a test phone with authorized USB debugging and adb install -r only with compatible signing. The iOS project targets 15.0. The simulator build is for development. The device option compiles without signing. For physical deployment open ios/Runner.xcworkspace, choose a unique bundle identifier and Apple team in Runner, provision the phone and build from Xcode. Preserve camera usage text and native channels. No production credentials are included.

## Data flow and boundaries

Camera → in-memory YUV/BGRA frame → worker isolate → MoveNet crop → MediaPipe Lite landmarks → smoothing and visibility → movement state machines → measurements, estimates and GLB overlay. Saving a set persists derived data. The camera worker has no upload endpoint. The only explicit app HTTP client is lib/data/sync.dart. The manifest requests networking for the optional HTTPS service. Android audio recording permission is removed. iOS retains camera-plugin usage descriptions and audio capture stays off.

The v3 SQLite journal encrypts preference values, set metadata and report payloads separately. AES-256-GCM uses a fresh nonce with a 16-byte tag and context that binds record type and row ID or preference key. Android uses Android Keystore and iOS uses CryptoKit with a device-only, when-unlocked Keychain item. Android backup and cleartext network traffic are disabled. The database structure, preference keys, row count, ciphertext lengths and file times remain visible. No key escrow, rollback detection or protection against a compromised unlocked OS is provided.

The v1/v2 upgrade copies records inside the database upgrade transaction and drops old tables. Secure deletion is requested, but old flash blocks and previous backups may survive. Failed reads do not trigger a plaintext fallback. Saving currently rereads summaries, so profile long histories before scaling. The research CLI only accepts v2 copies. Do not export device keys.

## Optional single-owner service

Use Python 3.12 in a virtual environment for local checks. The TLS probe needs Bash, OpenSSL with -addext, curl, Flutter and a free loopback port 18769. It creates temporary keys and uses a reversible test double, which is never part of the mobile build.

```sh
python -m venv .venv
. .venv/bin/activate
python -m pip install -r service/requirements.txt
python -m unittest -v service.test_api
bash scripts/probe.sh
docker compose up --build -d
curl -fsS http://127.0.0.1:8000/health
docker compose down
```

With no token the snapshot route returns 503. To enable it, store a random 32-byte hex token in a secret manager, inject it as MYOVISION_SYNC_TOKEN in the launching shell and recreate the service. Do not commit it. Container administrators can inspect environment values. For a bare process set MYOVISION_DATA to an existing private writable directory. Compose uses a persistent named volume under /data. Stopping the service preserves this volume.

Keep ports bound to loopback. To reach the phone from a server, configure a trusted HTTPS reverse proxy forwarding only the exact /v1/snapshot path. Require TLS, limit bodies to 2048 bytes, rate-limit requests and omit authorization and bodies from logs. Do not expose the unauthenticated summary, health or documentation endpoints externally. Never disable certificate verification. TLS termination and hosting are operator supplied.

PUT replaces the opaque file atomically. GET returns it with no-store or 404. DELETE is idempotent. Requests require a bearer token of 32–128 URL-safe characters. The server cannot verify the content of opaque bytes. Any token holder can overwrite or delete the single slot. Use a separate deployment per owner. The app authenticates ciphertext against the HTTPS origin. Changing origin or losing the device key prevents decryption. The host can see timing, network metadata and length. Secure server backups and rotate leaked tokens.

## Verify an APK

Use Python 3.12 with apkInspector 1.4.0, Android SDK Build Tools apksigner on PATH and a checkout of the source used to build the APK.

```sh
python -m pip install apkInspector==1.4.0
python scripts/verify_apk.py build/app/outputs/flutter-apk/app-debug.apk
```

This checks the signature, archive integrity, application ID, merged permission allowlist, backup and cleartext flags, both TFLite payloads and the GLB bytes. Compare the printed digest with the expected build. Debug signing can vary by build runner. Android release variants no longer reuse the debug signing configuration.

Run `flutter test --no-pub scripts/memory_probe.dart -r expanded` separately on Linux to sample process RSS and count uncleared weak references during 600 atlas screen cycles. Garbage collection timing can change run to run. No test-only key provider is linked by the app entry point.
