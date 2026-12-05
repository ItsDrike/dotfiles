#!/usr/bin/env python3
"""Snapshot a recording, then save it using the desktop portal chooser."""

from datetime import datetime
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def main():
    if len(sys.argv) != 2:
        raise ValueError("Usage: mic-save.py RECORDING.wav")

    with tempfile.TemporaryDirectory(prefix="quickshell-mic-save-") as directory:
        snapshot = Path(directory) / "recording.wav"
        shutil.copyfile(sys.argv[1], snapshot)
        print("READY", flush=True)
        if sys.stdin.readline().strip() != "open":
            return

        filename = datetime.now().strftime("MicRecording-%Y-%m-%d_%H-%M-%S.wav")
        default = Path.home() / "Media/Audio" / filename
        env = os.environ | {"GTK_USE_PORTAL": "1", "GIO_USE_PORTALS": "1"}
        result = subprocess.run(
            ["zenity", "--file-selection", "--save", "--title=Save microphone recording",
             f"--filename={default}", "--file-filter=Audio files | *.wav"],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=env,
        )
        if result.returncode == 1 and not result.stderr.strip():
            print("CANCELLED", flush=True)
            return
        if result.returncode != 0:
            raise RuntimeError(result.stderr.decode(errors="replace").strip() or "File chooser failed")
        if not result.stdout.endswith(b"\n"):
            raise ValueError("File chooser returned an invalid filename")
        destination = Path(os.fsdecode(result.stdout[:-1]))
        if not destination.is_absolute():
            raise ValueError("File chooser returned a non-absolute filename")

        temporary = None
        try:
            with tempfile.NamedTemporaryFile(prefix=".mic-save-", dir=destination.parent, delete=False) as output:
                temporary = output.name
                with snapshot.open("rb") as source:
                    shutil.copyfileobj(source, output)
            os.replace(temporary, destination)
            temporary = None
        finally:
            if temporary is not None:
                os.unlink(temporary)
        print("SAVED", flush=True)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, RuntimeError) as error:
        print(f"ERROR {str(error).replace(chr(10), ' ')}", flush=True)
        sys.exit(1)
