#!/usr/bin/env python3
"""Make the MEGA65 sound data of Rail Gunner: src/mega65/sound_data.p8.

    python3 tools/mega65/make_sound.py

The song and the effects are what tools/nes/make_sound.py makes for the NES
(the MIDI's four voices in patterns of 16 steps; the X16 version's effects,
a frame at a time; the shot is the X16's with all three of its voices), as
the SIDs want them, so that the player does not compute: a pitch is what a
voice's frequency register takes (16.78 times the frequency in Hz, for the
SIDs' clock of 1 MHz), a volume is the level its envelope holds, 0 to 15.

A SID's noise changes its value each time its shift register is clocked,
which is the frequency register * 1 MHz / 2^20 times a second: the NES's
noise of a period is clocked 1789773 / period times a second, the SNES's at
its rate.  So a noise's "pitch" here is that rate * 1.048576.

The volumes are the SNES version's (0 to 127, its effects at three times the
NES's 0 to 15) at 15/45: the loudest effect is 15.

The result is checked in, so a build does not run this.
"""
import importlib.util
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("nes_sound", ROOT / "tools" / "nes" / "make_sound.py")
nes = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(nes)

OUT = ROOT / "src" / "mega65" / "sound_data.p8"
SID_CLOCK = 1000000
SHOT_FRAMES = 5
SNES_SCALE = 15 / 45        # a volume of the SNES version's, as a SID's level
SHOT_LOUD = (28, 36, 24)    # the SNES version's loudest of the shot's pulse, sawtooth and noise
# the SNES version's riff (plucked) and lead (held), the loudness of a note's 16 frames
SHAPE = [21, 21, 18, 15, 15, 12, 12, 9, 9, 9, 6, 6, 6, 3, 3, 3,
         27, 27, 24, 24, 24, 21, 21, 21, 18, 18, 18, 18, 15, 15, 15, 15]
BASS_VOLUME = 40
# the SNES version's kick and snare, a frame at a time: its noise's rate (an index of
# NOISE_HZ) and volume
SNES_NOISE_HZ = [0, 16, 21, 25, 31, 42, 50, 63, 83, 100, 125, 167, 200, 250, 333, 400, 500, 667, 800, 1000,
                 1300, 1600, 2000, 2700, 3200, 4000, 5300, 6400, 8000, 10700, 16000, 32000]
DRUM_RATE = [25, 22, 21, 19, 19, 19, 30, 30, 29, 29, 28, 28]
DRUM_VOLUME = [36, 27, 18, 9, 3, 0, 30, 27, 21, 15, 9, 3]


def pitch(hertz, clock=SID_CLOCK):
    """A tone's frequency register."""
    return max(1, min(65535, round(hertz * (1 << 24) / clock)))


def noise(hertz, clock=SID_CLOCK):
    """A noise's frequency register, for a noise clocked this many times a second."""
    return max(1, min(65535, round(hertz * (1 << 20) / clock)))


def level(snes_volume):
    return min(15, round(snes_volume * SNES_SCALE))


def rows(values, indent="        "):
    values = list(values)
    return ",\n".join(indent + ", ".join("%d" % v for v in values[n:n + 16]) for n in range(0, len(values), 16))


def data(values):
    """Bytes behind a label: an array of bytes has 256 at most."""
    values = list(values)
    return ["    %asm {{"] + ["        .byte " + ",".join("%d" % v for v in values[n:n + 16])
                              for n in range(0, len(values), 16)] + ["    }}"]


