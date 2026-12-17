#
# Makefile for Rail Gunner, a Prog8 program for two machines.
#
# It needs basic Windows or Unix shell tools, the p8p8 compiler as `p8c`,
# and the 64tass (or Tass64) assembler, which the compiler runs.
# x16emu runs the Commander X16 version, GameTankEmulator the GameTank's.
#
# The sources are in src/.  What a machine does in its own way is in
# src/cx16/ and src/gametank/, in modules of the same names, and -srcdirs
# names the one directory that belongs to the target, and behind it the
# directory of its processor (src/6502: the game's routines that are
# assembly there; src/68000 has them in Prog8).
#
# Make targets:
# all:
#     build/cx16/rail_gunner.prg (Commander X16) and
#     build/gametank/rail_gunner.gtr (GameTank: the image of the whole 2 MB
#     cartridge).  Each has a directory of its own, because the compiler's
#     other output files have the same names for both.
#     Beside the GameTank image, rail_gunner-flash.gtr is the one to give
#     to gtld: the same, with the unused banks as $$00, which gtld leaves
#     out (tools/gametank/flash_image.py).
#
# check:
#     a syntax check of both versions, without building them
#
# cx16:
#     builds the Commander X16 version and runs it in x16emu
#
# run:
#     builds the GameTank version and runs it in GameTankEmulator
#
# assets:
#     makes the GameTank's picture and sound data again, after a change in
#     tools/gametank/ (the results are checked in; the sound needs mido:
#     see BUILD.md)
#
# test:
#     builds both versions, then runs the GameTank version in gth, a
#     GameTank without a window (tools/gametank/gth.cpp, built with the C++
#     compiler), and compares what tests/gametank_test.py finds with
#     tests/expected/gametank.txt.  It also checks that the GameTank's
#     picture data is what tools/gametank/make_assets.py makes.
#
# debug:
#     build/gametank-debug/rail_gunner.gtr: the GameTank version with marks
#     on the screen that say how far it got on the way to the title page
#     (src/gametank/debug/dbg.p8 says what they mean)
#
# nes:
#     build/nes/rail_gunner.nes: the version for the NES with the MMC1, which
#     is being made (the arena in 30 columns).  It needs a p8c that has the
#     nesmmc1 target with nes.on_vblank and nes.save (p8p8 0.8.0 or later), and
#     is not part of `all`.  proto/nes/README.md says how it is measured;
#     build/nth is the NES without a window that tools/nes/ runs it in.
#
# snes:
#     build/snes/rail_gunner.sfc: the version for the SNES, which is being
#     made too.  It needs a p8c that has the snes target (p8p8 0.8.0 or later),
#     and is not part of `all`.  It is built with src/nes behind src/snes: the
#     pages of text and the HUD are the NES version's files.
#     tools/snes/snes.py runs it in MAME without a window.
#
# genesis:
#     build/genesis/rail_gunner.gen: a version for the Sega Genesis, which
#     is being made.  All of it is Prog8: it is also there to measure the
#     compiler's 68000 code.  It needs a p8c with the genesis
#     target, vasmm68k_mot and vlink.  tools/genesis/genesis.py runs it in
#     MAME, tools/genesis/profile.py says where its time goes.
#
# mega65:
#     build/mega65/railgunner.prg: a version for the MEGA65, which is being
#     made: the X16's 40 by 30 cells.  It needs a p8c whose library has
#     mega65_tiles.seen() and mega65_audio.release() (p8p8 0.10.0 or later).
#     xmega65 -prg build/mega65/railgunner.prg runs it.
#
# c64:
#     build/c64/railgunner64.prg: a version for the Commodore 64 (NTSC), which
#     is being made: the arena's 25 rows in the text screen, the HUD in its
#     top row, a picture every other tick, the song and the effects on the
#     SID.  x64sc build/c64/railgunner64.prg runs it; tools/c64/c64.py runs
#     it in VICE and says how fast it is.
#
# rp6502:
#     build/rp6502/rail_gunner.rp6502: a version for the Picocomputer 6502
#     (p8p8's rp6502 target, 0.13.1 or later), which is being made: the X16's
#     40 by 30 cells in three planes of the machine's video, the song and the
#     effects on its sound generator.  rp6502-emu build/rp6502/rail_gunner.rp6502
#     runs it; on the machine, load the file from its USB drive.
#
# host:
#     build/host/rail_gunner: a version for the computer that p8c runs on, a
#     program of its own with a window (p8p8's host target, through SDL2):
#     the X16's 40 by 30 cells.  It needs a p8c with the host target and SDL2
#     (brew install sdl2, apt install libsdl2-dev).  build/host/rail_gunner
#     runs it.
#
# test-nes:
#     builds the NES version and nth, and runs tests/nes_test.py: the pages,
#     a game in every mode and its speed, pause, the saved scores, the
#     drones' cells and the music's notes, compared with
#     tests/expected/nes.txt.  About 15 seconds; no emulator is needed.
#
# test-snes:
#     builds the SNES version and looks at the image's header.  When MAME
#     and its ROM of the SNES's sound chip are there (SNES_ROMS names the
#     directory with snes/spc700.rom), it also runs tests/snes_test.py in
#     MAME and compares with tests/expected/snes.txt: about two minutes.
#
# test-genesis:
#     builds the Genesis version and looks at the image's header.  When
#     blastem is there it runs tests/genesis_blastem.py: the image in
#     BlastEm's debugger for 20 seconds, with a window, which fails when
#     BlastEm reports anything (BlastEm, like a console, stops on uses of
#     the picture chip that MAME allows).  When
#     MAME is there it also runs tests/genesis_test.py in MAME and compares with
#     tests/expected/genesis.txt: about four minutes.
#
# test-c64:
#     builds the C64 version and, when VICE is there (x64sc, x128 and
#     c1541), runs tests/c64_test.py: the checks of the other versions'
#     tests on a C64 and on a C128 in C64 mode (whose border runs at
#     2 MHz), each in VICE, compared with tests/expected/c64.txt.
#
# test-rp6502:
#     builds the Picocomputer 6502 version and, when rp6502-emu is there, runs
#     tests/rp6502_test.py: the checks of the other versions' tests, with the
#     emulator driven by a script, compared with tests/expected/rp6502.txt.
#     About a minute.
#
# test-host:
#     builds the host version with -O 0 (build/host-test/rail_gunner, so
#     that a poke reaches every variable) and runs tests/host_test.py: the
#     shared checks, by p8p8's script of pads and pokes instead of the
#     clock, with no window, compared with tests/expected/host.txt.  About
#     6 seconds.
#
# clean:
#     removes everything in `build/`

