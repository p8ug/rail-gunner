%import controls

input {
    ; QUIT on the title page ends the program: there is a BASIC prompt to go back to.
    const bool CAN_EXIT = true

    asmsub init() clobbers(A, X) {
        %asm {{
            php
            sei
            lda hook_installed
            bne _done
            stz pending_presses
            ldx #key_count-1
        _clear
            stz pressed_keys,x
            dex
            bpl _clear
            lda key_vector
            sta old_handler
            lda key_vector+1
            sta old_handler+1
            lda #<keyboard_event
            sta key_vector
            lda #>keyboard_event
            sta key_vector+1
            inc hook_installed
        _done
            plp
            rts
        }}
    }

    asmsub shutdown() clobbers(A, X, Y) {
        %asm {{
            php
            sei
            lda hook_installed
            beq _done
            lda old_handler
            sta key_vector
            lda old_handler+1
            sta key_vector+1
            stz hook_installed
            lda #$13          ; KERNAL kbdbuf_clear
            jsr $feab
        _done
            plp
            rts
        }}
    }

    asmsub poll() clobbers(X, Y) -> ubyte @A {
        %asm {{
            ; Merge connected physical pads. The standard KERNAL IRQ scans them.
            lda #$ff
            sta pad_buttons
            lda #4
            sta pad_index
        _port
            lda pad_index
            jsr $ff56         ; joystick_get: active-low buttons in A, present in Y
            cpy #0
            bne _next
            and pad_buttons
            sta pad_buttons
        _next
            dec pad_index
            bne _port

            lda pad_buttons
            eor #$ff
            tax
            and #$0f
            tay
            txa
            lsr a
            lsr a
            lsr a
            lsr a
            tax
            lda directions,y
            ora actions,x
            ; Snapshot held keys and consume short taps together, even if an IRQ
            ; reported both make and break since the last game frame.
            php
            sei
            ora pending_presses
            stz pending_presses
            ldx #key_count-1
        _keys
            ora pressed_keys,x
            dex
            bpl _keys
            plp
            rts
        }}
    }

    %asm {{
    key_vector = $032e
    hook_installed .byte 0
    old_handler .word 0
    pad_buttons .byte 0
    pad_index .byte 0

    pending_presses .byte 0
    ; X16 physical key numbers, independent of the active text layout.
    ; Dedicated cursors, keypad cursors, legacy aliases, Space/Enter/Esc/Tab.
    key_codes .byte $53,$54,$4f,$59, $60,$62,$5c,$66, $02,$01,$3a,$03, $3d,$2b,$6e,$10
    key_count = *-key_codes
    up    = p8b_controls.p8c_UP
    down  = p8b_controls.p8c_DOWN
    left  = p8b_controls.p8c_LEFT
    right = p8b_controls.p8c_RIGHT
    fire  = p8b_controls.p8c_FIRE
    start = p8b_controls.p8c_START
    quit  = p8b_controls.p8c_QUIT
    sel   = p8b_controls.p8c_SELECT
    key_masks .byte up,down,left,right, up,down,left,right, up,down,left,right, fire,start,quit,sel
    pressed_keys .fill key_count,0

    ; Decode the low and high nibbles of the SNES B/Y/Select/Start/U/D/L/R byte.
    directions .byte 0,right,left,left|right,down,down|right,down|left,down|left|right
               .byte up,up|right,up|left,up|left|right,up|down,up|down|right,up|down|left,up|down|left|right
    actions    .byte 0,start,sel,sel|start,0,start,sel,sel|start
               .byte fire,fire|start,fire|sel,fire|sel|start,fire,fire|start,fire|sel,fire|sel|start

    keyboard_event
        ; Preserve the KERNAL's incoming registers and status when chaining.
        php
        pha
        phx
        phy
        tay
        and #$7f
        ldx #key_count-1
    _find
        cmp key_codes,x
        beq _found
        dex
        bpl _find
        bra _chain
    _found
        tya
        bmi _released
        lda pressed_keys,x
        bne _chain           ; typematic repeats are not new presses
        lda key_masks,x
        tsb pending_presses
        bra _save
    _released
        lda #0
    _save
        sta pressed_keys,x
    _chain
        ply
        plx
        pla
        plp
        jmp (old_handler)
    }}
}
