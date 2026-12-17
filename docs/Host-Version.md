# Rail Gunner desktop edition

Extract the ZIP before running the game. The desktop edition runs directly on your computer and uses SDL2.

| Download | How to run |
| --- | --- |
| Windows x86-64 | Open `rail_gunner.exe`. Keep the bundled `SDL2.dll` beside it. |
| Linux x86-64 | Install the SDL2 runtime (on Ubuntu/Debian, `sudo apt install libsdl2-2.0-0`). Run `./rail_gunner` from the extracted directory. This build targets Ubuntu 24.04 and compatible systems. |
| macOS Apple Silicon | Install SDL2 with `brew install sdl2`. Run `./rail_gunner` from the extracted directory in Terminal. |

On macOS the game is not signed by an Apple developer, so the first time it runs from a ZIP that a browser downloaded, macOS may refuse to open it and say that it cannot check it for malicious software. Either open System Settings, go to Privacy & Security, and choose Open Anyway next to the message about `rail_gunner`, then run it again; or remove the download's quarantine mark in Terminal, in the extracted directory, with `xattr -d com.apple.quarantine rail_gunner`.

Use the arrow keys, controller D-pad, or left stick to move. Space, Z, or the controller's A button fires. Enter or Start pauses. Escape, C, or Back returns to the menu. Use F11 or Alt+Enter to toggle fullscreen (Command+Enter on macOS).

The game stores local high scores in the operating system's application-data directory. [Build guide](https://github.com/p8ug/rail-gunner/blob/main/BUILD.md#host)