# Cross-platform removal command
ifeq ($(OS),Windows_NT)
    CLEAN = del /S /Q build\*
    CP = copy
    RM = del /Q
    MD = mkdir
    NATIVE = $(subst /,\,$(1))
    PYTHON = py -3
    MV = cmd -c "move"
else
    CLEAN = rm -fr build/*
    CP = cp -p
    RM = rm -f
    MD = mkdir -p
    NATIVE = $(1)
    PYTHON = python3
    MV = mv
endif

PCC=p8c
PCCARGSCX16=-srcdirs src:src/cx16:src/6502 -asmlist -target cx16
PCCARGSGTC=-meminfo -srcdirs src:src/gametank:src/6502 -asmlist -target gametank
PCCARGSNES=-meminfo -srcdirs src:src/nes:src/6502 -asmlist -target nesmmc1
PCCARGSGEN=-srcdirs src:src/genesis:src/68000 -asmlist -target genesis
PCCARGSSNES=-meminfo -srcdirs src:src/snes:src/nes:src/6502 -asmlist -target snes
PCCARGSM65=-srcdirs src:src/mega65:src/6502 -asmlist -target mega65
PCCARGSC64=-srcdirs src:src/c64:src/6502 -asmlist -target c64
PCCARGSRP=-meminfo -srcdirs src:src/rp6502:src/6502 -asmlist -target rp6502
PCCARGSHOST=-srcdirs src:src/host:src/68000 -target host

# The host version on Windows: a program is a .exe, SDL2.dll (of the SDL2
# that SDL2_DIR names, which p8c also needs) goes beside it, the test reads
# the addresses from the linker's map (a Windows program has no symbols), and
# fc compares where there is no diff.
ifeq ($(OS),Windows_NT)
    EXE = .exe
    SDL2_DIR ?= C:\SDL2
    export SDL2_DIR
    HOSTDLL = copy /y "$(SDL2_DIR)\lib\x64\SDL2.dll" build\$(1)
    HOSTMAP = -Xlink -Wl,-map:build/host-test/rail_gunner.map
    HOSTDIFF = fc /b tests\expected\host.txt build\host_test.txt
else
    EXE =
    HOSTDLL =
    HOSTMAP =
    HOSTDIFF = diff tests/expected/host.txt build/host_test.txt
endif

CX16PRG	= build/cx16/rail_gunner.prg
GTROM	= build/gametank/rail_gunner.gtr
GTDEBUG	= build/gametank-debug/rail_gunner.gtr
NESROM	= build/nes/rail_gunner.nes
SNESROM	= build/snes/rail_gunner.sfc
GENROM	= build/genesis/rail_gunner.gen
M65PRG	= build/mega65/railgunner.prg
C64PRG	= build/c64/railgunner64.prg
RPROM	= build/rp6502/rail_gunner.rp6502
HOSTBIN	= build/host/rail_gunner$(EXE)
PROGS	= $(CX16PRG) $(GTROM)
SRCS	= src/rail_gunner.p8
COMMON	= $(SRCS) src/game.p8 src/scores.p8 src/controls.p8 src/life_field.p8 src/6502/game_hot.p8
CX16SRCS = $(COMMON) $(wildcard src/cx16/*)
GTSRCS	= $(COMMON) $(wildcard src/gametank/*.*)

GTH	= build/gth
CXX	?= c++

.PHONY:	all check test clean run cx16 assets debug nes snes genesis mega65 c64 rp6502 host test-host test-nes test-snes test-genesis test-c64 test-rp6502

all: $(PROGS)

build/cx16 build/gametank build/gametank-debug build/nes build/snes build/genesis build/mega65 build/c64 build/rp6502 build/host build/host-test:
	$(MD) $(call NATIVE,$@)

$(CX16PRG): $(CX16SRCS) | build/cx16
	$(PCC) $(PCCARGSCX16) -out build/cx16 $(SRCS)

$(GTROM): $(GTSRCS) | build/gametank
	@python3 tools/check_library.py gametank $(PCC)
	$(PCC) $(PCCARGSGTC) -out build/gametank $(SRCS)
	@python3 tools/gametank/flash_image.py $@

# the GameTank version with marks on the screen that say how far it got
debug:	$(GTDEBUG)

$(GTDEBUG): $(GTSRCS) src/gametank/debug/dbg.p8 | build/gametank-debug
	@python3 tools/check_library.py gametank $(PCC)
	$(PCC) $(subst src/gametank:,src/gametank/debug:src/gametank:,$(PCCARGSGTC)) -out build/gametank-debug $(SRCS)
	@python3 tools/gametank/bank_sums.py $@
	@python3 tools/gametank/flash_image.py $@

nes:	$(NESROM)

# The NES version needs p8p8's nes.on_vblank and nes.save (0.8.0 or later).
$(NESROM): $(COMMON) $(wildcard src/nes/*) | build/nes
	@python3 tools/check_library.py nes $(PCC)
	$(PCC) $(PCCARGSNES) -out build/nes $(SRCS)

snes:	$(SNESROM)

# The SNES version: its own directory first, then the NES version's, whose
# pages.p8, screens_platform.p8, text.p8 and music_platform.p8 it shares.
$(SNESROM): $(COMMON) $(wildcard src/snes/*) $(wildcard src/nes/*) | build/snes
	@python3 tools/check_library.py snes $(PCC)
	$(PCC) $(PCCARGSSNES) -out build/snes $(SRCS)

genesis:	$(GENROM)

# The Genesis version: its own directory, then src/68000 (the game's routines
# that are assembly on a 6502, in Prog8).  It needs vasmm68k_mot and vlink.
$(GENROM): $(SRCS) src/game.p8 src/scores.p8 src/controls.p8 src/life_field.p8 $(wildcard src/genesis/*) $(wildcard src/68000/*) | build/genesis
	$(PCC) $(PCCARGSGEN) -out build/genesis $(SRCS)

mega65:	$(M65PRG)

# The MEGA65 version: its own directory, then src/6502 (the 45GS02 runs the
# 6502 code of the game's routines that are assembly).  It needs
# mega65_tiles.seen() for the 30 rows (tools/check_library.py).  The program
# is railgunner.prg (-o): an underscore is a
# left arrow in a directory listing.
$(M65PRG): $(COMMON) $(wildcard src/mega65/*) | build/mega65
	@python3 tools/check_library.py mega65 $(PCC)
	$(PCC) $(PCCARGSM65) -o $(M65PRG) $(SRCS)

c64:	$(C64PRG)

# The C64 version: its own directory, then src/6502.  The program is
# railgunner64.prg (-o; railgunner.prg is the MEGA65's): an underscore is a left arrow in the C64's
# directory listing.
$(C64PRG): $(COMMON) $(wildcard src/c64/*) | build/c64
	$(PCC) $(PCCARGSC64) -o $(C64PRG) $(SRCS)

rp6502:	$(RPROM)

# The Picocomputer 6502 version: its own directory, then src/6502.  p8c
# writes the machine's ROM file itself.
$(RPROM): $(COMMON) $(wildcard src/rp6502/*) | build/rp6502
	@python3 tools/check_library.py rp6502 $(PCC)
	$(PCC) $(PCCARGSRP) -out build/rp6502 $(SRCS)

host:	$(HOSTBIN)

# The host version: its own directory, then src/68000 (the game's routines
# that are assembly on a 6502, in Prog8; the host has no 6502).  It needs
# p8p8's host target and SDL2 (tools/check_library.py).
$(HOSTBIN): $(SRCS) src/game.p8 src/scores.p8 src/controls.p8 src/life_field.p8 $(wildcard src/host/*) $(wildcard src/68000/*) | build/host
	@$(PYTHON) tools/check_library.py host $(PCC)
	$(PCC) $(PCCARGSHOST) -out build/host $(SRCS)
	$(call HOSTDLL,host)

test-host: $(SRCS) src/game.p8 src/scores.p8 src/controls.p8 src/life_field.p8 $(wildcard src/host/*) $(wildcard src/68000/*) | build/host-test
	@$(PYTHON) tools/check_library.py host $(PCC)
	$(PCC) $(PCCARGSHOST) -O 0 $(HOSTMAP) -out build/host-test $(SRCS)
	$(call HOSTDLL,host-test)
	$(PYTHON) tests/host_test.py > build/host_test.txt
	$(HOSTDIFF)
	@echo all host tests passed

# nth: a NES without a window, for tools/nes
build/nth: tools/nes/nth.cpp tools/gametank/mos6502/mos6502.cpp | build/nes
	$(CXX) -O2 -std=c++17 -w -o $@ tools/nes/nth.cpp tools/gametank/mos6502/mos6502.cpp

check:
	$(PCC) -check -quiet $(PCCARGSCX16) $(SRCS)
	$(PCC) -check -quiet $(PCCARGSGTC) $(SRCS)

clean:
	$(CLEAN)

run:	$(GTROM)
	GameTankEmulator $<

cx16:	$(CX16PRG)
	x16emu -prg $< -run

assets:
	python3 tools/gametank/make_assets.py
	python3 tools/gametank/make_sound.py

$(GTH): tools/gametank/gth.cpp tools/gametank/mos6502/mos6502.cpp tools/gametank/mos6502/mos6502.h | build/gametank
	$(CXX) -O2 -std=c++17 -w -o $@ tools/gametank/gth.cpp tools/gametank/mos6502/mos6502.cpp

test:	all $(GTH)
	python3 tools/gametank/make_assets.py --check
	python3 tests/gametank_test.py > build/gametank_test.txt
	diff tests/expected/gametank.txt build/gametank_test.txt
	@echo all tests passed

# The NES version in nth: its own tests, and those it shares with the SNES.
test-nes: $(NESROM) build/nth
	python3 tools/check_image.py $(NESROM)
	python3 tests/nes_test.py > build/nes_test.txt
	diff tests/expected/nes.txt build/nes_test.txt
	@echo all NES tests passed

# The SNES version: the image's header, and in MAME when MAME and its ROM of
# the sound chip are there (SNES_ROMS).
test-snes: $(SNESROM)
	python3 tools/check_image.py $(SNESROM)
	python3 tests/snes_test.py --compare tests/expected/snes.txt

# The Genesis version: the image's header, in BlastEm's debugger when blastem
# is there, and in MAME when MAME is there.
# (the tools ask the compiler that built it where its library is)
test-genesis: export P8P8_PCC = $(PCC)
test-genesis: $(GENROM)
	python3 tools/check_image.py $(GENROM)
	python3 tests/genesis_blastem.py --image $(GENROM)
	python3 tests/genesis_test.py --compare tests/expected/genesis.txt

# The Picocomputer 6502 version, in rp6502-emu when it is there.
test-rp6502: $(RPROM)
	python3 tests/rp6502_test.py --compare tests/expected/rp6502.txt

# The C64 version, in VICE (a C64 and a C128) when VICE is there.
test-c64: $(C64PRG) build/keys
	python3 tests/c64_input_test.py --compare tests/expected/c64_input.txt
	python3 tests/c64_test.py --compare tests/expected/c64.txt

# keys: the C64 version's input.poll() against a model of CIA 1, for
# tests/c64_input_test.py
build/keys: tools/c64/keys.cpp tools/gametank/mos6502/mos6502.cpp | build/c64
	$(CXX) -O2 -std=c++17 -w -o $@ tools/c64/keys.cpp tools/gametank/mos6502/mos6502.cpp

#
# end-of-file
#
