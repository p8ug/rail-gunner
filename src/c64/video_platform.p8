; Rail Gunner video for the Commodore 64: the arena, and how
; text gets to the screen (the pages and the HUD themselves are
; src/c64/screens_platform.p8).
;
; The game draws on the X16's picture of 40 by 30 cells; the C64 shows 25
; rows of it, 3 to 27 (TOP and ROWS): the arena, its grid and its bottom
; edge.  Rows above 3 or below 27 are not seen; a cell there is not written
; at all.  The HUD is in row 3 instead of the arena's top bar
; (src/c64/screens_platform.p8).
;
; The picture is the VIC's text mode in its bank at $c000: the screen at
; $c000, the characters at $c800 (the ROM's capital letters and signs as 0
; to 127, the game's tiles as 128 to 165).  A cell has a colour of its own
; (colour RAM, one of the C64's sixteen, which are the X16's first sixteen),
; on black.  The grid's lines are a tile in an empty cell (GRID_CELL and
; the edges), as the GameTank and the NES draw them: a drone or a shot in a
; cell hides its lines.
;
; A picture every other tick (HALF_PICTURES): the game erases what moves in
; one tick and draws it after the next (src/game.p8, gameTick()), and so
; does the work of a picture half as often; the game itself still makes its
; 60 ticks a second.  The cells are written to a copy of the screen and its
; colours in RAM (shadow), and while the game is in a tick (buffering) a cell
; that changed is noted in a list; present(), after the frame's interrupt,
; copies those cells to the screen when the picture is complete.  So the
; screen never shows what was erased before it is drawn again.  Outside a
; tick (the pages) a cell goes to the copy and the screen at once.
;
; What is done for many cells in a tick is assembly, as in the NES version:
; put(), background() (the game's eraser), store() and drawDrones().  A row
; of the game's picture is found in rowLo and rowHi (0: a row that is not
; seen), in the copy; the copy's colours are 4 pages above its characters,
; and a map of the cells in the list 4 pages above those, so one pointer in
; the zero page (cellAt) reaches all three.
;
; frames counts the frames (a raster interrupt at the bottom of the
; picture) and ticks the calls of vsync(): tools that measure the speed
; read both.
;
; The 6502's routines of the game (src/6502/game_hot.p8) erase a cell by
; jumping to background() with its column in A and its row in Y: X and Y
; are kept.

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
    const ubyte LAST_TILE = 165
    const ubyte BORDER_COLOR = 2
    const ubyte COLUMNS = 40            ; the grid's width, which is the arena's
    const bool DRAWS_DRONES = true      ; drawDrones() draws the drones, and only those that changed
    const bool SHOTS_ARE_SPRITES = false    ; the pulses and the bolts are cells of the grid
    const bool HALF_PICTURES = true     ; a picture every other tick

    const ubyte TOP = 3                 ; the rows of the game's picture that are seen: 3 to 27
    const ubyte ROWS = 25
    const ubyte BLASTS = 36             ; one for every drone
    const ubyte EMPTY = $ff             ; in a blast's table: a cell that is left as it is
    const ubyte GRID_COLOUR = 9         ; brown: the X16's grid is a dim yellow
    const ubyte BLANK = 32              ; a space of the font
    const uword SCREEN = $c000
    const uword CHARACTERS = $c800
    const uword COLOURS = $d800

    bool buffering                      ; set by the game for a tick: cells go to the list
    bool dark                           ; the picture is off: blackout() to present() or showGrid()
    ubyte frame                         ; counted by the raster interrupt
    ubyte lastFrame
    uword frames                        ; frames and ticks since the start, for a test
    uword ticks
    const ubyte PICTURE_ROWS = 30       ; the game's picture
    ubyte[PICTURE_ROWS] rowLo           ; where a row of it is in the screen
    ubyte[PICTURE_ROWS] rowHi           ; (0: a row that is not seen)
    ; what an empty cell of a row shows: in columns 1 to 38, and in column 39
    ; (column 0 is blank): the grid's cells and right edge in rows 4 to 26,
    ; its bottom edge and corner in row 27
    ubyte[PICTURE_ROWS] rowEmpty
    ubyte[PICTURE_ROWS] rowEdge
    uword @requirezp cellAt             ; a cell's character in the copy, then (+$0400) its colour
    uword @requirezp screenAt           ; present(): the cell on the screen, then in the colour RAM
    uword shadow                        ; the copy: characters, colours, the list's map; 1 KB each
    ubyte toScreen                      ; the screen's page less the copy's
    ubyte[256] dirtyLo                  ; the cells in the list (their places in the map)
    ubyte[256] dirtyHi
    ubyte dirtyCount
    bool dirtyAll                       ; more than the list holds: all of the copy goes
    ubyte newChar, newColour            ; store(): what a cell should show
    ubyte keepX
    ubyte ticksInPicture                ; the blasts' ticks since the last picture
    ; the drones as drawDrones() drew them last: a slot's cell, and what it
    ; put there (a character and its colour), 0 for a slot that is not drawn
    ubyte[36] droneX
    ubyte[36] droneY
    ubyte[36] droneCode
    ubyte[36] droneShade
    ubyte[36] droneLo                   ; where its cell is in the screen
    ubyte[36] droneHi
    ; a drone that is not a train: its tile and shade by its kind
    ubyte[4] kindTile = [TRAIN, PATROL, ARMORED, SHARD]
    ubyte[4] kindShade = [2, 8, 2, 15]
    ubyte[BLASTS] blastX
    ubyte[BLASTS] blastY
    ubyte[BLASTS] blastLife             ; ticks left of its flash; 0 is a free place
    ubyte blastsLive                    ; how many of them flash: mostly none
    ; the X16's colours as the C64's: the same, but its 5, which the X16
    ; version makes a pale yellow, is yellow
    ubyte[16] shadeOf = [0, 1, 2, 3, 4, 7, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]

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
    ; A blast's own tiles, 160 to 165: its middle, a cloud for its sides,
    ; and its four corners, round.
    ubyte[48] blastArt = [
        $3c,$7e,$ff,$ff,$ff,$ff,$7e,$3c,
        $6e,$fb,$df,$7f,$fe,$fb,$df,$76,
        $00,$07,$1f,$3d,$3f,$77,$7f,$7f,
        $00,$e0,$f8,$bc,$fc,$ee,$fe,$fe,
        $7f,$7f,$77,$3f,$3d,$1f,$07,$00,
        $fe,$fe,$ee,$fc,$bc,$f8,$e0,$00
    ]
    ; What is in a blast's nine cells, row by row: a tile, 0 for an empty
    ; cell, or EMPTY.
    ubyte[9] ball = [162, 161, 163,  161, 160, 161,  164, 161, 165]
    ubyte[9] thins = [0, 152, 0,  152, 151, 152,  0, 152, 0]        ; the tick in which the corners go
    ubyte[9] sparks = [EMPTY, 152, EMPTY,  152, 151, 152,  EMPTY, 152, EMPTY]
    ubyte[9] gone = [0, 0, 0,  0, 0, 0,  0, 0, 0]

    sub init() {
        ubyte r
        shadow = memory("shadow", 3 * 1024, 256)
        toScreen = msb(SCREEN) - msb(shadow)
        dirtyCount = 0
        dirtyAll = false
        for r in 0 to PICTURE_ROWS - 1 {
            rowLo[r] = 0
            rowHi[r] = 0
            if r >= TOP and r < TOP + ROWS {
                uword start = shadow + ((r - TOP) as uword) * 40
                rowLo[r] = lsb(start)
                rowHi[r] = msb(start)
            }
            rowEmpty[r] = BLANK
            rowEdge[r] = BLANK
            if r >= 4 and r <= 26 {
                rowEmpty[r] = GRID_CELL
                rowEdge[r] = GRID_RIGHT
            } else if r == 27 {
                rowEmpty[r] = GRID_BOTTOM
                rowEdge[r] = GRID_CORNER
            }
        }
        screenOff()
        c64.EXTCOL = 0
        c64.BGCOL0 = 0
        copyFont()
        uword at = CHARACTERS + 128 * 8
        ubyte code
        for code in 128 to LAST_TILE {
            for r in 0 to 7 {
                ubyte bits = 0
                if code < 158 {
                    bits = art[((code - 128) as uword) * 8 + r]
                } else if code >= BLAST_MIDDLE {
                    bits = blastArt[(code - BLAST_MIDDLE) * 8 + r]
                }
                @(at) = bits
                at++
            }
        }
        ; the VIC's bank at $c000: the screen at its start, the characters at $0800 in it
        c64.CIA2DDRA |= %00000011
        c64.CIA2PRA &= %11111100
        c64.VMCSB = %00000010
        @($0288) = $c0                  ; where the KERNAL's screen editor writes
        clearBlasts()
        blackout()
        frames = 0
        ticks = 0
        countFrames()
        lastFrame = frame
    }

    ; A raster interrupt at line 251, below the picture, counts the frames.
    ; (Not sys.set_rasterirq: it jumps through a vector in BSS, and
    ; jmp ($xxff) on the 6502 takes the high byte from the wrong page when
    ; the vector lands at the end of one.)  The KERNAL's own interrupt, the
    ; CIA's timer, is turned off: nothing uses its keyboard or its clock.
    ;
    ; On a C128 (in C64 mode) the processor runs at 2 MHz while the VIC
    ; draws the border: from line FAST_LINE, after the picture's last line,
    ; to SLOW_LINE, a few lines before its first (the first line that the
    ; VIC fetches characters for, 51).  At 2 MHz the VIC cannot fetch, so
    ; the picture itself needs 1 MHz; the border does not.  SID, CIA and VIC
    ; accesses are slowed to 1 MHz by the C128 itself.  slow() holds it at
    ; 1 MHz (the KERNAL's disk routines count cycles), fast() lets it go.
    const ubyte FAST_LINE = 251
    const ubyte SLOW_LINE = 46
    bool c128                           ; a C128 in C64 mode: the border at 2 MHz
    ubyte borderSpeed                   ; what $d030 gets in the border: 1 (2 MHz) or 0
    bool atTop                          ; the next interrupt is SLOW_LINE's

    asmsub countFrames() clobbers(A) {
        %asm {{
            lda  #0
            sta  p8v_c128
            sta  p8v_borderSpeed
            sta  p8v_atTop
            lda  #1
            .byte $3a                   ; a NOP on the 6510 and the 8502 (dec a on a 65C02 card)
            beq  +
            lda  $d030                  ; $ff on a C64; $fc on a C128 at 1 MHz
            cmp  #$ff
            beq  +
            lda  #1
            sta  p8v_c128
            sta  p8v_borderSpeed
        +   sei
            lda  #<_frameIrq
            sta  $0314
            lda  #>_frameIrq
            sta  $0315
            lda  #%01111111
            sta  c64.CIA1ICR        ; no interrupts from CIA 1
            lda  c64.CIA1ICR        ; (the one that may be waiting)
            lda  #p8c_FAST_LINE
            sta  c64.RASTER
            lda  c64.SCROLY
            and  #%01111111         ; the line's bit 8
            sta  c64.SCROLY
            lda  #1
            sta  c64.IREQMASK       ; the raster's interrupt
            sta  c64.VICIRQ         ; (one that may be waiting)
            cli
            rts

            ; (the KERNAL saved A, X and Y, and $ea81 brings them back)
        _frameIrq
            lda  #1
            sta  c64.VICIRQ
            lda  p8b_video.p8v_atTop
            bne  _top
            lda  p8b_video.p8v_borderSpeed
            beq  _frame
            sta  $d030                  ; the border: 2 MHz
        _frame                          ; (a frame: tests/c64_test.py stops here)
            inc  p8b_video.p8v_frame
            inc  p8b_video.p8v_frames
            bne  +
            inc  p8b_video.p8v_frames+1
        +   lda  #p8c_SLOW_LINE
            sta  c64.RASTER
            lda  #1
            sta  p8b_video.p8v_atTop
            jmp  $ea81
        _top
            lda  p8b_video.p8v_c128
            beq  +
            lda  #0
            sta  $d030                  ; the picture: 1 MHz
        +   lda  #p8c_FAST_LINE
            sta  c64.RASTER
            lda  #0
            sta  p8b_video.p8v_atTop
            jmp  $ea81
        }}
    }

    ; 1 MHz until fast(): for the KERNAL's disk routines, which count cycles.
    sub slow() {
        borderSpeed = 0
        if c128 {
            @($d030) = 0
        }
    }

    sub fast() {
        if c128 {
            borderSpeed = 1
        }
    }

    ; The ROM's capital letters and signs (its first 128 characters) as the
    ; first 128 of the set at $c800.
    asmsub copyFont() clobbers(A, X, Y) {
        %asm {{
            sei
            lda  $01
            pha
            and  #%11111011         ; the character ROM at $d000 in place of the I/O
            sta  $01
            ldx  #0
-           lda  $d000,x
            sta  p8c_CHARACTERS,x
            lda  $d100,x
            sta  p8c_CHARACTERS+$100,x
            lda  $d200,x
            sta  p8c_CHARACTERS+$200,x
            lda  $d300,x
            sta  p8c_CHARACTERS+$300,x
            inx
            bne  -
            pla
            sta  $01
            cli
            rts
        }}
    }

    ; The picture off and on: $d011 is written whole, never read, since its
    ; bit 7 reads as the raster's line and is written as the line of the
    ; raster interrupt (a read and write below line 256 would move it off
    ; the screen).
    sub screenOff() {
        c64.SCROLY = %00001011
        dark = true
    }

    sub screenOn() {
        c64.SCROLY = %00011011
        dark = false
    }

    sub close() {
    }

    sub setup() {
        ticksInPicture++
    }

    ; ---------------------------------------------------------------- cells

    ; Write a character and its colour in a cell of the game's picture, when
    ; that cell is seen.
    sub put(ubyte x, ubyte y, ubyte code, ubyte shade) {
        %asm {{
            ldy  p8v_y
            cpy  #p8b_video.p8c_PICTURE_ROWS
            bcs  _out
            lda  p8b_video.p8v_rowHi,y
            beq  _out
            sta  p8b_video.p8v_cellAt+1
            lda  p8b_video.p8v_rowLo,y
            sta  p8b_video.p8v_cellAt
            lda  p8v_code
            sta  p8b_video.p8v_newChar
            lda  p8v_shade
            sta  p8b_video.p8v_newColour
            ldy  p8v_x
            jsr  p8b_video.p8s_store
        _out
        }}
    }

    ; An empty cell, with the grid's lines if it has them.
    sub empty(ubyte x, ubyte y) {
        background(x, y)
    }

    ; ---------------------------------------------------------------- pages

    ; A black page.  The picture is off until present() or showGrid().
    sub blackout() {
        ubyte i
        uword at
        if not dark {
            screenOff()
        }
        blank()
        dirtyCount = 0
        dirtyAll = false
        buffering = false
        for i in 0 to 35 {
            droneCode[i] = 0
        }
    }

    ; The screen, its colours and the copy of both empty, and no cell in the
    ; list: 1000 cells, four pages at a time.  (sys.memset took 8 frames for
    ; the five, in which no key was read.)
    asmsub blank() clobbers(A, X) {
        %asm {{
            ldx  #0
        -   lda  #p8c_BLANK
            sta  p8c_SCREEN,x
            sta  p8c_SCREEN+$100,x
            sta  p8c_SCREEN+$200,x
            sta  p8c_SCREEN+$2e8,x
            sta  prog8_slabs.memory_shadow,x
            sta  prog8_slabs.memory_shadow+$100,x
            sta  prog8_slabs.memory_shadow+$200,x
            sta  prog8_slabs.memory_shadow+$2e8,x
            lda  #0
            sta  p8c_COLOURS,x
            sta  p8c_COLOURS+$100,x
            sta  p8c_COLOURS+$200,x
            sta  p8c_COLOURS+$2e8,x
            sta  prog8_slabs.memory_shadow+$400,x
            sta  prog8_slabs.memory_shadow+$500,x
            sta  prog8_slabs.memory_shadow+$600,x
            sta  prog8_slabs.memory_shadow+$6e8,x
            sta  prog8_slabs.memory_shadow+$800,x
            sta  prog8_slabs.memory_shadow+$900,x
            sta  prog8_slabs.memory_shadow+$a00,x
            sta  prog8_slabs.memory_shadow+$ae8,x
            inx
            bne  -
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

    ; The arena that the game drew, in view, with the grid's lines in the
    ; cells that are empty.
    sub showGrid() {
        ubyte x, y
        for y in 4 to 27 {
            uword at = mkword(rowHi[y], rowLo[y])
            for x in 1 to COLUMNS - 1 {
                if @(at + x) == BLANK {
                    empty(x, y)
                }
            }
        }
        screenOn()
        lastFrame = frame
    }

    ; The end of a tick: what is drawn after it goes to the screen at once.
    sub flushCells() {
        buffering = false
    }

    ; After vsync(): a page that was drawn is seen, and a picture of the
    ; arena that is complete (not after the first of its two ticks).
    sub present() {
        if dark {
            screenOn()
        }
        if game.pictureOpen {
            return
        }
        if dirtyAll {
            uword at
            for at in 0 to 999 {
                @(SCREEN + at) = @(shadow + at)
                @(COLOURS + at) = @(shadow + $0400 + at)
                @(shadow + $0800 + at) = 0
            }
            dirtyAll = false
            dirtyCount = 0
        } else {
            copyListed()
        }
    }

    ; A frame for a tick: wait for one when every frame so far had its
    ; tick.  A tick that took longer than a frame is made up by the next
    ; ones (the first of a picture's two ticks is short, the second long),
    ; but not more than three frames behind: beyond that they are let go,
    ; and it stays three behind (not none, which would wait for the next
    ; frame while the game is still behind).
    sub vsync() {
        while frame == lastFrame {
        }
        lastFrame++
        if frame - lastFrame > 3 {
            lastFrame = frame - 3
        }
        ticks++
    }

    sub enemyTile(ubyte role) -> ubyte {
        if role == 3 {
            return SHARD
        }
        return TRAIN + role
    }

    ; The drones, from the game's variables, as on the MEGA65 (and in
    ; assembly, as on the NES): a drone's cell is written only when what
    ; should be there is not.  First the cells that drones left (they moved,
    ; or are gone) are erased as the game's eraser would, unless something
    ; else is there by now; then every drone is drawn where its cell does
    ; not show it.
    asmsub drawDrones() clobbers(A, X, Y) {
        %asm {{
            ldx  #35
        _old
            lda  p8v_droneCode,x
            beq  _kept
            cpx  p8b_game.p8v_droneLimit
            bcs  _left
            lda  p8b_game.p8v_hp,x
            beq  _left
            lda  p8b_game.p8v_ex,x
            cmp  p8v_droneX,x
            bne  _left
            lda  p8b_game.p8v_ey,x
            cmp  p8v_droneY,x
            beq  _kept
        _left
            ; the next segment of a train has moved into the cell: kept
            ldy  p8b_game.p8v_nextSegment,x
            beq  _erase
            dey
            cpy  p8b_game.p8v_droneLimit
            bcs  _erase
            lda  p8b_game.p8v_hp,y
            beq  _erase
            lda  p8b_game.p8v_ex,y
            cmp  p8v_droneX,x
            bne  _erase
            lda  p8b_game.p8v_ey,y
            cmp  p8v_droneY,x
            beq  _gone
        _erase
            lda  p8v_droneLo,x
            sta  p8v_cellAt
            lda  p8v_droneHi,x
            sta  p8v_cellAt+1
            ldy  #0
            lda  (p8v_cellAt),y
            cmp  p8v_droneCode,x
            bne  _gone                  ; something else was drawn there since
            lda  p8v_cellAt+1
            clc
            adc  #4
            sta  p8v_cellAt+1
            lda  (p8v_cellAt),y
            cmp  p8v_droneShade,x
            bne  _gone
            lda  p8b_game.p8v_fieldMode
            bne  _life
            ; the classic mode: the grid's empty cell, as background() would
            ; draw it, straight into the cell (which shows the drone)
            lda  #p8c_GRID_COLOUR
            sta  p8v_newColour
            ldy  p8v_droneY,x
            lda  p8v_droneX,x
            beq  _column0
            cmp  #p8c_COLUMNS-1
            beq  _edge
            lda  p8v_rowEmpty,y
            bne  _write                 ; (never 0)
        _edge
            lda  p8v_rowEdge,y
            bne  _write
        _column0
            lda  #p8c_BLANK
        _write
            sta  p8v_newChar
            lda  p8v_droneLo,x
            sta  p8v_cellAt
            lda  p8v_droneHi,x
            sta  p8v_cellAt+1
            ldy  #0
            lda  p8v_newChar
            jsr  p8s_store.changed      ; (keeps X)
            jmp  _gone
        _life
            lda  p8v_droneX,x
            ldy  p8v_droneY,x
            jsr  p8b_hot.p8s_restoreCell    ; (keeps X and Y)
        _gone
            lda  #0
            sta  p8v_droneCode,x
        _kept
            dex
            bpl  _old

            ldx  #0
        _loop
            cpx  p8b_game.p8v_droneLimit
            bcc  +
            rts
        +   lda  p8b_game.p8v_hp,x
            bne  +
            jmp  _next
        +   lda  p8b_game.p8v_ey,x
            cmp  #p8c_TOP
            bcc  _far
            cmp  #p8c_TOP+p8c_ROWS
            bcc  +
        _far
            jmp  _next
        +   lda  p8b_game.p8v_kind,x
            cmp  #p8b_game.p8c_TRAIN
            bne  _other
            ; a train's segment: its wings flap in the classic mode
            ldy  #p8c_TRAIN
            lda  p8b_game.p8v_mode
            bne  +
            txa
            clc
            adc  p8b_game.p8v_phase
            and  #8
            beq  +
            ldy  #p8c_TRAIN_FLAP
        +   sty  p8v_newChar
            ldy  #3
            lda  p8b_game.p8v_hasLeader,x
            beq  _volatile
            ldy  #4
            bne  _volatile
        _other
            tay
            lda  p8v_kindTile,y
            sta  p8v_newChar
            lda  p8v_kindShade,y
            tay
        _volatile
            lda  p8b_game.p8v_volatileDrone,x
            beq  +
            ldy  #8
        +   sty  p8v_newColour
            ; its cell, noted when it is drawn there first
            lda  p8v_droneCode,x
            bne  +
            lda  p8b_game.p8v_ex,x
            sta  p8v_droneX,x
            ldy  p8b_game.p8v_ey,x
            tya
            sta  p8v_droneY,x
            lda  p8v_rowLo,y
            clc
            adc  p8b_game.p8v_ex,x
            sta  p8v_droneLo,x
            lda  p8v_rowHi,y
            adc  #0
            sta  p8v_droneHi,x
        +   lda  p8v_newChar
            sta  p8v_droneCode,x
            lda  p8v_newColour
            sta  p8v_droneShade,x
            ; (store() writes it only when the cell does not show it)
            lda  p8v_droneLo,x
            sta  p8v_cellAt
            lda  p8v_droneHi,x
            sta  p8v_cellAt+1
            ldy  #0
            jsr  p8s_store
        _next
            inx
            jmp  _loop
        }}
    }

    sub drawShots() {
    }

    ; ---------------------------------------------------------------- the arena

    ; Put a tile in a shade (a colour of the X16 version) in a cell.  A tile
    ; below 128 is a character of the X16's text: the empty cell here.
    sub cell(ubyte x, ubyte y, ubyte tile, ubyte shade) {
        %asm {{
            lda  p8v_tile
            bmi  _tile
            lda  p8v_x
            ldy  p8v_y
            jmp  p8b_video.p8s_background
        _tile
            lda  p8v_shade
            and  #15
            tay
            lda  p8b_video.p8v_shadeOf,y
            sta  p8v_shade
            ldy  p8v_y
            cpy  #p8b_video.p8c_PICTURE_ROWS
            bcs  _out
            lda  p8b_video.p8v_rowHi,y
            beq  _out
            sta  p8b_video.p8v_cellAt+1
            lda  p8b_video.p8v_rowLo,y
            sta  p8b_video.p8v_cellAt
            lda  p8v_tile
            sta  p8b_video.p8v_newChar
            lda  p8v_shade
            sta  p8b_video.p8v_newColour
            ldy  p8v_x
            jsr  p8b_video.p8s_store
        _out
        }}
    }

    ; Erase a cell: the grid's lines, or nothing.  The 6502's routines of the
    ; game jump here with X and Y live: both are kept.
    asmsub background(ubyte x @A, ubyte y @Y) clobbers(A) {
        %asm {{
            cpy  #p8c_PICTURE_ROWS
            bcs  _out
            sta  p8v_eraseX
            lda  p8v_rowHi,y
            beq  _out
            sta  p8v_cellAt+1
            lda  p8v_rowLo,y
            sta  p8v_cellAt
            sty  p8v_eraseY
            lda  #p8c_BLANK
            ldy  p8v_eraseX
            beq  _write                 ; column 0
            ldy  p8v_eraseY
            lda  p8v_rowEmpty,y
            ldy  p8v_eraseX
            cpy  #p8c_COLUMNS-1
            bne  _write
            ldy  p8v_eraseY
            lda  p8v_rowEdge,y
            ldy  p8v_eraseX
        _write
            sta  p8v_newChar
            lda  #p8c_GRID_COLOUR
            sta  p8v_newColour
            jsr  p8s_store
            ldy  p8v_eraseY
        _out
            rts
        }}
    }

    ; A cell of the copy (cellAt, a row, and Y, its column) shows newChar
    ; in newColour.  When that is new, during a tick the cell goes in the
    ; list for present(), and outside one it is written to the screen too.
    ; X and Y are kept.
    asmsub store() clobbers(A) {
        %asm {{
        changed = _character            ; (drawDrones: the character in A is new)
            lda  p8v_newChar
            cmp  (p8v_cellAt),y
            bne  _character
            lda  p8v_cellAt+1
            clc
            adc  #4                     ; its colour
            sta  p8v_cellAt+1
            lda  (p8v_cellAt),y
            cmp  p8v_newColour
            bne  _colour
            rts                         ; as it was
        _character
            sta  (p8v_cellAt),y
            lda  p8v_cellAt+1
            clc
            adc  #4
            sta  p8v_cellAt+1
        _colour
            lda  p8v_newColour
            sta  (p8v_cellAt),y
            lda  p8v_buffering
            beq  _now
            lda  p8v_cellAt+1
            clc
            adc  #4                     ; its place in the map
            sta  p8v_cellAt+1
            lda  (p8v_cellAt),y
            bne  _listed
            lda  #1
            sta  (p8v_cellAt),y
            stx  p8v_keepX
            ldx  p8v_dirtyCount
            tya
            clc
            adc  p8v_cellAt
            sta  p8v_dirtyLo,x
            lda  p8v_cellAt+1
            adc  #0
            sta  p8v_dirtyHi,x
            inc  p8v_dirtyCount
            bne  +
            lda  #1                     ; the list is full
            sta  p8v_dirtyAll
        +   ldx  p8v_keepX
        _listed
            rts
        _now
            lda  p8v_cellAt+1           ; (the copy's colours)
            clc
            adc  p8v_toScreen
            adc  #((p8c_COLOURS-p8c_SCREEN) >> 8) - 4
            sta  p8v_cellAt+1
            lda  p8v_newColour
            sta  (p8v_cellAt),y
            lda  p8v_cellAt+1
            sec
            sbc  #>(p8c_COLOURS-p8c_SCREEN)
            sta  p8v_cellAt+1
            lda  p8v_newChar
            sta  (p8v_cellAt),y
            rts
        }}
    }

    ; The cells in the list, from the copy to the screen.
    asmsub copyListed() clobbers(A, X, Y) {
        %asm {{
            ldx  p8v_dirtyCount
            beq  _done
            ldy  #0
        _cell
            dex
            lda  p8v_dirtyLo,x
            sta  p8v_cellAt
            sta  p8v_screenAt
            lda  p8v_dirtyHi,x
            sta  p8v_cellAt+1
            tya
            sta  (p8v_cellAt),y         ; off the list
            lda  p8v_cellAt+1
            sec
            sbc  #8                     ; the character
            sta  p8v_cellAt+1
            clc
            adc  p8v_toScreen
            sta  p8v_screenAt+1
            lda  (p8v_cellAt),y
            sta  (p8v_screenAt),y
            lda  p8v_cellAt+1
            adc  #4                     ; the colour (no carry from the last adc)
            sta  p8v_cellAt+1
            lda  p8v_screenAt+1
            adc  #>(p8c_COLOURS-p8c_SCREEN)
            sta  p8v_screenAt+1
            lda  (p8v_cellAt),y
            sta  (p8v_screenAt),y
            txa
            bne  _cell
            stx  p8v_dirtyCount
        _done
            rts
        }}
    }

    ubyte eraseX, eraseY

    ; ---------------------------------------------------------------- text
    ; Text is drawn into the same cells, at a column and a row of the
    ; game's picture of 40 by 30, in a shade.

    ; The screen code of a PETSCII character: letters (capital or small: the
    ; font has the one kind), digits and signs.
    sub screencode(ubyte c) -> ubyte {
        if c >= $c1 and c <= $da
            return c - $c0
        if c >= $61 and c <= $7a
            return c - $60
        if c >= $c0
            return c & $7f
        if c >= $60
            return c - $20
        if c >= $40
            return c - $40
        return c
    }

    ; A tile or a character in a shade: for a page, where cell() is for the
    ; arena.
    sub glyph(ubyte x, ubyte y, ubyte tile, ubyte shade) {
        if tile >= 128 and tile <= LAST_TILE {
            put(x, y, tile, shadeOf[shade & 15])
        } else {
            put(x, y, screencode(tile), shadeOf[shade & 15])
        }
    }

    ; Text in a row, from a column on.  (Assembly: a page has hundreds of
    ; characters, and the game reads no keys while it is drawn.)
    sub caption(ubyte x, ubyte y, ubyte shade, str message) {
        if y < TOP or y >= TOP + ROWS {
            return
        }
        newColour = shadeOf[shade & 15]
        %asm {{
            lda  p8v_message
            sta  P8ZP_SCRATCH_W2
            lda  p8v_message+1
            sta  P8ZP_SCRATCH_W2+1
            lda  p8b_video.p8v_buffering
            bne  _listed
            ; outside a tick (a page): the line straight to the copy and the
            ; screen, its characters, then its colour
            ldy  p8v_y
            lda  p8b_video.p8v_rowLo,y
            clc
            adc  p8v_x
            sta  p8b_video.p8v_cellAt
            sta  p8b_video.p8v_screenAt
            lda  p8b_video.p8v_rowHi,y
            adc  #0
            sta  p8b_video.p8v_cellAt+1
            clc
            adc  p8b_video.p8v_toScreen
            sta  p8b_video.p8v_screenAt+1
            ldy  #0
        _char
            lda  (P8ZP_SCRATCH_W2),y
            beq  _colours
            jsr  _screencode
            sta  (p8b_video.p8v_cellAt),y
            sta  (p8b_video.p8v_screenAt),y
            iny
            bne  _char
        _colours
            cpy  #0
            beq  _done
            lda  p8b_video.p8v_cellAt+1
            clc
            adc  #4                     ; the copy's colours
            sta  p8b_video.p8v_cellAt+1
            lda  p8b_video.p8v_screenAt+1
            adc  #>(p8c_COLOURS-p8c_SCREEN)
            sta  p8b_video.p8v_screenAt+1
            lda  p8b_video.p8v_newColour
        -   dey
            sta  (p8b_video.p8v_cellAt),y
            sta  (p8b_video.p8v_screenAt),y
            cpy  #0
            bne  -
            rts

            ; in a tick (the HUD): through store(), which notes the cells
        _listed
            lda  #0
            sta  p8b_video.p8v_textAt
        _next
            ldy  p8b_video.p8v_textAt
            lda  (P8ZP_SCRATCH_W2),y
            beq  _done
            jsr  _screencode
            sta  p8b_video.p8v_newChar
            ldy  p8v_y                  ; the row (store() moves cellAt on)
            lda  p8b_video.p8v_rowHi,y
            sta  p8b_video.p8v_cellAt+1
            lda  p8b_video.p8v_rowLo,y
            sta  p8b_video.p8v_cellAt
            lda  p8v_x
            clc
            adc  p8b_video.p8v_textAt
            tay
            jsr  p8b_video.p8s_store
            inc  p8b_video.p8v_textAt
            bne  _next
        _done
            rts

            ; the screen code of the PETSCII character in A (screencode())
        _screencode
            cmp  #$c1
            bcc  _belowC1
            cmp  #$db
            bcs  _high
            sec
            sbc  #$c0                   ; $c1-$da: letters
            rts
        _high
            and  #$7f                   ; $c0, $db-$ff
            rts
        _belowC1
            cmp  #$c0
            beq  _high
            cmp  #$7b
            bcs  _minus20               ; $7b-$bf
            cmp  #$61
            bcs  _small                 ; $61-$7a: letters
            cmp  #$60
            bcs  _minus20               ; $60
            cmp  #$40
            bcc  +                      ; below $40: as it is
            sbc  #$40                   ; $40-$5f (the carry is set)
        +   rts
        _small
            sbc  #$60                   ; (the carry is set)
            rts
        _minus20
            sec
            sbc  #$20
            rts
        }}
    }

    ubyte textAt                    ; caption(): the character

    ubyte[10] number
    ubyte[10] shownScore            ; the digits that score() drew last
    uword[5] decimalPlace = [1, 10, 100, 1000, 10000]
    long[9] scorePlaces = [100000000, 10000000, 1000000, 100000, 10000, 1000, 100, 10, 1]

    ; The last count digits of a number.
    sub digits(ubyte x, ubyte y, ubyte shade, uword value, ubyte count) {
        ubyte place = 5
        ubyte position = 0
        repeat 5 {
            place--
            uword divisor = decimalPlace[place]
            ubyte digit = '0'
            while value >= divisor {
                value -= divisor
                digit++
            }
            if place < count {
                number[position] = digit
                position++
            }
        }
        number[position] = 0
        caption(x, y, shade, &number)
    }

    ; The nine digits of a score.
    sub scoreDigits(ubyte x, ubyte y, ubyte shade, long value) {
        ubyte place
        for place in 0 to 8 {
            long divisor = scorePlaces[place]
            ubyte digit = '0'
            while value >= divisor {
                value -= divisor
                digit++
            }
            shownScore[place] = digit
        }
        shownScore[9] = 0
        caption(x, y, shade, &shownScore)
    }

    ; The score that scoreDigits() drew last, and this much more: the digits
    ; are counted up, which is far less work than dividing the new score,
    ; and only those that changed are drawn.
    sub scoreAdd(ubyte x, ubyte y, ubyte shade, uword more) {
        ubyte place = 5
        ubyte first = 8
        repeat 5 {
            place--
            uword divisor = decimalPlace[place]
            while more >= divisor {
                more -= divisor
                ubyte position = 8 - place
                repeat {
                    shownScore[position]++
                    if shownScore[position] <= '9' or position == 0 {
                        break
                    }
                    shownScore[position] = '0'
                    position--
                }
                if position < first {
                    first = position
                }
            }
        }
        caption(x + first, y, shade, &shownScore + first)
    }

    ; A sign of text is about to be drawn over the arena, in these columns
    ; and rows: what is there goes, the grid's lines too, until showGrid()
    ; shows the arena anew.
    sub sign(ubyte column, ubyte row, ubyte width, ubyte height) {
        ubyte x, y
        for y in row to row + height - 1 {
            for x in column to column + width - 1 {
                put(x, y, BLANK, 0)
            }
        }
    }

    ; ---------------------------------------------------------------- blasts
    ; As in the NES version: a blast is in its three by three cells for ten
    ; ticks, and the blasts themselves are kept.  It is a ball with round
    ; corners for six ticks, then sparks without the corners for four.

    sub clearBlasts() {
        ubyte i
        blastsLive = 0
        for i in 0 to BLASTS - 1 {
            blastLife[i] = 0
        }
    }

    ; A blast around a cell.
    sub stampBlast(ubyte x, ubyte y) {
        ubyte i
        for i in 0 to BLASTS - 1 {
            if blastLife[i] == 0 {
                blastX[i] = x
                blastY[i] = y
                blastLife[i] = 11       ; ten visible ticks, then one to clear
                blastsLive++
                return
            }
        }
        ; more blasts than can be shown: this one does not flash
    }

    ; Draw the blasts' cells, and count the blasts down when advance.
    sub drawBlasts(bool advance) {
        ubyte i
        if blastsLive == 0 {
            if advance {
                ticksInPicture = 0
            }
            return
        }
        if advance {
            ; once for every tick since the last picture
            while ticksInPicture != 0 {
                ticksInPicture--
                for i in 0 to BLASTS - 1 {
                    if blastLife[i] != 0 {
                        blastLife[i]--
                        if blastLife[i] == 0 {
                            blastsLive--
                            blastCells(i, &gone)
                        }
                    }
                }
            }
        }
        for i in 0 to BLASTS - 1 {
            ubyte left = blastLife[i]
            if left == 4 {
                blastCells(i, &thins)
            } else if left != 0 and left < 4 {
                blastCells(i, &sparks)
            }
        }
        for i in 0 to BLASTS - 1 {
            if blastLife[i] >= 5 {
                blastCells(i, &ball)
            }
        }
    }

    ; The cells of a blast, inside the arena, from a table of nine.
    sub blastCells(ubyte blast, uword table) {
        ubyte x, y
        ubyte middleX = blastX[blast]
        ubyte middleY = blastY[blast]
        for y in middleY - 1 to middleY + 1 {
            if y < 4 or y > 26 {
                continue
            }
            for x in middleX - 1 to middleX + 1 {
                if x < 1 or x > COLUMNS - 2 {
                    continue
                }
                ubyte code = @(table + (y + 1 - middleY) * 3 + (x + 1 - middleX))
                if code == EMPTY {
                    continue
                }
                if code == 0 {
                    empty(x, y)
                } else {
                    put(x, y, code, 8)
                }
            }
        }
    }
}
