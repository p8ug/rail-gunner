#!/usr/bin/env python3
"""What the Picocomputer 6502 version plays, from rp6502-emu's recording of its sound.

    python3 tools/rp6502/hear.py [--wave N] [--seconds N] [--keep FILE.wav] [--fire]

A game is started and left alone (nothing fires, so no effect sounds), and the
emulator records the sound.  For every note of the MIDI's lead and bass this
looks at the recording where the note should be: is the note's pitch there,
louder than the notes a semitone and two beside it.  That is the notes, their
order and the song's time at once.  It also says how loud the recording is;
--fire holds the fire button, so that the effects sound too (some notes are then
not found under them).  The same as tools/genesis/hear.py, for this machine.

The emulator's script is its only clock, so two runs with the same keys are the
same: one reads the song's step every frame, to find the frame in which the song
begins, and one records the sound (in pieces of 150 frames, with the ships set
to 3 between them, so that the game does not end).
"""
import argparse
import shutil
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tests"))
sys.path.insert(0, str(ROOT / "tools" / "nes"))
import rp6502_test as machine       # noqa: E402
import make_sound as nes_sound      # noqa: E402

FRAME = 1 / 60              # seconds
STEP = 5.625                # frames
BOOT = 90
PIECE = 150


def level(samples, rate, hertz):
    """How much of a frequency is in the samples."""
    n = numpy.arange(len(samples))
    window = numpy.hanning(len(samples))
    return abs(numpy.sum(samples * window * numpy.exp(-2j * numpy.pi * hertz * n / rate))) / len(samples)


def script(args, frames, record):
    """The lines of a run: space pressed in frame BOOT for 4 frames, which starts
    a game and its song, and from that frame on either a line of the song's step
    every frame or the recording, a piece at a time."""
    at = machine.SYMBOLS
    events = {BOOT: ["poke ram:$%x $%02x" % (at["game.selectedWave"], args.wave), "press space"],
              BOOT + 4: [] if args.fire else ["release space"]}
    for frame in range(BOOT + PIECE, frames, PIECE):
        events.setdefault(frame, []).append("poke ram:$%x 3" % at["game.ships"])
    lines = ["seed 1", "run %d" % (BOOT - 1)]
    marks = sorted(events) + [frames]
    for piece, (frame, end) in enumerate(zip(marks, marks[1:])):
        lines += events[frame]
        if record:
            lines.append('wav "piece%03d.wav" %d' % (piece, end - frame))
        else:
            for _ in range(end - frame):
                lines.append("run 1")
                for name in ("audio.playing", "audio.bar", "audio.step", "game.phase"):
                    lines.append("dump ram:$%x 1" % at[name])
    return "\n".join(lines) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--wave", type=int, default=1)
    parser.add_argument("--seconds", type=int, default=40)
    parser.add_argument("--keep")
    parser.add_argument("--fire", action="store_true", help="hold the fire button: the effects sound too")
    args = parser.parse_args()
    if machine.EMULATOR is None:
        sys.exit("rp6502-emu is not there")
    frames = 200 + args.seconds * 60
    command = [machine.EMULATOR, str(machine.PROGRAM), "--script", "-", "--memseed", str(machine.MEMSEED)]
    work = Path(tempfile.mkdtemp(prefix="rg_hear."))
    out = subprocess.run(command + ["--mute"], input=script(args, frames, False), capture_output=True,
                         text=True, cwd=work, check=True).stdout.split()
    values = [int(v, 16) for v in out]
    log = [values[n:n + 4] for n in range(0, len(values), 4)]
    subprocess.run(command, input=script(args, frames, True), capture_output=True, text=True, cwd=work, check=True)
    pieces = sorted(work.glob("piece*.wav"))
    rate = wave.open(str(pieces[0])).getframerate()
    parts = []
    for path in pieces:
        w = wave.open(str(path))
        data = numpy.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(float)
        parts.append(data.reshape(-1, w.getnchannels()).mean(axis=1))
    samples = numpy.concatenate(parts)
    if args.keep:
        with wave.open(args.keep, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(rate)
            w.writeframes(samples.astype("<i2").tobytes())
    shutil.rmtree(work)
    # the log's and the recording's first frame is the one in which the button was pressed
    offset = BOOT
    first = next(n for n in range(1, len(log)) if log[n][0] and log[n][1] == 0 and log[n][2] == 1 and log[n - 1][2] == 0)
    ticks = sum(1 for a, b in zip(log[first:], log[first + 1:]) if a[3] != b[3])
    print("the song begins in frame %d; %d ticks of the game in the %d frames after it" % (
        first + offset, ticks, len(log) - first))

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
