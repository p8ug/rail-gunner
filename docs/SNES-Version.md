# The SNES version: what differs from the Commander X16's

The SNES version (`make snes`, a 32 KB cartridge image) is built from the same
`src/game.p8` as the others. The rules, the waves, the modes, the scoring, the
weapons and the timings in ticks are the X16's. This lists what the machine
changes, for someone who knows the X16 version and wants to judge whether the
SNES one plays like it.

It has been played in RetroArch and measured in MAME. It has not run on a
console. [NES-Version.md](NES-Version.md) is the same list for the NES; the
two share the narrower arena and their pages of text.

## What changes the play

**The arena is 30 columns wide, not 40**, as on the NES: the SNES picture is
32 tiles wide, and the rails take the first and the last of the 30 that are
used. The rows are the same.

| | X16 | SNES |
|---|---|---|
| Columns the ship and the drones can be in | 38 | 28 |
| The ship's first column | 20 | 15 |
| Patrol columns | 1, 6, 33 | 1, 6, 23 |
| Cells in a row of Rule 30 and Rule 110 | 16 | 11 |
| Columns of those cells | 4 to 34, every second | 4 to 24, every second |

- **Classic.** Trains and patrols have ten columns less to cross, so they
  reach a wall sooner, and the same number of drones is in less room. Nothing
  was changed to make up for that: the drones' numbers and speeds are the
  X16's.
- **Rule 30 and Rule 110.** A row is 11 cells, not 16, so the patterns that
  grow are narrower and are other patterns than the X16's from the same seed.
  The seed of five cells begins at one of the first four cells (on the X16 at
  the third to the sixth of 16).
- **Conway Life and HighLife.** The opening patterns are the X16's, moved
  inward: those of the right side are 10 columns further left, those of the
  middle 5. They are closer together, so they meet sooner.

**Speed is the X16's.** Unlike the NES version, this one does not slow down:
in a minute of play at waves 20 and 40, 99% or more of the frames had a tick
of the game, in every mode.

## What changes the look and the sound

- **The picture** is the nearest to the X16's of the three ports. A cell is 8
  by 8 pixels with the X16's tiles in the X16's sixteen colours, and the
  X16's grid of lines is under the arena. The grid's lines are dimmer: 60% of
  the X16's colour, which looked too strong here.
- **28 rows, not 30.** The SNES shows 224 lines. They are the game's rows 1
  to 28, which is everything that is drawn: the HUD's two lines are the first
  and the last row of the picture, with no margin, and a television may cut
  into them.
- **Blasts.** A volatile drone's blast is drawn round, with a ball, a thinner
  ring and sparks as it fades, as on the NES. The area it clears is the same
  3 by 3.
- **The HUD** is one line above the arena (score, wave, ships) and one below
  (chain, power, ammunition), laid out for 32 characters.
- **The pages** (title and menu, high scores, controls and credits, results,
  initials) are the NES version's: the X16's content in fewer characters to
  a line, with headings in blue where the X16 has cyan.
- **The music** is the same song on four of the sound chip's eight voices: a
  pulse, a square wave, a triangle and noise.
- **The effects** are the X16's tables, a frame at a time. They have voices of
  their own, so they take nothing from the song, with one exception: the chip
  has one rate for all its noise, so the drums give way while an effect has
  noise.
- **The shot** is the X16's three voices (a pulse that falls, a sawtooth
  under it, a burst of noise). Its pulse has one width; the X16's changes.
  While a blast or another effect with noise sounds, the shot is without its
  burst.

## Controls and saved scores

| Action | SNES controller |
|---|---|
| Move | D-pad |
| Fire, or activate the selected title choice | B, A or Y |
| Pause or resume | Start |
| Go back, or return to the title from play | Select |

The pages name the buttons as the NES version does ("A / B FIRE", "A OPEN").
There is nowhere to exit to from the main menu. The attract demo starts after
12 idle seconds as on the X16.

The high scores are kept in the cartridge's battery RAM (an emulator's save
file). An X16 or Ion Break score file cannot be carried over.
