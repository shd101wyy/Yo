# An edited C source that `add_c_flags` names leaves a stale binary

**Severity:** S2 — `yo build` prints "cached: inputs unchanged" and keeps the old program after the C file was edited. It exits 0, and `yo build --no-cache` is the way around it.

**Status: FIXED** (2027-01-01, VERDICTS-142 A1). `--emit-deps` lists each input that `--cflags` names, and the headers that a source of them opens. Test: `tests/cli-cases/build-sees-an-edited-c-source-in-c-flags`. A static library with such a source is an error that names `build.c_library`.

**Found:** 2027-01-01, for the ruling on issue #3137 (`plans/verdicts/VERDICTS-142-native-sources-the-main-thread-and-std-gaps.md`).

## Reproducer

`build.yo`:

```yo
build :: import("std/build");
app :: build.executable(.{ name : "viewer", root : "./src/main.yo" });
app.add_c_flags("native/shell.c -Inative");
install :: build.step("install", "all");
install.depend_on(app);
```

`src/main.yo` calls `shell_add`, which `native/shell.h` declares and `native/shell.c` defines.

```text
$ yo build && ./yo-out/*/bin/viewer
108
$ sed -i 's/BIAS + 5/BIAS + 7/' native/shell.c
$ yo build && ./yo-out/*/bin/viewer
  (cached: inputs unchanged, skipping compile)
108
```

The second program should print 110. An edit of `native/shell.h` is seen, because a `c_include` of the program opens it.

## Cause

The stamp in `compile_artifact` (`src/build-runner.yo`) hashes the bytes of every `--extern` file and of every linked shared library. A file
in `--cflags` is there as a word of the argument list alone, so its path is in the stamp and its bytes are not. The child knows better:
`_cflag_inputs` (`src/cli.yo`) finds the inputs among the words of `--cflags`. The manual says that "each C source" an artifact is handed is an
input ("Incremental builds").

`BuildArtifact.c_sources` is hashed, but no builtin fills it.

## Fix

Hash the files that `_cflag_inputs` finds, as `link_inputs`. The headers such a source opens are missed too, unless the program includes them;
`build.c_library` (VERDICTS-142, NB) compiles each source through the object cache, which hashes them.
