#!/usr/bin/env python3
"""The tests of the NES build, which `make test-nes` runs.

The cartridge image runs in nth (tools/nes/nth.cpp), a NES without a window,
and this prints what it finds, a line for each thing.  `make test-nes`
compares that with tests/expected/nes.txt.  tests/console_checks.py has the
checks, which the SNES version shares; here are the machine and what only
the NES has: nothing is written to the PPU after the vertical blank's end,
the drones are in their cells, and the music's notes are the MIDI's.

A page of text is checked by the CRC of the PPU's memory, so a line changes
when the page does: look at the page (tools/nes/page.py) and, when it is as
intended, put the new line in the expected file.  The speeds are what nth
counts, cycle for cycle, so they are the same on every computer.
"""
import subprocess
import sys
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools" / "nes"))
from nth import NTH, read_symbols       # noqa: E402

import console_checks as checks         # noqa: E402

IMAGE = ROOT / "build" / "nes" / "rail_gunner.nes"
SAVE = ROOT / "build" / "nes" / "test.sav"
BUTTONS = {"FIRE": 0x80, "SELECT": 0x20, "START": 0x10, "UP": 0x08, "DOWN": 0x04, "LEFT": 0x02, "RIGHT": 0x01}
SYMBOLS, _ = read_symbols(IMAGE)


class Nes(checks.Machine):
    def address(self, name):
        return SYMBOLS[name]

    def execute(self, addresses):
        """Run to self.frame.  Returns the watched bytes of every frame and the CRC of
        the PPU's memory; self.late is the writes after the blank's end."""
        lines = []
        for event in sorted(self.events, key=lambda e: e[0]):
            if event[0] > self.frame:
                continue
            if event[1] == "pad":
                lines.append("%d pad %x" % (event[0], sum(BUTTONS[b] for b in event[2])))
            else:
                lines.append("%d poke %x %x" % (event[0], event[2], event[3]))
        (self.work / "script").write_text("\n".join(lines) + "\n")
        self.saved = self.work / "save"
        self.saved.unlink(missing_ok=True)
        if self.first_save:
            self.saved.write_bytes(Path(self.first_save).read_bytes())
        subprocess.run([str(NTH), str(IMAGE), "--script", str(self.work / "script"), "--frames", str(self.frame),
                        "--watch", ",".join("%x" % a for a in addresses) or "0",
                        "--log", str(self.work / "log"), "--dump", str(self.work / "dump"),
                        "--save", str(self.saved)], check=True)
        log = [[int(v) for v in line.split()] for line in open(self.work / "log")]
        self.late = [row[5] for row in log]
        dump = (self.work / "dump").read_bytes()
        # the tiles, their colours and the palette: what is on the screen, without the sprites
        return [row[6:] for row in log], zlib.crc32(dump[0x2000:0x2400] + dump[0x4000:0x4020])


def nothing_late(machine, start):
    machine.execute([])
    return ", nothing written after the blank's end %s" % checks.yes(sum(machine.late[start:]) == 0)


def tool(name, *args):
    done = subprocess.run([sys.executable, str(ROOT / "tools" / "nes" / name)] + list(args),
                          capture_output=True, text=True)
    return done.returncode, done.stdout


if __name__ == "__main__":
    title = checks.pages(Nes)
    # (the busiest waves of the classic mode are slower on this machine: BUILD.md)
    checks.play(Nes, ((1, 0, "classic, wave 1", 95), (12, 0, "classic, wave 12", 85), (20, 0, "classic, wave 20", 70),
                      (20, 1, "Conway Life, wave 20", 90), (20, 2, "HighLife, wave 20", 85),
                      (20, 3, "rule 30, wave 20", 80), (20, 4, "rule 110, wave 20", 85)), nothing_late)
    checks.pause(Nes, title)
    checks.saving(Nes, SAVE, bytes([42] + [1] * 255))
    code, said = tool("drones.py")
    print("the drones are in their cells, in nine games:", checks.yes(code == 0 and said.count("\n") == 9))
    code, said = tool("hear.py")
    lines = said.splitlines()
    for voice in ("lead", "bass"):
        line = next((l for l in lines if l.startswith(voice + ":")), "")
        words = line.replace(",", " ").split()
        ok = len(words) > 6 and words[1] == words[4] and words[1] == words[8] and int(words[1]) > 100
        print("the %s's notes are the MIDI's:" % voice, checks.yes(ok))
