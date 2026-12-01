; The soundtrack for the NES: "Punch Your Way Through" by northivanastan
; (CC0 1.0).  The audio block plays it with the effects (audio.tick()).
%import audio_platform

music {
    %option overlay_safe

    sub init() {
    }

    sub start() {
        audio.musicOn()
    }

    sub stop() {
        audio.musicOff()
    }

    ; audio.tick() does the song's frames as well.
    sub tick() {
    }
}
