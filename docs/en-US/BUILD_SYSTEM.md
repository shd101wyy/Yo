# Build System

Yo includes a declarative build system inspired by [Zig's build system](https://ziglang.org/learn/build-system/) and [Nix](https://nixos.org/). Build configuration lives in a `build.yo` file that is evaluated at compile time — no separate config format needed.

## Quick Start

```bash
# Create a new project
yo init my-project
cd my-project

# Build and run
yo build run

# Run tests
yo build test

# Build all artifacts (default step)
yo build
```

## Project Structure

`yo init` creates a project with the following layout:

```
my-project/
├── yo.toml               ← Package manifest: name, modules, dependencies (edited by yo add)
├── build.yo              ← Build configuration
├── src/
│   ├── main.yo           ← Executable entry point
│   └── lib.yo            ← Library code
├── tests/
│   ├── main.test.yo      ← Test file for the executable
│   └── lib.test.yo       ← Test file for the library
├── .gitignore
├── .gitattributes
├── AGENTS.md             ← Guidance for AI coding agents (starts with `yo context`)
├── CLAUDE.md             ← One line: @AGENTS.md
└── README.md
```

The agent files are only created if they do not already exist. They carry no
copy of the language knowledge: `yo context` prints the version-matched pack
from the installed toolchain, so nothing goes stale on an upgrade.

Build output goes to `yo-out/<target>/`, organized by target triple (like Cargo):

```
yo-out/
├── x86_64-unknown-linux-gnu/         ← Host target
│   ├── bin/
│   │   └── my-project
│   └── lib/
│       └── libmy-project-lib.a
└── wasm32-unknown-emscripten/           ← Cross-compilation target (Emscripten)
    └── bin/
        ├── my-project.html
        ├── my-project.js
        └── my-project.wasm
```

## `build.yo`

The build file is a regular Yo source file that imports the `std/build` module. All build functions run at compile time and register artifacts and steps. What the package IS — its name, the modules other packages may import, and its dependencies — lives in the data file `yo.toml` next to it (see [Dependencies](#dependencies)); `build.yo` only says how to build it.

```yo
build :: import("std/build");

// Define artifacts — each returns a Step for dependency wiring
exe :: build.executable(.{
  name : "my-project",
  root : "./src/main.yo"
});

lib :: build.static_library(.{
  name : "my-project-lib",
  root : "./src/lib.yo"
});

tests :: build.test(.{ name : "tests", root : "./tests/" });

// Register a run step (compile + execute)
run_exe :: build.run(exe);

// Named steps — use depend_on to wire dependencies
install :: build.step("install", "Build all artifacts");
install.depend_on(exe);
install.depend_on(lib);

run_step :: build.step("run", "Run the application");
run_step.depend_on(run_exe);

test_step :: build.step("test", "Run unit tests");
test_step.depend_on(tests);
```

## Config Structs

Build artifacts use struct types with default field values (like Zig's options pattern). Only `name` and `root` are required — everything else has sensible defaults:

### `Executable`

| Field       | Type           | Default            | Description                                |
| ----------- | -------------- | ------------------ | ------------------------------------------ |
| `name`      | `comptime_str` | _(required)_       | Artifact name                              |
| `root`      | `comptime_str` | _(required)_       | Path to main source file                   |
| `target`    | `comptime_str` | `target_host`      | Target triple (e.g. `"wasm32-unknown-emscripten"`) |
| `optimize`  | `Optimize`     | `Optimize.Debug`   | Optimization level                         |
| `sanitize`  | `Sanitize`     | `Sanitize.None`    | Sanitizer                                  |
| `emit_c_to` | `comptime_str` | `""`               | Where the generated C file goes; empty is `<output>.c` |
| `emit_chunks` | `comptime_int` | `0`              | Split the C into this many units compiled in parallel (see [Chunked C emission](#chunked-c-emission)); `0` is one file. With an optimized build it is one file as well where the C compiler cannot link units with ThinLTO |
| `backend`  | `Backend`      | `Backend.Default` | Backend (see [Backends](#backends)) |

### `StaticLibrary`

| Field      | Type           | Default          | Description                 |
| ---------- | -------------- | ---------------- | --------------------------- |
| `name`     | `comptime_str` | _(required)_     | Artifact name               |
| `root`     | `comptime_str` | _(required)_     | Path to library source file |
| `target`   | `comptime_str` | `target_host`    | Target triple               |
| `optimize` | `Optimize`     | `Optimize.Debug` | Optimization level          |
| `backend`  | `Backend`      | `Backend.Default` | Backend (see [Backends](#backends)) |

### `CLibrary`

What `build.c_library` takes (see [C and Objective-C sources](#c-and-objective-c-sources)). Paths are relative to the directory of `build.yo`.

| Field          | Type                         | Default          | Description                 |
| -------------- | ---------------------------- | ---------------- | --------------------------- |
| `name`         | `comptime_str`               | _(required)_     | Artifact name               |
| `sources`      | `ComptimeList(comptime_str)` | _(required)_     | The `.c` and `.m` files, each inside the package |
| `include_dirs` | `ComptimeList(comptime_str)` | none             | Directories of its headers, for its own sources and for what links it |
| `defines`      | `ComptimeList(comptime_str)` | none             | Macros, `"NAME"` or `"NAME=value"`, for its own sources |
| `c_flags`      | `comptime_str`               | `""`             | More C compiler options for its own sources, separated by spaces |
| `target`       | `comptime_str`               | `target_host`    | Target triple               |
| `optimize`     | `Optimize`                   | `Optimize.Debug` | Optimization level          |

### `SharedLibrary`

| Field      | Type           | Default          | Description                 |
| ---------- | -------------- | ---------------- | --------------------------- |
| `name`     | `comptime_str` | _(required)_     | Artifact name               |
| `root`     | `comptime_str` | _(required)_     | Path to library source file |
| `target`   | `comptime_str` | `target_host`    | Target triple               |
| `optimize` | `Optimize`     | `Optimize.Debug` | Optimization level          |
| `backend`  | `Backend`      | `Backend.Default` | Backend (see [Backends](#backends)) |

Shared libraries compile with `-shared -fPIC` and produce `lib<name>.so` (Linux), `lib<name>.dylib` (macOS) or `lib<name>.dll` (Windows) in `yo-out/<target>/lib/`. The library emission is the static library's — top-level exports get plain, externally linked C names and there is no `main` wrapper — so a program reaches them with `extern("Yo", name : (fn(…) -> …))`. An artifact that links one is compiled with `-L <dir> -l<name>` and, on macOS and Linux, an `-Wl,-rpath` for that directory, so the program finds the library at RUN time as well as at link time. Windows looks for a library beside the program, so `yo build` puts a copy of each linked `.dll` into `yo-out/<target>/bin/`.

### `TestSuite`

| Field      | Type           | Default       | Description                                                                  |
| ---------- | -------------- | ------------- | ---------------------------------------------------------------------------- |
| `name`     | `comptime_str` | _(required)_  | Test suite name                                                              |
| `root`     | `comptime_str` | _(required)_  | Path to test file or directory                                               |
| `target`   | `comptime_str` | `target_host` | Target triple                                                                |
| `exclude`  | `comptime_str` | `""`          | Comma-separated project-relative paths skipped by the walk                   |
| `verbose`  | `bool`         | `false`       | Name each test as it runs (`yo test --verbose`); `yo build --verbose` forces it on. Under `--verbose` the batch compiles also print their C compile line (`Compiling with: …`), so a forwarded flag's arrival at the C compiler is visible in the log |
| `bail`     | `bool`         | `false`       | Stop at the first failing test (`yo test --bail`)                            |
| `parallel` | `usize`        | `1`           | Passed on as `yo test --parallel N`, which is accepted and changes nothing: test files run one after another |
| `timeout`  | `usize`        | `60`          | The limit of each test, in seconds (`yo test --timeout`); `0` = no limit |
| `backend`  | `Backend`      | `Backend.Default` | Backend (see [Backends](#backends)) |

### Optimization Levels

| Value                   | Compiler Flags | Description                    |
| ----------------------- | -------------- | ------------------------------ |
| `Optimize.Debug`        | `-O0 -g`       | No optimization, debug symbols |
| `Optimize.ReleaseSafe`  | `-O2`          | Optimized with safety checks   |
| `Optimize.ReleaseFast`  | `-O3`          | Maximum performance            |
| `Optimize.ReleaseSmall` | `-Os`          | Optimize for binary size       |

### Backends

| Value             | What the C compiler builds                             |
| ----------------- | ------------------------------------------------------ |
| `Backend.Default` | The compiler's default, as `yo compile` without a flag |
| `Backend.C`       | C                                                      |
| `Backend.Llvm`    | LLVM IR ([C or LLVM IR](INSTALL.md#c-or-llvm-ir---backend)) |

`yo build --backend <c|llvm>` goes before the field, for every step.

### The heap

The heap is not a build setting. An executable's root module declares it with
`global_allocator` ([Explicit Allocators](EXPLICIT_ALLOCATORS.md#the-process-heap-global_allocator)),
and without a declaration the program uses the C library's heap. std's four
are `System`, `Mimalloc`, `Tlsf` (one static region) and `Debug` (checks and
counts over another heap). `yo test --allocator debug` is the leak check for
tests ([Memory Safety](MEMORY_SAFETY.md#yo-test---allocator-debug-leaks-and-heap-misuse-at-run-time)).

`Mimalloc` (`std/heap/mimalloc`) links the bundled mimalloc from
`vendor/mimalloc` beside `std/`: every release bundle ships it, and a source
checkout carries it as a git submodule. When it is missing, the compile fails
and names the path it looked for; it never falls back to the system allocator.
In a checkout, run `git -c protocol.file.allow=always submodule update --init`.
An install that `scripts/install.sh` built from the published single-file
`yo.c` (platforms without a release bundle, `--from-source`, `--c-compiler` or
`--c-flags`) has no `vendor/`, so mimalloc is unavailable there. mimalloc is
not available on wasm targets either, so importing it there is an error as
well.

mimalloc is compiled once for each C compiler and set of flags, into
`<cache>/objects/`, and every program built that way links the same object. The
object's name is the hash of the compiler and its version, the flags, and the
preprocessed source, so a change to any of them compiles it again.
`YO_BUILD_NO_CACHE=1` compiles it with the program instead, and
[`yo cache clean`](#yo-cache-reference) removes the objects.

A program that links a Yo library (`exe.link(lib)`) is on `System`: the
library's blocks come from the C library's heap, so a root that declares another
heap fails the build and names the library (E0966).

### Licences of what a program contains

A compiled program holds some of Yo's own code: its runtime and the parts of `std` that it uses. That code asks for
nothing. The LLVM exceptions of Yo's licence (`LICENSE.md`) lift the notice duty for it.

Work by others can be in a program too, and its licences ask you to pass on their notices with the program. All the texts
are in `THIRD-PARTY-NOTICES.txt` beside `LICENSE.md` in the Yo download, ready to copy:

| In the program | When | Licence |
| --- | --- | --- |
| mimalloc | the root declares `Mimalloc` | MIT |
| musl | a static musl build: `--target *-unknown-linux-musl`, or a static link on a musl machine | MIT |
| Unicode data | it calls `to_lowercase` or `to_uppercase` of a string, itself or through `std` | Unicode License v3 |
| WHATWG's character names | it uses `std/encoding/html` | BSD-3-Clause |
| mingw-w64's runtime | a build for `*-pc-windows-gnullvm` or `-gnu` | Zope Public License 2.1, and MIT and BSD notices |

The texts for mingw-w64 are in the C toolchain: the files `NOTICES/mingw-w64*.txt` in the directory that `yo toolchain path`
prints.

A library that you link, OpenSSL for `std/crypto/tls` among them, has its own licence; a static link puts its code into
the program. A WebAssembly build holds parts of the C library of Emscripten or of the WASI SDK, whose licence texts are in
those tools. This is our reading of the licences, not legal advice.

### Sanitizers

| Value              | Description                              |
| ------------------ | ---------------------------------------- |
| `Sanitize.None`    | No sanitizer (default)                   |
| `Sanitize.Address` | AddressSanitizer for memory errors/leaks |
| `Sanitize.Leak`    | LeakSanitizer for leak detection only    |

### Compilation Targets

`CompilationTarget` provides symbolic names for supported target triples. Use these instead of hardcoding target strings:

| Value                                    | Target Triple          | Notes                         |
| ---------------------------------------- | ---------------------- | ----------------------------- |
| `CompilationTarget.X86_64_Unknown_Linux_Gnu`     | `x86_64-unknown-linux-gnu`     | Linux x86-64 (glibc)          |
| `CompilationTarget.X86_64_Unknown_Linux_Musl`    | `x86_64-unknown-linux-musl`    | Linux x86-64 (musl, native)   |
| `CompilationTarget.Aarch64_Unknown_Linux_Gnu`    | `aarch64-unknown-linux-gnu`    | Linux ARM64                   |
| `CompilationTarget.Aarch64_Unknown_Linux_Musl`   | `aarch64-unknown-linux-musl`   | Linux ARM64 (musl, native)    |
| `CompilationTarget.Aarch64_Apple_Darwin`        | `aarch64-apple-darwin`        | macOS Apple Silicon           |
| `CompilationTarget.X86_64_Apple_Darwin`         | `x86_64-apple-darwin`         | macOS Intel                   |
| `CompilationTarget.X86_64_Pc_Windows_Msvc`  | `x86_64-pc-windows-msvc`  | Windows x86-64                |
| `CompilationTarget.Aarch64_Pc_Windows_Msvc` | `aarch64-pc-windows-msvc` | Windows ARM64                 |
| `CompilationTarget.X86_64_Pc_Windows_Gnullvm` | `x86_64-pc-windows-gnullvm` | Windows x86-64 (mingw-w64) |
| `CompilationTarget.Aarch64_Pc_Windows_Gnullvm` | `aarch64-pc-windows-gnullvm` | Windows ARM64 (mingw-w64) |
| `CompilationTarget.Wasm32_Unknown_Emscripten`    | `wasm32-unknown-emscripten`    | WebAssembly (Emscripten)      |
| `CompilationTarget.Wasm32_Wasip1`          | `wasm32-wasip1`          | WebAssembly (standalone WASI) |

The host target is also available as `build.target_host`. `build.target` is the triple that this build is for: the one of `--target`, or the host's without it. `build.platform_of(triple)` is its platform (see [Platform Detection in Code](#platform-detection-in-code)).

## Build Steps

Steps are named targets that define what `yo build <step>` does. Every build function (`executable`, `static_library`, `test`, `run`) returns a `Step` value. Use `step.depend_on(dep)` to wire dependencies:

```yo
build :: import("std/build");

// Each build function returns a Step
exe :: build.executable(.{ name : "my-app", root : "./src/main.yo" });
lib :: build.static_library(.{ name : "my-lib", root : "./src/lib.yo" });
tests :: build.test(.{ name : "tests", root : "./tests/" });
run_exe :: build.run(exe);

// Create named steps and wire dependencies
install :: build.step("install", "Build all artifacts");
install.depend_on(exe);
install.depend_on(lib);

run_step :: build.step("run", "Run the application");
run_step.depend_on(run_exe);

test_step :: build.step("test", "Run unit tests");
test_step.depend_on(tests);
```

### DAG-Based Execution

The build system models the project as a **directed acyclic graph (DAG)** of steps. When you run `yo build install`, the build runner:

1. Builds a DAG from step dependencies and linked artifacts
2. Detects cycles and reports errors
3. Executes the nodes of each level, in level order

For example, if `install` depends on both `exe` and `lib` (and they are independent), they sit at the same DAG level. If `exe` links `lib`, then `lib` compiles first.

```
Level 0: lib-a, lib-b, tests   (independent)
Level 1: app                    (depends on lib-a, lib-b)
Level 2: install                (depends on app, tests)
```

A node whose dependency **failed is not executed**: it is reported as `FAILED` with no timing and the build exits non-zero, so one compile error does not become a second error from running a program that was never built.

**Names are one namespace.** A step, artifact, test suite, run step or documentation step all answer to a bare name, and `depend_on` resolves by trying each registry in turn — so reusing a name would make one of the two unreachable. A duplicate is rejected where it is registered, naming the kind that already holds it.

Everything after `--` on the command line is handed to the program a `run` step executes, after any arguments the build file itself gave it:

```bash
yo build run -- --port 8080 --verbose
```

By default the nodes of a level run **one after another**, so their output reaches your terminal in DAG order. `-j N` (`--jobs N`) runs up to N of them at once:

```bash
yo build -j 4
```

Concurrent nodes interleave their output, the way `make -j` does — the `--summary` tree afterwards is still printed in DAG order, with each node's own duration.

### `Step`

| Field  | Type           | Description                                                                                              |
| ------ | -------------- | -------------------------------------------------------------------------------------------------------- |
| `name` | `comptime_str` | Step name (artifact name, or custom name for `build.step`)                                               |
| `kind` | `StepKind`     | Step kind: `Executable`, `StaticLibrary`, `SharedLibrary`, `SystemLibrary`, `TestSuite`, `Run`, `Custom`, `Documentation` |

### Step Methods

| Method                          | Description                                                            |
| ------------------------------- | ---------------------------------------------------------------------- |
| `step.depend_on(other)`         | Add a dependency — `other` is built (or run) before `step`, of any kind |
| `step.link(library)`            | Link a library to an artifact: static, shared, C or system library, or a framework |
| `step.add_c_flags(flags)`       | Add custom C compiler/linker flags (space-separated string)            |

### `StepKind`

| Value           | Description                          |
| --------------- | ------------------------------------ |
| `Executable`    | Returned by `build.executable()`     |
| `StaticLibrary` | Returned by `build.static_library()` and `build.c_library()` |
| `SharedLibrary` | Returned by `build.shared_library()` |
| `SystemLibrary` | Returned by `build.system_library()` and `build.framework()` |
| `TestSuite`     | Returned by `build.test()`           |
| `Run`           | Returned by `build.run()`            |
| `Custom`        | Returned by `build.step()`           |
| `Documentation` | Returned by `build.doc()`            |

List all available steps:

```bash
yo build --list-steps
```

```
Available steps:
  install (default)    Build all artifacts
  run                  Run the application
  test                 Run unit tests
```

### Build Summary

Use `--summary` to print a tree of executed steps with timing (like Zig's `--summary all`):

```bash
yo build --summary
```

```
Build Summary: 3/3 steps succeeded
install ok (0 ms)
├── compile exe my-app ok (1289 ms)
│   └── compile lib math ok (295 ms)
└── compile lib my-app-lib ok (310 ms)
```

Each node shows: step description, `ok`/`FAILED`, and the wall-clock time that node took. The tree structure reflects the DAG dependency edges. A node whose dependency failed is not run at all — it is reported as `FAILED` with no timing, and the build exits non-zero.

## Modules

A module is a root file that other code imports by name. Modules are declared in `yo.toml`'s `[modules]` table — `default` is what `import("<package name>")` means, and every other entry is importable as `import("<package name>/<module>")`, from inside the package and from every package that depends on it:

```toml
[package]
name = "raylib-yo"

[modules]
default = "src/lib.yo"
shapes  = "src/shapes.yo"
```

`build.yo` refers to a module when it needs to attach libraries to it: [C libraries](#c-and-objective-c-sources), system libraries and frameworks. Every program and every test suite that imports the module, directly or through other modules, then compiles and links with those libraries: one of this package, and one of a package that depends on it, whose build file says nothing about them:

```yo
build :: import("std/build");

raylib :: build.system_library(.{
  name : "raylib",
  defines : "NOMINMAX NOGDI NOUSER"
});

// Name a [modules] entry of yo.toml and link the system libraries it needs
mod :: build.module(.{ name : "default" });
mod.link(raylib);

exe :: build.executable(.{ name : "raylib-yo", root : "./src/main.yo" });
exe.link(raylib);

install :: build.step("install", "Build all artifacts");
install.depend_on(exe);
```

### `BuildModule`

Returned by `build.module()` and `dep.module()`. Has one method:

| Method          | Description                                          |
| --------------- | ---------------------------------------------------- |
| `mod.link(lib)` | Declare that this module needs a C library, a system library or a framework |

A library made from Yo (`build.static_library`, `build.shared_library`) is linked to a program and not to a module (E1515): another Yo module is imported.

### `ModuleConfig`

| Field  | Type           | Default      | Description                                          |
| ------ | -------------- | ------------ | ---------------------------------------------------- |
| `name` | `comptime_str` | _(required)_ | A `[modules]` entry of `yo.toml` (`"default"` for the root) |

### Importing a Dependency's Module

Nothing to wire in `build.yo`: a dependency declared in `yo.toml` is importable by its name, and its named modules as `name/module`:

```yo
raylib :: import("raylib-yo"); // the dependency's [modules] default
{ Circle } :: import("raylib-yo/shapes"); // its [modules] shapes
```

This works in every command — `yo build`, `yo compile`, `yo check`, `yo test`, `yo doc` and the language server — because the compiler finds the nearest `yo.toml` above the file it is compiling and resolves the manifest's dependency closure (see [Importing a dependency](#importing-a-dependency)).

## Linking Libraries

Use `step.link()` to link any library to an artifact — works with static, shared, C and system libraries. Similar to Zig's `exe.linkLibrary(lib)`:

```yo
build :: import("std/build");

// Yo libraries
lib :: build.shared_library(.{
  name : "mylib",
  root : "./src/lib.yo"
});

// System libraries (via pkg-config)
openssl :: build.system_library(.{
  name : "openssl"
});

exe :: build.executable(.{
  name : "my-app",
  root : "./src/main.yo"
});

// Link libraries using Step method
exe.link(lib);
exe.link(openssl);

install :: build.step("install", "Build all artifacts");
install.depend_on(exe);
install.depend_on(lib);
```

`step.link()` automatically determines the library type:

- **Static/shared/C libraries** — compiled first, output passed to the linker
- **System libraries** — resolved via `pkg-config` at build time, flags applied to the artifact

### C and Objective-C sources

`build.c_library` makes a static library of C files of the package, and on macOS of Objective-C files too. A program, a module or another C library links it like any other library:

```yo
build :: import("std/build");
{ Platform } :: import("std/process");

macos :: (build.platform_of(build.target) == Platform.Macos);

shell :: build.c_library(.{
  name : "shell",
  sources : cond(macos => comptime_list("native/shell_mac.m"), true => comptime_list("native/shell_linux.c")),
  include_dirs : comptime_list("native"),
  c_flags : cond(macos => "-fobjc-arc", true => "")
});
cond(macos => shell.link(build.framework("AppKit")), true => ());

// Whoever imports the module links the library: the program, its tests, and a dependent.
mod :: build.module(.{ name : "default" });
mod.link(shell);
```

The module declares the functions with `c_include` ([FFI.md](./FFI.md)) and finds the header by the library's `include_dirs`, as every C unit of a program that links the library does. `defines` and `c_flags` are for the library's own sources alone.

- **Each source is compiled by itself**, at the library's own `optimize`, and again only when the file, a header that it includes or its flags change. The result is `yo-out/<target>/lib/lib<name>.a`.
- **The sources are `.c` and `.m` files inside the package**; an absolute path or a `..` is an error (E1512). So is C++: build it with its own build system, give it a C interface, and link the archive with `build.system_library`.
- **Objective-C needs macOS as the target, and Apple's SDK**, which comes with Xcode and with Apple's Command Line Tools. Without one of them the build stops with E1513.
- **C is cross-compiled like a program**, with the C compiler and the C library of the target ([Cross-Compilation](#cross-compilation)).
- A sanitizer of the program does not reach the library: `-fsanitize=address` in its `c_flags` does.
- **OpenSSL of this machine is there for C that calls it**, when `pkg-config` or Homebrew has it, and the program names its libraries only if something uses them. With `--cc zig` on macOS the program names them always.

`build.framework("AppKit")` is a framework of macOS. Linked to a C library or to a module, it comes with them to whatever links those. A program of another target that links one is an error (E1514), so the build file asks for the platform first, as above.

### Cross-Module Linking with `extern "Yo"`

Static libraries export Yo functions that other modules can call using `extern "Yo"`. This is similar to Zig's `@import` across modules.

**Library module** (`add.yo`):

```yo
add :: (fn(a : i32, b : i32) -> i32)(
  a + b
);

export(add);
```

**Executable module** (`demo.yo`):

```yo
{ println } :: import("std/fmt");

extern("Yo", add : (fn(a : i32, b : i32) -> i32));

main :: (fn() -> unit)({
  println(unsafe(add(i32(3), i32(4))).to_string());
});

export(main);
```

**Build file** (`build.yo`):

```yo
build :: import("std/build");

lib :: build.static_library(.{
  name : "add",
  root : "./add.yo"
});

exe :: build.executable(.{
  name : "demo",
  root : "./demo.yo"
});

exe.link(lib);

install :: build.step("install", "Build all artifacts");
install.depend_on(exe);
install.depend_on(lib);
```

Running `yo build` produces:

```
yo-out/
└── x86_64-unknown-linux-gnu/
    ├── bin/
    │   └── demo          ← Executable (calls add from library)
    └── lib/
        └── libadd.a      ← Static library (exports add function)
```

In library mode, the compiler:

1. Uses plain C names for exported functions (e.g., `add` instead of `fn_yo3818ce2d_id_3_add`)
2. Makes all internal runtime functions `static` to avoid duplicate symbols when linking
3. Skips `main()` wrapper generation

You can also compile static libraries directly via CLI:

```bash
yo compile add.yo --static-library -o libadd
yo compile demo.yo --extern libadd.a -o demo
```

## Build Options

Like Zig's `b.option()`, declare user-configurable build options that can be set from the CLI with `-Dname=value`:

```yo
build :: import("std/build");

// Declare a build option with a default value
strip :: build.option(.{
  name : "strip",
  description : "Strip debug symbols",
  default : "false"
});

opt_level :: build.option(.{
  name : "opt",
  description : "Optimization level",
  default : "debug"
});
```

CLI usage:

```bash
yo build -Dstrip=true -Dopt=release-fast
yo build run -Dstrip=true
```

If no `-D` flag is provided, the default value is used. Boolean options without `=` default to `"true"`:

```bash
yo build -Dstrip       # same as -Dstrip=true
```

Run `yo build --list-options` to see what this build file declares, with each option's description, its default and the value in force:

```
$ yo build --list-options
Available options:
  -Dopt=<value>     Optimization level (default: "debug", now: "release-fast")
  -Dstrip=<value>   Strip debug symbols (default: "false", now: "false")
```

A `-D` name the build file does not declare is an **error**, not a silent no-op — a typo in `-Dstrip=true` would otherwise look like a build that ignored you. A dependency's options live in its own namespace: `-D<dep>.<name>=<value>` reaches the dependency's `build.option("<name>")`, and a name that dependency does not declare is an error too.

### `BuildOption`

| Field         | Type           | Default      | Description              |
| ------------- | -------------- | ------------ | ------------------------ |
| `name`        | `comptime_str` | _(required)_ | Option name              |
| `description` | `comptime_str` | _(required)_ | Help text                |
| `default`     | `comptime_str` | `""`         | Default value if not set |

## Cross-Compilation

A build for another target needs a C compiler and the C libraries of that target:

- **WebAssembly** builds on any host, with `emcc` for `wasm32-unknown-emscripten`.
- **Linux**, x86_64 and aarch64, each `-gnu` and `-musl`, builds from a Linux machine of
  either architecture with Yo's own toolchain, `--cc bundled`
  ([INSTALL.md](./INSTALL.md#yos-own-c-toolchain)).
- For everything else, build on the target's own OS and architecture. A `-musl` target
  without the bundled toolchain needs a musl system, such as Alpine Linux.

A target is named by its triple. Specify the target in `build.yo` or on the command line:

### In `build.yo`

```yo
build.executable(.{
  name : "my-app-wasm",
  root : "./src/main.yo",
  target : build.CompilationTarget.Wasm32_Unknown_Emscripten,
  optimize : build.Optimize.ReleaseSmall
});
```

You can also use raw target strings if preferred:

```yo
build.executable(.{
  name : "my-app-wasm",
  root : "./src/main.yo",
  target : "wasm32-unknown-emscripten",
  optimize : build.Optimize.ReleaseSmall
});
```

### On the command line

```bash
# Override target for all artifacts
yo build --target wasm32-unknown-emscripten
```

### Supported Targets

| Target Triple          | Notes                         |
| ---------------------- | ----------------------------- |
| `x86_64-unknown-linux-gnu`     | Linux x86-64 (glibc)          |
| `x86_64-unknown-linux-musl`    | Linux x86-64 (musl, native)   |
| `aarch64-unknown-linux-gnu`    | Linux ARM64                   |
| `aarch64-unknown-linux-musl`   | Linux ARM64 (musl, native)    |
| `aarch64-apple-darwin`        | macOS Apple Silicon           |
| `x86_64-apple-darwin`         | macOS Intel                   |
| `x86_64-pc-windows-msvc`  | Windows x86-64                |
| `aarch64-pc-windows-msvc` | Windows ARM64                 |
| `x86_64-pc-windows-gnullvm` | Windows x86-64 (mingw-w64) |
| `aarch64-pc-windows-gnullvm` | Windows ARM64 (mingw-w64) |
| `wasm32-unknown-emscripten`    | WebAssembly (Emscripten)      |
| `wasm32-wasip1`          | WebAssembly (standalone WASI) |

Targets are spelled exactly as Rust spells them — there are no shorthands or aliases; an unrecognised spelling is rejected with the supported list.

### WASM Emscripten Environment

When building for `wasm32-unknown-emscripten` via `yo build`, the output defaults to **browser** environment:

- Output is `.html` + `.js` + `.wasm` (a complete browser shell)
- `-sNODERAWFS` is **not** added (it uses `require('fs')` which doesn't exist in browsers)
- `-sEMULATE_FUNCTION_POINTER_CASTS=1` is always added (required for codegen)
- System libraries declared via `system_library()` are passed as `-l<name>` to emcc (pkg-config/vcpkg host-platform resolution is skipped)

#### Output Format Auto-Detection

The primary output file extension is automatically determined:

| C Flags          | Primary Output | Extra Files     | Use Case                    |
| ---------------- | -------------- | --------------- | --------------------------- |
| (default)        | `.html`        | `.js` + `.wasm` | Browser app (GitHub Pages)  |
| `-sMODULARIZE=1` | `.js`          | `.wasm`         | JS module (library/bundler) |

- **`.html` (default):** emcc generates a browser shell page alongside the `.js` glue code and `.wasm` binary. Use this for standalone web apps and GitHub Pages deployment.
- **`.js` (with `-sMODULARIZE`):** emcc's `-sMODULARIZE` flag is incompatible with `.html` output, so the build system automatically switches to `.js`. Use this when you need the output as a JavaScript module (e.g., for bundlers, dynamic imports, or custom HTML pages).

When running WASM artifacts via `yo build run`, the build system always executes the `.js` file with Node.js, regardless of whether the primary output is `.html` or `.js`.

To serve the output, use a local HTTP server (WASM requires HTTP, not `file://`):

```bash
cd yo-out/wasm32-unknown-emscripten/bin
python -m http.server 8080
# Open http://localhost:8080/my-project.html
```

If you need Node.js execution instead (e.g., headless/server-side WASM), add the flag manually:

```yo
exe_wasm.add_c_flags("-sNODERAWFS=1");
```

> **Note:** `yo test --cc emcc` always uses Node.js mode (`-sNODERAWFS=1`) since tests run via Node.

### Platform Detection in Code

Use `std/process` to write platform-aware code:

```yo
{ platform, arch, Platform, Arch } :: import("std/process");

cond(
  (platform == Platform.Linux) => { /* Linux-specific */ },
  (platform == Platform.Macos) => { /* macOS-specific */ },
  (platform == Platform.Emscripten) => { /* Emscripten WASM */ },
  (platform == Platform.Wasi) => { /* Standalone WASI */ },
  true => { /* fallback */ }
);
```

When cross-compiling, `platform` and `arch` return the **target** platform, not the host. In `build.yo` itself they are the host's: the
build file runs there, whatever `--target` says. A build file asks `build.target`, the triple this build is for, and
`build.platform_of(triple)`, the `Platform` of a triple:

```yo
build :: import("std/build");
{ Platform } :: import("std/process");

windows :: (build.platform_of(build.target) == Platform.Windows);
app :: build.executable(.{ name : cond(windows => "viewer-windows", true => "viewer"), root : "./src/main.yo" });
```

An artifact with a `target` of its own is for that one, unless `--target` is given: `build.target` is the command's.

## `yo build` Reference

```
yo build [steps] [options]

Arguments:
  steps                  Named steps to run (default: install)

Options:
  --build-file <path>    Path to build file (default: ./build.yo)
  --target <triple>      Override target for all artifacts
  --sysroot <path>       Sysroot directory for cross-compilation
  --backend <c|llvm>     Backend of every step (default: c; see INSTALL.md, "C or LLVM IR")
  --cc <compiler>        C compiler: clang, gcc, zig, cc, emcc, bundled
  --verbose, -v          Verbose build output
  --dry-run              Resolve the build graph and print it; build nothing
  --list-steps           List available build steps
  --list-options         List the options this build file declares
  -D<name>=<value>       Set an option the build file declares
  -p, --package <name>   Build this workspace member
  --summary              Print the build summary tree
  -j, --jobs <N>         Run up to N nodes of a DAG level at once (default 1)
  --locked               Fail if resolving dependencies would change yo.lock
  --offline              Fail if fetching dependencies would need the network (also YO_OFFLINE=1)
  --frozen               --locked and --offline
  --proved-checks <keep|erase>  erase: leave the proved checks out of every artifact (default: keep)
  --no-cache             Build everything again and take nothing from a cache
  --watch                Rebuild on source changes
  --poll-ms <ms>         Watch poll interval (default 200)
  --profile              Under --watch: one line per round, with its time
```

### Incremental builds

An artifact is recompiled only when one of its **inputs** changed. The inputs
are the files the previous compile actually opened — every `.yo` module it
reached and every C header of the project, and nothing else — plus the compile's own argument list, the compiler
version, the compiler binary itself (its path, size and modification time),
the project's `yo.toml` and `yo.lock`, and the bytes of everything the artifact
links: each C source that its C flags name, with the headers of the project that it opens, each
static-library archive it is handed, and each shared library it links. An edit to a linked library's source rebuilds the library,
and the changed archive relinks every executable that links it.

The child compile records that list with `yo compile --emit-deps <file>`, which
writes one path per line beside the artifact (`<output>.deps`). The next build
hashes exactly those files; if the hash matches the recorded
`<output>.inputs-sha256` and the output still exists, it prints

```
  (cached: inputs unchanged, skipping compile)
```

A new input cannot appear without an existing one changing — something has to
import it, and that importer is already on the list — so the previous build's
list is enough to decide the next one. The first build of an artifact has no
list yet and falls back to hashing every `.yo` under the project and the whole
standard library; so does a build whose recorded inputs include a file that has
since been deleted.

`yo build --no-cache`, or `YO_BUILD_NO_CACHE=1`, skips the whole mechanism:
nothing is hashed and every artifact is recompiled.

### Checkouts share their builds

Two checkouts of one repository, such as two git worktrees, give the same C and
the same program, wherever they are. So a build that one of them made is not
made again in the other: `yo build` and `yo compile` keep the finished programs
and libraries in `<cache>/objects/`, and a compile that finds its own there
prints

```
Copied the same build from the shared cache
```

A build is found again only when all of this is what it was: the compiler, the
options, the content of every module, manifest, C header and linked file, the
C compiler and the linker, and the environment variables that any of them
reads. A checkout that differs in a few files compiles again only the C units
that changed (with `--emit-chunks`).

Not shared are cross builds for Windows and wasm, builds with `zig` or `emcc`,
and builds with debug information on macOS. A shared build prints its warnings
again. With debug information a build is shared only with the same directory, because the
debugger's information names it. A small program (less than 1 MB of C, or 512 KB with
`--optimize`) is not shared when the compiler starts from its evaluated standard library (`std.img`, see
[INSTALL.md](./INSTALL.md)): to compile it takes less time than to find it again.

The cache is kept under 1 GB: at most once an hour, a build removes what was
used longest ago. `YO_CACHE_MAX=<megabytes>` sets another limit. `yo cache
clean` empties it, and `--no-cache` neither reads nor writes it.

### Watch mode

`yo build --watch` runs the requested steps once, then polls the project's `.yo`
files (`--poll-ms`, default 200 ms) and runs the steps again after every change.
Each round is a process of its own and does what a `yo build` with the same
arguments does: it evaluates the project again and writes the same C, and an artifact
whose recorded inputs are unchanged is skipped, as in the previous section. A round
that fails prints its errors, and the watch goes on. Ctrl-C ends the watch and the
round that runs.

From the second round on a build is faster than one without `--watch`: the watch
evaluates the modules of the standard library that the project uses, and a round
starts from them. This does not hold on Windows, for an artifact with a `target`
other than the host, for an artifact of a dependency, or with `--report` or
`--proved-checks erase`.

The watch looks at the `.yo` files below the current directory, `build.yo` among
them, but not in `vendor/`, `node_modules/` or `.git/`; at `yo.toml` and `yo.lock`;
and at every other file that a compile read: a file of `comptime_read_file`, a module
of a dependency, the standard library. It lists the files again for each round, so a
file you add is watched from the next round on, and an edit made while a round runs
starts another. When a file of the standard library changes, the watch starts anew. A
change of a C header starts no round; the next round sees it.

`--profile` prints one line per round, `profile: watch round N <ms>`. What the watch
holds of the standard library does not grow with the number of rounds.

### Chunked C emission

`yo compile` normally emits one C file. `--emit-chunks <n|auto>` splits the
emitted C into `n` translation units and compiles them in parallel
(`--jobs <n>`; `auto` picks the count from the emitted size and the core
count, `YO_JOBS` overrides). When `--jobs` is not given, the job count is
also capped so the concurrent C compilers fit in half of physical memory (the
cgroup limit on Linux when that is lower) and, on Linux, in what is free now;
`YO_ASSUME_MEMORY_MB=<n>` sets the memory figure the cap uses. The objects are kept in `<cache>/objects/`, for
every checkout, so a later compile of an edited program recompiles only the
units whose C changed, or all of them after a change of a C header, of the
flags or of the C compiler:

```
chunks: 10 unit(s), 7 cached, 3 to compile (jobs=8)
```

Units are grouped by C name by default; `--chunk-by module` groups a module's
functions into one unit, so a body edit in one module dirties one unit.
`--emit-chunks` pairs the units with LTO at any `--optimize` level above
0 (`-flto=thin` for clang, `-flto` for gcc; `--no-chunk-lto` opts out). At `-O0` chunked parallel compilation is about three times faster than a
single file with identical runtime behaviour. At `-O2` the ThinLTO link is most of
the work. It uses `lld` where clang finds one, runs on every core that memory
allows, and keeps what it made in `<cache>/objects/`; an edit of a unit that many
others take functions from makes it work again. So units pay for a large program on
a machine with many cores, and little for a small one. `--no-cache` disables these
caches as well.

`--chunk-fallback` turns units into a wish: with gcc, or where no linker of clang
reads LLVM's bitcode, the program is one C file, and one line says why. `yo build`
passes it for an artifact with `emit_chunks`.

### Reading the environment: `build.env`

A build file may read environment variables. Nothing else may:

```yo
build :: import("std/build");

ci :: build.env_is_set("CI");
pkgpath :: build.env("PKG_CONFIG_PATH", "");
```

| | |
| --- | --- |
| `build.env(name, fallback)` | the variable's value, or `fallback` when unset |
| `build.env_is_set(name)` | whether it is set at all — a variable set to the same text as the fallback is otherwise indistinguishable from an unset one |

**Prefer `build.option` and `-Dname=value`.** An option is declared, listed by
`yo build --list-options`, and visible in the command that produced a build.
Reach for `env` only for what genuinely belongs to the environment: CI
detection, `PKG_CONFIG_PATH`, a default that depends on the machine.

Two guarantees make it safe:

- **Only a build file can read it.** An ordinary module that read the
  environment would mean something different under `yo build`, `yo check`,
  `yo test` and the editor, so the builtin is a compile error everywhere else —
  and the error names `-D` as the alternative.
- **Every read is an input.** The name and value are folded into the artifact
  stamp, so changing a variable the build file branches on rebuilds rather than
  serving a stale artifact. An `env_is_set` probe counts too: whether the
  variable exists is what the build branched on.

## `yo init` Reference

```
yo init [dir] [options]

Arguments:
  dir                    Directory to initialize (default: .)

Options:
  --name <name>          Project name (default: directory name), written in
                         kebab-case (my_App → my-app)
```

Creates the following files:

- `yo.toml` — Package manifest: `[package]` name and version, `[modules] default = "src/lib.yo"`, an empty `[dependencies]` table
- `build.yo` — Build configuration
- `src/main.yo` — Executable entry point
- `src/lib.yo` — Library code
- `tests/main.test.yo`, `tests/lib.test.yo` — Test files
- `.gitignore`, `.gitattributes` (LF line ends in every checkout), `README.md`

Then it writes two entry points for AI coding agents, each only if absent:

- `AGENTS.md` — a toolchain recipe whose first command is `yo context` (the
  version-matched language pack)
- `CLAUDE.md` — one line, `@AGENTS.md`, because Claude Code reads `CLAUDE.md`
  and not `AGENTS.md`

## Multi-Target Builds

Define multiple artifacts with different targets in a single `build.yo`:

```yo
build :: import("std/build");

// Module definition
// Native build
native :: build.executable(.{
  name : "my-app",
  root : "./src/main.yo",
  optimize : build.Optimize.ReleaseFast
});

// WASM build (Emscripten)
wasm :: build.executable(.{
  name : "my-app-wasm",
  root : "./src/main.yo",
  target : build.CompilationTarget.Wasm32_Unknown_Emscripten,
  optimize : build.Optimize.ReleaseSmall
});

// Per-artifact C flags — useful for Emscripten-specific linker settings
wasm.add_c_flags("-sASYNCIFY -DPLATFORM_WEB");

run_native :: build.run(native);

install :: build.step("install", "Build all targets");
install.depend_on(native);
install.depend_on(wasm);

run_step :: build.step("run", "Run native build");
run_step.depend_on(run_native);
```

## Workspaces

Several packages in one repository, sharing a checkout:

```toml
# yo.toml at the repository root
[package]
name = "my-project"
version = "0.1.0"

[workspace]
members = ["packages/*", "examples/demo"]
```

Each member is an ordinary package with its own `yo.toml` and `build.yo`;
members refer to each other as path dependencies (`core = { path = "../core" }`).

| | |
| --- | --- |
| `yo build -p <name>` | build one member, exactly as if you had `cd`'d into it |
| `yo test --workspace` | run every member's tests in one run, with one summary |

A member is named by its `[package] name`, not its directory — that is what a
member is called everywhere else (`import("name")`, `build.dependency("name")`).
Naming one that does not exist lists the members that do.

**Member patterns** are relative paths, optionally with `*` in the LAST segment:

- `examples/demo` — a literal path. It must exist and have a `yo.toml`;
  otherwise the build stops and names the pattern, because a typo in a member
  list should not silently build a smaller workspace.
- `packages/*` — every directory under `packages/` that has a `yo.toml`. A glob
  matching nothing is fine (an empty `packages/` is a legitimate state), and a
  match without a manifest is skipped rather than reported — a glob is a filter
  by construction.

Only the last segment may glob, and a pattern may not be absolute or contain
`..`: a member is a path *into* the workspace, and either would place one
outside the root.

Members are visited in sorted order, so build and test output is stable across
platforms (raw directory order is not).

## Contracts in a build

`yo build` reads every module of the package it builds as its own: every
module under the package root (the directory of the nearest `yo.toml`) that is
not std, not a dependency, and not inside a nested package with its own
`yo.toml` (each artifact's compile is passed `--verify-package <root>`). A
clause that can run is asserted in the built program. A clause that cannot run
(see [FORMAL_VERIFICATION.md](FORMAL_VERIFICATION.md)) is type-checked and
counted, and the build prints one report for all its artifacts, counting a
clause two artifacts share once and naming the first five:

```text
contracts: 2 clause(s) unchecked — nothing checks them at run time, and no command proves them in this release
  fn@src/table.yo:12 ensures#0
  fn@src/table.yo:40 decreases
```

`yo build --report` also tries to prove the checks the package runs, and says in
one line how many it proved
([FORMAL_VERIFICATION.md](FORMAL_VERIFICATION.md#what-is-proved)). The artifacts
are the same, and no build calls an external solver.
`yo build --proved-checks erase` leaves the proved checks out of every artifact
([what goes and what stays](FORMAL_VERIFICATION.md#leaving-proved-checks-out---proved-checks-erase)). A dependency's clauses are its own package's: its
consumer asserts the ones that run, and counts none.

## Dependencies

Dependencies are declared in the package manifest, `yo.toml` — data, not code: every tool reads it without running anything, and `yo add` / `yo remove` edit it in place, keeping your comments and formatting.

```toml
[package]
name = "tetris-yo"
version = "0.3.0"
description = "Tetris in Yo"
license = "MIT"

[modules]                     # what importers may `import("tetris-yo")` / `import("tetris-yo/board")`
default = "src/lib.yo"
board   = "src/board.yo"

[dependencies]
raylib-yo = { git = "https://github.com/shd101wyy/raylib-yo", version = "^0.0.8" }
json-yo   = { git = "https://github.com/user/json-yo", tag = "v1.2.0" }
utils     = { git = "https://github.com/user/mono", version = "~2.1", path = "packages/utils" }
mylib     = { path = "../mylib" }

[dev-dependencies]            # for this package's own tests; never propagated to dependents
snapshot  = { git = "https://github.com/user/snapshot-yo", version = "^0.4" }
```

### `[package]`

| Key           | Description                                                                        |
| ------------- | ---------------------------------------------------------------------------------- |
| `name`        | The package name — what importers write in `import("name")`. Required. Kebab-case (`markdown-yo`, `my-project`); `-` and `_` are different names; module file names inside a package are kebab-case too. Only `[A-Za-z0-9_-]` is accepted (E1506) |
| `version`     | Semver version of this package (the version a release tag `vX.Y.Z` carries)        |
| `description` | Free text                                                                          |
| `license`     | SPDX identifier                                                                    |
| `yo`          | Minimum compiler version (mirrors `.yo-version`)                                   |

#### Reading `[package]` from a build file: `build.manifest()`

`build.manifest()` returns the `[package]` table of the `yo.toml` beside the
build file being evaluated, as a `Manifest` with `name` and `version`, so an
artifact or step can be named by the manifest instead of repeating it:

```yo
build :: import("std/build");

exe :: build.executable(.{ name : build.manifest().name, root : "./src/main.yo" });

install :: build.step("install", build.manifest().version);
install.depend_on(exe);
```

A field the manifest does not set reads as `""`. In a dependency's own
`build.yo`, `build.manifest()` is that dependency's `[package]` table, not the
project's.

### Dependency entries

A dependency is a table key (its import name, a package name: kebab-case by convention, `[A-Za-z0-9_-]` only, E1506) with an inline table:

| Key       | Meaning                                                                                                    |
| --------- | ---------------------------------------------------------------------------------------------------------- |
| `git`     | Repository URL — `https://…`, `git@host:path`, `ssh://…`, or a local path git accepts                      |
| `version` | A semver range over the repository's `vX.Y.Z` tags; `yo install` picks the highest satisfying tag           |
| `tag`     | One exact tag                                                                                              |
| `branch`  | A branch, pinned to a commit in `yo.lock` and moved only by `yo update`                                    |
| `rev`     | One exact commit                                                                                           |
| `path`    | With `git`: the package's directory inside the repository. Alone: a local path dependency (relative to `yo.toml`) |

A git entry pins at most one of `version` / `tag` / `branch` / `rev`; `git` alone follows the remote's default branch. Any other key is an error — a typo never silently means "default branch".

Two spellings of one remote name one package: the scheme and host are compared lower-cased and a trailing `/` and then `.git` are ignored, so `https://GitHub.com/user/repo.git/` and `https://github.com/user/repo` share one lock entry, one mirror and one tag list. A local path keeps its `.git` (there `x.git` and `x` can be different directories).

### Version ranges

The range grammar is Cargo's:

| Range          | Accepts                                              |
| -------------- | ---------------------------------------------------- |
| `^1.2.3`, `1.2.3` | `>=1.2.3, <2.0.0` (for `0.x`: `^0.2.3` is `<0.3.0`, `^0.0.3` is exactly `0.0.3`) |
| `~1.2.3`       | `>=1.2.3, <1.3.0`                                    |
| `=1.2.3`       | exactly `1.2.3`                                      |
| `>=1.2, <2`    | comparators joined by `,` (all must hold)            |
| `1.*`, `1.2.*`, `*` | the major / minor series, anything                 |

Pre-release tags (`v1.0.0-rc.1`) are versions, but a range only accepts a pre-release when it names one of the same `major.minor.patch` (`^1.0.0-rc.1` accepts `v1.0.0-rc.2` and `v1.0.0`; `^1.0.0` never accepts `v1.5.0-beta.1`).

### Adding a dependency: `yo add`

```bash
yo add shd101wyy/raylib-yo        # latest release tag, written as version = "^X.Y.Z"
yo add user/json-yo@^1.2          # a range
yo add user/json-yo@v1.2.0        # an exact tag
yo add codeberg.org/user/repo     # any host, as host/owner/repo; https://… and git@host:path work too
yo add user/mono --path packages/utils --name utils   # a package inside a repository
yo add user/tool --branch main    # follow a branch
yo add user/tool --rev 0123abcd   # pin a commit
yo add ./libs/mylib               # a local path dependency
yo add user/snapshot-yo --dev     # into [dev-dependencies]
```

`yo add` resolves and fetches every git dependency with the new one among them, writes `yo.lock`, and adds the entry to `yo.toml` in place (comments and formatting are preserved). When the resolution or a fetch fails, both files stay as they were. Without an `@…` the latest release tag is looked up with `git ls-remote --tags` and written as a caret range; a repository without release tags is pinned to its default branch by name. The import name defaults to the repository (or directory) name — override it with `--name`.

`yo remove <name>` deletes the entry and prunes `yo.lock`.

### Installing and updating: `yo install`, `yo update`

```bash
yo install            # resolve the graph, fetch what yo.toml declares, write yo.lock
yo install --locked   # CI: fail instead of changing yo.lock
yo install --frozen   # --locked and --offline: nothing may change, nothing may be downloaded
yo update             # re-resolve every dependency within its range / to its branch tip
yo update raylib-yo   # just one
yo update --latest    # also raise each version range in yo.toml to the newest release
```

`yo install` runs the **resolver**: starting from `yo.toml` it walks the dependency graph — every fetched package's own `yo.toml` is read, so a dependency's dependencies join the graph under their names — and decides **one ref per package** that satisfies every requirement on it. A `version` range picks the highest tag inside every range that names the package; a `tag`/`rev`/`branch` is itself, and every requirer must pin it the same way (a `tag` that is a version also has to fit the ranges). Two requirers that cannot share a ref are an error naming both:

```
Error: no tag of https://github.com/user/utils satisfies every requirement on "utils":
  - <root> requires version "^2"
  - json-yo requires version "^1"
```

One flat import namespace per project means one version per dependency name, so pin one of them (`tag = "…"`) or raise the other's range. The chosen trees are fetched into the global cache, one commit each and independent packages at the same time, and recorded in `yo.lock`. A lock entry that still satisfies every requirement on it is reused **without touching the network**, so `yo install` is what a fresh checkout runs to get exactly the recorded commits; `yo update` is what moves them. `yo build` runs the same resolution on every build of a project that declares a dependency or has a `yo.lock`: a lock that still satisfies `yo.toml` is used without the network, a manifest that changed is re-resolved and the lock rewritten (as `yo install` would), and a dependency the cache lacks is fetched.

| flag | meaning |
| --- | --- |
| `--locked` | Fail (rc 1, printing the differences) if resolution would change `yo.lock` — for CI, where a lock drift should be a review, not a silent update |
| `--offline` | Fail if resolution would need the network (a tag list, a commit, a clone the cache lacks) |
| `--frozen` | Both |
| `yo update --latest` | Before resolving, look up each named dependency's newest release and, when it is outside the current `version` range, raise the range in `yo.toml` to `^X.Y.Z`; a failed resolution or fetch leaves the file as it was |

`yo build` accepts `--locked`, `--offline` and `--frozen` too, with the same meaning: `yo build --locked` fails with E1503 when `yo.lock` no longer satisfies `yo.toml`, exactly as `yo install --locked` does.

`yo.lock` records the resolved graph — commit it to version control. Entries for packages nothing depends on any more are pruned on the next `yo install`.

#### Authentication and retries

A git dependency needs `git` on `PATH`; a path dependency does not. `yo` runs `git` with prompts disabled, so a remote that asks for a login fails instead of waiting for an answer. For an HTTPS remote, `yo` sends a token from the environment when one is set:

| Variable | Sent to |
| --- | --- |
| `YO_GIT_TOKEN_<HOST>` | that host; `<HOST>` is the host name upper-cased with every other character as `_` (`YO_GIT_TOKEN_CODEBERG_ORG` for `codeberg.org`) |
| `GITHUB_TOKEN`, then `GH_TOKEN` | `github.com` (in GitHub Actions, `GITHUB_TOKEN: ${{ github.token }}` in the step's `env`) |

The token reaches `git` through the environment as an `Authorization` header, never on a command line, and no message prints it. A remote that still asks for a login fails with E1501. When no token was sent, the message says that the repository does not exist or is private, and which variable to set: GitHub answers an anonymous request the same way in both cases. When one was sent, it says that the remote refused it. An ssh URL (`git@github.com:user/repo.git`) uses your ssh keys instead. Your own git configuration (credential helpers, `url.<base>.insteadOf`) is still consulted. A network fetch that fails for any other reason is tried once more after two seconds.

#### Dependencies in CI

With `yo.lock` committed and the store warm, `yo install --locked` touches the network zero times: every locked tree is found in the store by its hash and re-hashed there. Caching the store between runs, keyed on `yo.lock`, therefore turns a fresh runner's clones into none. In GitHub Actions:

```text
- uses: actions/cache@v4
  with:
    path: |
      ~/.cache/yo/store
      ~/AppData/Local/yo/cache/store
    key: yo-store-${{ runner.os }}-${{ hashFiles('yo.lock') }}
    restore-keys: yo-store-${{ runner.os }}-
- run: yo install --locked
  env:
    GITHUB_TOKEN: ${{ github.token }}
```

A restored tree that does not hash to its name is fetched again, so a stale or damaged cache costs a fetch, never a wrong build. The second path is the Windows default cache root; with `YO_CACHE_DIR` set, cache `$YO_CACHE_DIR/store` instead (`yo cache path` prints the root).

### Path Dependencies (Local)

```toml
[dependencies]
mylib = { path = "../mylib" }
```

The path is relative to `yo.toml`. Nothing is fetched and nothing is locked: the sources are read from where they are, so edits in `../mylib` are picked up by the next build. `yo add ./relative/path` writes the entry relative to `yo.toml` however you typed it.

### Importing a dependency

```yo
mylib :: import("mylib"); // the dependency's default module
{ triple } :: import("mylib/extra"); // a named module, or a sibling file of the default root
```

What `import("name")` resolves to, for a dependency `name`:

1. its `yo.toml` `[modules] default`, if the dependency has a manifest that declares one;
2. otherwise `src/lib.yo`, then `index.yo`, then `<name>.yo` in its directory.

`import("name/sub")` is the dependency's `[modules] sub` when declared, else `sub.yo` beside the default root. A dependency without a `yo.toml` is fine — the conventional roots apply and it has no dependencies of its own.

The resolution is manifest-driven in **every** command: the compiler finds the nearest `yo.toml` at or above the file it is compiling, reads the closure — the project's own `[modules]`, each dependency's modules under its name, and transitively each dependency's own dependencies under **their** names — and maps the names before any `import` is evaluated. So `yo check src/main.yo`, `yo test ./tests`, `yo doc` and the LSP all see the same imports `yo build` does. One flat namespace per project: the same import name reaching two different files is an error naming both. A dependency that is declared but not fetched yet fails with `import("x"): git dependency "x" is not installed — run \`yo install\``, not with "module not found".

Under `yo build` the runner writes the same mapping to `yo-out/<target>/<kind>/<artifact>.imports` and passes it to the child compile as `--imports <file>` (the flag is usable by hand: one `name=/abs/root.yo` per line).

### Transitive Dependencies

Each dependency's own `yo.toml` is read in turn, so its dependencies are importable — under their names — by its modules, and the closure is fetched as one set; a dependency's git dependencies are recorded in the root project's `yo.lock`. A dependency's `[dev-dependencies]` are its own business and are not resolved. Every requirement on a package — the root's and each dependency's — is unified into one ref by the resolver (see [Installing and updating](#installing-and-updating-yo-install-yo-update)): the highest tag inside all the ranges, or the one pin they agree on; a name that two packages use for two **different** repositories is an error naming both requirers (`dependency name "x" refers to two different packages: …`).

### Dependency artifacts and `build.dependency`

`build.dependency("name")` returns the handle of a dependency declared in `yo.toml` — the name must be one the manifest declares, or the build fails. Its `.module("x")` names one of the dependency's modules (to propagate the libraries it links) and `.artifact("lib")` names a static library or a C library the dependency's `build.yo` defines:

```yo
build :: import("std/build");

dep :: build.dependency("dep_lib");
add_lib :: dep.artifact("add"); // a build.static_library of dep_lib's build.yo
exe :: build.executable(.{ name : "demo", root : "./src/main.yo" });
exe.link(add_lib);
```

The dependency's `build.yo` is evaluated for this — in a registry of its own, so its artifacts never become yours — and the named static library is built like any other artifact, before whatever links it:

```
Building dep_lib → yo-out/<target>/deps/dep_lib/lib/libadd.a
Building demo    → yo-out/<target>/bin/demo
```

A dependency's artifact is built from the DEPENDENCY's directory: its `root` is relative to that package, it compiles against that package's own `yo.toml` closure (its modules and its dependencies, not yours), and its output lands under `deps/<package>/` so two packages may define a library of the same name. `-D<dep>.<name>=<value>` on your command line reaches that dependency's `build.option("<name>")` with the prefix stripped; your own `-D` options are not visible to it. A dependency that has no `build.yo`, or whose build file defines no artifact of that name, fails the build saying so; `.artifact()` accepts a static library and a C library.

The libraries that the dependency's own build file attached to a module come with the import of that module, its C libraries built under `deps/<package>/` too, and nothing is written for them here. `.module("x").link(sys)` attaches one more, declared in this build file, to the dependency's module `x`. A static library's are linked by the artifact that links the library.

### Global Cache

Dependencies are stored globally, once per distinct tree, so two projects (or two commits with the same contents) share one copy:

```bash
# Show cache location
yo cache path           # e.g., ~/.cache/yo

# Remove the dependency store (package trees, mirrors, tag lists); cached Yo versions stay
yo cache clean

# Remove only what no recorded project's yo.lock references any more
yo cache gc
```

The layout under the cache root:

```
~/.cache/yo/
├── store/sha256/<hash>/          # one extracted package tree per content hash (the lock's `integrity`), read-only
├── store/sha256/<hash>.verified  # written after a full hash confirmed the tree
├── git/<sha256(url)>.git/        # a bare repository per remote, holding the commits fetched from it
├── git/<sha256(url)>.lock        # the lock two installs fetching from one remote take turns on
├── index/<sha256(url)>.tags      # the last `git ls-remote --tags` answer per remote (the tag source under --offline)
├── objects/                      # compiled C units and finished builds, shared by every checkout, under 1 GB (`YO_CACHE_MAX`)
├── store.lock                    # the lock held while a tree is renamed into the store
├── projects                      # every project `yo install` ran in — what `yo cache gc` keeps
└── versions/                     # cached Yo toolchains (`yo version`)
```

A package tree's name **is** its content hash, so `import("dep")` resolves from `yo.lock` alone (`integrity` → `store/sha256/<hash>`), `yo build` on a fresh checkout finds everything the lock names without touching the network, and a tree whose contents drift no longer answers to its name. `yo build` also links `yo-out/deps/<name>` → the store tree of each dependency, so an editor can open a dependency's source by a stable path (outputs, not inputs; not created on Windows).

**Resolution order:**

1. `$YO_CACHE_DIR` (environment variable)
2. `$XDG_CACHE_HOME/yo` (XDG standard)
3. `~/.cache/yo` (Linux/macOS default)
4. `%LOCALAPPDATA%\yo\cache` (Windows default)

A variable that is set to the empty string counts as one that is not set.

### Cache Integrity

`yo.lock` (format version 3) records the resolved graph — one `[[package]]` per dependency, direct or transitive, with the tree's **integrity hash**:

```toml
# yo.lock — generated by `yo add` / `yo install` / `yo update`; commit this file.
version = 3

[[package]]
name = "json-yo"
version = "1.2.0"
source = "git+https://github.com/user/json-yo#v1.2.0"
commit = "abc123..."
integrity = "yo1-sha256-7c19c1..."
size = 412345
dependencies = ["utils"]

[[package]]
name = "mylib"
source = "path+../mylib"

[[package]]
name = "utils"
version = "2.1.3"
source = "git+https://github.com/user/mono#v2.1.3"
commit = "def456..."
integrity = "yo1-sha256-9a0b2e..."
size = 88120
```

`source` is `git+<url>#<ref>` or `path+<path relative to yo.toml>`; `version` is the semver of a chosen tag (absent for a branch, a commit or a path); `dependencies` lists the package's own dependency names; `size` is the byte count of the hashed tree. A path package has no commit or hash — it is live. The file's `version` is 3; a lock with another version is not read, and `yo install` regenerates it.

1. **At fetch time** — `yo install` fetches the one commit it needs into the remote's bare repository (`git fetch --depth 1 <url> <commit>`; a server that will not send a commit by its id gets a full fetch of its branches and tags instead), checks the tree out under a temporary name beside the store, hashes it (below), then renames it to `store/sha256/<hash>`, makes it read-only (files and directories, like Go's module cache) and writes the `.verified` marker. The hash is the lock entry's `integrity`. A fetched tree whose hash disagrees with the lock's is an integrity error — the dependency's history was rewritten, and `yo update <name>` is the way to accept the new tree.

2. **At every use** — a package whose lock entry is reused is looked up by its hash, and the stored tree is re-hashed each time, by `yo install` and by every `yo build` (the `.verified` marker records only that the tree hashed right when it landed). A tree that no longer hashes to its name was written into after it landed: `yo install` removes it and fetches it again; `yo build` stops with E1504 and the repair command (`yo install`) instead of compiling the modified source. The re-hash costs about 60 ms of CPU for a 3.7 MB dependency (markdown-yo, 134 files). `yo cache clean` and `yo cache gc` restore write permission before they delete a tree; to delete one by hand, `chmod -R u+w` it first.

**The hash** (`yo1-sha256-…`) is built the way Go's `h1:` module hash is: one line `<SHA-256 of the file's bytes>  <path>\n` per file, the lines sorted by path (byte order), and the SHA-256 of those lines. Every file counts, dot-directories included, with its bytes exactly as they are; a symbolic link in the repository is checked out as a plain file holding its target. Mode bits do not count, and a store tree carries none: every file lands `0444` and every directory `0555`, so a tree is a function of its hash on every host. A dependency's script therefore runs through its interpreter (`sh scripts/x.sh`), never as `./scripts/x.sh`. The same dependency hashes identically on every host because the tree is checked out with `core.autocrlf=false` and `core.eol=lf`, not because the hash folds line endings. This follows Zig's model of hashing the extracted content rather than archive bytes.

### System Libraries (pkg-config)

Link against system C libraries discovered via `pkg-config`:

```yo
build.system_library(.{
  name : "openssl",
  fallback_include : "/usr/include/openssl",
  fallback_lib : "/usr/lib",
  fallback_link : "ssl crypto",
  defines : "OPENSSL_API_COMPAT=0x10100000L"
});
```

When `pkg-config` is available (Linux, macOS), it automatically resolves include paths and link flags using the `name` as the pkg-config package name. The fallback fields are used when `pkg-config` is not found (common on Windows). Relative fallback paths of a dependency's build file are relative to the dependency.

`defines` is a space-separated list of preprocessor definitions that Yo passes to the C compiler (`-D...` on clang/gcc, `/D...` on MSVC) for any artifact that links this system library. This is useful for header fixups, feature toggles, or platform-specific compatibility macros that belong to the library integration rather than the compiler itself.

For example, `raylib` on Windows needs a few Win32 macros defined before including `raylib.h`:

```yo
raylib :: build.system_library(.{
  name : "raylib",
  defines : "NOMINMAX NOGDI NOUSER"
});
```

## `yo add` Reference

```
yo add <spec> [options]

Specs:
  user/repo                  GitHub shorthand
  user/repo@^1.2             Semver range (^, ~, =, >=, <, *, or a bare version)
  user/repo@v1.2.0           Exact tag
  host/owner/repo            Any host (codeberg.org/user/repo, git.sr.ht/~user/repo)
  https://…, git@host:path   A full remote URL
  ./path/to/dep              Local path dependency

Options:
  --dev                      Add to [dev-dependencies]
  --path <subdir>            The package's directory inside the repository
  --name <name>              Import name (default: the repository name)
  --branch <branch>          Follow a branch (pinned to a commit in yo.lock)
  --rev <sha>                Pin a commit
  -v, --verbose              Show detailed progress
```

Does what `yo install` does with the new entry added, then writes the entry into `yo.toml` in place; a failure leaves `yo.toml` and `yo.lock` as they were. Requires a `yo.toml` in the current directory or above it (`yo init` creates one).

## `yo remove` Reference

```
yo remove <name> [--verbose]
```

Deletes the dependency from `yo.toml` (from `[dependencies]` or `[dev-dependencies]`) and prunes its `yo.lock` entry.

## `yo install` Reference

```
yo install [options]

Options:
  --locked                   Fail if yo.lock would change (CI)
  --offline                  Fail if the network would be needed (also YO_OFFLINE=1)
  --frozen                   --locked and --offline
  -v, --verbose              Show detailed progress
```

Resolves the dependency graph `yo.toml` declares — every package's own `yo.toml` included — to one ref per package that satisfies every requirement on it (reusing `yo.lock` entries that still do), fetches what the global cache lacks, verifies integrity hashes, prunes stale entries and writes `yo.lock`. No network access is needed when the lock is complete and the cache is intact.

## `yo update` Reference

```
yo update [name...] [options]

Options:
  --latest                   Raise each version range in yo.toml to the newest release
  --offline                  Fail if the network would be needed (also YO_OFFLINE=1)
  -v, --verbose              Show detailed progress
```

Re-resolves the named dependencies (all when none are given): the highest tag a `version` range allows, the tip of a `branch`, the remote's default branch for a bare `git` entry. Rewrites `yo.lock`. With `--latest`, a dependency whose newest release lies outside its range gets the range rewritten to `^X.Y.Z` in `yo.toml` first.

## `yo cache` Reference

```
yo cache <action>

Actions:
  path                   Print the global cache directory path
  clean                  Remove the dependency store (store/, git/, index/) and the compiled objects (objects/); cached Yo versions are kept
  gc                     Remove the trees, mirrors and tag lists no recorded project's yo.lock references, and the compiled objects
```

`gc` reads the `yo.lock` of every project `yo install` has run in (recorded in `<cache>/projects`; a project whose directory or lock is gone is forgotten) and removes every store tree, mirror and tag list none of them references. Everything it removes is fetched again on the next `yo install` that needs it. It also empties `<cache>/objects/`, which the next build that needs an object fills again. The cache location can be overridden via the `YO_CACHE_DIR` environment variable.

## Documentation Generation

Yo includes built-in documentation generation that extracts doc comments from source code and produces API reference sites.

### Doc Comment Syntax

Yo supports four styles of documentation comments, matching Rust conventions:

| Style    | Example                                    | Purpose                                          |
| -------- | ------------------------------------------ | ------------------------------------------------ |
| `///`    | `/// Adds two numbers.`                    | Outer line doc — documents the next declaration  |
| `//!`    | `//! This module provides math utilities.` | Inner line doc — documents the enclosing module  |
| `/** */` | `/** Adds two numbers. */`                 | Outer block doc — documents the next declaration |
| `/*! */` | `/*! Module-level documentation. */`       | Inner block doc — documents the enclosing module |

Regular comments (`//`, `/* */`) are **not** documentation comments — they are internal notes and attribute carriers.

````yo
//! Math utilities for the Yo standard library.

/// Add two integers.
///
/// # Examples
///
/// ```yo
/// result :: add(i32(1), i32(2));
/// assert((result == i32(3)), "1 + 2 = 3");
/// ```
add :: (fn(a : i32, b : i32) -> i32)(a + b);
export(add);
````

### `yo doc` Command

The simplest way to generate docs — zero configuration required:

```bash
# Document current directory
yo doc

# Document a specific file or directory
yo doc ./src/lib.yo
yo doc ./std

# Choose output format
yo doc --format html        # Default: static HTML site
yo doc --format markdown    # Markdown files
yo doc --format json        # Machine-readable JSON

# Other options
yo doc -o docs/api          # Custom output directory
yo doc --title "My Library" # Site title
yo doc --version v1.0.0     # Set version (auto-detects from git if omitted)
yo doc --allow-token-only   # Accept token-only docs for modules the
                            # evaluator cannot load
```

A module the evaluator cannot load — typically because the run resolves a
different std than the sources belong to, which `--std-path <dir>` fixes —
**fails the run** (`doc: N of M module(s) failed to evaluate ...`) instead of
silently emitting untyped, signature-less pages. Token-only output is
deliberate opt-in: pass `--allow-token-only` and the degraded modules render
with their doc comments attached to the right items, each module counted once
per exported top-level declaration.

A path with no `.yo` file (a mistyped or emptied root) is an error
(`doc: no .yo files found at <path>`, exit 1), in `yo doc` and in a `build.doc`
step alike: documenting nothing is not a success.

### Build System Integration

For advanced projects, configure documentation generation in `build.yo`:

```yo
build :: import("std/build");

// Define doc config
docs :: build.doc(.{
  name : "docs",
  root : "./src",
  output : "yo-out/doc",
  format : build.DocFormat.Html,
  title : "My Project API",
  version : "v1.0.0"
});

// Wire into the build DAG
doc_step :: build.step("doc", "Generate documentation");
doc_step.depend_on(docs);

install :: build.step("install", "Build all artifacts");
install.depend_on(doc_step);
```

Then run:

```bash
yo build doc          # Generate documentation
yo build --list-steps # See all steps including doc
```

### `DocFormat`

```yo
DocFormat :: enum(
  Html,
  // Fully offline static HTML site (default)
  Markdown,
  // README.md + module/<name>.md files
  Json // Machine-readable doc.json
);
```

### `DocConfig`

```yo
DocConfig :: struct(
  name : comptime_str,
  // Step name
  root : comptime_str,
  // Source root file/directory
  (output : comptime_str) ?= "yo-out/doc",
  // Output directory
  (format : DocFormat) ?= DocFormat.Html,
  // Output format
  (title : comptime_str) ?= "",
  // Custom site title
  (version : comptime_str) ?= "",
  // Release version; empty detects it from git
  (logo : comptime_str) ?= "",
  // Sidebar header image
  (favicon : comptime_str) ?= "" // Site icon
);
```

`logo` renders as an `<img class="logo">` at the top of the sidebar and
`favicon` as the page's `<link rel="icon">`; both are emitted verbatim into the
HTML, so a path is resolved by the browser relative to the generated page. The
same two values are available on the command line as `yo doc --logo <path>`
and `yo doc --favicon <path>`.

### Output Formats

**HTML** (default): Generates a fully self-contained static site with:

- Dark mode, responsive layout
- Client-side search
- Sidebar navigation
- All CSS/JS inlined — works from `file://` URLs, no CDN needed
- Uses [markdown-yo](https://github.com/shd101wyy/markdown-yo) for Markdown rendering — a `yo.toml` dependency of the compiler itself, resolved by `yo install`

**Markdown**: Generates `README.md` (module index) and `module/<name>.md` (per-module pages). Useful for embedding in GitHub repos or other Markdown-based documentation systems.

**JSON**: Serializes the full documentation model to `doc.json`. Useful for custom tooling, IDE integration, or feeding into other renderers.

## `yo doc` Reference

```
yo doc [path]

Generate API documentation

Positionals:
  path                   File or directory to document (default: ".")

Options:
  -o, --output <dir>     Output directory (default: ./yo-out/doc)
  -f, --format <fmt>     Output format: html, markdown, json (default: html)
  --title <s>            Documentation site title
  --version <v>          Release version (auto-detects from git if omitted)
  --logo <path>          Image shown in the sidebar header
  --favicon <path>       Site icon
  --allow-token-only     Document modules the evaluator cannot load from
                         their tokens only
  --std-path <dir>       Override the std library directory
  -v, --verbose          Verbose output
```

## See Also

- [Zig Build System](https://ziglang.org/learn/build-system/) — Primary inspiration
