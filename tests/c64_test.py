#!/usr/bin/env python3
"""The tests of the C64 build that need an emulator: `make test-c64` runs
them when VICE is there (x64sc, x128 and c1541), and compares what this
prints with tests/expected/c64.txt.  Without VICE `make test-c64` only
builds the program, which is all that CI can do.

tests/console_checks.py has the checks, which the NES, the SNES and the
Genesis version share.  They run twice: on a C64 (x64sc) and on a C128 in
C64 mode (x128 -go64), where the border runs at 2 MHz, with floors for the
speed of each.  Both are NTSC machines.

A machine is VICE in warp mode, driven through its binary monitor
(tools/c64/c64.py): it stops at every frame (a checkpoint on the
instruction of the raster interrupt that counts the frames), and there the
buttons of that frame are held (input.forced), the variables of that frame
written, and the watched bytes read.  Frame 1 is the program's first frame.
A page of text is checked by the CRC of the screen and its colours (the low
four bits), so a line changes when the page does: look at the page
(tools/c64/c64.py shot) and, when it is as intended, put the new line in
the expected file.  The drive has a disk in it, empty when a machine is
switched on without one: its image is what the checks call the battery.

VICE runs without a window (its -console mode), so the tests can run in the
background; --window shows it.  Every question is a run of VICE from the
start, so this takes about five and a half minutes.
"""
import contextlib
import difflib
import io
import shutil
import subprocess
import sys
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools" / "c64"))
import c64                              # noqa: E402

import console_checks as checks         # noqa: E402

DISK = ROOT / "build" / "c64" / "test.d64"
CONSOLE = "--window" not in sys.argv     # VICE without a window, unless --window
BUTTONS = {"UP": 1, "DOWN": 2, "LEFT": 4, "RIGHT": 8, "FIRE": 16, "START": 32, "SELECT": 64}
SYMBOLS = c64.symbols()


def label(name):
    """The address of a label of the program (as the label list writes it)."""
    for line in open(c64.PRG.with_suffix(".vice-mon-list")):
        parts = line.split()
        if len(parts) == 3 and parts[2] == name:
            return int(parts[1], 16)
    raise SystemExit("no label " + name)


FRAME = label(".p8b_video:p8s_countFrames:_frame")


def blank_disk(path):
    subprocess.run(["c1541", "-format", "rail gunner,rg", "d64", str(path)],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


class C64(checks.Machine):
    BOOT = 30               # frames until the title page waits
    C128 = False

    def address(self, name):
        return SYMBOLS[name]

    def play(self, frames, step=150):
        """A game is played twice as long as on the consoles, 30 seconds: in
        15 the steering of the checks can miss everything (rule 110, wave
        20), and the game then scores nothing."""
        return super().play(frames * 2, step)

    def execute(self, addresses):
        """Run to self.frame.  Returns the watched bytes of every frame and the
        CRC of the screen."""
        self.saved = self.work / "disk.d64"
        if self.first_save:
            shutil.copy(self.first_save, self.saved)
        else:
            blank_disk(self.saved)
        events = {}
        for event in self.events:
            if event[0] <= self.frame:
                events.setdefault(event[0], []).append(event)
        vice = c64.Vice(True, disk=self.saved, c128=self.C128, wait=False, console=CONSOLE)
        rows = []
        try:
            vice.checkpoint(FRAME)
            for frame in range(1, self.frame + 1):
                vice.until_stopped()
                for event in events.get(frame, []):
                    if event[1] == "pad":
                        vice.write(SYMBOLS["input.forced"], [0x80 | sum(BUTTONS[b] for b in event[2])])
                    else:
                        vice.write(event[2], [event[3]])
                rows.append([vice.read(a, 1)[0] for a in addresses])
            screen = vice.read(0xc000, 1000) + bytes(b & 15 for b in vice.read(0xd800, 1000))
        finally:
            vice.close()            # (and VICE writes the disk out)
        return rows, zlib.crc32(screen)


class C128(C64):
    C128 = True


def possible():
    return all(shutil.which(tool) for tool in ("x64sc", "x128", "c1541"))


# (wave, mode, name, the percent of full speed that it must reach): about
# ten points below what was measured, the first 15 seconds of each wave
# (the floors were set when a game was played for 15 seconds; it is 30 now)
GAMES = {
    C64: ((1, 0, "classic, wave 1", 90), (12, 0, "classic, wave 12", 55), (20, 0, "classic, wave 20", 55),
          (20, 1, "Conway Life, wave 20", 55), (20, 2, "HighLife, wave 20", 50),
          (20, 3, "rule 30, wave 20", 65), (20, 4, "rule 110, wave 20", 65)),
    C128: ((1, 0, "classic, wave 1", 95), (12, 0, "classic, wave 12", 75), (20, 0, "classic, wave 20", 65),
           (20, 1, "Conway Life, wave 20", 65), (20, 2, "HighLife, wave 20", 65),
           (20, 3, "rule 30, wave 20", 85), (20, 4, "rule 110, wave 20", 85)),
}


def detected(m, start):
    """What the program found: a C128 (whose border then runs at 2 MHz) or not."""
    return ", a C128: %s" % ("yes" if m.peek("video.c128") else "no")


def main():
    work = ROOT / "build" / "c64"
    garbage_disk = work / "test-garbage.d64"
    blank_disk(garbage_disk)
    # a disk whose score file holds what was never a table of scores
    junk = work / "railgunner.sco"
    junk.write_bytes(bytes([1, 8]) + bytes([42] + [1] * 120))
    subprocess.run(["c1541", "-attach", str(garbage_disk), "-write", str(junk), "railgunner.sco"],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    junk.unlink()
    for machine in (C64, C128):
        print("--", "a C128 in C64 mode (x128 -go64)" if machine.C128 else "a C64 (x64sc)")
        title = checks.pages(machine)
        checks.play(machine, GAMES[machine], detected)
        checks.pause(machine, title)
        checks.saving(machine, DISK, garbage_disk.read_bytes())


if __name__ == "__main__":
    if "--compare" not in sys.argv:
        main()
        sys.exit(0)
    # for `make test-c64`: run when it can be, and compare with what is expected
    if not possible():
        print("the C64 tests in VICE: not run (x64sc, x128 or c1541 is not there)")
        sys.exit(0)
    expected = Path(sys.argv[sys.argv.index("--compare") + 1]).read_text()
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        main()
    (ROOT / "build" / "c64_test.txt").write_text(out.getvalue())
    if out.getvalue() != expected:
        sys.stdout.writelines(difflib.unified_diff(expected.splitlines(True), out.getvalue().splitlines(True),
                                                   "tests/expected/c64.txt", "build/c64_test.txt"))
        sys.exit(1)
    print("all C64 tests passed")
