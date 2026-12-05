; Rail Gunner video for the SNES: the arena, and how text gets to the screen
; (the pages and the HUD themselves are the NES version's files, which this
; one is built with: src/nes/screens_platform.p8, pages.p8 and text.p8).
;
; The picture is 32 by 28 tiles.  The game's grid is 30 columns wide, as on
; the NES, and its rows 1 to 28 are the picture's 28: the layers are moved up
; by a row.
;
; - Layer 1 is everything that is drawn: the game's cells and the text.  The
;   library keeps a copy of a layer's map in RAM (snes.MAP1_COPY) and sends
;   all of it to the picture chip in a vertical blank when it is told that
;   the copy changed.  cell(), background() and the text write into the
;   copy, which costs a few instructions, and nothing else until the tick or
;   the page is complete: flushCells(), present() and showGrid() say
;   "changed" (shows(): snes.map_changed()).  So a tick that erases everything and draws it
;   again is never seen half done.
; - Layer 2 is the X16 version's grid of lines under the arena, drawn once.
;   It is shown with the arena and not with a page of text: the routine of
;   the vertical blank (blank.layers(), snes.on_vblank) says which layers
;   are shown, from `shown`, in the blank that sends the map.
;
; A word of the map is a tile and its colour, as on the X16: the low byte is
; the tile (a character's code, or the X16 version's tiles from 128), the
; high byte the shade, which is the X16's colour 0 to 15.  That is the chip's
; own word: a tile is there four times, each in one of the four bit planes
; (the shade's low two bits choose which: bits 8 and 9 of the tile's
; number), and a palette's colours 1, 2, 4 and 8 are four of the shades (the
; shade's bits 2 and up are the palette).  Shades 16 to 19 are this
; version's own, in palette 4: the white and the orange of a blast's
; middle, the dim yellow of a line that flashes, and the grid's lines.
;
; Text has the colour of its two by two tiles, as on the NES (text.p8):
; `tints` has which of four for each such block, and tintShade[] the shade.

%import syslib

