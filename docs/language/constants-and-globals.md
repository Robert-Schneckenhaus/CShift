← [Language guide](README.md)

# Constants and global variables

## `const`

A constant is declared at the top level of a file, in a struct ([below](#constants-in-structs)) or inside a
function, and must always be initialized:

```csharp
const int MaxPlayers = 8;
const double Pi = 3.14159;
const string Greeting = "Hello, " + "World!";     // string concatenation is allowed
const Color Favorite = Color.Green;                 // enum members too
const int Doubled = MaxPlayers * 2;                  // other constants, operators, casts
```

Only numbers, `bool`, `char`, `string` and enums are allowed as a constant's type. A local constant (inside a
function) has no storage — its value is inlined wherever it's used, and assigning to it is an error. A top-level
constant may be used before its own declaration in the file, and is checked even if nothing ever uses it.

**The compiler evaluates every constant at compile time**, following the exact same rules the generated code would
use at run time (literal types, the target type or promotion of small integers (see
[basics](basics.md#integer-arithmetic-and-the-target-type)), checked arithmetic, shifts, comparisons, casts that
saturate floating-point values, string concatenation). The difference is that overflow, division by zero, and
similar problems are reported as **compile errors**, not runtime panics:

```csharp
const int Broken = 2147483647 + 1;   // compile error: integer overflow in a constant expression
```

The same rules apply to enum member values (`B = A * 2`, `C = sizeof(int64)` are both fine).

A constant always names its type: `const var` is an error.

### Constant slices

A constant can also hold several values, as a `ReadOnlySlice<T>` of numbers, `bool`, `char`, `string` or enums,
written as a [collection expression](arrays-strings-collections.md#collection-expressions) that may spread other
constant slices:

```csharp
const ReadOnlySlice<int> Primes = [2, 3, 5, 7];
const ReadOnlySlice<int> More = [..Primes, 11, 13];
const ReadOnlySlice<string> Names = ["Red", "Green", "Blue"];

const int Largest = More[^1];                  // indexing, ^n, slicing and Length work in constants too
const int Count = Primes[1..].Length;          // 3
const int Letters = "hello".Length;            // (also for constant strings)
```

A constant slice can also hold other constant slices, as a `ReadOnlySlice<ReadOnlySlice<T>>` (or deeper). Each inner
slice is a block of its own; the outer one holds views of them, so the inner slices may differ in length:

```csharp
const ReadOnlySlice<uint32> Dusk = [0xff1b1f45, 0xff2e2756, 0xff4a2f63];
const ReadOnlySlice<uint32> Night = [0xff03040b, 0xff050814];
const ReadOnlySlice<ReadOnlySlice<uint32>> Daytime = [Dusk, Night, [0xff2a5d9e]];

uint32 color = Daytime[time][i];               // a view, no copy
const int NightCount = Daytime[1].Length;      // 2
```

* **Arrays and `Slice<T>` cannot be constants**, because their elements can be changed; the error suggests
  `ReadOnlySlice<T>`. A constant slice cannot be changed at all (it is [read-only](arrays-strings-collections.md#slices)),
  `ToArray()` gives a normal copy.
* The elements are stored once in static memory: using a constant slice copies and allocates nothing.
* An index or a range outside the slice is a compile error.
* A `thread` function may read global constants, constant slices included. As a *parameter* of a thread, a constant
  slice is copied like any `ReadOnlySlice<T>`.
* [`Enum<T>.Values` and `Enum<T>.Names`](enums.md#enumt-facts-about-an-enum) are constant slices as well.

### Constants in structs

A struct can hold constants of its own: the values that belong to it stay with it, instead of `PngSignature`,
`PngHeaderSize` ... at the top level.

```csharp
struct Png
{
    const ReadOnlySlice<uint8> Signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
    const int HeaderSize = Signature.Length + 8;     // the other constants of the struct by their names
    const int _ChunkLimit = 1 << 20;                  // private: only the struct sees it

    Fixed<uint8, HeaderSize> Header;                  // a field's type sees them too

    static bool IsPng(ReadOnlySlice<uint8> data)
    {
        return data.Length >= HeaderSize && data[0] == Signature[0];   // and its methods
    }
}

var bytes = new uint8[Png.HeaderSize];                // elsewhere: Type.Name
```

* Outside of the struct a constant is written `Png.HeaderSize` (or with its namespace, `Formats.Png.HeaderSize`);
  inside of it, in its methods, its other constants and the types of its fields, the name alone is enough. There it
  hides a constant of the same name outside of the struct.
* A name with `_` is private to the struct, like a field.
* The rules are those of a top-level constant: the same types, computed when the program is compiled, usable in other
  constants, `case` labels and the size of `Fixed<T, N>`.
* A constant cannot share its name with a field or a method of the struct, and a generic struct (`Box<T>`) has no
  constants. There are no static fields: a value that changes is a [global variable](#global-variables).

### Embedded files: `embed`, `embed_filenames` and `embed_lines`

`embed("file")` reads a file when the program is compiled and makes its content a string constant - for shaders,
translations, version files and the like:

```csharp
const string Shader = embed("shaders/sprite.glsl");
const string Version = embed("version.txt");
```

With a wildcard (`*` for any characters, `?` for one) in the file name, `embed` reads all matching files and gives
their contents as a constant `ReadOnlySlice<string>`, sorted by file name. `embed_filenames` gives the names of the
same files (without the folder), in the same order, so the two slices belong together:

```csharp
const ReadOnlySlice<string> Levels = embed("levels/*.txt");
const ReadOnlySlice<string> LevelNames = embed_filenames("levels/*.txt");   // "1-intro.txt", "2-cave.txt", ...

for (var i = 0; i < Levels.Length; i += 1)
    Console.WriteLine(LevelNames[i] + ": " + Levels[i].Length.ToString() + " characters");
```

Declared as `const ReadOnlySlice<uint8>`, `embed("file")` gives the **bytes** of a file of any kind - fonts, images,
sounds, compressed data - exactly as they are on disk (a byte order mark, NUL bytes and bytes that are not UTF-8
included):

```csharp
const ReadOnlySlice<uint8> Logo = embed("assets/logo.png");
const ReadOnlySlice<uint8> Font = embed("assets/ui.ttf");

var logo = try Image.Decode(Logo);      // decoded at run time, from the program's own data
```

The bytes are written into the program as one block (no copy, no allocation at run time), like a string literal. The
constant is an ordinary constant slice: `Logo.Length`, `Logo[0]` and `Logo[..8]` are constants too. It reads one file.
The bytes of several files, sorted by file name like `embed("dir/*.txt")`, are a
`const ReadOnlySlice<ReadOnlySlice<uint8>>`: `const ReadOnlySlice<ReadOnlySlice<uint8>> Tiles = embed("tiles/*.bin");`
(`embed_filenames` with the same pattern gives their names).

`embed_lines` reads one file and gives its lines as a constant `ReadOnlySlice<string>` - word lists, maps of a level,
the rows of a sprite:

```csharp
const ReadOnlySlice<string> Words = embed_lines("words.txt");
const ReadOnlySlice<string> Ship = embed_lines("ship.txt");    // "..11..", ".1221.", ...

Console.WriteLine(Words.Length.ToString() + " words, the first is " + Words[0]);
```

The lines are without their line ends (`\n` or `\r\n`, so a file checked out with Windows line ends gives the same
lines); a line end at the end of the file does not start another, empty line, and an empty file has no lines. A
wildcard is an error: for several files use `embed("*.txt")`.

* **Result type:** with a wildcard it is always `const ReadOnlySlice<string>` (empty if no file matches); without one
  it is `const string` (`embed_filenames("x.txt")` gives `"x.txt"` and checks that the file exists), or
  `const ReadOnlySlice<uint8>` for the bytes of the file. `embed_lines` is always `const ReadOnlySlice<string>`. The
  constant must be declared with exactly this type.
* **Wildcards only in the file name:** `embed("data/*.json")` is fine, `embed("*/a.json")` is an error. Folders never
  match, and subfolders are not searched.
* **Only like this:** `embed(...)`/`embed_filenames(...)`/`embed_lines(...)` is the whole initializer of a constant (top level or local).
  It does not exist at run time, cannot be part of a larger expression, and its argument must be a string literal.
  The constants are ordinary constants afterwards: `[..LevelNames, "extra.txt"]` is a constant slice too.
* **Exact content:** the constant holds the file's text unchanged - quotes, backslashes, `\r\n` and `\n` stay as they
  are (only a UTF-8 byte order mark is dropped), so `File.WriteAllText(path, Shader)` writes the same content. The file
  must be UTF-8 text; for any other file use `const ReadOnlySlice<uint8>`, which keeps every byte.
* **Where the file is searched:** an absolute path is used as it is. Otherwise the path is relative to the source file
  that contains `embed`, and if the file is not there, relative to the project folder (the folder of `cshift.json`).
  A missing file is a compile error that lists where it was looked for. For a wildcard the folder is searched the same
  way: the first folder that has a matching file is used.
* The file is read on every build, so a change to it is picked up the next time the program is compiled.
* `embed`, `embed_filenames` and `embed_lines` are keywords, so they cannot be used as names.

## Global variables

A global variable is declared at the top level, with any type, with or without an initializer:

```csharp
int RequestCount;                          // starts at 0 (the zero value)
List<string> Log = List<string>.Create();   // an arbitrary initializer expression

void RecordRequest()
{
    RequestCount += 1;
    Log.Add("request " + RequestCount.ToString());
}
```

Initializers run before `Main`, in declaration order (and, across files, in the order the files are given to the
compiler). **The compiler checks that order:** an initializer must not read a global that's initialized later, or
itself — including indirectly, through a function it calls:

```csharp
int First = Second + 1;   // compile error: uses Second before it is initialized
int Second = 5;
```

A global with no initializer can be read at any time, since its zero value is already well-defined. Globals are
ordinary lvalues — assign to them, pass with `ref`, take their address in `unsafe`, call methods on them, modify
their fields — and name resolution follows the same rules as for constants (the file's namespace, `using`, or
qualified as `Ns.Counter`). Values that own heap memory (strings, arrays, lists, …) are released once `Main`
returns. There's no `var` for a global (the type has to be written out), and reference counts aren't atomic, so
globals aren't safe to share across threads.

Next: [C interop (FFI)](ffi-and-interop.md).
