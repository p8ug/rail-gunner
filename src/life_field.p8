%import video_platform

; Finite, packed Life board in screen coordinates. Columns 0 and 39 and
; rows 3 and 25 are zero padding around playable columns 1–38, rows 4–24.
; (On a machine with 30 columns: 0 and 29 around 1–28.  The opening patterns
; of the right half and of the middle are that much further left there.)
lifeField {
    %option overlay_data
    const ubyte TOP = 4
    const ubyte BOTTOM = 24
    const ubyte COLUMNS = video.COLUMNS
    const ubyte STRIDE = (COLUMNS + 7) / 8
    const ubyte SIZE = 23 * STRIDE
    const ubyte NARROWER = 40 - COLUMNS     ; than the 40 columns the patterns were placed in
    const ubyte CENTER = NARROWER / 2
    const ubyte WARNING_FRAMES = 8
    bool highLife
    uword population
    ubyte generation
    ubyte openingWait, warning
    ubyte[SIZE] board
    ubyte[SIZE] nextBoard
    bool[25] rowReady
    ubyte[8] masks = [1, 2, 4, 8, 16, 32, 64, 128]
    ; Each byte encodes an (x,y) offset, x in the low nibble.
    ubyte[3] blinker = [$10,$11,$12]
    ubyte[5] glider = [$01,$12,$20,$21,$22]
    ubyte[6] beacon = [$00,$01,$10,$23,$32,$33]
    ubyte[12] replicator = [$02,$03,$04,$11,$14,$20,$24,$30,$33,$40,$41,$42]

    sub offset(ubyte x, ubyte y) -> ubyte {
        return (y - 3) * STRIDE + (x >> 3)
    }

    sub occupied(ubyte x, ubyte y) -> bool {
        return y >= TOP and y <= BOTTOM and board[offset(x, y)] & masks[x & 7] != 0
    }

    sub paint(ubyte x, ubyte y) {
        video.cell(x, y, video.CELL, 13)
    }

    ; (the shape is a pointer, not a uword: an address is not 16 bits on every machine)
    sub seed(ubyte x, ubyte y, ubyte count, ^^ubyte shape, bool mirrorX, bool mirrorY) {
        ubyte i
        for i in 0 to count-1 {
            ubyte col = shape[i] & 15
            ubyte row = shape[i] >> 4
            if mirrorX {
                col = 2 - col
            }
            if mirrorY {
                row = 2 - row
            }
            col += x
            row += y
            ; (two patterns may share a cell where the board is narrow)
            if board[offset(col, row)] & masks[col & 7] == 0 {
                board[offset(col, row)] |= masks[col & 7]
                population++
            }
        }
    }

    sub reset(uword wave, ubyte waveSeed, bool useHighLife) {
        ubyte i
        for i in 0 to SIZE-1 {
            board[i] = 0
            nextBoard[i] = 0
        }
        highLife = useHighLife
        population = 0
        generation = 0
        openingWait = 42
        warning = 0
        invalidateAll()

        bool mirror = waveSeed & 1 != 0
        ubyte shift = (waveSeed >> 1) & 3
        ubyte lower = 7 + shift
        ubyte upper = 29 - NARROWER - shift
        if mirror {
            lower = 30 - NARROWER - shift
            upper = 8 + shift
        }
        seed(upper, 6, len(blinker), &blinker, false, false)
        ; Start on the third-lowest row and head inward.
        seed(lower, 22, len(glider), &glider, mirror, true)
        if wave >= 6 {
            seed(upper, 16, len(beacon), &beacon, false, false)
            seed(3 + shift, 5, len(glider), &glider, false, false)
            if mirror {
                ; Keep the opening oscillator and upper glider apart.
                seed(31 - NARROWER, 8, len(blinker), &blinker, false, false)
            }
        }
        if wave >= 12 {
            if highLife {
                ; Leave the central diagonal clear through its first split.
                seed(17 - CENTER, 10, len(replicator), &replicator, false, false)
            } else {
                seed(19 - CENTER, 8, len(glider), &glider, true, false)
                seed(18 - CENTER, 18, len(beacon), &beacon, false, false)
            }
        }
        if wave >= 18 {
            seed(34 - NARROWER, 22, len(blinker), &blinker, false, false)
        }
    }

    sub invalidateAll() {
        ubyte y
        for y in TOP to BOTTOM {
            rowReady[y] = false
        }
    }

    sub remove(ubyte x, ubyte y) {
        board[offset(x, y)] &= ~masks[x & 7]
        population--
        video.background(x, y)
        rowReady[y] = false
        if y > TOP {
            rowReady[y - 1] = false
        }
        if y < BOTTOM {
            rowReady[y + 1] = false
        }
        warning = 0
    }

    sub incoming(ubyte x, ubyte y) -> bool {
        return warning != 0 and y >= TOP and y <= BOTTOM and nextBoard[offset(x, y)] & masks[x & 7] != 0
    }

    sub drawOpening() {
        ubyte x, y
        for y in TOP to BOTTOM {
            for x in 1 to COLUMNS - 2 {
                if occupied(x, y) {
                    paint(x, y)
                }
            }
        }
    }

    ; Sum three adjacent column totals. The center column includes the
    ; cell itself, so live cells survive on a total of three or four.
    sub countColumn(ubyte index, ubyte mask) -> ubyte {
        ubyte total = 0
        if board[index - STRIDE] & mask != 0 {
            total++
        }
        if board[index] & mask != 0 {
            total++
        }
        if board[index + STRIDE] & mask != 0 {
            total++
        }
        return total
    }

    sub calculateRow(ubyte y) {
        ubyte base = offset(0, y)
        ubyte colByte
        for colByte in 0 to STRIDE-1 {
            nextBoard[base + colByte] = 0
        }
        ubyte leftTotal = 0
        ubyte centerTotal = countColumn(base, 2)
        ubyte x
        for x in 1 to COLUMNS - 2 {
            ubyte rightTotal = countColumn(base + ((x + 1) >> 3), masks[(x + 1) & 7])
            ubyte total = leftTotal + centerTotal + rightTotal
            ubyte index = base + (x >> 3)
            ubyte mask = masks[x & 7]
            bool live = board[index] & mask != 0
            if total == 3 or (live and total == 4) or (highLife and not live and total == 6) {
                nextBoard[index] |= mask
            }
            leftTotal = centerTotal
            centerTotal = rightTotal
        }
        rowReady[y] = true
    }

    sub applyGeneration() {
        ubyte y, colByte, bit
        ubyte index = STRIDE
        for y in TOP to BOTTOM {
            for colByte in 0 to STRIDE-1 {
                ubyte changed = board[index] ^ nextBoard[index]
                if changed != 0 {
                    board[index] = nextBoard[index]
                    bit = 0
                    while changed != 0 {
                        if changed & 1 != 0 {
                            ubyte x = colByte * 8 + bit
                            if board[index] & masks[bit] != 0 {
                                population++
                                paint(x, y)
                            } else {
                                population--
                                video.background(x, y)
                            }
                        }
                        changed >>= 1
                        bit++
                    }
                }
                index++
            }
        }
        generation++
        invalidateAll()
    }

    sub tick() {
        if openingWait != 0 {
            openingWait--
            return
        }
        if warning != 0 {
            warning--
            if warning == 0 {
                applyGeneration()
            }
            return
        }
        ubyte y
        for y in TOP to BOTTOM {
            if not rowReady[y] {
                calculateRow(y)
                return
            }
        }
        warning = WARNING_FRAMES
    }
}
