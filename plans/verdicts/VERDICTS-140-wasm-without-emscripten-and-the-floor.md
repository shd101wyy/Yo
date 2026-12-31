# VERDICTS-140: WebAssembly without Emscripten, and one floor for every target with no operating system

**Changed on 2027-01-01 by [`VERDICTS-141`](VERDICTS-141-no-libc-is-a-target-not-the-default.md): the vendored libm
subset is linked only on a target with no C library, and a hosted target keeps its platform's libm (FS-D5; parts C
and H.1 below say "every target"). Number parsing is written in Yo and not vendored. The two Linux triples without
libc join the floor targets (FS-D3). The text below is the record as adopted.**

**Status: adopted as written on 2027-01-01.** The maintainer asked for the ruling that day ("it will be great if we
can remove emscripten but if we cannot then it's also fine", and "please also mention about freestanding … I think
that will happen anyway in the future so lets plan early"), and adopted it the same day. It was written by the
design adviser. Parts A to H are the ruling, written to be implemented from. Nothing was built with it: the plans
are [`FREESTANDING`](../backlog/FREESTANDING.md) for part H and the third amendment of
[`DIRECT_WASM_BACKEND`](../backlog/DIRECT_WASM_BACKEND.md) for the wasm phases. Registry rows:
`VERDICTS-140.wasm-targets`, `.wasip1-driver`, `.host-boundary`, `.loader`, and `FREESTANDING.FS-D1` to `FS-D5`.
It supersedes `BUNDLED_TOOLCHAIN.BT-D7`.

**M** marks a fact measured on 2027-01-01 on a Linux x86_64 machine (part K has the commands). **R** marks a fact
read that day: from the tree at `e18b3f9174`, from the repositories named, or from the toolchain's own
measurements of that day. **K** marks a fact about Rust, Zig, LLVM or browsers known from their public documents
and not read again that day. *Judgment* marks an assessment. Licence statements are what the texts say, not legal
advice.

## Summary

1. **Emscripten goes.** Two wasm targets stay: `wasm32-wasip1` (hosted, wasi-libc) and the new `wasm32-unknown-unknown`
   (no OS). `wasm32-unknown-emscripten` is deleted once markdown-yo and tetris-yo build without it (target v0.3.2).
2. **The Emscripten fetch (BT-D7, S4) is dropped now.** Nothing of it is built, and the deletion would remove it.
3. **W0 is small (M).** With 12 POSIX calls stubbed and one struct field renamed, Yo's hello and an async program
   built by the bundled `yo-cc` and its wasi-libc run under wasmtime and node, with no Emscripten.
4. **tetris does not need Emscripten (M).** raylib 6.2 compiles unchanged against wasi-libc with its software
   renderer: a tetris-sized frame takes 7.3 ms. Both of raylib's web backends do need Emscripten (R).
5. **The browser has two routes and one loader**: a `wasm32-wasip1` library module over a small preview1 subset in
   JavaScript (early, and the route for C libraries), and `wasm32-unknown-unknown` with no imports by default.
6. **An import is `extern("wasm:<module>", …)`, an export is `export(f)`.** Only numbers and raw pointers cross;
   a string is pointer and length; the module owns the heap. No generated glue and no post-link tool.
7. **A promise completes a Yo future by token** (`yo_complete`), driven by the browser's loop: no Asyncify, no JSPI.
8. **Freestanding is one floor, and `wasm32-unknown-unknown` is its first target.** The root declares
   `global_allocator` (no default) and optionally `global_console` and `global_io`. A panic is recorded, then traps.
9. **One std, refused by reachability**: reaching what a target lacks is a coded diagnostic, never a link error.
10. **Nothing twice, and no toolchain build for wasm.** NO_LIBC's P2, P3 and P8 are the floor. The next toolchain
    build adds builtins for five bare triples and LLVM's ARM and RISC-V targets, which `yo-cc` lacks today (M).
11. **Order:** W0, files, the loader, the example repositories, the deletion; the wasm LLVM flip; the floor and
    `wasm32-unknown-unknown`; `aarch64-unknown-none`; two microcontroller triples. Each gate is one commit.
12. **Proofs:** erasing checks records nothing on a 32-bit target today (R); the floor needs that rule lifted.

## 0. What was measured and read

### 0.1 Measured

Tools: the published toolchain `22.1.8-3` for Linux x86_64 (`yo-cc`, clang 22.1.8), wasmtime 38.0.4, node 24.15.0,
Emscripten 4.0.12, and a compiler built from the v0.2.99 tree with that tree's std. The machine was loaded (load 17), so
times are upper bounds.

| # | Probe | Result |
| --- | --- | --- |
| M1 | C hello with `malloc` and `printf`, `yo-cc clang --target=wasm32-wasip1`, `-O2` | 29,633 bytes, 1.7 s, runs under wasmtime; 8 preview1 imports; exports `memory`, `_start` |
| M2 | Yo hello (`println`, `ArrayList`), C emitted for `wasm32-wasip1`, compiled against the bundled wasi-libc | **14 errors**, all in the POSIX part of the runtime: `termios.h`, `sigaction`, `sigemptyset`, `SIG_DFL`, `SA_RESTART`, `kill`, `mkstemp`, `mkdtemp`. Behind them: `tcgetattr`, `tcsetattr`, the termios flags, `umask`, `chown`, `lchown`, `fchown`, `fchownat`, `dirent.d_reclen` |
| M3 | The same C with those calls stubbed in one header and `d_reclen` patched | links; **runs under wasmtime: `hello 2`**; 46,897 bytes (emcc `-O2`: 33,762); 8 preview1 imports |
| M4 | An async Yo program (two tasks, a 20 ms sleep, `HashMap`, a float in a template) the same way | one more error class: Emscripten names the subscription fields `sub.type` and `sub.u.clock`, wasi-libc names them `sub.u.tag` and `sub.u.u.clock`. With that renamed: **runs under wasmtime and under node's `node:wasi`**; 82,258 bytes (emcc: 68,448); 17 preview1 imports |
| M5 | M4's C through `emcc -sSTANDALONE_WASM` **without** `-sEMULATE_FUNCTION_POINTER_CASTS` | runs. No indirect-call trap in these two programs. The suite is the real test |
| M6 | A C module with no libc for `wasm32-unknown-unknown`: one import by `import_module`, exports by `export_name`, a bump heap over `memory.grow`, `--no-entry --export-memory --stack-first -z stack-size=1048576` | 774 bytes; under node: the import is called, strings cross by pointer and length, memory grows to 43 MB, `__builtin_trap` arrives as `RuntimeError: unreachable` |
| M7 | Same with `-mno-bulk-memory` | `undefined symbol: memcpy`. With LLVM 22's default features a copy is the `memory.copy` instruction and no `memcpy` is needed |
| M8 | Checked 64-bit multiply (`__builtin_mul_overflow`) and `fmod` on `wasm32-unknown-unknown`, `-nostdlib` | `undefined symbol: __multi3` and `fmod`. Naming the wasip1 `libclang_rt.builtins.a` (107,776 bytes) links. `sqrt` and `floor` are instructions |
| M9 | LLVM IR text with no triple line, `"wasm-import-module"`, `"wasm-import-name"` and `"wasm-export-name"` attributes, mixed with C, with and without ThinLTO | links and runs under node (895 and 753 bytes) |
| M10 | A wasip1 **library** module (`-mexec-model=reactor`, three exports, `malloc`, `snprintf`, `clock_gettime`, `printf`) loaded under node by a hand-written preview1 subset of **31 lines**, no `node:wasi` | 29,540 bytes; 5 imports; exports `memory`, `_initialize` and the three; a UTF-8 string goes in and out |
| M11 | `yo-cc clang --print-targets` | X86, AArch64 and WebAssembly only. `thumbv7em-none-eabihf` and `riscv32imac-unknown-none-elf` are refused |
| M12 | A bare `_start` for `x86_64-unknown-none` and `aarch64-unknown-none` | `yo-cc clang -c` then `yo-cc ld.lld` links an ELF (888 and 936 bytes). One command fails for `x86_64-unknown-none`: clang's driver starts `gcc` to link. 128-bit division needs `__udivti3`, which no bundled archive has for these triples. Not run: no qemu on the box |
| M13 | raylib 6.2 (`rcore`, `rshapes`, `rtextures`, `rtext`), `-DPLATFORM_MEMORY -DGRAPHICS_API_OPENGL_SOFTWARE`, against the bundled wasi-libc, with one stub header for `termios.h` and no source change | compiles in 20 s at `-O1`; a program that draws a rectangle, a line and text links to 208 KB and runs under wasmtime; the pixels are there (read back flipped and BGR by `LoadImageFromScreen`) |
| M14 | 300 frames of a tetris-sized scene, 800×450, that way | **7.32 ms a frame** under wasmtime, `-O1` |
| M15 | `typeof WebAssembly.Suspending` in node 24.15 | `undefined`; a function only with `--experimental-wasm-jspi` |

### 0.2 Read

| # | Source | Fact |
| --- | --- | --- |
| R1 | the toolchain's measurements | wasi-libc of wasi-sdk-34, the wasm32 builtins and `wasm-ld` are in all six host archives. Missing: builtins for `wasm32-unknown-unknown`, a `wasm32-wasip1-threads` sysroot, a C++ library, a mimalloc object for wasm. An archive change is a new toolchain id for six hosts. S4 is on hold and nothing of it exists |
| R2 | `src/codegen/async/runtime-io-wasm.yo` | The sync helpers are written against Emscripten's POSIX. Under `__YO_WASI_STANDALONE` the descriptor operations call preview1 and every path operation is `-ENOSYS`, because Emscripten leaves unmapped libc calls as `env::__syscall_*` imports |
| R3 | `plans/reference/WASM_SUPPORT.md`, the tests | 110 test files carry `SkipWasm32Wasi`, 63 carry `SkipWasm32Emscripten` (counted). By the plan's list, 21 of the WASI skips are file-system files skipped for R2's reason. Threads, `Arc` and the sync tests run on wasm only through Emscripten's pthreads |
| R4 | `.github/workflows/test.yml`, `native.yml` | Three Emscripten jobs (two suite shards with a 90-minute history, one build smoke), and the two WASI shards install emsdk 6.0.6 only to get a compiler |
| R5 | `src/verifier/driver.yo:1413` | `record_elidable_guard_sites` returns 0 unless the pointer width is 64 ("rule 4, conservative until the wasm32 twin case is validated") |
| R6 | `std/fmt/display.yo` | Numbers are still formatted by libc's `snprintf`. 45 of std's 192 non-test files import `std/libc` |
| R7 | markdown-yo `build.yo`, `src/wasm-api.yo` | Two Emscripten steps. The API is already pointer and length with `malloc`, `free` and an empty `main`; the Emscripten part is the flags (`-sMODULARIZE`, `-sEXPORTED_FUNCTIONS`, …) and the glue |
| R8 | tetris-yo `build.yo`, its workflow, `src/main.yo` | raylib 5.5 is built in CI with `emcmake` (emsdk 3.1.64) and linked with `-sUSE_GLFW=3 -sASYNCIFY`. The game calls 13 raylib functions: rectangles, lines, text, keys, a random number, and one `while(!WindowShouldClose())` loop |
| R9 | raylib `master` and 6.2, `src/platforms/` (zlib licence) | Ten backends. The two for the web, `rcore_web.c` and `rcore_web_emscripten.c`, include `emscripten/html5.h` (91 and 75 Emscripten calls). `rcore_memory.c` ("No OS", software renderer `rlsw`, no input) and `rcore_template.c` need none |
| R10 | Blood (`anomalyco/blood`, branch `dev`, MIT; read, nothing copied) | Targets `wasm32-unknown-unknown` (tested in CI) and `wasm32-wasip1` ("no syscalls linked", stdio only). Needs a system clang and `wasm-ld`. Its freestanding runtime is LLVM IR text: an allocator over `memory.grow` from `__heap_base`, exports `blood_alloc` and `blood_free`, a last-trap record the host reads, a latch that retires an instance after a trap. Imports are `extern service` plus `--allow-undefined` and an allow list. Slices cross as pointer and length. Its browser host instantiates with **no imports** and asserts it; the module writes frames into memory and JavaScript reads them. Links with a 1 MiB stack and `--stack-first`, after a 64 KiB default had trapped |
| R11 | `plans/backlog/USER_DEFINED_IO_EXECUTORS.md` §16 | `global_io :: <value>` in the root is designed (GI, target v0.3.3): on a target with no native runtime it is how an entry point gets an `Io`, and E0970 is the error without it |
| R12 | `plans/reference/FIXED_REGION_ALLOCATOR.md` §6, `std/heap/tlsf.yo` | `heap.Tlsf` over a static region links no libc. The plan lists the seven items of "the embedded road" |

### 0.3 Known, not read again (K)

- **Rust.** `wasm32-unknown-unknown` has a `std` that compiles and fails when called (files, time, threads). That
  is the lesson: a missing thing must be refused at compile time. `wasm32v1-none` has `core` and `alloc` only.
  Bare triples (`x86_64-unknown-none`, `aarch64-unknown-none`, `thumbv7em-none-eabihf`,
  `riscv32imac-unknown-none-elf`) have no `std`, no default allocator and need a `#[panic_handler]`. A target
  without compare-and-swap has no `Arc`. Its wasm C ABI differed from clang's for years and had to be changed.
- **wasm-bindgen.** A post-link tool rewrites the module and generates JavaScript for each one. The tool and the
  library must be the same version, and a mismatch stops the build. It keeps a table of JS objects inside the glue.
  A promise is awaited by a callback into an exported closure, driven by the browser's loop.
- **Zig.** `wasm32-freestanding` and `wasm32-wasi`. One std; a use of something the target lacks is a compile
  error from inside std, found lazily. `extern "module" fn` names the import module. The root file overrides the
  panic function and supplies the OS layer. compiler-rt is built from source for each target on first use.
- **LLVM.** wasm-ld's default stack is 64 KiB. A wasm import needs a module name; an undefined symbol is a link
  error unless `--allow-undefined`. JSPI is not in every browser.

## A. The targets

**Decision.** Yo has two wasm targets. A third is deleted (part E).

| Triple | What it is | C library | Runs under |
| --- | --- | --- | --- |
| `wasm32-wasip1` | hosted wasm: a program with `main`, or a library module (`build.shared_library`) | wasi-libc, from the bundled toolchain | wasmtime; node; a browser, through the loader's preview1 subset |
| `wasm32-unknown-unknown` | wasm with no OS: the first floor target (part H) | none | node and browsers through the loader; any engine when the module has no imports |
| `wasm32-unknown-emscripten` | **deleted** at E1 | | |

Both spellings are Rust's, so `TARGET_TRIPLES.rust-triple` holds. `parse_target` gains
`wasm32-unknown-unknown` (vendor `unknown`, OS `unknown`, no env). Its cfg name is `none`, the one name of
every floor target; Rust says `unknown` for this one, and Yo's cfg names already differ from the triple's words.

**What each promises.** The std column for `wasm32-unknown-unknown` is what I expect; the generated table of part H
decides it.

| | `wasm32-wasip1` | `wasm32-unknown-unknown` |
| --- | --- | --- |
| std | everything that does not need sockets, processes, signals, a terminal, threads, file watching or `mmap` | the floor: prelude, collections, strings, formatting, encoding, hash, regex, math, heap, paths as text, `Duration`, a seeded `Rng`, `RefCell` and cells, `std/spec`, tasks with a declared `global_io` |
| Files | yes, in the directories the engine grants (after W0b). In a browser: only descriptors 0 to 2 | no |
| Clock | yes | not ambient. `std/wasm/host` gives one, as an import the loader serves |
| Random | yes (`random_get`) | the same: `std/wasm/host` |
| Threads | no. `std/thread` is refused at compile time (part H), not at link time | no |
| Async | yes: tasks, timers by `poll_oneoff`. On a browser's main thread a blocking sleep is an error from the loader; in a worker it waits | after GI: `global_io :: JsLoop` (part B). Before that, E0970 |
| Panic | the message on descriptor 2, then a trap, as today | the message is recorded, and written if the root declares `global_console`; then a trap. The loader turns it into a JavaScript `Error` with the message and marks the instance dead |
| Exit | `proc_exit` | none. `std/process`'s `exit` is refused |
| Heap | wasi-libc's `malloc` unless the root declares another | **the root must declare `global_allocator`** |
| Stack | 1 MiB, `--stack-first` | the same |
| `usize` | 32 bits | 32 bits |

**Features.** LLVM's default set for wasm32 and nothing else: bulk memory is in it (M7). No threads, no
exception handling, no SIMD unless a build step passes `-msimd128`. No WasmGC, no `wasm64` (D2 stands).

**Reasons.**

- `wasm32-wasip1` is already the name of "wasm with a C library". With wasi-libc under it, it is also the only
  honest home for a C library in the browser (raylib, M13). So it must be loadable in a browser.
- `wasm32-unknown-unknown` has to promise nothing. Then it is the same thing as a microcontroller with a
  different page source, and one floor serves both (part H). If it promised a console and a clock, it would be a
  third kind of target.
- Q3 of DIRECT_WASM_BACKEND is answered: yes, a second triple, and the loader serves `wasm32-wasip1` too.

**Rejected.**

- *A triple of our own for "the browser".* TARGET_TRIPLES forbids it, and Rust has none to copy.
- *Only `wasm32-wasip1`, with a shim.* A module would always carry wasi-libc and always have imports. Blood's and
  Rust's zero-import module is worth having: it loads in any host with one line.
- *Only `wasm32-unknown-unknown`.* No C library could ever be linked, so Emscripten would have to stay.
- *`wasm32-wasip2` now.* The component model is a second ABI and a second tool. Later, on a need.
- *`wasm32-wasip1-threads` now.* No sysroot in the toolchain (R1), no user. Deleting Emscripten ends thread tests
  on wasm (R3). That is accepted and said in the release notes.

**What would change my mind.** A user who needs threads in wasm: then `wasm32-wasip1-threads` gets a sysroot in
the next toolchain build. A measured case where the wasip1 route's size hurts and the program cannot move to the
floor: then wasi-libc's `printf` family is the first thing to look at, after P3.

## B. The host interface of the browser

### B.1 Imports and exports

**An import** is a new `extern` form. The string names the wasm import module:

```yo ignore
{ fill_rect } :: extern(
  "wasm:app",
  fill_rect : (fn(x : i32, y : i32, w : i32, h : i32, rgba : u32) -> unit)
);
// a call is unsafe(...), as a call of an extern("c") function is
```

- Lowering: C prints `__attribute__((import_module("app"), import_name("fill_rect")))` (M6); the LLVM printer
  writes the two attributes (M9). The link never passes `--allow-undefined`: a misspelt C symbol stays a link
  error and cannot become an import.
- It is legal on both wasm targets. On any other target it is a coded error.
- The module name `yo` belongs to std. A program that declares `extern("wasm:yo", …)` is refused.

**An export** is `export(f)` in the root module, as today. On wasm it becomes a wasm export of the same name. The
link passes one `--export=<name>` for each. Nothing else is exported but `memory` and the target's own fixed
names: the entry, and on the floor `yo_abi` and the panic record (B.4).

**What crosses.** In an `extern("wasm:…")` signature, and in an `export`ed function of a
`wasm32-unknown-unknown` build: integers, floats, `bool`, raw pointers, `?*T`, and `unit` as a result. Any other
type is a coded error that names the parameter. On `wasm32-wasip1` an `export` keeps the C ABI, because C code in
the same module may call it.

This is Q2 and D6 of DIRECT_WASM_BACKEND, decided as that study recommended.

### B.2 Strings, lists and memory

The rules of `docs/en-US/WASM.md` stay. They are already what markdown-yo does (R7).

- A string or a list crosses as a pointer and a byte length. UTF-8 is encoded and decoded in JavaScript.
- **The module owns the heap.** JavaScript allocates and frees only through two functions that std provides and
  the root exports by name:

  ```yo ignore
  { yo_alloc, yo_free } :: import("std/wasm/abi");
  export(yo_alloc, yo_free, render);
  ```

  `yo_alloc(size : usize) -> ?*u8` returns `.None` (0) on failure. `yo_free(ptr : ?*u8)` accepts 0. They go
  through the global allocator. The names are fixed so that the loader's helpers find them; a module that does not
  export them has no string helpers, and the loader says so.
- An input buffer belongs to the caller. A returned block belongs to the caller, who frees it with `yo_free`. A
  length comes back through an out-parameter.
- JavaScript reads its views of memory again after every call: growth replaces the buffer.

### B.3 How async waits for a promise

The browser's event loop is the only loop. A wasm call cannot block it. So:

1. An import that starts work takes a `token : u32`. std hands out the token for one pending future.
2. JavaScript starts the promise and returns at once.
3. When the promise settles, the loader calls the export `yo_complete(token, status, a, b)`. `status` 0 is
   success. `a` and `b` carry a number, or a pointer and a length of a block JavaScript made with `yo_alloc`; the
   Yo side then owns that block.
4. `yo_complete` marks the future ready and runs every task that can run. Then it returns to JavaScript.

A timer is the same: `yo.timer_set(token, ms)` and `yo.timer_clear(token)`.

- The executor is `JsLoop` in `std/wasm/host`, chosen by `global_io :: JsLoop;` in the root (R11). It is written
  in Yo over `std/async/executor`. So it waits for GI. Before GI the target has no `Io`, which is E0970.
- `main` returning does not end the instance. Spawned tasks go on when the host calls back.
- **A wait in a synchronous context that only the host can end is a panic** with a message that says so. A wait
  that finishes without the host (a task that only yields) works. This answers
  `issues/questions/2026-12-17-should-a-blocking-await-that-nothing-can-complete-stop-with-a-panic.md` for this
  target: yes.
- No Asyncify: it is Binaryen's and Emscripten's. No JSPI in the first version: it is not everywhere (K), and node
  24 needs a flag (M15). It can become a loader option later, and nothing above changes then.

### B.4 The loader

One ES module with no dependency, at most about 400 lines, with a `.d.ts`. It is our own code, under Yo's licence
(Apache-2.0 with the LLVM exception), with a short header so that a package that copies it keeps the notice.

| It contains | For |
| --- | --- |
| `instantiate(source, options)`: bytes, a `Response` or a URL; `options.imports` are the program's own modules | both targets |
| A preview1 subset: arguments, environment, `clock_time_get`, `random_get`, `fd_write` for 1 and 2 (line by line to `console.log` and `console.error`, or to a callback), `fd_read` for 0 (end of input), `fd_close`, `fd_seek`, `fd_fdstat_get`, `fd_prestat_get` (no directory), `proc_exit`, `poll_oneoff` for a clock (waits in a worker, an error on the main thread) | `wasm32-wasip1`. M10 did a library module with 31 lines |
| The module `yo`: `write`, `clock_ns`, `random_fill`, `timer_set`, `timer_clear` | `wasm32-unknown-unknown`, each imported only when the program uses it |
| A refusal before instantiation, naming every import it cannot serve ("this module needs `path_open`: no files in a browser") | both |
| The start: `_initialize` or `_start`, or `yo_start` | both |
| Helpers: bytes in, string in, string out, free, fresh views | both, when `yo_alloc` and `yo_free` are exported |
| Panics: any exception that leaves an export marks the instance dead, and later calls are refused. On the floor the message is read from the panic record (the exports `yo_panic_ptr` and `yo_panic_len`) | both |

It contains no DOM, no `fetch`, no file system and no table of JavaScript objects. Those are the program's own
imports, and the embedder's JavaScript keeps its own handles as integers.

**Version.** A `wasm32-unknown-unknown` module exports the global `yo_abi`, an integer that starts at 1 and
changes only when the `yo` imports or the `yo_*` exports change in a way an older loader cannot serve. The loader
checks it and names both numbers. A wasip1 module is checked by its import names.

**Shipping.** The loader is in Yo's own download. A build step that sets `loader : true` gets `yo-loader.mjs` and
`yo-loader.d.ts` written beside its `.wasm`. A package publishes that copy. There is no npm package of ours to
keep in step, and no second tool: the compiler that made the module wrote the loader. (`loader` is a new build
field: the builtin first, the `std/build.yo` wrapper when the seed has it.)

**Reasons.** Every item above is a lesson of wasm-bindgen turned round (K): no post-link tool, no generated
JavaScript for each module, no version lock between two things a user installs, no hidden object table. Blood
shows the other end works: a module with no imports and a host that reads memory (R10).

**Rejected.** Slices that cross as two parameters by themselves, as Blood does: it is an ABI rule the source does
not show, and "explicit over implicit" says the signature is what crosses. Automatic export of `yo_alloc`: the
same reason. `externref` handles: later, when a program shows the integer table is not enough.

**What would change my mind.** A program whose boundary is mostly strings and whose author finds the pointer
pairs unbearable: then a derive-like generator of wrappers, written in Yo and run at build time, not a post-link
tool.

## C. libc, the allocator, formatting and libm

| | `wasm32-wasip1` | `wasm32-unknown-unknown` |
| --- | --- | --- |
| C library | **wasi-libc**, static, from the bundle. It stays: it is this platform's libc (NO_LIBC D8) | **none**, ever |
| Runtime | the C templates, ported off Emscripten's POSIX (W0) | the C unit made libc-free (F1), and std's executor in Yo for tasks |
| Default heap | wasi-libc's `malloc` (`System`) | none: the root declares one |
| Heaps offered | `System`, `Tlsf`, `Bump`, `Debug`. mimalloc stays E0965 | `WasmHeap` (TLSF that grows by `memory.grow`, new, in Yo), `Tlsf` and `Bump` over a static region, `NoHeap` |
| `memcpy` family | wasi-libc | the `memory.copy` and `memory.fill` instructions (M7) |
| 64-bit and 128-bit helpers | compiler-rt builtins, in the bundle | compiler-rt builtins. Until the next toolchain build the driver names the wasip1 archive, which links (M8) |
| Number formatting and parsing | Yo, after P3. Until then `snprintf` | Yo, after P3. The target waits for P3 |
| libm | the vendored musl subset in C, after P8 (NO_LIBC D5). Until then wasi-libc's | the same subset. `sqrt`, `floor`, `ceil`, `trunc`, `abs`, `min`, `max`, `copysign` are instructions |

**Order.** (1) wasi-libc for wasip1, now. (2) P2, P3 and P8 of NO_LIBC, which are the floor. (3) The floor target.
There is never a libc of Yo's own.

**DIRECT_WASM's Q1 is answered: the libm subset is C.** The reason to port it to Yo was a backend that could not
take C. clang takes it for every target. One implementation, the same results on every platform. A Yo port is
worth asking again only when the prover wants to reason about it.

**W1 of DIRECT_WASM is void as written.** A wasm runtime in Yo over preview1 has no reader: wasip1 keeps the C
runtime over wasi-libc, and the floor has no preview1. What is left of W1 is P2, P3, P8 and EX-3.

**Sizes.** The wasi-libc build of hello is 46.9 KB against Emscripten's 33.8 KB (M3). I judge most of the
difference to be wasi-libc's `printf` family, which P3 removes from std's path. It is measured again at W0 and
after P3, and no gate depends on it.

**Licences.** wasi-libc (Apache-2.0 with the LLVM exception, MIT and BSD parts) is already in the bundle with
its notices (R1). A wasip1 program carries its code, as a musl program carries musl's; the manual says so for
musl and must say it for wasi-libc. compiler-rt is Apache-2.0 with the LLVM exception. musl's libm is MIT, with
Sun and FreeBSD notices on some files that stay on them. Ryu, which P3 ports, is Apache-2.0 or Boost-1.0; the
port keeps the notice.

## D. `yo build`, `yo test`, CI and the toolchain

### D.1 The driver

- `--target wasm32-wasip1` builds with the bundled toolchain (BT-D1), like every bundled target.
- `--cc emcc` with `wasm32-wasip1` is a coded error. Emscripten's WASI headers and wasi-libc's differ (M4), and
  one dialect is enough.
- The link line is Yo's: `--stack-first`, `-z stack-size=1048576`, `--export-memory` for a library, one
  `--export` per exported name. For `wasm32-unknown-unknown`: `-nostdlib`, `--no-entry`, the builtins archive by
  path.
- **A library module is `build.shared_library`.** On wasip1 it is a reactor (`_initialize`, no `_start`). A root
  with `main` built as an executable is a command (`_start`). No new step kind.
- The output of a wasm step is always `<name>.wasm`. An `-o` with another extension is an error (this closes
  `issues/a-wasip1-build-with-an-unrecognized-output-extension-writes-javascript.md`).
- No `wasm-opt` by default and no `auto`: a build must not differ by what is installed (LB-D9). A flag may name
  it later.
- D1 of DIRECT_WASM (`--backend wasm`) is void. The backends are `c` and `llvm`.

### D.2 Tests

| Target | Engine | Notes |
| --- | --- | --- |
| `wasm32-wasip1` | **wasmtime**, pinned in CI as today | the runner grants the test's directories, as today |
| `wasm32-unknown-unknown` | **node** with the shipped loader | the generated test root declares the heap and the console; a file that reaches something the floor lacks is skipped with the capability as the reason, from the generated table. No new pragma |
| a library module and the loader | node | strings in and out, a missing import, a trap, the dead flag, the ABI number |
| a real browser | one headless Chromium run in **markdown-yo's** CI, on its demo page | not in Yo's battery |

A missing engine is a coded error that names it. No bundle removes this need: wasm does not run without an
engine.

*Judgment:* node covers the loader. It has the same `WebAssembly`, `TextDecoder`, `crypto` and `performance` as
a browser. A browser-only fault would change this.

### D.3 CI

- W0: the two WASI shards lose "Setup Emscripten" and build with the bundled toolchain.
- E1: `test-wasm32_emscripten` (two shards), its build smoke, and the Emscripten half of `wasm-lowered` are
  deleted, with their entries in `merge-gate` and `native-gate`.
- W4b: one shard runs the floor subset under node.
- F5 and F6: one job each with `qemu-system-*` from the runner's package manager.

### D.4 What the toolchain carries

**No wasm phase needs a new toolchain build.** wasi-libc, the wasm32 builtins and `wasm-ld` are in all six
archives (R1), and the wasip1 builtins serve `wasm32-unknown-unknown` when named by path (M8).

**The next build, whenever it is made for its own reasons, carries this as well:**

| Item | Why |
| --- | --- |
| `lib/clang/<v>/lib/wasm32-unknown-unknown/libclang_rt.builtins.a` | its own directory, so the driver names no other target's file |
| compiler-rt builtins for `aarch64-unknown-none` and `x86_64-unknown-none` | M12: 128-bit helpers are missing; the Linux archives are not safe to borrow (they hold Linux-only parts) |
| LLVM's **ARM** and **RISC-V** targets in `yo-cc` | M11: absent. Without them no microcontroller triple can ever be served, and adding them later is another id for six hosts |
| compiler-rt builtins for `thumbv7em-none-eabihf` and `riscv32imac-unknown-none-elf` | soft `f64`, 64-bit division |
| nothing else | no libc for a bare target; no `wasm32-wasip1-threads` sysroot; no C++ library; no mimalloc for wasm; no Binaryen; no wasm engine |

*Judgment:* the two LLVM targets add about 3 MB to a packed archive of 30 MB. It is not measured. The toolchain
job measures it first; above 5 MB packed for each host I would leave them out and wait for a user.

**The wasm part of the toolchain gate (G-T step 5).** On the clean machine, with no `emcc` and no system clang:

1. A C program with a file, a clock, the heap and `sqrt` for `wasm32-wasip1`, run under wasmtime.
2. `yo compile` of a hello and of an async program for `wasm32-wasip1`, run under wasmtime.
3. A `shared_library` module loaded by the shipped loader under node, a string in and out.
4. From W4b: a `wasm32-unknown-unknown` module with a checked 64-bit multiply, loaded under node, with the
   assertion that it has no imports. It proves the builtins link.
5. From the wasm flip: IR text and C mixed in one wasm link, with ThinLTO (M9).

The suite legs stay in `test.yml`.

## E. Emscripten

**Decision: it goes, in three steps.**

| Step | When | What |
| --- | --- | --- |
| E0 | with this ruling | **The fetch is dropped.** BT-D7 is superseded and S4 keeps only its cross matrix. Nothing of it exists (R1). Fetching 264 to 709 MB from another party's servers for one target with one user is the wrong trade, and that server has already failed a CI run (R4) |
| W0 | target v0.3.1 | `wasm32-wasip1` leaves it. From then on `wasm32-unknown-emscripten` is the one target the bundle does not serve: it needs an `emcc` on `PATH`, as an `-msvc` triple needs the machine's Visual Studio (BT-D5 is the precedent). A missing `emcc` is an error that names emsdk |
| E1 | the release after both example repositories have moved; target v0.3.2 | **The target is deleted**: the triple, `--cc emcc`, `Platform.Emscripten`, `Pragma.SkipWasm32Emscripten`, the Emscripten branch of `runtime-io-wasm.yo` (141 lines in 19 files of `src/` name Emscripten), three CI jobs |

**Why it can go.** Emscripten did three things for Yo. A compiler for wasm: the bundle is one. A libc: wasi-libc is
one (M3, M4). JavaScript libraries for C code (GLFW, WebGL, audio, Asyncify): only raylib used them, and tetris
does not need them (M13, M14).

**tetris-yo.** No raylib backend builds for the web without Emscripten today (R9). What it takes, all in the two
example repositories:

1. raylib-yo moves to raylib 6.2 and builds raylib from source for `wasm32-wasip1` with `PLATFORM_MEMORY` and the
   software renderer. M13 did four modules with no source change.
2. A platform file of our own, about 300 lines of C made from `rcore_template.c`: no `termios`, keys from an
   array that JavaScript writes, time from `clock_gettime`, no frame wait. raylib's licence is zlib: an altered
   file is marked as altered and keeps its notice.
3. tetris-yo's loop becomes `init` and `frame`. The native `main` calls `frame` in a loop. The web build exports
   both, and JavaScript calls `frame` from `requestAnimationFrame`. This removes Asyncify.
4. About 80 lines of JavaScript: `putImageData` of the frame buffer on a canvas, key events into the array.

*Judgment:* M, 4 to 7 days. The risk is frame time; 7.3 ms was measured for this scene under wasmtime at `-O1`,
and the budget is 16.7 ms.

**If it fails** (a frame over 16 ms on the tetris page, or raylib drops the memory platform): E1 does not happen.
The target stays as "bring your own `emcc`", never fetched, with one build smoke and no suite shards, and the
question is asked again at raylib's next release. The maintainer said that outcome is fine.

**What is lost at E1.** Threads on wasm, which only Emscripten's pthreads gave (R3). WebGL through C. C++
libraries in the browser. A user who needs one of these changes my mind about E1's date, not about E0.

**D15 of DIRECT_WASM is answered** by this part.

**Rejected.** Building S4 as planned: 3 to 5 days for something E1 deletes. A WebGL2 host of our own for raylib's
GL backend: about 150 GL functions with object tables in JavaScript, which is Emscripten's `libwebgl.js` written
again (L); worth it only for a GPU user, who does not exist.

## F. Breaking changes

| At | Change | For the user |
| --- | --- | --- |
| W0 | `wasm32-wasip1` is built by the bundled toolchain | nothing to do. `--cc emcc` with this target: a coded error, "emcc builds only wasm32-unknown-emscripten" |
| W0 | an Emscripten flag (`-s<NAME>…`) in `add_c_flags` of a wasip1 step | a coded error that names the flag. No `yo fix`: the flags are the user's |
| W0 | the output of a wasm step is `.wasm` | an `-o` with another extension is a coded error |
| W0 | an indirect call whose type differs traps (no cast emulation) | none expected: each one is a codegen bug fixed before W0's gate (D9) |
| W0b | a path operation on wasip1 reaches the host and no longer returns `ENOSYS` | a behaviour change, in the notes |
| P3 | numbers print in the shortest form that reads back, not `%g` | goldens change; a bullet, as NO_LIBC already plans |
| E1 | `wasm32-unknown-emscripten` and `CompilationTarget.Wasm32_Unknown_Emscripten` | a target error that names `wasm32-wasip1`, `wasm32-unknown-unknown` and the section of `WASM.md` (a retired spelling is an error, TARGET_TRIPLES). No rewrite: the flags and the glue do not carry over |
| E1 | `--cc emcc` | a coded error |
| E1 | `Platform.Emscripten` | an unbound name, with a note in its diagnostic |
| E1 | `pragma(Pragma.SkipWasm32Emscripten);` | **`yo fix` deletes the line.** It is mechanical and safe |
| W4b | `extern("wasm:…")` on a target that is not wasm; an aggregate at the boundary; `extern("wasm:yo", …)` outside std | coded errors. New surface, so nothing breaks |
| W4b | a floor target with no `global_allocator` in the root | a coded error that names `WasmHeap`, `Tlsf` and `NoHeap` |
| F3 | a reached thing the target lacks | one coded error for each capability (part H). On wasip1 this replaces the link error of `std/thread` |

Each code gets its number when it is built. Each row is a bullet under `### Breaking changes` and a row of
`DECISIONS.tsv` in the PR that lands it.

## G. Phases, gates, sizes and releases

Every gate is one commit with every listed check green. Sizes are judgment. A release is a target, not a date;
a phase lands in the first release that has it. Proof work and compile time come first: this work runs beside them.

| Id | What | Needs | Gate | Size | Release |
| --- | --- | --- | --- | --- | --- |
| **E0**, **done** | BT-D7 superseded, S4 reduced, roadmap and plans edited | this ruling | `check-decisions.sh` | hours | with this file |
| **W0** | wasip1 on `yo-cc` and wasi-libc, C backend: the 12 POSIX gaps and the field names (M2, M4), the link line, the driver rules of D.1, the function-pointer audit, CI off emsdk | | both WASI shards green with no emsdk step; CLI cases for the default compiler, `--cc emcc`, the extension; G-T's wasm items 1 and 2 | S to M, 3 to 5 days | v0.3.1; earlier if a lane is free, since nothing ties it to v0.3.0 |
| **W0b** | files through wasi-libc's preopens; the path `ENOSYS` branch deleted; the skip list made again | W0 | each un-skipped file green under wasmtime; the tables of WASM_SUPPORT made from the pragmas | S, 2 to 3 days | v0.3.1 |
| **W4a** | the loader; `shared_library` on wasm; `std/wasm/abi`; `WASM.md` and `INSTALL.md` in both languages | W0 | a CLI case: a library module has `_initialize` and exactly the root's exports; the loader's tests under node; the manual's examples run; G-T's item 3 | M, 4 to 6 days | v0.3.1 or v0.3.2 |
| **X1** | markdown-yo's npm package and demo; raylib-yo and tetris-yo (part E) | W4a released | each repository's CI green with no emsdk; Chromium loads the demo | M, 4 to 7 days | no Yo release |
| **E1** | the Emscripten target deleted | X1, or part E's fallback | develop's battery green with the target and its three jobs gone; a CLI case for the retired triple; `yo fix` deletes the pragma | S to M, 2 to 3 days | the release after X1; target v0.3.2 |
| **WL** | wasip1's default backend is LLVM | W0; LLVM the default on native | G-L of LLVM_BACKEND §7.2 with wasmtime, for one triple | M | after v0.3.0; target v0.3.3 |
| **F1** | the runtime's C unit links no libc when the target has none: gated headers, one panic sink with the record, a single-thread define (NO_LIBC P0's gating and P2) | | the trap corpus prints the same bytes on hosted targets; an internal test compiles the unit with `-ffreestanding -nostdlib` for wasm32 and links a program with no imports | M | v0.3.3 |
| **F2** | formatting and parsing in Yo (P3); the libm subset (P8) | | P3's and P8's own gates in NO_LIBC | M to L, and M | v0.3.3 to v0.3.4 |
| **F3** | the refusal by reachability; the generated table of std per target; `check-std-targets.sh` reads it | F1 | the table is made and compared in `tree-hygiene`; one CLI case for each capability | M | v0.3.4 |
| **F4** | the heap on the floor: the required declaration, `NoHeap`, `WasmHeap` (the `memory.grow` builtin first, by the seed rule) | F1 | the TLSF tests on wasm32; CLI cases | S to M | v0.3.4 |
| **W4b** | `wasm32-unknown-unknown`: the triple, `extern("wasm:…")`, `yo_start`, `global_console`, `std/wasm/host`, the loader's `yo` module and `yo_abi`, the node runner | WL, F1 to F4 | the floor subset of the suite green under node on the LLVM backend; a zero-import assertion; markdown-yo's module built for it with no imports; G-T's item 4 | M | v0.3.4 or v0.3.5 |
| **FA** | tasks on the floor: `JsLoop`, tokens, `yo_complete` | GI (EX-3), W4b | a timer, two tasks and a host promise under node; the panic of B.3 | M | after GI |
| **FP** | check erasure on 32-bit: rule 4 lifted | KE | a twin run of the wasip1 leg, with and without erasure, same output | S to M | with step KE |
| **F5** | `aarch64-unknown-none` | W4b; a toolchain with its builtins | part H.6 | M to L | the first release after that toolchain |
| **F6** | `thumbv7em-none-eabihf`, `riscv32imac-unknown-none-elf` | F5; a toolchain with ARM and RISC-V | part H.6 | M each | after F5 |

