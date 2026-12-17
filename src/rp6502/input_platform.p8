; The Picocomputer's keyboard and its first gamepad as the game's actions
; (rp6502_input, which the machine keeps up to date in XRAM): the arrow keys,
; the d-pad or the left stick move; space, Z or X, or the gamepad's A or B,
; fire; enter or Start pauses; escape or C, or Select, goes back.
;
; A key that is down when the game begins counts only after it was let go:
; the enter that started the program is still down then, and would be START.
%import controls
%import rp6502_input

input {
    const bool CAN_EXIT = false
    const uword KEYBOARD = $fd00        ; in XRAM: 32 bytes
    const uword GAMEPADS = $fd20        ; and 40
    ubyte stale                         ; actions down since init(), not let go yet

    sub init() {
        void rp6502_input.keyboard_on(KEYBOARD)
        void rp6502_input.gamepads_on(GAMEPADS)
        stale = 0
        stale = poll()
    }

    sub shutdown() {
    }

    sub poll() -> ubyte {
        ubyte state = 0
        if rp6502_input.key(rp6502_input.KEY_ARROW_UP) {
            state |= controls.UP
        }
        if rp6502_input.key(rp6502_input.KEY_ARROW_DOWN) {
            state |= controls.DOWN
        }
        if rp6502_input.key(rp6502_input.KEY_ARROW_LEFT) {
            state |= controls.LEFT
        }
        if rp6502_input.key(rp6502_input.KEY_ARROW_RIGHT) {
            state |= controls.RIGHT
        }
        if rp6502_input.key(rp6502_input.KEY_SPACE) or rp6502_input.key(rp6502_input.KEY_Z) or rp6502_input.key(rp6502_input.KEY_X) {
            state |= controls.FIRE
        }
        if rp6502_input.key(rp6502_input.KEY_ENTER) {
            state |= controls.START
        }
        if rp6502_input.key(rp6502_input.KEY_ESCAPE) or rp6502_input.key(rp6502_input.KEY_C) {
            state |= controls.SELECT
        }
        if rp6502_input.gamepad(0) {
            ubyte way = rp6502_input.pad_dpad | rp6502_input.pad_sticks
            if way & rp6502_input.DPAD_UP != 0 {
                state |= controls.UP
            }
            if way & rp6502_input.DPAD_DOWN != 0 {
                state |= controls.DOWN
            }
            if way & rp6502_input.DPAD_LEFT != 0 {
                state |= controls.LEFT
            }
            if way & rp6502_input.DPAD_RIGHT != 0 {
                state |= controls.RIGHT
            }
            if rp6502_input.pad_btn0 & (rp6502_input.BTN0_A | rp6502_input.BTN0_B) != 0 {
                state |= controls.FIRE
            }
            if rp6502_input.pad_btn1 & rp6502_input.BTN1_START != 0 {
                state |= controls.START
            }
            if rp6502_input.pad_btn1 & rp6502_input.BTN1_SELECT != 0 {
                state |= controls.SELECT
            }
        }
        stale &= state
        return state & ~stale
    }
}
