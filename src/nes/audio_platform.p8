; Rail Gunner sound for the NES: the effects, and the player of the song
; (music_platform.p8 starts and stops it).  src/nes/sound_data.p8 has the
; notes and the effects' frames.
;
; The song's four voices are the NES's four channels: the riff on the first
; square wave, the lead on the second, the bass on the triangle, the drums
; on the noise.  An effect borrows the first square wave from the riff, and
; the noise from the drums when it has noise: the lead and the bass go on.
; A new effect cuts off the one that sounds unless that one ranks higher.
;
; tick() is called once in a tick of the game, which is longer than a frame
; in a busy wave: it does the work of as many frames as have passed, so
; that the song keeps its time.
;
; This block is in the main program and is called without a change of
; banks; it never chooses a bank.
%import sound_data

audio {
    %option overlay_safe

    const ubyte STEP = 90           ; a step of the song is 5.625 frames: 90 sixteenths of a frame
    const ubyte BASS_FRAMES = 11    ; the triangle is on or off: a note of the bass is this long
    const ubyte DRUM_FRAMES = 6
    const ubyte SILENT = $ff        ; a voice's frame when it does not sound

    ubyte @shared lastFrame, pending
    ubyte @shared playing, fraction, bar, step, voice, keep
    ubyte[4] voiceNote              ; riff, lead, bass, drums: the note
    ubyte[4] voiceFrame             ; frames since it began, or SILENT
    ubyte[4] voiceNew               ; not 0: it begins in this frame
    ubyte @shared effectLeft, effectRank, effectNoise, effectLo, effectHi, effectHigh

    sub init() {
        lastFrame = nes.frames_lo
        musicOff()
        silence()
    }

    ; No effect sounds.
    asmsub silence() clobbers(A) {
        %asm {{
            lda  #0
            sta  p8v_effectLeft
            sta  p8v_effectRank
            sta  p8v_effectNoise
            lda  #$30
            sta  nes.SQ1_VOL
            sta  nes.NOISE_VOL
            rts
        }}
    }

    sub menu() {
        effect(sounddata.MENU)
    }

    sub dry() {
        effect(sounddata.DRY)
    }

    sub pickup() {
        effect(sounddata.PICKUP)
    }

    sub shot() {
        effect(sounddata.SHOT)
    }

    sub hit() {
        effect(sounddata.HIT)
    }

    sub blast() {
        effect(sounddata.BLAST)
    }

    sub warn() {
        effect(sounddata.WARN)
    }

    sub launch() {
        effect(sounddata.LAUNCH)
    }

    sub down() {
        effect(sounddata.DOWN)
    }

    sub start() {
        effect(sounddata.START)
    }

    sub waveCue(bool higher) {
        if higher {
            effect(sounddata.WAVE_HIGH)
        } else {
            effect(sounddata.WAVE_LOW)
        }
    }

    ; Begin an effect, unless one that ranks higher sounds.
    asmsub effect(ubyte number @A) clobbers(A, X) {
        %asm {{
            tax
            lda  p8b_sounddata.effectRank,x
            and  #$7f
            cmp  p8v_effectRank
            bcc  _out
            sta  p8v_effectRank
            lda  p8v_effectNoise        ; the noise of the one before does not go on
            beq  +
            lda  #$30
            sta  nes.NOISE_VOL
+           lda  p8b_sounddata.effectRank,x
            and  #$80
            sta  p8v_effectNoise
            beq  +
            lda  #8
            sta  nes.NOISE_HI
+           lda  p8b_sounddata.effectFrames,x
            sta  p8v_effectLeft
            lda  p8b_sounddata.effectLo,x
            sta  p8v_effectLo
            lda  p8b_sounddata.effectHi,x
            sta  p8v_effectHi
            lda  #$ff
            sta  p8v_effectHigh
            lda  #8
            sta  nes.SQ1_SWEEP
_out        rts
        }}
    }

    ; The song from its beginning, or no song.
    asmsub musicOn() clobbers(A) {
        %asm {{
            lda  #0
            sta  p8v_bar
            sta  p8v_step
            lda  #p8c_STEP-16           ; the first step is in the next frame
            sta  p8v_fraction
            lda  #1
            sta  p8v_playing
            rts
        }}
    }

    asmsub musicOff() clobbers(A, X) {
        %asm {{
            lda  #0
            sta  p8v_playing
            ldx  #3
-           lda  #p8c_SILENT
            sta  p8v_voiceFrame,x
            lda  #0
            sta  p8v_voiceNew,x
            dex
            bpl  -
            lda  #$30
            sta  nes.SQ2_VOL
            lda  #$80
            sta  nes.TRI_LINEAR
            lda  p8v_effectLeft         ; an effect that sounds goes on
            bne  +
            lda  #$30
            sta  nes.SQ1_VOL
            sta  nes.NOISE_VOL
+           rts
        }}
    }

    ; Once in a tick: the frames that have passed since the last time, four
    ; at most.
    asmsub tick() clobbers(A, X, Y) {
        %asm {{
            lda  nes.frames_lo
            sec
            sbc  p8v_lastFrame
            beq  _out
            cmp  #5
            bcc  +
            lda  #4
+           sta  p8v_pending
            lda  nes.frames_lo
            sta  p8v_lastFrame
-           jsr  _effect
            jsr  _music
            dec  p8v_pending
            bne  -
_out        rts

; ---- a frame of the effect
_effect     lda  p8v_effectLeft
            beq  _out
            lda  p8v_effectLo
            sta  P8ZP_SCRATCH_W1
            lda  p8v_effectHi
            sta  P8ZP_SCRATCH_W1+1
            ldy  #2
            lda  (P8ZP_SCRATCH_W1),y
            ora  #$b0
            sta  nes.SQ1_VOL
            and  #$0f
            beq  +
            ldy  #0
            lda  (P8ZP_SCRATCH_W1),y
            sta  nes.SQ1_LO
            iny
            lda  (P8ZP_SCRATCH_W1),y
            cmp  p8v_effectHigh         ; writing it begins the wave anew, which clicks:
            beq  +                      ; only when it is another one
            sta  p8v_effectHigh
            sta  nes.SQ1_HI
+           lda  p8v_effectNoise
            beq  +
            ldy  #3
            lda  (P8ZP_SCRATCH_W1),y
            pha
            and  #$0f
            ora  #$30
            sta  nes.NOISE_VOL
            pla
            lsr  a
            lsr  a
            lsr  a
            lsr  a
            sta  nes.NOISE_LO
+           lda  p8v_effectLo
            clc
            adc  #4
            sta  p8v_effectLo
            bcc  +
            inc  p8v_effectHi
+           dec  p8v_effectLeft
            bne  _out
            ; over: the riff and the drums have their channels again
            lda  #$30
            sta  nes.SQ1_VOL
            lda  p8v_effectNoise
            beq  +
            lda  #$30
            sta  nes.NOISE_VOL
+           lda  #0
            sta  p8v_effectRank
            sta  p8v_effectNoise
            lda  p8v_voiceFrame
            cmp  #p8c_SILENT
            beq  +
            lda  #1
            sta  p8v_voiceNew           ; the riff's note, where it is by now
+           rts

; ---- a frame of the song
_music      lda  p8v_playing
            beq  _out
            lda  p8v_fraction
            clc
            adc  #16
            cmp  #p8c_STEP
            bcc  +
            sbc  #p8c_STEP
            sta  p8v_fraction
            jsr  _step
            jmp  _voices
+           sta  p8v_fraction
_voices     lda  p8v_effectLeft         ; the riff, when no effect has its channel
            bne  +
            ldx  #0
            ldy  #0
            jsr  _square
+           ldx  #1                     ; the lead
            ldy  #4
            jsr  _square
            ; the bass: on with its note, off after its length
            lda  p8v_voiceNew+2
            beq  +
            lda  #0
            sta  p8v_voiceNew+2
            ldx  p8v_voiceNote+2
            lda  #$ff
            sta  nes.TRI_LINEAR
            lda  p8b_sounddata.periodLo,x
            sta  nes.TRI_LO
            lda  p8b_sounddata.periodHi,x
            sta  nes.TRI_HI
+           lda  p8v_voiceFrame+2
            cmp  #p8c_SILENT
            beq  _drums
            inc  p8v_voiceFrame+2
            cmp  #p8c_BASS_FRAMES-1
            bcc  _drums
            lda  #$80
            sta  nes.TRI_LINEAR
            lda  #p8c_SILENT
            sta  p8v_voiceFrame+2
_drums      lda  p8v_effectNoise        ; the drums, when no effect has the noise
            bne  _drumsOut
            lda  p8v_voiceNew+3
            beq  +
            lda  #0
            sta  p8v_voiceNew+3
            lda  #8
            sta  nes.NOISE_HI
+           lda  p8v_voiceFrame+3
            cmp  #p8c_SILENT
            beq  _drumsOut
            ldx  p8v_voiceNote+3
            clc
            adc  _drumAt,x
            tay
            lda  _drumVolume,y
            ora  #$30
            sta  nes.NOISE_VOL
            lda  _drumPeriod,y
            sta  nes.NOISE_LO
            inc  p8v_voiceFrame+3
            lda  p8v_voiceFrame+3
            cmp  #p8c_DRUM_FRAMES
            bcc  _drumsOut
            lda  #p8c_SILENT
            sta  p8v_voiceFrame+3
_drumsOut   rts

; A square wave's voice: X the voice (0 the riff, 1 the lead), Y its channel's
; registers (0 or 4).
_square     lda  p8v_voiceNew,x
            beq  +
            lda  #0
            sta  p8v_voiceNew,x
            stx  p8v_keep
            lda  p8v_voiceNote,x
            tax
            lda  p8b_sounddata.periodLo,x
            sta  nes.SQ1_LO,y
            lda  p8b_sounddata.periodHi,x
            sta  nes.SQ1_HI,y
            lda  #8
            sta  nes.SQ1_SWEEP,y
            ldx  p8v_keep
+           lda  p8v_voiceFrame,x
            cmp  #p8c_SILENT
            bne  +
            lda  #$30
            sta  nes.SQ1_VOL,y
            rts
+           cmp  #63
            bcs  +
            inc  p8v_voiceFrame,x
+           stx  p8v_keep
            cmp  #16
            bcc  _attack
            ; A note that is held longer than its 16 frames fades out, a step
            ; of loudness every 8 frames: the MIDI's lead has notes of two
            ; bars, which would be one tone for seconds.
            sbc  #8
            lsr  a
            lsr  a
            lsr  a
            sta  P8ZP_SCRATCH_B1
            lda  _shapeAt,x
            clc
            adc  #15
            tax
            lda  _shape,x
            sec
            sbc  P8ZP_SCRATCH_B1
            bcs  _loud
            lda  #0
            beq  _loud
_attack     clc
            adc  _shapeAt,x
            tax
            lda  _shape,x
_loud       ldx  p8v_keep
            ora  _wave,x
            sta  nes.SQ1_VOL,y
            rts

; ---- a step of the song: what begins in each voice
_step       ldx  #3
-           stx  p8v_voice
            lda  p8v_bar
            clc
            adc  _orderAt,x
            tay
            lda  p8b_sounddata.order,y
            tay
            lda  p8b_sounddata.patternLo,y
            sta  P8ZP_SCRATCH_W1
            lda  p8b_sounddata.patternHi,y
            sta  P8ZP_SCRATCH_W1+1
            ldy  p8v_step
            lda  (P8ZP_SCRATCH_W1),y
            beq  _next
            cmp  #1
            bne  +
            lda  #p8c_SILENT            ; the note ends
            sta  p8v_voiceFrame,x
            bne  _next
+           sec
            sbc  #2
            sta  p8v_voiceNote,x
            lda  #0
            sta  p8v_voiceFrame,x
            lda  #1
            sta  p8v_voiceNew,x
_next       ldx  p8v_voice
            dex
            bpl  -
            inc  p8v_step
            lda  p8v_step
            cmp  #16
            bcc  +
            lda  #0
            sta  p8v_step
            inc  p8v_bar
            lda  p8v_bar
            cmp  #p8b_sounddata.p8c_BARS
            bcc  +
            lda  #0
            sta  p8v_bar
+           rts

_orderAt    .byte 0, p8b_sounddata.p8c_BARS, 2 * p8b_sounddata.p8c_BARS, 3 * p8b_sounddata.p8c_BARS
; the loudness of a note's 16 frames: the riff plucked, the lead held
_shapeAt    .byte 0, 16
_shape      .byte 7, 7, 6, 5, 5, 4, 4, 3, 3, 3, 2, 2, 2, 1, 1, 1
            .byte 9, 9, 8, 8, 8, 7, 7, 7, 6, 6, 6, 6, 5, 5, 5, 5
; the wave high for a quarter of its time (the riff) or half (the lead), the
; loudness as it is written
_wave       .byte $70, $b0
; the kick and the snare, a frame at a time
_drumAt     .byte 0, p8c_DRUM_FRAMES
_drumVolume .byte 12, 9, 6, 3, 1, 0,  10, 9, 7, 5, 3, 1
_drumPeriod .byte 10, 12, 13, 14, 14, 14,  5, 5, 6, 6, 7, 7
            ; !notreached!
        }}
    }
}
