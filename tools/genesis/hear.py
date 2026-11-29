#!/usr/bin/env python3
"""What the Genesis version plays, from MAME's recording of its sound.

    python3 tools/genesis/hear.py [--wave N] [--seconds N] [--keep FILE.wav]

A game is started and left alone (nothing fires, so no effect sounds), and
MAME records the sound chip.  For every note of the MIDI's lead and bass
this looks at the recording where the note should be: is the note's pitch
there, louder than the notes a semitone and two beside it.  That is the
notes, their order and the song's time at once.  It also says how loud the
recording is; --fire holds the fire button, so that the effects sound too
(some notes are then not found under them).
"""
import argparse
import shutil
import sys
import wave
from pathlib import Path

import numpy

import genesis as snes

sys.path.insert(0, str(snes.ROOT / "tools" / "nes"))
import make_sound as nes_sound  # noqa: E402

FRAME = 1 / 59.9228         # seconds
STEP = 5.625                # frames


def recording(work):
    w = wave.open(str(work / "out.wav"))
    rate, channels = w.getframerate(), w.getnchannels()
    samples = numpy.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(float)
    return rate, samples.reshape(-1, channels).mean(axis=1)


def level(samples, rate, hertz):
    """How much of a frequency is in the samples."""
    n = numpy.arange(len(samples))
    window = numpy.hanning(len(samples))
    return abs(numpy.sum(samples * window * numpy.exp(-2j * numpy.pi * hertz * n / rate))) / len(samples)


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--image", default=str(snes.IMAGE))
    parser.add_argument("--wave", type=int, default=1)
    parser.add_argument("--seconds", type=int, default=40)
    parser.add_argument("--keep")
    parser.add_argument("--fire", action="store_true", help="hold the fire button: the effects sound too")
    args = parser.parse_args()
    image = Path(args.image)
    symbols, _ = snes.read_symbols(image)
    at = lambda name: snes.address(symbols, name)
    frames = 200 + args.seconds * 60
    pokes = [(snes.BOOT, at("game.selectedWave") + 1, args.wave)]     # (a word's low byte is its second)
    pokes += [(frame, at("game.ships"), 3) for frame in range(200, frames, 150)]
    watch = [at("audio.playing"), at("audio.bar"), at("audio.step"), at("game.phase")]

    log, _, work = snes.run(image, frames, "111:a,114:" + (",200:a,450:a+left,750:a+right" if args.fire else ""), pokes, watch, sound=True)
    rate, samples = recording(work)
    if args.keep:
        shutil.copy(work / "out.wav", args.keep)
    shutil.rmtree(work)
    # the frame in which the song's first step was played: the step's count goes from 0 to 1
    first = next(n for n in range(1, len(log)) if log[n][0] and log[n][1] == 0 and log[n][2] == 1 and log[n - 1][2] == 0)
    ticks = sum(1 for a, b in zip(log[first:], log[first + 1:]) if a[3] != b[3])
    print("the song begins in frame %d; %d ticks of the game in the %d frames after it" % (first, ticks, len(log) - first))

    _, lead, bass, _ = nes_sound.gametank.song_steps()
    length = nes_sound.song()[2] * 16
    for name, steps, long in (("lead", lead, 0.07), ("bass", bass, 0.15)):
        right = wrong = 0
        worst = []
        for step in sorted(steps):
            note, instrument = steps[step]
            if not instrument or step >= length:
                continue
            start = (first + step * STEP) * FRAME + 0.02
            a, b = int(start * rate), int((start + long) * rate)
            if b > len(samples):
                break
            midi = note + 12
            found = {d: level(samples[a:b], rate, 440 * 2 ** ((midi + d - 69) / 12)) for d in (-2, -1, 0, 1, 2)}
            if max(found, key=found.get) == 0:
                right += 1
            else:
                wrong += 1
                worst.append((step, midi, max(found, key=found.get)))
        print("%s: %d notes of the MIDI looked for, %d heard at their time and pitch, %d not%s" % (
            name, right + wrong, right, wrong, (": " + str(worst[:8])) if worst else ""))
    loud = numpy.abs(samples[int(first * FRAME * rate):])
    print("loudness of the recording (of 32767): mean %d, peak %d; samples at the limit: %.2f%%" % (
        loud.mean(), loud.max(), 100 * numpy.mean(loud >= 32700)))


if __name__ == "__main__":
    main()
