# VERDICTS-142: native sources, the main thread, and the std gaps a GUI library would meet (issue #3137)

**Status: decided by the design adviser on 2027-01-01, at the maintainer's request to take GitHub issue #3137 over; the
maintainer may overturn any point, and part 6 names the three worth a look.** The issue lists what a native GUI library
written in Yo would need. This rules on each item: what the tree already has, what is adopted and in which shape, and
what is not. Nothing was built with it, except a test and a manual section for A3. Nothing here is in v0.2.99 or v0.2.100, and
nothing holds v0.3.0. Registry rows: `VERDICTS-142.main-thread`, `.native-sources`, `.const-callback`, `.task-scope`,
`.simulated-io`, `.std-additions`, `.simd`.

**Touches:** LANGUAGE_FEATURE_CANDIDATES.simd-waits, BUILD_AND_DEPENDENCY_SYSTEM_REDESIGN.deps-in-manifest

**M** marks a fact measured on 2027-01-01 with a compiler of the v0.2.99 tree (`f031f79240`), on a loaded Linux x86_64 machine
(WSL2) or on a Mac (arm64); part 7 has the commands. **R** marks a fact read that day, in the tree or in a named source. **K** marks one
known from public documents and not read again. *Judgment* marks an assessment. Licence statements are what the texts say, not
legal advice.

## Summary

