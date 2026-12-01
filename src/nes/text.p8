; Text for the NES version, and the SNES's, which is built with this file:
; strings, numbers and tiles at a column and a row of a picture of 32 by 30
; tiles, through the video block (textAt, textOut, print, textArt, tint, flash).
;
; On the NES:
; A character has the colour of its two by two tiles (the PPU has no colour
; for a single tile): tint() chooses one of four for the tiles under a
; stretch of a row, which is that row and the one it is paired with (0 and
; 1, 2 and 3, ...), in columns that are paired the same way.  White is what
; nothing was chosen for.  The arena's tiles have their own colours in all
; four, but for their white.
;
; This block is in the main program and is called without a change of
; banks, so that a string in a bank can be handed to it.
%import video_platform

text {
    %option overlay_safe

    const ubyte WHITE = 0
    const ubyte BLUE = 1
    const ubyte YELLOW = 2
    const ubyte GREY = 3
    ; a tile of the arena in one of its colours: tile()
    const ubyte ART_WHITE = 0
    const ubyte ART_GREEN = 1
    const ubyte ART_ORANGE = 2

    ubyte[10] number
    ubyte[10] scoreDigits
    uword[5] decimalPlace = [1, 10, 100, 1000, 10000]
    long[9] scorePlaces = [100000000, 10000000, 1000000, 100000, 10000, 1000, 100, 10, 1]

    sub at(ubyte column, ubyte row, str message) {
        video.textAt(column, row)
        video.print(message)
    }

    ; The string, and spaces after it up to a width: what was there is gone.
    sub line(ubyte column, ubyte row, str message, ubyte width) {
        video.textAt(column, row)
        video.print(message)
        ubyte length = 0
        while @(message + length) != 0 {
            length++
        }
        while length < width {
            video.textOut(' ')
            length++
        }
    }

    sub glyph(ubyte column, ubyte row, ubyte character) {
        video.textAt(column, row)
        video.textOut(character)
    }

    ; The last count digits of a number.
    sub digits(ubyte column, ubyte row, uword value, ubyte count) {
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
        video.textAt(column, row)
        video.print(&number)
    }

    ; The nine digits of a score.
    sub score(ubyte column, ubyte row, long value) {
        ubyte place
        for place in 0 to 8 {
            long divisor = scorePlaces[place]
            ubyte digit = '0'
            while value >= divisor {
                value -= divisor
                digit++
            }
            scoreDigits[place] = digit
        }
        scoreDigits[9] = 0
        video.textAt(column, row)
        video.print(&scoreDigits)
    }

    ; The score that score() drew last, and this much more: the digits are
    ; counted up, which is far less work than dividing the new score, and
    ; only those that changed are drawn.
    sub scoreAdd(ubyte column, ubyte row, uword more) {
        ubyte place = 5
        ubyte first = 8
        repeat 5 {
            place--
            uword divisor = decimalPlace[place]
            while more >= divisor {
                more -= divisor
                ubyte position = 8 - place
                repeat {
                    scoreDigits[position]++
                    if scoreDigits[position] <= '9' or position == 0 {
                        break
                    }
                    scoreDigits[position] = '0'
                    position--
                }
                if position < first {
                    first = position
                }
            }
        }
        video.textAt(column + first, row)
        video.print(&scoreDigits + first)
    }

    ; One of the arena's tiles (video.SHIP ...) in one of its colours.
    sub tile(ubyte column, ubyte row, ubyte picture, ubyte colour) {
        video.textAt(column, row)
        video.textArt(picture, colour)
    }

    ; The colour of the text in width columns from a column, in a row and
    ; the row that is paired with it.
    sub tint(ubyte column, ubyte row, ubyte width, ubyte colour) {
        video.tint(column, row, width, colour)
    }

    ; The grey text is yellow (bright) or a dim yellow from now on, until
    ; the next page: for a line that flashes.
    sub flash(bool bright) {
        video.flash(bright)
    }
}
