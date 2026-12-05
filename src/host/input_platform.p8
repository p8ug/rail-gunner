; The host's game controllers and keyboard as the game's actions (host_input,
; which adds the keyboard to pad 0): the arrow keys, the d-pad or the left
; stick move; space, Z or a controller's A fires, and X or B too; enter or
; Start pauses; escape, C or Back (SELECT) goes back.  Closing the window
; (or Cmd-Q, Alt-F4) ends the game; escape on the title page does not, as on
; the consoles (CAN_EXIT).
;
; A key that is down when the game begins counts only after it was let go.
%import controls
%import host_input

input {
    const bool CAN_EXIT = false
    ubyte stale                     ; actions down since init(), not let go yet

    sub init() {
        host_input.init()
        stale = 0
        stale = poll()
    }

    sub shutdown() {
    }

    sub poll() -> ubyte {
        host_input.update()
        uword pad = host_input.pads[0]
        ubyte state = 0
        if pad & host_input.UP != 0 {
            state |= controls.UP
        }
        if pad & host_input.DOWN != 0 {
            state |= controls.DOWN
        }
        if pad & host_input.LEFT != 0 {
            state |= controls.LEFT
        }
        if pad & host_input.RIGHT != 0 {
            state |= controls.RIGHT
        }
        if pad & (host_input.A | host_input.B) != 0 {
            state |= controls.FIRE
        }
        if pad & host_input.START != 0 {
            state |= controls.START
        }
        if pad & host_input.SELECT != 0 or host_input.key(host_input.KEY_A + 2) {      ; C
            state |= controls.SELECT
        }
        stale &= state
        return state & ~stale
    }
}
