# The NES version: what differs from the Commander X16's

The NES version (`make nes`, an MMC1 cartridge image) is built from the same
`src/game.p8` as the other two. The rules, the waves, the modes, the scoring,
the weapons and the timings in ticks are the X16's. This lists what the
machine changes, for someone who knows the X16 version and wants to judge
whether the NES one plays like it.

It has been played in RetroArch and measured in `nth`, the NES without a
window in `tools/nes/`. It has not run on a console.

## What changes the play

**The arena is 30 columns wide, not 40.** The NES picture is 32 cells wide,
and the rails take the first and the last of the 30 that are used. The 30 rows
are the same. Everything that follows comes from this:

| | X16 | NES |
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

**Speed.** The NES has under a quarter of the X16's time for a frame, and can only change
part of the picture in each. Percent of full speed over a minute of play:

| | |
|---|---|
| Classic, waves 1 to 6 | 99 to 100 |
| Classic, wave 12 | 94 |
| Classic, waves 20 and 40 | about 80 |
| Conway Life, HighLife, Rule 110, wave 20 | 95 to 98 |
| Rule 30, wave 20 | 92 |

The game slows as a whole when a tick takes more than a frame; nothing is left
out. The music keeps its tempo.

## What changes the look and the sound

- **The picture.** A cell is 8 by 8 pixels, as on the X16, in the NES's
  colours: a tile has one of three colours of its own (white, green, orange),
  and text has one of four for each block of 2 by 2 characters.
- **Sprites.** The ship, the pulses and the bolts are sprites, the rest are
  cells of the grid. The NES shows eight sprites on a scanline: with more
  than that in one row, some would not be drawn for that frame. This has not
  been seen in RetroArch, whose cores can have that limit turned off.
- **Blasts.** A volatile drone's blast is drawn round, with a ball, a thinner
  ring and sparks as it fades. The area it clears is the same 3 by 3.
- **The HUD** is one line above the arena (score, wave, ships) and one below
  (chain, power, ammunition), laid out for 32 characters.
- **The pages** (title and menu, high scores, controls and credits, results,
  initials) have the X16's content in fewer characters to a line.
- **The music** is the same song on the NES's two square waves, triangle and
  noise. A sound effect borrows the first square wave, and the noise when it
  has noise, so the riff drops out under constant fire while the lead and the
  bass go on.

## Controls and saved scores

| Action | NES controller |
|---|---|
| Move | D-pad |
| Fire, or activate the selected title choice | A or B |
| Pause or resume | Start |
| Go back, or return to the title from play | Select |

There is nowhere to exit to from the main menu. The attract demo starts after
12 idle seconds as on the X16.

The high scores are kept in the cartridge's battery RAM (an emulator's `.srm`
file). An X16 or Ion Break score file cannot be carried over.
