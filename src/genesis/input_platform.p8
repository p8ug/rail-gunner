; The Genesis's first controller as the game's actions.  A controller of
; three buttons has no Select: C is "go back", A and B fire.
%import controls

input {
    const bool CAN_EXIT = false

    sub init() {
    }

    sub shutdown() {
    }

    sub poll() -> ubyte {
        uword pad = genesis.pad(0)
        ubyte state = 0
        if pad & genesis.PAD_UP != 0 {
            state |= controls.UP
        }
        if pad & genesis.PAD_DOWN != 0 {
            state |= controls.DOWN
        }
        if pad & genesis.PAD_LEFT != 0 {
            state |= controls.LEFT
        }
        if pad & genesis.PAD_RIGHT != 0 {
            state |= controls.RIGHT
        }
        if pad & (genesis.PAD_A | genesis.PAD_B) != 0 {
            state |= controls.FIRE
        }
        if pad & genesis.PAD_START != 0 {
            state |= controls.START
        }
        if pad & (genesis.PAD_C | genesis.PAD_MODE) != 0 {
            state |= controls.SELECT
        }
        return state
    }
}
