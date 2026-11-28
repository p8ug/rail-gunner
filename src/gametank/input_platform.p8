; Rail Gunner input for the GameTank: the first gamepad, as the game's one byte
; of buttons.  A and B fire, START pauses, C goes back.
%import gametank
%import gametank_input

%import controls

input {
    %option overlay_data

    ; A console has nowhere to exit to: QUIT on the title page does nothing.
    const bool CAN_EXIT = false

    sub init() {
        dbg.step(7)
    }

    sub shutdown() {
    }

    ; Only the gamepad in port 1 is read.  A port with nothing in it does
    ; not have to read as "nothing pressed" on a console (in GameTankEmulator
    ; it does), so the two cannot simply be taken together.
    sub poll() -> ubyte {
        gametank.update_inputs()
        dbg.once(24)
        uword pads = gametank.player1_buttons
        ubyte state = 0
        if pads & gametank.INPUT_MASK_UP != 0 {
            state |= controls.UP
        }
        if pads & gametank.INPUT_MASK_DOWN != 0 {
            state |= controls.DOWN
        }
        if pads & gametank.INPUT_MASK_LEFT != 0 {
            state |= controls.LEFT
        }
        if pads & gametank.INPUT_MASK_RIGHT != 0 {
            state |= controls.RIGHT
        }
        if pads & (gametank.INPUT_MASK_A | gametank.INPUT_MASK_B) != 0 {
            state |= controls.FIRE
        }
        if pads & gametank.INPUT_MASK_START != 0 {
            state |= controls.START
        }
        if pads & gametank.INPUT_MASK_C != 0 {
            state |= controls.SELECT
        }
        return state
    }
}
