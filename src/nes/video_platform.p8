; Rail Gunner video for the NES: the arena, and how text gets to the screen
; (the pages and the HUD themselves are src/nes/screens_platform.p8 and
; src/nes/pages.p8).
;
; The game draws on a grid of cells, erases everything that moves and draws
; it again, every tick (src/gametank/video_platform.p8 has the same
; protocol).  Here a cell is a tile of the background, and the grid is 30
; columns wide: the NES shows 32 tiles.
;
; - `map`, at $0400, is the picture that is wanted: a copy of the PPU's first
;   table of tiles, a byte for a tile.  A byte is the tile's number less 128;
;   0 is the empty cell; bit 7 says "erased in this tick".
; - cell() and background() change the map.  A cell whose byte is another
;   one afterwards gets its bit in `dirty` (four bytes for a row).
; - flushCells(), at the end of a tick, goes through the dirty bits and
;   writes a list for the vertical blank, `stream`: the cells that are side
;   by side in a row are one run, which costs the blank less than single
;   tiles.  It stops when the list is as long as a blank has time for; the
;   rows that are left keep their bits and are first in the next tick.
; - write(), right after the vertical blank's routine, sends the list to
;   the PPU.
;
; The library's draw queue is not used (16 tiles in a frame are too few),
; and its vertical blank is told to leave the PPU alone: nes.queue_busy
; stays set from init() on.
;
; write() is called in one of two ways, and init() finds out which.  With
; the stock library present() calls it, after waiting for a vertical blank:
; a tick that is a little longer than a frame then takes two.  With a
; library whose vertical blank calls a routine of the program's
; (tools/nes/hook_library.py), the blank writes the list whenever one is
; ready, and a tick takes the time it takes.
;
; Text is tiles too: the library's font is tiles 0 to 127, a character's
; code its tile.  textAt(), textOut() and print() put characters in the map
; as they are (a page of text has no arena under it; the HUD's two rows are
; outside the arena) and send only those that are not there already, so
; that drawing a line again costs nothing.  While the picture is off
; (`dark`, from blackout() to the next present() or showGrid()) they go to
; the PPU at once; otherwise into `textList`, which the vertical blank
; writes before the cells' list and which counts against the same budget.
; A character's colour is that of its two by two tiles: ppuPoke() writes the
; PPU's table of those, and anything else.
;
; The ship, the pulses and the bolts are sprites: they are the cells that
; move every tick, and a sprite costs neither the map nor the blank
; anything.  (`sprites` cleared makes them cells like the rest, which is
; there to be measured: tools/nes/game.py --cells.)

