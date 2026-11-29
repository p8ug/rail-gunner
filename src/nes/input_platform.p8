; The NES's first controller as the game's actions.
%import controls

input {
    const bool CAN_EXIT = false

    sub init() {
    }

    sub shutdown() {
    }

    sub poll() -> ubyte {
        ubyte pad = nes.pad(0)
        ubyte state = 0
        if pad & nes.PAD_UP != 0 {
            state |= controls.UP
        }
        if pad & nes.PAD_DOWN != 0 {
            state |= controls.DOWN
        }
        if pad & nes.PAD_LEFT != 0 {
            state |= controls.LEFT
        }
        if pad & nes.PAD_RIGHT != 0 {
            state |= controls.RIGHT
        }
        if pad & (nes.PAD_A | nes.PAD_B) != 0 {
            state |= controls.FIRE
        }
        if pad & nes.PAD_START != 0 {
            state |= controls.START
        }
        if pad & nes.PAD_SELECT != 0 {
            state |= controls.SELECT
        }
        return state
    }
}
