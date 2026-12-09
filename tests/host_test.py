#!/usr/bin/env python3
"""The tests of the host build, which `make test-host` runs.

The program (build/host-test/rail_gunner, built with -O 0 so that a poke
reaches every variable) runs by a script and not by the clock: p8p8's host
target does that when P8P8_HOST_SCRIPT names a file (lib/docs/host_sdk.md,
"Testing").  No window is opened and no time is waited for, so thousands of
frames go by in a second.  tests/console_checks.py has the checks, which the
NES, the SNES and the Genesis version share; this prints a line for each, and
`make test-host` compares that with tests/expected/host.txt.

A variable's address is its symbol's in the program file (nm), and the script's
anchor line (host.frame's) lets the program find where the system has put it.
A page is checked by the CRC of the picture and the palette, so a line changes
when the page does: look at the page (with host.save_bmp, or by playing it)
and, when it is as intended, put the new line in the expected file.
"""
import os
import shutil
import subprocess
import sys
from pathlib import Path

import console_checks as checks

ROOT = Path(__file__).resolve().parents[1]
PROGRAM = ROOT / "build" / "host-test" / ("rail_gunner.exe" if os.name == "nt" else "rail_gunner")
SAVE = ROOT / "build" / "host-test" / "test.sav"
BUTTONS = {"UP": 0x1, "DOWN": 0x2, "LEFT": 0x4, "RIGHT": 0x8, "FIRE": 0x10, "START": 0x100, "SELECT": 0x200}
MARK = b"RGHOST"        # a saved file of the two slots, as keep_save() writes it


def read_symbols(program):
    """The program's variables by their Prog8 names (macOS puts an underscore in front;
    Linux does not).  nm, or LLVM's llvm-nm where there is no nm.  A Windows program
    has no symbols: the linker's map (the Makefile asks for rail_gunner.map beside it)
    has them, the name and then the address in the second and third column."""
    if os.name == "nt":
        symbols = {}
        for line in program.with_suffix(".map").read_text(errors="replace").splitlines():
            words = line.split()
            if len(words) >= 4 and ":" in words[0]:
                try:
                    symbols[words[1]] = int(words[2], 16)
                except ValueError:
                    pass
        return symbols
    nm = shutil.which("nm") or shutil.which("llvm-nm") or "nm"
    symbols = {}
    for line in subprocess.run([nm, str(program)], capture_output=True, text=True, check=True).stdout.splitlines():
        words = line.split()
        if len(words) == 3:
            name = words[2]
            if sys.platform == "darwin" and name.startswith("_"):
                name = name[1:]
            symbols[name] = int(words[0], 16)
    return symbols


SYMBOLS = read_symbols(PROGRAM)


class Host(checks.Machine):
    """host_save's two slots are two files of a directory; the battery's file of the
    checks holds both (MARK, then for each slot its length and its bytes), and a file
    without MARK is what a battery that was never saved to holds: both slots get it."""

    def address(self, name):
        return SYMBOLS[name]

    def slots(self):
        return [self.work / "save" / ("slot%d.sav" % n) for n in (0, 1)]

    def execute(self, addresses):
        lines = ["anchor %x" % SYMBOLS["host.frame"]]
        if addresses:
            lines.append("watch " + " ".join("%x" % a for a in addresses))
        for event in sorted(self.events, key=lambda e: e[0]):
            if event[0] > self.frame:
                continue
            if event[1] == "pad":
                lines.append("%d pad 0 %x" % (event[0], sum(BUTTONS[b] for b in event[2])))
            else:
                lines.append("%d poke %x %x" % (event[0], event[2], event[3]))
        lines.append("%d end" % self.frame)
        (self.work / "script").write_text("\n".join(lines) + "\n")
        save = self.work / "save"
        save.mkdir(exist_ok=True)
        for slot in self.slots():
            slot.unlink(missing_ok=True)
        if self.first_save:
            data = Path(self.first_save).read_bytes()
            if data.startswith(MARK):
                at = len(MARK)
                for slot in self.slots():
                    size = int.from_bytes(data[at:at + 2], "little")
                    if size:
                        slot.write_bytes(data[at + 2:at + 2 + size])
                    at += 2 + size
            else:
                for slot in self.slots():
                    slot.write_bytes(data)
        log = self.work / "log"
        log.unlink(missing_ok=True)
        environment = dict(os.environ, P8P8_HOST_SCRIPT=str(self.work / "script"), P8P8_HOST_LOG=str(log),
                           P8P8_HOST_SAVE=str(save), SDL_VIDEODRIVER="dummy", SDL_AUDIODRIVER="dummy")
        subprocess.run([str(PROGRAM)], env=environment, check=True, cwd=self.work)
        rows, crc = [], None
        for line in log.read_text().splitlines():
            if line.startswith("crc "):
                crc = int(line.split()[1], 16)
            elif addresses:
                rows.append([int(v) for v in line.split()])
        if crc is None:
            sys.exit("%s ended before frame %d" % (PROGRAM.name, self.frame))
        return rows, crc

    def keep_save(self, path):
        self.execute([])
        data = bytearray(MARK)
        for slot in self.slots():
            saved = slot.read_bytes() if slot.exists() else b""
            data += len(saved).to_bytes(2, "little") + saved
        Path(path).write_bytes(bytes(data))


if __name__ == "__main__":
    sys.stdout.reconfigure(newline="\n")     # the same file as tests/expected/host.txt on Windows too
    title = checks.pages(Host)
    checks.play(Host, ((1, 0, "classic, wave 1", 99), (12, 0, "classic, wave 12", 99), (20, 0, "classic, wave 20", 99),
                       (20, 1, "Conway Life, wave 20", 99), (20, 2, "HighLife, wave 20", 99),
                       (20, 3, "rule 30, wave 20", 99), (20, 4, "rule 110, wave 20", 99)))
    checks.pause(Host, title)
    checks.saving(Host, SAVE, bytes([42] + [1] * 255))
