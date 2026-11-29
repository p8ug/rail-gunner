; The pages of text and the HUD for the NES: not written yet.  Every page is
; black, and the arena has no HUD around it.
screens {
    sub title() {
        video.blackout()
    }
    sub titleValues() {
    }
    sub hudLabels() {
    }
    sub drawHud() {
    }
    sub drawAmmo() {
    }
    sub waveBanner(ubyte shade) {
    }
    sub paused() {
    }
    sub results() {
        video.blackout()
    }
    sub continuePrompt() {
    }
    sub initialsPage() {
    }
    sub initialsLetters(ubyte slot) {
    }
    sub saveFailed() {
    }
}
