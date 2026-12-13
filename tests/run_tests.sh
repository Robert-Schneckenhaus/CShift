#!/usr/bin/env bash
# CShift test runner (bash: Linux, macOS, Git Bash, MSYS2).
#
#   tests/run_tests.sh [path/to/cshiftc] [-O0|-O1|-O2|-O3]
#
# The compiler is taken from the first argument, $CSHIFTC, build/stage2/cshiftc[.exe] (the self-hosted compiler that is
# released, see selfhost/build-release.sh) or selfhost/bin/cshc[.exe].
# clang (or the program given with $CSHIFT_CC) must be available for linking.
# CSHIFT_TARGET=<triple> builds the programs for another target that runs on this machine (i686-linux-gnu: the
# 32-bit code; needs the 32-bit C library, e.g. gcc-multilib). wasm32-wasi: WebAssembly, run with node
# (tests/wasi-run.mjs); needs wasi-libc for clang (Ubuntu: wasi-libc, libclang-rt-*-dev-wasm32). Cases that need a
# feature the target does not have say so with "// skip-target: <target prefix>".
# CSHIFT_BACKEND=<backend> compiles with another backend (wasm: CShift's own WebAssembly backend, together with
# CSHIFT_TARGET=wasm32-wasi; it needs neither clang nor wasi-libc. m68k: the 68000 backend, together with
# CSHIFT_TARGET=m68k-linux-gnu: the programs are linked by m68k-linux-gnu-gcc and run under qemu-m68k; Debian/Ubuntu:
# qemu-user gcc-m68k-linux-gnu libc6-dev-m68k-cross).
#
# What is tested:
#   1. tests/test.cshift + tests/mathlib.cshift  -> stdout must match tests/test.expected, all
#      checks pass and no heap block is leaked (--arc-stats).
#   2. tests/cases/*.cshift                   -> small programs with expectations in comments:
#        // expect-error:  <text>   compilation must fail and print <text> (several lines: all of them)
#        // expect-exit:   <n>      exit code of the program (default 0)
#        // expect-stdout: <text>   stdout contains <text>   (may be repeated)
#        // expect-stdout-64: <text>, expect-stdout-32: <text>   the same, only on targets with 64-bit / 32-bit pointers
#        // expect-stderr: <text>   stderr contains <text>   (may be repeated)
#        // expect-warning: <text>  the compiler's output contains <text> (may be repeated)
#        // arc-ignore              skip the leak check
#        // options:       <args>   extra compiler options (e.g. --unchecked)
#        // stdin:         <text>   a line of the program's standard input (may be repeated; without it, stdin is empty)
#   3. tests/projects/*/                  -> projects built with "cshiftc build|run" (see the comment further down),
#      plus "cshiftc new". A project may contain native/*.c files (compiled with clang before the build) for FFI tests.
#   3b. tests/query/*.cshift                 -> "cshiftc query" (hover, definition) and "cshiftc check"; the tests of the
#      VS Code extension (vscode-extension/test, if node is installed); tests/publish/*/: "cshiftc publish", the page
#      run by node (tests/publish-run.mjs); "cshiftc serve" (tests/serve-check.mjs); System.Ui in the browser
#      (tests/ui/web.cshift, run by tests/ui-web-check.mjs); System.Audio in the browser (tests/audio-web-check.mjs,
#      tests/audio-browser-check.mjs).
#   2b. tests/audio/tone.cshift              -> System.Audio: on Linux the samples must arrive in ALSA's file plugin.

set -u
DIR="$(cd "$(dirname "$0")" && pwd)"
COMPILER=""
OPT="-O2"
for arg in "$@"; do
    case "$arg" in
        -O[0-3]) OPT="$arg" ;;
        *) COMPILER="$arg" ;;
    esac
done
if [ -z "$COMPILER" ]; then COMPILER="${CSHIFTC:-}"; fi
if [ -z "$COMPILER" ]; then
    for c in "$DIR/../build/stage2/cshiftc" "$DIR/../build/stage2/cshiftc.exe" "$DIR/../selfhost/bin/cshc" "$DIR/../selfhost/bin/cshc.exe"; do
        if [ -x "$c" ]; then COMPILER="$c"; break; fi
    done
fi
if [ -z "$COMPILER" ] || [ ! -x "$COMPILER" ]; then
    echo "cshiftc not found. Pass its path as first argument or set CSHIFTC."
    exit 2
fi
COMPILER="$(cd "$(dirname "$COMPILER")" && pwd)/$(basename "$COMPILER")"
CC_ARGS=()
if [ -n "${CSHIFT_CC:-}" ]; then CC_ARGS=(--cc "$CSHIFT_CC"); fi
C_TARGET=()
if [ -n "${CSHIFT_TARGET:-}" ]; then CC_ARGS+=(--target "$CSHIFT_TARGET"); C_TARGET=(--target="$CSHIFT_TARGET"); fi
if [ -n "${CSHIFT_BACKEND:-}" ]; then CC_ARGS+=(--backend "$CSHIFT_BACKEND"); fi
# How a compiled program runs: directly, or through node for WebAssembly
RUNNER=()
case "${CSHIFT_TARGET:-}" in
    wasm32-*) RUNNER=(node --no-warnings "$DIR/wasi-run.mjs") ;;
    m68k-*linux*) RUNNER=(qemu-m68k) ;;
esac
POINTER_BITS=64
case "${CSHIFT_TARGET:-}" in
    i[3-6]86-*|x86-*|arm-*|armv*|thumb*|m68k-*|mips-*|mipsel-*|powerpc-*|riscv32-*|wasm32-*) POINTER_BITS=32 ;;
esac

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
PASSED=0
FAILED=0

report_fail() {
    echo "FAIL  $1"
    [ -n "${2:-}" ] && echo "      $2"
    FAILED=$((FAILED + 1))
}
report_ok() {
    PASSED=$((PASSED + 1))
    [ -n "${VERBOSE:-}" ] && echo "ok    $1"
}

# Reads all values of a directive ("// name: value") from a file.
directives() {
    sed -n "s|^// $2:[[:space:]]*\(.*[^[:space:]]\)[[:space:]]*\$|\1|p" "$1" | tr -d '\r'
}

# The first value of a directive. 'sed -n 1p' reads everything: 'head -n 1' would quit early, and with a lot of values
# tr would write into the closed pipe ("tr: write error: Broken pipe" where SIGPIPE is ignored, as on CI).
directive() {
    directives "$1" "$2" | sed -n 1p
}

# --- 1. main test program ----------------------------------------------------
echo "== test.cshift ($OPT)"
if ! "$COMPILER" $OPT "${CC_ARGS[@]}" --arc-stats "$DIR/test.cshift" "$DIR/mathlib.cshift" -o "$TMP/test.exe" 2> "$TMP/compile.err"; then
    report_fail "test.cshift" "compilation failed:"
    cat "$TMP/compile.err"
else
    "${RUNNER[@]}" "$TMP/test.exe" > "$TMP/test.out" 2> "$TMP/test.err"
    code=$?
    tr -d '\r' < "$TMP/test.out" > "$TMP/test.out.n"
    tr -d '\r' < "$DIR/test.expected" > "$TMP/test.expected.n"
    if [ "$code" -ne 0 ]; then
        report_fail "test.cshift" "exit code $code (failed checks):"
        grep FAIL "$TMP/test.out.n"
    elif [ "$(cat "$TMP/test.expected.n")" != "$(cat "$TMP/test.out.n")" ]; then
        report_fail "test.cshift" "output differs from test.expected"
        echo "----- expected"
        cat "$TMP/test.expected.n"
        echo "----- actual"
        cat "$TMP/test.out.n"
        echo "-----"
    elif ! grep -q "live=0" "$TMP/test.err"; then
        report_fail "test.cshift" "heap blocks leaked: $(grep '\[arc\]' "$TMP/test.err")"
    else
        report_ok "test.cshift"
        echo "ok    test.cshift ($(grep 'passed:' "$TMP/test.out.n"), $(grep '\[arc\]' "$TMP/test.err" | tr -d '\r'))"
    fi