**What is not done twice.**

| Work | Done once, as | Was also planned as |
| --- | --- | --- |
| the panic sink and the gated headers | F1 | NO_LIBC P0 (part) and P2; FIXED_REGION §6 items 2 and 6; DIRECT_WASM W1 |
| formatting in Yo | F2 | NO_LIBC P3; DIRECT_WASM W1 |
| libm | F2 | NO_LIBC P8; DIRECT_WASM Q1 |
| a runtime with no POSIX on wasm | W0 | DIRECT_WASM W0; BT-D7's second sentence |
| the executor in Yo | EX-3 and GI | DIRECT_WASM W1's `IoVTable` in Yo |
| typed indirect calls | W0's audit | DIRECT_WASM D9; it fixes native C too |
| a browser host | W4a and W4b | DIRECT_WASM W4 |
| *not done at all* | | S4's fetch; W1 as written; W3 and W5 (an encoder of Yo's own stays under "Research") |

## H. Freestanding: one floor

### H.1 The seam

A floor target supplies **nothing**. What a program has there, it declares in its root module.

| Piece | Who supplies it | How |
| --- | --- | --- |
| Memory for the heap | the root | `global_allocator :: <value>;`, **required, no default**. `WasmHeap` asks the engine for pages. `Tlsf` and `Bump` take a static region of the root. `NoHeap` fails every allocation, for a program that has none |
| Panic sink | Yo, always | the message's pointer and length go into a record at a fixed symbol, then a trap instruction. It needs nothing, so it works in an interrupt handler and before anything is set up |
| Console | the root, optional | `global_console :: <value>;` of a type that implements a small `Console` trait (write bytes to out or to err). With it `print` and `println` work and a panic is written. Without it they are refused at compile time |
| Tasks | the root, optional | `global_io :: <value>;` (GI). Without it, E0970 |
| Clock, random numbers | nobody | not ambient on the floor. They are values a program passes, or explicit imports (`std/wasm/host`) |
| Entry | Yo | one C symbol `yo_start`: it runs the module initializers, then `main` if the root has one. On wasm the loader calls it. On an ELF target the board's reset code calls it after it has set the stack |
| Stack | the link | 1 MiB on wasm. On ELF targets the linker script's |

