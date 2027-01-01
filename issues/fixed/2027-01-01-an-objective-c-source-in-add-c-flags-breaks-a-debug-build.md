# An Objective-C source in `add_c_flags` breaks a Debug build

**Severity:** S3 — `app.add_c_flags("native/shell.m")` fails in every Debug build with an error of clang that names neither the file nor the flag; a `.c` file works.

**Status: FIXED** (2027-01-01, VERDICTS-142 A1). The sources of C, Objective-C, C++ and assembly are inputs, and the argument of an option is none (`cflag_inputs`, `src/c-library.yo`); `-framework <name>` goes to the link alone. Test: `tests/internal/c-library.test.yo`.

**Found:** 2027-01-01, for the ruling on issue #3137.

## Reproducer

The project of `issues/fixed/2027-01-01-an-edited-c-source-named-in-add-c-flags-leaves-a-stale-binary.md`, with the source renamed to `shell.m`:

```text
clang: error: cannot specify -o when generating multiple output files
yo: error: compile: C compiler failed (exit 1) on yo-out/x86_64-unknown-linux-gnu/bin/viewer_chunk000.c
```

On macOS, `yo compile o.yo --cflags "n.m -framework Foundation"` builds and runs, and the same with `--emit-chunks 2` fails as above.

## Cause

`_is_input_word` (`src/cli.yo`) knows `.c`, `.o`, `.obj`, `.a`, `.lib`, `.so` and `.dylib`. Any other file is taken for a flag of every C unit, so
`cc -c <unit> -o <object>` gets two inputs. The same holds for `.S`, `.cc`, `.cpp` and `.mm`.

## Fix

Every word that names a file and is no option's argument is an input. Or a file of another kind is an error that names it. With `build.c_library`
(VERDICTS-142) a `.m` file has a place of its own.