video {
    const ubyte SHIP = 128
    const ubyte GRID_CELL = 129
    const ubyte GRID_RIGHT = 130
    const ubyte GRID_BOTTOM = 131
    const ubyte PULSE = 132
    const ubyte SHARD = 133
    const ubyte TRAIN = 134
    const ubyte PATROL = 135
    const ubyte ARMORED = 136
    const ubyte BOLT = 137
    const ubyte CELL = 138
    const ubyte POD_WAKING = 139
    const ubyte POD_ARMED = 140
    const ubyte RAIL = 141
    const ubyte BAR = 142
    const ubyte BURST = 143
    const ubyte GRID_CORNER = 144
    const ubyte GUN_RIGHT = 145
    const ubyte GUN_UP = 146
    const ubyte RAIL_POD_SEED = 147
    const ubyte RAIL_SHOT_RIGHT = 148
    const ubyte RAIL_SHOT_UP = 149
    const ubyte RAIL_CHARGE = 150
    const ubyte IMPACT_FLASH = 151
    const ubyte IMPACT_SMOKE = 152
    const ubyte IMPACT_FRAGMENT = 153
    const ubyte TRAIN_FLAP = 154
    const ubyte SHIP_WARNING = 155
    const ubyte AMMO_PACK = 156
    const ubyte RESERVE_PACK = 157
    const ubyte BLAST_MIDDLE = 160      ; a blast's own tiles: 160 to 165
    const ubyte BORDER_COLOR = 2
    const ubyte GRID_COLOR = 18         ; the X16's grid colour at 60% of its brightness
    const ubyte COLUMNS = 30            ; the grid's width, which is the arena's
    const bool DRAWS_DRONES = false     ; the game draws the drones: game.drawObjects()
    const bool SHOTS_ARE_SPRITES = false    ; the pulses and the bolts are cells of the grid
    const bool HALF_PICTURES = false       ; a picture every tick (the C64 draws one every other tick)

    const ubyte TOP = 3                 ; the rows of the grid that are cells: 3 to 27
    const ubyte ROWS = 25
    const ubyte BLASTS = 36             ; one for every drone
    const ubyte MIDDLE_SHADE = 16       ; white, and orange where the tile says so
    const ubyte DIM_SHADE = 17

    bool buffering                      ; set by the game for a tick; not needed here
    bool signed                         ; a sign took lines out of the grid
    ubyte @shared shown                 ; the layers that are shown: blank.layers()
    ubyte @shared touched               ; the map's copy changed, and was not sent
    ubyte @shared lastFrame
    uword @shared putWord               ; the tile and the shade that put writes
    uword @shared putX                  ; (its high byte stays 0)
    uword @shared textPos               ; where the next character is in the map's copy
    ubyte @shared textColumn, textRow, textBlock
    ubyte[240] tints                    ; for each two by two tiles: which of text.p8's four colours
    ubyte[4] tintShade
    ubyte[BLASTS] blastX
    ubyte[BLASTS] blastY
    ubyte[BLASTS] blastLife             ; ticks left of its flash; 0 is a free place
    ubyte @shared blastsLive            ; how many of them flash: mostly none
    ubyte @shared stampLeft, stampRight, stampBottom
    ubyte @shared stampOriginX, stampOriginY, stampRow, stampTable, stampY
    ubyte[32] tileRows                  ; a tile of 16 colours, as the chip wants it
    uword[16] @nosplit palette

    ; the X16 version's tiles 128 to 157, a bit for a pixel
    ubyte[240] art = [
        $00,$10,$38,$38,$7c,$7c,$54,$28,
        $ff,$80,$80,$80,$80,$80,$80,$80,
        $80,$80,$80,$80,$80,$80,$80,$80,
        $ff,$00,$00,$00,$00,$00,$00,$00,
        $18,$3c,$3c,$3c,$18,$18,$08,$00,
        $00,$08,$14,$2a,$54,$28,$10,$00,
        $24,$42,$db,$ff,$7e,$7e,$66,$18,
        $18,$3c,$7e,$db,$ff,$42,$a5,$00,
        $7e,$db,$ff,$3c,$3c,$ff,$db,$7e,
        $00,$00,$24,$18,$18,$24,$00,$00,
        $00,$18,$24,$5a,$5a,$24,$18,$00,
        $00,$18,$3c,$5a,$66,$3c,$18,$00,
        $00,$18,$3c,$7e,$66,$7e,$24,$00,
        $24,$24,$24,$24,$24,$24,$24,$24,
        $00,$00,$00,$ff,$ff,$00,$00,$00,
        $81,$24,$5a,$18,$18,$5a,$24,$81,
        $80,$00,$00,$00,$00,$00,$00,$00,
        $00,$70,$f0,$fe,$fe,$f0,$70,$00,
        $00,$18,$18,$18,$7e,$ff,$ff,$00,
        $00,$7e,$42,$5a,$42,$24,$18,$00,
        $00,$08,$1c,$7e,$7e,$1c,$08,$00,
        $00,$18,$3c,$7e,$3c,$18,$18,$00,
        $00,$66,$66,$3c,$3c,$18,$18,$00,
        $81,$5a,$3c,$ff,$ff,$3c,$5a,$81,
        $00,$42,$00,$18,$18,$00,$42,$00,
        $00,$00,$20,$18,$18,$04,$00,$00,
        $00,$24,$5a,$7e,$3c,$3c,$24,$18,
        $c3,$91,$38,$38,$7c,$7c,$d5,$eb,
        $00,$7e,$42,$5a,$7e,$5a,$42,$7e,
        $00,$18,$18,$7e,$7e,$18,$18,$00
    ]
    ; A blast's own tiles, 160 to 165: its middle (two rows here: what is
    ; lit, and what of that is orange and not white), a cloud for its
    ; sides, and its four corners, round.
    ubyte[56] blastArt = [
        $3c,$7e,$ff,$ff,$ff,$ff,$7e,$3c,
        $3c,$7e,$e7,$c3,$c3,$e7,$7e,$3c,
        $6e,$fb,$df,$7f,$fe,$fb,$df,$76,
        $00,$07,$1f,$3d,$3f,$77,$7f,$7f,
        $00,$e0,$f8,$bc,$fc,$ee,$fe,$fe,
        $7f,$7f,$77,$3f,$3d,$1f,$07,$00,
        $fe,$fe,$ee,$fc,$bc,$f8,$e0,$00
    ]
    ; The X16's sixteen colours (its colour 5 as the X16 version sets it, for
    ; the grid), and this version's four, as the SNES has them: five bits
    ; each of red, green and blue.
    uword[20] shades = [$0000, $7fff, $0011, $77f5, $6519, $3339, $5400, $3bbd, $2a3b, $010c, $39df, $18c6, $39ce, $33f5, $7e20, $5ef7, $7fff, $01d1, $1def, $2a3b]
    ubyte[3] artShades = [1, 13, 8]     ; text.p8's colours for a tile: white, green, orange

    sub init() {
        ubyte variant, r, n
        uword code
        snes.screen_off()
        ; every tile four times: in bit plane 0, 1, 2 and 3
        for variant in 0 to 3 {
            ubyte at = (variant & 1) + (variant & 2) * 8
            for code in 0 to 165 {
                if code == 158 or code == 159 {
                    continue
                }
                for r in 0 to 31 {
                    tileRows[r] = 0
                }
                for r in 0 to 7 {
                    tileRows[at + r * 2] = tileRow(lsb(code), r)
                }
                if code == BLAST_MIDDLE and variant == 0 {
                    for r in 0 to 7 {
                        tileRows[r * 2 + 1] = blastArt[8 + r]
                    }
                }
                snes.vram_copy(snes.VRAM_TILES + (code + variant * $0100) * 16, &tileRows, 32)
            }
        }
        ; a palette's colours 1, 2, 4 and 8 are four shades
        for n in 0 to 4 {
            for r in 0 to 15 {
                palette[r] = 0
            }
            for r in 0 to 3 {
                palette[1 << r] = shades[n * 4 + r]
            }
            palette[3] = shades[19]     ; (a blast's middle: both planes)
            snes.palette(n * 16, &palette, 16)
        }
        drawGrid()
        snes.scroll1_y = 8
        snes.scroll2_y = 8
        shown = snes.LAYER_1
        snes.layers(snes.LAYER_1)
        snes.hide_sprites()
        snes.on_vblank(&blank.layers)
        clearBlasts()
        lastFrame = snes.frames_lo
        blackout()
        snes.screen_on()
    }

    ; The grid, under the arena: lines above and to the left of each cell.
    sub drawGrid() {
        ubyte x, y
        snes.map_clear(2, 0)
        for y in 4 to 27 {
            for x in 1 to COLUMNS - 1 {
                ubyte tile = GRID_CELL
                if y == 27 {
                    tile = GRID_BOTTOM
                    if x == COLUMNS - 1 {
                        tile = GRID_CORNER
                    }
                } else if x == COLUMNS - 1 {
                    tile = GRID_RIGHT
                }
                snes.cell(2, x + 1, y, mkword(GRID_COLOR, tile))
            }
        }
        signed = false
    }

    ; A row of a tile's picture, a bit for a pixel.
    sub tileRow(ubyte code, ubyte r) -> ubyte {
        if code < 128 {
            return @(snes.font() + (code as uword) * 8 + r)
        }
        if code < 158 {
            return art[((code - 128) as uword) * 8 + r]
        }
        if code == BLAST_MIDDLE {
            return blastArt[r]
        }
        return blastArt[(code - 159) * 8 + r]
    }

    sub close() {
    }

    sub setup() {
    }

    ; ---------------------------------------------------------------- pages

    ; A black page: the map empty, no grid, the text white.  The picture is
    ; black from the next frame on, and what is drawn afterwards is seen
    ; with present() or showGrid().
    sub blackout() {
        ubyte i
        for i in 0 to 239 {
            tints[i] = 0
        }
        tintShade[0] = 1
        tintShade[1] = 14
        tintShade[2] = 7
        tintShade[3] = 15
        shown = snes.LAYER_1
        snes.map_clear(1, 0)
        touched = 0
    }

    sub clear() {
        blackout()
    }

    sub wipeText() {
    }

    sub showText() {
    }

    sub prepareArena() {
    }

    ; The arena that the game drew into the grid, in view, with its lines.
    sub showGrid() {
        if signed {
            drawGrid()
        }
        shown = snes.LAYER_1 | snes.LAYER_2
        shows()
    }

    ; The map's copy is complete: the next vertical blank sends it, and
    ; vsync() waits for that one.
    sub shows() {
        touched = 0
        snes.map_changed(1)
        lastFrame = snes.frames_lo
    }

    sub flushCells() {
        shows()
    }

    sub present() {
        if touched != 0 {
            shows()
        }
    }

    ; Wait for the next frame: the vertical blank after the last one that
    ; was waited for, or after the map's copy was complete.
    asmsub vsync() clobbers(A) {
        %asm {{
            lda  p8v_lastFrame
-           cmp  snes.frames_lo
            beq  -
            lda  snes.frames_lo
            sta  p8v_lastFrame
            rts
        }}
    }

    sub enemyTile(ubyte role) -> ubyte {
        if role == 3 {
            return SHARD
        }
        return TRAIN + role
    }

    sub drawDrones() {
    }

    sub drawShots() {
    }

    ; ---------------------------------------------------------------- the grid

    ; Put a tile in a shade (a colour of the X16 version) in a cell.  A tile
    ; below 128 is a character of the X16's text: the empty cell here.
    ; Leaves cx16.r0 and r1 as they are: the game's assembly counts on it.
    asmsub cell(ubyte x @R0, ubyte y @R1, ubyte tile @X, ubyte shade @Y) clobbers(A, X, Y) {
        %asm {{
            lda  cx16.r1L
            cmp  #p8c_TOP
            bcc  putOut
            cmp  #p8c_TOP+p8c_ROWS
            bcs  putOut
            txa
            bmi  +
            lda  #0
+           sta  p8v_putWord
            sty  p8v_putWord+1
            ldx  cx16.r0L
            ldy  cx16.r1L
            ; putWord in the cell at column X, row Y of the grid.  Keeps X and Y.
put         stx  p8v_putX
            phx
            rep  #$30
            .al
            .xl
            tya
            asl  a
            asl  a
            asl  a
            asl  a
            asl  a
            adc  p8v_putX
            asl  a
            tax
            lda  p8v_putWord
            sta  snes.MAP1_COPY+2,x     ; (the grid's column 0 is the picture's column 1)
            sep  #$30
            .as
            .xs
            plx
putOut      rts
        }}
    }

    ; Erase a cell.  The game calls this from assembly, and wants X and Y
    ; kept.
    asmsub background(ubyte x @A, ubyte y @Y) clobbers(A) {
        %asm {{
            cpy  #p8c_TOP
            bcc  +
            cpy  #p8c_TOP+p8c_ROWS
            bcs  +
            phx
            tax
            stz  p8v_putWord
            stz  p8v_putWord+1
            jsr  p8s_cell.put
            plx
+           rts
        }}
    }

    ; ---------------------------------------------------------------- text

    ; Where the next character goes: a column and a row of the picture's 32
    ; by 30 (rows 1 to 28 are seen).
    asmsub textAt(ubyte column @X, ubyte row @Y) clobbers(A, X, Y) {
        %asm {{
            stx  p8v_textColumn
            sty  p8v_textRow
            stx  p8v_putX
            rep  #$30
            .al
            .xl
            tya
            asl  a
            asl  a
            asl  a
            asl  a
            asl  a
            adc  p8v_putX
            asl  a
            sta  p8v_textPos
            sep  #$30
            .as
            .xs
            rts
        }}
    }

    ; A character there, in the colour of its place, and on to the next
    ; column.
    asmsub textOut(ubyte character @A) clobbers(A, X, Y) {
        %asm {{
            pha
            lda  p8v_textRow
            lsr  a
            asl  a
            asl  a
            asl  a
            asl  a
            sta  p8v_textBlock
            lda  p8v_textColumn
            lsr  a
            clc
            adc  p8v_textBlock
            tax
            lda  p8v_tints,x
            tax
            ldy  p8v_tintShade,x
            pla
            ; tile A in shade Y at the text's place
textWord    rep  #$10
            .xl
            ldx  p8v_textPos
            sta  snes.MAP1_COPY,x
            tya
            sta  snes.MAP1_COPY+1,x
            inx
            inx
            stx  p8v_textPos
            sep  #$10
            .xs
            inc  p8v_textColumn
            lda  #1
            sta  p8v_touched
            rts
        }}
    }

    asmsub print(str message @AY) clobbers(A, X, Y) {
        %asm {{
            sta  P8ZP_SCRATCH_W2
            sty  P8ZP_SCRATCH_W2+1
            ldy  #0
-           lda  (P8ZP_SCRATCH_W2),y
            beq  +
            phy
            jsr  p8s_textOut
            ply
            iny
            bne  -
+           rts
        }}
    }

    ; A sign of text is about to be drawn over the arena, in these columns
    ; and rows of the picture: the grid's lines go from under it, until
    ; showGrid() shows the arena anew.
    sub sign(ubyte column, ubyte row, ubyte width, ubyte height) {
        ubyte x, y
        for y in row to row + height - 1 {
            for x in column to column + width - 1 {
                snes.cell(2, x, y, 0)
            }
        }
        signed = true
    }

    ; One of the arena's tiles (SHIP ...) in one of text.p8's three colours
    ; for them (0 white, 1 green, 2 orange), where textAt() said.
    asmsub textArt(ubyte picture @A, ubyte colour @Y) clobbers(A, X, Y) {
        %asm {{
            ldx  p8v_artShades,y
            stx  P8ZP_SCRATCH_B1
            ldy  P8ZP_SCRATCH_B1
            jmp  p8s_textOut.textWord
        }}
    }

    ; The colour (0 to 3: text.p8) of the text that is drawn from now on in
    ; width columns from a column, in a row and the row that is paired with
    ; it.
    sub tint(ubyte column, ubyte row, ubyte width, ubyte colour) {
        ubyte pair
        for pair in column / 2 to (column + width - 1) / 2 {
            tints[(row / 2) * 16 + pair] = colour
        }
    }

    ; The grey text that is drawn from now on is yellow, or a dim yellow.
    ; blackout() makes it grey again.
    sub flash(bool bright) {
        if bright {
            tintShade[3] = 7
        } else {
            tintShade[3] = DIM_SHADE
        }
    }

    ; ---------------------------------------------------------------- blasts
    ; As in the NES version: a blast is in its three by three cells for ten
    ; ticks, and the blasts themselves are kept.  It is a ball with a white
    ; middle and round corners for six ticks, then sparks without the
    ; corners for four.

    asmsub clearBlasts() clobbers(A, X) {
        %asm {{
            ldx  #p8c_BLASTS-1
            lda  #0
            sta  p8v_blastsLive
-           sta  p8v_blastLife,x
            dex
            bpl  -
            rts
        }}
    }

    ; A blast around a cell.
    asmsub stampBlast(ubyte x @X, ubyte y @Y) clobbers(A, X, Y) {
        %asm {{
            stx  P8ZP_SCRATCH_B1
            ldx  #p8c_BLASTS-1
-           lda  p8v_blastLife,x
            beq  _free
            dex
            bpl  -
            rts                 ; more blasts than can be shown: this one does not flash
_free       lda  P8ZP_SCRATCH_B1
            sta  p8v_blastX,x
            tya
            sta  p8v_blastY,x
            lda  #11            ; ten visible ticks, then one to clear
            sta  p8v_blastLife,x
            inc  p8v_blastsLive
            rts
        }}
    }

    ; Draw the blasts' cells, and count the blasts down when advance.
    asmsub drawBlasts(bool advance @A) clobbers(A, X, Y) {
        %asm {{
            ldx  p8v_blastsLive
            bne  +
            rts
+           cmp  #0
            beq  _draw
            ; the blasts that are over leave empty cells; one that still
            ; lasts draws over them again below
            lda  #_gone-_ball
            sta  p8v_stampTable
            ldx  #p8c_BLASTS-1
_age        lda  p8v_blastLife,x
            beq  +
            dec  p8v_blastLife,x
            bne  +
            dec  p8v_blastsLive
            jsr  blastCells
+           dex
            bpl  _age
            ; the blasts that thin out first, the new ones over them: where two
            ; meet, the ball is what is seen
_draw       ldx  #p8c_BLASTS-1
_old        lda  p8v_blastLife,x
            beq  _next
            cmp  #5
            bcs  _next
            ldy  #_sparks-_ball
            cmp  #4
            bcc  +
            ldy  #_thins-_ball
+           sty  p8v_stampTable
            jsr  blastCells
_next       dex
            bpl  _old
            lda  #0
            sta  p8v_stampTable
            ldx  #p8c_BLASTS-1
_new        lda  p8v_blastLife,x
            cmp  #5
            bcc  +
            jsr  blastCells
+           dex
            bpl  _new
            rts

; What is in a blast's nine cells, row by row: a tile, 0 for an empty cell,
; or $ff for a cell that is left as it is.
_ball       .byte 162, 161, 163,  161, 160, 161,  164, 161, 165
_thins      .byte 0, 152, 0,  152, 151, 152,  0, 152, 0     ; the tick in which the corners go
_sparks     .byte $ff, 152, $ff,  152, 151, 152,  $ff, 152, $ff
_gone       .byte 0, 0, 0,  0, 0, 0,  0, 0, 0

; The cells of blast X, inside the arena, from the table at stampTable.
; Keeps X.
blastCells  txa
            pha
            lda  p8v_blastY,x
            tay
            sec
            sbc  #1
            sta  p8v_stampOriginY
            clc
            adc  #2
            cmp  #27
            bcc  +
            lda  #26
+           sta  p8v_stampBottom
            dey
            cpy  #4
            bcs  +
            ldy  #4
+           lda  p8v_blastX,x
            tax
            sec
            sbc  #1
            sta  p8v_stampOriginX
            clc
            adc  #2
            cmp  #p8c_COLUMNS-1
            bcc  +
            lda  #p8c_COLUMNS-2
+           sta  p8v_stampRight
            dex
            bne  +
            inx
+           stx  p8v_stampLeft
_row        tya                         ; where this row's three cells are in the table
            sec
            sbc  p8v_stampOriginY
            sta  p8v_stampRow
            asl  a
            clc
            adc  p8v_stampRow
            adc  p8v_stampTable
            sta  p8v_stampRow
            ldx  p8v_stampLeft
_column     txa
            sec
            sbc  p8v_stampOriginX
            clc
            adc  p8v_stampRow
            sty  p8v_stampY
            tay
            lda  p8s_drawBlasts._ball,y
            ldy  p8v_stampY
            cmp  #$ff
            beq  +
            sta  p8v_putWord
            cmp  #p8c_BLAST_MIDDLE
            bne  _orange
            lda  #p8c_MIDDLE_SHADE
            bne  _shade
_orange     lda  #8
_shade      sta  p8v_putWord+1
            jsr  p8s_cell.put
+           cpx  p8v_stampRight
            beq  +
            inx
            bne  _column
+           cpy  p8v_stampBottom
            beq  +
            iny
            bne  _row
+           pla
            tax
            rts
        }}
    }
}

; What the vertical blank calls: in the main program, with nothing but A and
; the video block's variables.
blank {
    %option force_output

    ; The layers that are shown, in every blank: the grid's is not, under a
    ; page of text.
    asmsub layers() clobbers(A) {
        %asm {{
            lda  p8b_video.p8v_shown
            sta  $212c
            rts
        }}
    }
}
