; Rail Gunner sound for the Picocomputer 6502: the effects, and the player of the
; song (src/rp6502/music_platform.p8 starts and stops it).  src/rp6502/sound_data.p8
; has the notes and the effects' frames: pitches in thirds of a hertz, volumes 0
; to 15.
;
; It is the host version's player, on the eight channels of the machine's sound
; generator (rp6502_sound, its registers in XRAM): the song's riff (a pulse),
; lead (a square wave), bass (a triangle) and drums (noise), an effect's tone and
; its noise, and two for the shot (a pulse that falls and a sawtooth under it).
; The host has a ninth voice for the shot's burst of noise; here the shot borrows
; the effect's noise channel for it, unless the effect that sounds has noise.  A
; new effect cuts off the one that sounds unless that one ranks higher.
;
; Every channel's note is on from init() on, and what is heard is set a frame at
; a time: the pitch, and the loudness as the level of the envelope's decay (0
; loudest, 15 silent: psg_volume), which the generator follows at once
; (sounddata.level).
; The generator's noise is new at every sample, whatever the pitch: a noise
; channel's pitch stays as init() sets it.
;
; tick() is called once in a tick of the game: it does the work of as many
; frames as have passed (the RIA's frame counter), four at most.
%import rp6502_sound
%import rp6502_xram
%import sound_data

audio {
    const ubyte STEP = 90           ; a step of the song is 5.625 frames: 90 sixteenths of a frame
    const ubyte BASS_FRAMES = 11    ; a note of the bass is this long
    const ubyte DRUM_FRAMES = 6
    const ubyte SILENT = $ff        ; a voice's frame when it does not sound
    const ubyte RIFF = 0            ; the voices, as this block counts them, are the channels
    const ubyte LEAD = 1
    const ubyte BASS = 2
    const ubyte DRUMS = 3
    const ubyte TONE = 4            ; an effect's
    const ubyte NOISE = 5
    const ubyte SHOT_TONE = 6       ; the shot's pulse
    const ubyte SHOT_BODY = 7       ; its sawtooth
    const uword PSG = $fe00         ; the generator's registers in XRAM: 8 bytes a channel
    const uword NOISE_PITCH = 3000  ; a noise channel's pitch (1000 Hz): it does not matter

    ubyte lastFrame
    bool playing
    ubyte fraction, bar, step
    ubyte[4] voiceNote              ; riff, lead, bass, drums: the note
    ubyte[4] voiceFrame             ; frames since it began, or SILENT
    ubyte effectLeft, effectRank
    bool effectNoise
    ubyte effectAt                  ; its next frame, in sounddata.frame*
    ubyte shotLeft                  ; frames left of the shot

    ; The riff, the lead, the effect's tone and the shot's are pulses (the riff's
    ; and the shot's a quarter of each cycle, the SID's 1024 of 4096), the bass a
    ; triangle, the shot's body a sawtooth; the drums and the effect's noise are
    ; noise all of the time.
    ubyte[8] waveOf = [rp6502_sound.WAVE_SQUARE, rp6502_sound.WAVE_SQUARE, rp6502_sound.WAVE_TRIANGLE, rp6502_sound.WAVE_NOISE,
                       rp6502_sound.WAVE_SQUARE, rp6502_sound.WAVE_NOISE, rp6502_sound.WAVE_SQUARE, rp6502_sound.WAVE_SAWTOOTH]
    ubyte[8] dutyOf = [64, 128, 128, 255, 128, 255, 64, 128]

    sub init() {
        ubyte voice
        void rp6502_sound.psg_on(PSG)
        for voice in 0 to 7 {
            rp6502_sound.psg_voice(voice, waveOf[voice], dutyOf[voice], 0)
            ; at once to full, then at once to the decay's level: silent until a frame says
            rp6502_sound.psg_envelope(voice, 0, 0, 15, 0, 0)
            uword pitch = 0
            if waveOf[voice] == rp6502_sound.WAVE_NOISE {
                pitch = NOISE_PITCH
            }
            rp6502_sound.psg_note3(voice, pitch)
        }
        lastFrame = rp6502.ria_vsync
        musicOff()
        silence()
    }

    ; A channel's pitch and volume from this frame on; volume 0 is silence, and
    ; the pitch is left as it was.
    sub tone(ubyte voice, uword pitch, ubyte volume) {
        if volume != 0 {
            rp6502_xram.poke16(PSG + voice * $0008, pitch)
        }
        rp6502_sound.psg_volume(voice, sounddata.level[volume])
    }

    ; A noise channel's volume.
    sub noise(ubyte voice, ubyte volume) {
        rp6502_sound.psg_volume(voice, sounddata.level[volume])
    }

    ; No effect sounds, and no shot.
    sub silence() {
        shotLeft = 0
        tone(SHOT_TONE, 0, 0)
        tone(SHOT_BODY, 0, 0)
        effectOff()
    }

    sub effectOff() {
        effectLeft = 0
        effectRank = 0
        effectNoise = false
        tone(TONE, 0, 0)
        noise(NOISE, 0)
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
        if effectNoise or shotLeft != 0 {
            noise(NOISE, 0)             ; the noise of the one before, or the shot's, does not go on
        }
        effectRank = rank & $7f
        effectNoise = rank & $80 != 0
        effectLeft = sounddata.effectFrames[number]
        effectAt = sounddata.effectStart[number]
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
        noise(DRUMS, 0)
    }

    ; Once in a tick: the frames that have passed since the last time, four
    ; at most.
    sub tick() {
        ubyte now = rp6502.ria_vsync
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
        tone(TONE, sounddata.frameTone[effectAt], sounddata.frameToneVolume[effectAt])
        if effectNoise {
            noise(NOISE, sounddata.frameNoiseVolume[effectAt])
        }
        effectAt++
        effectLeft--
        if effectLeft == 0 {
            effectOff()
        }
    }

    sub shotFrame() {
        ubyte at = sounddata.SHOT_FRAMES - shotLeft
        tone(SHOT_TONE, sounddata.shotPitch[at], sounddata.shotVolume[at])
        tone(SHOT_BODY, sounddata.shotBody[at], sounddata.shotBodyVolume[at])
        if not effectNoise {
            noise(NOISE, sounddata.shotNoise[at])       ; the effect's noise channel, which is free
        }
        shotLeft--
        if shotLeft == 0 {
            tone(SHOT_TONE, 0, 0)
            tone(SHOT_BODY, 0, 0)
            if not effectNoise {
                noise(NOISE, 0)
            }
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
            noise(DRUMS, sounddata.drumVolume[at])
            frame++
            if frame >= DRUM_FRAMES {
                frame = SILENT
            }
            voiceFrame[DRUMS] = frame
        } else {
            noise(DRUMS, 0)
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
