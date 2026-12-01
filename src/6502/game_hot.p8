; The routines of the game that are assembly on a 6502: what is done for
; every object in every tick, and so is most of a busy tick's time.
;
; This is the 6502's version, for the Commander X16, the GameTank, the NES
; and the SNES (-srcdirs has src/6502 after the machine's directory).
; src/68000/game_hot.p8 has the same routines in Prog8, for a machine with
; another processor: a routine here needs its counterpart there.
;
; The game's variables are the game block's: these routines belong to
; src/game.p8 and are only here because of their language.  The block is in
; the bank of the game on the machines that have banks.

hot {
    asmsub eraseObjects() clobbers(A, X, Y) {
        %asm {{
            ; The VERA address bank and increment were set by video.setup.
            lda p8b_game.p8v_px
            ldy p8b_game.p8v_py
            jsr p8b_hot.p8s_restoreCell
            ; (a machine whose video block draws the drones erases those that
            ; moved itself, but for the Life modes, whose cells are under them)
            .if p8b_video.p8c_DRAWS_DRONES != 0
            lda p8b_game.p8v_fieldMode
            beq _dronesKept
            .endif
            #p8b_gamemacros.eraseSlots p8b_game.p8v_hp, p8b_game.p8v_ex, p8b_game.p8v_ey, p8b_game.p8v_droneLimit, p8b_hot.p8s_restoreCell
        _dronesKept
            .if p8b_video.p8c_SHOTS_ARE_SPRITES == 0
            #p8b_gamemacros.eraseSlots p8b_game.p8v_sx, p8b_game.p8v_sx, p8b_game.p8v_sy,  #p8b_game.p8c_PULSES, p8b_hot.p8s_restoreCell
            #p8b_gamemacros.eraseSlots p8b_game.p8v_bx, p8b_game.p8v_bx, p8b_game.p8v_by,  #p8b_game.p8c_BOLTS, p8b_hot.p8s_restoreCell
            .endif
            #p8b_gamemacros.eraseSlots p8b_game.p8v_life, p8b_game.p8v_dx, p8b_game.p8v_dy,  #p8b_game.p8c_DROPS, p8b_hot.p8s_restoreCell
            rts
        }}
    }

    ; Called by the object erase loops with X and Y live.
    asmsub restoreCell(ubyte x @A, ubyte y @Y) clobbers(A) {
        %asm {{
            pha
            lda p8b_game.p8v_fieldMode
            beq _blank
            pla
            sta p8b_game.p8v_restoreX
            sty p8b_game.p8v_restoreY
            txa                     ; (not phx: one of the machines has a 6502)
            pha
            tya
            pha
            jsr p8b_game.p8s_restoreLifeCell
            pla
            tay
            pla
            tax
            rts
        _blank
            pla
            jmp p8b_video.p8s_background
        }}
    }

    ; Most rows that a shot crosses are empty, and looking for a target in each
    ; of them is most of the work of a busy tick.  So note once, before the shots
    ; move, which rows have anything that a shot could hit, and which columns:
    ; a shot looks only where both its row and its column have something.
    ; While the shots are moved nothing changes rows or columns: a wreck leaves
    ; its pod and its shards in its own cell, and a blast is resolved
    ; afterwards.  (A pod that a shot leaves in a Life cell notes its column
    ; itself: game.dropPod().)
    asmsub markRows() clobbers(A, X, Y) {
        %asm {{
            ldx #29
            lda #0
        _clear
            sta p8b_game.p8v_rowTargets,x
            dex
            bpl _clear
            ldx #39
        _clearColumns
            sta p8b_game.p8v_colTargets,x
            dex
            bpl _clearColumns
            ldx #0
        _drones
            lda p8b_game.p8v_hp,x
            beq _noDrone
            ldy p8b_game.p8v_ey,x
            sta p8b_game.p8v_rowTargets,y
            ldy p8b_game.p8v_ex,x
            sta p8b_game.p8v_colTargets,y
        _noDrone
            inx
            cpx p8b_game.p8v_droneLimit
            bcc _drones
            ldx #p8b_game.p8c_RAIL_PODS-1
        _railPods
            lda p8b_game.p8v_railPodAge,x
            beq _noRailPod
            ldy p8b_game.p8v_railPodY,x
            sta p8b_game.p8v_rowTargets,y
            ldy p8b_game.p8v_railPodX,x
            sta p8b_game.p8v_colTargets,y
        _noRailPod
            dex
            bpl _railPods
            ldx #p8b_game.p8c_DROPS-1
        _pods
            lda p8b_game.p8v_life,x
            beq _noPod
            ldy p8b_game.p8v_dy,x
            sta p8b_game.p8v_rowTargets,y
            ldy p8b_game.p8v_dx,x
            sta p8b_game.p8v_colTargets,y
        _noPod
            dex
            bpl _pods
            ldx #p8b_game.p8c_BOLTS-1
        _bolts
            lda p8b_game.p8v_bx,x
            beq _noBolt
            ldy p8b_game.p8v_by,x
            sta p8b_game.p8v_rowTargets,y
            ldy p8b_game.p8v_bx,x
            sta p8b_game.p8v_colTargets,y
        _noBolt
            dex
            bpl _bolts
            rts
        }}
    }

    ; These scans run twice per live pulse. Check rows first and preserve slot
    ; order when cells are shared. Only the player can target falling charges.
    asmsub railPodAt(ubyte x @R0, ubyte y @R1, bool includeCharge @Y) clobbers(X) -> ubyte @A {
        %asm {{
            ldx #0
        _loop
            lda p8b_game.p8v_railPodY,x
            cmp cx16.r1L
            bne _next
            lda p8b_game.p8v_railPodX,x
            cmp cx16.r0L
            bne _next
            lda p8b_game.p8v_railPodAge,x
            beq _next
            cmp #p8b_game.p8c_RAIL_POD_CHARGE
            bcc _found
            cpy #0
            bne _found
        _next
            inx
            cpx #p8b_game.p8c_RAIL_PODS
            bcc _loop
            lda #$ff
            rts
        _found
            txa
            rts
        }}
    }

    asmsub boltAt(ubyte x @R0, ubyte y @R1) clobbers(X) -> ubyte @A {
        %asm {{
            ldx #0
        _loop
            lda p8b_game.p8v_by,x
            cmp cx16.r1L
            bne _next
            lda p8b_game.p8v_bx,x
            cmp cx16.r0L
            beq _found
        _next
            inx
            cpx #p8b_game.p8c_BOLTS
            bcc _loop
            lda #$ff
            rts
        _found
            txa
            rts
        }}
    }

    asmsub droneAt(ubyte x @R0, ubyte y @R1) clobbers(X) -> ubyte @A {
        %asm {{
            ldx #0
        _loop
            lda p8b_game.p8v_ey,x
            cmp cx16.r1L
            bne _next
            lda p8b_game.p8v_ex,x
            cmp cx16.r0L
            bne _next
            lda p8b_game.p8v_hp,x
            bne _found
        _next
            inx
            cpx p8b_game.p8v_droneLimit
            bcc _loop
            lda #$ff
            rts
        _found
            txa
            rts
        }}
    }

    asmsub podAt(ubyte x @R0, ubyte y @R1) clobbers(X) -> ubyte @A {
        %asm {{
            ldx #0
        _loop
            lda p8b_game.p8v_dy,x
            cmp cx16.r1L
            bne _next
            lda p8b_game.p8v_dx,x
            cmp cx16.r0L
            bne _next
            lda p8b_game.p8v_life,x
            bne _found
        _next
            inx
            cpx #p8b_game.p8c_DROPS
            bcc _loop
            lda #$ff
            rts
        _found
            txa
            rts
        }}
    }

    asmsub blastTargets() clobbers(A, X, Y) {
        %asm {{
            #p8b_gamemacros.blastSlots p8b_game.p8v_hp, p8b_game.p8v_ex, p8b_game.p8v_ey, p8b_game.p8v_droneLimit, true, p8b_game.p8s_wreck
            #p8b_gamemacros.blastSlots p8b_game.p8v_life, p8b_game.p8v_dx, p8b_game.p8v_dy, #p8b_game.p8c_DROPS, false, p8b_game.p8s_wreck
            #p8b_gamemacros.blastSlots p8b_game.p8v_bx, p8b_game.p8v_bx, p8b_game.p8v_by, #p8b_game.p8c_BOLTS, false, p8b_game.p8s_wreck
            #p8b_gamemacros.blastSlots p8b_game.p8v_railPodAge, p8b_game.p8v_railPodX, p8b_game.p8v_railPodY, #p8b_game.p8c_RAIL_PODS, false, p8b_game.p8s_wreck
            rts
        }}
    }
}

; The assembly macros of these routines.  They are outside their block because on the
; GameTank that block is in a bank of the cartridge, and there the assembler
; has it inside a macro of its own, where a macro with parameters cannot be
; defined.  A macro is no code: this block takes no room.
gamemacros {
    %option force_output
    %asm {{
        ; Erase the cells of the slots that are in use: \1 says which are,
        ; \2 and \3 are their columns and rows, \4 the number of slots,
        ; \5 the routine that erases a cell.
        eraseSlots .macro
            ldx #0
        _loop
            lda \1,x
            beq _next
            lda \2,x
            ldy \3,x
            jsr \5
        _next
            inx
            cpx \4
            bcc _loop
        .endmacro

        ; Clear the slots that are inside the blast, the same parameters;
        ; \5 says whether a slot is a drone, which \6 wrecks.
        blastSlots .macro
            ldx #0
        _loop:
            lda \1,x
            beq _next
            lda \3,x
            cmp p8b_game.p8v_blastTop
            bcc _next
            cmp p8b_game.p8v_blastBottom
            bcs _next
            lda \2,x
            cmp p8b_game.p8v_blastLeft
            bcc _next
            cmp p8b_game.p8v_blastRight
            bcs _next
            lda #0
            sta \1,x
            .if \5
                txa
                pha
                jsr \6
                pla
                tax
            .endif
        _next:
            inx
            cpx \4
            bcc _loop
        .endmacro
    }}
}
