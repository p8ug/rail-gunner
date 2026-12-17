#!/usr/bin/env python3
"""Make the Picocomputer 6502 version's sound data of Rail Gunner: src/rp6502/sound_data.p8.

    python3 tools/rp6502/make_sound.py

The same song, effects and shot as the host version's (tools/host/make_sound.py, from
the MEGA65 version's tables and volumes), for the machine's sound generator
(rp6502_sound): a pitch is in thirds of a hertz, which is what the generator has, and a
volume is 0 to 15, as loud as the host's.  The generator's noise is new at every sample
whatever the channel's pitch, so the noise has no pitches here.

A volume reaches the generator as a level of a channel's envelope (0 loudest, 15
silent), which the generator makes louder or quieter at once.  The levels are not
evenly loud: `level` is, for each volume, the level whose loudness is nearest to that
volume's share of full loudness, by LOUDNESS, which is what rp6502-emu 0.45 recorded
of a square wave at each level (the root of the mean square of a frame).

The result is checked in, so a build does not run this.
"""
import importlib.util
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("host_sound", ROOT / "tools" / "host" / "make_sound.py")
host = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(host)
m65 = host.m65
nes = host.nes

OUT = ROOT / "src" / "rp6502" / "sound_data.p8"

# a square wave's loudness at each level of the envelope, 0 to 15
LOUDNESS = [8182, 6520, 5369, 4539, 3835, 3260, 2749, 2333, 1949, 1598, 1278, 990, 703, 447, 223, 0]


def thirds(hertz):
    """A pitch in thirds of a hertz."""
    value = max(1, round(hertz * 3))
    assert value <= 0xffff, hertz
    return value


def level(volume):
    """The envelope's level for a volume of 0 to 15."""
    if volume == 0:
        return 15
    want = LOUDNESS[0] * volume / 15
    return min(range(16), key=lambda n: abs(LOUDNESS[n] - want))


def main():
    patterns, orders, bars = nes.song()
    made = nes.effects()
    pitches = [thirds(440 * 2 ** ((nes.LOWEST + n - 69) / 12)) for n in range(nes.NOTES)]
    tone, toneVolume, humVolume, starts = [], [], [], []
    for _, (_, effect) in made:
        starts.append(len(tone))
        for period, volume, grain, hiss in effect:
            tone.append(thirds(nes.CLOCK / (period + 1)) if volume else 0)
            toneVolume.append(m65.level(volume * 3))
            humVolume.append(m65.level(hiss * 3))
    t = nes.gametank.x16_tables()
    shot = range(m65.SHOT_FRAMES)
    lines = [
        "; Rail Gunner's sound data for the Picocomputer 6502 (its sound generator): made",
        "; by tools/rp6502/make_sound.py from \"Punch Your Way Through\" by northivanastan",
        "; (CC0 1.0) and from the X16 version's sound effects.  src/rp6502/audio_platform.p8",
        "; plays it.  A pitch is in thirds of a hertz, a volume 0 to 15 (`level` is the",
        "; generator's level for it).",
        "",
        "sounddata {",
        "    const ubyte BARS = %d                ; the song's length; a bar is 16 steps" % bars,
        "    const ubyte PATTERNS = %d" % len(patterns),
        "    const ubyte BASS_VOLUME = %d" % m65.level(m65.BASS_VOLUME),
    ]
    for number, (name, _) in enumerate(made):
        lines.append("    const ubyte %s = %d" % (name, number))
    lines += [""]
    lines += host.array("ubyte", "level", (level(v) for v in range(16)),
                        "the envelope's level for a volume: 0 loudest, 15 silent")
    lines += host.array("uword", "pitch", pitches, "a note's pitch, from MIDI note %d up" % nes.LOWEST)
    lines += host.array("ubyte", "shape", (m65.level(v) for v in m65.SHAPE),
                        "the loudness of a note's 16 frames: the riff plucked, the lead held")
    lines += host.array("ubyte", "drumVolume", (m65.level(v) for v in m65.DRUM_VOLUME),
                        "the kick and the snare, a frame at a time: the noise's volume")
    lines += host.array("ubyte", "order", (n for order in orders for n in order),
                        "for each voice (riff, lead, bass, drums) the pattern of each bar")
    lines += [
        "    ; a pattern: for each of its 16 steps 0 (nothing begins), 1 (the note ends) or a",
        "    ; note + 2; for the drums 2 is the kick and 3 the snare",
        "    ; (bytes behind a label: &sounddata.patterns)",
        "    patterns:",
    ]
    lines += m65.data([n for pattern in patterns for n in pattern])
    lines += [
        "    ; an effect: how many frames, what it is not cut off by (bit 7: it has noise),",
        "    ; and the first of its frames",
        "    ubyte[%d] effectFrames = [%s]" % (len(made), ", ".join(str(len(f)) for _, (_, f) in made)),
        "    ubyte[%d] effectRank = [%s]" % (len(made), ", ".join(
            str(priority | (0x80 if any(f[3] for f in effect) else 0)) for _, (priority, effect) in made)),
        "    ubyte[%d] effectStart = [%s]" % (len(made), ", ".join(str(s) for s in starts)),
    ]
    lines += host.array("uword", "frameTone", tone, "the effects' frames: the tone's pitch and volume, the noise's volume")
    lines += host.array("ubyte", "frameToneVolume", toneVolume)
    lines += host.array("ubyte", "frameNoiseVolume", humVolume)
    lines += [
        "    ; the shot, a frame at a time: its pulse's pitch and volume, its sawtooth's, its",
        "    ; noise's volume",
        "    const ubyte SHOT_FRAMES = %d" % m65.SHOT_FRAMES,
        "    uword[%d] shotPitch = [%s]" % (m65.SHOT_FRAMES, ", ".join(str(thirds(nes.hertz(t["shot_pitch"][n]))) for n in shot)),
        "    ubyte[%d] shotVolume = [%s]" % (m65.SHOT_FRAMES, ", ".join(str(m65.level(t["shot_gain"][n] * m65.SHOT_LOUD[0] / 63)) for n in shot)),
        "    uword[%d] shotBody = [%s]" % (m65.SHOT_FRAMES, ", ".join(str(thirds(nes.hertz(t["shot_body"][n]))) for n in shot)),
        "    ubyte[%d] shotBodyVolume = [%s]" % (m65.SHOT_FRAMES, ", ".join(str(m65.level(t["shot_body_gain"][n] * m65.SHOT_LOUD[1] / 63)) for n in shot)),
        "    ubyte[%d] shotNoise = [%s]" % (m65.SHOT_FRAMES, ", ".join(str(m65.level(t["shot_noise"][n] * m65.SHOT_LOUD[2] / 63)) for n in shot)),
        "}",
        "",
    ]
    OUT.parent.mkdir(exist_ok=True)
    OUT.write_text("\n".join(lines))
    print("%s: %d bars, %d patterns, %d effects, %d effect frames" % (
        OUT.relative_to(ROOT), bars, len(patterns), len(made), len(tone)))


if __name__ == "__main__":
    main()
