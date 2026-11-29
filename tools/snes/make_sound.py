#!/usr/bin/env python3
"""Make the SNES sound data of Rail Gunner: src/snes/sound_data.p8.

    python3 tools/snes/make_sound.py

The song and the effects are what tools/nes/make_sound.py makes for the NES
(the MIDI's four voices in patterns of 16 steps; the X16 version's effects,
a frame at a time; the shot is the X16's with all three of its voices), as the SNES library's sound wants them: a pitch is
2.048 times the frequency in Hz, a volume is 0 to 127, and the noise has a
rate of 0 to 31.  The result is checked in, so a build does not run this.
"""
import importlib.util
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("nes_sound", ROOT / "tools" / "nes" / "make_sound.py")
nes = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(nes)

OUT = ROOT / "src" / "snes" / "sound_data.p8"
SHOT_FRAMES = 5
SHOT_LOUD = (28, 36, 24)    # the loudest of the shot's pulse, sawtooth and noise
LOUD = 3                    # a volume of the NES's 0 to 15, times this
# what the sound chip's noise rates are, in Hz
NOISE_HZ = [0, 16, 21, 25, 31, 42, 50, 63, 83, 100, 125, 167, 200, 250, 333, 400, 500, 667, 800, 1000,
            1300, 1600, 2000, 2700, 3200, 4000, 5300, 6400, 8000, 10700, 16000, 32000]


def pitch(hertz):
    return max(1, min(16383, round(hertz * 2.048)))


def noise_rate(nes_period):
    """The rate that is nearest to the NES's noise of that period (0 to 15)."""
    hertz = 1789773 / nes.NOISE_PERIODS[nes_period]
    return min(range(1, 32), key=lambda rate: abs(NOISE_HZ[rate] - hertz) / hertz)


def rows(values, indent="        "):
    values = list(values)
    return ",\n".join(indent + ", ".join("%d" % v for v in values[n:n + 16]) for n in range(0, len(values), 16))


def data(values):
    """Bytes behind a label: an array of bytes has 256 at most."""
    values = list(values)
    return ["    %asm {{"] + ["        .byte " + ",".join("%d" % v for v in values[n:n + 16])
                              for n in range(0, len(values), 16)] + ["    }}"]


def main():
    patterns, orders, bars = nes.song()
    made = nes.effects()
    pitches = [pitch(440 * 2 ** ((nes.LOWEST + n - 69) / 12)) for n in range(nes.NOTES)]
    frames, starts = [], []
    for _, (_, effect) in made:
        starts.append(len(frames) // 5)
        for period, volume, grain, hiss in effect:
            tone = pitch(nes.CLOCK / (period + 1)) if volume else 0
            frames += [tone & 255, tone >> 8, volume * LOUD, noise_rate(grain) if hiss else 0, hiss * LOUD]
    # The shot is the X16's own, on voices of its own: a pulse that falls, a sawtooth
    # under it and a burst of noise, five frames.
    t = nes.gametank.x16_tables()
    shot = range(SHOT_FRAMES)
    shot_noise_hz = [nes.hertz(t["shot_grain"][n]) for n in shot]
    shot_rate = [min(range(1, 32), key=lambda rate: abs(NOISE_HZ[rate] - hz) / hz) for hz in shot_noise_hz]
    lines = [
        "; Rail Gunner's sound data for the SNES: made by tools/snes/make_sound.py from",
        "; \"Punch Your Way Through\" by northivanastan (CC0 1.0) and from the X16",
        "; version's sound effects.  src/snes/audio_platform.p8 plays it.",
        "",
        "sounddata {",
        "    const ubyte BARS = %d                ; the song's length; a bar is 16 steps" % bars,
        "    const ubyte PATTERNS = %d" % len(patterns),
    ]
    for number, (name, _) in enumerate(made):
        lines.append("    const ubyte %s = %d" % (name, number))
    lines += [
        "",
        "    ; a note's pitch as snes.tone() takes it, from MIDI note %d up" % nes.LOWEST,
        "    uword[%d] pitch = [" % len(pitches),
        rows(pitches),
        "    ]",
        "    ; for each voice (riff, lead, bass, drums) the pattern of each bar",
        "    ubyte[%d] order = [" % (4 * bars),
        rows(n for order in orders for n in order),
        "    ]",
        "    ; a pattern: for each of its 16 steps 0 (nothing begins), 1 (the note ends) or a",
        "    ; note + 2; for the drums 2 is the kick and 3 the snare",
        "    ; (bytes behind a label: &sounddata.patterns)",
        "    patterns:",
    ] + data(n for pattern in patterns for n in pattern) + [
        "    ; an effect: how many frames, what it is not cut off by (bit 7: it has noise),",
        "    ; and the first of its frames",
        "    ubyte[%d] effectFrames = [%s]" % (len(made), ", ".join(str(len(f)) for _, (_, f) in made)),
        "    ubyte[%d] effectRank = [%s]" % (len(made), ", ".join(
            str(priority | (0x80 if any(f[3] for f in effect) else 0)) for _, (priority, effect) in made)),
        "    uword[%d] effectStart = [%s]" % (len(made), ", ".join(str(s) for s in starts)),
        "    ; a frame: the tone's pitch (low, high) and volume, the noise's rate and volume",
        "    frames:",
    ] + data(frames) + [
        "    ; the shot, a frame at a time: its pulse's pitch and volume, its sawtooth's, its",
        "    ; noise's rate and volume",
        "    const ubyte SHOT_FRAMES = %d" % SHOT_FRAMES,
        "    uword[%d] shotPitch = [%s]" % (SHOT_FRAMES, ", ".join(str(pitch(nes.hertz(t["shot_pitch"][n]))) for n in shot)),
        "    ubyte[%d] shotVolume = [%s]" % (SHOT_FRAMES, ", ".join(str(round(t["shot_gain"][n] * SHOT_LOUD[0] / 63)) for n in shot)),
        "    uword[%d] shotBody = [%s]" % (SHOT_FRAMES, ", ".join(str(pitch(nes.hertz(t["shot_body"][n]))) for n in shot)),
        "    ubyte[%d] shotBodyVolume = [%s]" % (SHOT_FRAMES, ", ".join(str(round(t["shot_body_gain"][n] * SHOT_LOUD[1] / 63)) for n in shot)),
        "    ubyte[%d] shotRate = [%s]" % (SHOT_FRAMES, ", ".join(str(r) for r in shot_rate)),
        "    ubyte[%d] shotNoise = [%s]" % (SHOT_FRAMES, ", ".join(str(round(t["shot_noise"][n] * SHOT_LOUD[2] / 63)) for n in shot)),
        "}",
        "",
    ]
    OUT.write_text("\n".join(lines))
    print("%s: %d bars, %d patterns, %d effects, %d bytes" % (
        OUT.relative_to(ROOT), bars, len(patterns), len(made),
        2 * len(pitches) + 4 * bars + 16 * len(patterns) + 4 * len(made) + len(frames)))


if __name__ == "__main__":
    main()
