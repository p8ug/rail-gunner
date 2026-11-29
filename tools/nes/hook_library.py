#!/usr/bin/env python3
"""A copy of p8p8's library whose NES vertical blank calls a routine of the program's.

    python3 tools/nes/hook_library.py build/p8p8lib
    p8c -lib build/p8p8lib -target nesmmc1 ...

The stock library's vertical blank (targets/nes/syslib.p8, _nmi) writes its
own draw queue and nothing else.  The copy first calls the routine whose
address is at $07fe, when $07ff is not 0: the prototype's video.hook() puts
video.write() there.  It is for measuring what such a call is worth
(proto/nes/README.md), not a proposal of how the library should spell it.
"""
import shutil
import subprocess
import sys
from pathlib import Path

target = Path(sys.argv[1])
source = Path(subprocess.run(["p8c", "-libpath"], capture_output=True, text=True, check=True).stdout.strip().split()[-1])
if target.exists():
    shutil.rmtree(target)
shutil.copytree(source, target)
syslib = target / "targets" / "nes" / "syslib.p8"
text = syslib.read_text()
before = """            lda  nes.queue_busy
            bne  _done
            bit  $2002
"""
after = """            lda  $07ff                  ; (prototype) a routine of the program's for the blank
            beq  +
            jsr  _user
+           lda  nes.queue_busy
            bne  _done
            bit  $2002
"""
if text.count(before) != 1 or text.count("_irq        rti\n") != 1:
    sys.exit("hook_library: the library's vertical blank is not what this was written for")
text = text.replace(before, after).replace("_irq        rti\n", "_irq        rti\n_user       jmp  ($07fe)\n")
syslib.write_text(text)
print("%s: the library of %s with the hook" % (target, source))
