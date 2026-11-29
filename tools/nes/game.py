#!/usr/bin/env python3
"""Play the NES version in nth, the NES without a window, and say how fast it ran.

    python3 tools/nes/game.py [--wave N] [--mode N] [--seconds N] [--cells]
                              [--image FILE.nes] [--shot FILE.png] [--routines]

As tools/gametank/gt.py speed does for the GameTank: from the title page into
a game at that wave and mode, fire held and the ship steered about.  The
speed is the game's ticks for the frames in which it was playing (not
between waves).  The ships are filled up all the time, so that the game does
not end: a lost ship begins the wave again.  --cells clears video.sprites: the ship, the pulses and the
bolts as cells, not as sprites.  --mode: 0 classic, 1 Conway Life, 2 HighLife, 3 rule 30,
4 rule 110.
"""
import argparse
import bisect
import collections
import subprocess
from pathlib import Path

from nth import BLANK, FRAME, NTH, ROOT, picture, read_symbols, spread

IMAGE = ROOT / "build" / "nes" / "rail_gunner.nes"
A, START, UP, DOWN, LEFT, RIGHT = 0x80, 0x10, 0x08, 0x04, 0x02, 0x01
STEERING = [A, A | LEFT, A, A | RIGHT, A | UP, A | RIGHT, A | DOWN, A | LEFT]     # gt.py's
BOOT = 60               # frames until the title page waits
INTRO = 80              # from the button to play, past the wave's banner
STEP = 150
PLAY_BANK = ("game", "lifeField", "screens")     # the blocks of the bank that is in the window during play


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--image", default=str(IMAGE))
    parser.add_argument("--wave", type=int, default=1)
    parser.add_argument("--mode", type=int, default=0)
    parser.add_argument("--seconds", type=int, default=60)
    parser.add_argument("--cells", action="store_true")
    parser.add_argument("--budget", type=int, help="the longest list for a vertical blank, bytes (100)")
    parser.add_argument("--step", type=int, default=STEP, help="frames between changes of the steering (150)")
    parser.add_argument("--shot")
    parser.add_argument("--routines", action="store_true")
    args = parser.parse_args()
    image = Path(args.image)
    out = image.parent
    symbols, labels = read_symbols(image)

    script = []

    def poke(frame, name, value, count=1):
        for n in range(count):
            script.append("%d poke %x %x" % (frame, symbols[name] + n, (value >> (8 * n)) & 255))

    poke(BOOT, "game.selectedWave", args.wave, 2)
    poke(BOOT, "game.mode", args.mode)
    poke(BOOT, "video.sprites", 0 if args.cells else 1)
    if args.budget:
        poke(BOOT, "video.budgetMax", args.budget)
    script += ["%d pad %x" % (BOOT + 1, A), "%d pad 0" % (BOOT + 4)]
    play = BOOT + 4 + INTRO
    frames = args.seconds * 60
    for n in range(frames // args.step):
        script.append("%d pad %x" % (play + n * args.step, STEERING[n % len(STEERING)]))
        poke(play + n * args.step, "game.ships", 3)      # the game does not end: a lost ship begins the wave again
    (out / "nth.script").write_text("\n".join(script) + "\n")

    watch = ["game.phase", "video.streamUsed", "video.starved", "video.hooked", "game.ships",
             "game.waveIntro", "game.shipLost"]
    subprocess.run([str(NTH), str(image), "--script", str(out / "nth.script"),
                    "--idle", "%x-%x" % (symbols["video.vsync"], symbols["video.clearBlasts"] - 1),
                    "--watch", ",".join("%x" % symbols[name] for name in watch),
                    "--frames", str(play + frames), "--from", str(play),
                    "--log", str(out / "nth.log"), "--profile", str(out / "nth.profile"),
                    "--dump", str(out / "nth.dump")], check=True)
    log = [[int(v) for v in line.split()] for line in open(out / "nth.log")][play - 1:]
    # play: not a wave's banner, and not the pause after a ship is lost
    ticks = playing = busy = starved = late = 0
    used = []
    for a, b in zip(log, log[1:]):
        if b[11] or b[12] or a[11] or a[12]:
            continue
        playing += 1
        busy += b[1] + b[2]
        if b[1] + b[2] > FRAME - 300:
            late += 1
        if a[6] != b[6]:
            ticks += 1
            used.append(b[7])
            starved += 1 if b[8] else 0
    print("wave %d, mode %d%s, the vertical blank %s write(): %d ticks in %d frames of play: %.1f%% of full speed" % (
        args.wave, args.mode, ", cells" if args.cells else "",
        "calls" if log[-1][9] else "does not call", ticks, playing, 100 * ticks / max(1, playing)))
    if not ticks:
        return
    print("  cycles for a tick, the vertical blank's routine with them (a frame is %d): %.0f" % (FRAME, busy / ticks))
    print("  frames without a wait: %.0f%%" % (100 * late / playing))
    print("  the last write to the PPU, cycles after the blank began (it ends at %d): %s" % (BLANK, spread([row[4] for row in log])))
    print("  writes after the blank's end: %d" % sum(row[5] for row in log))
    print("  the list's bytes: %s; ticks that left cells for the next: %d of %d" % (spread(used), starved, len(used)))

    labels = [(address, name) for address, name in labels
              if address >= 0xc000 or name.split(".")[0] in PLAY_BANK]
    cycles, calls = collections.Counter(), {}
    starts = [address for address, _ in labels]
    for line in open(out / "nth.profile"):
        address, spent, times = line.split()
        address, spent, times = int(address, 16), int(spent), int(times)
        at = bisect.bisect_right(starts, address) - 1
        name = labels[at][1] if at >= 0 else "?"
        cycles[name] += spent
        if at >= 0 and labels[at][0] == address:
            calls[name] = times
    every = sum(1 for a, b in zip(log, log[1:]) if a[6] != b[6])     # the profile is of all frames from the start of play
    waits = ("video.vsync", "video.waitBlank", "video.present")
    blocks = collections.Counter()
    for name, spent in cycles.items():
        if name not in waits:
            blocks[name.split(".")[0]] += spent
    print("  cycles a tick by block: " + ", ".join("%s %.0f" % (name, spent / every) for name, spent in blocks.most_common(8)))
    for name in ["video.cell", "video.background", "video.sweep", "video.flushCells", "video.drawBlasts", "blank.write",
                 "screens.drawHud", "screens.drawAmmo", "text.score", "text.digits", "video.textOut"]:
        if name in cycles:
            print("    %-18s %6.0f a tick, %5.1f calls a tick, %5.0f a call" % (
                name, cycles[name] / every, calls.get(name, 0) / every, cycles[name] / max(1, calls.get(name, 1))))
    if args.routines:
        total = sum(spent for name, spent in cycles.items() if name not in waits)
        for name, spent in cycles.most_common(30):
            if name not in waits:
                print("  %6.2f%%  %6.0f a tick  %s" % (100 * spent / total, spent / every, name))
    if args.shot:
        picture((out / "nth.dump").read_bytes(), args.shot)


if __name__ == "__main__":
    main()
