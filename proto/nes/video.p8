; A prototype of Rail Gunner's arena on the NES: what video_platform.p8 of a
; port would be built from.  proto/nes/README.md says what it is for and what
; was measured.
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
; - flush(), at the end of a tick, goes through the dirty bits and writes a
;   list for the vertical blank, `stream`: the cells that are side by side
;   in a row are one run, which costs the blank less than single tiles.  It
;   stops when the list is as long as a blank has time for; the rows that
;   are left keep their bits and are first in the next tick.
; - write(), right after the vertical blank's routine, sends the list to
;   the PPU.
;
; The library's draw queue is not used (16 tiles in a frame are too few),
; and its vertical blank is told to leave the PPU alone: nes.queue_busy
; stays set from init() on.
;
; write() is called in one of two ways.  With the stock library the program
; waits for the vertical blank and calls it: a tick that is a little longer
; than a frame then takes two.  With a library whose vertical blank calls a
; routine of the program's (hook()), the blank writes the list whenever one
; is ready, and a tick takes the time it takes.

video {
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
    const ubyte TRAIN_FLAP = 154
    const ubyte AMMO_PACK = 156

    const ubyte TOP = 3             ; the rows of the grid that are cells: 3 to 27
    const ubyte ROWS = 25
    const ubyte XOFF = 1            ; the grid's column 0 is the PPU's column 1
    ; What a vertical blank has the time for is counted in units of 15
    ; cycles: a tile is 1, the start of a run 2, the HUD's digits 10.
    const ubyte NEEDED = 13         ; what one byte of dirty bits can take

    ubyte @shared budgetMax = 100
    ubyte @shared putCode
    ubyte @shared erasedCount
    ubyte @shared scanRow = TOP - 1     ; a row of the PPU
    ubyte @shared budget, leftRows, streamUsed, starved
    ubyte @shared hudDirty
    ubyte @shared ready             ; the list is complete, and not written yet
    ubyte @shared lastFrame
    ubyte @shared runNext, dirtyAt, column

    ; the X16 version's tiles 128 to 156, a bit for a pixel
    ubyte[232] art = [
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
        $00,$7e,$42,$5a,$7e,$5a,$42,$7e
    ]
    ; black, white, green, orange: for the background and for the sprites
    ubyte[4] colours = [$0f, $30, $2a, $27]

    %asm {{
map         = $0400
            .section BSS
dirty       .fill 4 * 30            ; a bit for a cell that is not on the screen as the map has it
rowDirty    .fill 30                ; not 0: that row of the PPU has such bits
erasedLo    .fill 256               ; the cells that are marked as erased: where in the map
erasedHi    .fill 256
stream      .fill 256               ; what the vertical blank writes: see write()
hudDigits   .fill 7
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
                    bool lit = n >= 1 and n <= 29 and ((colour & plane) != 0 or (colour == 4 and plane == 1))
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
        nes.vram_address($3f00)
        for n in 0 to 31 {
            nes.PPUDATA = colours[n & 3]
        }
        ; an empty screen of this block's empty tile
        nes.vram_address($2000)
        repeat 960 {
            nes.PPUDATA = 128
        }
        %asm {{
            ldx  #6
            lda  #'0'
-           sta  hudDigits,x
            dex
            bpl  -
        }}
        ; the picture comes back with the first write()
    }

    ; Put a tile in a shade (a colour of the X16 version) in a cell.  A tile
    ; below 128 is a character of the X16's text: the empty cell here.
    ; The cell is noted as changed when that is not what was there.
    asmsub cell(ubyte x @R0, ubyte y @R1, ubyte tile @X, ubyte shade @Y) clobbers(A, X, Y) {
        %asm {{
            txa
            bpl  _empty
            sec
            sbc  #127
            clc
            adc  shadeBase,y
            jmp  +
_empty      lda  #0
+           sta  p8v_putCode
            ldy  cx16.r1L
            cpy  #p8c_TOP
            bcc  _out
            cpy  #p8c_TOP+p8c_ROWS
            bcs  _out
            lda  cellLo,y
            sta  P8ZP_SCRATCH_W1
            lda  cellHi,y
            sta  P8ZP_SCRATCH_W1+1
            ldy  cx16.r0L
            lda  (P8ZP_SCRATCH_W1),y
            bmi  _marked
            cmp  p8v_putCode
            beq  _out
_store      lda  p8v_putCode
            sta  (P8ZP_SCRATCH_W1),y
            ldx  cx16.r1L
            lda  #1
            sta  rowDirty-1,x
            lda  cellDirty,x
            ora  colByte,y
            tax
            lda  dirty,x
            ora  colBit,y
            sta  dirty,x
_out        rts
_marked     and  #$7f
            cmp  p8v_putCode
            bne  _store
            ; what was erased is drawn again: nothing changed
            sta  (P8ZP_SCRATCH_W1),y
            rts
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

    ; A sprite at a cell, for what moves fast and is small: nothing of it
    ; goes through the map or the vertical blank's list.
    asmsub spriteAt(ubyte number @A, ubyte x @X, ubyte y @Y) clobbers(A, X, Y) {
        %asm {{
            asl  a
            asl  a
            sta  P8ZP_SCRATCH_REG
            tya
            asl  a
            asl  a
            asl  a
            sec
            sbc  #9
            ldy  P8ZP_SCRATCH_REG
            sta  nes.oam,y
            txa
            clc
            adc  #p8c_XOFF
            asl  a
            asl  a
            asl  a
            sta  nes.oam+3,y
            rts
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
    asmsub flush() clobbers(A, X, Y) {
        %asm {{
            jsr  p8s_vsync.waitReady    ; the list of the tick before is still to be written
            jsr  p8s_sweep
            lda  p8v_budgetMax
            sec
            sbc  #p8c_NEEDED
            ldx  p8v_hudDirty
            beq  +
            sbc  #10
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

    ; Right after the vertical blank's routine: the list goes to the PPU.
    ; Then the scroll position and the control registers, which the writes
    ; have upset, as the library's routine sets them.
    asmsub write() clobbers(A, X, Y) {
        %asm {{
            lda  p8v_ready
            bne  +
            rts
+           bit  $2002
            lda  p8v_hudDirty
            beq  +
            lda  #0
            sta  p8v_hudDirty
            lda  #$20
            sta  $2006
            lda  #$2a
            sta  $2006
            ldx  #6
-           lda  hudDigits,x
            sta  $2007
            dex
            bpl  -
+           ldx  #0
            lda  stream
            beq  _done
_run        sta  $2006
            lda  stream+1,x
            sta  $2006
            inx
            inx
_tile       lda  stream,x
            bpl  _next
            sta  $2007
            inx
            bne  _tile
_next       bne  _run
_done       lda  #0
            sta  stream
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
            sta  p8v_ready
            rts
        }}
    }

    ; Wait for the next frame.  When the tick took longer than a frame there
    ; is no wait: the game slows down by what it is late, not to half speed.
    ; (For a library whose vertical blank calls write(): see hook().)
    asmsub vsync() clobbers(A) {
        %asm {{
-           lda  nes.frames_lo
            cmp  p8v_lastFrame
            beq  -
            sta  p8v_lastFrame
            rts
waitReady   lda  p8v_ready              ; (here, so that the two loops that wait are side by side)
            bne  waitReady
            rts
        }}
    }

    ; Wait for the next vertical blank, whatever the time is: for the stock
    ; library, where the program calls write() itself, right after this.
    asmsub waitBlank() clobbers(A) {
        %asm {{
            lda  nes.frames_lo
            sta  p8v_lastFrame
            jmp  p8s_vsync
        }}
    }

    ; Let the vertical blank's routine call write().  The stock library has
    ; no such call: tools/nes/hook_library.py makes a copy of it that has, at
    ; the address in $07fe.
    asmsub hook() clobbers(A) {
        %asm {{
            lda  #<p8s_write
            sta  $07fe
            lda  #>p8s_write
            sta  $07ff
            rts
        }}
    }
}
