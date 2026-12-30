import unittest
from scripts.ios_smoke import select


class Selection(unittest.TestCase):
    def test_latest_available_phone(self):
        phone = dict(name="iPhone 16", isAvailable=True, state="Shutdown", udid="a")
        devices = {
            "runtime.iOS-18-5": [phone],
            "runtime.iOS-26-1": [dict(phone, udid="b"), dict(phone, state="Booted", udid="c")],
            "runtime.iOS-26-2": [dict(phone, isAvailable=False), dict(phone, name="iPad")],
            "runtime.tvOS-27": [phone],
        }
        self.assertEqual(select(devices), ((26, 1), True, "c"))
        with self.assertRaises(RuntimeError):
            select({"runtime.iOS-14-8": [phone]})

    def test_slow_boot_budget_and_survival_check(self):
        import json
        import plistlib
        import tempfile
        from pathlib import Path
        from unittest.mock import patch
        from scripts.ios_smoke import smoke

        devices = {"runtime.iOS-26-5": [
            dict(name="iPhone 16", isAvailable=True, state="Shutdown", udid="a")
        ]}
        calls = {}

        def run(command, *, text, timeout):
            action = command[2]
            calls[action] = timeout
            return {
                "list": json.dumps({"devices": devices}),
                "launch": "app.bundle: 123",
                "spawn": "123 0 UIKitApplication:app.bundle",
            }.get(action, "")

        with tempfile.TemporaryDirectory() as directory:
            app = Path(directory)
            (app / "Info.plist").write_bytes(plistlib.dumps({"CFBundleIdentifier": "app.bundle"}))
            with patch("scripts.ios_smoke.subprocess.check_output", side_effect=run), \
                    patch("scripts.ios_smoke.time.sleep") as wait:
                smoke(app)
                wait.assert_called_once_with(10)
            self.assertEqual(calls["bootstatus"], 600)
            self.assertEqual(calls["launch"], 240)
