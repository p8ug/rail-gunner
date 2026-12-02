"""The checks that the NES, the SNES and the Genesis version share: tests/nes_test.py,
tests/snes_test.py and tests/genesis_test.py give them a machine to run on.

They are the checks of tests/gametank_test.py, as far as these machines can
be asked: the pages of the menu, the settings, the demo, a short game in
every mode and its speed, pause, the end of a game and the saved scores.
Each prints a line; a page is checked by the CRC of what is on the screen.

A machine here is a program that is run from its start for some frames
(neither harness can be talked to while it runs): Machine keeps what is
pressed and written at which frame, and runs all of it again whenever
something is asked.
"""
import shutil
import tempfile
from pathlib import Path

BOOT = 90               # frames until the title page waits (a machine may have its own)
INTRO = 84              # from the button to play, past the wave's banner
STEERING = [("FIRE",), ("FIRE", "LEFT"), ("FIRE",), ("FIRE", "RIGHT"),
            ("FIRE", "UP"), ("FIRE", "RIGHT"), ("FIRE", "DOWN"), ("FIRE", "LEFT")]


def yes(value):
    return "yes" if value else "NO"


class Machine:
    """What the two harnesses have in common.  A subclass has execute(), which runs
    the program for self.frame frames with self.events and returns, for every frame,
    the bytes at the watched addresses, and the CRC of the screen at the end."""

    BOOT = BOOT             # frames until the title page waits
    BIG_ENDIAN = False      # a 68000 has a number's high byte first
    BACK = "SELECT"         # the button that goes back (the Genesis has no Select)

    def __init__(self, save=None):
        self.events = []        # (frame, "pad", buttons) or (frame, "poke", address, value)
        self.frame = 0
        self.work = Path(tempfile.mkdtemp(prefix="rg_test."))
        self.first_save = save  # the battery's file when the machine is switched on
        self.last = None

    def close(self):
        shutil.rmtree(self.work, ignore_errors=True)

    def run(self, frames):
        self.frame += frames

    def hold(self, *buttons):
        self.events.append((self.frame + 1, "pad", buttons))

    def tap(self, button, times=1, frames=4, pause=7):
        for _ in range(times):
            self.hold(button)
            self.run(frames)
            self.hold()
            self.run(pause)

    def poke(self, name, value, count=1):
        for n in range(count):
            shift = 8 * (count - 1 - n) if self.BIG_ENDIAN else 8 * n
            self.events.append((self.frame + 1, "poke", self.address(name) + n, (value >> shift) & 255))

    def rows(self, *names):
        """The named bytes after every frame up to now (name, or (name, offset))."""
        addresses = [self.address(n) if isinstance(n, str) else self.address(n[0]) + n[1] for n in names]
        return self.execute(addresses)[0]

    def peek(self, name, count=1, offset=0):
        """A variable as a number: count bytes, the low byte first."""
        row = self.rows(*[(name, offset + n) for n in range(count)])[-1]
        return int.from_bytes(bytes(row), "big" if self.BIG_ENDIAN else "little")

    def crc(self):
        return "%08x" % self.execute([])[1]

    def keep_save(self, path):
        """The battery's file as it is now."""
        self.execute([])
        shutil.copy(self.saved, path)

    # -- the game

    def start_game(self, wave=1, mode=0):
        """From the title page into play, past the wave's banner."""
        self.poke("game.selectedWave", wave, 2)
        self.poke("game.mode", mode)
        self.tap("FIRE")
        self.run(INTRO)

    def play(self, frames, step=150):
        """Hold fire and steer about.  Returns the ticks of the game and the frames
        in which it was playing (not showing a banner, and not after a lost ship)."""
        start = self.frame
        for n in range(frames // step):
            self.hold(*STEERING[n % len(STEERING)])
            self.poke("game.ships", 3)          # the game does not end
            self.run(step)
        self.hold()
        rows = self.rows("game.phase", "game.waveIntro", "game.shipLost")[start:]
        ticks = playing = 0
        for a, b in zip(rows, rows[1:]):
            if a[1] or a[2] or b[1] or b[2]:
                continue
            playing += 1
            # (the count of ticks is looked at once a frame: it has moved by two when
            # the tick before began just after its frame was looked at; it begins
            # anew with a wave, which is no tick)
            step = (b[0] - a[0]) & 255
            ticks += step if step <= 2 else 1
        return ticks, playing

    def ticks(self, start, end):
        rows = self.rows("game.phase")[start:end]
        return sum(1 for a, b in zip(rows, rows[1:]) if a != b)

    def lose_a_game(self, score):
        """A game that ends with this score: the last ship is lost."""
        self.start_game(1, 0)
        self.run(60)
        self.poke("game.points", score, 4)
        self.poke("game.ships", 1)
        self.poke("game.shipLost", 1)
        self.run(120)


def pages(new):
    m = new()
    m.run(m.BOOT)
    title = m.crc()
    print("title page:", title)
    m.tap("DOWN", 5)
    m.tap("FIRE")
    print("high scores page, empty:", m.crc())
    m.tap("FIRE")
    m.tap("DOWN")
    m.tap("FIRE")
    print("help page:", m.crc())
    m.tap("FIRE")
    print("back on the title page:", yes(m.peek("game.menuPage") == 0))

    # the settings: MODE is the second row, STARTING WAVE the third
    m.tap("UP", 6)
    m.tap("DOWN")
    m.tap("RIGHT")
    print("mode changed:", yes(m.peek("game.mode") == 1))
    m.tap("LEFT", 2)
    print("mode wraps around:", yes(m.peek("game.mode") == 4))
    m.tap("RIGHT")
    m.tap("DOWN")
    m.tap("RIGHT", 3)
    print("starting wave changed:", yes(m.peek("game.selectedWave", 2) == 4))
    m.tap(m.BACK)
    print("%s does not leave the title page:" % m.BACK, yes(m.peek("game.menuPage") == 0))

    # nothing pressed for 12 seconds: the demo
    m.tap("LEFT", 3)
    m.tap("UP", 3)
    m.run(760)
    print("demo starts:", yes(m.peek("game.demoMode") == 1))
    m.tap("FIRE")
    m.run(20)
    print("demo ends at a button:", yes(m.peek("game.demoMode") == 0))
    m.close()
    return title


def play(new, games, also=None):
    """games: (wave, mode, name, percent of full speed that it must reach).
    also(machine, start): more words for a game's line."""
    for wave, mode, name, percent in games:
        m = new()
        m.run(m.BOOT)
        m.start_game(wave, mode)
        start = m.frame
        ticks, playing = m.play(900)
        score = m.peek("game.points", 4) + m.peek("game.wavePoints", 4)
        print("%s: plays %s, scores %s, at least %d%% of full speed %s%s" % (
            name, yes(playing >= 300), yes(score > 0), percent, yes(ticks * 100 >= playing * percent),
            also(m, start) if also else ""))
        m.close()


def pause(new, title):
    m = new()
    m.run(m.BOOT)
    m.start_game(1, 0)
    a = m.frame
    m.run(60)
    m.tap("START")
    b = m.frame
    m.run(60)
    m.tap("START")
    c = m.frame
    m.run(60)
    print("START pauses and resumes:", yes(m.ticks(a, a + 60) > 30 and m.ticks(b, b + 60) < 10 and m.ticks(c, c + 60) > 30))
    m.tap(m.BACK)
    m.run(20)
    print("%s returns to the title page:" % m.BACK, yes(m.crc() == title and m.ticks(m.frame - 15, m.frame) == 0))
    m.close()


def saving(new, save, garbage):
    """save: a file's name for the battery; garbage: what a battery holds that was never saved to."""
    Path(save).unlink(missing_ok=True)
    m = new()
    m.run(m.BOOT)
    m.lose_a_game(12345)
    print("the game ends:", yes(m.peek("game.ships") == 0))
    print("results page:", m.crc())
    m.tap("UP", 1, 20)          # the first letter, a few steps on
    m.tap("FIRE")
    m.run(30)
    print("score in the table:", yes(m.peek("scores.points", 4) == 12345))
    print("saved:", yes(m.peek("scores.last_save_ok") == 1))
    m.keep_save(save)
    m.close()

    m = new(save)
    m.run(m.BOOT)
    print("score still there after a restart:", yes(m.peek("scores.points", 4) == 12345))
    m.lose_a_game(54321)
    m.tap("FIRE")
    m.run(30)
    m.keep_save(save)
    m.close()

    m = new(save)
    m.run(m.BOOT)
    print("both scores after a restart, the higher first:",
          yes(m.peek("scores.points", 4) == 54321 and m.peek("scores.points", 4, 4) == 12345))
    m.close()

    Path(save).write_bytes(garbage)
    m = new(save)
    m.run(m.BOOT)
    print("a battery that was never saved to is an empty table:", yes(m.peek("scores.points", 4) == 0))
    m.lose_a_game(777)
    m.tap("FIRE")
    m.run(30)
    print("and is saved to:", yes(m.peek("scores.points", 4) == 777 and m.peek("scores.last_save_ok") == 1))
    m.close()
