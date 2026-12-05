; Rail Gunner sound for the MEGA65: the effects, and the player of the song
; (src/mega65/music_platform.p8 starts and stops it).  src/mega65/sound_data.p8
; has the notes and the effects' frames, as the SIDs take them.
;
; It is the SNES version's player on nine of the four SIDs' twelve voices:
; the song's riff (a pulse), lead (a square wave), bass (a triangle) and drums
; (noise), an effect's tone and its noise, and three for the shot.  A SID's
; voice has a noise of its own, so nothing waits for another's noise: the
; drums go on under an effect, and the shot's noise is its own.  A new effect
; cuts off the one that sounds unless that one ranks higher.
;
; The voices are spread over the two SIDs on the right (voices 0 to 5) and
; the two on the left (6 to 11): voiceOf[].
;
; The shot is not such an effect: it is the X16 version's, a pulse that
; falls with a sawtooth under it and a burst of noise, on its own voices, so
; that nothing cuts it off and it cuts nothing off.
;
; Every voice fades out in 48 ms when it stops (mega65_audio.release, rate 2)
; instead of the 6 ms of rate 0: so many voices cut off at once clicked, and
; the clicks were heard as a hiss.  Recorded in Xemu, the sound above 8 kHz
; was about 40% less.
;
; tick() is called once in a tick of the game: it does the work of as many
; frames as have passed, so that the song keeps its time when a tick is
; longer than a frame.  mega65_audio writes a voice only when its pitch or
; its volume is another one.
%import mega65_audio
%import sound_data

audio {
    const ubyte STEP = 90           ; a step of the song is 5.625 frames: 90 sixteenths of a frame
    const ubyte BASS_FRAMES = 11    ; a note of the bass is this long
    const ubyte DRUM_FRAMES = 6
    const ubyte SILENT = $ff        ; a voice's frame when it does not sound
    const ubyte RIFF = 0            ; the voices, as this block counts them
    const ubyte LEAD = 1
    const ubyte BASS = 2
    const ubyte DRUMS = 3
    const ubyte TONE = 4            ; an effect's
    const ubyte NOISE = 5
    const ubyte SHOT_TONE = 6       ; the shot's pulse
    const ubyte SHOT_BODY = 7       ; its sawtooth
    const ubyte SHOT_NOISE = 8      ; and its noise
    ; ... and as the SIDs do: right, left, right, left ...
    ubyte[9] voiceOf = [0, 6, 1, 7, 3, 9, 4, 10, 5]

    ubyte lastFrame
    bool playing
    ubyte fraction, bar, step
    ubyte[4] voiceNote              ; riff, lead, bass, drums: the note
    ubyte[4] voiceFrame             ; frames since it began, or SILENT
    ubyte effectLeft, effectRank
    bool effectNoise
    uword effectAt                  ; its next frame, in sounddata.frames
    ubyte shotLeft                  ; frames left of the shot

    sub init() {
        mega65_audio.init()
        mega65_audio.wave(voiceOf[RIFF], mega65_audio.WAVE_PULSE)
        mega65_audio.pulse_width(voiceOf[RIFF], 1024)
        mega65_audio.wave(voiceOf[LEAD], mega65_audio.WAVE_PULSE)
        mega65_audio.wave(voiceOf[BASS], mega65_audio.WAVE_TRIANGLE)
        mega65_audio.wave(voiceOf[TONE], mega65_audio.WAVE_PULSE)
        mega65_audio.wave(voiceOf[SHOT_TONE], mega65_audio.WAVE_PULSE)
        mega65_audio.pulse_width(voiceOf[SHOT_TONE], 1024)
        mega65_audio.wave(voiceOf[SHOT_BODY], mega65_audio.WAVE_SAW)
        ubyte voice
        for voice in RIFF to SHOT_NOISE
            mega65_audio.release(voiceOf[voice], 2)
        lastFrame = mega65.FRAMECOUNT
        musicOff()
        silence()
    }

    sub tone(ubyte voice, uword pitch, ubyte volume) {
        mega65_audio.tone(voiceOf[voice], pitch, volume)
    }

    sub noise(ubyte voice, uword pitch, ubyte volume) {
        mega65_audio.noise(voiceOf[voice], pitch, volume)
    }

    ; No effect sounds, and no shot.
    sub silence() {
        shotLeft = 0
        tone(SHOT_TONE, 0, 0)
        tone(SHOT_BODY, 0, 0)
        noise(SHOT_NOISE, 0, 0)
        effectOff()
    }

    sub effectOff() {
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
        shotLeft = sounddata.SHOT_FRAMES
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
        effectAt = &sounddata.frames + sounddata.effectStart[number] * 6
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
        ubyte now = mega65.FRAMECOUNT
        ubyte pending = now - lastFrame
        if pending == 0 {
            return
        }
        lastFrame = now
        if pending > 4 {
            pending = 4
        }
        repeat pending {
            if effectLeft != 0 {
                effectFrame()
            }
            if shotLeft != 0 {
                shotFrame()
            }
            if playing {
                musicFrame()
            }
        }
    }

    sub effectFrame() {
        tone(TONE, mkword(@(effectAt + 1), @(effectAt)), @(effectAt + 2))
        if effectNoise {
            noise(NOISE, mkword(@(effectAt + 4), @(effectAt + 3)), @(effectAt + 5))
        }
        effectAt += 6
        effectLeft--
        if effectLeft == 0 {
            effectOff()
        }
    }

    sub shotFrame() {
        ubyte at = sounddata.SHOT_FRAMES - shotLeft
        tone(SHOT_TONE, sounddata.shotPitch[at], sounddata.shotVolume[at])
        tone(SHOT_BODY, sounddata.shotBody[at], sounddata.shotBodyVolume[at])
        noise(SHOT_NOISE, sounddata.shotNoisePitch[at], sounddata.shotNoise[at])
        shotLeft--
        if shotLeft == 0 {
            tone(SHOT_TONE, 0, 0)
            tone(SHOT_BODY, 0, 0)
            noise(SHOT_NOISE, 0, 0)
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
                ubyte volume
                if frame < 16 {
                    volume = sounddata.shape[voice * 16 + frame]
                } else {
                    ; A note that is held longer than its 16 frames fades out, a
                    ; step of loudness every 8 frames: the MIDI's lead has notes
                    ; of two bars, which would be one tone for seconds.
                    volume = sounddata.shape[voice * 16 + 15]
                    ubyte fade = (frame - 8) >> 3
                    if fade >= volume {
                        volume = 0
                    } else {
                        volume -= fade
                    }
                }
                tone(voice, sounddata.pitch[voiceNote[voice]], volume)
                if frame < 63 {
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
            tone(BASS, sounddata.pitch[voiceNote[BASS]] >> 1, sounddata.BASS_VOLUME)
            frame++
            if frame >= BASS_FRAMES {
                frame = SILENT
            }
            voiceFrame[BASS] = frame
        }
        ; the drums
        frame = voiceFrame[DRUMS]
        if frame != SILENT {
            ubyte at = voiceNote[DRUMS] * DRUM_FRAMES + frame
            noise(DRUMS, sounddata.drumPitch[at], sounddata.drumVolume[at])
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
