#!/usr/bin/env python3
"""What the NES version plays, read from its writes to the sound registers.

    python3 tools/nes/hear.py [--wave N] [--seconds N] [--image FILE.nes]

nth has no sound: it writes down what is written to the sound chip.  This
starts a game, takes the notes that each channel was given, and compares
the lead and the bass with the MIDI: are they its notes, in its order, and
is a step of the song 5.625 frames whatever the game's speed.
"""
import argparse
import math
import subprocess
import sys
from pathlib import Path

from nth import NTH, ROOT, read_symbols

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_sound  # noqa: E402

IMAGE = ROOT / "build" / "nes" / "rail_gunner.nes"
CHANNELS = {"riff": 0x4000, "lead": 0x4004, "bass": 0x4008}


def midi_of(period, triangle):
    hertz = make_sound.CLOCK / (period + 1) / (2 if triangle else 1)
    return round(69 + 12 * math.log2(hertz / 440))


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--image", default=str(IMAGE))
    parser.add_argument("--wave", type=int, default=1)
    parser.add_argument("--seconds", type=int, default=40)
    args = parser.parse_args()
    image = Path(args.image)
    out = image.parent
    symbols, _ = read_symbols(image)
    script = ["60 poke %x %x" % (symbols["game.selectedWave"], args.wave), "61 pad 80", "64 pad 0"]
    frames = 150 + args.seconds * 60
    for frame in range(150, frames, 150):
        script.append("%d poke %x 3" % (frame, symbols["game.ships"]))
    script.insert(3, "150 pad 80")
    (out / "hear.script").write_text("\n".join(sorted(script, key=lambda line: int(line.split()[0]))) + "\n")
    subprocess.run([str(NTH), str(image), "--script", str(out / "hear.script"), "--frames", str(frames),
                    "--apu", str(out / "hear.apu")], check=True)
    writes = [(int(f), int(r, 16), int(v, 16)) for f, r, v in (line.split() for line in open(out / "hear.apu"))]

    # a note begins where a channel's high period byte is written: the low byte came just before
    played = {}
    for name, base in CHANNELS.items():
        low, notes = 0, []
        for frame, register, value in writes:
            if register == base + 2:
                low = value
            elif register == base + 3:
                notes.append((frame, midi_of(low | ((value & 7) << 8), name == "bass")))
        played[name] = notes
    drums = [frame for frame, register, value in writes if register == 0x400f]

    riff, lead, bass, _ = make_sound.gametank.song_steps()
    wanted = {"lead": lead, "bass": bass}
    for name in ("lead", "bass"):
        steps = sorted(step for step, (note, instrument) in wanted[name].items() if instrument)
        notes = [wanted[name][step][0] + 12 for step in steps]
        got = played[name]
        count = min(len(got), len(notes))
        same = sum(1 for n in range(count) if got[n][1] == notes[n])
        # the frames between two notes against the steps between them
        first = got[0][0]
        late = [got[n][0] - first - (steps[n] - steps[0]) * 5.625 for n in range(count)]
        print("%s: %d notes played, %d of the first %d are the MIDI's; a note is at most %.1f frames from its time" % (
            name, len(got), same, count, max(abs(x) for x in late) if late else 0))
    print("riff: %d notes begun (an effect has its channel at times); drums and effects' noise: %d" % (
        len(played["riff"]), len(drums)))
    print("writes to the sound chip: %d in %d frames" % (len(writes), frames))


if __name__ == "__main__":
    main()