video {
    %option overlay_safe
    const ubyte SHIP = 128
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
    const ubyte BORDER_COLOR = 2
    const ubyte COLUMNS = 30        ; the grid's width, which is the arena's

    const ubyte TOP = 3             ; the rows of the grid that are cells: 3 to 27
    const ubyte ROWS = 25
    const ubyte XOFF = 1            ; the grid's column 0 is the PPU's column 1
    ; What a vertical blank has the time for is the list's length: a tile
    ; is a byte of it, the start of a run two more.
    const ubyte NEEDED = 13         ; what one byte of dirty bits can take
    const ubyte BLASTS = 36         ; one for every drone
    const ubyte SPRITES = 20        ; the ship, 12 pulses, 5 bolts, and two to spare

    ubyte @shared budgetMax = 100
    ubyte @shared putCode
    ubyte @shared erasedCount
    ubyte @shared scanRow = TOP - 1     ; a row of the PPU
    ubyte @shared budget, leftRows, streamUsed, starved
    bool buffering                  ; set by the game for a tick; not needed here
    bool @shared hooked             ; the vertical blank calls write()
    bool @shared sprites = true     ; the ship, the pulses and the bolts are sprites
    ubyte @shared fresh             ; vsync() waited: the vertical blank has just begun
    ubyte @shared putX, putY
    ubyte @shared spriteNext, spriteUsed
    ubyte[BLASTS] blastX
    ubyte[BLASTS] blastY
    ubyte[BLASTS] blastLife         ; ticks left of its flash; 0 is a free place
    ubyte @shared stampLeft, stampRight, stampBottom
    ubyte @shared stampOriginX, stampOriginY, stampRow, stampTable, stampY
    ubyte @shared blastsLive        ; how many of them flash: mostly none
    ubyte @shared ready             ; the list is complete, and not written yet
    ubyte @shared lastFrame
    ubyte @shared runNext, dirtyAt, column
    const ubyte TEXTMAX = 96        ; the text's list is sent when it is this long
    ubyte @shared dark              ; the picture is off: what is drawn goes to the PPU at once
    ubyte @shared textUsed, textRun, textLo, textHi, textRecord, textCh, textIndex
    ubyte @shared pokeHi, pokeLo, pokeValue
    ubyte[64] attrs                 ; the PPU's table of colour sets, as it is

    ; the X16 version's tiles 128 to 156, a bit for a pixel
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
    ; A blast's own tiles, 224 to 229: its middle (two rows here: what is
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
    ; black, white, green, orange: for the background and for the sprites.
    ; The background's other three sets have another colour where white is:
    ; blue, yellow and grey, for text.
    ubyte[4] colours = [$0f, $30, $2a, $27]
    ubyte[16] setColours = [$0f, $30, $2a, $27,  $0f, $21, $2a, $27,  $0f, $28, $2a, $27,  $0f, $10, $2a, $27]

    %asm {{
map         = $0400
            .section BSS
dirty       .fill 4 * 30            ; a bit for a cell that is not on the screen as the map has it
rowDirty    .fill 30                ; not 0: that row of the PPU has such bits
erasedLo    .fill 256               ; the cells that are marked as erased: where in the map
erasedHi    .fill 256
stream      .fill 256               ; what the vertical blank writes: see write()
textList    .fill 128               ; and before it: high, low, count, then that many bytes; 0 ends it
            .send BSS
    }}

    ; The pictures and the colours.  A tile is there three times, in each of
    ; the three colours: a cell's colour is its tile, since the NES has no
    ; colour for a single tile.  Tile 128 + n + 32 * (colour - 1) is the X16's
    ; tile 127 + n; n 0 is empty.  The sprites' table has them in colour 1.
    sub init() {
        ubyte colour, n, plane, r
        nes.screen_off()
        for colour in 1 to 4 {
            if colour == 4 {
                nes.vram_address($1000)
            } else {
                nes.vram_address($0800 + ((colour - 1) as uword) * 512)
            }
            for n in 0 to 31 {
                for plane in 1 to 2 {
                    bool lit = n >= 1 and n <= 30 and ((colour & plane) != 0 or (colour == 4 and plane == 1))
                    for r in 0 to 7 {
                        if lit {
                            nes.PPUDATA = art[(n - 1) * 8 + r]
                        } else {
                            nes.PPUDATA = 0
                        }
                    }
                }
            }
        }
        nes.vram_address($0e00)
        for r in 0 to 15 {
            nes.PPUDATA = blastArt[r]
        }
        for n in 2 to 6 {
            repeat 2 {
                for r in 0 to 7 {
                    nes.PPUDATA = blastArt[n * 8 + r]
                }
            }
        }
        nes.vram_address($3f10)
        for n in 1 to 4 {               ; a sprite is one colour: its set says which
            nes.PPUDATA = colours[0]
            nes.PPUDATA = colours[n & 3]
            nes.PPUDATA = colours[0]
            nes.PPUDATA = colours[0]
        }
        ; the sprites: in front, colours as the background's
        for n in 0 to SPRITES - 1 {
            nes.sprite_tile(n, 0, 0)
            nes.sprite_hide(n)
        }
        clearBlasts()
        blackout()
        findHook()
    }

    sub close() {
    }

    sub setup() {
    }

    ; Does this library's vertical blank call the routine at $07fe?
    sub findHook() {
        %asm {{
            lda  #0
            sta  p8v_hooked
            lda  #<_probe
            sta  $07fe
            lda  #>_probe
            sta  $07ff
            lda  nes.frames_lo
-           cmp  nes.frames_lo
            beq  -
            lda  #<p8b_blank.p8s_write
            sta  $07fe
            lda  #>p8b_blank.p8s_write
            sta  $07ff
            rts
_probe      lda  #1
            sta  p8v_hooked
            rts
        }}
    }

    ; ---------------------------------------------------------------- pages

    ; A black page: the map and the PPU's table empty, the colours as they
    ; were at the start.  The picture is off until present() or showGrid().
    sub blackout() {
        %asm {{
            jsr  p8s_vsync.waitReady
            lda  #0
            sta  $2001
            bit  $2002
            lda  #$3f
            sta  $2006
            lda  #0
            sta  $2006
            tax
-           lda  p8v_setColours,x
            sta  $2007
            inx
            cpx  #16
            bne  -
            lda  #0
            ldx  #63
-           sta  p8v_attrs,x
            dex
            bpl  -
            sta  p8v_textUsed
            sta  p8v_textRun
            sta  textList
            tax
-           sta  map,x
            sta  map+256,x
            sta  map+512,x
            sta  map+704,x              ; (960 bytes: the address for the blank is behind them)
            inx
            bne  -
            ldx  #4*30+30-1
-           sta  dirty,x
            dex
            bpl  -
            sta  p8v_erasedCount
            bit  $2002
            lda  #$20
            sta  $2006
            lda  #0
            sta  $2006
            lda  #128
            ldy  #4
            ldx  #192                   ; 960 tiles: 192 and three times 256
-           sta  $2007
            dex
            bne  -
            dey
            bne  -
            lda  #0
            ldx  #64                    ; one set of colours for all of it
-           sta  $2007
            dex
            bne  -
            sta  stream
            jsr  hideSprites
            lda  #1
            sta  p8v_dark
            rts

hideSprites lda  #$ff
            ldx  #(p8c_SPRITES-1)*4
-           sta  nes.oam,x
            dex
            dex
            dex
            dex
            bpl  -
            lda  #0
            sta  p8v_spriteNext
            sta  p8v_spriteUsed
            rts
        }}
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

    ; The arena that the game drew into the grid, in view: all of the map
    ; to the PPU, with the picture off (it is, after blackout()).
    sub showGrid() {
        %asm {{
            jsr  p8s_vsync.waitReady
            jsr  p8s_sweep
            lda  #0
            sta  $2001
            sta  p8v_textRun
            sta  p8v_dark
            ldx  #4*30+30-1
-           sta  dirty,x
            dex
            bpl  -
            bit  $2002
            lda  #$20
            sta  $2006
            lda  #$40
            sta  $2006
            ldx  #0
-           lda  map+$40,x              ; the PPU's rows 2 to 26: 800 tiles
            ora  #$80
            sta  $2007
            inx
            bne  -
-           lda  map+$140,x
            ora  #$80
            sta  $2007
            inx
            bne  -
-           lda  map+$240,x
            ora  #$80
            sta  $2007
            inx
            bne  -
-           lda  map+$340,x
            ora  #$80
            sta  $2007
            inx
            cpx  #32
            bne  -
            lda  #0
            sta  stream
            inc  p8v_ready
            lda  nes.frames_lo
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

    ; ---------------------------------------------------------------- the grid

    ; Put a tile in a shade (a colour of the X16 version) in a cell.  A tile
    ; below 128 is a character of the X16's text: the empty cell here.
    ; The cell is noted as changed when that is not what was there.
    asmsub cell(ubyte x @R0, ubyte y @R1, ubyte tile @X, ubyte shade @Y) clobbers(A, X, Y) {
        %asm {{
            txa
            bpl  _empty
            lda  p8v_sprites
            beq  _tile
            cpx  #p8c_PULSE
            beq  _sprite
            cpx  #p8c_BOLT
            beq  _sprite
            cpx  #p8c_SHIP
            beq  _sprite
            cpx  #p8c_SHIP_WARNING
            beq  _sprite
_tile       txa
            sec
            sbc  #127
            clc
            adc  shadeBase,y
            jmp  +
_empty      lda  #0
+           sta  p8v_putCode
            ldx  cx16.r0L
            ldy  cx16.r1L
            cpy  #p8c_TOP
            bcc  +
            cpy  #p8c_TOP+p8c_ROWS
            bcc  put
+           rts
            ; a sprite: the next of the list, at the cell
_sprite     lda  p8v_spriteNext
            cmp  #p8c_SPRITES
            bcs  _tile                  ; (more than there are: a cell after all)
            inc  p8v_spriteNext
            asl  a
            asl  a
            sta  P8ZP_SCRATCH_REG
            txa
            sec
            sbc  #127
            ldx  P8ZP_SCRATCH_REG
            sta  nes.oam+1,x
            lda  shadeSet,y
            sta  nes.oam+2,x
            lda  cx16.r1L
            asl  a
            asl  a
            asl  a
            sec
            sbc  #9
            sta  nes.oam,x
            lda  cx16.r0L
            clc
            adc  #p8c_XOFF
            asl  a
            asl  a
            asl  a
            sta  nes.oam+3,x
            rts

; putCode in the cell at column X, row Y (a row of the arena).  Keeps X and Y.
; The cell is noted as changed when that is not what was there.
put         stx  p8v_putX
            sty  p8v_putY
            lda  cellLo,y
            sta  P8ZP_SCRATCH_W1
            lda  cellHi,y
            sta  P8ZP_SCRATCH_W1+1
            ldy  p8v_putX
            lda  (P8ZP_SCRATCH_W1),y
            bmi  _marked
            cmp  p8v_putCode
            beq  _out
_store      lda  p8v_putCode
            sta  (P8ZP_SCRATCH_W1),y
            ldx  p8v_putY
            lda  #1
            sta  rowDirty-1,x
            lda  cellDirty,x
            ora  colByte,y
            tax
            lda  dirty,x
            ora  colBit,y
            sta  dirty,x
_out        ldx  p8v_putX
            ldy  p8v_putY
            rts
_marked     and  #$7f
            cmp  p8v_putCode
            bne  _store
            ; what was erased is drawn again: nothing changed
            sta  (P8ZP_SCRATCH_W1),y
            jmp  _out
        }}
    }

    ; Erase a cell: it is only marked, and empty at the end of the tick when
    ; nothing was put there again.  The game calls this from assembly, and
    ; wants X and Y kept.
    asmsub background(ubyte x @A, ubyte y @Y) clobbers(A) {
        %asm {{
            cpy  #p8c_TOP
            bcc  _out
            cpy  #p8c_TOP+p8c_ROWS
            bcs  _out
            sta  P8ZP_SCRATCH_B1
            lda  cellLo,y
            sta  P8ZP_SCRATCH_W1
            lda  cellHi,y
            sta  P8ZP_SCRATCH_W1+1
            sty  P8ZP_SCRATCH_REG
            ldy  P8ZP_SCRATCH_B1
            lda  (P8ZP_SCRATCH_W1),y
            beq  _done
            bmi  _done
            ora  #$80
            sta  (P8ZP_SCRATCH_W1),y
            tya                         ; the cell's address, for sweep
            clc
            adc  P8ZP_SCRATCH_W1
            ldy  p8v_erasedCount
            sta  erasedLo,y
            lda  P8ZP_SCRATCH_W1+1
            sta  erasedHi,y
            inc  p8v_erasedCount
_done       ldy  P8ZP_SCRATCH_REG
_out        rts
        }}
    }

    %asm {{
; The map is the PPU's table at $2000, at $0400: the grid's row is the PPU's
; row + 1 (the PPU's row 0 is not seen on a television), the grid's column
; the PPU's - XOFF.  These are for a row of the grid: where its column 0 is
; in the map, and where its bits are in dirty.
cellLo      .for row := 0, row < 30, row += 1
                .byte <(map + (row - 1) * 32 + p8c_XOFF)
            .endfor
cellHi      .for row := 0, row < 30, row += 1
                .byte >(map + (row - 1) * 32 + p8c_XOFF)
            .endfor
cellDirty   .for row := 0, row < 30, row += 1
                .byte (row - 1) * 4 & 255
            .endfor
; and for a column of the grid
colByte     .for column := 0, column < 31, column += 1
                .byte (column + p8c_XOFF) / 8
            .endfor
colBit      .for column := 0, column < 31, column += 1
                .byte 1 << ((column + p8c_XOFF) & 7)
            .endfor
; for a row of the PPU: its column 0 in the map
rowLo       .for row := 0, row < 30, row += 1
                .byte <(map + row * 32)
            .endfor
rowHi       .for row := 0, row < 30, row += 1
                .byte >(map + row * 32)
            .endfor
bit8        .byte 1, 2, 4, 8, 16, 32, 64, 128
times32     .byte 0, 32, 64, 96
; which of the three colours an X16 colour is, as what is added to the tile
shadeBase   .byte 0, 0, 64, 32, 64, 32, 0, 0, 64, 64, 64, 0, 0, 32, 0, 0
; the same for a sprite, whose tiles are all in the first colour: a set of
; colours in which that is white, green or orange
shadeSet    .byte 0, 0, 2, 1, 2, 1, 0, 0, 2, 2, 2, 0, 0, 1, 0, 0
; the number of a byte's lowest bit that is set
lowest
            .byte 0, 0, 1, 0, 2, 0, 1, 0, 3, 0, 1, 0, 2, 0, 1, 0, 4, 0, 1, 0, 2, 0, 1, 0, 3, 0, 1, 0, 2, 0, 1, 0
            .byte 5, 0, 1, 0, 2, 0, 1, 0, 3, 0, 1, 0, 2, 0, 1, 0, 4, 0, 1, 0, 2, 0, 1, 0, 3, 0, 1, 0, 2, 0, 1, 0
            .byte 6, 0, 1, 0, 2, 0, 1, 0, 3, 0, 1, 0, 2, 0, 1, 0, 4, 0, 1, 0, 2, 0, 1, 0, 3, 0, 1, 0, 2, 0, 1, 0
            .byte 5, 0, 1, 0, 2, 0, 1, 0, 3, 0, 1, 0, 2, 0, 1, 0, 4, 0, 1, 0, 2, 0, 1, 0, 3, 0, 1, 0, 2, 0, 1, 0
            .byte 7, 0, 1, 0, 2, 0, 1, 0, 3, 0, 1, 0, 2, 0, 1, 0, 4, 0, 1, 0, 2, 0, 1, 0, 3, 0, 1, 0, 2, 0, 1, 0
            .byte 5, 0, 1, 0, 2, 0, 1, 0, 3, 0, 1, 0, 2, 0, 1, 0, 4, 0, 1, 0, 2, 0, 1, 0, 3, 0, 1, 0, 2, 0, 1, 0
            .byte 6, 0, 1, 0, 2, 0, 1, 0, 3, 0, 1, 0, 2, 0, 1, 0, 4, 0, 1, 0, 2, 0, 1, 0, 3, 0, 1, 0, 2, 0, 1, 0
            .byte 5, 0, 1, 0, 2, 0, 1, 0, 3, 0, 1, 0, 2, 0, 1, 0, 4, 0, 1, 0, 2, 0, 1, 0, 3, 0, 1, 0, 2, 0, 1, 0
    }}

    ; The cells that are still marked as erased are empty now.
    asmsub sweep() clobbers(A, X, Y) {
        %asm {{
            lda  p8v_erasedCount
            beq  _done
_next       dec  p8v_erasedCount
            ldx  p8v_erasedCount
            lda  erasedLo,x
            sta  P8ZP_SCRATCH_W1
            lda  erasedHi,x
            sta  P8ZP_SCRATCH_W1+1
            ldy  #0
            lda  (P8ZP_SCRATCH_W1),y
            bpl  _kept
            tya
            sta  (P8ZP_SCRATCH_W1),y
            ; its bit in dirty, from its address: 8 cells are a byte
            lda  P8ZP_SCRATCH_W1
            lsr  a
            lsr  a
            lsr  a
            sta  P8ZP_SCRATCH_B1
            lda  P8ZP_SCRATCH_W1+1
            and  #3
            tay
            lda  times32,y
            ora  P8ZP_SCRATCH_B1
            tay
            lda  P8ZP_SCRATCH_W1
            and  #7
            tax
            lda  dirty,y
            ora  bit8,x
            sta  dirty,y
            tya
            lsr  a
            lsr  a
            tay
            lda  #1
            sta  rowDirty,y
_kept       lda  p8v_erasedCount
            bne  _next
_done       rts
        }}
    }

    ; The end of a tick: the list for the vertical blank from the dirty bits.
    ; The list is runs: the high and the low byte of an address of the PPU,
    ; then tiles, which all have bit 7 set (an address's high byte has not);
    ; a 0 ends it.  A byte of the list is a unit of the blank's time.
    asmsub flushCells() clobbers(A, X, Y) {
        %asm {{
            jsr  p8s_vsync.waitReady    ; the list of the tick before is still to be written
            jsr  p8s_sweep
            ; the sprites that this tick did not use are gone
            ldx  p8v_spriteNext
            cpx  p8v_spriteUsed
            bcs  +
            txa
            asl  a
            asl  a
            tay
            lda  #$ff
-           sta  nes.oam,y
            iny
            iny
            iny
            iny
            inx
            cpx  p8v_spriteUsed
            bcc  -
+           lda  p8v_spriteNext
            sta  p8v_spriteUsed
            lda  #0
            sta  p8v_spriteNext
            lda  p8v_budgetMax
            sec
            sbc  #p8c_NEEDED
            sec
            sbc  p8v_textUsed           ; the text of this tick is in the same blank
            bcs  +
            lda  #0
+           sta  p8v_budget             ; the list's length at which no more is begun
            lda  #0
            sta  p8v_starved
            tax                         ; X: where the list is filled
            lda  #p8c_ROWS
            sta  p8v_leftRows
_row        ldy  p8v_scanRow
            lda  rowDirty,y
            beq  _nextrow
            lda  rowLo,y
            sta  P8ZP_SCRATCH_W1
            lda  rowHi,y
            sta  P8ZP_SCRATCH_W1+1
            lda  #$ff
            sta  p8v_runNext
            tya
            asl  a
            asl  a
            sta  p8v_dirtyAt
            lda  #0
            sta  p8v_column
_byte       ldy  p8v_dirtyAt
            lda  dirty,y
            beq  _nextbyte
            cpx  p8v_budget
            bcs  _stop
            sta  P8ZP_SCRATCH_B1
            lda  #0
            sta  dirty,y
_bit        ldy  P8ZP_SCRATCH_B1
            lda  lowest,y
            ora  p8v_column
            sta  P8ZP_SCRATCH_REG
            dey                         ; the byte without its lowest bit
            tya
            and  P8ZP_SCRATCH_B1
            sta  P8ZP_SCRATCH_B1
            ldy  P8ZP_SCRATCH_REG
            cpy  p8v_runNext
            beq  _tile
            ; a new run: the cell's address in the PPU ($2000 for the map's $0400)
            lda  P8ZP_SCRATCH_W1+1
            clc
            adc  #$1c
            sta  stream,x
            inx
            tya
            ora  P8ZP_SCRATCH_W1
            sta  stream,x
            inx
_tile       lda  (P8ZP_SCRATCH_W1),y
            ora  #$80
            sta  stream,x
            inx
            iny
            sty  p8v_runNext
            lda  P8ZP_SCRATCH_B1
            bne  _bit
_nextbyte   inc  p8v_dirtyAt
            lda  p8v_column
            clc
            adc  #8
            sta  p8v_column
            cmp  #32
            bcc  _byte
            ldy  p8v_scanRow
            lda  #0
            sta  rowDirty,y
_nextrow    ldy  p8v_scanRow
            iny
            cpy  #p8c_TOP-1+p8c_ROWS
            bcc  +
            ldy  #p8c_TOP-1
+           sty  p8v_scanRow
            dec  p8v_leftRows
            bne  _row
            beq  _end
_stop       inc  p8v_starved            ; the rest in the next tick, from this row on
_end        lda  #0
            sta  stream,x
            stx  p8v_streamUsed
            inc  p8v_ready
            rts
        }}
    }

    ; Wait for the next frame.  When the tick took longer than a frame there
    ; is no wait: the game slows down by what it is late, not to half speed.
    asmsub vsync() clobbers(A) {
        %asm {{
            lda  #0
            sta  p8v_fresh
            lda  nes.frames_lo
            cmp  p8v_lastFrame
            bne  +
            inc  p8v_fresh
-           lda  nes.frames_lo
            cmp  p8v_lastFrame
            beq  -
+           sta  p8v_lastFrame
            rts
waitReady   lda  p8v_hooked             ; (here, so that the loops that wait are side by side)
            beq  +
-           lda  p8v_ready
            bne  -
            rts
+           lda  p8v_ready
            beq  +
            jsr  p8s_waitBlank
            jmp  p8b_blank.p8s_write
+           rts
        }}
    }

    ; After the wait for the frame: the list goes to the PPU.  Not here when
    ; the vertical blank does that.  When the tick was late the blank is
    ; over, and this waits for the next.
    asmsub present() clobbers(A, X, Y) {
        %asm {{
            lda  p8v_dark               ; a page that was drawn with the picture off: on with it
            beq  +
            lda  #0
            sta  p8v_dark
            beq  _send
+           lda  p8v_textUsed
            beq  +
_send       lda  #1
            sta  p8v_ready
+           lda  p8v_hooked
            bne  +
            lda  p8v_ready
            beq  +
            lda  p8v_fresh
            bne  _now
            jsr  p8s_waitBlank
_now        jmp  p8b_blank.p8s_write
+           rts
        }}
    }

    ; Wait for the next vertical blank, whatever the time is.
    asmsub waitBlank() clobbers(A) {
        %asm {{
            lda  nes.frames_lo
-           cmp  nes.frames_lo
            beq  -
            lda  nes.frames_lo
            sta  p8v_lastFrame
            rts
        }}
    }

    ; ---------------------------------------------------------------- text

    ; Where the next character goes: a column and a row of the PPU.
    asmsub textAt(ubyte column @X, ubyte row @Y) clobbers(A, X, Y) {
        %asm {{
            stx  p8v_textLo
            sty  p8v_textHi
            jsr  p8s_vsync.waitReady
            ldy  p8v_textHi
            lda  rowLo,y
            clc
            adc  p8v_textLo
            sta  p8v_textLo
            lda  rowHi,y
            sta  p8v_textHi
            lda  #0
            sta  p8v_textRun
            rts
        }}
    }

    ; A character (or any tile) there, and on to the next column.  It is
    ; sent to the PPU only when the map has something else.
    asmsub textOut(ubyte character @A) clobbers(A, X, Y) {
        %asm {{
            sta  p8v_textCh
            lda  p8v_textLo
            sta  P8ZP_SCRATCH_W1
            lda  p8v_textHi
            sta  P8ZP_SCRATCH_W1+1
            ldy  #0
            lda  p8v_textCh
            cmp  (P8ZP_SCRATCH_W1),y
            bne  _new
            sty  p8v_textRun
            beq  _advance
_new        sta  (P8ZP_SCRATCH_W1),y
            lda  p8v_dark
            beq  _list
            lda  p8v_textRun
            bne  +
            bit  $2002
            lda  P8ZP_SCRATCH_W1+1
            clc
            adc  #$1c
            sta  $2006
            lda  P8ZP_SCRATCH_W1
            sta  $2006
            inc  p8v_textRun
+           lda  p8v_textCh
            sta  $2007
            jmp  _advance
_list       lda  p8v_textRun
            beq  _open
            ldx  p8v_textUsed
            cpx  #p8c_TEXTMAX
            bcc  _append
            jsr  sendText
_open       ldx  p8v_textUsed
            cpx  #p8c_TEXTMAX-4
            bcc  +
            jsr  sendText
            ldx  #0
+           lda  P8ZP_SCRATCH_W1+1
            clc
            adc  #$1c
            sta  textList,x
            lda  P8ZP_SCRATCH_W1
            sta  textList+1,x
            lda  #0
            sta  textList+2,x
            stx  p8v_textRecord
            inx
            inx
            inx
            lda  #1
            sta  p8v_textRun
_append     lda  p8v_textCh
            sta  textList,x
            inx
            lda  #0
            sta  textList,x
            stx  p8v_textUsed
            ldx  p8v_textRecord
            inc  textList+2,x
_advance    inc  p8v_textLo
            bne  +
            inc  p8v_textHi
+           rts

; The text's list is full: the next vertical blank gets it, and the list is
; empty again.
sendText    lda  #1
            sta  p8v_ready
            jmp  p8s_vsync.waitReady
        }}
    }

    ; A string from where textAt() said.
    asmsub print(str message @AY) clobbers(A, X, Y) {
        %asm {{
            sta  P8ZP_SCRATCH_W2
            sty  P8ZP_SCRATCH_W2+1
            lda  #0
            sta  p8v_textIndex
-           ldy  p8v_textIndex
            lda  (P8ZP_SCRATCH_W2),y
            beq  +
            jsr  p8s_textOut
            inc  p8v_textIndex
            bne  -
+           rts
        }}
    }

    ; A byte anywhere in the PPU: a colour, or which colours tiles have.
    asmsub ppuPoke(ubyte high @X, ubyte low @Y, ubyte value @A) clobbers(A, X, Y) {
        %asm {{
            sta  p8v_pokeValue
            stx  p8v_pokeHi
            sty  p8v_pokeLo
            jsr  p8s_vsync.waitReady
            lda  #0
            sta  p8v_textRun
            lda  p8v_dark
            beq  _list
            bit  $2002
            lda  p8v_pokeHi
            sta  $2006
            lda  p8v_pokeLo
            sta  $2006
            lda  p8v_pokeValue
            sta  $2007
            rts
_list       ldx  p8v_textUsed
            cpx  #p8c_TEXTMAX-4
            bcc  +
            jsr  p8s_textOut.sendText
            ldx  #0
+           lda  p8v_pokeHi
            sta  textList,x
            lda  p8v_pokeLo
            sta  textList+1,x
            lda  #1
            sta  textList+2,x
            lda  p8v_pokeValue
            sta  textList+3,x
            lda  #0
            sta  textList+4,x
            txa
            clc
            adc  #4
            sta  p8v_textUsed
            rts
        }}
    }

    ; ---------------------------------------------------------------- blasts
    ; As in the GameTank version: a blast is in its three by three cells for
    ; ten ticks, and the blasts themselves are kept.  Here it is a ball with
    ; a white middle and round corners for six ticks, then sparks without
    ; the corners for four: nine of one tile were a square.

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

; What is in a blast's nine cells, row by row: a tile less 128, or $ff for a
; cell that is left as it is.
_ball       .byte 98, 97, 99,  97, 96, 97,  100, 97, 101
_thins      .byte 0, 89, 0,  89, 88, 89,  0, 89, 0      ; the tick in which the corners go
_sparks     .byte $ff, 89, $ff,  89, 88, 89,  $ff, 89, $ff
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
            sta  p8v_putCode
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

; What the vertical blank calls is in the main program, which is there
; whichever bank is: the video block is in the game's bank.
blank {
    %option force_output

    ; Right after the vertical blank's routine: the list goes to the PPU.
    ; Then the scroll position and the control registers, which the writes
    ; have upset, as the library's routine sets them.
    asmsub write() clobbers(A, X, Y) {
        %asm {{
            lda  p8b_video.p8v_ready
            bne  +
            rts
+           bit  $2002
            ldx  #0
_record     lda  p8b_video.textList,x   ; the text first: high, low, count, bytes
            beq  _cells
            sta  $2006
            lda  p8b_video.textList+1,x
            sta  $2006
            ldy  p8b_video.textList+2,x
            inx
            inx
            inx
-           lda  p8b_video.textList,x
            sta  $2007
            inx
            dey
            bne  -
            beq  _record
_cells      sta  p8b_video.textList
            sta  p8b_video.p8v_textUsed
            sta  p8b_video.p8v_textRun
            ldx  #0
            lda  p8b_video.stream
            beq  _done
_run        sta  $2006
            lda  p8b_video.stream+1,x
            sta  $2006
            inx
            inx
_tile       lda  p8b_video.stream,x
            bpl  _next
            sta  $2007
            inx
            bne  _tile
_next       bne  _run
_done       lda  #0
            sta  p8b_video.stream
            sta  $2006
            sta  $2006
            lda  nes.scroll_x
            sta  $2005
            lda  nes.scroll_y
            sta  $2005
            lda  nes.ctrl
            sta  $2000
            lda  nes.mask
            sta  $2001
            lda  #0
            sta  p8b_video.p8v_ready
            rts
        }}
    }
}
