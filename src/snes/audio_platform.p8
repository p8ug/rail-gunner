; Rail Gunner sound for the SNES: the effects, and the player of the song
; (src/nes/music_platform.p8, which this version is built with, starts and
; stops it).  src/snes/sound_data.p8 has the notes and the effects' frames.
;
; The sound chip has eight voices, of which six are used: the song's riff
; (a pulse), lead (a square wave), bass (a triangle) and drums (noise), and
; an effect's tone and its noise.  So an effect takes nothing from the
; song, but for the drums while it has noise: the chip's noise has one rate
; for all voices.  A new effect cuts off the one that sounds unless that
; one ranks higher.
;
; tick() is called once in a tick of the game: it does the work of as many
; frames as have passed, so that the song keeps its time when a tick is
; longer than a frame.  A voice is written to only when its pitch or its
; volume is another one: a write waits for the sound chip's answer.
%import sound_data

audio {
    const ubyte STEP = 90           ; a step of the song is 5.625 frames: 90 sixteenths of a frame
    const ubyte BASS_FRAMES = 11    ; a note of the bass is this long
    const ubyte BASS_VOLUME = 40
    const ubyte DRUM_FRAMES = 6
    const ubyte SILENT = $ff        ; a voice's frame when it does not sound
    const ubyte RIFF = 0            ; the voices
    const ubyte LEAD = 1
    const ubyte BASS = 2
    const ubyte DRUMS = 3
    const ubyte TONE = 4            ; an effect's
    const ubyte NOISE = 5

    ubyte lastFrame
    bool playing
    ubyte fraction, bar, step
    ubyte[4] voiceNote              ; riff, lead, bass, drums: the note
    ubyte[4] voiceFrame             ; frames since it began, or SILENT
    ubyte effectLeft, effectRank
    bool effectNoise
    uword effectAt                  ; its next frame, in sounddata.frames
    uword[6] nowPitch               ; what each voice was last given
    ubyte[6] nowVolume

    ; the loudness of a note's 16 frames: the riff plucked, the lead held
    ubyte[32] shape = [
        21, 21, 18, 15, 15, 12, 12, 9, 9, 9, 6, 6, 6, 3, 3, 3,
        27, 27, 24, 24, 24, 21, 21, 21, 18, 18, 18, 18, 15, 15, 15, 15
    ]
    ; the kick and the snare, a frame at a time: the noise's rate and volume
    ubyte[12] drumRate = [25, 22, 21, 19, 19, 19,  30, 30, 29, 29, 28, 28]
    ubyte[12] drumVolume = [36, 27, 18, 9, 3, 0,  30, 27, 21, 15, 9, 3]

    sub init() {
        ubyte voice
        for voice in 0 to 5 {
            nowPitch[voice] = 0
            nowVolume[voice] = 0
        }
        snes.sound_off()
        snes.wave(RIFF, snes.WAVE_PULSE)
        snes.wave(LEAD, snes.WAVE_SQUARE)
        snes.wave(BASS, snes.WAVE_TRIANGLE)
        snes.wave(TONE, snes.WAVE_SQUARE)
        lastFrame = snes.frames_lo
        musicOff()
        silence()
    }

    ; A voice's pitch and volume, when they are not what it has.
    sub tone(ubyte voice, uword pitch, ubyte volume) {
        if volume == 0 {
            if nowVolume[voice] == 0 {
                return
            }
            pitch = nowPitch[voice]
        } else if volume == nowVolume[voice] and pitch == nowPitch[voice] {
            return
        }
        nowPitch[voice] = pitch
        nowVolume[voice] = volume
        snes.tone(voice, pitch, volume)
    }

    ; A voice's noise.  The rate is all voices'.
    sub noise(ubyte voice, ubyte rate, ubyte volume) {
        if volume == 0 and nowVolume[voice] == 0 {
            return
        }
        if volume == nowVolume[voice] and rate == lsb(nowPitch[voice]) {
            return
        }
        nowPitch[voice] = rate
        nowVolume[voice] = volume
        snes.noise(voice, rate, volume)
    }

    ; No effect sounds.
    sub silence() {
        effectLeft = 0
        effectRank = 0
        effectNoise = false
        tone(TONE, 0, 0)
        noise(NOISE, 0, 0)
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
        if effectNoise {
            noise(NOISE, 0, 0)          ; the noise of the one before does not go on
        }
        effectRank = rank & $7f
        effectNoise = rank & $80 != 0
        effectLeft = sounddata.effectFrames[number]
        effectAt = &sounddata.frames + sounddata.effectStart[number] * 5
    }

    ; The song from its beginning, or no song.
    sub musicOn() {
        bar = 0
        step = 0
        fraction = STEP - 16            ; the first step is in the next frame
        playing = true
    }

    sub musicOff() {
        ubyte voice
        playing = false
        for voice in 0 to 3 {
            voiceFrame[voice] = SILENT
        }
        tone(RIFF, 0, 0)
        tone(LEAD, 0, 0)
        tone(BASS, 0, 0)
        noise(DRUMS, 0, 0)
    }

    ; Once in a tick: the frames that have passed since the last time, four
    ; at most.
    sub tick() {
        ubyte pending = snes.frames_lo - lastFrame
        if pending == 0 {
            return
        }
        lastFrame += pending
        if pending > 4 {
            pending = 4
        }
        repeat pending {
            if effectLeft != 0 {
                effectFrame()
            }
            if playing {
                musicFrame()
            }
        }
    }

    sub effectFrame() {
        tone(TONE, mkword(@(effectAt + 1), @(effectAt)), @(effectAt + 2))
        if effectNoise {
            noise(NOISE, @(effectAt + 3), @(effectAt + 4))
        }
        effectAt += 5
        effectLeft--
        if effectLeft == 0 {
            silence()
        }
    }

    sub musicFrame() {
        fraction += 16
        if fraction >= STEP {
            fraction -= STEP
            songStep()
        }
        ubyte voice, frame
        for voice in RIFF to LEAD {
            frame = voiceFrame[voice]
            if frame == SILENT {
                tone(voice, 0, 0)
            } else {
                tone(voice, sounddata.pitch[voiceNote[voice]], shape[voice * 16 + frame])
                if frame < 15 {         ; the last loudness of its 16 stays
                    voiceFrame[voice]++
                }
            }
        }
        ; the bass: on with its note, off after its length.  Its notes are an
        ; octave above what sounds (the NES's triangle, whose data this is).
        frame = voiceFrame[BASS]
        if frame == SILENT {
            tone(BASS, 0, 0)
        } else {
            tone(BASS, sounddata.pitch[voiceNote[BASS]] >> 1, BASS_VOLUME)
            frame++
            if frame >= BASS_FRAMES {
                frame = SILENT
            }
            voiceFrame[BASS] = frame
        }
        ; the drums, when no effect has the noise
        frame = voiceFrame[DRUMS]
        if frame != SILENT {
            ubyte at = voiceNote[DRUMS] * DRUM_FRAMES + frame
            if effectNoise {
                noise(DRUMS, 0, 0)
            } else {
                noise(DRUMS, drumRate[at], drumVolume[at])
            }
            frame++
            if frame >= DRUM_FRAMES {
                frame = SILENT
            }
            voiceFrame[DRUMS] = frame
        } else {
            noise(DRUMS, 0, 0)
        }
    }

    ; A step of the song: what begins in each voice.
    sub songStep() {
        ubyte voice
        for voice in 0 to 3 {
            ubyte pattern = sounddata.order[(voice as uword) * sounddata.BARS + bar]
            ubyte code = @(&sounddata.patterns + (pattern as uword) * 16 + step)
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
        }
    }
}
