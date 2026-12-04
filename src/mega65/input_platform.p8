; The MEGA65's joystick in port 2 and its keyboard as the game's actions
; (mega65_input): the cursor keys or the joystick move, space, Z or the
; joystick's button fire, RETURN pauses, C or RUN/STOP goes back.  X fires
; too, as a pad's second button does.
;
; A key that is down when the game begins counts only after it was let go:
; the RETURN of typing RUN is still down then, and would be START.
%import controls
%import mega65_input

input {
    const bool CAN_EXIT = false
    ubyte stale                     ; actions down since init(), not let go yet

    sub init() {
        stale = 0
        stale = poll()
    }

    sub shutdown() {
    }

    sub poll() -> ubyte {
        mega65.update_inputs()
        uword pad = mega65.player1_buttons
        ubyte state = 0
        if pad & mega65.INPUT_MASK_UP != 0 {
            state |= controls.UP
        }
        if pad & mega65.INPUT_MASK_DOWN != 0 {
            state |= controls.DOWN
        }
        if pad & mega65.INPUT_MASK_LEFT != 0 {
            state |= controls.LEFT
        }
        if pad & mega65.INPUT_MASK_RIGHT != 0 {
            state |= controls.RIGHT
        }
        if pad & (mega65.INPUT_MASK_A | mega65.INPUT_MASK_B) != 0 {
            state |= controls.FIRE
        }
        if pad & mega65.INPUT_MASK_START != 0 {
            state |= controls.START
        }
        ; RUN/STOP: the last row of the keyboard's, bit 7
        if pad & mega65.INPUT_MASK_C != 0 or mega65.key_row(%01111111) & $80 != 0 {
            state |= controls.SELECT
        }
        stale &= state
        return state & ~stale
    }
}
