# AGENTS

## Setup check

Before any Prog8 work, check that `.prog8-reference/VERSION` exists.  If it
does not, the reference files have not been downloaded yet: stop and ask
the user to run `python3 setup.py` (or `py setup.py` on Windows) from the
repository root, or offer to run it yourself.  Do not continue without
the reference files.

## Agent skills

The author of the Prog8 compiler has created agent skill files for writing
software with Prog8 and 6502 assembler.

Note that any file references in the skills files below are relative
to the `.prog8-reference` directory.

Read `.prog8-reference/.agents/skills/prog8-coder/SKILL.md` when writing or
reviewing Prog8 code (skip this if your tool already loaded it as a skill).

Only read `.prog8-reference/.agents/skills/asm6502-coder/SKILL.md`
when writing or debugging `%asm`, `asmsub`, `extsub`, or `.asm` code.

## Prog8 project
- This project is Rail Gunner, a game written in the Prog8 programming
  language for two machines: the Commander X16 (`-target cx16`) and the
  GameTank (`-target gametank`).  `README.md` describes the game.
  Three more versions are being made: for the NES with the MMC1
  (`-target nesmmc1`), for the SNES (`-target snes`) and for the Sega
  Genesis (`-target genesis`).  See "The NES version", "The SNES version"
  and "The Genesis version" below. For MEGA65, see [BUILD.md](BUILD.md#mega65).
  A version that is a program of its own for the computer that `p8c`
  runs on (`-target host`) is being made too: see "The host version"
  below; and one for the Picocomputer 6502 (`-target rp6502`): see "The
  Picocomputer 6502 version".
- Use upstream p8p8 0.13.0 (`p8c`) and 64tass for all the versions and
  for releases: it is what CI downloads (`tools/ci/build.sh`).  The
  GameTank version needs 0.11.1 (its saves are in banks 191 and 254,
  `gametank.save_bank()`); the X16 version builds with 0.7.0 too; the NES and the SNES
  version need 0.8.0, the Genesis version 0.9.1 (0.9.0 makes a Genesis
  program that shows nothing on a console or a MiSTer).  Release 1.2.0 was
  built with 0.8.0, which makes the same X16 program as 0.9.0; 0.9.1 makes
  a different one (faster 6502 code); the MEGA65 version needs 0.10.0,
  which makes the same programs as 0.9.1 for all but the GameTank (its
  bank switch is faster), and 0.11.1 the same as 0.10.0 for all but the
  GameTank (the saves, and the first `update_inputs()` reports nothing as
  pressed).  0.13.0 makes the same X16, GameTank, NES, SNES and Genesis
  programs as 0.11.1; the MEGA65 program is 656 bytes smaller (shorter
  45GS02 code), and the C64 program 44 bytes longer (it gives JiffyDOS
  back the zero page it uses, and a fix for a long multiplication).  The bundled p8p8 0.13.0
  (`tools/linux/p8p8`, `tools/windows/p8p8`, its source in `tools/source`)
  is for the offline X16 build, `build.sh` and `build.cmd`; CI checks that
  it makes the same X16 program as the p8p8 that CI downloads, so a move
  to another p8p8 moves the bundled one too (`tools/UPSTREAM.md`). GameTank uses p8p8's `gametank` target and
  overlays. Use `prog8c -libsearch` and the reference files to look up the
  Prog8 standard library.
- This project uses `make` with instructions written in the `Makefile`.
  - After changing source code run `make check` to syntax check both
    versions.
  - Run `make` to build both, and read what `-meminfo` prints for the
    GameTank: the fixed bank, the banks and the 6 KB of RAM are limits.
  - Run `make test`: see "Testing" below.
  - `make cx16` and `make run` start the emulators with a window; they do
    not return until the window is closed.
  - `make debug` builds the GameTank version that shows on the screen how
    far it got, for a fault that only a console has: `BUILD.md`, "On a
    console".  The emulators do not show everything a console does;
    `.context/gametank_sdk.md`, section 10, has what was found.
- When running `p8c` directly, copy the arguments from the `PCCARGS*`
  variables in the `Makefile`.  Use `-check` for a fast syntax-only pass
  and `-out build/<target>` to keep the project clean: each target needs a
  directory of its own, and `-o` does not work for the GameTank.
- There is no build for the virtual target: the game is its machines'
  video, input and sound.  Test logic that both machines share on the
  GameTank, with `make test`.

## Repository rules

- Source code goes in `src/`; the toplevel source file is
  `src/rail_gunner.p8`.  The game is `src/game.p8`, the same for both
  machines. `src/life_field.p8` is the shared Conway Life and HighLife
  simulation, `src/controls.p8` defines the shared input actions, and
  `src/scores.p8` is the high score table.
- Target specific (non-portable) code goes in the target's directory,
  `src/cx16/` or `src/gametank/`, in a file named after the module with
  `_platform.p8` appended, e.g. `src/cx16/input_platform.p8` imported with
  `%import input_platform`.  Both directories (and `src/nes/`; `src/snes/` with `src/nes/` behind it) have the same set: `video`,
  `screens`, `input`, `audio`, `music`, `storage` and `target`.  A routine
  that the game calls has to be in both, with the same parameters.
- `-srcdirs` always includes `src`, the current target's directory, so
  that the right `_platform.p8` is picked up, and the directory of its
  processor: `-srcdirs src:src/cx16:src/6502` with `-target cx16`,
  `-srcdirs src:src/gametank:src/6502` with `-target gametank`.  Copy the
  `PCCARGS*` variables of the `Makefile`.
- `src/game.p8` has no assembly.  The routines of the game that are
  assembly on a 6502 (looking for what is in a cell, erasing what moves,
  a blast's targets) are the block `hot` in `src/6502/game_hot.p8`, and
  the same routines in Prog8 in `src/68000/game_hot.p8`, for the Genesis
  and the host version.
  A change to one needs its counterpart in the other.
- An address is not 16 bits on every machine: a parameter that takes
  `&array` is `^^ubyte`, not `uword` (16 bits on a 6502, 32 on the 68000).
- A change to `src/game.p8` or `src/scores.p8` changes both versions (and
  the NES, SNES, Genesis and host versions: `make nes snes genesis host`): build and
  check both.  Assembly there names the virtual registers
  (`cx16.r0L`), never their addresses, which differ between the machines.
- On the GameTank the game is in a bank of the cartridge
  (`src/gametank/target_platform.p8` says what is where).  Read
  `.context/gametank_sdk.md`, section 10 above all, before changing how
  blocks call each other.
- Try to use portable libraries, and create portable libraries and code
  as much as possible.  Ask questions if you're unsure.

## The NES version

- `make nes` builds `build/nes/rail_gunner.nes` from `src/nes/`.  It is not
  part of `make`, `make check` or `make test`; a release after 1.1.0 has
  it, and is not made without it.  It
  needs p8p8 0.8.0 or later, which has `nes.on_vblank` and `nes.save`
  (`tools/check_library.py` looks, and `make nes` stops without them).
- `make test-nes` runs its tests: see "Testing" below.  Run it after a
  change to `src/nes/`, `src/game.p8`, `src/scores.p8` or
  `src/life_field.p8`.
- Read `.context/nes_sdk.md` before changing it, and
  `proto/nes/README.md`, which says how it draws, what was measured and
  with what.
- `src/nes/` has the same `_platform.p8` set as the other two, and also
  `text.p8` (text and the HUD's digits), `pages.p8` (the pages of the
  menu, in a bank of their own) and `sound_data.p8` (made by
  `tools/nes/make_sound.py`; do not edit it).  The arena is 30 columns
  wide, not 40: `video.COLUMNS`.
- The main program is the cartridge's last 16 KB and is always there; the
  game and the pages are in banks (`src/nes/target_platform.p8`).  A block
  with `%option overlay_safe` (video, text, audio) is called with the
  caller's bank left in the window: it must be in the main program and
  call nothing in a bank.  The routine of the vertical blank
  (`blank.write`) has the same rule and uses only A, X and Y.
- `src/game.p8` asks the video block what it does itself, with constants
  that are false on the X16 and the GameTank (`video.DRAWS_DRONES`,
  `video.SHOTS_ARE_SPRITES`).  A change for the NES in shared code goes
  behind such a constant, so that the other two programs stay the same
  byte for byte: compare their checksums before and after.
- A frame is 29,780 cycles and the vertical blank 2,273.  After a change
  to anything that runs every tick, measure: `make build/nth`, then
  `python3 tools/nes/game.py --wave 20` (speed, and no write to the PPU
  after the blank), `python3 tools/nes/drones.py` (the grid against the
  game's drones) and `python3 tools/nes/hear.py` (the music against the
  MIDI).  `tools/nes/page.py` makes a picture of a page.  `make test-nes`
  runs the last two and checks the speed against a floor for each mode;
  the measurements themselves are yours to read.

## The SNES version

- `make snes` builds `build/snes/rail_gunner.sfc` from `src/snes/`.  It is
  not part of `make`, `make check` or `make test`; a release after 1.1.0
  has it, and is not made without it.
  It needs p8p8 0.8.0 or later, which has the `snes` target, with
  `snes.map_changed`, `snes.font` and the `snessave` module.
- Read `.context/snes_sdk.md` before changing it.
- It is built with **two** directories of its own and the processor's:
  `-srcdirs src:src/snes:src/nes:src/6502`.
  What `src/snes/` does not have is the NES version's: `pages.p8`,
  `screens_platform.p8`, `text.p8` and `music_platform.p8`, since both
  pictures are 32 tiles wide and the arena is 30 columns on both.  So a
  change to one of those four changes both versions: build both, and look
  at both (`tools/nes/page.py`, `tools/snes/snes.py shot`).  They reach
  the machine only through the video block: `textAt`, `textOut`, `print`,
  `textArt`, `tint`, `flash`, `sign`, which both video blocks have.
- `src/snes/` has `video`, `input`, `audio`, `storage`, `target` and
  `sound_data.p8` (made by `tools/snes/make_sound.py`; do not edit it).
  `%import snessave` in the storage block is what makes the cartridge one
  with RAM and a battery: without it an emulator writes no save file.
  Everything is in the main bank of 32 KB (`-meminfo`); no overlays yet.
- The game draws everything itself, as on the X16: `video.DRAWS_DRONES`
  and `video.SHOTS_ARE_SPRITES` are false.  A cell is a word in the
  library's copy of layer 1's map; the copy goes to the screen when a tick
  or a page is complete (`video.shows()`).  The program is ROM: no array
  with values is written to, no code changes itself.
- `make test-snes` runs its tests: see "Testing" below.  They need MAME
  (`mame`) and MAME's `snes/spc700.rom` in the directory that `SNES_ROMS`
  names; without them only the image's header is checked, so say so when
  you could not run them.
- `tools/snes/snes.py` runs the image in MAME without a window:
  `snes.py shot FILE.png` for a picture, `snes.py speed --wave 20` for the
  speed of a game.  `tools/snes/hear.py` compares MAME's recording of the
  sound with the MIDI (it needs numpy, and is not part of the tests).
  Measure after a change to anything that runs every tick.

## The Genesis version

- `make genesis` builds `build/genesis/rail_gunner.gen` from `src/genesis/`
  and `src/68000/`.  It is not part of `make`, `make check` or `make test`,
  and is packaged as of 1.3.0. It needs p8p8 0.9.1 or later, which has the
  `genesis` target (0.9.0's program reads the picture chip while it is set
  up for writing, which freezes a console, a MiSTer and BlastEm), and
  `vasmm68k_mot` and `vlink`, which the compiler runs and p8p8 does not
  come with.  Both workflows build them
  (`gillham/vbcc_vasm_vlink`), and CI fails when the Genesis version is
  not built.
- Read `.context/genesis_sdk.md` before changing it.
- **All of it is Prog8**, on purpose: it is also there to measure the
  compiler's 68000 code.  Do not write 68000 assembly for speed without
  asking.  `python3 tools/genesis/profile.py` says where the time goes,
  by routine (`--routine NAME` for one routine's instructions), and
  `python3 tools/genesis/genesis.py speed --wave 20` how fast a game is.
  The speed varies by several points with what happens in the game: take
  the mean of a few runs (`--step 110` to `190`) before saying that
  something is faster.
- The picture is 40 columns, so the arena is the X16's 40 and the pages
  are the X16's (`src/genesis/screens_platform.p8`), with the Genesis's
  buttons: A or B fires, C goes back, Start pauses.  Rows 1 to 28 of the
  30 are seen.
- The arena's cells are kept in RAM, and of each row the cells that
  changed are sent after the wait for the vertical blank
  (`video.present()`); text goes to the picture chip at once.  The video
  block draws the drones (`video.DRAWS_DRONES`, as on the NES) and writes
  only those that changed; the game erases and draws the rest every tick.  A 68000 has a number's high byte first: a
  tool that writes a word of the program does too.
- Nothing uses `genesis.on_vblank`.  A routine that is handed to it must
  not call a subroutine that the main program also calls: a subroutine's
  arguments and variables are there once.
- `src/genesis/sound_data.p8` is made by `tools/genesis/make_sound.py`
  (do not edit it): the chips' own numbers, so that the player does not
  divide.  `tools/genesis/hear.py` compares MAME's recording with the MIDI.
- `make test-genesis` runs its tests: see "Testing" below.

## The host version

- `make host` builds `build/host/rail_gunner` (`rail_gunner.exe` on
  Windows), a program of its own with a window for the computer that
  `p8c` runs on: macOS, Linux and Windows have been tried.  It is p8p8's
  `host` target, which draws, plays sound and reads the keyboard and
  controllers through SDL2.  It is not part of `make`, `make check` or
  `make test`. The desktop CI jobs build, test and package it. It needs
  p8p8 0.11.1 or later (`tools/check_library.py host` looks, and
  `make host` stops without the target) and SDL2 (`brew install sdl2`,
  `apt install clang libsdl2-dev`; on Windows the VC development package where
  `SDL2_DIR` says, and `make` copies `SDL2.dll` beside the program).
  `BUILD.md`, "Host", has more.
- Read `.context/host_sdk.md` before changing it.
- It is built with `-srcdirs src:src/host:src/68000`: there is no 6502,
  so the game's routines come from `src/68000/game_hot.p8`, in Prog8.
  All of it is Prog8; there is no assembly.
- The picture is the X16's 40 by 30 cells, on `host_tiles` layers, and
  the pages are the host's own (`src/host/screens_platform.p8`).  The
  game draws everything itself: `video.DRAWS_DRONES`,
  `video.SHOTS_ARE_SPRITES` and `video.HALF_PICTURES` are false.
- `host.wait_frame()` shows the picture and keeps the 60 frames a
  second.  Do not call `host.present()` every tick as well: it waits
  for the screen too, and a game by a script then runs 60 times slower.
- `src/host/sound_data.p8` is made by `tools/host/make_sound.py`; do
  not edit it.  The high scores are kept with `host_save`, in the folder
  that the system has for a program's data.
- `make test-host` runs its tests: see "Testing" below.

## The Picocomputer 6502 version

- `make rp6502` builds `build/rp6502/rail_gunner.rp6502` from
  `src/rp6502/` and `src/6502/` (`-srcdirs src:src/rp6502:src/6502`), with
  p8p8 0.13.1 or later (`tools/check_library.py rp6502`).  It is not part
  of `make`, `make check` or `make test`, nor of CI or a release yet.
- Read `~/.local/share/doc/p8p8/lib/docs/rp6502_sdk.md` (p8p8's
  `lib/docs/rp6502_sdk.md`) before changing it, and the machine's manual.
- The picture is three planes of cells (`rp6502_vga.chars`, `BPP4`: a
  glyph and a byte of colours, the foreground in its low four bits, as
  the X16's text): 0 the grid, 1 the tiles, 2 the text in the machine's
  own font.  A font in XRAM is a row of all 256 glyphs at a time:
  `rp6502_vga.font_glyph` puts a glyph's rows where they go.  Colour 0 is transparent; `rp6502_vga.color()` is opaque, black too.
- Planes 1 and 2 are kept in RAM and their changes written after the
  frame's wait (`video.present()`), as the MEGA65 version does;
  `video.DRAWS_DRONES` is true.  XRAM's map is in
  `src/rp6502/target_platform.p8`.
- The sound is the host version's player on the sound generator's eight
  channels: a channel's note is on all the time, and its loudness is the
  level of its envelope's decay, written every frame (`sounddata.level`).
  `src/rp6502/sound_data.p8` is made by `tools/rp6502/make_sound.py`; do
  not edit it.  `python3 tools/rp6502/hear.py` compares the emulator's
  recording with the MIDI.
- `make test-rp6502` runs its tests: see "Testing" below.

## Things to keep working

All cellular growth stops at row 24. Conway Life and HighLife start
with visible patterns across rows 4–24 and the ship on row 26. Rule 30
and Rule 110 start at the top and grow downward. Rows 25–26 allow an upward
shot from outside a volatile drone's blast.  The one-, two-, and three-gun layouts
are reached on waves 1, 6, and 12: test weapon and movement edits at those
and at both walls.  A full refill in Ammo Packs is 40 volleys.  X Shots is
Shootable by default.  The X16 version keeps the score file names of Ion
Break (`ionbreak.sco`, `ionbreak.bak`) and reads its files.  Preserve the
music credit in the README and the wiki.

# Agent context

## Prog8 language overview

The `.prog8-reference` directory holds the Prog8 and 6502 assembler portions
of the upstream Prog8 compiler repository: agent skills, docs, the grammar,
the standard library and example code.  It is generated by `setup.py` to
match the installed `prog8c` version, which is recorded in
`.prog8-reference/VERSION`.

The syntax of the Prog8 language is documented in an ANTLR4 grammar file.
If a syntax question isn't answered by an existing skill file or a `-check`
message, grep `.prog8-reference/parser/src/main/antlr/Prog8ANTLR.g4` for the rule.

There is documentation in `.prog8-reference/docs/source` and below is a
table of the most relevant files to view.
Do not blindly read all of the files.  Use the command below, replacing `libraries.rst`
with the appropriate file, to see the section headers.

`awk 'NR>1 && /^[\^\*=~-]+$/ && prev ~ /^[A-Za-z]/ {print (NR-1) ": " prev} {prev=$0}' .prog8-reference/docs/source/libraries.rst`

|Filename|
|--------|
|`compiling.rst`|
|`libraries.rst`|
|`programming.rst`|
|`structpointers.rst`|
|`targetsystem.rst`|
|`variables.rst`|


## Prog8 context files

These files in `.context/` must only add what the upstream skills don't
already cover.

| Filename                       |Status|Description|
|--------------------------------|------|-----------|
| `modules.md`         |partial|Prog8 standard library modules|
| `versions.md`         |partial|Prog8 compiler versions and their features|
| `gametank_sdk.md`     |complete|GameTank game development: the SDK routines of the `gametank` target, with examples|
| `nes_sdk.md`          |complete|NES game development with the `nes` and `nesmmc1` targets: the PPU, the vertical blank, banks, the save page|
| `snes_sdk.md`         |complete|SNES game development with the `snes` target: layers, the draw queue and the maps in RAM, sprites, sound, saves, banks|
| `genesis_sdk.md`      |complete|Genesis game development with the `genesis` target: tiles, layers, sprites, the two sound chips, saves|
| `host_sdk.md`         |complete|The `host` target: a window, tiles, text, keys and controllers, sound and saves through SDL2, and runs by a script for tests|
| `life_and_releases.md` |current|Life simulation and rendering constraints, two-platform validation, and release packaging|

Only look in `.context/versions.md` if there is a possible compiler bug.

Read `.context/gametank_sdk.md` before writing or changing a GameTank program.

Read `.context/nes_sdk.md` before writing or changing the NES version.

Read `.context/snes_sdk.md` before writing or changing the SNES version.

Read `.context/genesis_sdk.md` before writing or changing the Genesis version.

Read `.context/host_sdk.md` before writing or changing the host version.

### Finding context
- When grepping in `.prog8-reference` add `--include=*.p8` to limit the
searches to only Prog8 source code.
- A compact list of every library module, subroutine and signature for
each target is in
`.prog8-reference/docs/source/_static/symboldumps/skeletons-<target>.txt`.
Grep it rather than reading it whole.

## Prog8 standard library code

The preferred way to search the standard library is `prog8c -libsearch`
with a quoted regex:
- `prog8c -libsearch 'sub\s+print\s?\('` finds the definitions of `print`.
- `prog8c -libsearch 'txt\.print_ub'` finds uses of `txt.print_ub`.

Normally it is not necessary, but `prog8c -libdump build/` dumps the
library source for the exact compiler in use into `build/prog8lib-*`.
Run `make clean` first if a different compiler version was used before,
so only one matching directory exists.

The library source is also in `.prog8-reference/compiler/res/prog8lib/`
(never read whole files), but it may not match the `prog8c` binary if
the compiler was changed after `setup.py` was run, so trust `-libsearch`
and `-libdump` results over it.

When using versions of `prog8c` older than v12.2, warn the user and ask if they
want to proceed with the older version of the compiler.

## Prog8 sample code
Do not blindly read whole example files.  Use `grep`.

Directories with some example code written in Prog8:
- `.prog8-reference/examples/`
- `.prog8-reference/benchmark-program/`
- `.prog8-reference/benchmark-c/`
- `.prog8-reference/compiler/test/arithmetic/`
- `.prog8-reference/compiler/test/comparisons/`

## Testing Prog8 source code changes

`make test` builds both versions and runs the GameTank version in `gth`, a
GameTank without a window (`tools/gametank/gth.cpp`; it needs a C++
compiler).  `tests/gametank_test.py` presses buttons, reads the program's
variables by name and prints a line for each thing it checks: the pages of
the menu, a short game in every mode and its speed, pause, the demo, and
saving the high scores to flash.  The output is compared with
`tests/expected/gametank.txt`.  It takes about 20 seconds.

- A page of text is checked by the CRC of the picture.  When a page is
  changed on purpose, look at it
  (`python3 tools/gametank/gt.py shot build/page.ppm --frames 0` for the
  title page) before putting the new line in the expected file.
- `tools/gametank/gt.py speed` and `gt.py profile` measure the speed of a
  game and where the time of a frame goes.  A GameTank frame is 59,659
  cycles; measure after a change to anything that runs every tick.
- The Commander X16 version has no automatic test.  After a change that
  reaches it, run it in x16emu (the `x16` debugger tools, when there are
  any, can load `build/cx16/rail_gunner.prg`, write memory and take a
  screenshot): the attract demo starts after 12 idle seconds on the title
  page and shows the arena, the HUD and play.

`make test-nes`, `make test-snes`, `make test-genesis` and `make test-host`
do the same for the four versions that are being made, with the checks of
`tests/console_checks.py`, which all share: the pages, the settings, the demo, a game in every mode with a floor
for its speed, pause, the end of a game and the saved scores.

- `make test-nes` runs the NES version in `nth` (`tools/nes/nth.cpp`, built
  with the C++ compiler; no emulator is needed) and compares with
  `tests/expected/nes.txt`.  It also checks that nothing is written to the
  PPU after the vertical blank, that the drones are in their cells and that
  the music's notes are the MIDI's.  About 15 seconds.
- `make test-snes` checks the image's header (`tools/check_image.py`) and,
  when MAME and `SNES_ROMS` are there, runs the SNES version in MAME and
  compares with `tests/expected/snes.txt`.  About two minutes.
- `make test-genesis` checks the image's header and, when MAME is there,
  runs the Genesis version in MAME and compares with
  `tests/expected/genesis.txt`.  About four minutes.  When BlastEm
  (`blastem`) is there, it first runs the image in BlastEm's debugger for
  20 seconds, with a window (`tests/genesis_blastem.py`): BlastEm stops a
  program that uses the picture chip in a way that a console does not
  allow and MAME and RetroArch let through.  Its floors for the
  speed are low while the compiler's 68000 code is being made faster.
- `make test-host` builds the host version with `-O 0`
  (`build/host-test/`, so that the test can write every variable) and
  runs `tests/host_test.py`: the same checks, with the program run by
  p8p8's script of pads and pokes instead of the clock
  (`P8P8_HOST_SCRIPT`), with no window.  It compares with
  `tests/expected/host.txt`, which is the same on macOS, Linux and
  Windows.  About 6 seconds.  It reads the variables' addresses with
  `nm`; on Windows, from the linker's map.
- `make test-rp6502` runs the Picocomputer version in `rp6502-emu`, driven
  by a script on its standard input (`tests/rp6502_test.py`), and compares
  with `tests/expected/rp6502.txt`; about a minute.  The scores are on
  `SAVE:`, which the emulator keeps in a `.sav` (`--save-file`); the
  test makes one with mtools.  Without the emulator or mtools it checks
  nothing and says so.
- A change to `src/nes/pages.p8`, `screens_platform.p8` or `text.p8`
  changes the pages of the NES and the SNES version: run both.
- CI (`tools/ci/build.sh`, for every pull request and release) runs
  `make check test` and `make test-nes test-snes test-genesis`, and fails
  when the NES, the SNES or the Genesis image is not built.  It has no
  emulator: the SNES and Genesis versions are only built there. Desktop jobs
  run `make host test-host` on Linux, macOS and Windows. CI does not replace `make test-snes` with MAME, the speed
  measurements or playing the game.

Ask before changing any of the tests.
