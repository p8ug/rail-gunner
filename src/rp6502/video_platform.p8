; Rail Gunner video for the Picocomputer 6502: the arena, and how text gets to
; the screen (the pages and the HUD themselves are
; src/rp6502/screens_platform.p8).
;
; The picture is 40 by 30 cells of 8 by 8 pixels, the X16's, on a canvas of
; 320 by 240: three planes of cells (rp6502_vga.chars, two bytes a cell: a
; glyph, and its colour in the low four bits over its background's in the
; high four, as the X16's text has them), back to front:
;
; - Plane 0 is the X16 version's grid of lines under the arena, drawn by
;   showGrid() and emptied by blackout() and sign().  Its palette is its own:
;   1 is the grid's colour, 2 white (a blast's middle, below).
; - Plane 1 is the game's tiles (128 to 165, the X16's numbers), from the
;   program's own font.
; - Plane 2 is text, in the machine's own font (its code page's ASCII is the
;   game's).
;
; Planes 1 and 2 have the X16's sixteen colours; colour 0 is transparent, so
; an empty cell (glyph 0, colour 0) shows what is behind it, and where there
; is nothing the canvas is black.  A cell has a tile or a character: writing
; one empties the other's plane there.
;
; The cells of planes 1 and 2 are kept in RAM (`tiles` and `texts`, rows of
; 80 bytes), and of each row of each plane the columns from the first that
; changed to the last are noted.  present(), after the wait for the frame,
; writes those to XRAM, so a tick that erases what moves and draws it again
; is not seen half done, nor a page while it is drawn.  The drones are not
; erased and drawn in every tick: drawDrones() writes only those that changed
; (video.DRAWS_DRONES), as on the MEGA65.  Plane 0 changes seldom and is
; written at once.
;
; A blast's middle is white and orange, and a glyph has one colour: the white
; of it (BLAST_LIT) goes into plane 0 for the blast's first ticks, in place of
; the grid's cell there, and the orange over it in plane 1.
;
; The 6502's routines of the game (src/6502/game_hot.p8) erase a cell by
; jumping to background() with its column in A and its row in Y: X and Y
; are kept.

