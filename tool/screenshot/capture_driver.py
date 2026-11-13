#!/usr/bin/env python3
"""Runs the shot test on the device and captures adb screencap for each marker.

Usage: python3 capture_driver.py L|D
"""
import os
import subprocess
import sys
import time

theme = sys.argv[1] if len(sys.argv) > 1 else "L"
device = "emulator-5554"
outdir = "/tmp/shots"
os.makedirs(outdir, exist_ok=True)

cmd = [
    "flutter", "test", "integration_test/shot_test.dart",
    "-d", device, f"--dart-define=THEME={theme}",
]

print(f"=== {theme} theme: running test ===", flush=True)
proc = subprocess.Popen(
    cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
    text=True, bufsize=1,
)
captured = []
for line in proc.stdout:
    sys.stdout.write(line)
    sys.stdout.flush()
    if "@@SHOT@@" in line:
        name = line.split("@@SHOT@@ ", 1)[1].strip()
        time.sleep(1.5)
        png = subprocess.run(
            ["adb", "-s", device, "exec-out", "screencap", "-p"],
            capture_output=True,
        ).stdout
        path = os.path.join(outdir, name + ".png")
        with open(path, "wb") as f:
            f.write(png)
        captured.append(name)
        print(f"[captured {name} -> {len(png)} bytes]", flush=True)

proc.wait()
print(f"=== done: {len(captured)} screenshots: {captured} ===", flush=True)
