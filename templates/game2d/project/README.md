# {{NAME}}

A 2D game in [CShift](https://github.com/Robert-Schneckenhaus/CShift): a window with a picture of {{WIDTH}} x {{HEIGHT}}
pixels, drawn by the program with `System.Graphics` of the standard library. It runs on Windows, on Linux and in the
browser.

```
cshiftc run          # build and run: the arrow keys move the rectangle, Esc quits
```

## Building for each system

| System | Command | Result |
|---|---|---|
| Windows | `cshiftc build` (on Windows) | `bin/{{NAME}}.exe` |
| Linux | `cshiftc build` (on Linux; the window needs X11 at run time, as every desktop has) | `bin/{{NAME}}` |
| Browser | `cshiftc publish` (on any system) | `bin/{{NAME}}.html`: one file with everything, it opens with a double click |

`cshiftc serve --open` shows the page in the browser and builds it again whenever a file changes.

The workflow `.github/workflows/build.yml` builds all three on GitHub with each push; the results are the artifacts
of the run.

## The project

| | |
|---|---|
| `cshift.json` | the project: its name, sources, output and `dependencies` ([projects](https://robert-schneckenhaus.github.io/CShift/)) |
| `src/main.cshift` | the game: the loop, the input, the drawing |
{{SOUND_ROW}}| `assets` in `cshift.json` | files the game reads at run time (levels, pictures): `cshiftc publish` puts them into the page |

The screen is an `Image` of `Width` x `Height` pixels (`src/main.cshift`), drawn with a `Canvas`; `window.ShowScaled`
shows it `Scale` times as large, with sharp pixels, and scales it when the window changes its size. `window.Update`
waits for the next frame (`SetFrameRate(60)`; in the browser the frames of the page), so the loop stays an ordinary
loop. The documentation of `System.Graphics` is in [graphics.md](https://github.com/Robert-Schneckenhaus/CShift/blob/main/docs/graphics.md).
