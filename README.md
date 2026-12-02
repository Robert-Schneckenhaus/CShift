# CShift

**[Try it in the browser](https://robert-schneckenhaus.github.io/CShift/v0/playground/)** (the compiler runs as
WebAssembly in the page) · [Documentation](https://robert-schneckenhaus.github.io/CShift/) ·
[Releases](https://github.com/Robert-Schneckenhaus/CShift/releases)

CShift is a native, C#-like systems language: structs instead of classes, no GC (ARC), no headers, generics via
monomorphization, errors as values, lambdas, sum types, tuples, interfaces without boxing, real OS threads, and direct C interop (C headers are
imported as they are).

The compiler, `cshiftc`, is **written in CShift itself** ([selfhost/](selfhost/README.md)). For native programs it
writes LLVM IR as text; clang optimizes it, generates machine code and links:

```
source (.cshift) ─▶ lexer ─▶ parser ─▶ syntax tree ─▶ type checking + code generation ─▶ LLVM IR (text) ─▶ clang ─▶ .exe
```

The compiler is written in CShift itself; it is built by an earlier release of itself (the first compiler, written in
C++ against the LLVM API, bootstrapped it and was retired after version 0.04; it is in the git history).

Two more backends are CShift's own and need nothing else: `--backend wasm` writes WebAssembly, and
`cshiftc publish` turns a program into one HTML page for the browser ([docs/wasm.md](docs/wasm.md)); `--target
m68k-amigaos` builds programs for the Amiga's 68000 ([docs/amiga.md](docs/amiga.md)). Windows with buttons, text
boxes and sliders ([System.Ui](docs/ui.md)) run on all of them: Windows, Linux, the browser and AmigaOS.

```csharp
using System;

interface IShape { double Area(); }

struct Circle : IShape
{
    double R;
    double Area() { return Math.PI * R * R; }
}

struct Square : IShape
{
    double Side;
    double Area() { return Side * Side; }
}

union Shape : IShape { Circle, Square }    // either one, stored inline: no allocation

Error<int> Parse(string text)
{
    if (text.ParseInt() is int value)
        return value;
    return error($"'{text}' is not a number");
}

int Main()
{
    var shapes = List<Shape>.Create();
    shapes.Add(Circle { R = 1.0 });
    shapes.Add(Square { Side = 2.0 });
    shapes.ForEach(s => Console.WriteLine($"area {s.Area()}"));

    int n = try Parse("42");        // an error ends Main with the message
    Console.WriteLine(n);
    return 0;
}
```

**Documentation:** [docs/](docs/README.md) — the [language guide](docs/language/README.md), the
[standard library](docs/stdlib.md), [user interfaces](docs/ui.md), [C interop](docs/ffi.md), [the `cshiftc`
command](docs/cli.md), [projects](docs/build.md), [WebAssembly and the browser](docs/wasm.md) and
[the compiler](docs/compiler.md). What changed in each release: [CHANGELOG.md](CHANGELOG.md).

## Ready-made releases

Every release has an archive for **Windows (x64)** and **Linux (Ubuntu, x64)** on the
[releases page](https://github.com/Robert-Schneckenhaus/CShift/releases). It contains everything you need: the
compiler and a matching toolchain (clang, libclang, and on Windows also lld plus the MinGW-w64 headers and
libraries).

```
Windows:  cshift-<version>-windows-x64.zip       unpack it, add the folder to PATH
Linux:    cshift-<version>-linux-x64.tar.xz      tar -xf ... -C ~ ; add to PATH; sudo apt install build-essential
```

```
cshiftc --version
cshiftc new hello
cshiftc run hello
```

`cshiftc` first looks for clang in a `toolchain` folder next to itself; an existing LLVM/MSYS2 installation is then
not needed. On Linux, the C library and linker come from the system (`build-essential`); which packages exactly, for
other distributions too, is in [docs/install.md](docs/install.md).

**Standalone executable:** each release also has a single, self-contained file - `cshift-<version>-windows-x64-standalone.exe`
/ `cshift-<version>-linux-x64-standalone` - with the same toolchain embedded in it. Nothing to extract or add to `PATH`:
run it, and the first time it actually needs the toolchain (linking, or `using X from "header.h";`) it unpacks
itself once into a per-user cache directory (`cshiftc --clear-cache` deletes it, all versions). See
[packaging/make-standalone.sh](packaging/make-standalone.sh).

**Publishing a release:** push a `release/vX.XX` branch (e.g. `release/v0.32` → version `0.32`, tag `v0.32`). The
workflow [.github/workflows/release.yml](.github/workflows/release.yml) builds the compiler for both platforms, runs
the tests (including once more against the fully assembled archive), and publishes the release. Pushing to the same
branch again replaces the release. The branch has to contain the workflow file, so branch off from a commit at or
after this one. The archives themselves are built by [packaging/](packaging/). The release text lists the changes of
the version from [CHANGELOG.md](CHANGELOG.md) (its section, or "Unreleased" until that is renamed to the version).

## Building it

The compiler is built in three stages ([selfhost/build-release.sh](selfhost/build-release.sh)):

| Stage | What | Built by |
|---|---|---|
| 0 | an earlier release: the version in [selfhost/stage0.txt](selfhost/stage0.txt) | downloaded ([selfhost/fetch-stage0.sh](selfhost/fetch-stage0.sh)) |
| 1 | the self-hosted compiler (`cshc`) | stage 0 |
| 2 | the self-hosted compiler again: **the released `cshiftc`** (`build/stage2/cshiftc`) | stage 1 |

Stage 1 and stage 2 must generate identical LLVM IR for the compiler's own sources (the bootstrap check).
`fetch-stage0.sh` downloads stage 0 with the GitHub CLI (`gh auth login` once); `CSHIFT_STAGE0=<path>` uses a
`cshiftc` you already have instead. With any recent `cshiftc` at hand, `cshiftc build selfhost` alone builds the compiler.

### Windows (recommended: MSYS2)

```powershell
winget install MSYS2.MSYS2
winget install GitHub.cli    # then: gh auth login
# Once, in the "MSYS2 CLANG64" shell:
pacman -S --needed mingw-w64-clang-x86_64-clang mingw-w64-clang-x86_64-lld

.\build.ps1          # stages 1 and 2 into .\build\stage2\cshiftc.exe (downloads stage 0 once)
.\build.ps1 -Test    # and the tests
```

The compiler needs `clang` to compile and link; it looks for it in a `toolchain` folder next to itself, then in
`PATH`, then in `C:\msys64\clang64\bin` (or `%MSYS2_ROOT%\clang64\bin`); `--cc <path>` or `CSHIFT_CC` override it.

### Linux / macOS

```sh
bash selfhost/build-release.sh "$(bash selfhost/fetch-stage0.sh)" dev build/stage2   # stages 1 and 2
bash tests/run_tests.sh build/stage2/cshiftc
```

This needs `clang` (and `libclang` for C header imports) and, for linking, `build-essential`.

## Usage

```
cshiftc [options] file.cshift [more.cshift ...]   compile files into one program
cshiftc new hello                                 a new project: hello/cshift.json, hello/src/main.cshift
cshiftc run hello                                 build and run (without an argument: the cshift.json here or above)
cshiftc run -- input.txt                          the arguments after -- go to the program
cshiftc build                                     build only  ->  bin/<name>[.exe]
cshiftc build --backend wasm                      a WebAssembly module (WASI)
cshiftc build --target m68k-amigaos               an AmigaOS program
cshiftc publish                                   the program for the browser: bin/<name>.html, one file
cshiftc serve --open                              the page on http://localhost:8080/, rebuilt when a file changes
cshiftc check                                     report all errors, generate nothing (fast; used by the editor)
```

Every command and option: [docs/cli.md](docs/cli.md) (or `cshiftc --help`). All files of a program form one unit: types and functions can be used before their definition,
in any file. Errors are printed as `file:line:column: error: text`.

A project is described by a `cshift.json` (sources, output, libraries, per-platform settings; see
[docs/build.md](docs/build.md)). C libraries are used without hand-written declarations: `using Zlib from "zlib.h";`
imports the header as a namespace ([docs/ffi.md](docs/ffi.md)). Two complete examples with C libraries and VS Code
tasks: [demo-minifb/](demo-minifb/) (a MiniFB window), [demo-opengl/](demo-opengl/) (OpenGL 3.3 with GLFW) and
[demo-snake/](demo-snake/) (a game with GLFW and `glDrawPixels`). The last two also run in the browser
([docs/wasm.md](docs/wasm.md#games-in-the-browser)). A larger application: [cockpit/](cockpit/README.md), the Claude
Cockpit, a personal organizer with Claude as its assistant (System.Ui, System.Net.Http, threads; in German).

CShift also runs on the **Amiga**: `--target m68k-amigaos` builds an AmigaOS executable with CShift's own 68000
backend, AmigaOS libraries are imported from the NDK's SFD files (`using Gfx from "graphics_lib.sfd";`)
([docs/amiga.md](docs/amiga.md)). Demos: [demo-amiga-hw/](demo-amiga-hw/README.md) (copper raster bars, 50 frames per
second on an A500), [demo-amiga-gfx/](demo-amiga-gfx/README.md) (bouncing balls with the blitter, a sprite and text;
`Amiga.Screen`) and [demo-amiga-ndk/](demo-amiga-ndk/README.md) (a rotating cube in an Intuition window).

Larger programs in CShift: the [Ambermoon Tools](https://github.com/Pyrdacor/Ambermoon/tree/release/v1.12/Tools) (in the repository of the Amiga game Ambermoon) are ports of
its command line tools for the data files of the game (packing with LOB compression, editors, text and image tools,
the release creators) and of the libraries they use.

## VS Code

The `vscode-extension/` folder has an extension for `.cshift` files: syntax highlighting and snippets, the errors of the
program while you type, hover information and go to definition (from `cshiftc check`/`query`). Every release has it as
`cshift-vscode-<version>.vsix` — see [vscode-extension/README.md](vscode-extension/README.md).

## Tests

```
tests/run_tests.sh [path/to/cshiftc]      # or .\build.ps1 -Test
```

`tests/test.cshift`, the cases in `tests/cases/` (compiler errors, panics, features, standard library), the projects in
`tests/projects/`, and the self-hosting checks (the compiler rebuilds itself to the same IR). Details:
[docs/compiler.md](docs/compiler.md#tests).

## Known limitations

* The compiler reports all the errors of a run (up to 50) from its semantic pass ([docs/semantic-pass.md](docs/semantic-pass.md)).
  Generic bodies are checked once, but what depends on a type parameter only when they are instantiated, and a few
  errors (a missing `embed` file, some in code generation) still end the run.
* Reference counts of strings, arrays and containers are not atomic: threads get copies of strings, and share values
  only through `SharedPtr<T>` and `Mutex<T>` (whose values must be copyable between threads, so no containers yet).
* Lambdas capture read-only copies.
* Debug information (`-g`) is DWARF for gdb and lldb; there is no PDB for the Visual Studio debugger.
* More in [Todo.md](Todo.md).

## License

CShift (the compiler, the standard library and the documentation) is released under the [MIT License](LICENSE). The
toolchain in the release archives (clang, lld, libclang and, on Windows, MinGW-w64) keeps its own licenses.
