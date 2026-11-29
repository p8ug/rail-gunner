# A prototype of the arena on the NES

**This is the record of how the NES version was arrived at**, in the order in
which it was measured: the prototype first, then the game itself, step by
step.  The last table of each part is the state of things; the game's
renderer is `src/nes/video_platform.p8`, whose comments describe it as it
is.  [BUILD.md](../../BUILD.md#nes) says how to build and measure the
version, [docs/NES-Version.md](../../docs/NES-Version.md) what differs in
play.

Before a port to the NES (`-target nesmmc1`) is begun, this answers two
questions: can the arena be drawn within a vertical blank, and what does
drawing cost of a frame's 29,780 cycles.  It is not the game: `arena.p8`
moves objects about as a busy tick of the game does, and `video.p8` is the
renderer, with the calls that the game makes (`cell`, `background`,
`flush`).

The second step is further down ("The game itself"): the game, built for
the NES with this renderer and its arena 30 columns wide, the other modules
empty.  Its numbers replace the estimate in "What follows", point 3.

Measured on 28 November 2026 with p8p8 0.7.1-dev, in `tools/nes/nth.cpp`
(a NES without a window, which counts cycles and watches when the PPU is
written to).  Nothing here has run on a console or in another emulator.

## To run it

```sh
make build/nth
mkdir -p build/proto
p8c -srcdirs proto/nes -asmlist -target nesmmc1 -out build/proto proto/nes/arena.p8
python3 tools/nes/nth.py --image build/proto/arena.nes --pad 0 --shot build/proto/shot.png
```

The prototype's "library with the hook" was a copy of p8p8 0.7.1's library
with a patch (`tools/nes/hook_library.py`, in this repository's history).
p8p8 has the hook itself since (`nes.on_vblank`), which the game uses; the
prototype was left as it was measured, and with today's library it runs as
"stock library" only.

The game itself (`src/nes/`):

```sh
make nes
python3 tools/nes/game.py --wave 12 --shot build/nes/shot.png
python3 tools/nes/game.py --wave 20 --mode 3 --routines
```

`--pad` is what is held on the controller at the start, which chooses the
scene: `arena.p8` lists the buttons.  `build/nes/arena.nes` runs in an
emulator too.

## The renderer

The arena is 30 cells wide (the NES shows 32 tiles; the game's is 40) and
a cell is a tile of the background.  A tile is in the pattern table three
times, once in each of the background's three colours: the NES gives a
colour set to a square of 16 by 16 pixels, not to a tile, so a cell's
colour has to be its tile.

The game erases everything that moves and draws it again in every tick.
`video.p8` keeps the picture that is wanted in a map, notes the cells that
are another tile afterwards as bits, and at the end of the tick makes a
list of runs for the vertical blank from them: cells side by side in a row
are sent with one address.  The list is cut off at what a blank has the
time for; the rows that are left go first in the next tick.

## What the game needs: taken from the GameTank version

`tools/gametank/gt.py` and `gth` gave these for the real game, a tick
being a frame:

| | cells that change in a tick: mean, 90%, 99% | bytes of the list: mean, 90%, 99% | calls: erase, draw | the game's own code, cycles |
|---|---|---|---|---|
| Classic, waves 1 and 12 | 23, 35, 43 (wave 12) | 43, 63, 77 | 13, 15 | 11,800 to 12,000 |
| Classic, waves 20 and 30 | 35, 52, 59 (wave 30) | 66, 98, 114 | 21, 27 | 17,400 |
| Conway Life, wave 20 | 15, 24, 30 | 29, 44, 62 | 12, 12 | 24,400 |
| Rule 30, wave 20 | 16, 27, 34 | 31, 51, 66 | 48, 49 | 23,200 |

The cells are without those that a tick changes twice; the list is what
`video.flush()` would make of them (a byte for a cell and two for a run), in
the game's 40 columns.  The calls are
estimates from the time spent in `video.background` and `video.cell`.  The
last column is everything in `game`, `lifeField` and the menus' blocks, on
a 65C02; the NES has a 6502 and 29,780 cycles for all of it.

In the order in which the game draws, cells that are neighbours do not
follow each other: runs have to be found by sorting, which the bits do.
Sorted, wave 30 needs about 1,000 cycles of a blank on average and 1,700
at the 99th percentile; as single tiles 1,460 and 2,600.

## What was measured

A vertical blank is 2,273 cycles.  The library's routine takes 585 of them
(the sprites' list goes to the PPU in every one).

| | cycles |
|---|---|
| `video.cell`, a call | 81 to 94 |
| `video.background`, a call | 86 |
| `video.sweep`, for a cell that was erased | 58 |
| `video.spriteAt`, a call | 50 |
| `video.flush` | about 1,500, and 55 to 65 for a byte of the list |
| `video.write` | about 90, and 14 for a byte of the list |

A byte of the list is a tile, and a run has two more.  With the list cut
off at 100 bytes the last write to the PPU was 2,106 cycles into the blank
at the latest, in 21,000 frames; none was late.  So a blank takes a list
of about 87 bytes: 60 tiles in 13 runs, say.  Of the game's ticks at wave
30, 18% would have more and leave rows for the next frame; none in the
other three.

The scenes are heavier than the game: 72 objects erased and drawn in a
tick (42 without the trains), and 50 cells that change.

| scene (`--pad`) | stock library | library with the hook |
|---|---|---|
| all as cells (0, 8) | 50.0% | 70.4% |
| ship, pulses and bolts as sprites (80, 88) | 50.0% | 82.3% |
| no trains (10, 18) | 96.7% | 100% |
| no trains, sprites (90, 98) | 100% | 100% |
| cellular (40, 48) | 54.2% | 89.4% |
| cellular, sprites (c0, c8) | 91.4% | 100% |
| all as cells, a list of 60 bytes (28) | | 77.3% |
| sprites, a list of 60 bytes (a8) | | 85.8% |

The percentage is ticks for frames.  The scene's own code (Prog8, written
to be short) is in it, so only the difference between the columns and
between the rows means something.

## What follows for the port

1. **The arena can be drawn.**  Runs of tiles fit a blank; at wave 30 one
   tick in five leaves some rows for the next frame.  One tile
   at a time does not fit, and the library's draw queue (16 tiles a frame)
   is far too small: the port has to write to the PPU itself, as here.

2. **The vertical blank has to call the program.**  With the stock library
   the program waits for the blank and then writes, so a tick that is one
   cycle longer than a frame takes two frames: 50% speed.  When the blank's
   routine calls `video.write()` itself, a tick takes the time it takes:
   50% became 70%, 54% became 89%.  `tools/nes/hook_library.py` makes the
   copy of the library that was measured; it is four lines.

3. **Time is the limit, not the blank.**  Drawing as the game asks for it
   costs about 235 cycles for an object that is erased and drawn in a tick,
   whether it moved or not, and 60 to 80 for a cell that changed.  Put
   together with the game's own code (an estimate: the two were measured
   on different machines, and sound is a guess of 1,500):

   | | game | video | sound, blank | of 29,780 |
   |---|---|---|---|---|
   | Classic, waves 1 to 12 | 12,000 | 8,000 | 2,100 | 74% |
   | Classic, waves 20 to 30 | 17,400 | 11,900 | 2,100 | 105% |
   | Conway Life, wave 20 | 24,400 | 6,500 | 2,100 | 111% |
   | Rule 30, wave 20 | 23,200 | 15,200 | 2,100 | 136% |

   So: full speed in the first waves; in the high waves and the cellular
   modes about 95%, 90% and 73% of full speed with the hook, and half speed
   without it.  The GameTank version is at 97% to 100% in the same scenes.

4. **Sprites help where they fit.**  The ship, the pulses and the bolts as
   sprites cost 50 cycles each in place of 235, and take a third of the
   changing cells off the list.  Three pulses in a row is the most on a
   line, far from the eight that the PPU shows.

Not looked at here: the HUD (the list has room for its digits, as a run),
the pages of text and sound.  The estimate in 3 was too low: see below.

## The game itself

`src/nes/` is the beginning of the version for the NES: `video_platform.p8`
is this renderer with the rest of what the game calls (the blasts, the
arena shown at once after a wave's banner), `input_platform.p8` reads the
controller, and `screens`, `audio`, `music` and `storage` do nothing.  The
pages are black: a button on the black title page starts a game.

What changed in the code that all machines share:

- `video.COLUMNS` is the arena's width (40, and 30 here), and `game.p8` and
  `life_field.p8` name no column by its number any more.
- In 30 columns the elementary modes have 11 cells in a row, not 16 (still
  two columns apart, from column 4); the patrols turn five columns from
  the walls; the opening patterns of Conway Life and HighLife that were in
  the right half are 10 columns further left, those in the middle 5.  These
  are choices that nobody has played yet.
- The assembly has no 65C02 instructions any more (`phx`, `stz`).
- `lifeField.seed()` does not count a cell twice when two patterns share it.

The two existing versions are built from the same files: `make test` passes
for the GameTank, and the X16 version's demo was looked at in x16emu.

`tools/nes/game.py` plays as `tools/gametank/gt.py speed` does (from the
title page into a wave, fire held, the ship steered about, 60 seconds), with
the ships filled up so that the game does not end.  Speed is ticks for the
frames of play; a wave's banner and the pause after a lost ship are not
play.  Percent of full speed:

| | stock library | stock, sprites | with the hook | hook, sprites |
|---|---|---|---|---|
| Classic, wave 1 | 97 | 94 | 100 | 100 |
| Classic, wave 6 | 70 | 72 | 94 | 98 |
| Classic, wave 12 | 58 | 60 | 91 | 90 |
| Classic, wave 20 | 58 | 65 | 68 | 82 |
| Classic, wave 40 | 51 | 66 | 72 | 79 |
| Conway Life, wave 20 | 58 | 69 | 89 | 96 |
| HighLife, wave 20 | 54 | 64 | 85 | 93 |
| Rule 30, wave 20 | 54 | 56 | 67 | 74 |
| Rule 110, wave 20 | 60 | 56 | 74 | 72 |

"Sprites" is `video.sprites`: the ship, the pulses and the bolts as sprites.
A run is not like another: the speed changes how the game goes, and the
same row was up to ten points away in a run before a small change to the
renderer.  Read the columns, not the single numbers.

Cycles for a tick with the hook, all as cells (a frame is 29,780):

| | all | the game | Life field | video | the rest |
|---|---|---|---|---|---|
| Classic, wave 1 | 21,900 | 13,300 | | 6,600 | 2,000 |
| Classic, wave 12 | 27,400 | 16,100 | | 9,100 | 2,200 |
| Classic, wave 20 | 42,700 | 23,100 | | 16,700 | 2,900 |
| Conway Life, wave 20 | 31,100 | 13,800 | 8,700 | 6,900 | 1,700 |
| Rule 30, wave 20 | 44,200 | 25,400 | | 16,400 | 2,400 |

"The rest" is the vertical blank's routine (585 a frame), reading the
controller (375), and the calls out of the game's bank.

What this says:

1. **The game runs, in 30 columns, from the shared code.**  In 36 runs of
   3,600 frames no write to the PPU was after the blank's end; the longest
   list was 97 bytes.  At waves 20 and 40 up to one tick in six left rows
   for the next frame.
2. **It is slower than the estimate.**  The estimate had 74% of a frame for
   the early waves and 105% to 136% for the late ones and the cellular
   modes; measured it is 73% at wave 1, 92% at wave 12 and 143% to 148% at
   wave 20 and in Rule 30.  The game's own code is a tenth to a third above
   what the GameTank's profile gave; the video block is 40% above the
   estimate at wave 20 and near it elsewhere.
3. **Without the hook it is at half speed from wave 12 on**, and at 70% at
   wave 6.  With it, full speed to about wave 6, nine tenths at wave 12,
   seven tenths in the late waves and the elementary modes.
4. **Sprites are worth 5 to 14 points** where a tick is longer than a
   frame; not in the elementary modes, where the drones that stand still
   are the cost.
5. **Where a late tick's time goes** (Rule 30, wave 20, of 44,000):
   erasing and drawing every object is 19,000 (`game.drawObjects` 6,300,
   `video.cell` 6,000, `video.background` 4,100, `video.sweep` 2,300), the
   list 3,400, looking for what a shot hits 7,500 (`game.droneAt` 3,700,
   `game.railPodAt` 2,000, `game.podAt` 1,200, `game.boltAt` 500).  Full speed there needs the
   game not to erase and draw what did not move, which is a change to the
   shared code, or its rules at 30 ticks a second.
6. **The video block is in the main program, called without a change of
   banks.**  A call out of a bank into the main program changes banks
   twice, about 160 cycles, and the game makes 35 to 100 calls of
   `video.cell()` and `video.background()` in a tick.  For the numbers
   above the block was in the game's bank (13.7 KB of 16 KB).  Since then
   `game` and `lifeField` have `%option overlay_data` and `video` has
   `%option overlay_safe`, which make those calls plain `jsr`s: the bank
   is 11.9 KB, the main program 6.4 KB, and a tick costs the same (21,884
   cycles for 21,857 at wave 1, 27,595 for 27,442 at wave 12).  The option
   is in the shared code, so the GameTank's game has it too: its arrays
   are in its bank now, and nothing of them is handed to another bank.

Not in the numbers above: sound and music (the calls are made and do
nothing), the HUD and the pages.  Nothing here has run on a console, and
nobody has played the 30 columns' rules for long.

## With the HUD and the pages

`src/nes/screens_platform.p8` (the HUD), `src/nes/pages.p8` (the pages, in a
bank of their own) and `src/nes/text.p8`.  Text is the library's font, tiles
0 to 127, which the target loads anyway.  It goes to the PPU through a
second list that the vertical blank writes before the cells' list, and that
counts against the same 100 bytes; a character that is on the screen already
is not sent, so drawing a line again costs nothing.  A page is drawn with
the picture off.  Colour is by the PPU's two by two tiles: labels blue,
numbers white, values yellow, help grey.

```
python3 tools/nes/page.py build/nes/title.png                      # a picture of a page
python3 tools/nes/page.py build/nes/play.png --frames 500 --press 61:80,64:00
```

Percent of full speed, as above:

| | stock library | stock, sprites | with the hook | hook, sprites |
|---|---|---|---|---|
| classic, wave 1 | 96 | 97 | 100 | 100 |
| classic, wave 6 | 72 | 76 | 92 | 97 |
| classic, wave 12 | 63 | 60 | 81 | 88 |
| classic, wave 20 | 54 | 53 | 80 | 78 |
| classic, wave 40 | 58 | 53 | 71 | 73 |
| Conway Life, wave 20 | 62 | 63 | 87 | 95 |
| HighLife, wave 20 | 61 | 71 | 86 | 90 |
| rule 30, wave 20 | 60 | 66 | 70 | 82 |
| rule 110, wave 20 | 53 | 58 | 73 | 78 |

- **Sprites are on as the program starts** since this table: its sprite
  columns are the game as it is built, the others `game.py --cells`.
- **The HUD is 100 to 150 cycles a tick**, half a percent of a frame.  The
  score was 2,700 cycles each time it changed when it was divided into its
  digits; now the digits that are shown are counted up by what was won
  (`text.scoreAdd()`), and a number is drawn only when it is another one.
- **What a run says is good to seven points or so.**  With the steering
  changed every 110, 130, 150, 170 and 190 frames, wave 12 with the hook was
  78 to 87 (mean 81) and wave 20 was 68 to 80 (mean 74).  The same five
  with a HUD that is never drawn again: 76 to 91 (mean 84) and 68 to 75
  (mean 71).  So the HUD is within what the runs differ by, and the table
  above is not to be read to the point.
- No write to the PPU after the blank's end in the 36 runs, nor on the
  pages; the cells' list was 96 bytes at most.
- The game's bank is 13.1 KB of 16 KB, the pages' 3.0 KB, the main program
  8.1 KB of 15.6 KB.
- A save fails (there is no battery RAM yet), and the page after a new high
  score says so.

## On p8p8's own hook, with saved scores

p8p8 after 0.7.1 has what was asked for below: `nes.on_vblank()`, the last
page of the cartridge's RAM as `nes.save` behind a battery, and the two
overlay options in its NES notes.  The game uses them (`make nes` says so
when the compiler is older), and nothing is patched any more:

- `video.init()` gives `blank.write()` to `nes.on_vblank()`.  The library
  sets the scroll position and the control registers after it.
- A page is drawn between `nes.screen_off()` and `nes.screen_on()`, during
  which the blank calls nothing.  `nes.queue_busy` is not touched.
- The "stock library" way (the list written by the main program after a
  wait) is gone, and with it the first two columns of the tables above.
- `src/nes/storage_platform.p8` keeps the high scores in `nes.save`, two
  slots of 64 bytes.  A page of `$ff` is not taken for a table; a table
  that was saved is there after the machine was off (`nth --save FILE` is
  the battery).

Percent of full speed and cycles for a tick, sprites on:

| | speed | a tick |
|---|---|---|
| classic, wave 1 | 100 | 20,100 |
| classic, wave 6 | 97 | 23,500 |
| classic, wave 12 | 87 | 30,800 |
| classic, wave 20 | 75 | 38,300 |
| classic, wave 40 | 78 | 36,700 |
| Conway Life, wave 20 | 96 | 27,400 |
| HighLife, wave 20 | 90 | 30,000 |
| rule 30, wave 20 | 77 | 37,600 |
| rule 110, wave 20 | 76 | 38,600 |

As before within what runs differ by.  No write to the PPU after the
blank's end; the last write of a blank was 1,950 cycles into it at most in
99 of 100 frames (the blank is 2,273).

## Sound, and the drones and the shots drawn by the video block

**Sound** (`src/nes/audio_platform.p8`, `src/nes/sound_data.p8`, made by
`tools/nes/make_sound.py` from the MIDI and the X16's effect tables).  The
song's riff is on the first square wave, the lead on the second, the bass on
the triangle, the drums on the noise.  An effect borrows the first square
wave from the riff, and the noise when it has noise.  `audio.tick()` does
the frames that have passed since it was last called, so the song keeps its
time in a slow wave.  It costs 450 to 600 cycles a tick.

`nth` has no sound.  `tools/nes/hear.py` reads what is written to the sound
chip: the lead's and the bass's notes are the MIDI's, all of them, and none
is more than 3 frames from its time, at wave 1 and at wave 20.  How it
sounds nobody has heard.

**Speed.**  Two things that the game does for every object in every tick
are done by the NES's video block instead, from the game's variables
(`video.DRAWS_DRONES`, `video.SHOTS_ARE_SPRITES`: false on the X16 and the
GameTank, whose programs are the same bytes as before):

- `video.drawDrones()` draws the drones, in assembly, and the game does not
  erase them at the start of a tick (but in the Life modes).  The cell that
  each was drawn in is kept: one that stands still costs a look at its
  cell, one that moved or is gone has its old cell erased.
- `video.drawShots()` places the pulses and the bolts as sprites, and the
  game does not erase them: they were never in the grid.  The switch that
  made them cells (`video.sprites`, `game.py --cells`) is gone.

`tools/nes/drones.py` plays nine games and looks at the grid after every
tick that ended within its frame: every drone is in its cell as
`game.drawObjects()` would draw it, and no cell shows a drone that is not
there (over 100,000 drones' cells, none wrong).

Percent of full speed and cycles for a tick, with sound:

| | speed | a tick | five runs |
|---|---|---|---|
| classic, wave 1 | 100 | 17,200 | |
| classic, wave 6 | 99 | 19,500 | |
| classic, wave 12 | 94 | 25,800 | 94 to 95 |
| classic, wave 20 | 81 | 34,100 | 80 to 86 |
| classic, wave 40 | 82 | 34,500 | 79 to 82 |
| Conway Life, wave 20 | 98 | 26,300 | |
| HighLife, wave 20 | 95 | 26,700 | |
| rule 30, wave 20 | 92 | 28,900 | |
| rule 110, wave 20 | 96 | 27,400 | |

("Five runs": the steering changed every 110, 130, 150, 170 and 190
frames.)  What is left of a busy classic tick is the game's own work, about
17,000 cycles (looking for what a shot hits, moving the trains), and 14,000
in the video block, of which the list for the blank is 3,300.

## For p8p8's NES library (as it was asked; the first, the second and the battery are done)

- **A call from the vertical blank into the program** (point 2).  After the
  sprites' list is sent, and with or in place of the draw queue.  The
  routine must leave the zero page's scratch cells alone, since it comes in
  the middle of anything.
- **Say in the NES notes that `overlay_data` and `overlay_safe` are there.**
  They work with `nesmmc1` as on the GameTank (point 6); `OVERLAYS.md` has
  them, the NES target's files and `.context/nes_sdk.md` do not name them.
- **The draw queue's limits** are 48 bytes and 1,280 cycles.  The blank
  has about 1,650 cycles after the sprites' list: writes that ended 2,106
  cycles into it were in time here.  That is for `nth`, which has the
  blank's length right and nothing else of the PPU: to be tried on a
  console before the limit is raised.
- **A run of tiles that ends at a marker** costs the blank 14 cycles a tile
  and 27 a run in `video.write()`; the queue's run from memory is counted
  at 16 a byte.
- **`queue_busy` as "leave the PPU alone"** works for a program that
  writes for itself, but then nothing sets PPUMASK again after
  `screen_off()`, nor the scroll position: the program has to (the end of
  `video.write()`).  Worth a sentence in the SDK reference, or a call.
- **The cartridge's RAM has no battery** in the header, and the reset
  clears it: the high scores need both changed, and a part of the 8 KB that
  the program's variables are kept out of.
- **No music player**: the port needs one for two square waves, the
  triangle and the noise, and effects that borrow a channel.
