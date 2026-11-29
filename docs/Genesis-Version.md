# The Genesis version: what differs from the Commander X16's

The Genesis version (`make genesis`, a 128 KB cartridge image) is built from
the same `src/game.p8` as the others. The rules, the waves, the modes, the
scoring, the weapons and the timings in ticks are the X16's. This lists what
the machine changes, for someone who knows the X16 version and wants to judge
whether the Genesis one plays like it.

It is the nearest of the ports to the X16 version, and it is not finished: it
is slower than it will be (see "Speed"). It has run in MAME only.

## What does not change

**The arena is the X16's 40 columns.** The Genesis picture is 40 tiles wide,
so the ship, the trains, the patrols, the rows of Rule 30 and Rule 110 and
the Life patterns are where they are on the X16. The NES and the SNES
version have 30 columns; this one has none of what follows from that.

The pages (title and menu, high scores, controls and credits, results,
initials) and the HUD are the X16's, line for line and colour for colour,
with the Genesis's buttons named.

## What changes the play

**Speed.** The Genesis's 68000 is fast enough for the game, but the version
is all Prog8, and the compiler's 68000 code is still being made faster.
Percent of full speed in a minute of play, the mean of five runs, with the
compiler of 29 November 2026 (p8p8 `0dc1303`):

| | |
|---|---|
| Classic, wave 1 | 100 |
| Classic, wave 12 | 96 |
| Classic, waves 20 and 40 | 88 to 89 |
| Conway Life, wave 20 | 94 |
| Rule 30 and Rule 110, wave 20 | 82 to 83 |

The game slows as a whole when a tick takes more than a frame; nothing is
left out. The music keeps its tempo. These numbers are expected to rise.

## What changes the look and the sound

- **28 rows, not 30.** The Genesis shows 224 lines. They are the game's rows
  1 to 28, which is everything that is drawn: the HUD's two lines are the
  first and the last row of the picture, with no margin. "DEMO" is in the
  HUD's lower line, where the X16 has it a row below.
- **The picture.** A cell is 8 by 8 pixels with the X16's tiles in the X16's
  sixteen colours (the Genesis has fewer shades of each, so they are a
  little off), and the X16's grid of lines is under the arena, at 60% of its
  brightness as on the SNES.
- **Blasts.** A volatile drone's blast is drawn round, with a ball, a thinner
  ring and sparks as it fades, as on the NES and the SNES. The area it
  clears is the same 3 by 3.
- **The music** is the same song on both of the machine's sound chips: the
  lead on a square wave, the riff and the bass on two FM voices, the drums
  on the noise.
- **The effects** are the X16's tables on a square wave of their own. There
  is one noise for the drums, an effect and the shot: an effect's noise goes
  before the shot's, and the shot's before the drums.
- **The shot** is the X16's three voices: a pulse that falls, a burst of
  noise, and a low FM voice under them, which is struck once where the X16
  has a sawtooth that falls.

## Controls and saved scores

| Action | Genesis controller |
|---|---|
| Move | D-pad |
| Fire, or activate the selected title choice | A or B |
| Pause or resume | Start |
| Go back, or return to the title from play | C (or Mode on a controller of six buttons) |

There is nowhere to exit to from the main menu. The attract demo starts after
12 idle seconds as on the X16.

The high scores are kept in the cartridge's battery RAM (an emulator's save
file). An X16 or Ion Break score file cannot be carried over.
