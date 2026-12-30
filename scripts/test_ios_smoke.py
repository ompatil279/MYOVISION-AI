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
