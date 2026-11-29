#!/bin/sh
# What CI builds and tests, for a pull request and for a release
# (.github/workflows): Linux x86-64, in the repository's root.
#
#   sh tools/ci/build.sh
#
# It downloads the p8p8 release that is named here, builds and tests the
# Commander X16 and the GameTank version with it, and checks the offline X16
# build against that.  The NES and the SNES version are built and tested when
# that p8p8 can build them (tools/check_library.py: 0.8.0 is the first that
# can); with an older one a warning says that they were left out.
#
# CI has no emulator and no ROM of a console.  The GameTank and the NES
# version run in this repository's own harnesses (gth, nth), which the C++
# compiler builds; the SNES version is only built, and its image looked at
# (tools/check_image.py).  tests/snes_test.py, tools/snes/hear.py and the
# speed measurements are for a computer that has MAME: see BUILD.md.
#
# To move to another p8p8: its version and the SHA-256 of its Linux archive.
set -eu

P8P8_VERSION=0.8.0
P8P8_SHA256=b56f04c6881e7046d5f54feb0059d5bef6f0f747df6c97bb558c9b0ba980e4b9

upstream="${RUNNER_TEMP:-/tmp}/p8p8"
mkdir -p "$upstream"
curl --fail --location --retry 3 \
    "https://github.com/gillham/p8p8/releases/download/v$P8P8_VERSION/p8p8-$P8P8_VERSION-linux-x86_64.tar.gz" \
    --output "$upstream/p8p8.tar.gz"
echo "$P8P8_SHA256  $upstream/p8p8.tar.gz" | sha256sum -c -
tar -xzf "$upstream/p8p8.tar.gz" -C "$upstream"
compiler="$upstream/p8p8-$P8P8_VERSION-linux-x86_64"
pcc="$compiler/bin/p8c -lib $compiler/lib/p8p8"
PATH="$PWD/tools/linux/64tass:$PATH"
export PATH

make PCC="$pcc" check test
sh build.sh
cmp build/RAILGUN.PRG build/cx16/rail_gunner.prg

# (word splitting of $pcc is wanted: the compiler and its arguments)
if python3 tools/check_library.py nes $pcc && python3 tools/check_library.py snes $pcc; then
    make PCC="$pcc" test-nes test-snes
else
    echo "::warning::The NES and the SNES version were not built: p8p8 $P8P8_VERSION cannot build them."
fi
