"""Run from repo root with apkInspector installed and apksigner on PATH."""
import hashlib
import io
from pathlib import Path
import subprocess
import sys
import xml.etree.ElementTree as ET
import zipfile

from apkInspector.axml import get_manifest


def require(ok, message):
    if not ok:
        raise SystemExit(message)


apk = Path(sys.argv[1])
subprocess.run(["apksigner", "verify", "--verbose", "--print-certs", str(apk)], check=True)
with apk.open("rb") as stream:
    print("APK SHA-256", hashlib.file_digest(stream, "sha256").hexdigest())
with zipfile.ZipFile(apk) as archive:
    require(archive.testzip() is None, "Broken archive")
    xml = get_manifest(io.BytesIO(archive.read("AndroidManifest.xml")))
    manifest = ET.fromstring(xml)
    key = "{http://schemas.android.com/apk/res/android}"
    app = manifest.find("application")
    require(manifest.get("package") == "ai.myovision.myovision", "Wrong app ID")
    for attr in ("allowBackup", "usesCleartextTraffic"):
        require(app.get(key+attr) == "false", attr)
    permissions = {p.get(key+"name") for p in manifest if p.tag.startswith("uses-permission")}
    print("Declared", sorted(permissions))
    require("android.permission.CAMERA" in permissions, "Missing camera")
    allowed = {"android.permission.CAMERA", "android.permission.INTERNET",
               "android.permission.ACCESS_NETWORK_STATE",
               "ai.myovision.myovision.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION"}
    require(permissions <= allowed, f"Unexpected permissions {permissions-allowed}")
    for name in ["anatomy.glb", "movenet.tflite", "pose_landmarks_detector.tflite"]:
        model = archive.read("assets/flutter_assets/assets/"+name)
        require(model == (Path("assets")/name).read_bytes(), "Changed "+name)
        print(name, hashlib.sha256(model).hexdigest())