**Why no default heap, and a default panic.** No heap is right everywhere: the size of a region and the source
of pages are the program's to say. A trap is right everywhere, and a program that a model wrote without thinking
of a failed check still needs one. A root may later override the end of a panic (`global_panic`, to reset a
board); it is not in the first version because nothing needs it yet.

**Why the console is declared and the clock is not.** `CAPABILITIES.md` makes printing ambient because every
process has a descriptor. A machine with no OS has none. A declared sink keeps `println` in portable code with
one line in the root. A clock has no such single use: a timer driver is a value.

**What Yo supplies above the seam.**

| Piece | Written in | From |
| --- | --- | --- |
| the allocators | Yo | `std/heap` (R12); `WasmHeap` is new |
| collections, strings, formatting, parsing, encoding, hashing, regex | Yo | std, after P3 for numbers |
| the executor and tasks | Yo | `std/async/executor` (EX-3) |
| the panic record, the checks' glue, `yo_start` | C, in the runtime's unit, libc-free (F1) | Yo's runtime templates |
| `memcpy`, `memmove`, `memset`, `memcmp` | wasm: instructions. Elsewhere: a few lines of C in the runtime's unit | Yo's; compiler-rt has none |
| libm | C | the vendored musl subset (P8), MIT |
| 64-bit and 128-bit arithmetic, soft floats, `__aeabi_*` | C and assembly | **LLVM's compiler-rt builtins**, built for each floor triple in the toolchain |
| instruction selection, the linker | | LLVM: clang and lld in `yo-cc` |

