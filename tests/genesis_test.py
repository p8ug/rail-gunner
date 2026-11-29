#!/usr/bin/env python3
"""The tests of the Genesis build that need an emulator: `make test-genesis`
runs them when MAME is there, and compares what this prints with
tests/expected/genesis.txt.  Without MAME `make test-genesis` only looks at
the image (tools/check_image.py), which is all that CI can do.

tests/console_checks.py has the checks, which the NES and the SNES version
share.  A page of text is checked by the CRC of MAME's picture of it, so a
line changes when the page does: look at the page (tools/genesis/genesis.py
shot) and, when it is as intended, put the new line in the expected file.

Every question is a run of MAME from the start, so this takes a few minutes.
tools/genesis/hear.py, which needs numpy, checks the sound.
"""
import contextlib
import difflib
import io
import os
import shutil
import struct
import sys
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools" / "genesis"))
import genesis                          # noqa: E402

import console_checks as checks         # noqa: E402

SAVE = ROOT / "build" / "genesis" / "test.sav"
BUTTONS = {"FIRE": "a", "C": "c", "START": "start", "UP": "up", "DOWN": "down", "LEFT": "left", "RIGHT": "right"}
SYMBOLS, _ = genesis.read_symbols(genesis.IMAGE)


def pixels(png):
    """A PNG's picture as it is in the file, without the file's own packing."""
    data, at, packed = png.read_bytes(), 8, b""
    while at < len(data):
        length, kind = struct.unpack(">I4s", data[at:at + 8])
        if kind == b"IDAT":
            packed += data[at + 8:at + 8 + length]
        at += 12 + length
    return zlib.decompress(packed)


class Genesis(checks.Machine):
    BOOT = 120              # the tiles are made first
    BIG_ENDIAN = True
    BACK = "C"

    def address(self, name):
        return genesis.address(SYMBOLS, name)

    def execute(self, addresses):
        """Run to self.frame.  Returns the watched bytes of every frame and the CRC of
        MAME's picture of the last one."""
        events = [e for e in sorted(self.events, key=lambda e: e[0]) if e[0] <= self.frame]
        press = ",".join("%d:%s" % (e[0], "+".join(BUTTONS[b] for b in e[2])) for e in events if e[1] == "pad")
        pokes = [(e[0], e[2], e[3]) for e in events if e[1] == "poke"]
        self.saved = self.work / "save"
        self.saved.unlink(missing_ok=True)
        if self.first_save:
            shutil.copy(self.first_save, self.saved)
        log, pictures, work = genesis.run(genesis.IMAGE, self.frame, press, pokes, list(addresses) or [0],
                                          shots=[self.frame], save=self.saved)
        screen = zlib.crc32(pixels(pictures[-1]))
        shutil.rmtree(work)
        return log, screen


def possible():
    return shutil.which(os.environ.get("P8P8_MAME", "mame")) is not None


def main():
    title = checks.pages(Genesis)
    # (the busiest waves are slower on this machine until the compiler's 68000 code is faster)
    checks.play(Genesis, ((1, 0, "classic, wave 1", 95), (12, 0, "classic, wave 12", 85), (20, 0, "classic, wave 20", 70),
                          (20, 1, "Conway Life, wave 20", 85), (20, 2, "HighLife, wave 20", 80),
                          (20, 3, "rule 30, wave 20", 65), (20, 4, "rule 110, wave 20", 65)))
    checks.pause(Genesis, title)
    checks.saving(Genesis, SAVE, bytes([42] + [1] * 8191))


if __name__ == "__main__":
    if "--compare" not in sys.argv:
        main()
        sys.exit(0)
    # for `make test-genesis`: run when it can be, and compare with what is expected
    if not possible():
        print("the Genesis tests in MAME: not run (MAME is not there)")
        sys.exit(0)
    expected = Path(sys.argv[sys.argv.index("--compare") + 1]).read_text()
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        main()
    (ROOT / "build" / "genesis_test.txt").write_text(out.getvalue())
    if out.getvalue() != expected:
        sys.stdout.writelines(difflib.unified_diff(expected.splitlines(True), out.getvalue().splitlines(True),
                                                   "tests/expected/genesis.txt", "build/genesis_test.txt"))
        sys.exit(1)
    print("all Genesis tests passed")
