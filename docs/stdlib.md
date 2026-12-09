# Standard library

← [Documentation](README.md)

The standard library is written in CShift itself (`stdlib/*.cshift`) and embedded in the compiler. Only what a program
actually uses gets compiled (generics are instantiated per type). Examples are in `tests/cases/stdlib_*.cshift`.

| Namespace | File | Contents |
|---|---|---|
| global | `core.cshift` | `IDisposable`, `IComparable<T>`, `IEquatable<T>`, `IHashable`, `sqrt` |
| `Assert` | `assert.cshift` | the checks of [tests](language/testing.md): `Assert.Equal(expected, actual)`, `True`, `False`, `NotEqual`, `Near`, `Fail` |
| global | `tuple.cshift` | `Tuple2<T1, T2>` to `Tuple7<...>`: the structs behind tuple types, `(int, string)` ([tuples](language/tuples.md)) |
| `System` | `list.cshift`, `dictionary.cshift`, `hashset.cshift`, `stack.cshift`, `queue.cshift`, `slotmap.cshift`, `stringbuilder.cshift`, `errors.cshift` | `List<T>`, `Dictionary<K,V>`, `HashSet<T>`, `Stack<T>`, `Queue<T>`, `SlotMap<T>`, `Handle<T>`, `KeyValuePair<K,V>`, `StringBuilder`, `ParseError` (`using System;`) |
| `System.IO` | `file.cshift`, `directory.cshift`, `stream.cshift`, `io_errors.cshift` | `File`, `Directory`, `Path`, `FileStream`, `StreamReader`, `StreamWriter`, `SeekOrigin`, `IoError` (`using System.IO;`) |
| `System.Text` | `encoding.cshift`, `encoding_errors.cshift`, `regex.cshift` | `Encoding`, `EncodingError`, `Regex`, `RegexMatch`, `RegexError` (`using System.Text;`) |
| `System.Json` | `json.cshift` | `Json`, `JsonValue`, `JsonKind`, `JsonError` (`using System.Json;`) |
| `System.Diagnostics` | `process.cshift`, `stopwatch.cshift` | `Process`, `Stopwatch` (`using System.Diagnostics;`) |
| `Char` | `char.cshift` | `Char.IsDigit/IsLetter/IsLetterOrDigit/IsHexDigit/IsWhiteSpace/IsUpper/IsLower/ToUpper/ToLower/HexValue` |
| `ConsoleInput` | `console.cshift` | `ReadLine`, which the compiler calls for `Console.ReadLine()` |
| `System.Native` | `args.cshift` | a helper function for `Main(string[] args)` |
| `Math` | `math.cshift` | math functions and constants (without `using`: `Math.Sqrt(2)`) |
| `FastTrig` | `fasttrig.cshift` | table-based trigonometry with integer angles and fixed point results (`FastTrig.Sin(angle)`) |
| `String` | `string.cshift` | string helpers, visible as methods on `string` |
| `System.Native` | `native.cshift` | C imports (`fopen`, `sin`, `pthread_mutex/cond_*`, …), also usable by your own programs (`using System.Native;`) |
| `System.Threading` | `thread.cshift`, `mutex.cshift` | `Thread`/`Thread<T>`, `SharedPtr<T>`, `Mutex<T>` (`using System.Threading;`, see [threading.md](language/threading.md)) |
| `System` | `random.cshift` | `Random`: seeded pseudo-random numbers |
| `System` | `datetime.cshift` | `DateTime`, `TimeSpan`, `DayOfWeek` |
| `System.Compression` | `compression.cshift` | `Deflate`, `Zlib`, `Gzip`, `Crc32`, `Adler32`, `CompressionError` |
| `System.Drawing` | `drawing.cshift` | `Color`, `Point`, `Size`, `Rect`, `Vector2`: the basic types of 2D graphics, shared by System.Image, System.Graphics and System.Ui, see [graphics.md](graphics.md#systemdrawing) |
| `System.Image` | `image.cshift`, `image_png.cshift`, `image_bmp.cshift`, `image_ppm.cshift` | `Image`, `ImageFormat`, `ImageError`: PNG, BMP and PPM files |
| `System.Net` | `net.cshift` | `TcpListener`, `TcpConnection`, `NetError`: TCP connections over IPv4 (`using System.Net;`) |
| `System.Net` | `http.cshift` | `Http`, `HttpRequest`, `HttpResponse`, `HttpUrl`, `HttpError`: HTTP and HTTPS requests (`using System.Net;`): Windows (WinHTTP), Linux (libcurl) |
| `System.Audio` | `audio.cshift` | `AudioOutput`, `AudioError`: sound output of 16-bit samples, mono or stereo (`using System.Audio;`): Windows (waveOut), Linux (ALSA), the browser (Web Audio) |
| `System.Graphics` | `graphics_window.cshift`, `graphics_canvas.cshift`, `graphics_font.cshift`, `graphics_fonts.cshift`, `graphics_font_tiny.cshift`, `os/*/window.cshift`, `amiga/window.cshift` | `Window`, `Input`, `Key`, `KeyModifiers`, `Canvas`, `Font`, `SpriteSheet`, `Flip`, `Scaling`, `Cursor`, `Clipboard`, `WindowError`: windows on Windows (Win32), Linux (X11), in the browser (a canvas) and on AmigaOS (Intuition), the keyboard and the mouse, drawing into images, bitmap fonts; 2D games, see [graphics.md](graphics.md) |
| `System.Ui` | `ui.cshift`, `os/*/ui.cshift`, `amiga/ui.cshift` | `Ui`, `Theme`, `UiCommand`, `UiTreeNode`, `FileDialogMode`: user interfaces in immediate mode on the window of System.Graphics, drawn by its canvas or as drawing commands, see [ui.md](ui.md) |
| `System` | `os/…`, `amiga/os.cshift` | the operating system layer (`_Os`: clock, time zone, file times, seeking; `_Net`: sockets; `_AudioOs`: the sound output); the compiler adds the one of the target |
| `Amiga` | `amiga/hardware.cshift` | `Hardware`: the Amiga's custom chips (take over the machine, copper, vertical blank, chip memory); only for `m68k-amigaos`, see [amiga.md](amiga.md#the-custom-chips-amigahardware) |
| `Amiga` | `amiga/graphics.cshift` | `Screen`, `Bitmap`, `Sprite`, `CopperList`, `Blitter`, `SystemFont`: graphics with the blitter, sprites and the copper; only for `m68k-amigaos`, see [amiga.md](amiga.md#graphics-amigascreen-bitmap-the-blitter-and-sprites) |

Since 0.50 files, text, JSON, threads and processes have namespaces of their own (`System.IO`, `System.Text`,
`System.Json`, `System.Threading`, `System.Diagnostics`); the collections, `StringBuilder`, `DateTime` and `Random` stay
in `System`. A program that names e.g. `File` with only `using System;` still compiles up to 0.59, with a warning that
names the `using` to add; from 0.60 on that `using` is required. In a project, the namespaces can also be listed once
in `"usings"` of `cshift.json` ([projects](language/projects.md)).

**`List<T>`** — a growable array. Create it with `List<int>.Create()` or a collection expression (`List<int> xs = [];`).
`Add`, `AddRange(T[])`, `Insert(i, v)`, `RemoveAt(i)`, `Remove(v)`, `Clear()`, `Get(i)` / `list[i]`, `Set(i, v)` /
`list[i] = v`, `Count()`, `Capacity()`, `IndexOf(v)`, `Contains(v)` (T: `IEquatable<T>`), `Sort()` (T:
`IComparable<T>`, stable), `Reverse()`, `ToArray()`; with functions: `ForEach(action)`, `Where(test)` (a new list),
`Select<U>(convert)`, `Any(test)`, `All(test)`, `FindIndex(test)` (`list.Where(x => x > 0)`), `IsCreated()`.
`foreach (var x in list)` works, and `foreach (var (i, x) in list.Index())` gives the index with each element (also on
arrays and slices: `names.Index()`; a cursor, nothing is allocated). An invalid index ends the program with a panic.

**`Dictionary<TKey, TValue>`** — a hash table. `Create()`, `Set(k, v)` / `dict[k] = v`, `Get(k)` / `dict[k]` (panics
if the key is missing), `Add(k, v)` (`Error<void>`, fails on a duplicate key), `TryGet(k)` (`Optional<TValue>`), `GetOrDefault(k, fallback)`, `ContainsKey(k)`, `Remove(k)`,
`Clear()`, `Count()`, `Keys()`, `Values()`, `Entries()` (`KeyValuePair<K,V>[]`). Keys must satisfy `IEquatable` and
`IHashable`: numbers, `bool`, `char`, enums and `string` do so out of the box; your own structs define
`bool Equals(T other)` and `int GetHashCode()`.

> Since there are no classes, `List` and `Dictionary` are small structs that point at shared storage: copies
> (assignment, arguments) see the same elements. The storage is made by `Create()` (or `[]`). The zero value — `new()`,
> `new List<T>()`, a field that was not given a value — is an empty container without storage: it can be read (`Count()`
> is 0, `foreach` runs no turn), but `Add`/`Set`/`Append`/`Push`/`Enqueue` panic. `IsCreated()` tells which one it is.
> The same holds for `HashSet`, `Stack`, `Queue` and `StringBuilder`.

**`StringBuilder`** — builds text in a buffer (`Append` takes strings and string slices; `text += ...` on a local
variable is in place as well, see [strings](language/arrays-strings-collections.md#strings)): `var sb = StringBuilder.Create(); sb.Append("x"); sb.Append('c'); sb.AppendLine("…");
sb.Length(); sb.Get(i); sb.Clear(); string s = sb.ToString();` (a handle to shared storage, like `List`).
**`HashSet<T>`** — `Create()`, `Add(v)` (`true` if it was new), `Contains(v)`, `Remove(v)`, `Count()`, `Clear()`,
`ToArray()`.
**`Stack<T>`** (last in, first out) — `Create()`, `Create(capacity)`, `Push(v)`, `Pop()`, `Peek()` (both panic when
empty), `TryPop()`, `TryPeek()` (`Optional<T>`), `Count()`, `Get(i)` (0 = top), `Contains(v)`, `Clear()`, `ToArray()`
(top first). `foreach` goes from the top down.
**`Queue<T>`** (first in, first out, a ring buffer) — `Create()`, `Create(capacity)`, `Enqueue(v)`, `Dequeue()`,
`Peek()` (both panic when empty), `TryDequeue()`, `TryPeek()` (`Optional<T>`), `Count()`, `Get(i)` (0 = front),
`Contains(v)`, `Clear()`, `ToArray()` (front first). `foreach` goes from the front to the back. Both are handles to
shared storage, like `List`.
**`SlotMap<T>`** (`slotmap.cshift`) — elements reached by `Handle<T>` that stays invalid once its element is removed,
also when the place is reused ([SlotMap](language/arrays-strings-collections.md#slotmapt-handles-instead-of-references)):
`Create()`, `Create(capacity)`, `Add(v)` (returns the handle), `Get(h)` / `map[h]` (panics for a handle without
element), `Set(h, v)` / `map[h] = v`, `TryGet(h)` (`Optional<T>`), `Contains(h)`, `Remove(h)` (`true` if it was
there), `Count()`, `Clear()`, `Handles()`. `foreach (var (handle, value) in map)`. A handle to shared storage, like
`List`. `Handle<T>` has `Slot`, `Generation`, `IsNone()`, `Equals`, `GetHashCode` and `ToString` (`#slot.gen`).
**Number formats** (`numberformat.cshift`) — `x.ToString("F2")`, `$"{x,8:F2}"`: `D`, `X`, `B`, `F`, `N`, `E`, `P`, `G`
with up to two digits, see [number formats](language/arrays-strings-collections.md#number-formats-and-alignment).
`NumberFormat.Check(format, floatingPoint)` tells why a format is not valid (`""` if it is).
**`Process.Run("command")`** (`System.Diagnostics`) runs a command line through the shell and returns its exit code (what the program wrote
before is written out first, so the output of the command comes after it); `RunCapture("command")`
also captures what it wrote to stdout (`Optional<string>`); `GetEnv("NAME")` reads an environment variable
(`Optional<string>`); `IsWindows()` and `IsMacOS()` report the platform; `ExecutablePath()` is the full path of the
running program (`Optional<string>`: null on macOS for now, WebAssembly and AmigaOS). `RunCapture` can run in a
`thread` function while the main thread reads the console: it reads the pipe without holding the lock of the C
stream, which `Console.ReadLine` and `Run` would wait for when they write out what is held back.
**`Directory`** (`System.IO`) — `Exists(path)`, `Create(path)` (including parent directories), `GetEntries(path)` (names, sorted),
`FindFiles(path, extension)` (recursive, sorted), `GetCurrentDirectory()` (C library calls, no shell),
`Delete(path [, recursive])` (an empty directory, or everything in it), `Move(source, target)` (`IoError<void>`).
**`Path`** (`System.IO`) — `Combine`, `Normalize`, `GetDirectory`, `GetFileName`, `GetExtension`, `GetStem`, `ChangeExtension`,
`IsRooted`, `GetFullPath` (absolute, without `.`/`..`), `GetRelativePath(from, to)`.
**Command line:** `int Main(string[] args)` receives the arguments without the program name. `Console.WriteError(Line)`
writes to stderr, `string.FromCStr(char*)` copies a C string (`unsafe`) into a `string`. `Console.ReadLine()` reads a
line of the standard input (`Optional<string>` without the line break, `null` at its end; `console.cshift`): what was
written before is shown first, so `Console.Write("Name: ")` is a prompt.

```csharp
Console.Write("Name: ");
if (Console.ReadLine() is string name)
    Console.WriteLine("Hello, " + name);
```

**`File`** (`System.IO`; static, text is UTF-8 by default): `ReadAllText(path [, encoding])`, `ReadAllLines(path [,
encoding])` (`string[]` without the line breaks, `\n` or `\r\n`), `ReadAllBytes(path)`, `WriteAllText(path, text [,
encoding])`, `WriteAllLines(path, lines [, encoding])` (each line followed by `\n`), `WriteAllBytes(path, bytes)`, `Exists(path)`, `Delete(path)`,
`Copy(source, target [, overwrite])`, `Move(source, target [, overwrite])`, `GetLastWriteTime(path)` /
`GetLastWriteTimeUtc(path)` (`IoError<DateTime>`), `SetLastWriteTime(path, time)` / `SetLastWriteTimeUtc(path, time)`
(also for folders; on POSIX systems the time of the last access is set too). Reading returns
`IoError<string>` or `IoError<uint8[]>`, writing, copying and deleting return `IoError<void>` (see *Error codes*
below); a UTF-8 BOM is skipped when reading text. Paths go to the C library unchanged (so, on Windows, no non-ASCII characters in the path).
Paths, names and commands (`File`, `Directory`, `Path`, the streams, `Process`) are `StringSlice` parameters: a string,
or a part of one such as `line.Trim()`, is passed without `.ToString()`; a part that does not reach the end of its
string is copied for the C library, a whole string is not.

```csharp
using System;
using System.IO;

Error<string> Load(string path)
{
    var text = try File.ReadAllText(path);
    try File.WriteAllText(path + ".bak", text);
    return text.Trim();
}
```

**Error codes** ([error enums](language/error-handling.md#error-enums-typed-error-codes), `stdlib/errors.cshift`):

| Enum | Members | Returned by |
|---|---|---|
| `IoError` | `CannotOpen` (1), `CannotWrite` (2), `CannotDelete` (3), `AlreadyExists` (4), `InvalidText` (5), `CannotCreate` (6), `CannotMove` (7) | `File.*`, `Directory.Delete/Move`, the streams |
| `ParseError` | `Invalid` (1), `OutOfRange` (2) | `ParseInt`, `ParseInt64`, `ParseDouble` |
| `EncodingError` | `OutOfBounds` (1), `NotAscii` (2), `InvalidUtf8` (3) | `Encoding.GetString` |
| `NetError` (`System.Net`) | `CannotResolve` (1), `CannotConnect` (2), `CannotListen` (3), `ConnectionLost` (4), `NotSupported` (5) | `TcpListener`, `TcpConnection` |
| `HttpError` (`System.Net`) | `InvalidUrl` (1), `CannotResolve` (2), `CannotConnect` (3), `Timeout` (4), `Failed` (5), `NotSupported` (6) | `Http.Send`, `Get`, `Post` |
| `AudioError` (`System.Audio`) | `NotSupported` (1), `NoDevice` (2), `CannotOpen` (3) | `AudioOutput.Open` |

A caller can match a code (`case IoError.CannotOpen:`, `if (r is IoError code)`); a typed result converts to a
plain `Error<T>`, and `try` passes it on from a function returning `Error<T>` or the same typed result.

**`TcpListener`, `TcpConnection`** (`System.Net`) — TCP over IPv4 on Windows, Linux and macOS (WebAssembly and AmigaOS
report `NetError.NotSupported`). A server: `TcpListener.Start("127.0.0.1", port)` (`"0.0.0.0"` for every network;
port 0 takes a free one, `Port()` says which), `Pending(milliseconds)` (a client is waiting), `Accept()`, `Stop()`. A
client: `TcpConnection.Connect(host, port)` (a name or an address). A connection: `Read(buffer, offset, count)` (what
has arrived; 0 when the other side closed it), `Write(bytes)`, `WriteText(text)`, `WaitForData(milliseconds)`,
`Close()`. Waiting with a time limit (-1: none) lets one thread serve several connections. Both are `IDisposable`
handles: copies share the socket. Errors are `NetError`s; sending to a connection that the other side closed is an
error, not the end of the program.

```csharp
using System;
using System.Net;

using var listener = try TcpListener.Start("127.0.0.1", 8080);
using var client = try listener.Accept();
var request = new uint8[4096];
int got = try client.Read(request, 0, request.Length);
try client.WriteText("HTTP/1.1 200 OK\r\nContent-Length: 6\r\nConnection: close\r\n\r\nHello\n");
```

**`Http`, `HttpRequest`, `HttpResponse`** (`System.Net`) — HTTP and HTTPS requests. `Http.Send(request)` sends an
`HttpRequest` and waits for the `HttpResponse` (`HttpError<HttpResponse>`); `Http.Get(url)` and
`Http.Post(url, contentType, body)` are the short forms. A request: `HttpRequest.Create(method, url)`, `SetHeader(name,
value)` (replaces one of the same name), the fields `Method`, `Url`, `Headers` (a `List<string>` of `Name: value`
lines), `Body` (UTF-8 text) and `TimeoutMilliseconds` (0: 60 s). A response: `Status`, `IsSuccess()` (2xx), `Body`,
`RawHeaders` and `Header(name)` (`Optional<string>`, the case of the name does not matter). A status like 404 or 500 is
a response, not an error; errors are `HttpError`s (the table above). Redirects are followed, gzip and deflate
decompressed. `Http.ParseUrl(url)` gives the parts (`HttpUrl`: `Secure`, `Host`, `Port`, `Path`) or null,
`Http.Escape(text)` percent-encodes a query value. Windows: WinHTTP, with the certificates and the proxy of the system;
Linux: libcurl, loaded with dlopen when a request is sent (`libcurl4`; proxies from `https_proxy`/`no_proxy`); macOS,
WebAssembly and AmigaOS: `HttpError.NotSupported` for now (`Http.Supported()` tells). A request waits for its answer:
a program with a window sends it from a `thread` function (requests keep no global state) and looks in its frames
whether the thread is done.

```csharp
using System;
using System.Net;

thread HttpError<HttpResponse> Ask(string body)
{
    var request = HttpRequest.Create("POST", "https://example.com/api");
    request.SetHeader("Content-Type", "application/json");
    request.Body = body;
    return Http.Send(request);
}

var call = start Ask("{\"question\": 42}");
// ... frames of the window: if (call.IsCompleted()) ...
switch (call.Join())
{
    case HttpResponse r: Console.WriteLine($"{r.Status}: {r.Body}"); break;
    case error e: Console.WriteLine("failed: " + e.Message); break;
}
```

**`AudioOutput`** (`System.Audio`) — plays sound that the program makes: signed 16-bit samples, 1 or 2 channels
(interleaved), 8000 to 192000 frames a second. `AudioOutput.Open(sampleRate, channels [, bufferMilliseconds])` (250 ms
by default; one output at a time). The program writes ahead into the buffer of the output and refills it regularly,
without a thread: `Writable()` is the number of frames that fit now, `Write(samples)` (or `WriteSigned8(bytes)`, 8-bit
samples as on the Amiga) takes what fits and returns the frames taken, `Queued()` is the number of frames written but
not heard yet (the frame being heard: written minus queued). `Pause()`, `Resume()`, `Clear()` (silence at once),
`Close()`. When the buffer runs empty, the output plays silence until the next write. Windows: waveOut of winmm (through
WASAPI on Windows 10 and 11). Linux: ALSA's device "default" (PulseAudio or PipeWire through their ALSA plugin),
libasound is loaded when the output opens. The browser: Web Audio (web/cshift.js), which starts the sound after the
first click or key on the page; the program has to wait for frames there (a [Window](graphics.md) loop): the time of
the browser does not pass inside a loop. Elsewhere (macOS: `NoDevice`, AmigaOS, WebAssembly outside of a browser:
`NotSupported`) opening fails.

```csharp
using System;
using System.Audio;
using System.Graphics;
using System.Ui;

using var output = try AudioOutput.Open(44100, 1);
int frame = 0;
while (window.Update())
{
    ui.Begin(window);
    var samples = new int16[output.Writable()];
    for (var i = 0; i < samples.Length; i += 1)
        samples[i] = (int16)(8000.0 * Math.Sin(2.0 * Math.PI * 440.0 * (double)(frame + i) / 44100.0));
    frame += output.Write(samples);
    ui.RequestFrame(20);   // refill in 20 ms
    window.Show(ui);
}
```

**`Encoding`** — `Encoding.UTF8()` and `Encoding.ASCII()`: `GetBytes(string)`, `GetString(uint8[] [, start, count])`
(`EncodingError<string>`: invalid UTF-8, or bytes above 127 for ASCII, are errors), `GetByteCount`, `Name()`. Strings are
always UTF-8 in memory; `GetBytes` with ASCII replaces other characters with `?`. More encodings can be added as a
new `EncodingKind`.

**`Math`** — constants `PI`, `E`, `Tau`; `Abs`/`Min`/`Max`/`Clamp` (int, int64, float, double), `Sign`; `Sqrt`,
`Cbrt`, `Pow`, `Exp`, `Log`, `Log2`, `Log10`, `Hypot`; `Sin`, `Cos`, `Tan`, `Asin`, `Acos`, `Atan`, `Atan2`, `Sinh`,
`Cosh`, `Tanh`, `DegreesToRadians`, `RadiansToDegrees`; `Floor`, `Ceiling`, `Truncate`, `Round` (rounds half to even,
like in C#), `Lerp`, `IsNaN`, `IsInfinity`. Integer arguments are widened to `double` (`Math.Sqrt(2)`).

**`FastTrig`** — trigonometry from tables, without floating point: fast on CPUs without an FPU (the 68000), for
raycasters, rotations and demo effects. Angles are `int`s with 1024 steps per full circle (`Quarter` = 256 = 90°); any
value works, it is taken modulo 1024 with a mask. `Sin`/`Cos` return `int16` in 1.14 fixed point (`SinOne` = 16384 =
1.0), so `(r * FastTrig.Cos(a)) >> 14` scales a length. `Tan`, `Cot`, `Sec` (1/cos) and `Csc` (1/sin) return 16.16
fixed point (`FixedOne` = 65536), 2147483647 or -2147483647 at their poles; `Sec`/`Csc` are the step lengths of a
raycaster's grid walk. `Atan2(y, x)` returns the angle of a vector (0..1023, within one step), `FromDegrees` /
`ToDegrees` convert (rounded). The tables (about 8 KB) are generated by `stdlib/tools/fasttrig.py`.

**String helpers** (`s.Contains(x)` ≙ `String.Contains(s, x)`, static as `string.Join(sep, parts)`) work on
[slices](language/arrays-strings-collections.md#slices): they take `StringSlice` (a `string` converts for free), can
be called on a string or a slice, and the ones that return a part of the text return a **view** (nothing is copied):

| Returns a view (`StringSlice`) | `Trim`/`TrimStart`/`TrimEnd` (white space, or a given character), `Substring` on a slice, `Split` (`StringSlice[]`, by character or string) |
|---|---|
| Queries | `IsNullOrEmpty`, `Contains`, `IndexOf` (also `IndexOf(char, start)`), `LastIndexOf`, `StartsWith`, `EndsWith` |
| New strings | `PadLeft`/`PadRight`, `ToUpper`/`ToLower` (ASCII only), `Replace`, `Repeat`, `Join` (of `string[]` or `StringSlice[]`) |
| Parsing | `ParseInt`/`ParseInt64`/`ParseDouble` (`ParseError<…>`) |

```csharp
string entry = "name = Ann Lee";
int eq = entry.IndexOf('=');
StringSlice key = entry[..eq].Trim();          // "name", a view of 'entry'
string value = entry[eq + 1..].Trim().ToString();   // keep a copy as a string
foreach (var part in "a, b, c".Split(','))     // StringSlice[]: no string per part
    Console.WriteLine(part.Trim());
```

`Equals`, `GetHashCode` (FNV-1a) and `CompareTo` (byte-wise) exist for strings and for `StringSlice` (the same hash
for the same text): both can be keys of a `Dictionary`, elements of a `HashSet` or sorted in a `List`. `+` joins slices
like strings, and `slice.CStr()` (`unsafe`) passes one to C. Positions
are byte offsets; `string.FromBytes(bytes [, start, count])` builds a string from bytes. New helpers are just written
as a function in `namespace String` (the first parameter is the `StringSlice`).

**`Thread`/`Thread<T>`** — the handle returned by `start`ing a `thread` function (`start Foo(args)`; calling one
directly, without `start`, is a compile-time error): `Join()`, `Cancel()`, `CancelAndWait()`, `IsCompleted()`,
`IsCancelled()`, and (`Thread<T>` only) the non-blocking `t is T value` pattern. Real OS threads (pthreads on
every supported platform), isolated from global state; parameters are values, strings and `ReadOnlySlice<T>` (copied for the thread) and
`SharedPtr<T>`/`Mutex<T>` of thread-safe values — see [threading.md](language/threading.md), including
`Thread.Cancelled`.
**`SharedPtr<T>`** — `Create(value)`, `Get()`, `Ptr()` (`unsafe`), `IsNull()`: a box with an atomically
reference-counted handle, safe to share between threads (unlike strings/arrays/containers).
**`Mutex<T>`** — `Create(value)`, `Lock()` (a `MutexGuard<T>` with `Get()`/`Set(v)`, released by `Dispose()`/`using`),
`Get()`, `Set(v)`, `Update(change)` (`counter.Update(n => n + 1)`): a value shared by threads under a lock; values go
in and out as copies (see [threading.md](language/threading.md)).

**`DateTime`** — a date and time of day (0001-01-01 to 9999-12-31, ticks of 100 ns), local or UTC (`IsUtc`):
`Now()`, `UtcNow()`, `Today()`, `Create(y, m, d [, h, min, s [, ms]])` (local), `CreateUtc(...)`,
`FromUnixSeconds/FromUnixMilliseconds` and `ToUnixSeconds/ToUnixMilliseconds`; `Year()`, `Month()`, `Day()`, `Hour()`,
`Minute()`, `Second()`, `Millisecond()`, `DayOfWeek()`, `DayOfYear()`, `Date()`, `TimeOfDay()`; `Add(TimeSpan)`,
`AddDays/AddHours/AddMinutes/AddSeconds/AddMilliseconds(double)`, `AddMonths/AddYears(int)` (Jan 31 + 1 month =
Feb 28/29), `Subtract(DateTime)` (a `TimeSpan`) and `Subtract(TimeSpan)`; `ToLocalTime()`, `ToUniversalTime()`;
`CompareTo`, `Equals` (also for `Sort()` and `Dictionary` keys); `IsLeapYear(year)`, `DaysInMonth(year, month)`.
`ToString()` is `2026-10-01 14:05:09`; `ToString(format)` knows `yyyy yy MMMM MMM MM M dddd ddd dd d HH H hh h mm m
ss s fff ff f tt` (English names), `'text'` and `\x` are copied; `ToIsoString()` gives ISO 8601 with the zone
(`…Z` or `…+02:00`). `DateTime.Parse(text)` (`ParseError<DateTime>`) reads `yyyy-MM-dd[(T| )HH:mm[:ss[.f…]]][Z|±hh:mm]`.
On AmigaOS the clock has no time zone (UTC = local) and a resolution of 1/50 s.
**`TimeSpan`** — a signed duration in ticks: `FromDays/FromHours/FromMinutes/FromSeconds/FromMilliseconds(double)`,
`FromTicks`, `Create(h, m, s)`, `Create(d, h, m, s [, ms])`; the parts `Days()` … `Milliseconds()`, the totals
`TotalDays()` … `TotalMilliseconds()`; `Add`, `Subtract`, `Negate`, `Duration` (absolute), `Multiply(factor)`;
`ToString()` is `[-][d.]hh:mm:ss[.fffffff]`.
**`Stopwatch`** — elapsed time from the monotonic clock: `StartNew()`, `Start()`, `Stop()`, `Reset()`, `Restart()`,
`IsRunning()`, `Elapsed()` (`TimeSpan`), `ElapsedMilliseconds()`, `ElapsedTicks()`. `Thread.Sleep(milliseconds)`
pauses the calling thread.

**`FileStream`** — a file read or written piece by piece: `OpenRead(path)`, `OpenReadWrite(path)`, `Create(path)`,
`Append(path)` (all `IoError<FileStream>`); `Read(buffer, offset, count)` (the number of bytes read, 0 at the end),
`ReadByte()` (-1 at the end), `Write(bytes)` (a `ReadOnlySlice<uint8>`: an array, a part of one, `text.AsBytes()`),
`Write(array, offset, count)`, `WriteByte(b)`, `WriteText(slice)` (UTF-8),
`Position()`, `Seek(offset, SeekOrigin.Begin/Current/End)`, `Length()`, `Flush()`, `Close()` / `Dispose()`.
**`StreamReader`** — `Open(path)`, `ReadLine()` (`Optional<string>`, without `\n` or `\r\n`; null at the end),
`ReadToEnd()`, `EndOfStream()`; a UTF-8 BOM is skipped, invalid bytes become `?`. **`StreamWriter`** — `Create(path)`,
`Append(path)`, `Write(text)`, `WriteLine([text])`, `Flush()`. All three are `IDisposable` (`using var r = try
StreamReader.Open(path);`); a stream is a value around the C library's `FILE`, so keep one owner (copies share it).

```csharp
using var reader = try StreamReader.Open("log.txt");
while (reader.ReadLine() is string line)
{
    if (line.StartsWith("ERROR"))
        Console.WriteLine(line);
}
```

**`Json`, `JsonValue`** — JSON text (RFC 8259): `Json.Parse(text)` (`JsonError<JsonValue>`; the message says the line
and column, `JsonError.TooDeep` above 512 nested arrays/objects); a `JsonValue` has a `Kind` (`JsonKind.Null`, `Bool`,
`Number`, `String`, `Array`, `Object`) and is made with `JsonValue.Null()`, `Bool(b)`, `Number(d)`, `String(s)`,
`NewArray()`, `NewObject()`. Reading: `IsNull()` … `IsObject()`, `AsBool()`, `AsNumber()`, `AsInt()`, `AsInt64()`,
`AsString()` (a panic for another kind), `Count()`; arrays: `v[i]` / `Get(i)`, `Set(i, x)`, `Add(x)`, `Items()`;
objects: `v["key"]` / `Get(key)` (JSON null if missing, so `doc["a"]["b"]` needs no checks), `Has(key)`, `Set(key, x)`,
`Remove(key)`, `Keys()` (in the order they were added). Writing: `ToString()` (compact), `ToIndentedString([spaces])`.
Numbers are doubles (written as integers when they are whole); copies of an array or object share its elements.

```csharp
var doc = try Json.Parse(try File.ReadAllText("config.json"));
int port = doc["server"]["port"].IsNumber() ? doc["server"]["port"].AsInt() : 8080;
var o = JsonValue.NewObject();
o.Set("port", JsonValue.Number(port));
Console.WriteLine(o.ToIndentedString());
```

**`Regex`** — regular expressions: `Regex.Create(pattern)` (`RegexError<Regex>`; the message says what is wrong and
where), `IsMatch(text)`, `Match(text [, start])` (`Optional<RegexMatch>`), `Matches(text)`, `Replace(text,
replacement)` (`$0`, `$1`…`$9`, `${n}`, `${name}`, `$$`), `Split(text)`. A **`RegexMatch`** has `Index`, `Length`,
`Value`, `Group(n)` / `Group(name)` (`""` if the group did not take part), `GroupMatched(n)`, `GroupIndex(n)`,
`GroupCount()`. Syntax: characters and escapes (`\.`, `\n`, `\xHH`, `\uHHHH`), `.`, sets `[a-z]` `[^...]`, `\d \w \s`
`\D \W \S`, `^ $` (lines with `(?m)`), `\A \z`, `\b \B`, groups `(...)`, `(?<name>...)`, `(?:...)`, `|`, `* + ? {n}
{n,} {n,m}` and their lazy forms (`*?`, ...), `(?i)` (ASCII letters) at the start. No backreferences or lookaround.
UTF-8 aware (`.` and sets match a whole character; positions are bytes). A search takes at most (pattern size) x
(text length) steps: the matcher remembers the states it tried, so patterns like `(a*)*b` cannot take exponential time.

```csharp
var date = try Regex.Create("(?<y>\\d{4})-(?<m>\\d{2})-(?<d>\\d{2})");
Console.WriteLine(date.Replace("due 2026-10-01", "${d}.${m}.${y}"));   // due 01.10.2026
```

**`System.Compression`** — `Deflate.Compress(data [, level])` (raw deflate, RFC 1951: the entries of zip files),
`Zlib.Compress` (RFC 1950: PNG) and `Gzip.Compress` (RFC 1952: `.gz` files) give `uint8[]`; levels 0 (stored) to 9
like zlib's, 6 by default, each block written in the smallest of the stored, fixed and dynamic forms (the sizes are
within a few bytes of zlib's). `Decompress(data)` of each gives `CompressionError<uint8[]>` (`InvalidData`,
`Truncated`, `ChecksumMismatch`; damaged data never ends the program). `Crc32.Compute(data)` /
`Crc32.Update(crc, data)` (start with 0) and `Adler32.Compute` / `Update` (start with 1) are the checksums.

```csharp
using System.Compression;

var packed = Zlib.Compress(bytes, 9);
var same = try Zlib.Decompress(packed);
uint32 crc = Crc32.Compute(bytes);
```

**`System.Image`** — an **`Image`** is `Width` x `Height` pixels in `Pixels` (`uint32[]`, row by row from the top
left, `0xAARRGGBB`, not premultiplied); copies share the pixels like a `List`, `Clone()` copies them.
`Image.Create(w, h [, fill])` (transparent black without `fill`), `Image.Load(path)` / `Image.Decode(bytes)`
(`ImageError<Image>`: the format is found by the content), `Save(path)` (the format of the extension: `.png`, `.bmp`,
`.ppm`) / `Save(path, format)` / `Encode(format)`, `GetPixel(x, y)` / `SetPixel(x, y, color)` (a `System.Drawing.Color`),
`GetArgb` / `SetArgb` (`uint32`), `Clear(color)`, `Crop(x, y, w, h)`, `Copy(source, x, y)` and
`Copy(source, sx, sy, w, h, x, y)` (replaces the pixels, clipped, may overlap within one image),
`Image.DetectFormat(bytes)`, `Image.FormatOfPath(path)`, `Size()`, `Bounds()` (the whole image as a `Rect`). A `Color`
([System.Drawing](graphics.md#systemdrawing)) has `A`, `R`, `G`, `B`; `Color.FromArgb(a, r, g, b)`,
`Color.FromRgb(r, g, b)`, `Color.FromArgb(uint32)`, `ToArgb()`, `Color.Black()`, `White()`, `Transparent()`
(`0x00FFFFFF`, like .NET). The formats (`ImageFormat`):

* **PNG** — reads every color type and bit depth, interlaced or not, with transparency (`tRNS`); ancillary chunks
  are skipped (no gamma correction). Writes a palette (1 to 8 bits per pixel) for up to 256 colors, else RGB or RGBA
  with 8 bits per channel and a filter chosen per row.
* **BMP** — reads the OS/2 and Windows headers (12 to 124 bytes), 1/4/8/16/24/32 bits per pixel, top-down and
  bottom-up, RLE4/RLE8 and bit fields (with alpha only from an alpha mask: plain 32-bit pixels are opaque). Writes 24
  bits per pixel, or 32 with an alpha mask (`BITMAPV4HEADER`) if a pixel is not opaque.
* **PPM** — reads PBM, PGM and PPM (`P1` to `P6`, text and binary, up to 16 bits per sample); writes `P6` without
  alpha.

Decoding gives the same pixels as `System.Drawing` (GDI+) of .NET, including its rounding: 5- and 6-bit channels
repeat their bits, 16-bit gray follows the steps of GDI+, a transparent gray (`tRNS`) is transparent black.

```csharp
using System.Drawing;
using System.Image;

var sprite = try Image.Load("sprite.png");
for (var y = 0; y < sprite.Height; y += 1)
{
    for (var x = 0; x < sprite.Width; x += 1)
    {
        var c = sprite.GetPixel(x, y);
        sprite.SetPixel(x, y, Color.FromArgb(c.A, 255 - c.R, 255 - c.G, 255 - c.B));
    }
}
try sprite.Save("inverted.png");
```

**`Random`** — `Random.Create(seed)` (the same sequence for the same seed, on every system) or `Random.Create()`
(seeded from the clock): `Next()`, `Next(max)`, `Next(min, max)`, `NextDouble()` (`[0, 1)`), `NextBool()`,
`NextBits()`. xorshift64*, not for cryptography. A `Random` is a value: keep it in a variable and call its methods
on that.

**Built into the compiler** (no library code): `Console.Write/WriteLine/WriteError/WriteErrorLine`,
`Memory.Allocate/Free` (`unsafe`), `Memory.CopyForThread(v)` (a copy that shares no reference count: strings get new
blocks), `Environment.Exit/Panic`, `Array.Copy`, `string.FromBytes`, `string.FromCStr` (`unsafe`), `ToString()`,
`CompareTo()`, `Equals()`, `GetHashCode()` on numbers, `int.MaxValue/MinValue`. Files are embedded
at compile time with the keywords [`embed`/`embed_filenames`/`embed_lines`](language/constants-and-globals.md#embedded-files-embed-embed_filenames-and-embed_lines).

**Writing library code:** `stdlib/` is compiled by the compiler of the same commit, so it may use every language
feature; only the compiler's own sources are limited to the stage 0 release. See [compiler.md](compiler.md).

