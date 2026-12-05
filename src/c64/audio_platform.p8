; Rail Gunner sound for the Commodore 64: the effects, and the player of the
; song (src/c64/music_platform.p8 starts and stops it).  src/c64/sound_data.p8
; has the notes and the effects' frames, as the SID takes them (made by
; tools/c64/make_sound.py for an NTSC C64's clock).
;
; It is the MEGA65 version's player on the SID's three voices, shared as the
; NES version shares its channels.  The song has four voices:
;   - voice 0: the riff (a pulse);
;   - voice 1: the lead (a square wave);
;   - voice 2: the bass (a triangle), and the drums (noise), which cut into
;     the bass for their six frames.
; An effect borrows voice 0 from the riff for its tone, and voice 2 for its
; noise when it has noise; the lead goes on.  The shot is an effect (the
; NES version's), and a new effect cuts off the one that sounds unless that
; one ranks higher.
;
; A SID voice has no volume of its own: the volume here is the level its
; envelope holds.  The envelope can fall to a lower level but not rise, so
; a louder note starts the voice again.  A voice that stops fades out in
; 48 ms (release rate 2), as on the MEGA65: cut off at once it clicks.
; When that is over its oscillator is stopped too (a frequency of 0): a
; SID's silent voice still leaks a little of its wave.
;
; tick() is called once in a tick of the game: it does the work of as many
; frames as have passed (video.frame, counted by the raster interrupt), so
; that the song keeps its time whatever the ticks do.
%import sound_data

audio {
    const ubyte STEP = 90           ; a step of the song is 5.625 frames: 90 sixteenths of a frame
    const ubyte BASS_FRAMES = 11    ; a note of the bass is this long
    const ubyte DRUM_FRAMES = 6
    const ubyte SILENT = $ff        ; a voice's frame when it does not sound
    const ubyte RIFF = 0            ; the song's voices, as this block counts them
    const ubyte LEAD = 1
    const ubyte BASS = 2
    const ubyte DRUMS = 3
    const ubyte RELEASE = 2         ; the SID's release rate: 48 ms
    const ubyte QUIET = 4           ; frames after which a voice that was let go is still

    const ubyte TRIANGLE = $10      ; the SID's waves (its control register)
    const ubyte PULSE = $40
    const ubyte NOISE = $80
    const uword SID = $d400

    ubyte lastFrame
    bool playing
    ubyte fraction, bar, step
    ubyte[4] voiceNote              ; riff, lead, bass, drums: the note
    ubyte[4] voiceFrame             ; frames since it began, or SILENT
    uword[4] patternAt              ; the pattern of each voice in this bar
    ubyte effectLeft, effectRank
    bool effectNoise
    uword effectAt                  ; its next frame, in sounddata.frames
    ; the SID's three voices: the wave each sounds with (0: silent), its
    ; volume and pitch, so that a voice is written only when that changes
    ubyte[3] sounding
    ubyte[3] volumes
    ubyte[3] pitchLo
    ubyte[3] pitchHi
    ubyte[3] registers = [0, 7, 14] ; a voice's first register, from SID
    ubyte[3] quiet                  ; frames since a voice was let go (up to QUIET)
    bool riffWidth                  ; voice 0's pulse is the riff's (or the effect's square)

    sub init() {
        ubyte r
        for r in 0 to 24 {
            @(SID + r) = 0
        }
        @(SID + 24) = 15            ; the SID at its full volume
        for r in 0 to 2 {
            sounding[r] = 0
            volumes[r] = 0
            pitchLo[r] = 0
            pitchHi[r] = 0
            quiet[r] = QUIET
        }
        width(1, 2048)              ; the lead: a square wave
        riffWidth = false
        lastFrame = video.frame
        musicOff()
        silence()
    }

    ; How much of voice's pulse is high, 0 to 4095 (2048: a square wave).
    sub width(ubyte voice, uword value) {
        uword reg = SID + voice * 7
        @(reg + 2) = lsb(value)
        @(reg + 3) = msb(value)
    }

    ; A voice sounds a wave at a pitch (its frequency register) and a volume,
    ; 0 (silent) to 15.  (Assembly: three voices in every frame.)
    sub sound(ubyte voice, ubyte wave, uword pitch, ubyte volume) {
        %asm {{
            ldx  p8v_voice
            ldy  p8b_audio.p8v_registers,x
            lda  p8v_volume
            bne  _on
            lda  p8b_audio.p8v_sounding,x
            beq  _quiet
            lda  #p8b_audio.p8c_RELEASE
            sta  p8b_audio.p8c_SID+6,y
            lda  p8b_audio.p8v_sounding,x
            sta  p8b_audio.p8c_SID+4,y      ; let go: it fades out
            lda  #0
            sta  p8b_audio.p8v_sounding,x
            sta  p8b_audio.p8v_volumes,x
            sta  p8b_audio.p8v_quiet,x
            rts
        _quiet
            lda  p8b_audio.p8v_quiet,x
            cmp  #p8b_audio.p8c_QUIET
            bcs  _done
            inc  p8b_audio.p8v_quiet,x
            lda  p8b_audio.p8v_quiet,x
            cmp  #p8b_audio.p8c_QUIET
            bne  _done
            lda  #0                         ; faded out: the oscillator stops
            sta  p8b_audio.p8c_SID,y
            sta  p8b_audio.p8c_SID+1,y
            sta  p8b_audio.p8v_pitchLo,x
            sta  p8b_audio.p8v_pitchHi,x
        _done
            rts
        _on
            lda  p8v_wave
            cmp  p8b_audio.p8v_sounding,x
            bne  _write
            lda  p8v_volume
            cmp  p8b_audio.p8v_volumes,x
            bne  _write
            lda  p8v_pitch
            cmp  p8b_audio.p8v_pitchLo,x
            bne  _write
            lda  p8v_pitch+1
            cmp  p8b_audio.p8v_pitchHi,x
            beq  _done                      ; (it sounds so already)
        _write
            lda  p8v_pitch
            sta  p8b_audio.p8v_pitchLo,x
            sta  p8b_audio.p8c_SID,y
            lda  p8v_pitch+1
            sta  p8b_audio.p8v_pitchHi,x
            sta  p8b_audio.p8c_SID+1,y
            lda  #0
            sta  p8b_audio.p8c_SID+5,y      ; as fast as it can rise and fall
            lda  p8v_volume
            asl  a
            asl  a
            asl  a
            asl  a
            ora  #p8b_audio.p8c_RELEASE
            sta  p8b_audio.p8c_SID+6,y      ; to the level it holds
            lda  p8b_audio.p8v_sounding,x
            beq  _again
            lda  p8b_audio.p8v_volumes,x
            cmp  p8v_volume
            bcs  _gate                      ; not louder: the envelope falls to it
        _again
            lda  p8v_wave
            sta  p8b_audio.p8c_SID+4,y      ; start again, to rise
        _gate
            lda  p8v_wave
            sta  p8b_audio.p8v_sounding,x
            ora  #1
            sta  p8b_audio.p8c_SID+4,y
            lda  p8v_volume
            sta  p8b_audio.p8v_volumes,x
        }}
    }

    ; Before the disk is used, which stops the player for a second or more:
    ; every voice is let go (it fades out), so that no note goes on sounding
    ; meanwhile.  The next frame of sound starts them again.
    sub hush() {
        ubyte voice
        for voice in 0 to 2 {
            sound(voice, 0, 0, 0)
        }
    }

    ; No effect sounds.
    sub silence() {
        effectOff()
    }

    sub effectOff() {
        effectLeft = 0
        effectRank = 0
        effectNoise = false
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
    sub effect(ubyte number) {
        ubyte rank = sounddata.effectRank[number]
        if rank & $7f < effectRank {
            return
        }
        effectRank = rank & $7f
        effectNoise = rank & $80 != 0
        effectLeft = sounddata.effectFrames[number]
        effectAt = &sounddata.frames + sounddata.effectStart[number] * 6
    }

    ; The song from its beginning, or no song.
    sub musicOn() {
        bar = 0
        step = 0
        fraction = STEP - 16            ; the first step is in the next frame
        barStart()
        playing = true
    }

    sub musicOff() {
        ubyte voice
        playing = false
        for voice in 0 to 3 {
            voiceFrame[voice] = SILENT
        }
    }

    ; Once in a tick: the frames that have passed since the last time, four
    ; at most.
    sub tick() {
        ubyte now = video.frame
        ubyte pending = now - lastFrame
        if pending == 0 {
            return
        }
        lastFrame = now
        if pending > 4 {
            pending = 4
        }
        repeat pending {
            soundFrame()
        }
    }

    ; A frame of sound: the song moves on, and each voice sounds what has
    ; it now.
    sub soundFrame() {
        if playing {
            fraction += 16
            if fraction >= STEP {
                fraction -= STEP
                songStep()
            }
        }
        ; voice 0: the effect's tone, or the riff
        if effectLeft != 0 {
            if riffWidth {
                width(0, 2048)
                riffWidth = false
            }
            sound(0, PULSE, mkword(@(effectAt + 1), @(effectAt)), @(effectAt + 2))
        } else {
            if not riffWidth {
                width(0, 1024)
                riffWidth = true
            }
            sound(0, PULSE, sounddata.pitch[voiceNote[RIFF]], noteVolume(RIFF))
        }
        ; voice 1: the lead
        sound(1, PULSE, sounddata.pitch[voiceNote[LEAD]], noteVolume(LEAD))
        ; voice 2: the effect's noise, the drums, or the bass (its notes are an
        ; octave above what sounds: the NES's triangle, whose data this is)
        ubyte frame
        if effectLeft != 0 and effectNoise {
            sound(2, NOISE, mkword(@(effectAt + 4), @(effectAt + 3)), @(effectAt + 5))
        } else if voiceFrame[DRUMS] != SILENT {
            ubyte at = voiceNote[DRUMS] * DRUM_FRAMES + voiceFrame[DRUMS]
            sound(2, NOISE, sounddata.drumPitch[at], sounddata.drumVolume[at])
        } else if voiceFrame[BASS] != SILENT {
            sound(2, TRIANGLE, sounddata.pitch[voiceNote[BASS]] >> 1, sounddata.BASS_VOLUME)
        } else {
            sound(2, TRIANGLE, 0, 0)
        }
        ; the frames go on, heard or not
        if effectLeft != 0 {
            effectAt += 6
            effectLeft--
            if effectLeft == 0 {
                effectOff()
            }
        }
        for frame in RIFF to LEAD {
            if voiceFrame[frame] != SILENT and voiceFrame[frame] < 63 {
                voiceFrame[frame]++
            }
        }
        frame = voiceFrame[BASS]
        if frame != SILENT {
            frame++
            if frame >= BASS_FRAMES {
                frame = SILENT
            }
            voiceFrame[BASS] = frame
        }
        frame = voiceFrame[DRUMS]
        if frame != SILENT {
            frame++
            if frame >= DRUM_FRAMES {
                frame = SILENT
            }
            voiceFrame[DRUMS] = frame
        }
    }

    ; How loud the riff or the lead is in this frame of its note.
    sub noteVolume(ubyte voice) -> ubyte {
        ubyte frame = voiceFrame[voice]
        if frame == SILENT {
            return 0
        }
        ubyte volume
        if frame < 16 {
            return sounddata.shape[voice * 16 + frame]
        }
        ; A note that is held longer than its 16 frames fades out, a step of
        ; loudness every 8 frames: the MIDI's lead has notes of two bars,
        ; which would be one tone for seconds.
        volume = sounddata.shape[voice * 16 + 15]
        ubyte fade = (frame - 8) >> 3
        if fade >= volume {
            return 0
        }
        return volume - fade
    }

    ; The patterns of a bar, once at its start.
    sub barStart() {
        ubyte voice
        for voice in 0 to 3 {
            ubyte pattern = sounddata.order[voice * sounddata.BARS + bar]      ; (208 of them)
            patternAt[voice] = &sounddata.patterns + (pattern as uword) * 16
        }
    }

    ; A step of the song: what begins in each voice.
    sub songStep() {
        ubyte voice
        for voice in 0 to 3 {
            ubyte code = @(patternAt[voice] + step)
            if code == 1 {
                voiceFrame[voice] = SILENT          ; the note ends
            } else if code != 0 {
                voiceNote[voice] = code - 2
                voiceFrame[voice] = 0
            }
        }
        step++
        if step == 16 {
            step = 0
            bar++
            if bar == sounddata.BARS {
                bar = 0
            }
            barStart()
        }
    }
}