### H.2 The targets

| Triple | Promise | Tested by | Needs first |
| --- | --- | --- | --- |
| `wasm32-unknown-unknown` | **first**, at W4b | node, in CI | nothing new in the toolchain |
| `aarch64-unknown-none` | second, at F5 | `qemu-system-aarch64 -M virt`: a UART at a fixed address, exit by semihosting | builtins in the toolchain; the driver links with `ld.lld` itself |
| `thumbv7em-none-eabihf` | third, at F6 | `qemu-system-arm -M mps2-an386` (Cortex-M4) | LLVM's ARM target and builtins in the toolchain |
| `riscv32imac-unknown-none-elf` | third, at F6 | `qemu-system-riscv32 -M virt` | LLVM's RISC-V target and builtins |
| `x86_64-unknown-none` | **not promised** | it links (M12) but needs a boot protocol to run at all | a user |

All are Rust's spellings. `src/target.yo` gains `Os.None` (cfg name `none`), the arches `thumbv7em`, `riscv32imac`,
and the env words `eabihf` and `elf`. *Judgment:* wasm first because everyone can run it and CI needs no
emulator; aarch64 second because the LLVM target is already in `yo-cc` and qemu's `virt` board is the simplest
bench there is; the two microcontroller triples are where real use would be, and they wait only for the toolchain.

