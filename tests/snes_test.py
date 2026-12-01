#!/usr/bin/env python3
"""The tests of the SNES build that need an emulator: `make test-snes` runs
them when MAME and its ROM of the sound chip are there (SNES_ROMS names the
directory that has snes/spc700.rom), and compares what this prints with
tests/expected/snes.txt.  Without them `make test-snes` only looks at the
image (tools/snes/check_image.py), which is all that CI can do.

tests/console_checks.py has the checks, which the NES version shares.  A
page of text is checked by the CRC of layer 1's map as the program keeps it,
so a line changes when the page does: look at the page (tools/snes/snes.py
shot) and, when it is as intended, put the new line in the expected file.

Every question is a run of MAME from the start, so this takes a few minutes.
tools/snes/hear.py, which needs numpy, checks the sound.
"""
import contextlib
import difflib
import io
import os
import shutil
import sys
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools" / "snes"))
import snes                             # noqa: E402

import console_checks as checks         # noqa: E402

SAVE = ROOT / "build" / "snes" / "test.sav"
BUTTONS = {"FIRE": "b", "SELECT": "select", "START": "start", "UP": "up", "DOWN": "down", "LEFT": "left", "RIGHT": "right"}
SYMBOLS, _ = snes.read_symbols(snes.IMAGE)
MAP = 0x3000            # snes.MAP1_COPY, in the bank of the RAM
MAP_BYTES = 2048


class Snes(checks.Machine):
    def address(self, name):
        return snes.address(SYMBOLS, name)

    def execute(self, addresses):
        """Run to self.frame.  Returns the watched bytes of every frame and the CRC of
        layer 1's map with the layers that are shown."""
        events = [e for e in sorted(self.events, key=lambda e: e[0]) if e[0] <= self.frame]
        press = ",".join("%d:%s" % (e[0], "+".join(BUTTONS[b] for b in e[2])) for e in events if e[1] == "pad")
        pokes = [(e[0], e[2], e[3]) for e in events if e[1] == "poke"]
        self.saved = self.work / "save"
        self.saved.unlink(missing_ok=True)
        if self.first_save:
            shutil.copy(self.first_save, self.saved)
        # (the map is read in the last frame only: MAME's script reads it byte by byte)
        log, _, work = snes.run(snes.IMAGE, self.frame, press, pokes, list(addresses) + [self.address("video.shown")],
                                save=self.saved, dump=(MAP, MAP_BYTES))
        screen = (work / "dump.bin").read_bytes()
        shutil.rmtree(work)
        return [row[:-1] for row in log], zlib.crc32(screen + bytes([log[-1][-1]]))


def possible():
    return bool(os.environ.get("SNES_ROMS")) and shutil.which(os.environ.get("P8P8_MAME", "mame")) is not None


def main():
    title = checks.pages(Snes)
    checks.play(Snes, ((1, 0, "classic, wave 1", 95), (12, 0, "classic, wave 12", 95), (20, 0, "classic, wave 20", 95),
                       (20, 1, "Conway Life, wave 20", 95), (20, 2, "HighLife, wave 20", 95),
                       (20, 3, "rule 30, wave 20", 95), (20, 4, "rule 110, wave 20", 95)))
    checks.pause(Snes, title)
    checks.saving(Snes, SAVE, bytes([42] + [1] * 2047))


if __name__ == "__main__":
    if "--compare" not in sys.argv:
        main()
        sys.exit(0)
    # for `make test-snes`: run when it can be, and compare with what is expected
    if not possible():
        print("the SNES tests in MAME: not run (MAME, or SNES_ROMS with snes/spc700.rom, is not there)")
        sys.exit(0)
    expected = Path(sys.argv[sys.argv.index("--compare") + 1]).read_text()
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        main()
    (ROOT / "build" / "snes_test.txt").write_text(out.getvalue())
    if out.getvalue() != expected:
        sys.stdout.writelines(difflib.unified_diff(expected.splitlines(True), out.getvalue().splitlines(True),
                                                   "tests/expected/snes.txt", "build/snes_test.txt"))
        sys.exit(1)
    print("all SNES tests passed")
