# Templates

[app/](app) is the template of a CShift program for a GitHub template repository ("Use this template"): what
`cshiftc new` makes (`cshift.json`, `src/main.cshift`, `.gitignore`), and in addition

* a README for the new repository,
* `.gitattributes` with `*.cshift linguist-language=C#`, so that GitHub counts the program in its language statistics,
* `.github/workflows/build.yml`: builds and runs the program on Linux and Windows with the standalone compiler of the
  latest CShift release (`gh release download`).

Published as its own repository and marked as a template:

```
gh repo create Robert-Schneckenhaus/cshift-app-template --public --source templates/app --push
gh repo edit Robert-Schneckenhaus/cshift-app-template --template
```

(`--source` needs the folder as a git repository of its own: `git init` in a copy of `templates/app` first.) The
template is published as [cshift-app-template](https://github.com/Robert-Schneckenhaus/cshift-app-template).

## game2d

[game2d/](game2d) is what `cshiftc new game2d` makes ([cli.md](../docs/cli.md#new-game2d)); cshiftc embeds it
(`selfhost/src/Driver/NewGame.cshift`), so a change here needs a new cshiftc.

* `project/`: the game. `{{NAME}}`, `{{WIDTH}}`, `{{HEIGHT}}`, `{{SCALE}}` and `{{SOUND_ROW}}` are filled in, the lines
  between `//#if audio` and `//#endif` are kept only with sound, `src/Sound.cshift` only comes with sound. `gitignore`,
  `gitattributes` and `workflow/build.yml` become `.gitignore`, `.gitattributes` and `.github/workflows/build.yml`.
* `minifb/`: becomes `deps/minifb`, MiniFB as a CShift library: `src/MiniFB.cshift` declares the functions, `c/` holds
  the C sources for Windows and Linux (`cSources`); [its README](game2d/minifb/README.md) says which and how to update
  them.

A new graphics library would be another folder next to `minifb/` and a choice in `GraphicsChoices`.
