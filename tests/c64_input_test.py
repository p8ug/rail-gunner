#!/usr/bin/env python3
"""The test of the C64 version's keyboard and joystick, which `make test-c64`
runs (before the tests in VICE, and without VICE: CI runs it too).

The game's own input.poll() runs in build/keys (tools/c64/keys.cpp), a 6502
with a model of CIA 1's wiring, where a held key joins its row's line and its
column's and the joystick in port 2 pulls the rows' lines low: what a real
C64 does, ghosts and all.  VICE cannot be used for this: its monitor can hold
the joystick, but it can only type into the KERNAL's buffer, and the game reads
the keyboard's matrix.

Every position of the joystick that a joystick can be in (a direction or a
diagonal, the button or not) is tried with each key and with none, and what
poll() returns must be the joystick's actions and those of the keys that can
be told apart from the joystick (KEYS_RULE).  Some cases are also printed by
name, and `make test-c64` compares that with tests/expected/c64_input.txt.
"""
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PRG = ROOT / "build" / "c64" / "railgunner64.prg"
KEYS = ROOT / "build" / "keys"

UP, DOWN, LEFT, RIGHT, FIRE, START, BACK = 1, 2, 4, 8, 16, 32, 128     # src/controls.p8 (BACK: SELECT)
NAMES = ((UP, "up"), (DOWN, "down"), (LEFT, "left"), (RIGHT, "right"), (FIRE, "fire"), (START, "start"),
         (BACK, "back"))

# a key: its row and column of the matrix (row 0 is port A's bit 0, column 0 port B's)
MATRIX = {"Z": (1, 4), "SPACE": (7, 4), "C": (2, 4), "RUN/STOP": (7, 7), "RETURN": (0, 1),
          "CRSR RIGHT": (0, 2), "CRSR DOWN": (0, 7), "LEFT SHIFT": (1, 7), "RIGHT SHIFT": (6, 4),
          # keys that are nothing in the game, in the rows and columns of those that are
          "A": (1, 2), "W": (1, 1), "X": (2, 7), "M": (4, 4), "Q": (7, 6)}
SHIFTS = ("LEFT SHIFT", "RIGHT SHIFT")
PRESSES = [(), ("Z",), ("SPACE",), ("C",), ("RUN/STOP",), ("RETURN",), ("CRSR RIGHT",), ("CRSR DOWN",),
           ("LEFT SHIFT",), ("RIGHT SHIFT",), ("A",), ("W",), ("X",), ("M",), ("Q",)]
PRESSES += [(shift, key) for shift in SHIFTS for key in ("CRSR RIGHT", "CRSR DOWN")]
# the joystick: a bit for each of its lines, port A's bits 0 to 4 (and so rows 0 to 4)
STICK = [vertical | horizontal | button for vertical in (0, UP, DOWN) for horizontal in (0, LEFT, RIGHT)
         for button in (0, FIRE)]


def label(name):
    for line in open(PRG.with_suffix(".vice-mon-list")):
        parts = line.split()
        if len(parts) == 3 and parts[2] == name:
            return parts[1]
    sys.exit("no label " + name)


def actions(value):
    return ", ".join(name for bit, name in NAMES if value & bit) or "nothing"


def KEYS_RULE(stick, press):
    """What poll() should return: the joystick's actions, and those of each key
    that can be told apart from it.  A held line of the joystick selects its row
    (up 0, down 1, left 2, right 3, fire 4), so a key in that row is seen in every
    row that is read.  A key in another row cannot be seen when a key of the
    joystick's rows is in its column; a key in the joystick's row is seen when the
    joystick holds that line alone (with two lines, two rows read the same).
    Two keys in one column join their rows' lines, so a held line pulls the other
    row's low too, and the joystick is read as holding both (left shift and
    cursor down, with the joystick up: up and down); a C64 does that as well."""
    rows = {n for n in range(5) if stick >> n & 1}
    joined = True
    while joined:
        joined = False
        for key in press:
            for other in press:
                row, column = MATRIX[key]
                if row in rows and MATRIX[other][1] == column and MATRIX[other][0] < 5 \
                        and MATRIX[other][0] not in rows:
                    rows.add(MATRIX[other][0])
                    joined = True
    stick = sum(1 << n for n in rows)
    seen = set()
    for key in press:
        row, column = MATRIX[key]
        if row in rows:
            if len(rows) == 1:
                seen.add(key)
        elif not any(MATRIX[other][0] in rows and MATRIX[other][1] == column for other in press if other != key):
            seen.add(key)
    shifted = any(s in seen for s in SHIFTS)
    value = stick
    for key in seen:
        value |= {"Z": FIRE, "SPACE": FIRE, "C": BACK, "RUN/STOP": BACK, "RETURN": START,
                  "CRSR RIGHT": LEFT if shifted else RIGHT, "CRSR DOWN": UP if shifted else DOWN}.get(key, 0)
    return value


