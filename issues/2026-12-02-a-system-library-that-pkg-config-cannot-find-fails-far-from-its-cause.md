# A `build.system_library` that pkg-config cannot find is silent, and `pkg-config --version` leaks into the build output

**Severity:** S3 — a mistyped or missing system library yields empty flags and the user gets a C-compiler or linker error far from the cause, with no mention of pkg-config; every build that links a system library also prints a stray `0.29.2` line (found by the 2026-12-02 build-system audit).

## Reproducer

The tiny pkg-config library of `issues/fixed/2026-12-02-build-module-link-and-dep-module-propagate-nothing.md` (`tiny.h`, `libtiny.a`, `tiny.pc` on `PKG_CONFIG_PATH`), a project:

```toml
[package]
name = "p"
version = "0.1.0"

[modules]
default = "src/main.yo"
```

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");

{ tiny_answer } :: c_include("\"tiny.h\"", tiny_answer : (fn() -> int));

main :: (fn() -> unit)({
  println(`answer = ${unsafe(tiny_answer())}`);
});

export(main);
```

```yo
build :: import("std/build");

// "tinyy" is a typo for "tiny": no such pkg-config package.
tiny :: build.system_library(.{ name : "tinyy" });
exe :: build.executable(.{ name : "app", root : "./src/main.yo" });
exe.link(tiny);
run_step :: build.step("run", "Run the application");
run_step.depend_on(build.run(exe));
```

```sh
yo build run
```

## Output (yo 0.2.82, 2026-12-02; clang `_FORTIFY_SOURCE` warnings elided)

```text
0.29.2
Building p → yo-out/x86_64-unknown-linux-gnu/bin/app
Using system allocator
chunks: 1 unit(s), 0 cached, 1 to compile (jobs=32)
yo-out/x86_64-unknown-linux-gnu/bin/app_shared.h:15:10: fatal error: 'tiny.h' file not found
   15 | #include "tiny.h"
yo: error: compile: C compiler failed (exit 1) compiling chunks — see yo-out/x86_64-unknown-linux-gnu/bin/app_chunks_compile.sh
Compilation error: Compilation failed (exit 1)
Skipping run:app: a step it depends on failed
Skipping run: a step it depends on failed
```

With the name spelled `tiny` the same project builds and prints `answer = 42` (the stray `0.29.2` line is still printed first: it comes from the availability probe, not from the failure).

## Expected

`pkg-config could not find "tinyy" (and the system_library has no fallback_include / fallback_lib / fallback_link)`, failing the build at the declaration, and no `0.29.2` line.

## Root cause

1. `resolve_system_library` (`src/pkg-config.yo:236-260`): when `query_pkg_config` returns `.None`, it falls through to `build_fallback(&lib)`, which is empty when no fallback fields were given; nothing reports that the library was not found. Host `pkg-config` is also consulted for every non-wasm target, including cross targets (`src/build-runner.yo:3530-3556`) — read, not reproduced.
2. `is_pkg_config_available` (`src/pkg-config.yo:187-199`) runs `pkg-config --version` with `cmd.status(…)`, which inherits stdout, so the version prints into the build log. `query_pkg_config` uses `.output(…)` and is not affected.

## Fix direction

Report "pkg-config could not find `<name>`" and fail when a library is not found and has no fallback; skip or re-root pkg-config when the target is not the host; capture the output of the availability probe (`.output(…)`, as the query does).

## Test (to land with the fix)

A cli-case with a `system_library` whose name pkg-config does not know, expecting the "could not find" error, and whose stdout contains no bare version line. It fails today.