%import syslib
%import rp6502_vga
%import rp6502_xram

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
    const ubyte BLAST_LIT = 159         ; what of a blast's middle is lit (plane 0, white)
    const ubyte BLAST_MIDDLE = 160      ; a blast's own tiles: 160 to 165 (the middle's orange)
    const ubyte LAST_TILE = 165
    const ubyte BORDER_COLOR = 2
    const ubyte COLUMNS = 40            ; the grid's width, which is the arena's
    const bool DRAWS_DRONES = true      ; drawDrones() draws the drones, and only those that changed
    const bool SHOTS_ARE_SPRITES = false    ; the pulses and the bolts are cells of the grid
    const bool HALF_PICTURES = false       ; a picture every tick (the C64 draws one every other tick)

    const ubyte TOP = 3                 ; the rows of the grid that are cells: 3 to 27
    const ubyte ROWS = 25
    const ubyte PICTURE_ROWS = 30
    const ubyte BLASTS = 36             ; one for every drone
    const ubyte EMPTY = $ff             ; in a blast's table: a cell that is left as it is
    const ubyte NONE = 255
    const ubyte ORANGE = 8              ; a blast's colour
    const ubyte GRID_SHADE = 1          ; plane 0's colours
    const ubyte LIT_SHADE = 2

    ; in XRAM
    const uword PLANE0 = $0000          ; the grid: 30 rows of 80 bytes
    const uword PLANE1 = $0960          ; the tiles
    const uword PLANE2 = $12c0          ; the text
    const uword FONT = $2000            ; the tiles' 256 glyphs, a row of all of them at a time
    const uword PALETTE = $2800         ; planes 1 and 2: the X16's colours
    const uword GRID_PALETTE = $2820    ; plane 0
    const uword CONFIG0 = $ff00         ; the planes' configurations, 16 bytes each
    const uword CONFIG1 = $ff10
    const uword CONFIG2 = $ff20

    bool buffering                      ; set by the game for a tick; not needed here
    ubyte lastFrame
    uword tiles                         ; plane 1's cells, as XRAM is to have them
    uword texts                         ; plane 2's
    uword[PICTURE_ROWS] rowAt           ; where a row begins in both, and in XRAM's planes
    ; what of a row changed and is not sent yet: its first and its last column,
    ; plane 1's rows and then plane 2's.  A row without changes has NONE as its
    ; first and 0 as its last.
    ubyte[PICTURE_ROWS * 2] rowFirst
    ubyte[PICTURE_ROWS * 2] rowLast
    ubyte[80] line                      ; a row of plane 0, as it is made
    ; the drones as drawDrones() drew them last: a slot's cell, and what it put
    ; there (a tile and its shade), tile 0 for a slot that is not drawn
    ubyte[36] droneX
    ubyte[36] droneY
    ubyte[36] droneTile
    ubyte[36] droneShade
    ; a drone that is not a train: its tile and shade by its kind
    ubyte[4] kindTile = [TRAIN, PATROL, ARMORED, SHARD]
    ubyte[4] kindShade = [2, 8, 2, 15]
    ubyte[BLASTS] blastX
    ubyte[BLASTS] blastY
    ubyte[BLASTS] blastLife             ; ticks left of its flash; 0 is a free place
    ubyte blastsLive                    ; how many of them flash: mostly none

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
    ; A blast's own glyphs, 159 to 165: what of its middle is lit, and what of
    ; that is orange and not white, a cloud for its sides, and its four
    ; corners, round.
    ubyte[56] blastArt = [
        $3c,$7e,$ff,$ff,$ff,$ff,$7e,$3c,
        $3c,$7e,$e7,$c3,$c3,$e7,$7e,$3c,
        $6e,$fb,$df,$7f,$fe,$fb,$df,$76,
        $00,$07,$1f,$3d,$3f,$77,$7f,$7f,
        $00,$e0,$f8,$bc,$fc,$ee,$fe,$fe,
        $7f,$7f,$77,$3f,$3d,$1f,$07,$00,
        $fe,$fe,$ee,$fc,$bc,$f8,$e0,$00
    ]
    ; The X16's sixteen colours (its colour 5 as the X16 version sets it),
    ; red, green and blue.  Colour 0 is not among them: it is transparent.
    ubyte[48] shades = [
        $00,$00,$00,  $ff,$ff,$ff,  $88,$00,$00,  $aa,$ff,$ee,
        $cc,$44,$cc,  $cc,$cc,$66,  $00,$00,$aa,  $ee,$ee,$77,
        $dd,$88,$55,  $66,$44,$00,  $ff,$77,$77,  $33,$33,$33,
        $77,$77,$77,  $aa,$ff,$66,  $00,$88,$ff,  $bb,$bb,$bb
    ]
    ; What is in a blast's nine cells, row by row: a tile, 0 for an empty
    ; cell, or EMPTY.
    ubyte[9] ball = [162, 161, 163,  161, 160, 161,  164, 161, 165]
    ubyte[9] thins = [0, 152, 0,  152, 151, 152,  0, 152, 0]        ; the tick in which the corners go
    ubyte[9] sparks = [EMPTY, 152, EMPTY,  152, 151, 152,  EMPTY, 152, EMPTY]
    ubyte[9] gone = [0, 0, 0,  0, 0, 0,  0, 0, 0]

    sub init() {
        ubyte code, r
        tiles = memory("tiles", 2400, 0)
        texts = memory("texts", 2400, 0)
        for r in 0 to PICTURE_ROWS - 1 {
            rowAt[r] = (r as uword) * 80
        }
        void rp6502_vga.canvas(rp6502_vga.CANVAS_320X240)
        rp6502_xram.fill(PLANE0, 0, 3 * 2400)
        rp6502_xram.fill(FONT, 0, 2048)
        for code in 128 to LAST_TILE {
            if code == 158 {
                continue
            }
            rp6502_vga.font_glyph(FONT, code, tileRows(code), 8)
        }
        rp6502_vga.palette_set(PALETTE, 0, 0)
        for code in 1 to 15 {
            rp6502_vga.palette_set(PALETTE, code, rp6502_vga.color(shades[code * 3], shades[code * 3 + 1], shades[code * 3 + 2]))
        }
        rp6502_vga.palette_set(GRID_PALETTE, 0, 0)
        rp6502_vga.palette_set(GRID_PALETTE, GRID_SHADE, rp6502_vga.color($7a, $7a, $3d))      ; the X16's grid colour at 60%
        rp6502_vga.palette_set(GRID_PALETTE, LIT_SHADE, rp6502_vga.color($ff, $ff, $ff))
        rp6502_vga.chars_config(CONFIG0, COLUMNS, PICTURE_ROWS, PLANE0, GRID_PALETTE, FONT)
        rp6502_vga.chars_config(CONFIG1, COLUMNS, PICTURE_ROWS, PLANE1, PALETTE, FONT)
        rp6502_vga.chars_config(CONFIG2, COLUMNS, PICTURE_ROWS, PLANE2, PALETTE, rp6502_vga.BUILTIN)
        void rp6502_vga.chars(rp6502_vga.BPP4, CONFIG0, 0, 0, 0)
        void rp6502_vga.chars(rp6502_vga.BPP4, CONFIG1, 1, 0, 0)
        void rp6502_vga.chars(rp6502_vga.BPP4, CONFIG2, 2, 0, 0)
        clearBlasts()
        lastFrame = rp6502.ria_vsync
        blackout()
        sendRows()
    }

    ; Where a glyph's picture is: 8 rows top to bottom, a bit for a pixel.
    sub tileRows(ubyte code) -> uword {
        if code < 158 {
            return &art + ((code - 128) as uword) * 8
        }
        return &blastArt + (code - 159) * 8
    }

    sub close() {
    }

    sub setup() {
    }

    ; ---------------------------------------------------------------- cells

    ; Write a cell of plane 1 (tiles) or 2 (texts, text true), and note it for
    ; present(): a cell that is put as it already is costs nothing.
    sub put(bool text, ubyte x, ubyte y, ubyte code, ubyte shade) {
        uword at = rowAt[y] + (x << 1)
        ubyte slot = y
        if text {
            at += texts
            slot += PICTURE_ROWS
        } else {
            at += tiles
        }
        if @(at) == code and @(at + 1) == shade {
            return
        }
        @(at) = code
        @(at + 1) = shade
        if x < rowFirst[slot] {
            rowFirst[slot] = x
        }
        if x > rowLast[slot] {
            rowLast[slot] = x
        }
    }

    ; A cell of plane 0, at once.
    sub putGrid(ubyte x, ubyte y, ubyte code, ubyte shade) {
        uword at = PLANE0 + rowAt[y] + (x << 1)
        rp6502_xram.poke8(at, code)
        rp6502_xram.poke8(at + 1, shade)
    }

    ; What changed of the rows of planes 1 and 2, to XRAM: of each row the
    ; cells from the first that changed to the last.
    sub sendRows() {
        ubyte slot, first
        for slot in 0 to PICTURE_ROWS * 2 - 1 {
            first = rowFirst[slot]
            if first != NONE {
                uword at = (first as uword) << 1
                uword count = ((rowLast[slot] - first + 1) as uword) << 1
                if slot < PICTURE_ROWS {
                    at += rowAt[slot]
                    rp6502_xram.write(PLANE1 + at, tiles + at, count)
                } else {
                    at += rowAt[slot - PICTURE_ROWS]
                    rp6502_xram.write(PLANE2 + at, texts + at, count)
                }
                rowFirst[slot] = NONE
                rowLast[slot] = 0
            }
        }
    }

    ; ---------------------------------------------------------------- pages

    ; A black page, from the next present() on.
    sub blackout() {
        ubyte i
        sys.memset(tiles, 2400, 0)
        sys.memset(texts, 2400, 0)
        for i in 0 to PICTURE_ROWS * 2 - 1 {
            rowFirst[i] = 0
            rowLast[i] = COLUMNS - 1
        }
        for i in 0 to 35 {
            droneTile[i] = 0
        }
        rp6502_xram.fill(PLANE0, 0, 2400)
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

    ; The arena that the game drew, in view, with the X16's grid of lines
    ; under it in plane 0: a cell of the grid in columns 1 to 38 of rows 4 to
    ; 26, its right edge in column 39, its bottom edge in row 27.
    sub showGrid() {
        ubyte x, y
        for y in 4 to 27 {
            line[0] = 0
            line[1] = 0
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
                line[x * 2] = tile
                line[x * 2 + 1] = GRID_SHADE
            }
            rp6502_xram.write(PLANE0 + rowAt[y], &line, 80)
        }
        sendRows()
    }

    sub flushCells() {
    }

    ; After vsync(): what changed is sent.
    sub present() {
        sendRows()
    }

    ; Wait for the next frame: the one after the last that was waited for.
    sub vsync() {
        while rp6502.ria_vsync == lastFrame {
        }
        lastFrame = rp6502.ria_vsync
    }

    sub enemyTile(ubyte role) -> ubyte {
        if role == 3 {
            return SHARD
        }
        return TRAIN + role
    }

    ; The drones, from the game's variables.  The game erases everything
    ; else that moves in every tick and draws it again; a drone mostly
    ; stays where it is for some ticks, so a drone's cell is written only
    ; when what should be there is not: it moved, it changed, or something
    ; that was drawn over it was erased.
    ;
    ; First the cells that drones left (they moved, or are gone) are erased
    ; as the game's eraser would, unless something else is there by now;
    ; then every drone is drawn where its cell does not show it.  In that
    ; order a drone is seen whatever left its cell: one like it that shared
    ; the cell and moved on, or a train's segment whose cell the next one
    ; moves into.
    sub drawDrones() {
        ubyte i, x, y, shade, tile
        uword at
        for i in 0 to 35 {
            tile = droneTile[i]
            if tile != 0 {
                if i >= game.droneLimit or game.hp[i] == 0 or game.ex[i] != droneX[i] or game.ey[i] != droneY[i] {
                    droneTile[i] = 0
                    at = tiles + rowAt[droneY[i]] + (droneX[i] << 1)
                    if @(at) == tile and @(at + 1) == droneShade[i] {
                        hot.restoreCell(droneX[i], droneY[i])
                    }
                }
            }
        }
        i = 0
        while i < game.droneLimit {
            y = game.ey[i]
            if game.hp[i] != 0 and y >= TOP and y < TOP + ROWS {
                ubyte kind = game.kind[i]
                if kind == game.TRAIN {
                    tile = TRAIN
                    shade = 3
                    if game.hasLeader[i] {
                        shade = 4
                    }
                    if game.volatileDrone[i] {
                        shade = 8
                    }
                    if game.mode == 0 and ((game.phase + i) & 8) != 0 {
                        tile = TRAIN_FLAP
                    }
                } else {
                    tile = kindTile[kind]
                    shade = kindShade[kind]
                    if game.volatileDrone[i] {
                        shade = 8
                    }
                }
                x = game.ex[i]
                droneX[i] = x
                droneY[i] = y
                droneTile[i] = tile
                droneShade[i] = shade
                put(false, x, y, tile, shade)
            }
            i++
        }
    }

    sub drawShots() {
    }

    ; ---------------------------------------------------------------- the arena

    ; Put a tile in a shade (a colour of the X16 version) in a cell.  A tile
    ; below 128 is a character of the X16's text: the empty cell here.
    sub cell(ubyte x, ubyte y, ubyte tile, ubyte shade) {
        if y < TOP or y >= TOP + ROWS {
            return
        }
        if tile < 128 {
            put(false, x, y, 0, 0)
        } else {
            put(false, x, y, tile, shade & 15)
        }
    }

    ; Erase a cell: for the 6502's routines, which keep X and Y.
    asmsub background(ubyte x @A, ubyte y @Y) clobbers(A) {
        %asm {{
            sta  p8v_eraseX
            sty  p8v_eraseY
            txa
            pha
            tya
            pha
            jsr  p8s_erase
            pla
            tay
            pla
            tax
            rts
        }}
    }

    ubyte eraseX, eraseY

    sub erase() {
        if eraseY >= TOP and eraseY < TOP + ROWS {
            put(false, eraseX, eraseY, 0, 0)
        }
    }

    ; ---------------------------------------------------------------- text
    ; Text is drawn into plane 2's cells, at a column and a row of the
    ; picture's 40 by 30, in a shade, and is seen at the next present().

    ; A tile or a character in a shade: for a page, where cell() is for the
    ; arena.
    sub glyph(ubyte x, ubyte y, ubyte tile, ubyte shade) {
        if tile >= 128 and tile <= LAST_TILE {
            put(false, x, y, tile, shade)
            put(true, x, y, 0, 0)
        } else {
            put(true, x, y, tile, shade)
            put(false, x, y, 0, 0)
        }
    }

    sub caption(ubyte x, ubyte y, ubyte shade, str message) {
        ubyte i = 0
        while message[i] != 0 {
            put(true, x + i, y, message[i], shade)
            put(false, x + i, y, 0, 0)
            i++
        }
    }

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
            rp6502_xram.fill(PLANE0 + rowAt[y] + (column << 1), 0, (width as uword) << 1)
            for x in column to column + width - 1 {
                put(false, x, y, 0, 0)
                put(true, x, y, 0, 0)
            }
        }
    }

    ; ---------------------------------------------------------------- blasts
    ; As in the NES version: a blast is in its three by three cells for ten
    ; ticks, and the blasts themselves are kept.  It is a ball with a white
    ; middle and round corners for six ticks, then sparks without the
    ; corners for four.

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
            return
        }
        if advance {
            ; the blasts that are over leave empty cells; one that still
            ; lasts draws over them again below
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
        ; the blasts that thin out first, the new ones over them: where two
        ; meet, the ball is what is seen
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

    ; The cells of a blast, inside the arena, from a table of nine.  The
    ; middle's white is in plane 0 while the ball lasts; the grid's cell is
    ; there again afterwards.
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
                ubyte code = table[(y + 1 - middleY) * 3 + (x + 1 - middleX)]
                if code == EMPTY {
                    continue
                }
                if x == middleX and y == middleY {
                    if code == BLAST_MIDDLE {
                        putGrid(x, y, BLAST_LIT, LIT_SHADE)
                    } else {
                        putGrid(x, y, GRID_CELL, GRID_SHADE)
                    }
                }
                if code == 0 {
                    put(false, x, y, 0, 0)
                } else {
                    put(false, x, y, code, ORANGE)
                }
            }
        }
    }
}
