"""Install a built Runner into an iPhone simulator and verify process survival."""
import json
import plistlib
import subprocess
import time
from pathlib import Path


def sim(*args, timeout=240):
    return subprocess.check_output(
        ["xcrun", "simctl", *args], text=True, timeout=timeout
    ).strip()


def select(devices):
    choices = []
    for runtime, rows in devices.items():
        if ".iOS-" not in runtime:
            continue
        version = tuple(map(int, runtime.split(".iOS-")[-1].split("-")))
        for row in rows:
            if (version >= (15,) and row.get("isAvailable")
                    and row["name"].startswith("iPhone")):
                choices.append((version, row["state"] == "Booted", row["udid"]))
    if not choices:
        raise RuntimeError("No compatible iPhone simulator runtime installed")
    return max(choices)


def smoke(app):
    with (app / "Info.plist").open("rb") as f:
        bundle = plistlib.load(f)["CFBundleIdentifier"]
    devices = json.loads(sim("list", "devices", "available", "--json"))["devices"]
    version, running, device = select(devices)
    print("Simulator iOS", version, bundle, flush=True)
    if not running:
        sim("boot", device)
    sim("bootstatus", device, "-b", timeout=600)
    sim("install", device, str(app))
    print("Installed", sim("get_app_container", device, bundle, "app"), flush=True)
    pid = int(sim("launch", "--terminate-running-process", device, bundle).split(":")[-1])
    time.sleep(10)
    processes = sim("spawn", device, "launchctl", "list")
    if not any(line.split() and line.split()[0] == str(pid) and bundle in line
               for line in processes.splitlines()):
        raise RuntimeError("Could not confirm original app process after 10 seconds")
    print("App process alive after 10 seconds", pid)


if __name__ == "__main__":
    smoke(Path("build/ios/iphonesimulator/Runner.app").resolve())