**What a small machine changes.**

| Fact | Consequence |
| --- | --- |
| `usize` is 32 bits | already true on wasm32, and the Tier 1 rule already sends size and bit math there |
| one thread | no `std/thread`, no parallelism runtime, no thread-local storage. The runtime's own atomics are plain loads and stores under the single-thread define of F1 |
| `Rc` | works: its counts are not atomic |
| `Arc` and `Atomic*` | work where the CPU has compare-and-swap. All four promised triples have it for 32 bits. A 64-bit atomic on a 32-bit CPU is a library call nobody provides: refused by H.3. A triple with no compare-and-swap (`thumbv6m`, `riscv32imc`) is not promised; there `Arc` would be refused the same way |
| no FPU, or single precision only | `f64` is compiler-rt's soft float. Nothing changes in the language; it costs speed and flash. `thumbv7em-none-eabihf` has `f32` in hardware, `riscv32imac` has none |
| async | tasks are state machines, so no stack switching is needed anywhere. They need an executor: `global_io` |
| an interrupt handler | to the type system it is another thread: what it shares with `main` must be `Sync`. Not in the first version; see H.4 |

### H.3 Which std exists, and how a missing part is refused

**Decision: one std, and a refusal by reachability.**

- Everything that needs the OS ends in a leaf that the source already declares: a `c_include` or `extern("c")`
  symbol, or a runtime entry (`extern("Yo", …)`).
