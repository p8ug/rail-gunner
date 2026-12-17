#!/usr/bin/env python3
"""The tests of the Picocomputer 6502 build: `make test-rp6502` runs them when
rp6502-emu is there, and compares what this prints with tests/expected/rp6502.txt.

tests/console_checks.py has the checks, which the NES, the SNES, the Genesis and
the host version share.  A machine is rp6502-emu driven by a script on its
standard input (--script -): the script is the machine's only clock, so a run is
the same every time, and frames go by as fast as the computer runs them.  Frame
by frame it presses and lets go the keyboard's keys (the buttons: the arrow keys,
space for fire, enter for Start, escape for Select), writes the variables of
that frame, and prints the watched bytes (dump); at the end the screen's CRC.
Frame 1 is the program's first frame.  The RAM and XRAM that the machine starts
with are filled with a fixed seed (--memseed), so they are the same every time.

A variable's address is its label's in the label list that p8c writes beside the
program (rail_gunner.vice-mon-list), or, for one in the zero page, its line in
the program's assembly (rail_gunner.asm).

The high scores are two files on the machine's SAVE: drive, which the emulator
keeps in a FAT volume of its own, the .sav (--save-file): that file is the
battery's file of the checks.  What a battery that was never saved to holds (a
file that is not a FAT volume) becomes a new volume whose two files of the
scores hold it, made with mtools (mformat, mcopy) as the machine makes one.  A page is checked by the CRC of the screen (the emulator's
`crc`), so a line changes when the page does: look at the page (`shot` in a
script) and, when it is as intended, put the new line in the expected file.
"""
import difflib
import io
import contextlib
import re
import shutil
import subprocess
import sys
from pathlib import Path

import console_checks as checks

ROOT = Path(__file__).resolve().parents[1]
PROGRAM = ROOT / "build" / "rp6502" / "rail_gunner.rp6502"
SAVE = ROOT / "build" / "rp6502" / "test.sav"
EMULATOR = shutil.which("rp6502-emu")
KEYS = {"UP": "up", "DOWN": "down", "LEFT": "left", "RIGHT": "right",
        "FIRE": "space", "START": "enter", "SELECT": "escape"}
NAMES = ["railgunner.sco", "railgunner.bak"]
MEMSEED = 6502
# mformat's arguments for a volume like the machine's SAVE:: FAT16, 64 MB
VOLUME = ["-C", "-T", "131072", "-h", "255", "-s", "63", "-H", "0", "-c", "8"]


def read_symbols():
    """Every block variable by its Prog8 name: block.name."""
    symbols = {}
    for line in PROGRAM.with_suffix(".vice-mon-list").read_text().splitlines():
        words = line.split()
        if len(words) == 3 and words[0] == "al":
            match = re.fullmatch(r"\.p8b_(\w+):p8v_(\w+)", words[2])
            if match:
                symbols["%s.%s" % match.groups()] = int(words[1], 16)
    for line in PROGRAM.with_suffix(".asm").read_text().splitlines():
        match = re.fullmatch(r"p8b_(\w+)\.p8v_(\w+) = (\d+)", line.strip())
        if match:
            symbols["%s.%s" % match.groups()[:2]] = int(match.group(3))
    return symbols


SYMBOLS = read_symbols() if PROGRAM.exists() else {}


class Picocomputer(checks.Machine):

    def address(self, name):
        return SYMBOLS[name]

    def volume(self):
        return self.work / "rail_gunner.sav"

    def first_volume(self):
        """The .sav that the machine is switched on with, from the battery's file."""
        volume = self.volume()
        volume.unlink(missing_ok=True)
        if not self.first_save:
            return
        data = Path(self.first_save).read_bytes()
        if data[510:512] == b"\x55\xaa":
            volume.write_bytes(data)
            return
        garbage = self.work / "garbage"
        garbage.write_bytes(data)
        subprocess.run(["mformat"] + VOLUME + ["-i", str(volume), "::"], check=True)
        for name in NAMES:
            subprocess.run(["mcopy", "-i", str(volume), str(garbage), "::" + name], check=True)

    def execute(self, addresses):
        lines = ["seed 1"]
        held = set()
        events = {}
        for event in self.events:
            if event[0] <= self.frame:
                events.setdefault(event[0], []).append(event)
        for frame in range(1, self.frame + 1):
            for event in events.get(frame, []):
                if event[1] == "pad":
                    keys = set(KEYS[b] for b in event[2])
                    if held - keys:
                        lines.append("release " + " ".join(sorted(held - keys)))
                    if keys - held:
                        lines.append("press " + " ".join(sorted(keys - held)))
                    held = keys
                else:
                    lines.append("poke ram:$%x $%02x" % (event[2], event[3]))
            lines.append("run 1")
            for a in addresses:
                lines.append("dump ram:$%x 1" % a)
        lines.append("crc")
        self.first_volume()
        done = subprocess.run([EMULATOR, str(PROGRAM), "--script", "-", "--memseed", str(MEMSEED), "--mute",
                               "--save-file", str(self.volume())],
                              input="\n".join(lines) + "\n", capture_output=True, text=True, cwd=self.work)
        out = done.stdout.split()
        if done.returncode != 0 or len(out) != self.frame * len(addresses) + 1:
            sys.exit("rp6502-emu failed at frame %d:\n%s%s" % (self.frame, done.stdout[-2000:], done.stderr[-2000:]))
        values = [int(v, 16) for v in out[:-1]]
        rows = [values[n:n + len(addresses)] for n in range(0, len(values), len(addresses))] if addresses else []
        return rows, int(out[-1], 16)

    def keep_save(self, path):
        self.execute([])
        shutil.copy(self.volume(), path)


def run_checks():
    title = checks.pages(Picocomputer)
    checks.play(Picocomputer, ((1, 0, "classic, wave 1", 99), (12, 0, "classic, wave 12", 99),
                               (20, 0, "classic, wave 20", 99), (20, 1, "Conway Life, wave 20", 99),
                               (20, 2, "HighLife, wave 20", 99), (20, 3, "rule 30, wave 20", 99),
                               (20, 4, "rule 110, wave 20", 99)))
    checks.pause(Picocomputer, title)
    checks.saving(Picocomputer, SAVE, bytes([42] + [1] * 255))


def main():
    sys.stdout.reconfigure(newline="\n")
    compare = None
    if "--compare" in sys.argv:
        compare = Path(sys.argv[sys.argv.index("--compare") + 1])
    if EMULATOR is None or shutil.which("mformat") is None:
        print("the Picocomputer tests in rp6502-emu: not run (rp6502-emu, or mtools, is not there)")
        return
    if compare is None:
        run_checks()
        return
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        run_checks()
    got = out.getvalue().splitlines()
    want = compare.read_text().splitlines()
    if got != want:
        sys.stdout.writelines(line + "\n" for line in difflib.unified_diff(want, got, str(compare), "rp6502", lineterm=""))
        sys.exit("the Picocomputer tests differ from %s" % compare)
    print("all Picocomputer tests passed")


if __name__ == "__main__":
    main()
