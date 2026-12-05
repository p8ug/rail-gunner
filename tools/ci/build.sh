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
# The Genesis version is built and its image looked
# at too.  The compiler runs the 68000's assembler and linker for it
# (vasmm68k_mot and vlink), which p8p8 does not come with: both workflows
# build them first (gillham/vbcc_vasm_vlink), and this fails without them.
#
# CI has no emulator and no ROM of a console.  The GameTank and the NES
# version run in this repository's own harnesses (gth, nth), which the C++
# compiler builds; the SNES version is only built, and its image looked at
# (tools/check_image.py).  tests/snes_test.py, tools/snes/hear.py and the
# speed measurements are for a computer that has MAME: see BUILD.md.
#
# To move to another p8p8: its version and the SHA-256 of its Linux archive.
# The bundled p8p8 of the offline build (tools/linux/p8p8, tools/windows/p8p8,
# tools/source, tools/UPSTREAM.md) moves with it: the X16 programs of the two
# are compared below, and differ when their 6502 code does.
set -eu

P8P8_VERSION=0.9.1
P8P8_SHA256=78d9a49fe0f12f3e147f1a56056ac0b61d5b87708cf2fc36798ab9d4c4ae29cc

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

make PCC="$pcc" test-nes test-snes
test -s build/nes/rail_gunner.nes
test -s build/snes/rail_gunner.sfc

for tool in vasmm68k_mot vlink; do
    command -v "$tool" >/dev/null 2>&1 || { echo "::error::$tool is not installed: the Genesis version cannot be built."; exit 1; }
done
make PCC="$pcc" test-genesis
test -s build/genesis/rail_gunner.gen
sha256sum build/genesis/rail_gunner.gen

# The MEGA65 port uses library routines added after p8p8 0.9.1.
mega65_commit=96ab0cac438dd45456ab84e94cc3623499b94886
mega65_lib="$upstream/mega65-$mega65_commit"
mkdir -p "$mega65_lib"
git -C "$mega65_lib" init -q
git -C "$mega65_lib" fetch -q --depth=1 https://github.com/gillham/p8p8-lib.git "$mega65_commit"
git -C "$mega65_lib" checkout -q --detach "$mega65_commit"
make PCC="$compiler/bin/p8c -lib $mega65_lib" mega65
test -s build/mega65/railgunner.prg
sha256sum build/mega65/railgunner.prg