- The compiler has a table: for each target, which leaves have a provider, and for each leaf that has none, the
  name of what is missing (`files`, `console`, `clock`, `random`, `threads`, `process`, `sockets`, `atomics64`,
  `c library`).
- The reachability pass that `check`, `compile` and `build` run walks the program from its roots. A reached leaf
  with no provider is **one coded diagnostic**: the std function through which the program reached it, the
  capability, the target, and one chain of calls from the root. Never a link error, never a failure at run time.
- **The list of std modules for each target is generated** from the same table and compared in `tree-hygiene`
  (`scripts/check-std-targets.sh` is where it goes). The manual and `yo context` print it. Nobody writes it by
  hand, so it cannot be wrong.

**Compared.**

| | How | Cost for Yo |
| --- | --- | --- |
| Rust | three crates: `core`, `alloc`, `std`. Static and clear | every import in every program would be renamed, for users who never leave a hosted target. And the split did not stop `wasm32-unknown-unknown`'s std from failing at run time (K) |
| Zig | one std; a compile error from inside std when a missing thing is analysed (K) | it rests on lazy analysis. Yo checks a module's definitions eagerly, and the error would point into std |
| **Yo** | one std; the declared leaves are the truth; the refusal is at the program's reach | one pass and one table. Explicit: the leaf is written in the source, the table is printed |

