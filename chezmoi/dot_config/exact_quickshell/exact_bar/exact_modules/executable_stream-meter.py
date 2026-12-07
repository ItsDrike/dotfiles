#!/usr/bin/env python3
"""Measure one PulseAudio sink input, never a microphone or the whole sink."""
import array
import subprocess
import sys

if len(sys.argv) != 2 or not sys.argv[1].isdigit():
    sys.exit(1)

process = subprocess.Popen([
    "parec", "--monitor-stream=" + sys.argv[1], "--device=@DEFAULT_MONITOR@",
    "--format=s16le", "--channels=1", "--rate=8000", "--raw",
    "--latency-msec=100", "--process-time-msec=100",
    "--property=application.name=Quickshell Stream Meter",
], stdout=subprocess.PIPE)
try:
    assert process.stdout is not None
    while chunk := process.stdout.read(1600):
        samples = array.array("h", chunk[:len(chunk) // 2 * 2])
        print(max(map(abs, samples), default=0) / 32768, flush=True)
finally:
    process.terminate()
    process.wait()
