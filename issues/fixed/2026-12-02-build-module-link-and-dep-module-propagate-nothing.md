# `build.module(…).link(sys)` and `dep.module(…)` propagate nothing to the packages that import the module

**Severity:** S2 — the documented way for a binding package to carry its system-library requirements to its users does not work: a consumer that imports the module gets a C-compiler or linker error and must re-declare and re-link the system library itself. Loud (a build error, never a wrong binary) and with a workaround, but it is documented behavior that is not implemented, and it is the missing half for an ecosystem of C bindings (found by the 2026-12-02 build-system audit).

## What the docs promise

`docs/en-US/BUILD_SYSTEM.md` (and its `zh-CN` twin), "Modules": *"`build.yo` refers to a module when it needs to attach system libraries to it. When another package imports the module, its system libraries are propagated to the consumer's build"*, with `mod :: build.module(.{ name : "default" }); mod.link(raylib);`; and under `build.dependency`: *"`.module("x").link(sys)` propagates the system libraries the dependency declares into the link line of whatever links it."* `__yo_build_dep_module`'s own comment says the handle is what "system-library propagation reads" (`src/evaluator/builtins/build.yo:1165`). Real packages rely on it: `raylib-yo`'s `build.yo` does `mod.link(raylib)` "so raylib can be linked into anything that imports it", while `tetris-yo` has to declare `build.system_library(raylib)` and link it again itself.

## Reproducer

A tiny C static library found through pkg-config:

```sh
cat > clib/tiny.h <<'X'
int tiny_answer(void);
X
echo 'int tiny_answer(void) { return 42; }' > clib/tiny.c
cc -c clib/tiny.c -o clib/tiny.o && ar rcs clib/libtiny.a clib/tiny.o
cat > clib/tiny.pc <<X
Name: tiny
Description: tiny test library
Version: 1.0.0
Cflags: -I$PWD/clib
Libs: -L$PWD/clib -ltiny
X
export PKG_CONFIG_PATH=$PWD/clib
```

A binding package `binding/` that attaches the library to its module:

```toml
[package]
name = "binding"
version = "0.1.0"

[modules]
default = "src/lib.yo"
```

```yo
pragma(Pragma.AllowUnsafe);

{ tiny_answer } :: c_include("\"tiny.h\"", tiny_answer : (fn() -> int));

answer :: (fn() -> i32)(unsafe(i32(tiny_answer())));
export(answer);
```

```yo
build :: import("std/build");

tiny :: build.system_library(.{ name : "tiny" });

// Documented: "When another package imports the module, its system libraries are
// propagated to the consumer's build".
mod :: build.module(.{ name : "default" });
mod.link(tiny);
```

An application `app/` that depends on it by path and links nothing itself:

```toml
[package]
name = "app"
version = "0.1.0"

[dependencies]
binding = { path = "../binding" }
```

```yo
{ println } :: import("std/fmt");
{ answer } :: import("binding");

main :: (fn() -> unit)({
  println(`answer = ${answer()}`);
});

export(main);
```

```yo
build :: import("std/build");

exe :: build.executable(.{ name : "app", root : "./src/main.yo" });
run_step :: build.step("run", "Run the application");
run_step.depend_on(build.run(exe));
```

```sh
cd app && yo build run
```

## Output (yo 0.2.82, 2026-12-02; clang `_FORTIFY_SOURCE` warnings elided)

```text
Building app → yo-out/x86_64-unknown-linux-gnu/bin/app
Using system allocator
chunks: 1 unit(s), 0 cached, 1 to compile (jobs=32)
yo-out/x86_64-unknown-linux-gnu/bin/app_shared.h:15:10: fatal error: 'tiny.h' file not found
   15 | #include "tiny.h"
yo: error: compile: C compiler failed (exit 1) compiling chunks — see yo-out/x86_64-unknown-linux-gnu/bin/app_chunks_compile.sh
Compilation error: Compilation failed (exit 1)
Skipping run:app: a step it depends on failed
Skipping run: a step it depends on failed
```

The variant where the application's `build.yo` names the dependency's module (`dep :: build.dependency("binding"); mod :: dep.module("default");`) fails identically. Control: declaring `tiny :: build.system_library(.{ name : "tiny" });` and `exe.link(tiny);` in the application's own `build.yo` builds and prints `answer = 42`.

## Expected

`yo build run` in `app/` prints `answer = 42`: the include path, library path and link flags of every system library attached to a module in the artifact's import closure reach that artifact's compile.

## Root cause

`BuildModule.link` records the library in `linked_system_libraries` (`register_module_link`, `src/evaluator/builtins/build.yo:461-480`), and nothing reads that field: every occurrence in `src/` is its declaration (`:151`), its initializer (`:1372`) or inside `register_module_link` itself (`:468-478`). The system libraries an artifact compiles with come only from its own `Step.link` list (`src/build-runner.yo:3530-3556`, `resolve_all_system_libraries`).

## Fix direction

When an artifact's import closure contains a module with linked system libraries (the project's own, or a dependency's, found by evaluating that dependency's `build.yo` as `dep.artifact` already does), add those libraries to the artifact and to its stamp. If the propagation is not to be implemented, delete the API and the docs; whether to keep `build.module` at all is a design question for `issues/questions/`.

## Test (to land with the fix)

A cli-case with the three-project layout above (a path dependency whose `build.yo` attaches a system library to its module; the consumer links nothing) building to the dependency's answer. It fails today with the missing header.

## Fix (v0.2.99)

As the direction above says. Before the build plans its steps, `_link_libraries_of_imported_modules` (`src/build-runner.yo`) reads the imports written in each artifact's root file and in what they reach (`mm_files_imported_from`, `src/module-manager.yo`; nothing is evaluated). Where they reach a module root that has libraries, the artifact gets those libraries, as if its own `exe.link(sys)` had named them, so the flags are in its command and its stamp.

- The libraries of a dependency's modules come from the dependency's `build.yo`. It is evaluated when an artifact imports a module of the package and the file spells `module` at all. A dependency of a dependency counts too.
- `dep.module("x").link(sys)` passed the module's name without the dependency's, so it named a module of the project itself. `std/build.yo` hands the dependency's name over now.
- A static library that the artifact links brings the libraries of the modules it imports.
- Relative fallback paths of a dependency's `build.system_library` are relative to that dependency. They were read relative to the project, for `dep.artifact(...)` too.

A test suite (`build.test`) compiles its programs without system libraries, as before: it has no `link` either.

**Test.** `tests/cli-cases/build-links-the-libraries-of-an-imported-module`.