def main(out=OUT, clock=SID_CLOCK, machine="the MEGA65", made_by="tools/mega65/make_sound.py",
         player="src/mega65/audio_platform.p8"):
    """Write the data; tools/c64/make_sound.py calls this for the C64's SID and its clock."""
    def pitch(hertz):
        return globals()["pitch"](hertz, clock)

    def noise(hertz):
        return globals()["noise"](hertz, clock)
    patterns, orders, bars = nes.song()
    made = nes.effects()
    pitches = [pitch(440 * 2 ** ((nes.LOWEST + n - 69) / 12)) for n in range(nes.NOTES)]
    frames, starts = [], []
    for _, (_, effect) in made:
        starts.append(len(frames) // 6)
        for period, volume, grain, hiss in effect:
            tone = pitch(nes.CLOCK / (period + 1)) if volume else 0
            hum = noise(1789773 / nes.NOISE_PERIODS[grain]) if hiss else 0
            frames += [tone & 255, tone >> 8, level(volume * 3), hum & 255, hum >> 8, level(hiss * 3)]
    t = nes.gametank.x16_tables()
    shot = range(SHOT_FRAMES)
    lines = [
        "; Rail Gunner's sound data for %s: made by %s from" % (machine, made_by),
        "; \"Punch Your Way Through\" by northivanastan (CC0 1.0) and from the X16",
        "; version's sound effects.  %s plays it.  A pitch is" % player,
        "; what a SID voice's frequency register takes, a volume 0 to 15.",
        "",
        "sounddata {",
        "    const ubyte BARS = %d                ; the song's length; a bar is 16 steps" % bars,
        "    const ubyte PATTERNS = %d" % len(patterns),
        "    const ubyte BASS_VOLUME = %d" % level(BASS_VOLUME),
    ]
    for number, (name, _) in enumerate(made):
        lines.append("    const ubyte %s = %d" % (name, number))
    lines += [
        "",
        "    ; a note's pitch, from MIDI note %d up" % nes.LOWEST,
        "    uword[%d] pitch = [" % len(pitches),
        rows(pitches),
        "    ]",
        "    ; the loudness of a note's 16 frames: the riff plucked, the lead held",
        "    ubyte[32] shape = [",
        rows(level(v) for v in SHAPE),
        "    ]",
        "    ; the kick and the snare, a frame at a time: the noise's pitch and volume",
        "    uword[%d] drumPitch = [%s]" % (len(DRUM_RATE), ", ".join(str(noise(SNES_NOISE_HZ[r])) for r in DRUM_RATE)),
        "    ubyte[%d] drumVolume = [%s]" % (len(DRUM_VOLUME), ", ".join(str(level(v)) for v in DRUM_VOLUME)),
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
        "    ; a frame, six bytes: the tone's pitch (low, high) and volume, the noise's",
        "    ; pitch (low, high) and volume",
        "    frames:",
    ] + data(frames) + [
        "    ; the shot, a frame at a time: its pulse's pitch and volume, its sawtooth's, its",
        "    ; noise's pitch and volume",
        "    const ubyte SHOT_FRAMES = %d" % SHOT_FRAMES,
        "    uword[%d] shotPitch = [%s]" % (SHOT_FRAMES, ", ".join(str(pitch(nes.hertz(t["shot_pitch"][n]))) for n in shot)),
        "    ubyte[%d] shotVolume = [%s]" % (SHOT_FRAMES, ", ".join(str(level(t["shot_gain"][n] * SHOT_LOUD[0] / 63)) for n in shot)),
        "    uword[%d] shotBody = [%s]" % (SHOT_FRAMES, ", ".join(str(pitch(nes.hertz(t["shot_body"][n]))) for n in shot)),
        "    ubyte[%d] shotBodyVolume = [%s]" % (SHOT_FRAMES, ", ".join(str(level(t["shot_body_gain"][n] * SHOT_LOUD[1] / 63)) for n in shot)),
        "    uword[%d] shotNoisePitch = [%s]" % (SHOT_FRAMES, ", ".join(str(noise(nes.hertz(t["shot_grain"][n]))) for n in shot)),
        "    ubyte[%d] shotNoise = [%s]" % (SHOT_FRAMES, ", ".join(str(level(t["shot_noise"][n] * SHOT_LOUD[2] / 63)) for n in shot)),
        "}",
        "",
    ]
    out.parent.mkdir(exist_ok=True)
    out.write_text("\n".join(lines))
    print("%s: %d bars, %d patterns, %d effects, %d bytes" % (
        out.relative_to(ROOT), bars, len(patterns), len(made),
        2 * len(pitches) + 32 + 36 + 4 * bars + 16 * len(patterns) + 4 * len(made) + len(frames)))


if __name__ == "__main__":
    main()
