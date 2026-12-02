#!/usr/bin/env python3
"""Make the Genesis sound data of Rail Gunner: src/genesis/sound_data.p8.

    python3 tools/genesis/make_sound.py

The song and the effects are what tools/nes/make_sound.py makes for the NES
(the MIDI's four voices in patterns of 16 steps; the X16 version's effects,
a frame at a time), as the Genesis's two sound chips want them, so that the
player has nothing to work out: a square wave's period, an FM voice's
octave and number, a volume of 0 to 15, one of three kinds of hiss.
The shot is the X16's own three voices.  The result is checked in, so a
build does not run this.
"""
import importlib.util
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("nes_sound", ROOT / "tools" / "nes" / "make_sound.py")
nes = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(nes)

OUT = ROOT / "src" / "genesis" / "sound_data.p8"
SHOT_FRAMES = 5
SHOT_LOUD = (11, 11)          # the loudest of the shot's pulse and of its noise
SHOT_BODY_LEVEL = 20          # what the FM chip takes off the voice under a shot at its loudest
# the sound generator's three kinds of hiss (4, 5, 6): how often its noise changes, in Hz
HISS_HZ = {4: 6991, 5: 3496, 6: 1748}


def period(hertz):
    """A square wave's period for the sound generator (10 bits), as genesis.tone() has it."""
    return 1023 if hertz < 110 else min(1023, int(111861 / hertz))


def fm(hertz):
    """An FM voice's octave (3 bits) and number (11 bits), as genesis.fm_tone() has them."""
    number = int(hertz * 5039 / 128)
    octave = 0
    while number > 2047:
        number >>= 1
        octave += 1
    return (octave << 11) | number


def body_level(gain, loudest):
    """The level of the FM voice under a shot: the X16's volume falls by half a dB a step."""
    return SHOT_BODY_LEVEL + round((loudest - gain) * 2 / 3)


def hiss(hertz):
    return min(HISS_HZ, key=lambda kind: abs(HISS_HZ[kind] - hertz) / hertz)


def louder(volume):
    """A volume of the NES's data, a little louder: this machine's voices are quieter."""
    return min(15, round(volume * 1.3))


def rows(values, indent="        "):
    values = list(values)
    return ",\n".join(indent + ", ".join("%d" % v for v in values[n:n + 16]) for n in range(0, len(values), 16))


def data(values):
    """Bytes behind a label, which stay in the ROM: an array of bytes has 256 at most."""
    values = list(values)
    return ["    %asm {{"] + ["            dc.b    " + ",".join("%d" % v for v in values[n:n + 16])
                              for n in range(0, len(values), 16)] + ["            even", "    }}"]


def main():
    patterns, orders, bars = nes.song()
    made = nes.effects()
    hz = [440 * 2 ** ((nes.LOWEST + n - 69) / 12) for n in range(nes.NOTES)]
    frames, starts = [], []
    for _, (_, effect) in made:
        starts.append(len(frames) // 5)
        for nes_period, volume, grain, noise in effect:
            tone = period(nes.CLOCK / (nes_period + 1)) if volume else 0
            frames += [tone & 255, tone >> 8, louder(volume),
                       hiss(1789773 / nes.NOISE_PERIODS[grain]) if noise else 0, louder(noise)]
    t = nes.gametank.x16_tables()
    shot = range(SHOT_FRAMES)
    lines = [
        "; Rail Gunner's sound data for the Genesis: made by tools/genesis/make_sound.py",
        "; from \"Punch Your Way Through\" by northivanastan (CC0 1.0) and from the X16",
        "; version's sound effects.  src/genesis/audio_platform.p8 plays it.",
        "",
        "sounddata {",
        "    %option force_output",
        "",
        "    const ubyte BARS = %d                ; the song's length; a bar is 16 steps" % bars,
        "    const ubyte PATTERNS = %d" % len(patterns),
    ]
    for number, (name, _) in enumerate(made):
        lines.append("    const ubyte %s = %d" % (name, number))
    lines += [
        "",
        "    ; a note's pitch, from MIDI note %d up: a square wave's period, and an FM" % nes.LOWEST,
        "    ; voice's octave * 2048 + number, for the note and for the note an octave down",
        "    uword[%d] period = [" % len(hz),
        rows(period(h) for h in hz),
        "    ]",
        "    uword[%d] fm = [" % len(hz),
        rows(fm(h) for h in hz),
        "    ]",
        "    uword[%d] fmBelow = [" % len(hz),
        rows(fm(h / 2) for h in hz),
        "    ]",
        "    ; for each voice (riff, lead, bass, drums) the pattern of each bar",
        "    ubyte[%d] order = [" % (4 * bars),
        rows(n for order in orders for n in order),
        "    ]",
        "    ; an effect: how many frames, what it is not cut off by (bit 7: it has noise),",
        "    ; and the first of its frames",
        "    ubyte[%d] effectFrames = [%s]" % (len(made), ", ".join(str(len(f)) for _, (_, f) in made)),
        "    ubyte[%d] effectRank = [%s]" % (len(made), ", ".join(
            str(priority | (0x80 if any(f[3] for f in effect) else 0)) for _, (priority, effect) in made)),
        "    uword[%d] effectStart = [%s]" % (len(made), ", ".join(str(s) for s in starts)),
        "    ; the shot, a frame at a time: its pulse's period and volume, its noise's kind and",
        "    ; volume; and the voice under it, which falls too: its pitch and its level (what",
        "    ; the FM chip takes off its loudness, in steps of 0.75 dB)",
        "    const ubyte SHOT_FRAMES = %d" % SHOT_FRAMES,
        "    uword[%d] shotPeriod = [%s]" % (SHOT_FRAMES, ", ".join(str(period(nes.hertz(t["shot_pitch"][n]))) for n in shot)),
        "    ubyte[%d] shotVolume = [%s]" % (SHOT_FRAMES, ", ".join(str(round(t["shot_gain"][n] * SHOT_LOUD[0] / 63)) for n in shot)),
        "    ubyte[%d] shotHiss = [%s]" % (SHOT_FRAMES, ", ".join(str(hiss(nes.hertz(t["shot_grain"][n]))) for n in shot)),
        "    ubyte[%d] shotNoise = [%s]" % (SHOT_FRAMES, ", ".join(str(round(t["shot_noise"][n] * SHOT_LOUD[1] / 63)) for n in shot)),
        "    uword[%d] shotBody = [%s]" % (SHOT_FRAMES, ", ".join(str(fm(nes.hertz(t["shot_body"][n]))) for n in shot)),
        "    ubyte[%d] shotBodyLevel = [%s]" % (SHOT_FRAMES, ", ".join(str(body_level(t["shot_body_gain"][n], t["shot_body_gain"][0])) for n in shot)),
        "",
        "    ; a pattern: for each of its 16 steps 0 (nothing begins), 1 (the note ends) or a",
        "    ; note + 2; for the drums 2 is the kick and 3 the snare",
        "    ; (bytes behind a label: &sounddata.patterns)",
        "    patterns:",
    ] + data(n for pattern in patterns for n in pattern) + [
        "    ; a frame of an effect: the tone's period (low, high) and volume, the noise's kind and volume",
        "    frames:",
    ] + data(frames) + [
        "}",
        "",
    ]
    OUT.write_text("\n".join(lines))
    print("%s: %d bars, %d patterns, %d effects" % (OUT.relative_to(ROOT), bars, len(patterns), len(made)))


if __name__ == "__main__":
    main()
