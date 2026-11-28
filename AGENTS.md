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
- Use upstream p8p8 0.7.0 (`p8c`) and 64tass for the two-target build
  and releases. The bundled p8p8 0.6.0 in `build.sh` and `build.cmd`
  supports the offline X16 build. GameTank uses p8p8's `gametank` target and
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
  `%import input_platform`.  Both directories have the same set: `video`,
  `screens`, `input`, `audio`, `music`, `storage` and `target`.  A routine
  that the game calls has to be in both, with the same parameters.
- `-srcdirs` always includes `src` plus only the current target's
  directory, so the right `_platform.p8` is picked up:
  `-srcdirs src:src/cx16` with `-target cx16`, `-srcdirs src:src/gametank`
  with `-target gametank`.
- A change to `src/game.p8` or `src/scores.p8` changes both versions:
  build and check both.  Assembly there names the virtual registers
  (`cx16.r0L`), never their addresses, which differ between the machines.
- On the GameTank the game is in a bank of the cartridge
  (`src/gametank/target_platform.p8` says what is where).  Read
  `.context/gametank_sdk.md`, section 10 above all, before changing how
  blocks call each other.
- Try to use portable libraries, and create portable libraries and code
  as much as possible.  Ask questions if you're unsure.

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
| `life_and_releases.md` |current|Life simulation and rendering constraints, two-platform validation, and release packaging|

Only look in `.context/versions.md` if there is a possible compiler bug.

Read `.context/gametank_sdk.md` before writing or changing a GameTank program.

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

Ask before changing any of the tests.