**Rejected:** a pragma on each std module that says what it needs. It is a second statement of what the leaves
already say, and the two would drift. `println` and formatting live in one module, so a module is the wrong unit
anyway.

**What would change my mind.** If the reachability pass cannot name the std function well (a leaf reached
through a `Dyn` value has no single chain), the fallback is the generated table as a module-level check at the
import, which is coarser and always possible.

### H.4 The language side

| Need | Decision |
| --- | --- |
| Heap | `global_allocator`, required on a floor target (H.1) |
| Entry | `yo_start` (H.1). The build step's `entry` field names the ELF entry symbol when the linker script does not |
| Panic | the record and a trap (H.1) |
| Volatile and MMIO | **`ptr.read_volatile()` and `ptr.write_volatile(v)`** on raw pointers, `unsafe`, as builtins: `*(volatile T*)p` in C, `load volatile` and `store volatile` in IR. No `volatile` type: the access is volatile, not the data, which is Rust's lesson (K). This answers `issues/questions/no-volatile-so-black-box-needs-inline-asm.md`: freestanding is the second use it waited for, and `black_box` is then written over them and works on wasm |
| Interrupts | a handler is an `export`ed function. The vector table and any entry stub are `global_asm`, which exists. No attribute in the first version. Sharing state with a handler safely is a later ruling, when F6 has a program that needs it |
| Inline asm | exists for x86_64 and aarch64. F6 adds the register classes of thumb and RISC-V. wasm has none |
| Linker scripts and sections | a `linker_script : "./board.ld"` field on `build.executable` (a new build builtin, so the seed rule applies). Sections are set in `global_asm`. A section attribute on a Yo static is not in the first version |
| Async | `global_io` and the program's executor (R11). std ships `JsLoop` for the browser; a board's loop is a package's |
| Board support | not Yo's. No vendor header, no register description and no startup file is shipped: those are packages, each with its own licence |

### H.5 NO_LIBC_BY_DEFAULT and the roadmap

| NO_LIBC phase | Becomes |
| --- | --- |
| P0's header gating, the freestanding `mem*`, the compiler-rt audit | **floor**, F1 |
| P2: the panic sink, the owned console writer | **floor**, F1 |
| P3: formatting and parsing | **floor**, F2 |
| P8: libm | **floor**, F2 |
| P0's syscall wrappers and `--libc` flag, P0b, P1, P4, P4b, P5, P6, P9 | Linux only. They stay NO_LIBC's, in its place on the roadmap (theme 6), and start from a tree that already has F1 and F2 |
| P7: DNS | neither: std-only, as before |
| P10 | **split.** "A freestanding profile as a consumer of the same seam" leaves it and is this part H. "Windows without the CRT" stays P10, on a trigger |

**Order:** F1, then F2 (P3 and P8 are independent and may start at once, as NO_LIBC already says), then F3 and
F4, then the first floor target. NO_LIBC's Linux phases come after, unchanged.

**NO_LIBC D8** stays: wasip1 keeps wasi-libc. Its sentence "`wasm32-unknown-emscripten` keeps Emscripten's
runtime" is deleted at E1.

**ROADMAP.** In "Not in 0.3.x", the line "Windows without the CRT and freestanding targets" becomes "Windows
without the CRT". A new paragraph beside the wasm one:

> **Targets with no operating system** (maintainer, 2027-01-01): one floor for all of them. The root declares
> the heap, and optionally the console and the executor; std is one, and a program that reaches what its target
> lacks gets a coded diagnostic. `wasm32-unknown-unknown` is the first such target, `aarch64-unknown-none` the
> second, and two microcontroller triples follow the toolchain that carries their LLVM targets.

The wasm paragraph changes in three places: the browser's first route is a `wasm32-wasip1` library module with
the loader; `wasm32-unknown-unknown` is the floor's first target; `wasm32-unknown-emscripten` is deleted when the
two example repositories have moved. The sentence "Emscripten fetched on first use in v0.2.100" goes.

### H.6 Proofs

- **Proving does not change.** The kernel and the report run in the compiler, on the host.
- **A proof is for one target.** The verifier takes the pointer width from the target (R: `pointer_bits`). A
  function proved for 64 bits is not proved for 32. So `--report` for a floor program is run with its `--target`.
