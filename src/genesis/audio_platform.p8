; Rail Gunner sound for the Genesis: the effects, and the player of the song
; (music_platform.p8 starts and stops it).  src/genesis/sound_data.p8 has the notes and the effects'
; frames.
;
; The machine has two sound chips, and both are used:
;
;   the sound generator's three square waves: the song's lead, an effect's
;       tone, the shot's pulse
;   its noise: the drums, an effect's noise, the shot's burst
;   three of the FM chip's voices: the song's bass and its riff, and the
;       voice under a shot
;
; So an effect and the shot take nothing from the song but the noise, of
; which there is one: an effect's noise goes before the shot's, and the
; shot's before the drums.  A new effect cuts off the one that sounds unless
; that one ranks higher.  The shot is the X16 version's: a pulse that falls,
; a burst of noise, and a low voice under them, which falls too.
;
; tick() is called once in a tick of the game: it does the work of as many
; frames as have passed, so that the song keeps its time when a tick is
; longer than a frame.  A voice is written to only when its pitch or its
; volume is another one, and with numbers that tools/genesis/make_sound.py
; worked out: the library's genesis.tone() and fm_tone() take Hz and divide,
; which costs a 68000 too much sixty times a second.
%import sound_data

audio {
    const ubyte STEP = 90           ; a step of the song is 5.625 frames: 90 sixteenths of a frame
    const ubyte BASS_FRAMES = 11    ; a note of the bass is held this long, and then dies away
    const ubyte RIFF_FRAMES = 6
    const ubyte DRUM_FRAMES = 6
    const ubyte SILENT = $ff        ; a voice's frame when it does not sound
    const ubyte RIFF = 0            ; the song's voices
    const ubyte LEAD = 1
    const ubyte BASS = 2
    const ubyte DRUMS = 3
    const ubyte LEAD_WAVE = 0       ; the sound generator's square waves
    const ubyte TONE_WAVE = 1
    const ubyte SHOT_WAVE = 2
    const ubyte BASS_FM = 0         ; the FM chip's voices
    const ubyte RIFF_FM = 1
    const ubyte SHOT_FM = 2
    const ubyte BASS_VOLUME = 15
    const ubyte RIFF_VOLUME = 13

    ubyte lastFrame
    bool playing
    ubyte fraction, bar, step
    ubyte[4] voiceNote              ; riff, lead, bass, drums: the note
    ubyte[4] voiceFrame             ; frames since it began, or SILENT
    ubyte effectLeft, effectRank
    bool effectNoise
    long effectAt                   ; its next frame, in sounddata.frames
    ubyte shotLeft                  ; frames left of the shot
    uword[3] nowPeriod              ; what each square wave was last given
    ubyte[3] nowVolume
    ubyte nowHiss, nowNoise         ; and the noise
    ubyte wantHiss, wantNoise       ; what the noise is to be in this frame

    ; the loudness of a note of the lead in its first 16 frames
    ubyte[16] shape = [12, 12, 11, 11, 11, 10, 10, 10, 9, 9, 9, 9, 8, 8, 8, 8]
    ; the kick and the snare, a frame at a time: the kind of hiss and its volume
    ubyte[12] drumHiss = [6, 6, 6, 6, 6, 6,  4, 4, 4, 5, 5, 5]
    ubyte[12] drumVolume = [14, 11, 8, 5, 2, 0,  12, 11, 9, 6, 4, 2]

    sub init() {
        ubyte voice
        genesis.sound_off()
        genesis.fm_reset()              ; the library's instrument, for the three FM voices
        for voice in 0 to 2 {
            nowPeriod[voice] = 0
            nowVolume[voice] = 0
        }
        nowHiss = 0
        nowNoise = 0
        lastFrame = lsb(genesis.frames)
        musicOff()
        silence()
    }

    ; A square wave's period and volume, when they are not what it has: the
    ; sound generator's bytes for them.
    sub tone(ubyte voice, uword period, ubyte volume) {
        ubyte select = $80 | (voice << 5)
        if volume != 0 and period != nowPeriod[voice] {
            nowPeriod[voice] = period
            @(genesis.PSG) = select | (lsb(period) & 15)
            @(genesis.PSG) = lsb(period >> 4) & 63
        }
        if volume != nowVolume[voice] {
            nowVolume[voice] = volume
            @(genesis.PSG) = select | $10 | (15 - volume)
        }
    }

    ; An FM voice (0 to 2) is struck: its pitch as octave * 2048 + number.
    sub strike(ubyte voice, uword pitch, ubyte volume) {
        genesis.fm(0, $28, voice)
        genesis.fm(0, $48 + voice, (15 - volume) * 4)
        genesis.fm(0, $a4 + voice, msb(pitch))
        genesis.fm(0, $a0 + voice, lsb(pitch))
        genesis.fm(0, $28, $f0 | voice)
    }

    ; The voice under a shot is silent at once: let go, it would die away
    ; slowly.
    sub shotBodyOff() {
        genesis.fm_off(SHOT_FM)
        genesis.fm(0, $48 + SHOT_FM, 127)
    }

    ; The noise, when it is not what it is.
    sub noise(ubyte kind, ubyte volume) {
        if volume == 0 {
            if nowNoise == 0 {
                return
            }
            kind = nowHiss
        } else if volume == nowNoise and kind == nowHiss {
            return
        }
        nowHiss = kind
        nowNoise = volume
        genesis.noise(kind, volume)
    }

    ; No effect sounds, and no shot.
    sub silence() {
        if shotLeft != 0 {
            shotBodyOff()
        }
        shotLeft = 0
        tone(SHOT_WAVE, 0, 0)
        effectOff()
        noise(0, 0)
    }

    sub effectOff() {
        effectLeft = 0
        effectRank = 0
        effectNoise = false
        tone(TONE_WAVE, 0, 0)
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

    ; The shot: its low voice is struck, the rest is shotFrame()'s.
    sub shot() {
        shotLeft = sounddata.SHOT_FRAMES
        genesis.fm(0, $28, SHOT_FM)
        genesis.fm(0, $48 + SHOT_FM, sounddata.shotBodyLevel[0])
        genesis.fm(0, $a4 + SHOT_FM, msb(sounddata.shotBody[0]))
        genesis.fm(0, $a0 + SHOT_FM, lsb(sounddata.shotBody[0]))
        genesis.fm(0, $28, $f0 | SHOT_FM)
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
        tone(LEAD_WAVE, 0, 0)
        genesis.fm_off(BASS_FM)
        genesis.fm_off(RIFF_FM)
    }

    ; Once in a tick: the frames that have passed since the last time, four
    ; at most.
    sub tick() {
        ubyte pending = lsb(genesis.frames) - lastFrame
        if pending == 0 {
            return
        }
        lastFrame += pending
        if pending > 4 {
            pending = 4
        }
        repeat pending {
            wantHiss = 0
            wantNoise = 0
            if playing {
                musicFrame()            ; (the drums' noise first: the others' goes before it)
            }
            if shotLeft != 0 {
                shotFrame()
            }
            if effectLeft != 0 {
                effectFrame()
            }
            noise(wantHiss, wantNoise)
        }
    }

    sub effectFrame() {
        tone(TONE_WAVE, mkword(@(effectAt + 1), @(effectAt)), @(effectAt + 2))
        if effectNoise {
            wantHiss = @(effectAt + 3)
            wantNoise = @(effectAt + 4)
        }
        effectAt += 5
        effectLeft--
        if effectLeft == 0 {
            effectOff()
        }
    }

    sub shotFrame() {
        ubyte at = sounddata.SHOT_FRAMES - shotLeft
        tone(SHOT_WAVE, sounddata.shotPeriod[at], sounddata.shotVolume[at])
        wantHiss = sounddata.shotHiss[at]
        wantNoise = sounddata.shotNoise[at]
        if at != 0 {
            ; the voice under it falls, in pitch and in loudness: held as it
            ; was struck it is a tone that never ends while the gun fires
            genesis.fm(0, $48 + SHOT_FM, sounddata.shotBodyLevel[at])
            genesis.fm(0, $a4 + SHOT_FM, msb(sounddata.shotBody[at]))
            genesis.fm(0, $a0 + SHOT_FM, lsb(sounddata.shotBody[at]))
        }
        shotLeft--
        if shotLeft == 0 {
            tone(SHOT_WAVE, 0, 0)
            shotBodyOff()
        }
    }

    sub musicFrame() {
        fraction += 16
        if fraction >= STEP {
            fraction -= STEP
            songStep()
        }
        ; the lead: its 16 frames, and then it fades out, a step of loudness
        ; every 8 frames (the MIDI's lead has notes of two bars)
        ubyte frame = voiceFrame[LEAD]
        if frame == SILENT {
            tone(LEAD_WAVE, 0, 0)
        } else {
            ubyte volume
            if frame < 16 {
                volume = shape[frame]
            } else {
                volume = shape[15]
                ubyte fade = (frame - 8) >> 3
                if fade >= volume {
                    volume = 0
                } else {
                    volume -= fade
                }
            }
            tone(LEAD_WAVE, sounddata.period[voiceNote[LEAD]], volume)
            if frame < 63 {
                voiceFrame[LEAD]++
            }
        }
        ; the riff and the bass were struck by songStep(): they are let go
        ; after their length
        frame = voiceFrame[RIFF]
        if frame != SILENT {
            frame++
            if frame >= RIFF_FRAMES {
                genesis.fm_off(RIFF_FM)
                frame = SILENT
            }
            voiceFrame[RIFF] = frame
        }
        frame = voiceFrame[BASS]
        if frame != SILENT {
            frame++
            if frame >= BASS_FRAMES {
                genesis.fm_off(BASS_FM)
                frame = SILENT
            }
            voiceFrame[BASS] = frame
        }
        ; the drums
        frame = voiceFrame[DRUMS]
        if frame != SILENT {
            ubyte at = voiceNote[DRUMS] * DRUM_FRAMES + frame
            wantHiss = drumHiss[at]
            wantNoise = drumVolume[at]
            frame++
            if frame >= DRUM_FRAMES {
                frame = SILENT
            }
            voiceFrame[DRUMS] = frame
        }
    }

    ; A step of the song: what begins in each voice.
    sub songStep() {
        ubyte voice
        for voice in 0 to 3 {
            ubyte pattern = sounddata.order[(voice as uword) * sounddata.BARS + bar]
            ubyte code = @(&sounddata.patterns + (pattern as uword) * 16 + step)
            if code == 1 {
                ; the note ends
                if voice == RIFF and voiceFrame[RIFF] != SILENT {
                    genesis.fm_off(RIFF_FM)
                } else if voice == BASS and voiceFrame[BASS] != SILENT {
                    genesis.fm_off(BASS_FM)
                }
                voiceFrame[voice] = SILENT
            } else if code != 0 {
                voiceNote[voice] = code - 2
                voiceFrame[voice] = 0
                if voice == RIFF {
                    strike(RIFF_FM, sounddata.fm[code - 2], RIFF_VOLUME)
                } else if voice == BASS {
                    ; (its notes are an octave above what sounds: the NES's
                    ; triangle, whose data this is)
                    strike(BASS_FM, sounddata.fmBelow[code - 2], BASS_VOLUME)
                }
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
