; The Commodore 64's joystick in port 2 and its keyboard as the game's
; actions: the cursor keys or the joystick move, space, Z or the joystick's
; button fire, RETURN pauses, C or RUN/STOP goes back.
;
; Both are read from CIA 1: the joystick when no row of the keyboard is
; selected, a row of keys when it is (a key is a 0 there).  The joystick's
; lines are the lines that select the rows, so a direction or the button
; that is held selects a row too (down: row 1, which has Z), and a key of
; that row is then also seen in every row that is read: down and Z would be
; C as well.  The keys that the joystick's rows alone show (read with no
; row selected) are left out of the other rows.  When it holds two lines (a
; diagonal, or a direction and the button), its rows cannot be told apart,
; and their keys are not used: down and left with Z would be C too.
;
; A key that is down when the game begins counts only after it was let go:
; the RETURN of typing RUN is still down then, and would be START.
;
; forced is for a test that drives the game (tools/c64): when its bit 7 is
; set, poll() returns its other bits and reads nothing.
%import controls

input {
    const bool CAN_EXIT = false
    ubyte stale                     ; actions down since init(), not let go yet
    ubyte forced                    ; bit 7: these actions instead of the joystick's and the keys'
    ubyte stick                     ; the joystick's lines that are held (a bit is 1)
    ubyte ghosts                    ; the keys of the rows that the joystick selects
    bool alone                      ; the joystick holds one line or none

    sub init() {
        stale = 0
        stale = poll()
    }

    sub shutdown() {
    }

    ; The keys of a row of the keyboard that are down (a bit is 1 for a key),
    ; without those that the joystick's rows put there (stick, ghosts, alone:
    ; poll()).
    sub keys(ubyte row) -> ubyte {
        c64.CIA1PRA = row ^ $ff
        ubyte down = c64.CIA1PRB ^ $ff
        c64.CIA1PRA = $ff
        if row & stick == 0 {
            down &= ~ghosts
        } else if not alone {
            down = 0
        }
        return down
    }

    sub poll() -> ubyte {
        if forced & $80 != 0 {
            return forced & $7f
        }
        ubyte state = 0
        stick = (c64.CIA1PRA ^ $ff) & %00011111
        ghosts = c64.CIA1PRB ^ $ff      ; (no row selected: the joystick's rows' keys)
        alone = stick & (stick - 1) == 0
        if stick & %00001 != 0 {
            state |= controls.UP
        }
        if stick & %00010 != 0 {
            state |= controls.DOWN
        }
        if stick & %00100 != 0 {
            state |= controls.LEFT
        }
        if stick & %01000 != 0 {
            state |= controls.RIGHT
        }
        if stick & %10000 != 0 {
            state |= controls.FIRE
        }
        ; row 0: RETURN (bit 1), cursor right (2), cursor down (7)
        ubyte row0 = keys(%00000001)
        ; with a shift key (left: row 1 bit 7, right: row 6 bit 4) they are left and up
        bool shifted = keys(%00000010) & $80 != 0 or keys(%01000000) & $10 != 0
        if row0 & %00000100 != 0 {
            if shifted {
                state |= controls.LEFT
            } else {
                state |= controls.RIGHT
            }
        }
        if row0 & %10000000 != 0 {
            if shifted {
                state |= controls.UP
            } else {
                state |= controls.DOWN
            }
        }
        if row0 & %00000010 != 0 {
            state |= controls.START
        }
        ; Z: row 1 bit 4; space: row 7 bit 4; C: row 2 bit 4; RUN/STOP: row 7 bit 7
        ubyte row7 = keys(%10000000)
        if keys(%00000010) & $10 != 0 or row7 & $10 != 0 {
            state |= controls.FIRE
        }
        if keys(%00000100) & $10 != 0 or row7 & $80 != 0 {
            state |= controls.SELECT
        }
        stale &= state
        return state & ~stale
    }
}