| Item | Ruling | Release |
| --- | --- | --- |
| A1 native sources, frameworks | **Adopted in another shape**: a library of its own, `build.c_library(.{ … })`, that is linked like any other; `build.framework(name)`. C and Objective-C, no C++ | built, in one piece: [Carried out](#a1-carried-out) |
| A2 `main` on the main thread | **Adopted, and not as an option**: every program's `main` runs there, with 64 MiB. A root that declares `main_stack_size` runs on a thread of that stack; only the compiler does | v0.3.1 |
| A3 `const` in callbacks | **No change to the rule: it has a spelling today**, `c_type("const void")`. The manual was wrong and is corrected | done |
| B1 compression | **Adopted, smaller**: `inflate` and `gunzip`, each with a limit on the output. Deflate when a caller needs it; no zstd | filler |
| B2 graphemes, display width | **Adopted**: `display_width` first (diagnostics need it), then `graphemes` | filler |
| B3 SIMD | **Scheduled in theme 5**, behind a measured kernel of std. No `f16` type, no vector math | 0.3.x, no number |
| B4 structured concurrency | **Adopted**: `TaskScope`, `map_concurrent`, `retry`. No cancellation token | v0.3.2 |
| B5 simulated `Io` | **Already planned** (EX-3, theme 4). Its first step, the clock read, is adopted apart | filler; theme 4 |
| B6 property tests | **Already planned, with shrinking and replay** (`yo test --props`) | v0.3.1 |
| B7 small modules | **No**, each for its reason | |

## 0. The issue's facts

Read on develop `8be9d38cb1` by its author; checked here on the release tree.

| The issue says | In the tree |
| --- | --- |
| `yo build` cannot take a C source | **Half wrong (M).** `app.add_c_flags("native/shell.c -Inative")` compiles and links it, through C and through LLVM IR. What is missing is that it works well: an edit of the file leaves the old program ([S2](../../issues/fixed/2027-01-01-an-edited-c-source-named-in-add-c-flags-leaves-a-stale-binary.md)), and a `.m` file breaks a Debug build ([S3](../../issues/fixed/2027-01-01-an-objective-c-source-in-add-c-flags-breaks-a-debug-build.md)). `BuildArtifact` has a list `c_sources` that nothing fills (R) |
| nothing links `-framework` | **Wrong (M).** `--cflags "-framework AppKit"` links it on macOS, and `add_c_flags` passes the same words |
| per-platform sources need no new syntax, `std/process` has the target | **Wrong for `yo build --target` (M).** The build file sees the host ([S2](../../issues/fixed/2027-01-01-a-build-file-sees-the-hosts-platform-under-target.md)) |
| (not in the issue) tests | A test suite does not link the libraries of the modules it imports ([S2](../../issues/fixed/2027-01-01-a-test-suite-does-not-link-the-library-of-a-module-it-imports.md), M) |
| the 1 GiB stack is for comptime recursion | **Wrong as a reason.** Comptime recursion runs in `yo`, never in the program. The stack was made for the compiler and every program inherited it (R: `issues/fixed/yo-self-evaluator-stack-overflow.md`) |
| `main` is not on the main thread | **Right (M):** `pthread_main_np()` is 0. The lines are now `src/codegen/functions/generation.yo:903` (POSIX) and `:992` (Windows) |
| a callback with `const` parameters has no spelling | **Wrong (M)**, and so was the manual |
| no module decompresses | Right for `std`. The compiler has an LZMA decoder in Yo, `src/xz.yo` (R) |
| inline assembly is the only way to SIMD | **Wrong (R):** `c_include("<emmintrin.h>", __m128i : Type, …)` binds the intrinsics (FFI manual). Right that Yo has no vector type |
| `std/simd` is a candidate | It waited for v0.2.99, whose condition (the old emitter is gone) is met |
| RV-2 names neither shrinking nor replay | **Outdated:** SERIES_0_3 §2 has both, and v0.3.1 for the release (R) |
| K1, FX4 and EX-3 need a release, not a design | Nearly: K1 lacked a wait for any child (§B4) |

## A1. Native sources

```yo ignore
build :: import("std/build");
{ Platform } :: import("std/process");

// Without --target, `build.target` is the host's triple.
macos :: (build.platform_of(build.target) == Platform.Macos);

shell :: build.c_library(.{
  name : "shell",
  sources : cond(macos => comptime_list("native/shell_mac.m", "native/metal_mac.m"), true => comptime_list("native/shell_linux.c")),
  include_dirs : comptime_list("native"),
  c_flags : cond(macos => "-fobjc-arc", true => "")
});
cond(macos => shell.link(build.framework("AppKit")), true => ());

// Whoever imports this package's default module links the library: the program, its tests, and a dependent.
mod :: build.module(.{ name : "default" });
mod.link(shell);
```

**A library of its own, and a list of files.** Not `app.add_c_source(path)`:

- `-fobjc-arc` belongs to a group of sources and not to the program; two groups have different flags.
- A static library is a node of the build already: built once, cached, linked by several programs. `dep.artifact("shell")` names it in a dependent.
- `mod.link` carries a library to everything that imports the module, which answers the issue's question about tests.

Fields: `name`, `sources`, `include_dirs`, `defines`, `c_flags`, `target`, `optimize`, the last two as `static_library` has them.
The result is an archive, `yo-out/<target>/lib/libshell.a`. `build.static_library` keeps meaning a library whose root is a Yo file.
`build.framework(name)` is a system library: it links into an artifact, a `c_library` or a module, and is an error for a target that is not macOS.

| Question | Answer |
| --- | --- |
| The bundled toolchain | C: its clang, for every target it serves, cross builds too, against that target's sysroot. A header of the machine (Wayland's, OpenSSL's) is found in a native build only, as today (BUNDLED_TOOLCHAIN §5.3) |
| Objective-C | `.m`, for a macOS target, with **the machine's own SDK**, found as BUNDLED_TOOLCHAIN §5.5 finds it. So on a Mac alone. Another target or a missing SDK is a coded error. Nothing of the SDK is shipped or uploaded |
| C++ and Objective-C++ | **No.** The toolchain ships no C++ library for a program (R: BUNDLED_TOOLCHAIN §5.6), each target would need one, and a C++ exception may not cross a Yo frame. A C++ library is built by its own build and linked as an archive with a C interface. Other suffixes are a coded error that says this |
| LLVM as the default backend | Nothing changes. An LLVM build already gives clang a C unit beside the IR (R: LB-D6), so a C compiler is always there |
| The cache | One object for each source in the shared object cache, whose key has the compiler, the flags, the source and every header it opened (R: `object_key`, `headers_hash`); a new SDK changes the key. The archive's bytes are in the stamp of what links it (R). That ends the stale binary |
| `yo test` | `yo build test` links what the suite's modules link. A bare `yo test` reads no build file, so it gets the options `-l`, `-L`, `--extern` and `--cflags` that `yo compile` has. Undefined symbols stay a link error |
| A sanitizer | The sources are not instrumented in the first version, as a linked archive is not today |
| `wasm32-wasip1` | C sources yes, after W0. Floor targets: no, FS-D2 refuses a C symbol there |

**A dependency's C.** It is allowed today (R): a dependency's `build.yo` is evaluated when its artifact or a module's library is used, `add_c_flags` takes any words,
and its Yo code may hold `unsafe` and `c_include`. So its C runs in the program already, and `c_library` adds no authority. What it adds is that the C can be
**seen**: each source must be a path inside the package (no absolute path, no `..`), and `yo audit` (v0.3.1) lists the C sources, the frameworks and the flags of every
dependency. One older hole is worth closing in the Packages theme: with a clang of the system, a flag such as `-fplugin=` loads a dependency's code into the compiler
at build time (K). A dependency's flags are then a list of allowed forms. `yo.toml` gains no key: what is fetched is there, what is built is in `build.yo`.

**Cost:** M, about 600 lines with CLI cases and both manuals. The builtins go first (v0.3.1) and the wrappers in `std/build` a release later, because the seed must know them.
**Gate:** one project with a C library, built, edited (the source and a header), tested and cross-built from Linux x64 to arm64; one with a `.m` file and AppKit on a macOS runner; both
through C and through LLVM IR.

### A1, carried out

Built on 2027-01-01, as ruled but for the following.

- **One generation, not two.** The seed has to read `std/build.yo`, and a builtin that it does not know would fail the whole module. So no builtin is new:
  `c_library` is `__yo_build_static_library` with nine arguments, `framework` is `__yo_build_system_library` with a sixth, and `target` and `platform_of`
  are `__yo_build_target_parse`. The seed v0.2.98 evaluates the file, builds a project that calls the old API, and builds this repository. A call of the new
  API under it ends at the line of the build file with "build.c_library needs the yo that belongs to this std, and the one that runs is older".
- **The `include_dirs` of a C library reach what links it.** The program's own C has the `c_include` of the library's header; without this each program
  would name the directory again. `defines` and `c_flags` stay with the library.
- **`yo test` takes `-I` and `-D` too**, spelled as in `yo compile`: a test that includes the library's header needs the first.
- **A library made from Yo that is linked to a module is an error (E1515).** It was ignored without a word. A Yo module is imported, and a library is
  linked to the program that calls it.
- The object of a source has in its key the text of each file that it opened, beside the preprocessed text: debug information names their lines. One
  process, `yo __c-library`, makes a whole library, its sources side by side.
- **Not built:** the C sources of `wasm32-wasip1` wait for W0, and `yo audit` is v0.3.1's.

## A2. The main thread

**Does a program need 1 GiB? No.** It was made for `yo`, whose evaluator recurses over the program it compiles.

| | `main` runs on | Its stack | Another thread's | Overflow |
| --- | --- | --- | --- | --- |
| Rust | the main thread | the system's (8 MiB, K) | 2 MiB (R) | a message, then abort (R) |
| Go | the main thread at start; `LockOSThread` in `init` holds it there (R) | grows, up to 1 GB (R) | the same | a message (K) |
| Zig | the main thread | 16 MiB: a field of the ELF header that the start code turns into `setrlimit` (R); the linker's option elsewhere | 16 MiB (R) | its segfault handler (R) |
| Swift | the main thread; top-level code is the main actor's (K) | the system's | 512 KB on macOS (K) | none |
| Yo today | **another thread** | 1 GiB | **the C library's default** | none: exit status 139 |

No other language moves `main` away. **Measured in Yo:**

| | |
| --- | --- |
| A call 2,000,000 deep | between 160 and 192 MiB at `-O0`; between 16 and 32 MiB at `-O2` |
| Dropping a linked list of 200,001 boxes | at most 64 MiB at `-O0`; at most 8 MiB at `-O2` |
| Starting hello 300 times, four rounds | 11.3, 11.5, 19.5, 11.5 ms with the thread; 9.6, 8.4, 10.7, 12.6 ms without. The machine was loaded: no claim but "not slower" |
| Memory of hello | 4.3 to 4.4 MB with the thread, 3.8 MB without |
| The main thread's stack on macOS | the linker's `-stack_size` gives 64, 256 and 512 MiB; 1 GiB is refused. `setrlimit` stops at 64 MiB |
| The main thread's stack on Linux | grows to what `setrlimit` says at start: 60 MB used of 64, 124 of 128. The kernel keeps at least 128 MiB below it (K) |

**The ruling.** *(The maintainer changed the sizes on 2027-01-01, "rust's size": the main thread's own stack, usually 8 MiB, with no `setrlimit` and no linker
option but 8 MiB on Windows, and 2 MiB for another thread. It is built in that form for Linux and macOS; Windows follows after a green run there, and the registry row has it. The points below are as ruled first.)*

1. **`main` runs on the process's main thread, in every program, on Linux, macOS and Windows**, with a stack of 64 MiB: `-stack_size` on macOS, the image's stack reserve on Windows, and
   `setrlimit` up to the hard limit before the body on Linux, as Zig does. It is address space and not memory. 64 MiB is what Linux grants without a second `exec`, and eight times a Rust program's.
2. **The root module asks for more**, as it chooses the heap: `main_stack_size :: usize(1073741824);`. Such a program runs `main` on a thread of that stack, and so not on the main thread; the
   manual says both halves in one sentence. `src/main.yo` declares it, and `YO_MAIN_STACK_MB` is read by such a program only. The seed takes the line for an unused constant, so it needs no staging. In a library's root it is an error.
3. **Every other thread that Yo starts asks for 8 MiB** on every target ([S2](../../issues/fixed/2027-01-01-a-spawned-thread-has-the-c-librarys-default-stack.md): musl's default of 128 KB ends a program at a call depth of 5,000 at `-O0`, M). WebAssembly keeps its one thread and the 1 MiB of VERDICTS-140.
4. **An exhausted stack says so**: a handler on a stack of its own prints `stack overflow` and the thread, then the signal's default follows (AUSTRAL_ADOPTION_CANDIDATES AU25, adopted). POSIX first.

**Why not the other shapes.** *A field on the executable, or a flag:* one program would mean two things under `yo build`, `yo compile` and `yo test`; the heap left the command line for
that reason. *Opt in to the main thread:* the default would stay the odd one, and a program that opens a window would fail on macOS until its author finds the switch. *Link-time size alone:* macOS stops at 512 MiB, and Linux ignores it.

**What it changes.**

- *Deep recursion.* A program that needs more than 64 MiB ends with the message of point 4, and declares its size. That is a breaking change, with a bullet in the notes. The language suite and the example projects, run at `-O0` and under ASan, say how many there are before it lands.
- *The event loop.* One loop per thread, found through a thread-local (R), so it moves with `main`. **A GUI's own loop is not solved by this**: AppKit's `run` does not return, and Yo's tasks stand still inside it. That is an executor of kind K3, EX-3 (theme 4).
- *Signals.* A handler for `SIGINT` runs today on the idle first thread, beside the program, so a write in it races (R: `__yo_signal_trampoline`; the kernel prefers the main thread, K). It will interrupt the program instead, as in C. Handlers are installed with `SA_RESTART`, and the loops retry `EINTR` (R).
- *Aborting.* A panic takes 1 s where a core is piped to a handler, because the 1 GiB mapping is in it ([S3](../../issues/2026-12-25-an-aborting-program-takes-seconds-to-die-while-its-stack-is-dumped.md)). That ends for programs.
- *Children* of the program inherit the raised soft limit on Linux, as Zig's do.

**Another user today:** raylib opens its window through GLFW, which wants the main thread on macOS (K); raylib-yo and tetris-yo are our example projects.
**Cost:** M. The main wrapper stays C under both backends (LB-D6), so it is written once.

## A3. `const` in a callback

**The issue's proposal is refused.** In C, pointers to a type and to its `const` form are not compatible, so the two function types are not either, and a call through a pointer of an incompatible type is undefined (C11 6.3.2.3p8, 6.7.6.1p2, K). Ignoring the
difference would mean a cast in the emitted C. No ABI passes the two apart, and in LLVM IR both are `ptr`, so nothing would break today; but clang's function-type checks compare the C types (K), and the header check would say nothing where it now says something.

**It is not needed (M).** The type has a name, and the C compiler then checks the callback in full:

```yo
{ const_void, qsort } :: c_include(
  "<stdlib.h>",
  const_void : c_type("const void"),
  qsort : (fn(base : *void, n : usize, size : usize, compare : (fn(a : *const_void, b : *const_void) -> i32)) -> unit)
);
```

It runs through C and through LLVM IR (`tests/c-callback-const-pointer.test.yo`), and both manuals say it now. One line is left for v0.3.1: the help of E0638 names `c_type("const …")` when the C compiler
complains about a function pointer. No `*const T` in the language: one more kind of pointer for a case that a name covers.

## B1. Compression

**Adopted: decoding of deflate and gzip**, in Yo, `std/compress/deflate` and `std/compress/gzip`.

```yo ignore
{ gunzip } :: import("std/compress/gzip");
// The limit has no default: a few kilobytes can unpack to gigabytes.
page := try(gunzip(&body, usize(64) * usize(1048576)));
```

- **Users beside a GUI:** `std/http`'s client (`Accept-Encoding: gzip`), tarball sources of packages (PACKAGE_SOURCES_AND_MIRRORS stage 2), and `yo version`, whose archives are `.tar.gz`.
- **Deflate (encoding)** comes when the HTTP server or a tool needs it. **zstd: no**, until a program in the tree reads it. **No `extern` path to zlib**: a second way for the same bytes. PNG and zip are formats over inflate, and packages.
- **`src/xz.yo` stays in the compiler**: one user.
- **Sources (R).** RFC 1951 and RFC 1952 may be copied with their notice, and implementing them asks nothing. The code is written from them, as SHA-1 and CRC-32 were. zlib's licence would allow a port, but
  "may not be removed or altered from any source distribution" and a marked origin are duties we do not need. For zstd, if ever: Meta's format document and RFC 8878 may be implemented; the code in the RFC is under the BSD licence and is not taken.

**Cost:** S to M. **Gate:** zlib's own output at each level and the three block kinds as test data that we make ourselves, a run of damaged inputs under ASan, and the limit.

## B2. Text segmentation and width

**Adopted, width first.** Its user exists: Yo's own diagnostics put the caret in the wrong cell after Chinese text ([S3](../../issues/2027-01-01-the-caret-of-a-diagnostic-misses-its-column-after-wide-text.md), M).

```yo ignore
{ display_width } :: import("std/string/width");
{ graphemes, next_boundary, prev_boundary } :: import("std/string/grapheme");

display_width("你好"); // usize(4)
for(graphemes(&s), g => draw(g)); // each `g` is a `&str`
caret = prev_boundary(&s, caret); // a byte position
```

- `display_width` is the cells of a terminal: each cluster has the width of its widest code point, and an emoji presentation has two. UAX #11 says that its property is not meant for this without care, so the doc comment says it is a convention and not a measure. It lands with a small cluster rule or after `graphemes`; the PR chooses.
- Word and line breaking: no user yet, so not planned.
- **Sources (R).** The *data files* (`GraphemeBreakProperty.txt`, `emoji-data.txt`, `DerivedCoreProperties.txt`, `EastAsianWidth.txt`, and `GraphemeBreakTest.txt` for the tests) are under the Unicode License v3, whose notice we carry. The *reports* UAX #29 and #11 are not: their text may
  not be put into a product without permission. So the rules are implemented and named by number (GB9c), and no sentence of a report goes into a doc comment.
- **A duty for programs:** the tables are Unicode data, so a program that uses them owes the notice, as one that calls `to_lowercase` does today. The manual's table gets a row, and a program that uses neither must not contain them. All Unicode tables in std are of one version and move together (15.1 today).

**Cost:** S for the width, M for the clusters. **Gate:** every line of `GraphemeBreakTest.txt`.

## B3. SIMD

- **Scheduled in theme 5 of SERIES_0_3 ("Fast programs"), after the range pass.** The row that made it wait names v0.2.99, and that is met. It is not in a numbered release: proofs and compile time go first, and "measure before optimizing" holds.
- **The first step is a kernel of std**, not a list of types: the group scan of `HashMap`, UTF-8 validation or SHA-256, measured against what clang makes of the scalar loop. The types that one needs are the first types. Std itself is the second user.
- **`f16` is not a type.** Two functions between `f32` and the bits in a `u16` are enough for a vertex buffer, and come with the first user. Rust's `f16` is still unstable (K).
- **No `Vec2`, `Mat4` or quaternion in `std/math`.** Conventions differ by renderer (row or column order, handedness, clip range): they belong to the GUI or game library.

## B4, B5, B6, and the earlier studies

The maintainer asked whether B4 overlaps with the study of Effect. **It does, almost whole, and so does B5.** Five backlog documents described one scope and six described one test clock. From now on each has one owner, and the others point to it.

| The issue | The same thing elsewhere | Decided before, and reopened by the issue | Owner from now on |
| --- | --- | --- | --- |
| B4, a scope that owns N children | Effect's `forkIn(scope)` and `FiberSet`; Kotlin K1 `TaskScope`; SILK SK16; BLOOD BL36; CE-1 | nothing: no one had adopted it | [`COMPOSABLE_EFFECTS`](../backlog/COMPOSABLE_EFFECTS.md) §3.10 |
| B4, bounded fan-out | Effect's `forEach` with `concurrency`; FX4 `map_concurrent` | whether the scope has a limit (BL36): no, FX4's Q6 stands | the same |
| B4, "a cancellation token" | Effect has none; Kotlin's `Job` is one | **D9 of USER_DEFINED_IO_EXECUTORS decided it: abort is the one cancellation.** It stands | the same; D9 |
| B4, "returns after each has run its cleanup" | Effect's `Fiber.interrupt` waits | nothing: abort, then join | the same |
| (not in the issue) retry, schedules | FX2 `Backoff`, `retry`; SILK SK17; CE-1 | nothing | the same |
| (not in the issue) resources, scopes with finalizers | Effect's `Scope`, `acquireRelease` | rejected there as a value: `Drop` is it | COMPOSABLE_EFFECTS §3.6 |
| (not in the issue) pools, caches, batching | FX10 `Batcher`, FX11 `Pool` | each waits for its second user | EFFECT_TS, as candidates |
| B5, virtual time, seeded schedule | EX-3; Effect's `TestClock`; FX3; SILK SK8 | how time moves: by itself by default (FX3's Q4) | [`USER_DEFINED_IO_EXECUTORS`](../backlog/USER_DEFINED_IO_EXECUTORS.md) §11.1 |
| B5, in-memory files, scripted failures | SK8; BLOOD BL11 | nothing | the same |
| B6, property tests | RV-2 `yo test --props`; VERDICTS-128 step 3; BLOOD BL3, BL4; Effect's `Arbitrary` | nothing; shrinking and replay are in the plan | [`AGENT_ONLY_POSITION`](../backlog/AGENT_ONLY_POSITION.md) RV-2 |
| B7, `Soa(T)` | LANGUAGE_FEATURE_CANDIDATES §6 | nothing | the same |

**B4. Adopted, target v0.3.2.** Its users are in the tree: the fan-out of the build runner, the fetches of `yo install`, HTTP clients. To K1's surface it adds **`join_next`**, the wait for any child: `map_concurrent` is built on it, and a scope that lives as long as a view would otherwise
keep every result it ever had. "A view that closes cancels the work its frame started" is a `TaskScope(unit)` in a field of the view: dropping the view drops the scope, which aborts the children. Dropping cannot wait; code that must know that the cleanup is done calls `abort_all` and joins.

**B5. Planned.** EX-3 is in theme 4, which has no release number; the GUI's own loop (A2) is its second use, so the two arguments go together. One step is taken out and adopted now, since it is small and EX-3 cannot be right without it: `Instant.now_on(io)` for a clock read beside a timer (FX3).

**B6. In v0.3.1 already.** The issue's fourth question is answered there: the smallest failing case is appended to a regression file as a Yo test, and a token replays the run.

## B7. Small modules

| Item | Ruling |
| --- | --- |
| MIME lookup | No. A table of other people's data that ages; a package. A server that needs six types writes a `match` |
| `SlotMap` | Not now: no user in the tree. A package can hold it, and a good one may move to std |
| `Soa(T)` | Stays a candidate (LANGUAGE_FEATURE_CANDIDATES §6) |
| Set algebra on maps | No. `HashSet` and `BTreeSet` have it (R), a map's `filter` is `retain`, and a union of maps must say what happens to two values of one key, which is a loop over `entry` |
| A three-state patch | No. It is an enum of three variants in the program that needs it |

## 5. Order

| Id | What | Needs | Size | Release |
| --- | --- | --- | --- | --- |
| **MT** | A2: the main thread, `main_stack_size`, 8 MiB for other threads, the message of an exhausted stack | | M | v0.3.1 |
| **NA** (built) | A1's builtins, `build.target`, the options of `yo test`; the two faults of `add_c_flags` | | M | v0.3.1 |
| **NB** (built, with NA) | A1's API in `std/build`, both manuals | NA in the seed | S | v0.3.2 |
| **CE-1** | B4 | | M | v0.3.2 |
| filler | `display_width`, then `graphemes`; `inflate` and `gunzip`; `Instant.now_on` | | S to M each | any |
| themes | EX-3 (4), SIMD (5), the flags of a dependency (7) | | | none |

MT, NA and NB are of the third rank in the 0.3.x order: proofs and the compiler's speed are staffed first, and an item that is not ready moves on by itself.

## 6. What the maintainer may want to overturn

1. **A2 changes every program**, not only those that ask. Recursion deeper than 64 MiB then needs one line in the root. The other way, opting in to the main thread, is safer for such programs and leaves the default unlike every other language.
2. **No C++ sources**, so a GUI library on Windows writes its DirectWrite part in C or ships an archive.
3. **A program that uses `graphemes` or `display_width` owes Unicode's notice**, as with `to_lowercase` today.

## 7. How to repeat the measurements

```bash
yo compile rec.yo --optimize 0 -o rec; YO_MAIN_STACK_MB=160 ./rec     # A2: the smallest size that does not end with 139
yo compile hello.yo --backend c --emit-c-to h.c                       # then replace the thread in `main` by a direct call
clang g.c -Wl,-stack_size,0x20000000                                  # macOS: pthread_get_stacksize_np and pthread_main_np
yo compile m.yo --cflags "-framework AppKit" && otool -L m            # A1 on macOS
yo test tests/c-callback-const-pointer.test.yo --backend llvm         # A3
```

Read on 2027-01-01: Rust 1.90 (`std/src/sys/…/unix`), Go's `runtime/proc.go`, Zig 0.15.1 (`std/start.zig`, `std/Thread.zig`, `src/link.zig`, `std/Build/Module.zig`), Apple's ld64 (`Options.cpp`), RFC 1951, the notices of RFC 8878 and of the zstd
format document, zlib's licence, the Unicode License v3, and the notices of UAX #11 and #29.
