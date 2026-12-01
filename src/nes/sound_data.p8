; Rail Gunner's sound data for the NES: made by tools/nes/make_sound.py from
; "Punch Your Way Through" by northivanastan (CC0 1.0) and from the X16
; version's sound effects.  src/nes/audio_platform.p8 plays it.

sounddata {
    %option force_output, overlay_safe

    const ubyte BARS = 52                ; the song's length; a bar is 16 steps
    const ubyte PATTERNS = 43
    const ubyte MENU = 0
    const ubyte DRY = 1
    const ubyte PICKUP = 2
    const ubyte SHOT = 3
    const ubyte HIT = 4
    const ubyte BLAST = 5
    const ubyte WARN = 6
    const ubyte LAUNCH = 7
    const ubyte DOWN = 8
    const ubyte START = 9
    const ubyte WAVE_LOW = 10
    const ubyte WAVE_HIGH = 11

    %asm {{
; a square wave's period for a note, from MIDI note 33 up
periodLo
            .byte 241,127,19,173,77,243,157,76,0,184,116,52,248,191,137,86
            .byte 38,249,206,166,128,92,58,26,251,223,196,171,147,124,103,82
            .byte 63,45,28,12,253,239,225,213,201,189,179,169,159,150,142,134
            .byte 126,119,112,106,100,94,89,84,79,75,70,66
periodHi
            .byte 7,7,7,6,6,5,5,5,5,4,4,4,3,3,3,3
            .byte 3,2,2,2,2,2,2,2,1,1,1,1,1,1,1,1
            .byte 1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0
            .byte 0,0,0,0,0,0,0,0,0,0,0,0
; for each voice (riff, lead, bass, drums) the pattern of each bar
order
            .byte 0,0,0,0,0,0,0,0,1,1,1,1,0,0,0,0
            .byte 1,1,1,1,2,3,4,5,2,3,6,5,0,0,0,0
            .byte 1,1,1,1,0,0,0,0,1,1,1,1,2,3,4,5
            .byte 2,3,6,5
            .byte 7,8,7,8,9,10,9,10,11,12,11,12,9,10,9,10
            .byte 11,12,11,13,14,15,16,17,18,19,20,21,22,10,22,10
            .byte 23,24,23,24,22,10,22,10,23,24,23,25,14,15,16,17
            .byte 18,19,20,17
            .byte 8,8,8,8,26,27,26,28,29,30,29,30,26,27,26,27
            .byte 29,30,29,30,31,32,33,34,35,36,37,38,26,27,26,27
            .byte 29,30,29,30,26,27,26,27,29,30,29,30,31,32,33,34
            .byte 35,36,37,8
            .byte 39,39,39,40,41,42,41,42,41,42,41,42,41,42,41,42
            .byte 41,42,41,42,41,42,41,42,41,42,41,42,41,42,41,42
            .byte 41,42,41,42,41,42,41,42,41,42,41,42,41,42,41,42
            .byte 41,42,41,39
; a pattern: for each of its 16 steps 0 (nothing begins), 1 (the note ends) or a
; note + 2; for the drums 2 is the kick and 3 the snare
patterns
            .byte 9,0,0,11,0,0,12,0,0,14,0,0,16,0,18,0
            .byte 14,0,0,16,0,0,17,0,0,19,0,0,21,0,23,0
            .byte 9,0,0,16,0,0,21,0,0,0,9,0,16,0,21,0
            .byte 12,0,0,19,0,0,24,0,0,0,12,0,19,0,24,0
            .byte 2,0,0,9,0,0,14,0,0,0,2,0,9,0,14,0
            .byte 5,0,0,12,0,0,17,0,0,0,7,0,14,0,19,0
            .byte 4,0,0,9,0,0,14,0,0,0,2,0,9,0,14,0
            .byte 33,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
            .byte 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
            .byte 33,0,31,0,33,0,40,0,0,0,38,0,36,0,33,0
            .byte 43,0,42,0,40,0,43,0,42,0,40,0,36,0,40,0
            .byte 38,0,36,0,38,0,45,0,0,0,43,0,41,0,38,0
            .byte 48,0,47,0,45,0,48,0,47,0,45,0,41,0,45,0
            .byte 48,0,47,0,45,0,48,0,47,0,45,0,43,0,44,0
            .byte 45,0,0,45,0,0,43,0,0,40,0,0,36,0,33,0
            .byte 45,0,0,45,0,0,48,0,0,45,0,0,48,0,45,0
            .byte 48,0,0,45,0,0,45,0,0,43,0,0,41,0,43,0
            .byte 41,0,0,41,0,0,41,0,0,0,40,0,38,0,36,0
            .byte 33,0,0,33,0,0,31,0,0,33,0,0,36,0,33,0
            .byte 36,0,0,36,0,0,38,0,0,36,0,0,33,0,36,0
            .byte 38,0,0,38,0,0,36,0,0,33,0,0,38,0,36,0
            .byte 41,0,0,41,0,0,41,0,0,0,40,0,38,0,40,0
            .byte 45,0,43,0,45,0,48,0,0,0,45,0,43,0,45,0
            .byte 42,0,40,0,42,0,48,0,0,0,47,0,45,0,42,0
            .byte 48,0,47,0,45,0,48,0,47,0,45,0,42,0,45,0
            .byte 48,0,47,0,45,0,48,0,47,0,45,0,42,0,44,0
            .byte 21,0,0,21,0,0,33,0,0,0,21,0,21,0,33,0
            .byte 31,0,30,0,28,0,24,0,31,0,30,0,28,0,30,0
            .byte 31,0,30,0,28,0,24,0,31,0,30,0,28,0,24,0
            .byte 26,0,0,26,0,0,38,0,0,0,26,0,26,0,38,0
            .byte 36,0,35,0,33,0,29,0,36,0,35,0,33,0,35,0
            .byte 21,0,0,28,0,0,33,0,0,0,21,0,28,0,33,0
            .byte 24,0,0,31,0,0,36,0,0,0,24,0,31,0,36,0
            .byte 14,0,0,21,0,0,26,0,0,0,14,0,21,0,26,0
            .byte 17,0,0,24,0,0,29,0,0,0,19,0,26,0,31,0
            .byte 21,0,0,21,0,0,33,0,0,0,31,0,33,0,36,0
            .byte 24,0,0,24,0,0,36,0,0,0,33,0,36,0,38,0
            .byte 26,0,0,26,0,0,38,0,0,0,33,0,36,0,38,0
            .byte 29,0,0,29,0,0,17,0,0,0,28,0,29,0,31,0
            .byte 2,0,0,0,2,0,0,0,2,0,0,0,2,0,0,0
            .byte 2,0,0,0,2,0,0,0,2,0,0,0,3,0,3,3
            .byte 2,0,0,0,3,0,0,0,2,0,0,0,3,0,0,0
            .byte 2,0,0,0,3,0,0,0,2,0,0,0,3,0,3,3
patternLo  .for n := 0, n < p8c_PATTERNS, n += 1
               .byte <(patterns + n * 16)
           .endfor
patternHi  .for n := 0, n < p8c_PATTERNS, n += 1
               .byte >(patterns + n * 16)
           .endfor
; an effect: how many frames, what it is not cut off by (bit 7: it has noise),
; and where its frames are.  A frame is the square wave's period (low, high),
; its volume, and the noise's period * 16 + its volume.
effectFrames
            .byte 5,5,6,3,3,14,8,9,18,9,12,12
effectRank
            .byte 2,130,3,1,130,132,3,131,133,5,132,132
effectLo
            .byte <effect0,<effect1,<effect2,<effect3,<effect4,<effect5,<effect6,<effect7,<effect8,<effect9,<effect10,<effect11
effectHi
            .byte >effect0,>effect1,>effect2,>effect3,>effect4,>effect5,>effect6,>effect7,>effect8,>effect9,>effect10,>effect11
effect0                                 ; MENU
            .byte 11,1,8,0
            .byte 16,1,7,0
            .byte 35,1,6,0
            .byte 56,1,5,0
            .byte 80,1,5,0
effect1                                 ; DRY
            .byte 84,0,6,150
            .byte 125,0,4,164
            .byte 0,0,0,0
            .byte 167,0,4,164
            .byte 226,0,2,178
effect2                                 ; PICKUP
            .byte 159,0,6,0
            .byte 112,0,5,0
            .byte 84,0,5,0
            .byte 74,0,4,0
            .byte 74,0,3,0
            .byte 74,0,1,0
effect3                                 ; SHOT
            .byte 64,0,5,0
            .byte 167,0,4,0
            .byte 37,1,2,0
effect4                                 ; HIT
            .byte 160,1,7,134
            .byte 185,2,5,0
            .byte 47,4,3,0
effect5                                 ; BLAST
            .byte 80,1,10,121
            .byte 80,1,10,121
            .byte 113,2,8,117
            .byte 113,2,8,117
            .byte 67,3,6,148
            .byte 67,3,6,148
            .byte 200,3,5,0
            .byte 200,3,5,0
            .byte 155,3,4,0
            .byte 155,3,4,0
            .byte 84,5,2,0
            .byte 84,5,2,0
            .byte 229,6,2,0
            .byte 229,6,2,0
effect6                                 ; WARN
            .byte 253,0,7,0
            .byte 52,1,6,0
            .byte 186,0,5,0
            .byte 0,0,0,0
            .byte 215,0,6,0
            .byte 18,1,5,0
            .byte 178,1,3,0
            .byte 147,2,2,0
effect7                                 ; LAUNCH
            .byte 76,2,9,88
            .byte 84,1,8,104
            .byte 217,0,7,119
            .byte 177,0,6,102
            .byte 208,0,5,117
            .byte 66,1,4,132
            .byte 191,1,3,131
            .byte 64,2,2,146
            .byte 1,3,1,161
effect8                                 ; DOWN
            .byte 169,0,10,106
            .byte 237,0,9,121
            .byte 80,1,9,104
            .byte 241,0,7,135
            .byte 227,1,7,119
            .byte 149,1,8,150
            .byte 88,2,6,133
            .byte 1,3,5,148
            .byte 113,2,6,164
            .byte 169,3,5,164
            .byte 232,3,4,179
            .byte 226,4,3,179
            .byte 87,4,3,178
            .byte 184,5,3,194
            .byte 141,6,2,194
            .byte 209,7,2,209
            .byte 255,7,1,193
            .byte 255,7,1,225
effect9                                 ; START
            .byte 212,1,6,0
            .byte 90,1,6,0
            .byte 2,1,6,0
            .byte 191,0,6,0
            .byte 24,1,5,0
            .byte 183,0,6,0
            .byte 138,0,5,0
            .byte 113,0,4,0
            .byte 113,0,2,0
effect10                                 ; WAVE_LOW
            .byte 14,2,9,103
            .byte 154,1,8,100
            .byte 26,1,8,98
            .byte 210,0,7,97
            .byte 0,0,0,0
            .byte 166,0,7,100
            .byte 134,0,8,99
            .byte 119,0,6,98
            .byte 109,0,6,97
            .byte 138,0,4,97
            .byte 155,0,3,97
            .byte 217,0,2,0
effect11                                 ; WAVE_HIGH
            .byte 2,1,9,103
            .byte 226,0,8,100
            .byte 181,0,8,98
            .byte 148,0,7,97
            .byte 0,0,0,0
            .byte 125,0,7,100
            .byte 105,0,8,99
            .byte 96,0,6,98
            .byte 90,0,6,97
            .byte 108,0,4,97
            .byte 119,0,3,97
            .byte 151,0,2,0
    }}
}
