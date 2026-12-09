; Rail Gunner sound for the host: the effects, and the player of the song
; (src/host/music_platform.p8 starts and stops it).  src/host/sound_data.p8
; has the notes and the effects' frames, as host_audio takes them: pitches in
; 16ths of a hertz, volumes 0 to 15.
;
; It is the MEGA65 version's player, on nine of host_audio's sixteen voices:
; the song's riff (a pulse), lead (a square wave), bass (a triangle) and drums
; (noise), an effect's tone and its noise, and three for the shot (a pulse that
; falls, a sawtooth under it and a burst of noise), so that nothing cuts the shot
; off and it cuts nothing off.  A new effect cuts off the one that sounds unless
; that one ranks higher.  Every voice fades out in 2 frames when it stops.
;
; tick() is called once in a tick of the game: it does the work of as many
; frames as have passed (host.frame), four at most.  host_audio makes the
; samples on a thread of its own, so the sound goes on while the game waits
; for the disk or anything else.
%import host
%import host_audio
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

    ubyte lastFrame
    bool playing
    ubyte fraction, bar, step
    ubyte[4] voiceNote              ; riff, lead, bass, drums: the note
    ubyte[4] voiceFrame             ; frames since it began, or SILENT
    ubyte effectLeft, effectRank
    bool effectNoise
    ubyte effectAt                  ; its next frame, in sounddata.frame*
    ubyte shotLeft                  ; frames left of the shot

    sub init() {
        void host_audio.init()
        host_audio.width(RIFF, 64)          ; a quarter: the SID's 1024 of 4096
        host_audio.width(SHOT_TONE, 64)
        lastFrame = host.frame
        musicOff()
        silence()
    }

    ; The riff, the lead, the effect's tone and the shot's are pulses, the bass
    ; a triangle, the shot's body a sawtooth.
    ubyte[9] waveOf = [host_audio.PULSE, host_audio.PULSE, host_audio.TRIANGLE, host_audio.NOISE,
                       host_audio.PULSE, host_audio.NOISE, host_audio.PULSE, host_audio.SAW, host_audio.NOISE]

    sub tone(ubyte voice, long pitch, ubyte volume) {
        host_audio.voice_fine(voice, waveOf[voice], pitch, volume)
    }

    sub noise(ubyte voice, long pitch, ubyte volume) {
        host_audio.voice_fine(voice, host_audio.NOISE, pitch, volume)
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
        noise(DRUMS, 0, 0)
    }

    ; Once in a tick: the frames that have passed since the last time, four
    ; at most.
    sub tick() {
        ubyte now = host.frame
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
            noise(NOISE, sounddata.frameNoise[effectAt], sounddata.frameNoiseVolume[effectAt])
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
            ubyte code = sounddata.patterns[(pattern as uword) * 16 + step]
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
