#!/usr/bin/env python3
"""The Genesis version in BlastEm with its debugger (`blastem -d`), which
`make test-genesis` runs when blastem is there.

BlastEm is stricter than MAME and RetroArch about how the picture chip is
used.  p8p8 0.9.0 cleared the chip's memory with `clr` on its data port; the
68000 reads before it clears, and the chip never answers a read while it is
set up for writing.  Such a program runs in MAME and RetroArch, but shows
nothing on a Genesis or a MiSTer, and BlastEm says "Read from VDP data port
while writes are configured, CPU is now frozen" and stops in its debugger.
p8p8 0.9.1 does not make such a program.

This starts the image in BlastEm's debugger, lets it run (`c`) from power-on
through the title page into the demo, which starts after 12.7 seconds, and
fails when BlastEm says anything after that, stops in its debugger again,
or ends.  BlastEm runs in real time and always opens a window, so this is
for a developer's computer: CI has no blastem, and the test says it was not
run.  Its debugger answers only on a terminal, so it is given a
pseudo-terminal (not on Windows).

BlastEm's own files (its SRAM saves) go to a scratch home directory, so the
saves of a BlastEm that is played are not touched.

    python3 tests/genesis_blastem.py [--image FILE] [--seconds N]
"""
import argparse
import os
import select
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
IMAGE = ROOT / "build" / "genesis" / "rail_gunner.gen"
PROMPT = b"> "
START = 60              # seconds to the debugger's first prompt
# What BlastEm prints before that prompt is not looked at: the window,
# the controllers, the cartridge's header.


def run(image, seconds):
    """Run the image in BlastEm's debugger.  Returns how it went ("ran",
    "stopped" in the debugger again, "ended", or "no debugger") and BlastEm's
    lines after the program was let run."""
    import pty
    home = tempfile.mkdtemp(prefix="blastem-home-")
    env = dict(os.environ, HOME=home)
    env.pop("XDG_DATA_HOME", None)
    env.pop("XDG_CONFIG_HOME", None)
    master, slave = pty.openpty()
    proc = subprocess.Popen([shutil.which("blastem"), "-g", str(image), "-d"],
                            stdin=slave, stdout=slave, stderr=slave,
                            env=env, close_fds=True)
    os.close(slave)
    text = b""
    started = None                       # where the output after `c` starts
    outcome = "ended"
    deadline = time.time() + START
    try:
        while True:
            if time.time() >= deadline:
                outcome = "ran" if started is not None else "no debugger"
                break
            ready, _, _ = select.select([master], [], [], 0.2)
            if not ready:
                if proc.poll() is not None:
                    break
                continue
            try:
                data = os.read(master, 4096)
            except OSError:              # the other end is closed: it ended
                break
            if not data:
                break
            text += data
            if text.endswith(PROMPT):
                if started is not None:
                    outcome = "stopped"
                    break
                os.write(master, b"c\n")
                started = len(text)
                deadline = time.time() + seconds
    finally:
        proc.kill()
        proc.wait()
        os.close(master)
        shutil.rmtree(home, ignore_errors=True)
    if started is None:
        return "no debugger", []
    text = text[started:]
    if outcome == "stopped":
        text = text[:-len(PROMPT)]
    lines = [line.strip() for line in text.decode(errors="replace").splitlines()]
    lines = [line for line in lines if line]
    if lines and lines[0] == "c":        # the terminal's echo of the command
        lines = lines[1:]
    return outcome, lines


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--image", type=Path, default=IMAGE)
    parser.add_argument("--seconds", type=float, default=20)
    args = parser.parse_args()
    name = "the Genesis version in BlastEm's debugger"
    if shutil.which("blastem") is None:
        print(f"{name}: not run (blastem is not there)")
        return 0
    if os.name != "posix":
        print(f"{name}: not run (it needs a pseudo-terminal)")
        return 0
    outcome, lines = run(args.image, args.seconds)
    if outcome == "ran" and not lines:
        print(f"{name}: {args.seconds:g} seconds from power-on, nothing reported")
        return 0
    why = {"no debugger": "the debugger did not start",
           "ended": "BlastEm ended",
           "stopped": "it stopped in the debugger",
           "ran": "BlastEm reported something"}[outcome]
    print(f"{name}: FAILED, {why}")
    shown = lines if len(lines) <= 6 else lines[:5] + ["...", lines[-1]]
    for line in shown:
        print("    " + line)
    if outcome == "stopped" and lines:
        print(f"    ({len(lines)} lines; the last is where it stopped)")
    return 1


if __name__ == "__main__":
    sys.exit(main())
