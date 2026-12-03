# CShift documentation

| Document | For |
|---|---|
| [Installation](install.md) | what `cshiftc` needs on Windows and Linux, the packages per distribution |
| [The cshiftc command](cli.md) | every command and option: `build`, `run`, `new`, `publish`, `serve`, `check`, `query`, `doc` |
| [Language guide](language/README.md) | learning the language: a tour with examples, chapter by chapter |
| [Language reference](spec/README.md) | the precise rules of the language: syntax, types, conversions, semantics, the grammar |
| [Language status](language/status.md) | what is implemented, and the decisions the design leaves open |
| [Standard library](stdlib.md) | `List`, `Dictionary`, `File`, `Path`, `Math`, `Random`, threads, `Mutex`, ... |
| [2D graphics: System.Graphics](graphics.md) | games and pictures: a window, the keyboard and the mouse, a canvas, fonts, sprites, a steady frame rate; `Color`, `Point`, `Rect` of System.Drawing |
| [User interfaces: System.Ui](ui.md) | windows with buttons, text boxes, sliders and lists in immediate mode: widgets, layout, ids, themes, drawing |
| [C interop: importing headers](ffi.md) | `using X from "header.h"`, type mapping, callbacks, structs by value |
| [WebAssembly](wasm.md) | `--backend wasm` and `--target wasm32-wasi`: programs for node, wasmtime and the browser, games with GLFW and OpenGL in the browser; what is needed, what differs |
| [The Amiga: the m68k backend](amiga.md) | AmigaOS programs: `--target m68k-amigaos`, libraries from SFD files, the NDK, `Amiga.Hardware` |
| [Debugging](debugging.md) | `-g`: breakpoints, stepping and call stacks with gdb and lldb |
| [Projects and the build](build.md) | `cshift.json`: sources, libraries, dependencies, platforms, assets; ideas for a build in CShift |
| [The compiler](compiler.md) | how `cshiftc` works, the bootstrap, tests, dependencies |
| [Language design](language-design.md) | the original design document: goals and rationale |

The source code is on GitHub: https://github.com/Robert-Schneckenhaus/CShift. The documentation is also a website with search and the reference of every type and function of the standard
library: https://robert-schneckenhaus.github.io/CShift/ (one version per major release, made by [site/](../site/README.md) at every release).

The compiler's sources are described in [selfhost/README.md](../selfhost/README.md); open work is in
[Todo.md](../Todo.md), the changes of each release in [CHANGELOG.md](../CHANGELOG.md).
