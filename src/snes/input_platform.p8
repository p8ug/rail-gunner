; The SNES's first controller as the game's actions.
%import controls

input {
    const bool CAN_EXIT = false

    sub init() {
    }

    sub shutdown() {
    }

    sub poll() -> ubyte {
        uword pad = snes.pad(0)
        ubyte state = 0
        if pad & snes.PAD_UP != 0 {
            state |= controls.UP
        }
        if pad & snes.PAD_DOWN != 0 {
            state |= controls.DOWN
        }
        if pad & snes.PAD_LEFT != 0 {
            state |= controls.LEFT
        }
        if pad & snes.PAD_RIGHT != 0 {
            state |= controls.RIGHT
        }
        if pad & (snes.PAD_A | snes.PAD_B | snes.PAD_Y) != 0 {
            state |= controls.FIRE
        }
        if pad & snes.PAD_START != 0 {
            state |= controls.START
        }
        if pad & snes.PAD_SELECT != 0 {
            state |= controls.SELECT
        }
        return state
    }
}
