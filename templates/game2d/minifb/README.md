# MiniFB

[MiniFB](https://github.com/emoon/minifb) by Daniel Collin and contributors (MIT license, see [LICENSE](LICENSE)): a
window that shows a picture of 32-bit pixels, with the keyboard, the mouse and a frame timer. This folder is a CShift
library (`"type": "library"`); the game names it in `"dependencies"`.

| | |
|---|---|
| `src/MiniFB.cshift` | the functions and enums of MiniFB for CShift (namespace `MiniFB`) |
| `c/` | the C sources of MiniFB that Windows (GDI) and Linux (X11) need, compiled with the program (`cSources`) |
| `cshift.json` | the C sources and libraries per platform |

In the browser (`cshiftc publish`) the C code is not used: the runtime of the page provides the same functions on a
`<canvas>`.

Linux needs the X11 development files (`sudo apt install libx11-dev` on Debian and Ubuntu).

The C sources are those of MiniFB commit `f92be8e` (October 2026), without the C++ interface (`MiniFB_cpp_stub.c`
replaces it), OpenGL, Wayland, xkbcommon and the other platforms. To update them, copy the same files from a newer
MiniFB checkout and keep `src/MiniFB.cshift` in step with `c/include/MiniFB.h`.
