# {{NAME}}

A 2D game in [CShift](https://github.com/Robert-Schneckenhaus/CShift): a window with a picture of {{WIDTH}} x {{HEIGHT}}
pixels, drawn by the program and shown by [MiniFB](https://github.com/emoon/minifb). It runs on Windows, on Linux and
in the browser.

```
cshiftc run          # build and run: the arrow keys move the rectangle, Esc quits
```

## Building for each system

| System | Command | Result |
|---|---|---|
| Windows | `cshiftc build` (on Windows) | `bin/{{NAME}}.exe` |
| Linux | `cshiftc build` (on Linux; needs `libx11-dev`) | `bin/{{NAME}}` |
| Browser | `cshiftc publish` (on any system) | `bin/{{NAME}}.html`: one file with everything, it opens with a double click |

`cshiftc serve --open` shows the page in the browser and builds it again whenever a file changes.

The workflow `.github/workflows/build.yml` builds all three on GitHub with each push; the results are the artifacts
of the run.

## The project

| | |
|---|---|
| `cshift.json` | the project: its name, sources, output and `dependencies` ([projects](https://robert-schneckenhaus.github.io/CShift/)) |
| `src/main.cshift` | the game: the loop, the input, the drawing |
{{SOUND_ROW}}| `deps/minifb/` | MiniFB as a CShift library: `src/MiniFB.cshift` declares its functions, `c/` holds its C sources, which `cshiftc` compiles with the program (`cSources`) |
| `assets` in `cshift.json` | files the game reads at run time (levels, pictures): `cshiftc publish` puts them into the page |

The picture is an array of 32-bit pixels (`0xAARRGGBB`), `Width` x `Height` in `src/main.cshift`; the window shows it
`Scale` times as large and scales it when it changes its size. In the browser, `mfb_update_ex` waits for the next
frame of the page, so the loop stays an ordinary loop.