fi

# --- 2. small cases -----------------------------------------------------------
echo "== cases/"
for file in "$DIR"/cases/*.cshift; do
    name="$(basename "$file")"
    expected_error="$(directive "$file" expect-error)"
    options="$(directive "$file" options)"
    skip=""
    while IFS= read -r prefix; do
        prefix="${prefix%% *}" # the target prefix, then the reason
        [ -n "$prefix" ] && [ -n "${CSHIFT_TARGET:-}" ] && [ "${CSHIFT_TARGET#"$prefix"}" != "$CSHIFT_TARGET" ] && skip=1
    done < <(directives "$file" skip-target)
    [ -n "$skip" ] && continue

    if [ -n "$expected_error" ]; then
        if "$COMPILER" $OPT $options "${CC_ARGS[@]}" "$file" -o "$TMP/case.exe" 2> "$TMP/case.err" > /dev/null; then
            report_fail "$name" "compilation succeeded but an error was expected"
        else
            missing=""
            while IFS= read -r text; do
                [ -z "$text" ] && continue
                grep -qF -- "$text" "$TMP/case.err" || missing="$text"
            done < <(directives "$file" expect-error)
            if [ -n "$missing" ]; then
                report_fail "$name" "expected error '$missing', got: $(head -n 3 "$TMP/case.err" | tr '\n' ' ')"
            else
                report_ok "$name"
            fi
        fi
        continue
    fi

    if ! "$COMPILER" $OPT $options "${CC_ARGS[@]}" --arc-stats "$file" -o "$TMP/case.exe" 2> "$TMP/case.err"; then
        report_fail "$name" "compilation failed: $(head -n 3 "$TMP/case.err" | tr '\n' ' ')"
        continue
    fi
    # Run in the temp directory: some tests create files.
    directives "$file" stdin > "$TMP/case.in"
    ( cd "$TMP" && "${RUNNER[@]}" "$TMP/case.exe" < "$TMP/case.in" > "$TMP/case.out" 2> "$TMP/case.run.err" )
    code=$?
    want_exit="$(directive "$file" expect-exit)"
    want_exit="${want_exit:-0}"
    problem=""
    [ "$code" -ne "$want_exit" ] && problem="exit code $code, expected $want_exit"
    while IFS= read -r text; do
        [ -z "$text" ] && continue
        grep -qF -- "$text" "$TMP/case.out" || problem="stdout does not contain '$text'"
    done < <(directives "$file" expect-stdout; directives "$file" "expect-stdout-$POINTER_BITS")
    while IFS= read -r text; do
        [ -z "$text" ] && continue
        grep -qF -- "$text" "$TMP/case.run.err" || problem="stderr does not contain '$text'"
    done < <(directives "$file" expect-stderr)
    while IFS= read -r text; do
        [ -z "$text" ] && continue
        grep -qF -- "$text" "$TMP/case.err" || problem="the compiler did not warn '$text'"
    done < <(directives "$file" expect-warning)
    if ! grep -q "^// arc-ignore" "$file" && grep -q "\[arc\]" "$TMP/case.run.err"; then
        grep -q "live=0" "$TMP/case.run.err" || problem="heap blocks leaked: $(grep '\[arc\]' "$TMP/case.run.err" | tr -d '\r')"
    fi
    if [ -n "$problem" ]; then
        report_fail "$name" "$problem"
    else
        report_ok "$name"
    fi
done

# --- 2b. System.Audio (tests/audio/tone.cshift) -----------------------------------------------------------------
# The program plays a pattern and saves what it wrote. On Linux the sound goes into the file plugin of ALSA (a HOME of
# its own with an .asoundrc; %c: a file per number of channels), and the file must hold the samples the program wrote.
# Elsewhere (no libasound, no sound device, another target) the program only has to end well.
echo "== audio"
mkdir -p "$TMP/audio-home"
case "${CSHIFT_TARGET:-}:${CSHIFT_BACKEND:-}" in
    wasm32-*:wasm) audio_skip="" ;;
    # the functions of the browser (cshift_audio_*) are imports that only the wasm backend makes; clang's wasm-ld
    # cannot link them (as for System.Ui)
    wasm32-*) audio_skip="for ${CSHIFT_TARGET} with clang (System.Audio in the browser needs --backend wasm)" ;;
    *) audio_skip="" ;;
esac
if [ -n "$audio_skip" ]; then
    echo "audio: skipped $audio_skip"
elif ! "$COMPILER" $OPT "${CC_ARGS[@]}" "$DIR/audio/tone.cshift" -o "$TMP/audio.exe" 2> "$TMP/audio.err"; then
    report_fail "audio" "compilation failed: $(head -n 3 "$TMP/audio.err" | tr '\n' ' ')"
else
    printf 'pcm.!default { type file; slave.pcm "null"; file "%s/played-%%c.raw"; format "raw" }\n' "$TMP/audio-home" \
        > "$TMP/audio-home/.asoundrc"
    HOME="$TMP/audio-home" "${RUNNER[@]}" "$TMP/audio.exe" "$TMP/audio-home/written.raw" > "$TMP/audio.out" 2> "$TMP/audio.err"
    code=$?
    if [ "$code" -ne 0 ]; then
        report_fail "audio" "exit code $code: $(tr -d '\r' < "$TMP/audio.out" | tr '\n' ' ')"
    elif grep -q "frames played" "$TMP/audio.out" && [ -f "$TMP/audio-home/played-2.raw" ] &&
         ! cmp -s "$TMP/audio-home/played-2.raw" "$TMP/audio-home/written.raw"; then
        report_fail "audio" "ALSA got other samples than the program wrote"
    else
        report_ok "audio"
        echo "audio: $(tr -d '\r' < "$TMP/audio.out" | head -n 1 | sed 's/^audio: //')$([ -f "$TMP/audio-home/played-2.raw" ] && echo ", the same samples in ALSA's file")"
    fi
fi

# --- 3. projects (cshiftc new/build/run with cshift.json) -----------------------
#   tests/projects/<name>/ is copied to a temp directory first (builds create bin/ or out/).
#     expected-error.txt   build must fail and print the first line of the file
#     expected.txt         "cshiftc run" must print exactly this
#     (neither)            "cshiftc build" must succeed
# Programs for WebAssembly do not run on their own: the projects (cshiftc run) and the debugger need a native target.
if [ ${#RUNNER[@]} -gt 0 ]; then
    echo "== projects/ (skipped for ${CSHIFT_TARGET})"
else
    echo "== projects/"
    for dir in "$DIR"/projects/*/; do
        name="project $(basename "$dir")"
        work="$TMP/proj_$(basename "$dir")"
        cp -r "$dir" "$work"

        # Native sources of a project (native/*.c) are compiled to objects the project links.
        for c_file in "$work"/native/*.c; do
            [ -f "$c_file" ] || continue
            "${CSHIFT_CC:-clang}" "${C_TARGET[@]}" -c "$c_file" -o "${c_file%.c}.o" || report_fail "$name" "cannot compile $c_file"
        done

        if [ -f "$work/expected-error.txt" ]; then
            want="$(head -n 1 "$work/expected-error.txt" | tr -d '\r')"
            if "$COMPILER" build "$work" $OPT "${CC_ARGS[@]}" > /dev/null 2> "$TMP/proj.err"; then
                report_fail "$name" "the build succeeded but an error was expected"
            elif ! grep -qF -- "$want" "$TMP/proj.err"; then
                report_fail "$name" "expected error '$want', got: $(head -n 3 "$TMP/proj.err" | tr '\n' ' ')"
            else
                report_ok "$name"
            fi
        elif [ -f "$work/expected.txt" ]; then
            problem=""
            "$COMPILER" run "$work" $OPT "${CC_ARGS[@]}" > "$TMP/proj.out" 2> "$TMP/proj.err" || problem="run failed: $(head -n 3 "$TMP/proj.err" | tr '\n' ' ')"
            tr -d '\r' < "$TMP/proj.out" > "$TMP/proj.out.n"
            tr -d '\r' < "$work/expected.txt" > "$TMP/proj.expected.n"
            [ -z "$problem" ] && [ "$(cat "$TMP/proj.out.n")" != "$(cat "$TMP/proj.expected.n")" ] && problem="output differs: $(cat "$TMP/proj.out.n" | tr '\n' '|')"
            # The project file is also found from a subdirectory (searched upwards).
            if [ -z "$problem" ]; then
                ( cd "$work/src" && "$COMPILER" run $OPT "${CC_ARGS[@]}" > "$TMP/proj.out2" 2> "$TMP/proj.err" ) || problem="run from a subdirectory failed: $(head -n 3 "$TMP/proj.err" | tr '\n' ' ')"
                [ -z "$problem" ] && [ "$(tr -d '\r' < "$TMP/proj.out2")" != "$(cat "$TMP/proj.expected.n")" ] && problem="output differs when run from a subdirectory"
            fi
            if [ -n "$problem" ]; then report_fail "$name" "$problem"; else report_ok "$name"; fi
        else
            if "$COMPILER" build "$work" $OPT "${CC_ARGS[@]}" > "$TMP/proj.out" 2> "$TMP/proj.err" && grep -q "Built" "$TMP/proj.out"; then
                report_ok "$name"
            else
                report_fail "$name" "build failed: $(head -n 3 "$TMP/proj.err" | tr '\n' ' ')"
            fi
        fi
    done

    # cshiftc run <project> -- <arguments>, and file.cshift --run -- <arguments>: they reach the program unchanged (spaces,
    # quotes, backslashes, an empty one, things that look like options, characters outside ASCII: as UTF-8, also on Windows)
    want=$'8\n[one]\n[two words]\n[a"b]\n[back\slash\]\n[]\n[-O0]\n[JAN_NOVÁK]\n[Grüße 日本]'
    "$COMPILER" run "$DIR/projects/args" $OPT "${CC_ARGS[@]}" -o "$TMP/args_run" -- one "two words" 'a"b' 'back\slash\' "" -O0 "JAN_NOVÁK" "Grüße 日本" > "$TMP/args.out" 2> "$TMP/args.err"
    if [ "$(tr -d '\r' < "$TMP/args.out")" != "$want" ]; then
        report_fail "cshiftc run -- arguments" "got: $(tr -d '\r' < "$TMP/args.out" | tr '\n' '|') $(head -n 2 "$TMP/args.err" | tr '\n' ' ')"
    elif [ "$("$COMPILER" "$DIR/projects/args/src/main.cshift" $OPT "${CC_ARGS[@]}" -o "$TMP/args_file" --run -- x 2> /dev/null | tr -d '\r' | tr '\n' '|')" != "1|[x]|" ]; then
        report_fail "cshiftc run -- arguments" "file.cshift --run -- x did not pass x"
    else
        report_ok "cshiftc run -- arguments"
    fi

    # cshiftc <command> --help: the usage of the command (exit code 0), not an error; after -- it is the program's
    if ! "$COMPILER" run --help > "$TMP/help.out" 2> "$TMP/help.err" || ! grep -q "^usage: cshiftc run " "$TMP/help.out" ||
       ! grep -q "^options:" "$TMP/help.out"; then
        report_fail "cshiftc <command> --help" "run --help: $(head -n 3 "$TMP/help.out" "$TMP/help.err" | tr '\n' ' ')"
    elif ! "$COMPILER" new game2d -h > "$TMP/help.out" 2>&1 || ! grep -q "^usage: cshiftc new game2d " "$TMP/help.out"; then
        report_fail "cshiftc <command> --help" "new game2d -h: $(head -n 3 "$TMP/help.out" | tr '\n' ' ')"
    elif [ "$("$COMPILER" "$DIR/projects/args/src/main.cshift" $OPT "${CC_ARGS[@]}" -o "$TMP/args_file" --run -- --help 2> /dev/null | tr -d '\r' | tr '\n' '|')" != "1|[--help]|" ]; then
        report_fail "cshiftc <command> --help" "--help after -- did not reach the program"
    else
        report_ok "cshiftc <command> --help"
    fi

    # cshiftc test: every test "name" { ... } of tests/projects/testing runs in a process of its own; the failing ones
    # (a returned error, a failed Assert, a panic) are reported with their place and output, the others pass
    cp -r "$DIR/projects/testing" "$TMP/testing_run"
    "$COMPILER" test "$TMP/testing_run" $OPT "${CC_ARGS[@]}" > "$TMP/test.out" 2> "$TMP/test.err"
    test_code=$?
    tr -d '\r' < "$TMP/test.out" > "$TMP/test.out.n"
    problem=""
    [ "$test_code" = "1" ] || problem="exit code $test_code instead of 1"
    for want in "ok    strings" "ok    MinMax finds both ends" "ok    Positive accepts 5" \
                "FAIL  a failed check fails the test  (src/main.cshift:19)" "panic: Assert.Equal failed: expected 3, got 2" \
                "called from src/main.cshift:22:17 in test \"a failed check fails the test\"" "        written before the check" \
                "FAIL  a panic fails only its test  (src/main.cshift:25)" "at src/main.cshift:28:22 in test \"a panic fails only its test\"" \
                "FAIL  an error fails the test  (src/stats.cshift:36)" "      error: not positive: -1" \
                "        at src/stats.cshift:18:16 in Stats.Positive" "3 passed, 3 failed"; do
        [ -z "$problem" ] && ! grep -qF -- "$want" "$TMP/test.out.n" && problem="missing '$want' in: $(tr '\n' '|' < "$TMP/test.out.n") $(head -n 3 "$TMP/test.err" | tr '\n' ' ')"
    done
    if [ -z "$problem" ]; then
        "$COMPILER" test "$TMP/testing_run" --filter Positive $OPT "${CC_ARGS[@]}" > "$TMP/test.out" 2> "$TMP/test.err" ||
            problem="--filter Positive failed: $(tr '\n' '|' < "$TMP/test.out")"
        [ -z "$problem" ] && ! tr -d '\r' < "$TMP/test.out" | grep -qF "1 passed, 0 failed, 5 not run (--filter)" &&
            problem="--filter: $(tr '\n' '|' < "$TMP/test.out")"
    fi
    # a build leaves the tests out (Main runs, no test function is compiled)
    if [ -z "$problem" ] && [ "$("$COMPILER" run "$TMP/testing_run" $OPT "${CC_ARGS[@]}" 2> /dev/null | tr -d '\r')" != "2 9" ]; then
        problem="cshiftc run of the project with tests did not print '2 9'"
    fi
    if [ -n "$problem" ]; then report_fail "cshiftc test" "$problem"; else report_ok "cshiftc test"; fi

    # --checked overrides "unchecked": true of a project
    if "$COMPILER" run --checked "$DIR/projects/unchecked" $OPT "${CC_ARGS[@]}" -o "$TMP/checked_override" > /dev/null 2> "$TMP/proj.err"; then
        report_fail "cshiftc --checked" "the overflow did not panic"
    elif ! grep -q "panic: integer overflow" "$TMP/proj.err"; then
        report_fail "cshiftc --checked" "expected an overflow panic, got: $(head -n 3 "$TMP/proj.err" | tr '\n' ' ')"
    else
        report_ok "cshiftc --checked"
    fi

    # a program that crashes: it writes where and how it got there (the crash handler of the runtime), cshiftc run says
    # how it ended; the same for a stack overflow (the handler then runs on a stack of its own, or in the room that
    # Windows keeps for it)
    if "$COMPILER" run "$DIR/projects/crash" $OPT "${CC_ARGS[@]}" -o "$TMP/crash" > /dev/null 2> "$TMP/proj.err"; then
        report_fail "cshiftc run (crash)" "the run succeeded"
    elif ! grep -qE "^crash: (access violation|segmentation fault|bus error)" "$TMP/proj.err" ||
         ! grep -qE "^  called from .*main\.cshift:11:[0-9]+ in Main" "$TMP/proj.err" ||
         ! grep -qE "crashed: (access violation|segmentation fault|bus error)" "$TMP/proj.err"; then
        report_fail "cshiftc run (crash)" "expected the crash and its stack trace, got: $(head -n 4 "$TMP/proj.err" | tr '\n' ' ')"
    else
        report_ok "cshiftc run (crash)"
    fi
    if "$COMPILER" run "$DIR/projects/crash" $OPT "${CC_ARGS[@]}" -o "$TMP/crash" -- overflow > /dev/null 2> "$TMP/proj.err"; then
        report_fail "cshiftc run (stack overflow)" "the run succeeded"
    elif ! grep -qE "^crash: (stack overflow|segmentation fault)" "$TMP/proj.err" ||
         ! grep -qE "^  called from .*main\.cshift:27:[0-9]+ in Deeper" "$TMP/proj.err" ||
         ! grep -q "^  \.\.\." "$TMP/proj.err"; then
        report_fail "cshiftc run (stack overflow)" "expected the crash and its stack trace, got: $(head -n 4 "$TMP/proj.err" | tr '\n' ' ')"
    else
        report_ok "cshiftc run (stack overflow)"
    fi

    # cshiftc new creates a working project
    if "$COMPILER" new "$TMP/fresh" > /dev/null 2> "$TMP/proj.err" &&
       "$COMPILER" run "$TMP/fresh" $OPT "${CC_ARGS[@]}" 2> "$TMP/proj.err" | tr -d '\r' | grep -qx "Hello, World!"; then
        report_ok "cshiftc new"
    else
        report_fail "cshiftc new" "the generated project does not print Hello, World! ($(head -n 3 "$TMP/proj.err" | tr '\n' ' '))"
    fi

    # "gui": true makes a program of the Windows GUI subsystem (2 in the optional header of the PE file, at offset 0x5C
    # after the "PE\0\0" that offset 0x3C points to); the project gui itself runs above (its output is redirected)
    if [ "$(uname -o 2>/dev/null)" = "Msys" ]; then
        exe="$TMP/proj_gui/bin/gui.exe"
        if [ ! -f "$exe" ]; then
            report_fail "gui subsystem" "no $exe"
        else
            pe=$(od -An -tu4 -j 60 -N 4 "$exe" | tr -d ' ')
            subsystem=$(od -An -tu2 -j $((pe + 24 + 68)) -N 2 "$exe" | tr -d ' ')
            if [ "$subsystem" = "2" ]; then report_ok "gui subsystem"; else report_fail "gui subsystem" "subsystem $subsystem instead of 2"; fi
        fi
    fi

    # cshiftc new game2d: the answers on the standard input (name, the default folder, System.Audio, an invalid size and
    # then a valid one), and with options; the game passes 'check' (running it needs a window) and becomes a page
    problem=""
    mkdir -p "$TMP/game2d"
    ( cd "$TMP/game2d" && printf 'quest\n\n2\nbig\n160x100\n' | "$COMPILER" new game2d > "$TMP/game2d.out" 2> "$TMP/game2d.err" ) ||
        problem="the questions failed: $(head -n 3 "$TMP/game2d.err" | tr '\n' ' ')"
    if [ -z "$problem" ]; then
        g="$TMP/game2d/quest"
        if [ ! -f "$g/src/Sound.cshift" ] || [ ! -f "$g/.github/workflows/build.yml" ]; then
            problem="files are missing in the project"
        elif [ -e "$g/deps" ] || ! grep -q '"System.Graphics"' "$g/cshift.json"; then
            problem="the game does not draw with System.Graphics (in \"usings\" of cshift.json)"
        elif ! grep -q '"usings": \["System", "System.Audio", ' "$g/cshift.json"; then
            problem="the usings of a game with sound are not in cshift.json"
        elif ! grep -q "const int Width = 160;" "$g/src/main.cshift" || ! grep -q '"name": "quest"' "$g/cshift.json"; then
            problem="the answers are not in the project"
        elif ! grep -q "is not <width>x<height>" "$TMP/game2d.err"; then
            problem="the invalid size was not asked again"
        elif ! "$COMPILER" check "$g" > /dev/null 2> "$TMP/game2d.err"; then
            problem="check failed: $(head -n 3 "$TMP/game2d.err" | tr '\n' ' ')"
        elif ! "$COMPILER" publish "$g" > /dev/null 2> "$TMP/game2d.err" || [ ! -f "$g/bin/quest.html" ]; then
            problem="publish failed: $(head -n 3 "$TMP/game2d.err" | tr '\n' ' ')"
        elif grep -q "imported from the module" "$TMP/game2d.err"; then
            problem="publish warns about functions that the page does not provide"
        fi
    fi
    if [ -z "$problem" ]; then
        "$COMPILER" new game2d "$TMP/game2d/silent" --yes --size 64x48 > /dev/null 2> "$TMP/game2d.err" || problem="--yes failed: $(head -n 3 "$TMP/game2d.err" | tr '\n' ' ')"
        [ -z "$problem" ] && [ -f "$TMP/game2d/silent/src/Sound.cshift" ] && problem="--yes added sound"
        [ -z "$problem" ] && ! grep -q "const int Scale = 16;" "$TMP/game2d/silent/src/main.cshift" && problem="the scale of 64x48 is not 16"
        [ -z "$problem" ] && "$COMPILER" new game2d "$TMP/game2d/silent" --yes > /dev/null 2>&1 && problem="a folder that is not empty was taken"
    fi
    # the game builds natively (System.Graphics loads libX11 at run time on Linux: no headers needed)
    if [ -z "$problem" ]; then
        "$COMPILER" build "$TMP/game2d/quest" $OPT "${CC_ARGS[@]}" > /dev/null 2> "$TMP/game2d.err" || problem="the build failed: $(head -n 3 "$TMP/game2d.err" | tr '\n' ' ')"
    fi
    if [ -n "$problem" ]; then report_fail "cshiftc new game2d" "$problem"; else report_ok "cshiftc new game2d"; fi

    # A program of before 0.50 with only 'using System;' still finds the types that moved out of System, with one
    # warning per namespace that names the 'using' to add (tests/moved_types.cshift)
    problem=""
    if ! "$COMPILER" "$DIR/moved_types.cshift" $OPT "${CC_ARGS[@]}" -o "$TMP/moved_types" > /dev/null 2> "$TMP/moved.err"; then
        problem="the build failed: $(grep -v 'warning:' "$TMP/moved.err" | head -n 3 | tr '\n' ' ')"
    else
        for ns in System.IO System.Text System.Json System.Diagnostics; do
            count=$(grep -c "warning: '[A-Za-z]*' is in $ns now: add 'using $ns;'" "$TMP/moved.err")
            [ -z "$problem" ] && [ "$count" != "1" ] && problem="$count warnings for $ns instead of 1: $(head -n 3 "$TMP/moved.err" | tr '\n' ' ')"
        done
        [ -z "$problem" ] && [ "$(grep -c 'warning:' "$TMP/moved.err")" != "4" ] && problem="other warnings: $(tr '\n' ' ' < "$TMP/moved.err")"
    fi
    if [ -n "$problem" ]; then report_fail "types moved out of System" "$problem"; else report_ok "types moved out of System"; fi

    # An AmigaOS executable contains only what it uses (needs no clang): hello world without printf's formatting code
    printf 'using System;\nint Main()\n{\n    Console.WriteLine("Hello " + 42.ToString());\n    return 0;\n}\n' > "$TMP/amiga_hello.cshift"
    if "$COMPILER" --target m68k-amigaos --stdlib "$DIR/../stdlib" "$TMP/amiga_hello.cshift" --emit-asm -o "$TMP/amiga_hello.s" 2> "$TMP/amiga.err" &&
       "$COMPILER" --target m68k-amigaos --stdlib "$DIR/../stdlib" "$TMP/amiga_hello.cshift" -o "$TMP/amiga_hello" 2>> "$TMP/amiga.err"; then
        size=$(wc -c < "$TMP/amiga_hello" | tr -d ' ')
        if grep -q "__cs_vformat\|^printf:" "$TMP/amiga_hello.s"; then
            report_fail "amiga trimming" "hello world contains printf"
        elif [ "$size" -gt 12000 ]; then
            report_fail "amiga trimming" "hello world has $size bytes (more than 12000)"
        else
            report_ok "amiga trimming"
        fi
    else
        report_fail "amiga trimming" "$(head -n 3 "$TMP/amiga.err" | tr '\n' ' ')"
    fi

    # With vamos (amitools: pip install amitools "machine68k<0.4") AmigaOS programs run on this machine: the copies
    # and fills of the Amiga runtime (memcpy, memmove, memset with their jump towers) against plain loops
    if command -v vamos > /dev/null 2>&1; then
        if ! "$COMPILER" --target m68k-amigaos --stdlib "$DIR/../stdlib" "$DIR/amiga/memory.cshift" -o "$TMP/amiga_memory" 2> "$TMP/amiga.err"; then
            report_fail "amiga runtime (vamos)" "$(head -n 3 "$TMP/amiga.err" | tr '\n' ' ')"
        elif ! (cd "$TMP" && vamos amiga_memory > "$TMP/amiga.out" 2>&1) || ! grep -q "errors 0" "$TMP/amiga.out"; then
            report_fail "amiga runtime (vamos)" "$(tail -n 3 "$TMP/amiga.out" | tr '\n' ' ')"
        else
            report_ok "amiga runtime (vamos)"
        fi
        # the arguments of a program: vamos quotes those with spaces, *, " or a line break, as the AmigaOS shell does
        expected_args="$(printf '[plain]\n[two words]\n[x*y]\n[say "hi"]\n[a|b]')"
        if ! "$COMPILER" --target m68k-amigaos --stdlib "$DIR/../stdlib" "$DIR/amiga/args.cshift" -o "$TMP/amiga_args" 2> "$TMP/amiga.err"; then
            report_fail "amiga arguments (vamos)" "$(head -n 3 "$TMP/amiga.err" | tr '\n' ' ')"
        elif ! (cd "$TMP" && vamos -q amiga_args plain "two words" "x*y" 'say "hi"' "a
b" > "$TMP/amiga.out" 2>&1; [ $? -eq 5 ]) || [ "$(cat "$TMP/amiga.out")" != "$expected_args" ]; then
            report_fail "amiga arguments (vamos)" "$(head -n 5 "$TMP/amiga.out" | tr '\n' ' ')"
        else
            report_ok "amiga arguments (vamos)"
        fi
    fi

    # Debug information (-g): LLVM accepts the metadata (it verifies it while compiling), the program still runs, and, if
    # gdb is installed, a breakpoint on a line stops there with the file and line in the backtrace, shows the parameters
    # and a global variable and, with the pretty printers that the program carries, a string as its text.
    printf 'using System;\n\nint Square(int x)\n{\n    int y = x * x;\n    return y;\n}\n\nint Main()\n{\n    Func<int, int> twice = (int v) => v * 2;\n    string name = "Ann";\n    return twice(Square(3)) - 18 + name.Length - 3 + Hits - 7;\n}\n\nint Hits = 7;\n' > "$TMP/debug_info.cshift"
    if ! "$COMPILER" -g -O0 "${CC_ARGS[@]}" "$TMP/debug_info.cshift" -o "$TMP/debug_info.exe" 2> "$TMP/debug.err"; then
        report_fail "debug information" "$(head -n 3 "$TMP/debug.err" | tr '\n' ' ')"
    elif ! "$TMP/debug_info.exe"; then
        report_fail "debug information" "the program built with -g does not run correctly"
    elif ! "$COMPILER" -g --emit-llvm "$TMP/debug_info.cshift" -o "$TMP/debug_info.ll" 2>> "$TMP/debug.err" ||
         ! grep -q 'DISubprogram(name: "Square"' "$TMP/debug_info.ll"; then
        report_fail "debug information" "no subprogram for Square in the IR"
    elif [ "$(uname -s)" = "Linux" ] && command -v gdb > /dev/null 2>&1 &&
         ! gdb -batch -ex 'break debug_info.cshift:5' -ex run -ex bt "$TMP/debug_info.exe" 2>&1 | grep -q "in Main () at .*debug_info.cshift:13"; then
        report_fail "debug information" "gdb does not stop at debug_info.cshift:5 with Main at line 13 in the backtrace"
    elif [ "$(uname -s)" = "Linux" ] && command -v gdb > /dev/null 2>&1 &&
         ! gdb -batch -ex 'break debug_info.cshift:5' -ex run -ex 'info args' -ex up -ex 'info locals' "$TMP/debug_info.exe" 2>&1 | grep -q "x = 3"; then
        report_fail "debug information" "gdb does not show the parameter x = 3"
    elif [ "$(uname -s)" = "Linux" ] && command -v gdb > /dev/null 2>&1 &&
         ! gdb -batch -ex 'break debug_info.cshift:5' -ex run -ex 'print Hits' "$TMP/debug_info.exe" 2>&1 | grep -q "= 7"; then
        report_fail "debug information" "gdb does not show the global variable Hits = 7"
    elif [ "$(uname -s)" = "Linux" ] && command -v gdb > /dev/null 2>&1 && gdb -batch -ex 'python print(1)' > /dev/null 2>&1 &&
         ! gdb -batch -iex "add-auto-load-safe-path $TMP" -ex 'break debug_info.cshift:5' -ex run -ex up -ex 'print name' "$TMP/debug_info.exe" 2>&1 | grep -q '= "Ann"'; then
        report_fail "debug information" "gdb does not show the string variable name as \"Ann\" (the pretty printers of tools/debug/cshift_gdb.py)"
    else
        report_ok "debug information"
    fi
fi

# --- 3b. cshiftc check / query (the VS Code extension) ---------------------------------------------------------
#   tests/query/*.cshift: "// query: <line> <col> => <text>": the JSON answer of "cshiftc query --at <file> <line> <col>"
#   contains <text> (the file alone is the program); "// rename: ..." the same with --rename. "cshiftc check" reports the errors of a program and generates
#   nothing: exit code 1 with the messages, 0 for a correct program.
echo "== query/"
for f in "$DIR"/query/*.cshift; do
    [ -f "$f" ] || continue
    name="query $(basename "$f")"
    problem=""
    while IFS= read -r line; do
        pos="${line%% => *}"
        want="${line#* => }"
        qline="${pos%% *}"
        qcol="${pos##* }"
        got="$("$COMPILER" query --at "$f" "$qline" "$qcol" "$f" 2> /dev/null | tr -d '\r')"
        case "$got" in
            *"$want"*) ;;
            *) problem="at $qline:$qcol expected '$want', got: $got"; break ;;
        esac
    done < <(directives "$f" "query")
    # "// rename: <line> <col> => <text>": the answer of "cshiftc query --rename" contains <text>
    while IFS= read -r line; do
        [ -n "$problem" ] && break
        pos="${line%% => *}"
        want="${line#* => }"
        qline="${pos%% *}"
        qcol="${pos##* }"
        got="$("$COMPILER" query --at "$f" "$qline" "$qcol" --rename "$f" 2> /dev/null | tr -d '\r')"
        case "$got" in
            *"$want"*) ;;
            *) problem="rename at $qline:$qcol expected '$want', got: $got"; break ;;
        esac
    done < <(directives "$f" "rename")
    if [ -n "$problem" ]; then report_fail "$name" "$problem"; else report_ok "$name"; fi
done
# Names imported from a C header (the ffi project, copied and built in section 3): the hover of the namespace, and go
# to definition goes to the line of the header the name is declared in.
ffi_main="$TMP/proj_ffi/src/main.cshift"
if [ -f "$ffi_main" ]; then
    problem=""
    for q in "70 17|int32 Geo.geo_add(int32 a, int32 b)|\"line\": 41" "70 17|native/geo.h|\"col\": 5" "70 13|namespace Geo (imported from|geo.h" "63 17|const int32 GEO_VERSION = 3|\"line\": 7"; do
        pos="${q%%|*}"; rest="${q#*|}"; want1="${rest%%|*}"; want2="${rest#*|}"
        got="$("$COMPILER" query --at "$ffi_main" ${pos% *} ${pos#* } "$TMP/proj_ffi" 2> /dev/null | tr -d '\r')"
        case "$got" in *"$want1"*"$want2"*|*"$want2"*"$want1"*) ;; *) problem="at $pos expected '$want1' and '$want2', got: $got"; break ;; esac
    done
    if [ -n "$problem" ]; then report_fail "query ffi" "$problem"; else report_ok "query ffi"; fi
fi
# A constant from embed("file") shows the text of the file (the embed project, copied in section 3).
embed_main="$TMP/proj_embed/src/main.cshift"
if [ -f "$embed_main" ]; then
    got="$("$COMPILER" query --at "$embed_main" 4 14 "$TMP/proj_embed" 2> /dev/null | tr -d '\r')"
    case "$got" in
        *'const string Version // 6 bytes, 1 line\n1.2.3"'*) report_ok "query embed" ;;
        *) report_fail "query embed" "expected the text of data/version.txt, got: $got" ;;
    esac
fi
printf 'int Main()\n{\n    int x = "a";\n    return y;\n}\n' > "$TMP/check_bad.cshift"
if "$COMPILER" check "$TMP/check_bad.cshift" > /dev/null 2> "$TMP/check.err"; then
    report_fail "cshiftc check" "a program with errors passed"
elif ! grep -q "check_bad.cshift:3:13: error: cannot implicitly convert" "$TMP/check.err" || ! grep -q "check_bad.cshift:4:12: error: undefined name 'y'" "$TMP/check.err"; then
    report_fail "cshiftc check" "missing errors: $(tr '\n' ' ' < "$TMP/check.err")"
elif ! "$COMPILER" check "$DIR/query/names.cshift" > /dev/null 2> "$TMP/check.err" || [ -e "$DIR/query/names" ]; then
    report_fail "cshiftc check" "a correct program failed or an output was written: $(head -n 3 "$TMP/check.err" | tr '\n' ' ')"
else
    report_ok "cshiftc check"
fi
# "cshiftc doc": the doc comments of a program as JSON, the errors in doc comments, and the doc comments of the
# standard library are correct and complete.
problem=""
if ! "$COMPILER" doc "$DIR/query/doc_comments.cshift" > "$TMP/doc.json" 2> "$TMP/doc.err"; then
    problem="failed: $(head -n 3 "$TMP/doc.err" | tr '\n' ' ')"
else
    for want in '{"name": "", "doc": {"summary": "Points and colors."' '"name": "Add", "signature": "Point Add(Point other)"' \
                '"params": [{"name": "other", "text": "the point to add, in the same units."}], "returns": "the sum, see [Point.X]."' \
                '"signature": "Color.Green = 2"' '"errors": [{"name": "ParseError.Invalid", "text": "the text is not a number."}]' \
                '"since": "0.22"' '"name": "Y", "signature": "int Y"'; do
        grep -qF "$want" "$TMP/doc.json" || { problem="the JSON does not contain: $want"; break; }
    done
    if [ -z "$problem" ] && grep -qF '"name": "Main"' "$TMP/doc.json"; then problem="the JSON documents Main"; fi
fi
printf '%s\n' '/// Bad.' '/// @param y not there' '/// @bogus' '/// See [Nowhere].' '/// @error IoError.Missing never' \
    'void F(int x) { }' 'struct S { int A; }' > "$TMP/doc_bad.cshift"
if [ -z "$problem" ]; then
    if "$COMPILER" doc "$TMP/doc_bad.cshift" > /dev/null 2> "$TMP/doc.err"; then
        problem="wrong doc comments passed"
    else
        for want in "doc_bad.cshift:6:6: error: '@param y': function F has no parameter 'y'" "unknown tag '@bogus' in the doc comment of function F" \
                    "cannot find 'Nowhere' (a link in the doc comment of function F)" "'@error IoError.Missing' in the doc comment of function F: no such error"; do
            grep -qF "$want" "$TMP/doc.err" || { problem="missing error: $want"; break; }
        done
    fi
fi
if [ -z "$problem" ] && ! "$COMPILER" doc --require-docs "$TMP/doc_bad.cshift" 2>&1 | grep -qF "doc_bad.cshift:7:12: error: field S.A has no doc comment"; then
    problem="--require-docs does not report the field S.A"
fi
# every public declaration of the standard library is documented (also the AmigaOS part)
for target in "" "m68k-amigaos"; do
    if [ -z "$problem" ] && ! "$COMPILER" doc --require-docs --stdlib "$DIR/../stdlib" ${target:+--target "$target"} > /dev/null 2> "$TMP/doc.err"; then
        problem="the doc comments of the standard library${target:+ for $target}: $(head -n 5 "$TMP/doc.err" | tr '\n' ' ')"
    fi
done
if [ -n "$problem" ]; then report_fail "cshiftc doc" "$problem"; else report_ok "cshiftc doc"; fi
# The VS Code extension (vscode-extension/test): its logic and its connection to the editor, with this cshiftc.
# Under MSYS2/Git Bash node is a Windows program: it may not be in PATH, and it needs Windows paths. Like the projects
# it needs a native target (F5 builds the program for the debugger with clang); it does not depend on CSHIFT_TARGET,
# so a pass for WebAssembly leaves it to the native one.
NODE=""
if command -v node > /dev/null 2>&1; then
    NODE="node"
elif [ -x "/c/Program Files/nodejs/node.exe" ]; then
    NODE="/c/Program Files/nodejs/node.exe"
fi
EXT_TESTS="$DIR/../vscode-extension/test"
EXT_COMPILER="$COMPILER"
if command -v cygpath > /dev/null 2>&1; then
    EXT_TESTS="$(cygpath -w "$EXT_TESTS")"
    EXT_COMPILER="$(cygpath -w "$COMPILER")"
fi
if [ ${#RUNNER[@]} -gt 0 ]; then
    echo "vscode extension: skipped for ${CSHIFT_TARGET} (F5 needs a native target)"
elif [ -n "$NODE" ]; then
    if CSHIFTC="$EXT_COMPILER" "$NODE" --test "$EXT_TESTS/lib.test.js" "$EXT_TESTS/extension.test.js" > "$TMP/ext.out" 2>&1; then
        report_ok "vscode extension"
    else
        report_fail "vscode extension" "$(grep -E '^not ok|Error|expected|actual' "$TMP/ext.out" | head -n 6 | tr '\n' ' ')"
    fi
else
    echo "vscode extension: skipped (node not found)"
fi

# cshiftc publish (tests/publish/<name>/): the page of a project, run by node with the program, the files and the
# runtime that the page holds (tests/publish-run.mjs). The output must be expected.txt, the exit code the number in
# expected-exit.txt (default 0); the program is not left next to the page. Each line of expected-in-page.txt must be in
# the page (a page template of the project). Like the extension it does not depend on
# CSHIFT_TARGET (a page is always WebAssembly), so a pass for WebAssembly leaves it to the native one.
if [ ${#RUNNER[@]} -gt 0 ]; then
    echo "publish: skipped for ${CSHIFT_TARGET} (done by the native pass)"
elif [ -n "$NODE" ]; then
    echo "== publish/"
    for dir in "$DIR"/publish/*/; do
        project="$(basename "$dir")"
        name="publish $project"
        work="$TMP/publish_$project"
        cp -r "$dir" "$work"
        page="$work/bin/$project.html"
        run_page=("$DIR/publish-run.mjs" "$page")
        if command -v cygpath > /dev/null 2>&1; then run_page=("$(cygpath -w "$DIR/publish-run.mjs")" "$(cygpath -w "$page")"); fi
        want_exit=0
        [ -f "$work/expected-exit.txt" ] && want_exit="$(tr -d '\r\n ' < "$work/expected-exit.txt")"
        if ! "$COMPILER" publish "$work" > "$TMP/publish.out" 2> "$TMP/publish.err"; then
            report_fail "$name" "publish failed: $(head -n 3 "$TMP/publish.err" | tr '\n' ' ')"
        elif ! grep -q "Published" "$TMP/publish.out" || [ ! -f "$page" ] || [ -f "$page.wasm" ]; then
            report_fail "$name" "no page at bin/$project.html (or the .wasm was left next to it): $(head -n 2 "$TMP/publish.out" | tr '\n' ' ')"
        else
            "$NODE" "${run_page[@]}" > "$TMP/publish.run" 2> "$TMP/publish.run.err"
            code=$?
            if [ "$code" != "$want_exit" ]; then
                report_fail "$name" "exit code $code instead of $want_exit: $(head -n 3 "$TMP/publish.run.err" | tr '\n' ' ')"
            elif [ "$(tr -d '\r' < "$TMP/publish.run")" != "$(tr -d '\r' < "$work/expected.txt")" ]; then
                report_fail "$name" "output differs: $(tr -d '\r' < "$TMP/publish.run" | tr '\n' '|')"
            elif [ -f "$work/expected-in-page.txt" ] && missing="$(tr -d '\r' < "$work/expected-in-page.txt" | while IFS= read -r text; do
                     [ -n "$text" ] && ! grep -qF -- "$text" "$page" && echo "$text"; done)" && [ -n "$missing" ]; then
                report_fail "$name" "the page does not contain: $(echo "$missing" | head -n 1)"
            else
                report_ok "$name"
            fi
        fi
    done
    # a page template without a place for the program (--page also works for single files)
    printf '<html><body>no program</body></html>\n' > "$TMP/no-program.html"
    if "$COMPILER" publish "$DIR/publish/page_template/src/main.cshift" --page "$TMP/no-program.html" -o "$TMP/no-program-page.html" > /dev/null 2> "$TMP/publish.err"; then
        report_fail "publish --page" "a template without {{program}} was taken"
    elif ! grep -qF "has no place for the program" "$TMP/publish.err"; then
        report_fail "publish --page" "unexpected error: $(head -n 2 "$TMP/publish.err" | tr '\n' ' ')"
    else
        report_ok "publish --page"
    fi
    # System.Ui in the browser: tests/ui/web.cshift from the wasm backend, with web/cshift.js and a canvas that only
    # pretends (tests/ui-web-check.mjs sends it the input)
    check=("$DIR/ui-web-check.mjs" "$TMP/ui-web.wasm")
    if command -v cygpath > /dev/null 2>&1; then check=("$(cygpath -w "$DIR/ui-web-check.mjs")" "$(cygpath -w "$TMP/ui-web.wasm")"); fi
    if ! "$COMPILER" --backend wasm "$DIR/ui/web.cshift" -o "$TMP/ui-web.wasm" > /dev/null 2> "$TMP/ui-web.err"; then
        report_fail "ui in the browser" "compilation failed: $(head -n 3 "$TMP/ui-web.err" | tr '\n' ' ')"
    elif ! "$NODE" --no-warnings "${check[@]}" > "$TMP/ui-web.out" 2>&1; then
        report_fail "ui in the browser" "$(head -n 3 "$TMP/ui-web.out" | tr '\n' ' ')"
    else
        report_ok "ui in the browser"
    fi
    # System.Audio in the browser: tests/audio/tone.cshift from the wasm backend, with web/cshift.js and a pretended
    # AudioContext (tests/audio-web-check.mjs compares the AudioBuffers with what the program wrote)
    check=("$DIR/audio-web-check.mjs" "$TMP/audio-web.wasm")
    if command -v cygpath > /dev/null 2>&1; then check=("$(cygpath -w "$DIR/audio-web-check.mjs")" "$(cygpath -w "$TMP/audio-web.wasm")"); fi
    if ! "$COMPILER" --backend wasm --target wasm32-wasi "$DIR/audio/tone.cshift" -o "$TMP/audio-web.wasm" > /dev/null 2> "$TMP/audio-web.err"; then
        report_fail "audio in the browser" "compilation failed: $(head -n 3 "$TMP/audio-web.err" | tr '\n' ' ')"
    elif ! "$NODE" --no-warnings "${check[@]}" > "$TMP/audio-web.out" 2>&1; then
        report_fail "audio in the browser" "$(head -n 4 "$TMP/audio-web.out" | tr '\n' ' ')"
    else
        report_ok "audio in the browser"
    fi
    # System.Audio in real browsers (Playwright): tests/audio/browser.cshift, a second of sound with Web Audio
    check=("$DIR/audio-browser-check.mjs" "$TMP/audio-browser.html")
    if command -v cygpath > /dev/null 2>&1; then check=("$(cygpath -w "$DIR/audio-browser-check.mjs")" "$(cygpath -w "$TMP/audio-browser.html")"); fi
    if ! "$COMPILER" publish "$DIR/audio/browser.cshift" -o "$TMP/audio-browser.html" > /dev/null 2> "$TMP/audio-browser.err"; then
        report_fail "audio in real browsers" "publish failed: $(head -n 3 "$TMP/audio-browser.err" | tr '\n' ' ')"
    elif ! "$NODE" --no-warnings "${check[@]}" > "$TMP/audio-browser.out" 2>&1; then
        report_fail "audio in real browsers" "$(grep -E 'FAILED|Error' "$TMP/audio-browser.out" | head -n 4 | tr '\n' ' ')"
    elif grep -q "skipped" "$TMP/audio-browser.out"; then
        echo "audio in real browsers: $(tail -n 1 "$TMP/audio-browser.out")"
    else
        report_ok "audio in real browsers ($(tail -n 1 "$TMP/audio-browser.out" | sed 's/.*(//; s/)//'))"
    fi
    # System.Ui in real browsers (Playwright, if it is installed): tests/ui/browser.cshift as a page of "cshiftc
    # publish", driven by tests/ui-browser-check.mjs (the mouse, touch, pixel ratios, the file chooser, a download)
    check=("$DIR/ui-browser-check.mjs" "$TMP/ui-browser.html")
    if command -v cygpath > /dev/null 2>&1; then check=("$(cygpath -w "$DIR/ui-browser-check.mjs")" "$(cygpath -w "$TMP/ui-browser.html")"); fi
    if ! "$COMPILER" publish "$DIR/ui/browser.cshift" -o "$TMP/ui-browser.html" > /dev/null 2> "$TMP/ui-browser.err"; then
        report_fail "ui in real browsers" "publish failed: $(head -n 3 "$TMP/ui-browser.err" | tr '\n' ' ')"
    elif ! "$NODE" --no-warnings "${check[@]}" > "$TMP/ui-browser.out" 2>&1; then
        report_fail "ui in real browsers" "$(grep -E 'FAILED|Error' "$TMP/ui-browser.out" | head -n 4 | tr '\n' ' ')"
    elif grep -q "skipped" "$TMP/ui-browser.out"; then
        echo "ui in real browsers: $(tail -n 1 "$TMP/ui-browser.out")"
    else
        report_ok "ui in real browsers ($(tail -n 1 "$TMP/ui-browser.out" | sed 's/.*(//; s/)//'))"
    fi