- **Erasure does nothing on 32 bits today (R5).** On a microcontroller, erased checks are flash and time, so this
  is where erasure pays most. FP lifts the rule by the twin run the comment asks for. It belongs with step KE
  and can use the wasip1 leg now; it waits for nothing in this ruling.
- **A failed check needs a sink.** On the floor it is the panic record and a trap (H.1). The loader, a debugger
  or semihosting reads the record. A check that fails inside an interrupt handler has the same sink, because the
  sink calls nothing.
- **Each check's message is bytes in flash.** A proved and erased check takes its message with it. Dropping the
  messages of the checks that stay is a size option I leave out until a size budget test exists
  (FIXED_REGION §6 item 7); the gates below record the size so that there is a number to start from.
- **Out of memory is ordinary on a fixed region.** The `try_` forms exist. Nothing new is ruled here.

**The gates of F5 and F6.** On the emulator, four programs: a hello through a `global_console` over the UART; a
panic, whose record the harness reads; a list that grows in a `Tlsf` region until it is refused; a task that
waits on a timer through a `global_io` the test supplies. Each ends with an exit code by semihosting. The size of
each is written to the job's summary.

## I. What changed in other documents with this ruling, and what changes later

| Document | Change | When |
| --- | --- | --- |
| `plans/DECISIONS.tsv` | `BUNDLED_TOOLCHAIN.BT-D7` superseded; the rows `VERDICTS-140.*` and `FREESTANDING.FS-D1` to `FS-D5`; `LLVM_BACKEND.LB-D1` says `wasm32-wasip1` | with this file |
| `plans/ROADMAP.md` | H.5's text | with this file |
| [`DIRECT_WASM_BACKEND`](../backlog/DIRECT_WASM_BACKEND.md) | a third amendment: Q1 to Q4 and D15 answered; D1, W1 and W5 void; W0 and W4 scheduled here | with this file |
| [`BUNDLED_TOOLCHAIN`](../backlog/BUNDLED_TOOLCHAIN.md) | BT-D7, §5.6, §10 (S4), §12 item 5; D.4's list for the next build; G-T's wasm part | with this file |
| [`NO_LIBC_BY_DEFAULT`](../backlog/NO_LIBC_BY_DEFAULT.md) | H.5's table; D8 | with this file |
| [`LLVM_BACKEND`](../backlog/LLVM_BACKEND.md) §3.10 | the wasm row | with this file |
| [`FREESTANDING`](../backlog/FREESTANDING.md) | new: part H as the plan | with this file |
| `issues/questions/` | the volatile question and the blocking-await question carry their verdict | with this file |
| `plans/reference/WASM_SUPPORT.md`, `TARGET_TRIPLES.md` | the targets, the skip lists | at W0, W0b, E1, W4b |
| `docs/*/WASM.md`, `INSTALL.md`, `BUILD_SYSTEM.md`, the pack | in both languages | at W0, W4a, E1 and W4b: they describe what is built |

## J. The choices the maintainer was shown

All were adopted as written.

1. **`wasm32-wasip1` in the browser, before `wasm32-unknown-unknown`.** It is what lets markdown-yo move in v0.3.1
   and what lets raylib, and so Emscripten, go.
2. **`global_console`**, a third root declaration, and no `global_panic` yet.
3. **A required `global_allocator` on a floor target, even for a program with no heap** (`NoHeap`).
4. **One std with a refusal by reachability**, not Rust's three crates.
5. **ARM and RISC-V in the next `yo-cc`**, for about 3 MB (not measured), before any user.
6. **`x86_64-unknown-none` is not promised.**
7. **The names**: `yo_start`, `yo_alloc`, `yo_free`, `yo_complete`, `yo_abi`, `std/wasm/abi`, `std/wasm/host`,
   `WasmHeap`, `NoHeap`, `JsLoop`, `yo-loader.mjs`. They are taste; the shapes are the ruling.
8. **Threads on wasm end at E1** until someone asks for `wasm32-wasip1-threads`.

## K. How to repeat the measurements

`T` is the directory of the bundled toolchain (`yo toolchain path`), and `CC` is `$T/bin/yo-cc clang`.

```bash
# M1: a C program for wasip1
$CC --target=wasm32-wasip1 --sysroot=$T/sysroot/wasm32-wasip1 -O2 hello.c -o hello.wasm && wasmtime hello.wasm

# M2: Yo's C against wasi-libc. The errors name what W0 ports.
yo compile hello.yo --target wasm32-wasip1 --skip-c-compiler --emit-c --optimize 2 --std-path ./std -o hello-wasi
$CC --target=wasm32-wasip1 --sysroot=$T/sysroot/wasm32-wasip1 -O2 -w hello-wasi.c -o hello-yo.wasm

# M3, M4: the same with the stubs. stub/pre.h declares sigaction, sigemptyset, SA_RESTART, kill, mkstemp, mkdtemp,
# umask and the chown family as functions that fail; stub/termios.h holds the two structs, the flags, tcgetattr and
# tcsetattr. In the C, `->d_reclen` is replaced by 0, `sub.type` by `sub.u.tag`, `sub.u.clock` by `sub.u.u.clock`.
$CC --target=wasm32-wasip1 --sysroot=$T/sysroot/wasm32-wasip1 -O2 -w -D_WASI_EMULATED_SIGNAL -Istub \
  -include stub/pre.h hello-wasi.c -lwasi-emulated-signal -o hello-yo.wasm && wasmtime hello-yo.wasm

# M6: a module with no libc. The source marks one function import_module("yo") and three export_name(...).
$CC --target=wasm32-unknown-unknown -O2 -nostdlib -ffreestanding -Wl,--no-entry -Wl,--export-memory \
  -Wl,--stack-first -Wl,-z,stack-size=1048576 free.c -o free.wasm

# M8: a checked 64-bit multiply needs the builtins; the wasip1 archive serves
$CC --target=wasm32-unknown-unknown -O2 -nostdlib -Wl,--no-entry ovf.c \
  $T/lib/clang/22/lib/wasm32-unknown-wasip1/libclang_rt.builtins.a -o ovf.wasm

# M10: a wasip1 library module
$CC --target=wasm32-wasip1 --sysroot=$T/sysroot/wasm32-wasip1 -O2 -mexec-model=reactor lib.c -o lib.wasm

# M11, M12: what yo-cc can target, and a bare link
$T/bin/yo-cc clang --print-targets
$CC --target=aarch64-unknown-none -O2 -ffreestanding -c bare.c -o bare.o && $T/bin/yo-cc ld.lld -static -e _start bare.o -o bare.elf

# M13, M14: raylib 6.2 (github.com/raysan5/raylib, tag 6.2), with stub/termios.h on the include path
for f in rcore rshapes rtextures rtext; do
  $CC --target=wasm32-wasip1 --sysroot=$T/sysroot/wasm32-wasip1 -O1 -w -DPLATFORM_MEMORY \
    -DGRAPHICS_API_OPENGL_SOFTWARE -D_WASI_EMULATED_SIGNAL -D_WASI_EMULATED_PROCESS_CLOCKS -D_WASI_EMULATED_MMAN \
    -D_WASI_EMULATED_GETPID -Istub -Iraylib/src -c raylib/src/$f.c -o $f.o
done
$CC --target=wasm32-wasip1 --sysroot=$T/sysroot/wasm32-wasip1 -O1 -w -Iraylib/src bench.c rcore.o rshapes.o \
  rtextures.o rtext.o -lm -lwasi-emulated-signal -lwasi-emulated-process-clocks -lwasi-emulated-mman \
  -lwasi-emulated-getpid -Wl,-z,stack-size=1048576 -o bench.wasm
wasmtime bench.wasm < /dev/null   # the memory platform reads a key from standard input, so it is closed
```