def run(cases):
    lines = ["%x 0 %s" % (stick, " ".join("%x" % (MATRIX[k][0] * 8 + MATRIX[k][1]) for k in press))
             for stick, press in cases]
    out = subprocess.run([str(KEYS), str(PRG), label(".p8b_input:p8s_poll"), label(".p8b_input:p8v_stale"),
                          label(".p8b_input:p8v_forced")], input="\n".join(lines) + "\n",
                         capture_output=True, text=True, check=True).stdout.split()
    return [int(v, 16) for v in out]


# (the joystick, the keys, what the line says)
NAMED = [(0, ("Z",), "Z"), (0, ("SPACE",), "space"), (0, ("C",), "C"), (0, ("RUN/STOP",), "RUN/STOP"),
         (0, ("RETURN",), "RETURN"), (0, ("CRSR RIGHT",), "cursor right"), (0, ("CRSR DOWN",), "cursor down"),
         (0, ("LEFT SHIFT", "CRSR RIGHT"), "left shift and cursor right"),
         (0, ("RIGHT SHIFT", "CRSR DOWN"), "right shift and cursor down"),
         (DOWN, (), "the joystick down"), (DOWN | LEFT | FIRE, (), "the joystick down, left and fire"),
         (DOWN, ("Z",), "the joystick down and Z"), (DOWN, ("SPACE",), "the joystick down and space"),
         (DOWN, ("C",), "the joystick down and C"), (DOWN, ("RUN/STOP",), "the joystick down and RUN/STOP"),
         (DOWN, ("A",), "the joystick down and A"),
         (DOWN | LEFT, ("Z",), "the joystick down and left and Z"),
         (LEFT, ("C",), "the joystick left and C"), (LEFT, ("Z",), "the joystick left and Z"),
         (UP, ("RETURN",), "the joystick up and RETURN"), (FIRE, ("M",), "fire and M"),
         (FIRE, ("C",), "fire and C"), (RIGHT | FIRE, ("SPACE",), "the joystick right and fire and space")]


def main():
    named = run([(stick, press) for stick, press, _ in NAMED])
    for (stick, press, words), value in zip(NAMED, named):
        print("%s: %s" % (words, actions(value)))
    cases = [(stick, press) for stick in STICK for press in PRESSES]
    wrong = [(stick, press, value) for (stick, press), value in zip(cases, run(cases))
             if value != KEYS_RULE(stick, press)]
    for stick, press, value in wrong[:20]:
        print("WRONG: the joystick %s with %s: %s, not %s" % (actions(stick), " and ".join(press) or "no key",
                                                             actions(value), actions(KEYS_RULE(stick, press))))
    print("%d positions of the joystick with %d presses of keys: %s" % (
        len(STICK), len(PRESSES), "%d wrong" % len(wrong) if wrong else "as they should be"))


if __name__ == "__main__":
    if "--compare" not in sys.argv:
        main()
        sys.exit(0)
    import contextlib
    import difflib
    import io
    expected = Path(sys.argv[sys.argv.index("--compare") + 1]).read_text()
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        main()
    (ROOT / "build" / "c64_input_test.txt").write_text(out.getvalue())
    if out.getvalue() != expected:
        sys.stdout.writelines(difflib.unified_diff(expected.splitlines(True), out.getvalue().splitlines(True),
                                                   "tests/expected/c64_input.txt", "build/c64_input_test.txt"))
        sys.exit(1)
    print("all C64 input tests passed")
