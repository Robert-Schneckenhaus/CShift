# Changelog

The changes that matter to users of CShift, newest first. A release's section is also the text of its
[GitHub release](https://github.com/Robert-Schneckenhaus/CShift/releases). New entries go under **Unreleased**; when a
release is made, that heading becomes the version (`## [0.19] - 2026-10-02`).

## [Unreleased]

## [0.59] - 2026-12-13

### Language
- Function types can have `ref` and `const ref` parameters: `Action<ref Player>`, `Func<const ref Player, int>`. The
  function gets the caller's variable while it runs (`action(ref this)`), so a timed action can change the struct that
  runs it: `Action<ref Player> hide = p => p._visible = false;`. A lambda writes the parameter as `p` or
  `(ref Player p)`; functions with the same `ref` parameters convert too
  ([functions-and-delegates.md](docs/language/functions-and-delegates.md#parameters-by-reference)).
- In a method, a lambda's copy of `this` is read-only, as the docs always said: assigning a field (`_visible = false`)
  or calling a method that changes the struct is now an error instead of a change that is silently lost. The message
  points to a `ref` parameter.

### Compiler
- An error for a call that works on an array element and gets, with `ref`, what holds the array, when the callee may
  replace the array: `_objects[i].Update(ref this)` where an `Update` assigns `_objects` (directly or through a method
  it calls). The array's old storage, with the element, was freed while the call still worked on it, which damaged
  memory and crashed the program much later. The error names the cause and the ways out
  ([expressions.md](docs/spec/expressions.md#member-access-and-calls)).
- `cshiftc run` says when the program crashed, instead of ending without a word: `error: 'bin\game.exe' crashed:
  access violation (0xC0000005)` (also a stack overflow, heap corruption, a segmentation fault, ...).
- A program that crashes on Windows, Linux or macOS writes `crash: <what>` and the stack trace of the crash, like a
  panic: `crash: access violation (0xC0000005)`, `  called from src/Level.cshift:291:32 in Level.Update`, ... Also
  for a stack overflow ([runtime.md](docs/spec/runtime.md#crashes)).
- A struct can implement an interface whose type argument is a union that has the struct as a member
  (`struct Menu : IScreen<Screens>` with `union Screens : IScreen<Screens> { Menu, Level }`), in any order of the
  declarations. It was reported as "struct 'Menu' contains itself by value", although an interface adds nothing to the
  layout.
- A constraint on a type whose interfaces are still being resolved waits for them: `struct Menu : IScreen<Menu>,
  IKeeper<Slot<Menu>>` with `struct Slot<T> where T : IScreen<T>` was reported as "type 'Menu' does not satisfy the
  constraint", because `Slot<Menu>` was checked before `Menu` had its interfaces (the same with a union).

### Standard library
- `Process.Run` gives 128 + the signal for a program that a signal ended on Linux and macOS (139 for a segmentation
  fault), like the shell, instead of the signal's number.

### Tools
- Building the compiler from source starts from cshiftc 0.58 (`selfhost/stage0.txt`), and its own sources name the
  namespaces of the split standard library (`using System.IO;`, `System.Diagnostics`, `System.Text`,
  `System.Threading`), which 0.32 did not have. Without them, 0.60 would no longer build the compiler.
- `selfhost/build-release.sh` puts `selfhost/version/version.txt` back byte for byte; on Windows the file showed up as
  changed after every build (its line break had become LF).

## [0.58] - 2026-12-09

### Compiler
- A warning for `is ref` on a local variable that is a copy of an array element, a field or another variable
  (`var tile = _tiles[i]; if (tile is ref TileAnimation a) ...`): the change would go to the copy. It names the place
  to write instead (`_tiles[...] is ref TileAnimation a`).

### Standard library
- Drawing with `Canvas` on a transparent image (a layer that is drawn over something else later) keeps smooth edges
  smooth: a circle's rim becomes partly transparent in its own color instead of dark and opaque, and a half
  transparent color over a transparent pixel stays half transparent.
- `Canvas.Background`: what `CutRect`, `CutCircle` and `CutOutsideCircle` leave where they cut. Transparent by default
  (holes in a layer); on the screen itself, where transparency shows nothing, `canvas.Background = Color.Black()` makes
  them paint black (with a smooth edge).

## [0.57] - 2026-12-09

### Language
- `is ref` and `is const ref` also work on an `Optional<T>`: `if (Anim is ref TileAnimation a) a.Update(seconds);`
  changes the value inside the field instead of a copy (on an `Optional` of a union, `is ref M m` binds the member)
  ([types.md](docs/spec/types.md#optional)).
- `is not ref` binds like `is not`: `if (tiles[i] is not ref TileAnimation a) continue; a.Update(seconds);`.

### Standard library
- `Canvas.CutRect`, `Canvas.CutCircle` and `Canvas.CutOutsideCircle` cut shapes out of an image: the pixels become
  transparent (a circle with a smooth edge). A dark layer with a hole drawn over the scene gives the light of a torch;
  `CutOutsideCircle` leaves a round picture ([graphics.md](docs/graphics.md)).

## [0.56] - 2026-12-09

### Language
- `is ref` and `is const ref` bind a member of a union by reference: `if (tiles[i] is ref TileAnimation anim)
  anim.Update(seconds);` changes the member inside the array instead of a copy. The union must be a variable, a field
  or an element of an array; the variable that holds it cannot be assigned while the binding exists
  ([declarations.md](docs/spec/declarations.md#unions)).

### Standard library
- `Canvas.StrokeCircle(cx, cy, radius, width, color)` draws the outline of a circle with smooth edges, inside the
  radius: with `FillCircle` of the same circle it makes a circle with a border ([graphics.md](docs/graphics.md)).

## [0.55] - 2026-12-09

### Compiler
- A panic shows a stack trace: after `at ...` a line `called from file:line:column in Function` for every function of
  the program that is still running, with the place of its call (per thread; the standard library has no lines of its
  own). It costs about 5 % in the compiler itself (many small calls); `--no-stack-trace` or `"stackTrace": false` in
  `cshift.json` turns it off ([runtime.md](docs/spec/runtime.md#panics)).

### Standard library
- `Canvas.DrawImage` and `SpriteSheet.Draw` turn an image by quarter turns: `canvas.DrawImage(tiles, tile, x, y,
  Rotation.Right90)`, also combined with `Flip` (mirrored first, then turned) and scaled to a target rectangle
  ([graphics.md](docs/graphics.md)).

### Tools
- `"usings"` in `cshift.json`: namespaces that every file of the project uses, as if each began with `using <name>;`
  (`"usings": ["System", "System.Drawing", "System.Graphics"]`). A library's `usings` apply to its own files only.
  `cshiftc new` writes `"usings": ["System"]`, `cshiftc new game2d` the namespaces of the game (its files have no
  `using` lines any more) ([projects.md](docs/language/projects.md)).
- `cshiftc <command> --help` (or `-h`) shows the usage of the command and the options instead of an error
  (`cshiftc run --help`, `cshiftc new game2d --help`); after `--` it stays an argument of the program.

## [0.54] - 2026-12-09

### Language
- `is not` with a binding can be an operand of `||`: `if (GetTile(x, y) is not TileInfo upper || upper.GetType() !=
  TileType.Platform) return;` uses `upper` in the operands after it, in the `else` branch, and after the `if`
  ([error-handling.md](docs/language/error-handling.md)).
- An ignored `Error<T>` stays a warning up to 0.59 (not 0.54 as announced): it is an error from 0.60 on.

## [0.53] - 2026-12-08

### Language
- **An ignored `Error<T>` is a warning** (an error from 0.54 on): `Save();` or `list.ForEach(x => Save(x))` would let a
  failure go unnoticed. Pass it on with `try`, check it with `is`, or drop it on purpose with the new `_ = Save();`
  ([error-handling.md](docs/language/error-handling.md)). `Dictionary.Add` returns an error for a duplicate key;
  `dict[key] = value` sets it either way.
- **Breaking:** a method that changes the element, called on `list[i]` (a copy from an indexer of a List, SlotMap,
  Dictionary or your own struct), is an error: the change was lost silently. `ref list[i]` explains the same.
  Read the element into a variable, change it, and store it back; array elements still change in place
  ([arrays-strings-collections.md](docs/language/arrays-strings-collections.md)).
- `foreach (ref var x in c)`: the loop variable is the element itself, so `x.Update(dt)` or `x.Hp -= 1` changes the
  collection without a copy; `foreach (const ref var x in c)` reads without a copy. For arrays, `Slice<T>` and
  `Fixed<T, N>` (`const ref` also for `ReadOnlySlice<T>`); a `List<T>` is an error, since its storage can move while
  the loop runs ([statements.md](docs/spec/statements.md)).

## [0.52] - 2026-12-08

### Language
- An `Optional<T>` compares with a value of `T` and with another `Optional<T>` (`==`, `!=`): `color == Color.Red` is
  `true` when `color` has that value ([error-handling.md](docs/language/error-handling.md)).
- Constant slices can hold constant slices: `const ReadOnlySlice<ReadOnlySlice<uint32>> Palettes = [Dusk, Day, [0xff03040b]];`
  (also deeper). Indexing and `Length` work in constants as well. A slice used as an element of a slice of numbers
  says to spread it with `..` ([constants-and-globals.md](docs/language/constants-and-globals.md)).
- `embed("dir/*.bin")` as `const ReadOnlySlice<ReadOnlySlice<uint8>>` gives the bytes of every matching file, sorted by
  name.

### Standard library
- A program that names e.g. `File` with only `using System;` still compiles in this release, with the warning that
  names the `using` to add. The `using` is required from 0.60 on.

## [0.51] - 2026-12-06

### Standard library
- A program that names e.g. `File` with only `using System;` still compiles in this release, with the warning that
  names the `using` to add (`System.IO`, `System.Text`, ...). The `using` is required from 0.52 on, not from 0.51.

### Language
- The `if` branch of `if (x is not T v)` can assign `v` (`v = value;` directly in the branch): then `v` is assigned
  after the `if` as well, also when the branch completes ([error-handling.md](docs/language/error-handling.md)).

## [0.50] - 2026-12-04

### Standard library: namespaces
- **Breaking: `System` is split up.** Files and streams are in `System.IO` (`File`, `Directory`, `Path`, `FileStream`,
  `StreamReader`, `StreamWriter`, `SeekOrigin`, `IoError`), text in `System.Text` (`Encoding`, `EncodingError`,
  `Regex`, `RegexMatch`, `RegexError`), JSON in `System.Json` (`Json`, `JsonValue`, `JsonKind`, `JsonError`), threads
  in `System.Threading` (`Thread`, `Mutex`, `SharedPtr`), and `Process` and `Stopwatch` in `System.Diagnostics`. The
  collections, `StringBuilder`, `DateTime`, `TimeSpan`, `Random` and `ParseError` stay in `System`
  ([stdlib.md](docs/stdlib.md)).
- **Migration:** add the `using` of the namespace, e.g. `using System.IO;`. For this release, a program with only
  `using System;` still compiles. The compiler warns once per file and namespace: `'File' is in System.IO now: add
  'using System.IO;'`. From 0.51 on, the `using` is required.
- `File.ReadAllLines(path [, encoding])` and `File.WriteAllLines(path, lines [, encoding])`. Lines are returned
  without their line breaks (`\n` or `\r\n`); a final line break does not add an empty line. Each written line ends
  with `\n`.

### Language and library
- `Index()` on arrays, slices and `List<T>` gives each element with its index in a `foreach`:
  `foreach (var (i, name) in names.Index())`. It is a cursor (`IndexCursor<T>`, `ListIndexCursor<T>`) that allocates
  nothing; nested loops name their indices themselves. Methods of arrays and slices that the compiler does not have
  built in are now looked up in the standard library (namespace `ArrayMethods`), the way the methods of strings are.

### Fixed
- `if ... else if ... else` with a `return` in every branch failed to build with "not all code paths of 'F' return a
  value" (`cshiftc check` did not report it); it returns on all paths now.

## [0.45] - 2026-12-03

### 2D graphics
- **`System.Drawing`** ([graphics.md](docs/graphics.md)): the basic types `Color`, `Point`, `Size`, `Rect` and
  `Vector2`, shared by System.Image, System.Graphics and System.Ui. `Color` has new members (`FromRgb(0xRRGGBBu)`,
  `FromHsv`, `WithAlpha`, `Lerp`, `Scale`, `Over`, named colors such as `Red()` and `Orange()`), `Rect` has
  `FromEdges`, `Center`, `Union`, `Offset`, `Shrink` and `Contains(rect)`.
- **`System.Graphics`**: the window, the input and the drawing, for games as well as for System.Ui, which is now built on
  it. New for games: `Window.SetFrameRate(fps)` and `Window.DeltaTime()` (a steady frame rate; in the browser the
  page's frames set the pace), `Window.ShowScaled(image[, Scaling])` (a small picture shown with sharp pixels, whole
  factors, fit or stretched), `Window.ToScreen`, `Input.IsDown(key)`, `JustPressed`, `JustReleased` and
  `MousePosition()`, `Canvas.DrawImage` with `Flip`, pixel-exact `Plot`, `PixelLine`, `PixelCircle` and
  `FillPixelCircle`, `SpriteSheet`, the font `Font.Tiny5x7()` and fonts of your own with `Font.Parse`.
- **Breaking:** the types moved to the new namespaces, so programs add `using`s and rename two types:
  `Color` (from System.Image) and `Rect` (from System.Ui) are in `using System.Drawing;`; `Window`, `Canvas`, `Font`,
  `Key`, `KeyModifiers`, `Cursor` and `Clipboard` are in `using System.Graphics;` (System.Ui keeps `Ui`, `Theme`, the
  widgets and `UiCommand`); `UiInput` is now `Input`, and `UiError` is `WindowError`. A program with a Ui typically needs
  `using System.Drawing; using System.Graphics; using System.Ui;`; the compiler names the missing type.
- `cshiftc new game2d` draws with System.Graphics instead of MiniFB: the project has no dependencies any more (no
  `deps/minifb`, no X11 headers on Linux), and the question for the graphics library and `--graphics` are gone
  ([cli.md](docs/cli.md#new-game2d)).

### Fixed
- `foreach (var i in a..b)` could produce LLVM IR that clang rejects ("is not a basic block"), depending on how many
  loops and labels a function had before it (seen for wasm32-wasi).

## [0.44] - 2026-12-03

### Language
- Relational patterns: `hour switch { >= 5 and < 6 => 60, >= 6 and < 18 => 0, _ => 0 }`, `case >= 'a' and <= 'z':`,
  `if (hour is >= 9 and < 17)`. `<`, `<=`, `>`, `>=` compare numbers, `char`s and enums; `and`, `or`, `not` and
  parentheses combine patterns ([basics](docs/language/basics.md), [spec](docs/spec/expressions.md#relational-patterns)).
- Constants in structs: `struct Png { const int HeaderSize = 16; }`, used as `Png.HeaderSize`, and by the name alone
  inside of the struct (methods, its other constants, the types of its fields). `_Name` is private to the struct
  ([constants](docs/language/constants-and-globals.md#constants-in-structs)).

### Projects
- `"gui": true` in `cshift.json` (or `--gui`): on Windows a program of the GUI subsystem, which starts without a
  console window, for games and programs with a window ([build.md](docs/build.md)). Started from a console, its
  output still goes there. On Linux and in the browser nothing changes.
- `cshiftc publish` with an own page: `"page": "web/page.html"` (or `--page`) puts the program into a page template
  of the project, at `{{program}}`; `{{name}}` is the name of the program ([wasm.md](docs/wasm.md#an-own-page)).

## [0.43] - 2026-12-02

### Projects
- `cshiftc new game2d` ([cli.md](docs/cli.md#new-game2d)): a 2D game with a window, after a few questions (the name,
  the folder, the graphics library, sound, the size of the picture; Enter takes the default, options such as
  `--audio system` or `--yes` answer them in advance). The game draws a picture of pixels that
  [MiniFB](https://github.com/emoon/minifb) shows; a rectangle moves with the arrow keys. It builds for Windows and
  Linux (`cshiftc build`) and for the browser (`cshiftc publish`, one HTML file), and a GitHub workflow builds all
  three. Sound comes from `System.Audio`.
- `cSources` and `cFlags` in `cshift.json` ([build.md](docs/build.md)): C sources that clang compiles and links with
  the program, also from libraries and per platform. The objects are kept in `obj/c/<target>/` and only compiled again
  when a source, a header or the options change. A library can bring its C code instead of prebuilt libraries per
  platform (`deps/minifb` of `new game2d` does).

### WebAssembly
- MiniFB in the browser: `web/cshift.js` provides its functions on the `<canvas>` (`mfb_open_ex`, `mfb_update_ex`,
  the key and mouse buffers and callbacks, the timers), and `mfb_update_ex` suspends the program until the next frame
  like `glfwPollEvents` ([wasm.md](docs/wasm.md#minifb)).

## [0.42] - 2026-12-02

### User interfaces
- `Window.SetDarkFrame(dark)`: the title bar and the borders of the window in dark colors (Windows 10 20H1 and 11,
  `DWMWA_USE_IMMERSIVE_DARK_MODE`); elsewhere it does nothing. `Window.SystemPrefersDark()`: whether the user chose
  dark apps in the settings of Windows (`null` where it is not known) ([ui.md](docs/ui.md#themes)).

### Processes
- `Process.ExecutablePath()`: the full path of the running program (Windows: `GetModuleFileNameW`, Linux:
  `/proc/self/exe`; null on macOS for now, WebAssembly and AmigaOS).
- `Process.RunCapture` in a thread no longer blocks `Console.ReadLine` and `Process.Run` of the main thread: it held
  the lock of the pipe's C stream while it waited for output, and their `fflush(NULL)` waited for that lock, so a
  command that waited for the main thread never ended. The pipe is now read from its file descriptor.

### Network
- `System.Net.Http` ([stdlib](docs/stdlib.md)): HTTP and HTTPS requests. `Http.Send(request)` with an `HttpRequest`
  (method, URL, headers, body, time limit) gives an `HttpResponse` (status, headers, body) or an `HttpError`
  (`InvalidUrl`, `CannotResolve`, `CannotConnect`, `Timeout`, `Failed`, `NotSupported`); `Http.Get`, `Http.Post`,
  `Http.ParseUrl`, `Http.Escape`. Windows: WinHTTP (TLS, the certificates and the proxy of the system); Linux: libcurl,
  loaded when the first request is sent. Redirects are followed, compressed bodies decompressed. Nothing global is
  kept, so requests can be sent from `thread` functions (a window stays responsive). macOS, WebAssembly and AmigaOS
  report `NotSupported` for now.

### Containers
- `SlotMap<T>` ([collections](docs/language/arrays-strings-collections.md#slotmapt-handles-instead-of-references)):
  elements reached by `Handle<T>` (place and generation) instead of references or indices. A handle to a removed
  element stays invalid also after its place was reused (`map[h]` panics, `TryGet`/`Contains` ask); `Add`, `Get`,
  `Set` and `Remove` take constant time. Units and their targets, nodes and their parents point at each other without
  a reference cycle. `map[h].Field` reads the field in place, `foreach (var (handle, value) in map)` enumerates,
  handles work as `Dictionary` keys.

### Errors
- Errors know where they came from ([error handling](docs/language/error-handling.md#where-an-error-comes-from)):
  `e.Where` is `"path:line:column in Function"` of the `error(...)` that made it, kept when `try` passes it on. An
  error of the standard library gets the place of the first `try` in the program that passes it on. `Error<int> Main()`,
  `try` in `int Main()` and failed tests print `  at <where>` under the message. The place is a string literal, so it
  costs nothing at run time (an `Error<T>` is one pointer larger).
- `Error<int> Main()` and `try` in `int Main()` released no message when they failed (`--arc-stats` reported a block).

### Iteration
- `foreach (var i in 0..n)`: the integers from 0 to n - 1, in the common type of the bounds (`0..count64` counts in
  `int64`); the bounds are evaluated once.
- `foreach` over a `Dictionary<K, V>` (entries as tuples `(Key, Value)`: `foreach (var (name, age) in ages)`) and over
  a `HashSet<T>`, without allocating an array. A struct is iterable with `GetEnumerator()` returning a cursor, or as a
  cursor itself with `bool MoveNext()` and `T Current()` ([statements](docs/spec/statements.md)). `GetEnumerator()`
  comes before `Count()`/`Get(int)`, which fixes `foreach` over a `Dictionary<int, V>` (it used to call `Get` with
  positions as keys).

### Threads
- Arrays and the containers of the standard library (`List<T>`, `Dictionary<K, V>`, `HashSet<T>`, structs that hold
  them) can be passed to `thread` functions ([threading](docs/language/threading.md)): the thread gets its own copy.
  Where the argument is the last use of a variable or a temporary, it is handed over without a copy if nothing else
  refers to its blocks (checked at run time) - no keyword, the result is the same either way.
- `Mutex<T>` can hold arrays and containers (every access copies them).

### Switch expressions
- `subject switch { pattern => value, ... }` ([spec](docs/spec/expressions.md#switch-expressions)): the first arm whose
  pattern matches gives the value. The patterns are those of `case` labels (values, union members `Circle c`, `int v`,
  `null`, `error e`, error codes), `_` matches the rest and comes last. Without `_` the arms must name every case of an
  enum, a union, an `Optional<T>` (value and `null`) or an `Error<T>` (value and failure, or every code); a value that
  is still not named (an enum value without a name) panics. The arms take the target type, or have a common type like
  `?:`. `a + b switch { ... }` switches over `b`.

### Tests
- `test "name" { ... }` beside the code it checks, and `cshiftc test` ([docs/language/testing.md](docs/language/testing.md)):
  every test runs in a process of its own, so a panic ends only its test; failed tests are reported with their place,
  the panic or error and their output; `--filter <text>`; exit code 1 when a test failed. The body is an `Error<void>`
  function (`try` works, an error fails the test). Builds leave the tests out; `cshiftc check` and the editor check
  them. `test` is a contextual keyword.
- `Assert.Equal`, `NotEqual`, `True`, `False`, `Near`, `Fail` (stdlib/assert.cshift): a failed check panics with both
  values and the line of the test.

### Language
- Tuples ([docs/language/tuples.md](docs/language/tuples.md)): `(int, string)` is a type, `(1, "a")` a value of it,
  `t.Item1`, `t.Item2` its values. A function can return several values (`return (lo, hi);`), a `List<(string, int)>`
  holds pairs, a `Dictionary<(int, int), T>` uses two numbers as its key. A tuple value takes the types of the
  declaration, parameter or return value it is used as (`(int64, uint8) t = (1, 2);`), otherwise the types of its
  values. Tuples are structs of the standard library (`Tuple2` to `Tuple7`, stdlib/tuple.cshift): copied by value, no
  allocation, with `Equals`, `GetHashCode` and `ToString` (`$"{t}"` prints `(1, a)`); messages name them
  `(int32, string)`.
- Tuple names: `(int Count, string Name) Stats()` makes `s.Count` and `s.Name` (besides `Item1`, `Item2`);
  `(Width: 4, Height: 5)` is a value with names. Tuples with the same value types convert to each other whatever their
  names.
- `==` and `!=` compare tuples value by value (`if (Stats() == (3, "abc"))`; a tuple written out compares its values as
  written, so `entry == ("ann", null)` works).
- Deconstruction: `var (lo, hi) = MinMax(values);`, `(string name, int age) = entry;`, `(a, b) = (b, a);` (the tuple is
  complete before anything is assigned, so this swaps), `(p.X, p.Y) = t;`, `_` for a value that is not needed, and
  `foreach (var (name, age) in people)`.

### System.Ui
- Trees: `ui.TreeNode(label, selected)` (an arrow that opens and closes the node, Right and Left with the focus; the Ui
  keeps whether it is open, `ui.SetTreeOpen(label, open)` sets it), `ui.TreeLeaf(label, selected)` and `ui.Indent()`
  for the children.
- Splitters: `ui.Splitter(id, ref size, min, max)` between the columns of a row changes the width of the column before
  it, under a widget of a column a height; the arrow keys move it by 8 pixels.
- Tabs: `using (ui.TabBar()) { ui.Tab("Map", ref tab, 0); ... }`.
- The mouse pointers `Cursor.ResizeColumn` and `Cursor.ResizeRow` (Windows, X11, the browser).
- `UiInput.Held`: the keys held down at the end of the frame (Windows, X11, the browser; losing the focus lets them go).
  A game that runs in a Ui (an editor that plays its game) walks while an arrow key is held. In the browser it needs
  the new web/cshift.js; an older one reports no keys held.

## [0.41] - 2026-10-25

### Amiga
- Fields with the m68k backend: a field read again after it was read or written is not loaded again when nothing on
  the way can write it (no call but runtime functions that write no fields, no store but to a local variable, to an
  element of an array of integers or to another field). The array of `this.items[i]` is loaded
  once for several elements, also after a store to one of them. Packing Ambermoon data with LOB takes 4.7 % fewer
  cycles.

## [0.40] - 2026-10-24

### Amiga
- Faster counted loops with the m68k backend (`for (var i = 0; i < a.Length; i += 1)` and the like):
  - the bounds check of `a[i]` goes away where the loop condition proves it (`i` starts at a value that is not
    negative and only grows);
  - an element of an array that does not change in the loop is reached through an address register that moves on by
    the element size each round (`move.w d4,(a4)+`);
  - the test of the loop is repeated at its end, so a round ends in one branch, and a counter that only counts the
    rounds becomes a `dbra` (any count: the high word is counted when the low word ends);
  - with `-O2`/`-O3`, a short body without branches (one to three instructions) becomes a jump tower: 16 (or 8)
    copies, entered in the middle so that the first pass does the rounds left over, then 16 rounds per `dbra`;
  - an integer that would get an address register takes the data register of a value used less instead, and a
    constant byte or word is stored as an immediate (`move.b #7,(a5)+`).

  Filling a `uint16[]` takes about 9 cycles per element instead of about 75: a program that clears a 10 KB bitplane
  and fills 320-pixel rows runs in 4.9 instead of 51 million cycles (0.38).
- Structs with the m68k backend: reading a field of a slice or a struct no longer copies all of it into the frame
  first, a slice or struct parameter that the function does not assign is read where it is, and its fields are read
  once (before a loop that uses them, so `i < data.Length` makes a counted loop of a loop over a slice). Unpacking
  928 KB of Ambermoon data with LOB (the decoder reads a `ReadOnlySlice<uint8>`) takes 245 instead of 341 million
  cycles.
- Registers with the m68k backend: a function whose code needs neither `d2` nor `d3` (no 64-bit arithmetic, no
  product but by a small constant, no division) keeps values in them too; the uses on the ways out of a loop (an error
  returned, a failed check) no longer count as uses in the loop; pointers and integers that got the other kind of
  register swap them; a value holds its register only in the blocks where it lives (a value that lives before and
  after a loop but not in it leaves the register to the loop), and a comparison or an overflow check that only decides
  the branch after it no longer takes a register. Unpacking 928 KB of Ambermoon data takes 177 million cycles (245
  before).
- Copies within an array with the m68k backend, as in an LZ decoder (`while (to < stop) { d[to] = d[from]; to += 1;
  from += 1; }` after `from = to - offset` and `if (from < 0 || stop > d.Length) ...`): both bounds checks go (facts
  combine through other values, a branch on `c1 || c2` tells both outcomes, and two variables stepped together keep
  their difference), both elements are reached through walking address registers, `from` is not stepped when nothing
  reads it afterwards, the counter becomes a `dbra` count also when it is read after the loop (its value `n` is
  stored on the way out), and a byte moved through `d0` that nothing reads afterwards is moved memory to memory:
  `move.b (a3)+,(a4)+` and `dbra` (in a jump tower with `-O2`). Unpacking 928 KB of Ambermoon data takes 149 million
  cycles (177 before).
- Loops over the bits of a byte and their literal bytes with the m68k backend (the LOB decoder of Ambermoon:
  `for (var bit = 0x80; bit != 0 && to < d.Length; bit >>= 1)`): the test of such a loop is repeated at the end of the
  round (`asr.l #1,d3` / `bne`), what `c1 && c2` in a loop's test says reaches its body, a variable that only grows in
  a loop keeps its lower bound there (a bounds check less for `data[at]`), a value that lives through a part of the
  loop that needs its register is kept in its slot only there, and a pointer and an integer exchange their registers
  together with the values next to them. Fixed: a loop of one block made all blocks before it count as being in a
  loop for the register weights. Unpacking 928 KB of Ambermoon data takes 118 million cycles (149 before).
- Bytes changed in memory with the m68k backend (the JH crypt of Ambermoon: `data[i] = (uint8)(data[i] ^ k)`): the
  operation is made where the byte is (`eor.b d2,(8,a2,d4.l)`; also and, or, add, sub on bytes, words and longs), an
  index plus a constant is part of the address (`data[i + 1]`: `(9,a2,d4.l)`), a passed bounds check tells that the
  index is not negative and below the length (and `i < n - 1` that `i + 1 < n`: the second check goes), a while loop
  whose exit reads the variable it tests is rotated too, and a copy, an operation and a copy back is the operation.
  Unpacking Ambermoon's Floors.amb takes 9.3 instead of 10.7 million cycles.
- Pointer code with the m68k backend (`unsafe`: `while (src < end) { *dst = *src; dst += 1; src += 1; }`): a pointer
  that got a data register takes the address register of an integer instead (`move.b (a5)+,(a3)+`), a pointer is
  compared where it is (`cmp.l a2,a5`), `(0,a3)` is `(a3)`, `lea` goes straight into the register that keeps the
  address, a test of one bit is a `btst` (`btst #7,d7` instead of a copy and an `and.l #128`), and `x / 1` and `x % 1`
  need no division. The LOB decoder of Ambermoon with a fast path through pointers unpacks Floors.amb in 8.0 instead of
  9.3 million cycles and monster.amb in 81 instead of 118 million.
- Loops and narrow values with the m68k backend:
  - a loop over `a[i]` from a start that may be negative, where `i` only grows (`while (i < a.Length - 1) { ... i += 2; }`):
    the block before the loop asks once whether `i < 0` (then the loop's test and the check run as before, with the
    same panic), so the loop itself needs no bounds check;
  - `(x << 4) + x + 87 & 0xffff` (or `& 0xff`) is computed in 16 (8) bits: `lsl.w`, `add.w`, `add.w #87`, and a
    `moveq #0` / `move.w` for the result instead of an `and.l #65535`; 8- and 16-bit add, sub, and, or, xor and shifts
    use the operation of their size;
  - a counted loop from a known start (`for (var n = 0; n < 8; n += 1)`) gets its count as a constant, and the start
    is not stored when nothing reads it;
  - `p - x` on pointers is a `sub.l x,a4` (not a negation and an add), and an index in a register is added from there;
  - a branch to the end of a round (`bra` to `lsl.l #1,d7` / `dbra`) is a copy of that end (with `-O2`/`-O3`);
  - a byte loaded and zero-extended goes straight into its register (`moveq #0,d6` / `move.b (a5),d6`).

  Unpacking Ambermoon's monster.amb takes 72 instead of 81 million cycles on a 68000, Floors.amb 7.1 instead of 8.0
  million; its JH crypt takes about 125 instead of 162 cycles per two bytes.
- The bits of a byte with the m68k backend (`if ((header & 0x80) != 0) ... header <<= 1`, as in an LZ decoder): a
  register that is only tested by its bit 7 and shifted left by one is tested by `add.b d7,d7` / `bcc` (the carry is
  the bit, and the byte is shifted at once), and the shifts go: 4 cycles a bit instead of 20. Unpacking Ambermoon's
  monster.amb takes 66 instead of 72 million cycles on a 68000, Floors.amb 6.8 instead of 7.1 million.
- The arguments of an AmigaOS program: in quotes, `*` escapes as for ReadArgs (`**` is `*`, `*"` is `"`, `*N` a line
  break, `*E` escape), so `"x**y"` is `x*y` and `"say *"hi*""` is `say "hi"` (both were taken as they stood). vamos
  and the shell quote arguments with these characters that way. A test runs a program with such arguments under vamos.
- Short counted loops with the m68k backend (`for (var k = 0; k < length; k += 1)` with `length = (x & 15) + 3`):
  - where the bound's values are known (a range), the test before the loop is decided when it holds for all of them,
    and a count below 65536 is a 16-bit count that ends in a plain `dbra` (no `swap`/`sub.w`/`bcs` for the high word);
  - a value stored into a variable is computed in its register also when it is used again before the variable
    changes (`from = dst - x; if (from < start)`);
  - Peephole: a byte parked in an address register is loaded where it is used, a copy of `d0` into an address
    register that one instruction reads is left out (`sub.l %d0,%a3`), and `add.l #3` / `sub.l #1` on a register is
    one `add.l #2`.

  Unpacking Ambermoon's monster.amb takes 59 instead of 66 million cycles on a 68000, Floors.amb 6.6 instead of 6.8
  million.
- More registers with the m68k backend: a function whose only divisions are by 1 or powers of two (`(int)(p - q)`
  divides by `sizeof(uint8)`) and whose checked products are by powers of two (`8 * 18`) keeps values in `d2` and `d3`
  too. The bits of a byte are tested with `add.b` also where the register holds other values elsewhere (that no test or
  shift reaches), a pointer moved on in a data register is an `addq.l`/`lea` on its address register, and an operation
  through `d0` into another register is made there. Unpacking Ambermoon's Floors.amb takes 6.5 instead of 6.6 million
  cycles on a 68000.
- Loops from one array into another with the m68k backend (`data[i] = (uint8)(source[i] ^ k)` with
  `data = new uint8[source.Length]`):
  - the length of `new T[n]` is `n`, so `i < data.Length - 1` also proves `source[i]` and `source[i + 1]` (both
    bounds checks go), and `i += 2` cannot overflow where `n >= 0` was tested before;
  - a byte made of narrow operations is computed as a byte (`eor.b %d3,%d0` instead of `moveq #0` and `eor.l`);
  - Peephole: a value parked in another register while the other operand is computed stays where it is, the
    operation of `x[i] ^= k` in memory (`eor.b %d3,(8,%a2,%d4.l)`) is also found with a byte operation and with
    instructions on other registers between the load and the operation, and the code behind a call that does not
    return (a panic) no longer counts as a way that reads a register.

  Such a loop (two bytes per round) takes a third fewer instructions.
- Walking pointers with the m68k backend in loops that step by more than 1 (`index += 2`, up to 16) and for the
  elements after i's (`data[index + 1]`: `(1,%a4)` from the walking address), and a run of accesses one after the
  other through it before its step becomes `(aN)+` with any operation (`eor.b %d3,(%a4)+` / `eor.b %d2,(%a4)+`
  instead of `(8,%a2,%d4.l)` twice). Unpacking Ambermoon's Floors.amb (its JH crypt) takes 5.44 instead of 5.61
  million cycles on a 68000.
- A loop that steps by more than 1 and whose counter only counts the rounds once its addresses walk (and that is
  left only through its test) is tested by the walking address (`cmp.l %a3,%a4` / `bcs`): the counter's step goes,
  the end address is computed once before the loop, and the counter's value after the loop is computed on the way
  out. Unpacking Ambermoon's Floors.amb takes 5.32 instead of 5.44 million cycles on a 68000.
- Short copy loops with the m68k backend (`-O2`/`-O3`): a `move.b (%a3)+,(%a2)+` / `dbra` loop whose count is
  `(x & m) + c` (an LZ match of `(first & 15) + 3` bytes) jumps into `m + c + 1` copies of the move (at most 64): 12
  cycles a byte instead of 22, and 32 once to get there. Peephole:
  - `and.l #65280` / `moveq #0` / `move.b EA` / `or.l` is `move.b EA` into the masked register (its low byte is 0);
  - a zero-extended byte shifted by up to 7 and masked is shifted and masked in words (`lsl.w`, `and.w`);
  - `move.l %d7,%d5` / `and.l #15,%d5` is `moveq #15,%d5` / `and.l %d7,%d5`;
  - up to three operations through `d0` into another register are made there;
  - d1 counts as a result of the function at its `rts` only when the result takes 8 bytes.

  Unpacking Ambermoon's monster.amb takes 36.7 instead of 42.8 million cycles on a 68000, Floors.amb 5.19 instead of
  5.32 million.
- `tools/amiga/profile.py`: `--ram` (the memory of the Amiga, 8 MB by default; vamos alone has 1 MB), and the
  options of the program are its own (vamos took `-c1`, `-v` or `-x` for itself).
- `tools/amiga/profile.py`: `--callers NAME` lists the functions that call the functions whose name contains `NAME`,
  with the calls and the instructions run for them (`--callers memcpy`: who copies how much).

### Standard library
- `File.ReadAllBytes` reads a file into an array of its size (it asks for the size first) and returns that array,
  instead of reading into a buffer that doubles from 4 KB and copying the bytes into the result at the end. A file
  that cannot tell its size (a pipe) is read as before. Unpacking Ambermoon's monster.amb (a 500 KB file) takes 46
  instead of 52 million cycles on a 68000.

### Fixed
- `b ? [1, 2] : [3]` (a collection expression in both branches of a conditional) no longer stops the compiler with an
  internal error: the first collection becomes an array of its element type and the second converts to that array.

## [0.39] - 2026-10-21

### Tools
- VS Code: **renaming** (F2) of variables, parameters, fields, functions, methods, types, enum members, constants and
  globals, in all files of the program. The declaration is renamed too, so are the field names of initializers
  (`Point { X = 1 }`), and a method of an interface goes together with the methods of the structs that implement it
  (and the other way round). Names of the language and of the standard library cannot be renamed, the new name must not
  be a keyword or a built-in type, and when a file changed since the compiler looked at it, nothing is renamed.
- `cshiftc query --rename`: the places that renaming the name at a position changes (`"rename": {"places": [...]}`), or
  why it cannot be renamed (`{"error": ...}`). The symbol index now also records every declaration where its name is
  written (types, fields, enum members, interface methods, globals), the field names of initializers and the methods
  called through an interface, and a type written with its namespace (`Geo.Point`, also in `Geo.Point.Make()` and
  `Geo.Point { ... }`) at its name, so `--references` and go to definition find those places as well.

## [0.38] - 2026-10-19

### Standard library
- **`System.Audio`: sound output.** `AudioOutput.Open(sampleRate, channels [, bufferMilliseconds])` plays signed
  16-bit samples, mono or stereo, at 8000 to 192000 Hz. The program writes ahead into the buffer of the output and
  refills it regularly, for example in the frames of a window, without a thread: `Writable()`, `Write(samples)`,
  `WriteSigned8(bytes)` (8-bit samples as on the Amiga), `Queued()` (the frames not heard yet, for showing where a
  song is), `Pause()`, `Resume()`, `Clear()`, `Close()`; errors are `AudioError` (`NotSupported`, `NoDevice`,
  `CannotOpen`).
  - Windows: waveOut of winmm (WASAPI on Windows 10 and 11). Linux: ALSA (PulseAudio and PipeWire through their ALSA
    plugin); libasound is loaded when the output opens, so programs without sound do not need it.
  - The browser (`--backend wasm`): Web Audio in web/cshift.js (`cshift_audio_*`), each write an AudioBuffer started
    where the one before it ends. Browsers start the sound after the first click or key on the page. While a page
    plays sound and is hidden, the program is resumed by a timer instead of the frames of the browser, so it can
    refill the output.
  - macOS (no ALSA), AmigaOS and WebAssembly outside of a browser: opening fails (`NoDevice`, `NotSupported`).

### Tests
- tests/audio/tone.cshift: on Linux the samples must arrive in ALSA's file plugin byte for byte; in the browser
  without a browser (tests/audio-web-check.mjs, a pretended AudioContext) the AudioBuffers must hold them and follow
  each other without a gap; in Chromium and Firefox (tests/audio-browser-check.mjs) a second of sound must take about
  a second. The CI also plays it in real time through PulseAudio.

## [0.37] - 2026-10-19

### Standard library
- `System.Ui`: **the user's files in the browser.** `Ui.FileDialog(id, title, ref path, mode)` with `FileDialogMode`
  `Open` (the call without a mode), `OpenMany`, `Save` and `Folder`, and `Ui.FileDialogPaths(id)` for the files of
  the last OK.
  - On the desktop: `OpenMany` chooses several files with clicks, `Save` focuses the name and asks before replacing a
    file, `Folder` lists only folders and chooses the one shown.
  - In the browser (`--backend wasm`), opening uses the browser's file chooser: the dialog tells the page where its
    button "Choose file..." is, and the page opens the chooser in the handler of the click on it, the only moment a
    browser allows it. The chosen files are copied into `/home/web_user/files/` (several side by side; a folder with
    its own folders), and `path` is the first file (the folder). "Files of the page" still shows the page's own files.
  - Saving in the browser asks only for a name and gives `/home/web_user/downloads/<name>`: a file written there and
    closed is offered as a download when the program waits for input again, once per file, also when it was written
    in several steps. `run()` of web/cshift.js takes `onDownload(name, bytes)` to get them instead.
  - `Window.ConfirmClose(true)` in the browser makes it ask before the tab is closed (`beforeunload`, with the
    browser's own question).
- `System.Ui`: **reliable mouse and touch input in the browser.** The canvas takes pointer events, so touch (phones,
  tablets), pens and touchpads work like the mouse: before, a finger on a slider scrolled the page instead. While a
  button is held the canvas captures the pointer (a drag goes on outside of it), the buttons follow `event.buttons`
  (a missed release does not leave one stuck) and are let go when the window loses the focus, and the browser neither
  scrolls, zooms, selects text nor drags the canvas (`touch-action: none`, `user-select: none`). The position takes
  the border of the canvas and CSS scaling into account (any device pixel ratio, a smaller canvas on a phone).
- `System.Ui`: **a click within one frame.** When the button goes down and up again before the frame is made (a slow
  frame, a tap), a slider now takes the value at the click, a scroll bar jumps, the text cursor goes there, and
  `Ui.Held()`/`Ui.RightHeld()` are true in that frame (and in the frame of the release). A click or a key gets one more
  frame at once, so what it changed above the widget is shown without waiting for the next input; a file dialog that
  closes does too.
- [demo-ui](demo-ui/README.md): File > Import tasks... and Export tasks... (a text file, one task per line): in the
  browser the file comes from the browser's file chooser, and the export is a download.

### Tools
- Tests: `stdlib_ui_click` (a quick click on a slider, an area, a text box, a scroll bar), the modes of
  `stdlib_ui_filedialog`, and `tests/ui-browser-check.mjs`: `tests/ui/browser.cshift` published as a page and driven
  in real browsers with Playwright at the pixel ratios 1, 1.25, 1.5 and 2 - dragging a slider with the mouse and by
  touch, a quick click, a click of 100 ms and a tap, opening one file, two files and a folder with the file chooser,
  and saving a download. Checked here with Chromium (Firefox and WebKit are not installed in this environment); CI
  installs Playwright with Chromium and Firefox and runs it in both. Not checked: Edge, Safari, real phones, pens.

## [0.36] - 2026-10-17

### Standard library
- `System.Ui`: **shortcuts with the modifier keys of each key press.** A frame collects all keys since the last one,
  and `Ctrl`/`Shift`/`Alt` were the state at the end of the frame, so a quick Ctrl+S (Ctrl already let go when the
  frame was made, under `xdotool key ctrl+q`, or with any normal keystroke during a slow frame on an A1200) was seen as
  S alone. Now each key press keeps the modifier keys held at it (`UiInput.Modifiers`, `UiInput.ModifiersAt(i)`; X11
  from `XKeyEvent.state`, Win32 with `GetKeyState` at `WM_KEYDOWN`, AmigaOS from the qualifier of the message, the
  browser from `ctrlKey`/`shiftKey`/`altKey` of the event), and the new `UiInput.Pressed(key, modifiers)` with
  `KeyModifiers` (`None`, `Ctrl`, `Shift`, `Alt`, combined with `|`) asks for a shortcut with exactly these modifiers:
  `Pressed(Key.S, KeyModifiers.Ctrl)` is not Ctrl+Shift+S. `Pressed(key)` is unchanged, and `Ctrl`, `Shift` and `Alt`
  are now also true when they were held with a key pressed in the frame, so `Ctrl && Pressed(Key.S)` works for quick
  shortcuts too. The text box (Shift selection, Ctrl+A/C/X/V) and Tab/Shift+Tab use the modifiers of each key.
  `UiInput.AddKey(key, modifiers)` adds a key with its modifiers to an input of your own. Keys added to `Keys` alone
  count with `Ctrl`/`Shift`/`Alt` as before.
- `System.Ui` on AmigaOS: **images are drawn.** `ui.Image`, `ui.DrawImage` (also scaled) and `Canvas.DrawImage` in a
  frame with commands: the window keeps each image in the pens of the screen (`ObtainBestPenA` once per color, one
  byte per pixel, alpha below 128 transparent), made once per image and kept for the next frames (32 images), and
  draws the parts scaled into its bitmap with `WriteChunkyPixels` (AmigaOS 3.1) or `WritePixelArray8`, reading the
  background first where a part has transparent pixels; the clip rectangle is kept. On 8 or 16 colors an image is a
  rough picture in the colors of the screen. Checked in FS-UAE (an A1200 with the AROS ROM): images at zoom 1 to 3,
  transparency, clipping in a scroll area, and the icon of demo-ui; about 1.2 s for an area of 320 x 192 full of
  32 x 32 tiles there (see [docs/ui.md](docs/ui.md#on-the-amiga)). Not checked on a real Amiga or with AmigaOS 3.x.
- `Image.Changes` and `Image.Changed()`: a counter of changes of the pixels, for what is made from them (the copy in
  pens on AmigaOS); `Ui.CommandsHash` now includes which image a command draws, its part and `Image.Changes`, so a
  frame that only draws other tiles is drawn again on AmigaOS.
- [demo-ui](demo-ui/README.md): Ctrl+Q, Ctrl+Plus and Ctrl+Minus with `Pressed(key, KeyModifiers.Ctrl)`, and an icon
  (a part of an image, scaled 2x) next to the title.

### Tools
- Tests: `stdlib_ui_shortcuts` (the modifiers of each key, the text box, Tab), `stdlib_ui_chunky` (an image in pens,
  scaled 2x and 3x with transparency and clipping, the hash of image commands); the window test under Xvfb sends a
  whole Ctrl+Q with XTEST before the next frame, and the browser test a Ctrl+Q whose Ctrl is let go at once.

## [0.35] - 2026-10-16

### Standard library
- `System.Ui`: **animations without a busy loop.** `Ui.RequestFrame(milliseconds)` asks for the next frame after that
  time at the latest, also without input: the next `Window.Update` after `Window.Show(ui)` waits at most that long, and
  the program sleeps in between. It holds for the frame of the call (the shortest of several calls wins, and so does a
  shorter wait of the Ui's own, such as the blinking text cursor); 0 is the next frame at once. X11 and Win32 waited
  with a timeout already, the browser resumes the program at its next animation frame after the time, and AmigaOS
  waits for the window and a request of `timer.device` together. `UiInput.Time` is now a monotonic clock on every
  window (it was 0 on AmigaOS); `UiInput.Steady` tells the Ui that a window draws slowly (AmigaOS): the text cursor
  does not blink there, as before.
- `System.Ui`: **asking before the window closes.** With `Window.ConfirmClose(true)` the user closing the window (its
  close button, Alt+F4, the close gadget of AmigaOS) does not close it: the next frame's input has
  `UiInput.CloseRequested`, `Window.Update` stays true, and the program closes the window itself with the new
  `Window.Close()` (the same as `Dispose`) after asking, or keeps it open. Off by default: programs that do not call it
  behave as before. X11 (`WM_DELETE_WINDOW`), Win32 (`WM_CLOSE`), AmigaOS (`IDCMP_CLOSEWINDOW`); in the browser it has
  no effect (the program cannot close the page).
- [demo-ui](demo-ui/README.md): a spinner (the checkbox "Busy", with `RequestFrame`), and quitting (the menu, Ctrl+Q,
  closing the window) asks first while there are open tasks.

### Tools
- The window test (`tests/ui/window_smoke.cshift`, CI under Xvfb) checks frames without input after `RequestFrame` and
  closing the window with and without `ConfirmClose` (a `WM_DELETE_WINDOW` sent by the test); CI installs libXtst for
  the clicks of the right and the middle button.

## [0.34] - 2026-10-16

### Standard library
- `System.Ui` has what a tool like a tile map editor needs:
  - **The right and the middle mouse button**: `UiInput.RightDown`/`RightPressed`/`RightReleased` and
    `MiddleDown`/`MiddlePressed`/`MiddleReleased`, from all windows (X11 buttons 2 and 3, Win32 with the mouse
    captured, the browser without its context menu on the canvas, the menu button of AmigaOS). `ui.RightClicked()`,
    `ui.Clicked()`, `ui.Hovered()`, `ui.Held()` and `ui.RightHeld()` tell what the mouse did with the widget or
    `ui.Area` placed last; an area takes the mouse like a widget now (`ui.Area(id, width, height)` gives it an id).
  - **Popups**: a layer drawn over the frame whose input comes first. Context menus (`ui.OpenPopup`, `ui.Popup`,
    `ui.MenuItem` with an optional shortcut text, `ui.CloseCurrentPopup`, `ui.IsPopupOpen`; closed by an item, Escape
    or a click outside), a menu bar (`ui.MenuBar`, `ui.Menu`), modal dialogs (`ui.Modal(id, title)`: centered, the rest
    dimmed and without input while the program draws it), tooltips (`ui.Tooltip`), and `ui.FileDialog`, a dialog for
    choosing a file made of widgets.
  - **New widgets**: `ui.ComboBox(id, ref selected, items)`, a drop-down list (scrolls when long; Up, Down, Enter), and
    `ui.IntBox(id, ref value, min, max)`.
  - **Layout**: `ui.Column(width)` in a row, a column of a fixed width or with 0 the rest of the row (a side bar next
    to a view); a height of 0 is "down to the bottom of the window" (`ui.Scroll(id, 0)`, `ui.Area(0, 0)`);
    `ui.ScrollArea(id, width, height)` scrolls both ways (Shift with the wheel and the new `UiInput.WheelX` sideways);
    `ui.ScrollX`, `ui.ScrollY` and `ui.SetScroll`.
  - **Images**: `Canvas.DrawImage(image, source, x, y)` draws a part of an image, `DrawImage(image, source, target)`
    scales it (nearest neighbour, a fast path for opaque pixels at whole zoom factors: 400 tiles at zoom 2 in 800 x 500
    in about a millisecond); the command `UiCommandKind.ImagePart`; `ui.DrawImage`, `ui.FillRect` and `ui.DrawText`
    draw into the layer that is being drawn (in a popup or dialog).
  - **Cursor and keys**: `ui.SetCursor(cursor)` for the frame, the shapes `Cursor.Crosshair` and `Cursor.Move`; the keys
    `Key.Plus` and `Key.Minus` (also of the number pad), `Key.Comma`, `Key.Period` and `Key.NumPad0` to `NumPad9`.
  - Popup ids are the same in every group (a popup can be opened inside a scroll area and drawn outside of it).

### Fixed
- Windows: `Main(string[] args)` gets the arguments as UTF-8, so `JAN_NOVÁK` or `日本` arrive as typed (they were in the
  ANSI code page, characters outside it became `?`). File and directory names outside ASCII work as well: the C
  runtime reads them as UTF-8 (`fopen`, `remove`, `system`), and `Directory.Exists`/`Create`/`GetEntries`, the file
  times, `File.Move`/`Directory.Move` and `Directory.Delete` call the UTF-16 functions of Windows (MinGW-w64's
  `opendir` read the path in the ANSI code page).

## [0.33] - 2026-10-12

### Standard library
- `System.Ui` on AmigaOS: a frame takes some 0.4 s on an A1200 instead of 6 s. The Ui uses no floating point in a frame
  any more (it is software without an FPU: milliseconds per operation): sizes in fixed point, circles and lines in
  1/16 pixels. The window draws rounded corners and circles with integers only, skips a frame that draws the same as
  the one it shows (`Ui.CommandsHash`), follows the mouse only while its button is held, and makes a quick click one
  frame. **Changed:** the coordinates of `UiCommand` (`X0`, `Y0`, `X1`, `Y1`, `Size`) are `int` in 1/16 pixels (were
  `double` in 0.32).

### Documentation
- A page for the `cshiftc` command ([docs/cli.md](docs/cli.md)): every command (`new`, `build`, `run`, `publish`,
  `serve`, `check`, `query`, `doc`), the options and the environment variables. `cshiftc --help` names the wasm
  backend and `wasm32-wasi`.
- The website links to the source code on GitHub (the start page and the sidebar); outdated parts of the README and
  the guides were corrected.

### Tools
- Building the compiler from source starts from cshiftc 0.32 (`selfhost/stage0.txt`), and its own sources end in
  `.cshift` as well.

## [0.32] - 2026-10-11

### Breaking (soft)
- **Source files end in `.cshift`** instead of `.csh`, which is the C shell's everywhere else (GitHub, editors,
  syntax highlighters, `file`). `.csh` is still read - projects, folders, single files, the VS Code extension - so
  existing code builds unchanged; rename it when convenient (`git mv x.csh x.cshift`). `cshiftc new`, the standard
  library, the tests, the demos and the documentation use `.cshift`. The compiler's own sources stay `.csh` until the
  release that builds them (stage 0) reads `.cshift`.

### Standard library
- `System.Ui`: user interfaces in immediate mode. The program describes its window for every frame from its own state,
  and widgets report what the user did as their result: labels, buttons, check boxes, radio buttons, sliders, text
  boxes (selection, clipboard), progress bars, lists, images; rows, grids, panels and scroll areas as `using` blocks;
  keyboard focus with Tab; light and dark themes. Drawn by its own software renderer (`Canvas`: anti-aliased rounded
  rectangles, circles, lines; bitmap fonts from the public domain fixed fonts of X11) into an `Image`, so it needs no
  library and also works without a window. `Window` shows the frames: Win32 on Windows (per-monitor DPI aware), X11
  on Linux (libX11 is loaded at run time), a `<canvas>` in the browser (`--backend wasm` with web/cshift.js, also in
  the pages of `cshiftc publish` and `cshiftc serve`), an Intuition window on AmigaOS 3.0 (the Ui records its frames as
  drawing commands, `Ui.BeginCommands`/`Ui.Commands`, and graphics.library draws them). See [docs/ui.md](docs/ui.md)
  and [demo-ui](demo-ui/README.md).

### Language
- `embed("file")` embeds files of any kind: declared as `const ReadOnlySlice<uint8>`, the constant holds the bytes of
  the file exactly as they are (fonts, images, sounds; `Image.Decode(Logo)` decodes an embedded PNG). They are written
  into the program as one block, like a string literal
  ([constants](docs/language/constants-and-globals.md#embedded-files-embed-embed_filenames-and-embed_lines)).
- `using (expr) { ... }` without a variable, as in C#: the value is disposed at the end of the block
  ([resources](docs/language/resources.md#using)).
- `Action` and `Func` take up to 16 parameters (were 8), as in C#: C functions such as `XPutImage` (10 parameters)
  can be called through a pointer.
- `uint32` and `uint64` meet a `uint8`, `uint16` or `char` as in C#: `someUInt32 + someUInt8` is `uint32` (it was
  `int64`, because the small operand was widened to a signed `int32` first), and `someUInt64 + someUInt8` is `uint64`
  (it was an error). Without a target type (`var`, a comparison, the operand of a cast) such a sum is computed and
  checked in 32 bits now: a hash like `(int)((h * 256u + key) * 2654435769u >> shift)` wraps around as intended, and
  on the 68000 no 64-bit arithmetic is made of it.

### Targets
- AmigaOS: a program gets only the stubs of the library functions it calls (a hello world is 7248 bytes instead of 8000).
- `--backend wasm` without `--target` on Windows: the program got the operating system layer of Windows instead of the
  one of WASI, and did not build.
- AmigaOS: `-g` writes the names of the functions and globals into the executable (HUNK_SYMBOL), for Amiga debuggers
  and profilers; the code stays the same. `--emit-asm` names every function in a comment (`| function: Name(params)`).
- `tools/amiga/profile.py`: where an AmigaOS program spends its time. It runs the program under vamos and counts the
  instructions of every function ([docs/amiga.md](docs/amiga.md#where-the-time-goes-toolsamigaprofilepy)).
- The 68000 backend (AmigaOS) inlines the small functions that loops call by the code that runs of them, not
  counting the panics of failed checks: `reader.ReadByte()` in the loop of a decompressor is no call any more.
  AmbermoonPack unpacks the `Floors.amb` of Ambermoon 16 % faster (35.0 instead of 41.6 million cycles on a 68000),
  and the program is 1.4 % smaller.
- The 68000 backend reads the length of an array once instead of at every bounds check (in a loop, before the loop),
  keeps parameters in registers, and treats a variable that is assigned once as its value also when the assignment is
  not at the start of the function: unpacking `Floors.amb` takes another 10 % less (31.5 million cycles).
- The 68000 backend branches on the parts of `&&` and `||` instead of making a `bool` of them, branches on `c` the
  other way round for `!c`, uses the register of a 32-bit index in the addressing mode as it is, and copies fewer
  registers back and forth: unpacking `Floors.amb` takes another 12 % less (27.9 million cycles), and AmbermoonPack is
  2.6 % smaller.
- The 68000 backend knows what the program checked before: a bounds check that an earlier one of the same index makes
  needless (`data[i] ^= x`) is left out, and so are the overflow checks of `i + 1` after `i < n`, of `length - 1` and
  of sums whose operands are small (`(d << 4) + d + 87` with `d = x & 0xffff`). A variable that was read or written
  before, on every way to a read, is not read again; a value that only the next instruction needs stays in `d0`.
  Unpacking `Floors.amb` takes another 12 % less (24.4 instead of 27.9 million cycles), packing 5 % less, and
  AmbermoonPack is 11 % smaller (the panics that cannot happen are gone); the Amiga demos are 8 to 11 % smaller.
- The 68000 backend multiplies by a constant with three `mulu.w` instead of a call (hashes like `h * 2654435769u`),
  folds the address of `a[i]` into both the load and the store of `a[i] ^= x`, needs no instruction for a `trunc`,
  orders the computations of an expression so that they go through `d0`, and reads and writes variables in the stack
  frame directly: packing takes 7 % less (295.4 instead of 318.0 million cycles), unpacking 4 % less.
- The 68000 backend builds programs for m68k Linux (`--target m68k-linux-gnu --backend m68k`, linked by
  `m68k-linux-gnu-gcc`), and the test suite runs with it under qemu-m68k, also in the CI.

### Standard library
- `s.Trim(c)` removes the character `c` at both ends, like `TrimStart(c)` and `TrimEnd(c)` at one: `"--a-b--".Trim('-')`
  is `"a-b"`.
- `Process.IsMacOS()`, next to `Process.IsWindows()`.

### Tools
- `cshiftc run [project] -- arguments` (and `file.csh --run -- arguments`): the arguments after `--` go to the program,
  unchanged (quoted for the shell of the system). Before, `cshiftc run` passed none.
- Building the compiler from source starts from cshiftc 0.31 (`selfhost/stage0.txt`): the compiler's own sources
  may use `??` and `??=`.
- `selfhost/build-release.sh` builds stage 2 once: `selfhost/bootstrap.sh --stage2 <file>` compares the stage 2 it is
  given instead of building another one. The CI skips the selfhost section of `tests/run_tests.sh`
  (`CSHIFT_SKIP_SELFHOST`), which repeated the other sections with the same compiler.

## [0.31] - 2026-10-09

### Language
- `a ?? b` gives the value of the `Optional<T>` `a`, or `b` when it has none; `b` is only evaluated then. The result
  is a `T` when `b` is a `T` (`name ?? "guest"`, `counts.TryGet(word) ?? 0`) and an `Optional<T>` when `b` is one
  (`first ?? second`). `??` binds less tightly than `||` and more tightly than `?:`, and is right-associative, as in
  C#. An `Error<T>` on the left is a compile error (it says why it has no value: `is error e` handles it).
- `x ??= v` assigns `v` to the `Optional<T>` `x` only when `x` has no value (variables, parameters, fields, elements
  of arrays and slices; `x` is evaluated once).
- VS Code highlights `??` and `??=`.

### Targets
- `cshiftc serve [project] [--port <n>] [--host <address>] [--open]`: `publish` that keeps going, like `ng serve` or
  `vite`. It serves the page on `http://localhost:8080/` (or the next free port), watches the files of the project and
  its dependencies, builds again when one changes, and the page reloads itself; a failed build shows its errors on the
  page and in the terminal ([docs/wasm.md](docs/wasm.md#while-working-on-it-cshiftc-serve)). The server is written in
  CShift, on `System.Net`.

### Tools
- Building the compiler from source starts from cshiftc 0.30 (`selfhost/stage0.txt`): the compiler's own sources
  may use `System.Net` (for `cshiftc serve`).

## [0.30] - 2026-10-09

### Targets
- `cshiftc publish` makes a program for the browser: one HTML file (`bin/<name>.html`, for single files
  `<name>.html`) with everything in it, the program (built with the wasm backend), the runtime `web/cshift.js` and the
  files of the new project key `"assets"`. The page loads nothing: it opens with a double click (`file://`) and works
  on any web server. It shows the console of the program, and the `<canvas>` when the program opens a window (GLFW and
  OpenGL, games with their loop). `"assets": ["data", "readme.txt"]` lists files and folders inside of the project; in
  the browser the program finds them at the same paths ([docs/wasm.md](docs/wasm.md#a-program-for-the-browser-cshiftc-publish)).
- `web/cshift.js`: the option `onWindow(width, height, title)` of `run()`, called when the program opens its window.

### Standard library
- `System.Net`: TCP connections over IPv4 on Windows, Linux and macOS. `TcpListener` (`Start(address, port)`, port 0
  for a free one, `Pending(milliseconds)`, `Accept()`, `Stop()`) and `TcpConnection` (`Connect(host, port)` with a
  name or an address, `Read`, `Write`, `WriteText`, `WaitForData(milliseconds)`, `Close()`), errors as `NetError`
  (`CannotResolve`, `CannotConnect`, `CannotListen`, `ConnectionLost`, `NotSupported`). Sending to a connection that
  the other side closed is an error, not the end of the program (no `SIGPIPE`), and the sockets are not inherited by
  the programs that `Process.Run` starts. WebAssembly and AmigaOS report `NotSupported`.

### Tools
- Building the compiler from source starts from cshiftc 0.29 (`selfhost/stage0.txt`).
- VS Code: the schema of `cshift.json` knows `"assets"`.

## [0.29] - 2026-10-08

### Language
- A type, constant or global that two `using` namespaces declare is ambiguous, a compile error that names both
  (`'JsonValue' is ambiguous: 'System.JsonValue' and 'Amber.Base.JsonValue'`): the full name chooses one. Before, the
  first `using` won without a word, so a new type of the standard library (`System.JsonValue`, `System.Color`) could
  replace a program's own type of the same name. A declaration of the file's own namespace still hides those of the
  `using` namespaces, as in C#.

### Targets
- Games in the browser: a program with GLFW and OpenGL, compiled with `--backend wasm`, runs in the browser unchanged
  with [web/cshift.js](web/cshift.js) (a JavaScript runtime without dependencies: WASI with an in-memory file system,
  GLFW on a `<canvas>`, OpenGL 3.3 core and `glDrawPixels` of OpenGL 1.1 on WebGL 2) and [web/index.html](web/index.html).
  The game loop stays a loop: the backend suspends the program in `glfwPollEvents` until the browser's next frame and
  resumes it there (only the functions that can reach such a call are changed;
  [docs/wasm.md](docs/wasm.md#games-in-the-browser)).
- The wasm backend exports the function table and `malloc`/`free` (for the host), and does not warn about the GLFW and
  OpenGL functions it imports.
- C headers (`using X from "h.h"`) for a WebAssembly target are read with the sysroot of WASI in `CSHIFT_WASI_SYSROOT`,
  like the build uses it; before, libclang looked for the C library's headers of the host and failed.

### Website
- A games page (/games/): [demo-snake](demo-snake) (new: Snake with a software renderer and `glDrawPixels`) and
  [demo-opengl](demo-opengl) (a cube with shaders), played in the browser.

### Fixes
- demo-opengl: the fragment shader lacked a semicolon.

### Standard library
- `File.SetLastWriteTime(path, time)` and `SetLastWriteTimeUtc(path, time)` set when a file or folder was last written
  (Windows, Linux, macOS, WebAssembly, AmigaOS 2.0 and newer).
- **Fixed:** `Process.Run` and `Process.RunCapture` write out what the program wrote before they start the command:
  when the output went to a file or a pipe, the output of the command came before earlier lines of the program.

### Tools
- [Ambermoon Tools](https://github.com/Pyrdacor/Ambermoon/tree/release/v1.12/Tools): the release creators (`AmbermoonReleaseCreator`, `AmbermoonAdvancedReleaseCreator`)
  with the libraries `Amiga.FileFormats` (ADF disk images and LHA archives, written byte for byte like the originals)
  and `Ambermoon.Release` (zip, tar.gz). The releases of all languages are the same as those of the original.
- VS Code: the declarations of error enums (`error FileError { ... }`) and unions (`union Shape : IShape { ... }`) are
  highlighted like those of structs and enums, `error` in `x is error e` and `case error e:` as a keyword, and the type
  of a struct initializer whose `{` is on the next line (`var c = Creator` / `{ ... };`) as a type.
- The Ambermoon tools moved from the folder `Ambermoon/` of this repository to the folder `Tools/` of the
  [Ambermoon repository](https://github.com/Pyrdacor/Ambermoon/tree/release/v1.12/Tools), with scripts that build them with the latest release of CShift
  (`tests/run_tests.sh` no longer runs their tests).
- Building the compiler from source starts from cshiftc 0.28 (`selfhost/stage0.txt`): the compiler's own sources
  may use the language and the standard library of 0.28.

## [0.28] - 2026-10-07

### Standard library
- `System.Image`: images in memory (`Image`: 32-bit ARGB pixels, `Color`) and the file formats PNG (all color types
  and bit depths, interlaced, transparency), BMP (1 to 32 bits per pixel, RLE, bit fields, OS/2 headers) and PPM/PGM/PBM:
  `Image.Load(path)`, `Decode(bytes)`, `Save(path)` (the format of the extension), `Encode(format)`, `GetPixel`,
  `SetPixel`, `Crop`, `Copy`. The decoded pixels are the ones `System.Drawing` (GDI+) of .NET gives, its rounding
  included; PNGs are written with a palette when the image has up to 256 colors
  ([standard library](docs/stdlib.md)).
- `System.Compression`: `Deflate` (raw, as in zip files), `Zlib` and `Gzip` compress at levels 0 to 9 (the sizes are
  within a few bytes of zlib's) and decompress (`CompressionError` for damaged data); the checksums `Crc32` and
  `Adler32`.
- `Console.ReadLine()` reads a line of the standard input (`Optional<string>`, without the line break; `null` at the
  end of the input). What was written with `Console.Write` before is shown first, so `Console.Write("Name: ")` works
  as a prompt. On every target: Linux, macOS, Windows, WebAssembly (WASI) and AmigaOS.

### Compiler
- **Fixed:** a branch of `?:` whose value is converted to the type of the other branch with a temporary (an array to
  a `ReadOnlySlice`, as in `ReadOnlySlice<string> names = n < 3 ? new string[0] : args[2..];`) generated invalid
  code that clang could not compile (it crashed): the temporary was released after the branches, also when it was
  not made.

### Tools
- [Ambermoon Tools](https://github.com/Pyrdacor/Ambermoon/tree/release/v1.12/Tools): ports of command line tools of the Amiga game
  [Ambermoon](https://github.com/Pyrdacor/Ambermoon) and of the libraries they need: `AmbermoonPack` (packs and unpacks
  the game's file formats, 60 to 300 times faster than the original), `AmbermoonEventEditor` (edits the events of
  maps and characters), `HexValueChanger`, the text pack tools of translations (`AmbermoonIntroTextPacker`,
  `AmbermoonExtroTextPacker`, `AmbermoonExtroIntroTextPackCreator`), `AmbermoonDiskExtract` (the files of the ADF disk
  images), `AmbermoonListExtractor` and the labyrinth tools (`AmbermoonLabdataEditor`, `AmbermoonLabdataExtractor`,
  `AmbermoonUsedColorsDetector`, `Ambermoon3DMapViewer`), `AmbermoonMonsterEditor`, `AmbermoonItemEditor`,
  `AmbermoonNameExtract`, `AmbermoonTextImport`, `AmbermoonTextManager`, `AmbermoonIntroPatcher`,
  `AmbermoonExtroPatcher` and the image tools (`AmbermoonPaletteChanger`, `AmbermoonImageConverter`,
  `AmbermoonFontCreator`, `AmbermoonFontProcessor`). Their results are those of the original tools.

## [0.27] - 2026-10-07

### Language
- **Changed:** calling a method that changes the struct on a `const ref` parameter (or on a field of one, or on a
  variable that a lambda uses) is a compile error instead of working on a copy that is thrown away. The message says
  what the method does ("it assigns 'Count'", "it calls 'Bump', which assigns 'Count'"); call it on a copy or make the
  parameter `ref`. Methods that only change what a field refers to - `Items.Add(x)`, `Items[i] = x` on a `List` field -
  are allowed, and `x[k] = v` on a `const ref` struct now works when its `Set` does not change the struct (before it
  was always an error). `cshiftc check` and the VS Code extension show the error as well.
- The free view conversions also work inside an `Optional<T>` or `Error<T>`: an `Optional<uint16[]>` converts to
  `Optional<ReadOnlySlice<uint16>>`, an `Error<string, E>` to `Error<StringSlice, E>` or `Error<StringSlice>`, an
  `Optional<Slice<T>>` to `Optional<ReadOnlySlice<T>>`. Other conversions of the value (numbers, structs) still have
  to be written out.

### Compiler
- Fewer copies, and the compiler compiles itself with 20 % fewer instructions: `list.Get(i).Name` (and
  `list[i].Name`) reads the field where the element is instead of copying the whole element with all its references
  first, and a local variable that copies a part of a `const ref` parameter (`var tree = cg.Tree;`) and is only read
  afterwards is an alias of it instead of a copy.

### Tools
- Building the compiler from source starts from cshiftc 0.26 instead of 0.09 (`selfhost/stage0.txt`, downloaded by
  `selfhost/fetch-stage0.sh`): the compiler's own sources may use the language and the standard library of 0.26.

## [0.26] - 2026-10-06

### Language
- A `string` or `StringSlice` converts to `ReadOnlySlice<char>` without a copy, so code for slices of characters
  takes text (a `string` argument still prefers a `StringSlice` parameter); never back, the characters need not be
  UTF-8. `text.AsBytes()` is the same view as `ReadOnlySlice<uint8>`, for functions that take bytes.
- `embed_lines("file")`: the lines of a file as a `const ReadOnlySlice<string>`, read when the program is compiled -
  without their line ends (`\n` or `\r\n`), without an empty line after the last line end
  ([constants](docs/language/constants-and-globals.md#embedded-files-embed-embed_filenames-and-embed_lines)).

### Compiler
- The compiler is about three times as fast: its functions take the compiler's state as `const ref Compiler` instead of
  a copy, which counted the references of its 37 fields up and down at every call. Generating the IR of the compiler
  itself takes 0.9 s instead of 3.0 s (69 % fewer instructions); `cshiftc check` and the VS Code extension profit as
  well.
- Appending to a string is in place when nothing else refers to it: `text += ...` and `text = text + a + b` on a local
  variable, and the pieces of `a + b + c`. The block grows with `realloc`, with room to spare, so a loop of appends
  takes linear time instead of quadratic (80,000 lines: 0.016 s instead of 8.1 s). A shared string - a copy, a slice,
  a parameter the caller holds - is copied first, as before.
- The last use of a local variable hands its reference on instead of counting it up now and down at the end of the
  scope: `return list;`, `var b = a;` and `b = a;` when `a` is not read again, and the fields and items of
  `return Foo { Items = items }` and `return [a, b]`. Which use is the last one is decided from the code (not inside
  loops that reach it again, not when the variable's address is taken). In the compiler's own code 9 % of the retains
  go away; on the 68000 a loop that builds and returns structs of a string and a list takes 13 % fewer cycles (on x86
  LLVM had removed most of these pairs already).
- A method that replaces a field of the copy it works on - called on a `const ref` parameter or on a temporary such
  as `Make().Rename()`, of a struct or a union - no longer frees the old value twice (the caller still held it) and no
  longer leaks the new one: the copy is released with what it holds after the call.
- A method called on a `const ref` parameter (or on a field of one) no longer works on a copy when it does not change
  `this`: the compiler decides from the method's body whether it assigns to a field, passes one with `ref` or takes
  its address, or calls such a method on one. The methods of `List`, `Dictionary`, `StringBuilder` and the other
  containers, for example, run on the caller's value without counting its references up and down.
- A new string's block is no longer filled with zeros first (`malloc` instead of `calloc`): its text is copied in right
  after, only the 0 byte behind it is written. Arrays, lists and objects are still zeroed.

### Amiga
- `memcpy`, `memmove` and `memset` of the Amiga runtime use jump towers (an unrolled move that the loop enters in the
  middle) and longs where the addresses allow: copying 64 KB takes about 6 cycles per byte instead of 44 (15 when only
  one address is odd), filling 3.4 instead of 38. `Array.Copy`, list growth and string operations profit.
  `memmove` backwards no longer copies byte by byte.
- `tests/run_tests.sh` runs an AmigaOS test program of the runtime with vamos (amitools) when it is installed.
- `Bitmap.DrawPattern` and `Sprite.Create` also take the rows as a `ReadOnlySlice<string>`, such as the lines of a
  file from `embed_lines`; demo-amiga-gfx uses that instead of splitting the text at run time.

### Standard library
- `StringSlice` can do what `string` can: `Equals`, `GetHashCode` (the same hash as a string with the same text) and
  `CompareTo`, so slices are keys of a `Dictionary`, elements of a `HashSet` and sorted in a `List`; `+` joins two
  slices; `slice.CStr()` (`unsafe`) passes one to C, copied only if it does not reach the end of its string.
- Paths, names and commands are `StringSlice` parameters: `File`, `Directory`, `Path`, `FileStream`/`StreamReader`/
  `StreamWriter`, `Process.Run`/`RunCapture`/`GetEnv`, and the text of `File.WriteAllText` and `Encoding.GetBytes`.
  `File.Exists(line.Trim())` works without `.ToString()`; strings are passed as before, without a copy.
- `FileStream.Write` and `File.WriteAllBytes` take a `ReadOnlySlice<uint8>`: an array, a part of one, or
  `text.AsBytes()`.
- **Changed:** `List`, `Dictionary`, `HashSet`, `Stack`, `Queue` and `StringBuilder` no longer make their storage on
  the first `Add`. The zero value - `new List<T>()`, `new()`, a field that was not given a value - is an empty
  container that can be read (`Count()` is 0, `foreach` runs no turn) but not changed: `Add`, `Set`, `Append`, `Push`
  and `Enqueue` panic and say so. Create them with `Create()` or `[]`; `IsCreated()` tells the two apart. Before, such a
  container was not connected to its copies until something was added, and an `Add` on a copy (a `const ref`
  parameter) could get lost.
- `StringBuilder` copies its text with `Array.Copy` when it grows instead of byte by byte, and
  `Encoding.UTF8().GetBytes` copies with `memcpy`. A loop that builds text with a `StringBuilder` runs 37 % fewer
  instructions; the compiler, which writes its output that way, 5.6 % (with the change above).

### Tools
- Libraries: a project with `"type": "library"` is source code that other projects use; `"dependencies":
  ["../geometry"]` in `cshift.json` makes its sources, `links`, include paths, defines and `ffiApi` (with its
  `platforms` entries, e.g. prebuilt C libraries per platform) a part of the project. Libraries may depend on
  libraries; one that is reached twice is used once, a cycle is an error. `cshiftc build` of a library checks it
  ([projects](docs/language/projects.md#libraries)).
- Errors point at the right place: a value that does not convert at its start (`foo[i] = Bar(foo[i]);` at `Bar`, not
  at the `(` before the argument), a call that does not resolve (no such function, no matching overload, a missing
  method) at the name of the function, a missing member at its name instead of the `.` before it.
- VS Code: an error underlines the expression it is about (`Bar(foo[i])`), not everything from there to the end of the
  line; at a keyword or a declaration it is still the rest of the line.

## [0.25] - 2026-10-03

### Amiga
- `Bitmap.DrawPattern` takes the rows as a `ReadOnlySlice<StringSlice>` (parts of a text, not copied), and a new
  overload draws bytes: `DrawPattern(x, y, width, pattern)` with one color per byte of a `ReadOnlySlice<uint8>`, row
  after row; a value of 32 or more leaves the pixel as it is. demo-amiga-gfx draws its ball and ship from text files.

## [0.24] - 2026-10-03

### Website
- A playground (/playground/): the compiler runs as WebAssembly in the browser and checks the program as you type,
  shows what the name at the cursor is (the hover of the VS Code extension) and the LLVM IR it generates; examples, and
  a link that carries the program. The website build compiles it (site/scripts/playground.sh).
- The playground runs programs: **Run** (Ctrl+Enter) compiles with the wasm backend and runs the program in the
  browser, with its output below the editor.

### Targets
- A WebAssembly backend of its own: `--backend wasm` (or `"backend": "wasm"`) writes a `.wasm` module for WASI without
  clang, wasi-libc or a linker, with a C library written in CShift (stdlib/wasm); functions without a body are imported
  from the module `env` (with a warning). The compiler builds itself with it in seconds, and that compiler (as
  WebAssembly) builds itself again byte for byte; the CI runs all tests with it ([docs/wasm.md](docs/wasm.md)).
- WebAssembly: `--target wasm32-wasi` (or `"target": "wasm32-wasi"`) compiles a program to a `.wasm` file for node,
  wasmtime and other WASI runtimes, with clang, wasi-libc and wasm-ld ([docs/wasm.md](docs/wasm.md)). The standard
  library runs unchanged except where the platform has nothing: `start` (threads) is a compile error, `Process.Run`
  cannot start programs, the local time is UTC. `CSHIFT_TARGET=wasm32-wasi bash tests/run_tests.sh` runs the tests
  with node; the CI does it on Linux.
- `CSHIFT_WASI_SYSROOT` names the sysroot of WASI (e.g. of wasi-sdk) when clang does not find it.
- WebAssembly programs get 8 MB of stack (like the main thread on Linux) instead of wasm-ld's 64 KB, which deep
  recursion overflowed into the heap.

### Language
- An `extern "C"` declaration and a definition (`extern "C"` with a body) of the same C function are one function
  (a call is no longer ambiguous): the definition is called.

## [0.23] - 2026-10-02

### Language
- A name can be declared only once in a block: a second local variable, local constant or pattern variable with the
  same name in the same block, and two parameters with the same name, are compile errors (the second declaration
  used to hide the first). An inner block may still reuse the name of an outer one.
- `...` (a variable argument list) is only allowed in the declaration of a C function (`extern "C"` without a body);
  a CShift function with `...` used to produce invalid code instead of an error.

### Documentation
- The language reference ([docs/spec](docs/spec/README.md), on the website under "Language reference") gives the
  precise rules of the language - lexical structure, programs and names, types and conversions, declarations,
  expressions, statements, memory, run time - and the complete grammar in EBNF.
- The language guide shows `//!` (the doc comment of a namespace) next to the other comments, with an example in the
  chapter on doc comments.
- Doc comments: `Environment.Panic` exits with code 101 (not 1); `char` and `uint8` are separate types that convert
  implicitly to each other.

## [0.22] - 2026-10-02

### Website
- The documentation as a website with search (https://robert-schneckenhaus.github.io/CShift/): the language guide,
  the topics, and the reference of the standard library and the built-in types, made from their doc comments, with
  the release that added each declaration ("since", computed from the libraries of all earlier releases). Every
  release publishes it; there is one version per major release (/CShift/v0/, ...) with a switch between them
  (site/, .github/workflows/pages.yml).

### Language
- Doc comments: `///` documents the declaration after it, `//!` the namespace of the file. The text is Markdown with
  links to declarations (`[List<T>.Add]`) and tags (`@param`, `@returns`, `@error`, `@panics`, `@since`,
  `@deprecated`, `@see`, `@internal`) ([docs/language/doc-comments.md](docs/language/doc-comments.md)).

### Tools
- `cshiftc doc` writes the documentation of the standard library (or of a program) as JSON and checks the doc
  comments: unknown tags, `@param` names, links and `@error` values; `--require-docs` also wants a comment on every
  public declaration.
- VS Code: the hover shows the doc comment of a declaration.

### Standard library
- The built-in types and functions (`string`, the numbers, arrays, slices, `Optional`, `Error`, `Console`,
  `Environment`, `Memory`, `Thread`, `SharedPtr`, `Enum<T>`, `Action`, `Func`) are declared with doc comments in
  `stdlib/builtin`: `cshiftc doc` documents them, and the hover shows their comments too.
- Every public declaration has a doc comment (also the AmigaOS graphics and hardware), so the hover in VS Code
  explains the functions, their parameters, results, errors and panics; `cshiftc doc` writes the reference.

## [0.21] - 2026-10-02

### Tools
- Debug information: `-g` (or `"debug": true` in `cshift.json`) lets gdb and lldb stop on lines and functions, step
  through the program, show the call stack with files and lines and print parameters, local and global variables
  with their types ([docs/debugging.md](docs/debugging.md)).
- Pretty printers for gdb and lldb (`tools/debug`): strings as text, arrays, slices, `List`, `Dictionary`, `HashSet`,
  `Stack`, `Queue`, `StringBuilder`, `Optional`, `SharedPtr` and unions by their contents. Programs built with `-g`
  carry the gdb printers themselves.
- VS Code: **F5** debugs the program of a `.csh` file (built with `-g -O0`, run under lldb through the CodeLLDB
  extension): breakpoints, stepping, the call stack and the variables with the pretty printers; launch configurations
  of the type `cshift`.

### Language
- A `ReadOnlySlice<T>` can be a parameter of a `thread` function (and the value of a `Mutex<T>`) when its elements
  can: the thread gets its own copy of the elements, like a string. So `start Sum(numbers)` works with an `int[]`.

### Standard library
- JSON: `Json.Parse` and `JsonValue` (build, read and write JSON; objects keep the order of their keys).
- Regular expressions: `Regex` (groups and named groups, sets, anchors, word boundaries, lazy and counted repetition,
  `(?i)`/`(?m)`, UTF-8) with `IsMatch`, `Match`, `Matches`, `Replace` (`$1`, `${name}`) and `Split`; a search is
  linear in the pattern size times the text length.

### Compiler
- A struct can contain a `Dictionary` (and other collections) of itself: a struct reached through an array is no longer
  taken for one contained by value.
- Smaller programs: `Console.Write`, panics, error messages and the integer `ToString` no longer go through `printf`
  (they write with `fwrite` and convert numbers themselves).
- AmigaOS: an executable contains only what it uses, also of the startup code and the runtime (they are taken in
  pieces). `printf`'s formatting is only in programs that call `printf` or format floating point numbers. Hello world
  shrinks from 71 KB to 8 KB, demo-amiga-hw from 89 KB to 28 KB, demo-amiga-gfx from 137 KB to 76 KB.

## [0.20] - 2026-10-01

### Amiga
- `Amiga.Screen`, `Bitmap`, `Sprite`, `CopperList`, `Blitter`, `SystemFont` (`stdlib/amiga/graphics.csh`): screens with
  double buffering and their own copper instructions, bitmaps in chip memory, the blitter (clear, fill, copy, bobs with
  a mask), lines, pixels, text in the system font, hardware sprites.
- demo-amiga-gfx: bouncing balls with the blitter, a sprite and a copper sky at 50 frames per second on an A500.

### m68k backend
- Loads and stores at constant addresses (custom chip registers) are one instruction; checked additions of constants
  are folded; multiplications without overflow check use shifts or `muls.w`; the code that ends the program on an
  error is moved to the end of a function, so the normal path runs without branches.

### Tools
- VS Code: find all references, the outline of a file (structs with their members, functions, enums, constants), and
  completion after `.` (fields, methods, enum members, static methods, string functions); `cshiftc query --references`,
  `--members` and `--outline <file>`.

### Compiler
- Casts between integers and pointers go through an integer as wide as a pointer of the target (also on 32-bit targets);
  unsigned values are zero-extended.
- More errors are reported in one run (by the semantic pass instead of code generation): pointers outside `unsafe`,
  constant indexes out of the range of a `Fixed<T, N>`, `using` without `IDisposable`, union members in `is`, `switch`
  over error codes, function names and lambdas converted to `Action`/`Func` (signature, parameters, `ref` parameters,
  `thread` functions), calls through function values, variables changed in a lambda, interface parameters in a lambda,
  `var` with a lambda, the binding of `is not`.
- Generic bodies: a value of a type parameter offers only the methods of its constraints (and `ToString`); calling
  another one is an error, also if the generic function is never used.

## [0.19] - 2026-10-01

### Standard library
- `DateTime`, `TimeSpan`, `DayOfWeek` and `Stopwatch`: the clock and time zone, calendar arithmetic, formatting
  (`ToString("yyyy-MM-dd HH:mm")`, ISO 8601) and parsing; `Thread.Sleep`.
- Streams: `FileStream` (reading and writing in pieces, seeking), `StreamReader` (`ReadLine`), `StreamWriter`.
- `File.Move`, `File.GetLastWriteTime`/`GetLastWriteTimeUtc`, `Directory.Delete` (also recursive), `Directory.Move`;
  `IoError.CannotMove`.
- An operating system layer (`stdlib/os/`) that the compiler picks for the target (Windows, POSIX, AmigaOS).

## [0.18] - 2026-10-01

### m68k backend
- Division by powers of two uses shifts instead of `divs`/`divu` (signed division still rounds towards zero).
- The bounds check needs fewer instructions to get the length of a string or array.
- The optimization level controls inlining: `-O0` inlines nothing, `-O1` only functions that are not larger than their
  call (smaller programs), `-O2`/`-O3` also larger functions in loops.
- demo-amiga-hw: about 122,000 cycles per frame (was 129,000).

## [0.17] - 2026-10-01

### Language
- `new { ... }` and `new()` take their type from wherever it is known: declarations, assignments, return values,
  arguments (when all overloads agree on the parameter), fields of an initializer, `Optional<T>`/`Error<T>`.

### Tools
- `cshiftc --clear-cache` deletes the toolchains a standalone cshiftc has unpacked.

## [0.16] - 2026-09-30

### Language
- `unsafe` on a whole function or method (`unsafe void Render() { ... }`) and before a single statement
  (`unsafe Memory.Free(p);`).
- `Player p = new { X = 1 };` and `Player p = new();` in declarations with a type.

### Tools
- `cshiftc new` names the compiler as it was started (`cshiftc run`) in its hint.

## [0.15] - 2026-09-30

### Amiga
- A second backend, CShift's own 68000 code generator, assembler and linker: `--target m68k-amigaos` builds AmigaOS
  executables (68000, AmigaOS 1.3 and later) without LLVM or an Amiga toolchain; `--backend`, `--emit-asm`.
- AmigaOS libraries from the NDK's SFD files: `using Gfx from "graphics_lib.sfd";` (register calls, libraries opened
  at startup); `--ndk`, `"ndk"` in cshift.json, `CSHIFT_NDK`.
- `Amiga.Hardware`: take over the machine, copper, vertical blank, chip memory.
- A C library on exec/dos, soft float and math functions for the 68000.
- Demos: demo-amiga-hw (copper raster bars, 50 frames per second on an A500) and demo-amiga-ndk (a rotating cube in an
  Intuition window).

### Standard library
- `FastTrig`: sine, cosine, tangent and atan2 from tables, with integer angles and fixed point results.
- `Memory.VolatileRead` / `Memory.VolatileWrite`.

### Compiler
- 32-bit targets: the pointer size comes from the target triple.

## [0.14] - 2026-09-29

### Tools
- Hover and go to definition for namespaces, function pointer fields of C structs and lines of C headers.

### Language
- `void*` converts to C function pointers.

## [0.13] - 2026-09-29

### Tools
- Hover shows built-in functions, declarations and the declared types in generic bodies.

## [0.12] - 2026-09-29

### Language
- Integer arithmetic in the target type: `uint8 r = a + 1;` without a cast (also in arguments and `?:` branches).
- `--unchecked` / `"unchecked": true`: integer overflow wraps around; `--checked` overrides it.

## [0.11] - 2026-09-28

### Tools
- VS Code integration: `cshiftc check` and `cshiftc query`; the extension shows the errors of the program, hover and
  go to definition.

## [0.10] - 2026-09-28

### Compiler
- One run reports several errors (up to 50): a semantic pass checks declarations, function bodies, global initializers
  and constants before code generation; generic bodies are checked once, type arguments are inferred from lambdas.

### Standard library
- Number formats: `ToString("F2")`, `$"{x,8:F2}"`.

### Other
- CShift is released under the MIT license.

## [0.09] - 2026-09-27

### Standard library
- `Stack<T>`, `Queue<T>`.

### Language
- `embed("*.txt")` and `embed_filenames("*.txt")`: the contents and names of all matching files.
- Panics show where they happened (`file:line:column in Function`).

## [0.08] - 2026-09-27

### Language
- `Fixed<T, N>`: fixed-size arrays stored inline.
- Collection expressions as `Optional<T>` and `Error<T>`.

## [0.07] - 2026-09-26

### Language
- `embed("file")`: a file's exact content as a string constant.
- `ReadOnlySlice<T>`, constant slices, `Enum<T>.Count/Min/Max/Values/Names`.

## [0.06] - 2026-09-26

### Language
- Collection expressions: `[a, b, ..c]` as arrays, slices, `List<T>`, `HashSet<T>`, ...

### Standard library
- String helpers work on slices.

## [0.05] - 2026-09-26

### Language
- Slices: `a[i..j]`, `a[^n]`, `Slice<T>`, `StringSlice`.
- Exhaustive `switch` over enums, unions and error codes; enums as text are the names of their members.

### Standard library
- Typed errors.

## [0.04] - 2026-09-26

The first release of the self-hosted compiler (cshiftc written in CShift).

### Language
- Lambdas and closures, string interpolation, `ToString()` for structs.
- Interface values; interfaces as `ref`/`const ref` parameters without boxing.
- Sum types: `union Shape : IShape { Circle, Rect }`.
- Error enums and typed results `Error<T, E>`; `is error e`, `is not`, `is null`.
- `Mutex<T>`; strings are copied into threads.
- `List<T>`: `ForEach`, `Where`, `Select`, `Any`, `All`, `FindIndex`.

## [0.03] - 2026-09-25

- Release builds are tested on Linux and Windows.

## [0.02] - 2026-09-25

- Threads: `thread` functions, `start`, `Thread`/`Thread<T>`, `SharedPtr<T>`.
- A standalone, self-extracting single-file executable.

## [0.01] - 2026-09-22

The first release (compiler written in C++ against LLVM).

- The language: structs, generics, interfaces, `Error<T>`/`Optional<T>`, ARC, enums, global variables, constants.
- Standard library: `List`, `Dictionary`, `File`, `Encoding`, `Math`, string helpers.
- Projects (`cshift.json`, `cshiftc new/build/run`), C header import, function pointers.
- VS Code extension with syntax highlighting and snippets.
