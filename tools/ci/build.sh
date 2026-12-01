#!/bin/sh
# What CI builds and tests, for a pull request and for a release
# (.github/workflows): Linux x86-64, in the repository's root.
#
#   sh tools/ci/build.sh
#
# It downloads the p8p8 release that is named here, builds and tests the
# Commander X16 and the GameTank version with it, and checks the offline X16
# build against that.  Then it builds and tests the NES and the SNES version:
# a release has all four, so this fails when one of them is not built (`make
# nes` and `make snes` stop when the p8p8 that is named here cannot build
# them: tools/check_library.py; 0.8.0 is the first that can).
#
# The Genesis version, which no release has, is built and its image looked
# at when the 68000's assembler and linker are installed (vasmm68k_mot and
# vlink, which the compiler runs; p8p8 does not come with them).  The
# workflow of a pull request builds them first (.github/workflows/ci.yml);
# the release workflow does not, and without them a notice says so.
#
# CI has no emulator and no ROM of a console.  The GameTank and the NES
# version run in this repository's own harnesses (gth, nth), which the C++
# compiler builds; the SNES version is only built, and its image looked at
# (tools/check_image.py).  tests/snes_test.py, tools/snes/hear.py and the
# speed measurements are for a computer that has MAME: see BUILD.md.
#
# To move to another p8p8: its version and the SHA-256 of its Linux archive.
set -eu

P8P8_VERSION=0.9.0
P8P8_SHA256=e3c8cd3493532e2fe6e1187b93b195d8fca4cf1a110459810a1b5d2ab6e51f3a

upstream="${RUNNER_TEMP:-/tmp}/p8p8"
mkdir -p "$upstream"
curl --fail --location --retry 3 \
    "https://github.com/gillham/p8p8/releases/download/v$P8P8_VERSION/p8p8-$P8P8_VERSION-linux-x86_64.tar.gz" \
    --output "$upstream/p8p8.tar.gz"
echo "$P8P8_SHA256  $upstream/p8p8.tar.gz" | sha256sum -c -
tar -xzf "$upstream/p8p8.tar.gz" -C "$upstream"
compiler="$upstream/p8p8-$P8P8_VERSION-linux-x86_64"
pcc="$compiler/bin/p8c -lib $compiler/lib/p8p8"
# (the compiler too: the Genesis version's tools ask `p8c` where its library is)
PATH="$PWD/tools/linux/64tass:$compiler/bin:$PATH"
export PATH

make PCC="$pcc" check test
sh build.sh
cmp build/RAILGUN.PRG build/cx16/rail_gunner.prg

make PCC="$pcc" test-nes test-snes
test -s build/nes/rail_gunner.nes
test -s build/snes/rail_gunner.sfc

if command -v vasmm68k_mot >/dev/null 2>&1 && command -v vlink >/dev/null 2>&1; then
    make PCC="$pcc" test-genesis
    sha256sum build/genesis/rail_gunner.gen
else
    echo "::notice::The Genesis version was not built: vasmm68k_mot and vlink are not installed."
fi