else
    echo "publish: skipped (node not found)"
fi

# cshiftc serve: the server of tests/publish/assets (a copy) on a port of its own; tests/serve-check.mjs changes a
# source and breaks it, and waits for each build (the page and the number that the page asks for)
if [ ${#RUNNER[@]} -eq 0 ] && [ -n "$NODE" ]; then
    work="$TMP/serve_assets"
    cp -r "$DIR/publish/assets" "$work"
    port=$((20000 + $$ % 20000))
    check=("$DIR/serve-check.mjs" "$port" "$work")
    if command -v cygpath > /dev/null 2>&1; then check=("$(cygpath -w "$DIR/serve-check.mjs")" "$port" "$(cygpath -w "$work")"); fi
    "$COMPILER" serve "$work" --port "$port" > "$TMP/serve.out" 2>&1 &
    serve_pid=$!
    if "$NODE" "${check[@]}" > "$TMP/serve.check" 2>&1; then
        report_ok "cshiftc serve"
    else
        report_fail "cshiftc serve" "$(tail -n 2 "$TMP/serve.check" | tr '\n' ' ') (server: $(tail -n 3 "$TMP/serve.out" | tr '\n' ' '))"
    fi
    kill "$serve_pid" 2> /dev/null
    wait "$serve_pid" 2> /dev/null
fi

# --- 4. the front end written in CShift (selfhost/) ------------------------------------------------------------
#   cshc (selfhost/) is built with the compiler under test; it must pass the test cases, build the projects and
#   rebuild itself (bootstrap). CSHIFT_SKIP_SELFHOST=1 skips this section: for a compiler under test that is built from
#   these sources by selfhost/build-release.sh (as in ci.yml), it would repeat sections 1 to 3 with the same compiler.
echo "== selfhost/"
if [ -n "${CSHIFT_SKIP_SELFHOST:-}" ] || [ ! -d "$DIR/../selfhost" ]; then
    echo "skipped"
else
    work="$TMP/selfhost"
    cp -r "$DIR/../selfhost" "$work"
    cp -r "$DIR/../stdlib" "$TMP/stdlib" # read at compile time by embed (../../../stdlib from selfhost/src/Driver)
    mkdir -p "$TMP/tools" && cp -r "$DIR/../tools/debug" "$TMP/tools/debug" # the gdb pretty printers (CodeGen/Debug.cshift)
    mkdir -p "$TMP/web" && cp "$DIR/../web/cshift.js" "$TMP/web/cshift.js" # the runtime of 'publish' (Driver/Publish.cshift)
    mkdir -p "$TMP/templates" && cp -r "$DIR/../templates/game2d" "$TMP/templates/game2d" # what 'new game2d' writes (Driver/NewGame.cshift)
    if ! "$COMPILER" build "$work" $OPT "${CC_ARGS[@]}" > "$TMP/selfhost.out" 2> "$TMP/selfhost.err"; then
        report_fail "selfhost build" "$(head -n 5 "$TMP/selfhost.err" | tr '\n' ' ')"
    else
        cshc="$work/bin/cshc"
        [ -f "$cshc.exe" ] && cshc="$cshc.exe"
        # The code generator written in CShift: the cases that passed once (selfhost/passing.txt) must keep passing.
        if bash "$DIR/../selfhost/status.sh" "$cshc" --check > "$TMP/selfhost.status" 2>&1; then
            report_ok "selfhost code generator"
            echo "ok    selfhost code generator ($(head -n 1 "$TMP/selfhost.status" | sed 's/^tests.cases with cshc: //'))"
        else
            report_fail "selfhost code generator" "a case that passed with cshc does not pass any more:"
            head -n 10 "$TMP/selfhost.status"
        fi
        # The main test program built by cshc must behave exactly like the one built by the compiler under test.
        if "$cshc" "${CC_ARGS[@]}" --arc-stats "$DIR/test.cshift" "$DIR/mathlib.cshift" -o "$TMP/test.cshc.exe" 2> "$TMP/test.cshc.err"; then
            "$TMP/test.cshc.exe" > "$TMP/test.cshc.out" 2> "$TMP/test.cshc.err2"
            tr -d '\r' < "$TMP/test.cshc.out" > "$TMP/test.cshc.out.n"
            if [ "$(cat "$TMP/test.expected.n")" != "$(cat "$TMP/test.cshc.out.n")" ]; then
                report_fail "selfhost test.cshift" "output differs from test.expected"
            elif ! grep -q "live=0" "$TMP/test.cshc.err2"; then
                report_fail "selfhost test.cshift" "heap blocks leaked: $(grep '\[arc\]' "$TMP/test.cshc.err2")"
            else
                report_ok "selfhost test.cshift"
            fi
        else
            report_fail "selfhost test.cshift" "compilation failed: $(head -n 3 "$TMP/test.cshc.err" | tr '\n' ' ')"
        fi
        # Projects (cshift.json, build/run/new, C headers through libclang) built by cshc.
        if [ -n "${CSHIFT_TARGET:-}" ]; then
            echo "selfhost projects: skipped (cshc built for $CSHIFT_TARGET cannot load the libclang of this machine)"
        elif bash "$DIR/../selfhost/projects.sh" "$cshc" > "$TMP/selfhost.proj" 2>&1; then
            report_ok "selfhost projects"
            head -n 1 "$TMP/selfhost.proj"
        else
            report_fail "selfhost projects" "a project does not build with cshc:"
            head -n 10 "$TMP/selfhost.proj"
        fi
        # cshc compiles itself; the result must generate the same IR as the original (selfhost/bootstrap.sh).
        if bash "$DIR/../selfhost/bootstrap.sh" "$cshc" > "$TMP/selfhost.boot" 2>&1; then
            report_ok "selfhost bootstrap"
            cat "$TMP/selfhost.boot"
        else
            report_fail "selfhost bootstrap" "cshc cannot rebuild itself:"
            head -n 10 "$TMP/selfhost.boot"
        fi
    fi
fi

# --- 5. the wasm backend: its own cases (tests/wasm/*.cshift: the output must be <name>.expected, exit code 0), then it
#        compiles the compiler: as WebAssembly (under node) that must build itself again, byte for byte -------------
if [ "${CSHIFT_BACKEND:-}" = "wasm" ]; then
    echo "== wasm/"
    for file in "$DIR"/wasm/*.cshift; do
        name="$(basename "$file" .cshift)"
        if ! "$COMPILER" --backend wasm "$file" -o "$TMP/wasm-case.wasm" 2> "$TMP/wasm-case.err"; then
            report_fail "wasm/$name" "compilation failed: $(head -n 3 "$TMP/wasm-case.err" | tr '\n' ' ')"
        elif ! "${RUNNER[@]}" "$TMP/wasm-case.wasm" > "$TMP/wasm-case.out" 2> "$TMP/wasm-case.err"; then
            report_fail "wasm/$name" "the program failed: $(head -n 3 "$TMP/wasm-case.err" | tr '\n' ' ')"
        elif ! diff -q <(tr -d '\r' < "$TMP/wasm-case.out") "$DIR/wasm/$name.expected" > /dev/null; then
            report_fail "wasm/$name" "output differs from $name.expected: $(head -n 3 "$TMP/wasm-case.out" | tr '\n' ' ')"
        else
            report_ok "wasm/$name"
        fi
    done

    echo "== wasm backend: cshc.wasm builds itself"
    lib=(--stdlib "$DIR/../stdlib")
    if ! (cd "$DIR/.." && "$COMPILER" build selfhost --backend wasm "${lib[@]}" -o "$TMP/cshc-a.wasm") > /dev/null 2> "$TMP/wasm-a.err"; then
        report_fail "wasm bootstrap" "cshc does not build: $(grep -v 'imported from' "$TMP/wasm-a.err" | head -n 3 | tr '\n' ' ')"
    elif ! (cd "$DIR/.." && "${RUNNER[@]}" "$TMP/cshc-a.wasm" build selfhost --backend wasm "${lib[@]}" -o "$TMP/cshc-b.wasm") > /dev/null 2> "$TMP/wasm-b.err"; then
        report_fail "wasm bootstrap" "cshc.wasm cannot build itself: $(grep -v 'imported from' "$TMP/wasm-b.err" | head -n 3 | tr '\n' ' ')"
    elif ! cmp -s "$TMP/cshc-a.wasm" "$TMP/cshc-b.wasm"; then
        report_fail "wasm bootstrap" "cshc.wasm builds a different cshc.wasm"
    else
        report_ok "wasm bootstrap"
    fi
fi

echo
echo "$PASSED passed, $FAILED failed"
[ "$FAILED" -eq 0 ]
