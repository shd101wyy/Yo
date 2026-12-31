# Direct WebAssembly backend: `yo` writes the `.wasm` itself

**Status: BACKLOG, ruled on 2027-01-01
([`VERDICTS-140`](../verdicts/VERDICTS-140-wasm-without-emscripten-and-the-floor.md)). W0 and W4 are scheduled
and §9 holds their phases; W2 is done as [`LOWERED_IR`](LOWERED_IR.md); W1, W3, W5 and D1 are void. The study
below, written 2026-12-13 at the maintainer's request, stays a record.**

> **Amended 2026-12-23 (issue #2681; [`LOWERED_IR.md`](LOWERED_IR.md)):** the YIR of D3 and W2 is decided and
> has its own plan. It is built for the loan-facts pass first (v0.3.1), and the C emitter moves onto it through
> that plan's gate (its L4 to L7), which is W2. So W2 is no longer this plan's to schedule and Q5 is answered.
> The verified fragment of that form is Core Yo ([`PROVEN_CORE.md`](PROVEN_CORE.md)). D14 says what validating a
> module does not show. Everything else here is as it was: BACKLOG, and nothing of §3 adopted.
>
> **Amended 2026-12-23, second time (LOWERED_IR §14):** the form and the C emitter's move onto it are scheduled
> before v0.3.0 (v0.2.95 to v0.2.99). One thing of D7 is left to W3 by that plan (§14.12, item 3): for C a
> `suspend` stays a numbered statement and the printer jumps to its label, so the resume dispatch as regions is a
> pass this backend writes when it is built.

> **Amended 2026-12-25 ([`LLVM_BACKEND`](LLVM_BACKEND.md), [`VERDICTS-137`](../verdicts/VERDICTS-137-llvm-is-the-default-backend-and-c-stays.md)):**
> an LLVM backend becomes the default before v0.3.0. It changes three things here. W3, an encoder of Yo's own, is no
> longer the route to WebAssembly without Emscripten: LLVM's WebAssembly backend is, through clang with a WASI sysroot
> or `zig cc` (measured that day: `emcc` compiles IR text beside C and the result runs under node; `zig cc -target
> wasm32-wasi` links IR). §2's rejection of "LLVM as a library" stands and is that plan's too: `yo` writes IR text and
> a clang process compiles it. And D7's dispatch as regions has no reader left until W3 is taken up again, because
> LLVM takes any control-flow graph. W0 (the runtime without Emscripten's POSIX) and W1 (the runtime in Yo) are
> unchanged, and W0 is what the LLVM route needs first. Both wasm targets stay on the C backend until that plan's
> gate holds for them, after v0.3.0. The study below stays a record.

> **Amended 2027-01-01, third time ([`VERDICTS-140`](../verdicts/VERDICTS-140-wasm-without-emscripten-and-the-floor.md)):**
> the maintainer asked for WebAssembly without Emscripten and adopted the ruling. What it changes here:
>
> - **Targets.** `wasm32-wasip1` (wasi-libc, the bundled toolchain) and a new `wasm32-unknown-unknown` (no OS, the
>   first target of [`FREESTANDING`](FREESTANDING.md)). `wasm32-unknown-emscripten` is deleted at E1. **D15 is
>   answered.** Emscripten is never fetched (`BUNDLED_TOOLCHAIN.BT-D7` is superseded).
> - **Q1:** the libm subset is C, the vendored musl one, on every target. **Q2:** a host import is
>   `extern("wasm:<module>", …)`, as D6 recommended. **Q3:** yes, a second triple, and the loader serves
>   `wasm32-wasip1` modules too. **Q4** has no reader.
> - **Void:** D1 (`--backend wasm`: the backends are `c` and `llvm`), W1 as written (wasip1 keeps the C runtime
>   over wasi-libc, and the floor has no preview1; what is left of it is NO_LIBC's P2, P3 and P8, and EX-3), W3 and
>   W5 (an encoder of Yo's own stays under "Research" in the roadmap). D12's `--wasm-opt auto` is void too: a build
>   does not differ by what is installed.
> - **Scheduled:** W0 and W4, as the phases of §9. D2, D9 and D11 stand.

Touches: TARGET_TRIPLES.rust-triple

That row is kept, not changed: the backend is a flag, not a triple (D1).

Today a Yo program reaches WebAssembly only through C: the compiler emits C11
and hands it to `emcc`, for both `wasm32-unknown-emscripten` and
`wasm32-wasip1` (`src/cli.yo:5562`: a `wasm*` target with no `--cc` selects
`emcc`). This document asks whether the compiler can emit the `.wasm` binary
itself, with no C compiler, no Emscripten and no wasi-sdk in the loop. It
measures where the C path stands (§1), lists what the C compiler does for Yo
that a direct backend has to take over (§2), decides the design space (§3),
and lays out phases with gates (§4).

**Verdict (judgment): feasible, and large.** Most of the work is not in
encoding WebAssembly, which is the easy part. It is in three things the C
path gets for free:

1. **No backend-neutral IR.** Codegen goes from the AST plus `ExprInfo`
   straight to C text: 44k lines of lowering (`src/codegen/**` is 65,398
   lines, 21,364 of which are C runtime templates). A second walker beside
   it would duplicate every drop, dup, `match`, closure, `dyn` and
   state-machine rule, and every fix after that.
2. **The runtime is C.** The async runtime, the allocators and the panic
   paths are C string templates, and std reaches the host through
   `c_include` (27 `c_include` modules, 47 std files importing `std/libc`
   outside `std/libc/` itself). A backend that emits no C can use none of it.
3. **C semantics Yo leans on.** Layouts of C structs, `sizeof` emitted as C,
   `goto` into loop bodies, `memcpy`, libm, `snprintf("%g")`, and clang's
   `-O2`.

So the plan is staged so that each stage pays for itself on its own:
W0 removes Emscripten from `wasm32-wasip1` on the existing C backend (small);
W1 gives the wasm targets a runtime and std floor written in Yo; W2
introduces a lowered IR that the C backend consumes first, with no change in
behaviour; W3 is the wasm emitter over that IR; W4 is a browser host without
Emscripten; W5 is optimization and the default flip.

## 1. Where the C path stands (measured)

Measured on develop `48856db8d` with `yo` 0.2.87 (the seed), Emscripten
4.0.12, zig 0.16.0, wasmtime 38.0.4 and node 24.15, on the Linux box. The
probe is a hello-world that also pushes into an `ArrayList` (`println` +
`ArrayList(i32)`), compiled with `--optimize 2`.

| Measurement | Value |
| --- | --- |
| Front end + codegen (`--skip-c-compiler`, wasm32-wasip1) | 8.2 s |
| Same, plus warm `emcc -O2` | 8.8 s (C leg ≈ 0.5 s) |
| Same, cold Emscripten cache (first build on a machine) | 27 s wall, 204 s CPU (the system libraries are built) |
| Native x86_64 build of the same program, for comparison | 8.9 s |
| Emitted C | 3,819 lines, 215 KB |
| `.wasm` at `-O2` / `-Os` | 29,588 / 29,010 bytes |
| Imports | `wasi_snapshot_preview1`: `args_sizes_get`, `args_get`, `proc_exit`, `fd_close`, `fd_write`, `fd_seek` |
| Exports | `memory`, `__indirect_function_table`, `_start`, two `emscripten_stack_*` helpers |
| Toolchain footprint (nix closures, which include their Python/Node/LLVM dependencies) | Emscripten 3.5 GiB; zig 1.8 GiB; the `yo` binary 36 MB |
| `--target wasm32-wasip1 --cc zig` on the same C | **fails**: 20 errors, all Emscripten-only POSIX (below) |

What this says:

- **Compile time is not the reason to do this.** For a small program the
  front end dominates and the C leg is about 6% of the total. For a large
  program the C leg grows (the compiler's own C is ~148 MB, and
  `plans/reference/CHUNKED_C_EMISSION.md` records 65.8 s for its ThinLTO C
  phase alone). A direct
  backend at `-O0`-like quality would win there, but wasm programs of that
  size are not the use case today.
- **The toolchain is the reason.** Targeting wasm today means installing
  Emscripten beside `yo`. With a direct backend, a `yo` binary alone produces
  a runnable `.wasm`.
- **Control is the other reason.** Emscripten decides the ABI, the exports,
  the JS glue and the function-pointer story. The emitted C casts `void*` to
  function pointers at indirect call sites whose real signatures differ, so
  every Emscripten build passes `-sEMULATE_FUNCTION_POINTER_CASTS=1`
  (`src/cli.yo:6406`), which routes those calls through JS shims. A backend
  that knows every signature needs no emulation.
- **The `zig cc` failure is a W0 item, not a dead end.** The errors are
  `sigaction`/`sigemptyset`/`SIG_DFL`/`SA_RESTART`, `kill`, `pipe`, `dup`,
  `dup2`, `mkstemp`, `mkdtemp`, `fchown`, `umask`, `TIOCGWINSZ` and
  `struct dirent`'s `d_reclen`. They come from
  `generate_platform_sys_runtime_wasm` (`src/codegen/async/runtime-io-wasm.yo:37`),
  whose sync helpers are written against Emscripten's POSIX layer and
  emitted for both wasm targets, and from signal helpers in
  `runtime-io-common.yo`. The async half of the same file already has a
  `__YO_WASI_STANDALONE` branch that calls preview1 directly
  (`issues/fixed/2026-11-29-wasm32-wasi-io-programs-fail-to-instantiate.md`).

## 2. What the C compiler does for Yo today

A direct backend has to take over every row of this table. The "where it
lands" column names the phase in §4 that does.

| Today, C does it | Where it shows | A direct backend must | Lands |
| --- | --- | --- | --- |
| Instruction selection, register allocation, `-O2` | every function | emit wasm instructions from a lowered IR; wasm engines allocate registers, so the cost is the IR-level optimizations (inlining, constant folding, copy propagation, dead stores) | W3, W5 |
| Struct layout of C types | `c_include` types (`struct stat`, `struct dirent`, `__wasi_*` structs), `sizeof(...)` emitted as C (`src/codegen/exprs/sizeof.yo`) | compute every layout itself; Yo already computes its own (`get_size_of_type`, `set_target_pointer_size`), so only C-declared types are new | W1, W2 |
| Unstructured control flow | 25 `goto` sites in `src/codegen`: forward exits (`match` arms, fused-wrapper exits) and the async and generator dispatch (`case N: goto __yo_resume_N`, `state-machine.yo:2310`, `exprs/gen.yo:646`), which jumps into loop bodies | wasm has only structured `block`/`loop`/`br`: forward exits map to `block`/`br`; resume points inside loops make the CFG irreducible and need a structured lowering (D7) | W2, W3 |
| Function pointers | vtables, `resume` pointers, closures, `IoVTable` (`std/prelude.yo:13955`) | one `funcref` table, `call_indirect` with the exact type; every cast call site typed in the IR (D9) | W0, W2 |
| `memcpy`/`memset`/`memmove` | the compiler is free to emit them; runtime code calls them | `memory.copy`/`memory.fill` (bulk memory) | W3 |
| libm | `std/math` binds libm | wasm has `sqrt`, `floor`, `ceil`, `trunc`, `nearest`, `abs`, `copysign`, `min`, `max` natively; the transcendental functions need Yo ports (D5) | W1 |
| Number formatting and parsing | `std/fmt/display.yo:59` formats through `snprintf("%g")`; `atof`/`strtoll` | Yo implementations (NO_LIBC P3) | W1 |
| Console output | `std/fmt` writes with `fwrite` to `stdout` | `fd_write` through a Yo writer | W1 |
| Heap | `--allocator system` is libc `malloc`; TLSF is C (`src/codegen/c/allocator-fixed.yo`) | an allocator written in Yo over `memory.grow` | W1 |
| I/O runtime | `runtime-io-wasm.yo`, 1,066 lines of C (synchronous ops as completed `IoFuture`s, a sorted timer queue, `poll_oneoff`) | the same `IoVTable` written in Yo over preview1 imports (D4) | W1 |
| Startup | wasi-libc's `_start` → `main`; argv through `args_get` | the backend's own `_start` export, shadow-stack setup, `args_*` | W3 |
| Panic and trap printing | `fprintf(stderr, …)` + `abort` in `c/collection.yo` and the runtime | write through `fd_write`, then `proc_exit` or `unreachable` (D10) | W1, W3 |
| Debug info | `#line` directives → DWARF from the C compiler | a `name` section first; source locations later (D13) | W3, later |
| C interop | `c_include` and `extern("c", …)` | not available on the direct backend: a host import instead (D6) | W3 |

Things that are not a problem, checked:

- **No `setjmp`/`longjmp`** anywhere in `src/codegen` (errors are values,
  ERRORS_AS_VALUES E-5), so there is no unwinding to model.
- **No 128-bit integers** in the prelude. `i64` is native in wasm.
- **Layouts are already target-aware.** `set_target_pointer_size` makes
  comptime `sizeof` fold for wasm32 before evaluation (`src/cli.yo:5622`).
- **Async needs no stack switching.** Async functions and generators are
  already compiled to state machines, so wasm's stack-switching proposal is
  not on the critical path. JSPI is only needed to await a JS promise from
  inside Yo (W4, later).
- **Integer division by zero traps in wasm** where it is undefined
  behaviour in C. Yo already checks before dividing, so the checks stay and
  the trap is never reached.

## 3. Design decisions

Each one states the choice and a recommendation. The open ones become
`issues/questions/` docs when W0 starts.

**D1: The backend is a flag, not a triple.** `--backend c|wasm` on
`compile`, `build` and `test`, and a `backend` field on `build.executable`.
The triple stays `wasm32-wasip1` (TARGET_TRIPLES): the triple names the
platform the program runs on, the backend names how the compiler gets
there. `--backend wasm` on a non-wasm triple is an error. *Recommendation:*
default `c` until W5's gate, then default `wasm` for `wasm32-wasip1`;
`wasm32-unknown-emscripten` stays C-only (it is defined by Emscripten's
runtime).

**D2: Linear memory, wasm32, the widely shipped feature set.** The baseline
is the set every current engine (wasmtime, V8, SpiderMonkey,
JavaScriptCore) enables by default: MVP plus mutable globals, sign
extension, non-trapping float-to-int, multi-value, bulk memory and
reference types. **Not WasmGC:** a Yo value has one owner and is freed by
`Drop`; `*T`, pointer arithmetic, `&[T]` slices and `Rc`'s counts all
assume addressable bytes, which GC structs and arrays do not give. WasmGC's
`externref` is useful only at the JS boundary (W4, later). `wasm64`
(memory64) is out of scope until an engine-default and a user ask it.

**D3: One lowered IR, two emitters. No second AST walker.** W2 introduces
a lowered IR (YIR) between the evaluator's output and the emitters, and
moves the C backend onto it first. YIR is typed, has explicit layouts,
explicit drops and dups (already decided by codegen's deferred lists
today), explicit control flow as regions plus forward exits, explicit
state-machine regions for async and `gen`, and typed indirect calls. The C
emitter becomes a printer of YIR. **That form is
[`LOWERED_IR.md`](LOWERED_IR.md)'s (2026-12-23)**: its statements, places and
regions are defined there, the part of it with a Lean specification is Core Yo
([`PROVEN_CORE.md`](PROVEN_CORE.md) §4), and nothing lowers a body a second
time for this backend. Why:

- The lowering logic is 44k lines, and the hard-won parts are exactly the
  ones a second walker would copy: drop ordering across `match`
  (`AGENTS.md`'s `ExprInfo.lowered_to` and deferred-list pitfalls), the
  async state machine (2,454 lines in `state-machine.yo` alone), closures
  and `dyn`.
- The project rule is no shortcuts in codegen. Two walkers mean every
  codegen fix is made twice or one backend drifts.
- YIR is also where CODEGEN_PERFORMANCE's and CODEGEN_MEMORY_REDUCTION's
  work could live, and the place a later native backend would start from.

*Rejected:* a second walker (above); an embedded C-subset compiler from
the emitted C to wasm (it still needs libc headers for the runtime
templates, and it is a C compiler to maintain); LLVM as a library (a larger
dependency than the one being removed); Binaryen as a library (C++ in the
compiler's build; it stays welcome as an optional post-pass, D12).

**D4: On the direct backend the runtime is Yo.** The emitter cannot
consume C templates, so the wasm runtime is written in Yo over a WASI
seam: `_start`, the allocator, the panic sink, the console writer, and the
`IoVTable` (synchronous operations as completed futures, the timer queue,
`poll_oneoff` for waits). The wasm runtime is the smallest of the platform
runtimes (1,066 lines of C), with no io_uring, kqueue or IOCP to carry.
This does not reopen NO_LIBC §2's answer for native targets (the native
runtimes stay emitted C). It only says the wasm runtime is Yo, and that
should be recorded as a scoped exception to that answer when this is
adopted. *Recommendation:* write it first as Yo compiled by the C backend
(W1), so it runs and is tested on `wasm32-wasip1` through `zig cc` before
any wasm encoder exists.

**D5: std on the direct backend links no libc.** Every `std/libc`
function std calls is replaced on wasm, through the same seams NO_LIBC
builds for native:

- formatting and parsing: NO_LIBC P3 (ryu shortest float printing, an
  owned integer formatter, float parsing), which is std-only and may start
  now;
- console: NO_LIBC P2's owned buffered writer, over `fd_write` on wasm;
- math: NO_LIBC D5 vendors a musl libm subset **as C**. A direct backend
  cannot take C, so the subset has to be **Yo** for the wasm path. Open
  question Q1: port the subset to Yo once and use it in both modes (one
  implementation, and it becomes verifiable), or keep the C subset for
  native and the Yo port for wasm only.
- header-only constants (`SIZE_MAX`, `E*` errno values, `O_*` flags) become
  Yo constants per target. WASI's errno numbering differs from Linux's
  (`ENOENT` is 44, not 2), which the constants already handle through
  `std/libc/errno` today.

A `c_include` that reaches codegen under `--backend wasm` is a new error
code naming the module and pointing at `--backend c`. That is NO_LIBC
D10's shape (C interop needs the C path), here as an error instead of an
automatic opt-in, because the direct backend cannot opt in.

**D6: FFI is a host import.** `extern("wasm:<module>", name : (fn(...) -> R))`
declares an import from `<module>`; `export(f)` on the direct backend
exports `f` under its name. Only integers, floats and raw pointers cross
the boundary, which is what `docs/en-US/WASM.md` already requires of
Emscripten exports. The WASI seam in D4 is the first user:

```yo ignore
{ fd_write } :: extern("wasm:wasi_snapshot_preview1",
  fd_write : (fn(fd : i32, iovs : *u8, iovs_len : i32, nwritten : *i32) -> i32)
);
```

The component model (WIT, `wasm32-wasip2`) is later and goes through the
same mechanism with generated bindings. Open question Q2: the exact
spelling, which should follow `docs/en-US/FFI.md`'s `extern` forms.

**D7: Structured control flow, with async resume lowered by region.**
Yo's own constructs are structured; the only unstructured control flow is
in what codegen emits. Forward `goto`s (a `match` arm falling to the next
test, a fused wrapper's exit) map to `block`/`br`. Resume points inside
loops (async and `gen` dispatch) make the CFG irreducible. Two ways out:

1. **Lower it structurally in YIR:** each loop that contains a suspend
   point gets a dispatch at its header (`br_table` on the saved state), so
   resuming enters the loop through its header and descends to the
   suspend point. This is what the state-machine regions in D3 are for.
2. **A general stackifier** (Ramsey's "beyond relooper" algorithm) plus a
   dispatch-variable transform for irreducible loops, as LLVM's wasm
   backend does.

*Recommendation:* option 1. The irreducibility comes from one known
construct; fixing it where the construct is lowered keeps the emitter a
plain structured printer, and the C backend can print the same structure
(which also removes the `goto` into loop bodies from the C output).

**D8: Shadow stack for addressable locals, wasm locals for the rest.** A
local whose address is taken (every `&x` and `&mut x` lowers to a pointer)
or whose type is an aggregate lives in a frame on a shadow stack in linear
memory, addressed by a `__stack_pointer` global. Scalars live in wasm
locals. Inside the module, aggregates are passed by pointer to a
caller-allocated slot (the internal ABI is Yo's own); at imports and
exports only scalars cross (D6), so no C ABI is needed. The shadow stack's
size is a link-time constant (`--stack-size`, default 1 MiB), checked on
every frame push so an overflow is a Yo panic, not silent memory
corruption.

**D9: Exact function types.** All pointers are `i32` on wasm32, so a call
through a `void*` cast traps only when arity, return type or scalar width
differ from the callee's. YIR types every indirect call. W0 finds today's
mismatches on the C backend, because `zig cc` has no
`EMULATE_FUNCTION_POINTER_CASTS` and every mismatch traps there. Each one
fixed in W0 is also a fix to the C the native targets compile.

**D10: Panics write, then trap.** Every runtime trap on the C path ends in
`__yo_abort()` (`src/codegen/c/collection.yo:215`): flush, then `abort()`,
which wasi-libc compiles to `unreachable`. The direct backend keeps that
contract: flush the console writer, write the message through
`fd_write(2, …)`, then `unreachable`. So the exit status and the output
order match the C path, which the differential leg (D14) checks. The
`name` section (D13) makes the engine's trap backtrace name Yo functions.

**D11: No threads at first.** `wasm32-wasip1` has none; parallelism and
`std/thread` stay skipped on wasm as they are on WASI today
(`plans/reference/WASM_SUPPORT.md`). `wasm32-wasip1-threads` (shared
memory, atomics, `wasi-threads`) is a later phase with its own triple.

**D12: Own optimization first; `wasm-opt` optional.** YIR passes do what
matters for wasm size and speed (inlining small functions, constant
folding, copy propagation, removing dead stores and unused functions).
`wasm-opt` from Binaryen runs as a post-pass when it is on `PATH`
(`--wasm-opt auto|off`, default `auto`) and is never required. The
performance gate (§4, W5) is measured against `emcc -O2` on the same
program.

**D13: Debug info in steps.** The `name` section always (function names in
backtraces). A custom section or source map from code offsets to Yo
`file:line` next. DWARF only if a debugger story asks for it.

**D14: The C backend is the oracle.** `yo test --backend wasm` runs a test
file through the direct backend under wasmtime; a differential leg runs
the same files through both backends and compares stdout and exit codes.
The existing skip pragmas (`SkipWasm`, `SkipWasm32Wasi`) apply unchanged.
Every emitted module is validated (wasmtime validates on load; an
internal validator in `tests/internal` checks the encoder without an
engine). That validation checks the module against WebAssembly's own type
system. It says nothing about Yo's ownership rules, which under D2 are bytes
in linear memory: a wasm build's assurance is what the checker and YIR's
validator gave the program before emission, and no more.

**D15: Emscripten stays for what only it does.** `wasm32-unknown-emscripten`
remains the C-interop and Emscripten-ecosystem target (raylib in the
browser, existing C libraries). Whether to retire it is a separate
decision after W4, made on what users still need from it.

## 4. The plan

Sizes are first-cut estimates for sequencing only (S, M, L, XL). Each
phase ends green on its own gate and leaves the tree shippable.

| Phase | Deliverable | Gate | Size |
| --- | --- | --- | --- |
| **W0** | `wasm32-wasip1` without Emscripten, on the C backend. The sync helpers in `runtime-io-wasm.yo` and the signal helpers in `runtime-io-common.yo` get a `__YO_WASI_STANDALONE` branch that calls preview1 or returns `-ENOSYS`, as the async half does. The function-pointer audit (D9): every indirect call whose cast type differs from the callee's at the wasm level is fixed in codegen. Driver: `--cc zig` and `--cc clang` (with a wasi sysroot) work for `wasm32-wasip1`; with no `--cc`, the driver prefers `zig`, then `clang` with a sysroot, then `emcc`. CI's WASI leg moves to `zig cc`. | The language suite's WASI leg green under `zig cc` with today's skip pragmas; a cli-case pins the compiler choice; the probe in §1 builds and runs under wasmtime. | S–M |
| **W1** | The wasm runtime and std floor in Yo (D4, D5), compiled by the C backend: `_start`, an allocator over `memory.grow`, the panic sink, the console writer, the `IoVTable` over preview1 imports through `extern("wasm:…")` (the extern form lands here, with C-backend lowering to `__attribute__((import_module, import_name))`), owned formatting (NO_LIBC P3), the Yo libm subset (Q1). `std` on `wasm32-wasip1` stops reaching `std/libc` functions. | The WASI leg green with the Yo runtime in place of the C one; stdout byte-identical to W0's on the suite; a link check that the module imports nothing outside `wasi_snapshot_preview1`. | L |
| **W2** | *Since 2026-12-23 this row is [`LOWERED_IR.md`](LOWERED_IR.md)'s stages L3 to L7, with that plan's gates and sizes; the text below is the study's.* YIR (D3, D7, D9): the IR, the lowering from AST plus `ExprInfo` into it, and the C emitter rewritten as an YIR printer. Done construct by construct (scalars and calls, aggregates and drops, `match`, closures and `dyn`, then async and `gen` regions), each step leaving the emitted C behaviour-identical. | Per step: the full language suite, `yo test ./std` and the fixpoint green; emitted-C size and the self-build's C-compile time within noise; the CODEGEN_PERFORMANCE benchmarks within noise. | XL |
| **W3** | The wasm emitter: the binary encoder (types, imports, functions, table, memory, globals, exports, data, `name`), linear-memory layout and data segments for literals, the shadow stack (D8), structured control flow from YIR regions (D7), typed `call_indirect` (D9), `_start` and argv. `--backend wasm` on `compile`, `build` and `test` (D1). | `yo test --backend wasm` on the language suite under wasmtime, minus the W0 skip set, with the differential leg (D14) identical to the C backend; every module validates; the §1 probe runs and its size is recorded. | XL |
| **W4** | A browser host without Emscripten: a small JS loader shipped with `yo` that provides the preview1 subset the runtime imports (console, clocks, random, args) and instantiates the module; `docs/en-US/WASM.md`'s library flow (exported functions, who owns memory, the npm layout) works on the direct backend. Open question Q3: whether this needs `wasm32-unknown-unknown` as a second triple. | The WASM.md examples rerun on the direct backend in node and a headless browser; both `docs/` languages updated. | M |
| **W5** | Optimization and the flip (D12): YIR passes, optional `wasm-opt`, size work. When the gates hold, `--backend wasm` becomes the default for `wasm32-wasip1`. | On a benchmark set (the language benchmarks plus one std-heavy program): runtime within a ratio of `emcc -O2` agreed at the verdict (Q4), and size no larger than `emcc -Os`; the direct backend's compile time below the C path's at equal optimization. | L |
| Later | `wasm32-wasip1-threads` (D11); `wasm32-wasip2` and WIT bindings; `externref` handles for JS objects; JSPI for awaiting JS promises from Yo; source locations and DWARF (D13). | Each decided by a user need. | — |

Ordering: W0 and W1 are independent of W2 and useful on their own (a
smaller toolchain for WASI users, a std that needs no libc on wasm, and
NO_LIBC P2/P3 progress). W2 is the critical path and the main risk. W3
needs W1 and W2. W4 needs W3. W2 can start at any time;
it should not overlap a large codegen campaign, because every codegen PR
during W2 lands on a moving lowering.

## 5. Costs and risks

- **Two backends, forever.** The C backend stays for every native target,
  the portable `yo.c` and the seed chain (the compiler itself is never
  built through the wasm backend). YIR keeps the shared part shared; the
  emitters and the per-backend runtimes are the duplicated part.
- **W2 is a rewrite of the lowering under a self-hosting compiler.** The
  risk is regressions in drop and dup ordering that the suite does not
  catch. Mitigations: construct by construct, the fixpoint per step, and
  the leak census (`--allocator debug`) on the RC corpus per step.
- **Code quality.** Without clang's `-O2`, the first wasm output will be
  slower than Emscripten's. wasm engines optimize again at load (Cranelift
  in wasmtime, TurboFan in V8), which narrows the gap for straight-line code
  but not for missed inlining or redundant memory traffic. D12's passes and
  W5's gate exist for this.
- **std carries a third mode.** Native with libc, native without (NO_LIBC),
  and wasm on the direct backend. D5 keeps them to one implementation where
  it can (formatting, math), so the modes differ only at the seam.
- **No C interop on the direct backend.** A program that needs a C library
  in wasm stays on Emscripten (D15). That is a real limit for things like
  raylib in the browser.

## 6. Non-goals

- A Yo playground that runs the compiler itself in the browser. The
  compiler needs processes, threads and Z3; it would be built through the
  C backend and Emscripten if it is ever wanted, not through this backend.
- WasmGC as the memory model (D2).
- Replacing the native C backend.

## 7. Open questions

- **Q1:** one Yo libm subset for both modes, or a Yo port for wasm only (D5).
- **Q2:** the `extern` spelling for a wasm import (D6).
- **Q3:** whether the browser host (W4) needs `wasm32-unknown-unknown`, or
  serves `wasm32-wasip1` modules through a JS preview1 shim.
- **Q4:** the runtime-performance ratio W5 must meet before the default flips.
- **Q5:** whether YIR (W2) is scheduled for its own sake (codegen
  performance and memory) ahead of any wasm need, which would make W3 a
  much smaller decision. *Answered 2026-12-23: yes, for soundness first
  ([`LOWERED_IR.md`](LOWERED_IR.md)). W3 is then an emitter over a form
  that exists, and still waits for a verdict on §3.*

## 8. Sources

- `plans/reference/WASM_SUPPORT.md`: today's targets, flags, skip lists.
- `plans/backlog/NO_LIBC_BY_DEFAULT.md`: the libc audit (§1), the runtime
  answer for native (§2), D4, D5, D10 and phases P2, P3, P8 that W1 shares.
- `plans/reference/IO_INTERFACE_AND_STD_RUNTIME.md`: the `IoVTable` contract
  the Yo runtime implements.
- `plans/reference/TARGET_TRIPLES.md`: the triple vocabulary D1 keeps.
- `src/codegen/async/runtime-io-wasm.yo`, `src/codegen/async/state-machine.yo`,
  `src/codegen/exprs/gen.yo`, `src/codegen/exprs/sizeof.yo`, `src/cli.yo`
  (`5562`, `6406`): the code the findings cite.
- The WebAssembly core specification and the WASI preview1 interface
  (`wasi_snapshot_preview1`), for D2, D6 and D8.

## 9. The phases after the ruling of 2027-01-01

Every gate is one commit with every listed check green. Sizes are judgment. A release is a target; a phase lands
in the first release that has it. Proof work and compile time come first on the roadmap. VERDICTS-140 has the
measurements (§0), the host interface (part B), the driver and the tests (part D) and the reasons.

| Id | What | Needs | Gate | Size | Release |
| --- | --- | --- | --- | --- | --- |
| **W0** | `wasm32-wasip1` on `yo-cc` and wasi-libc, on the C backend. The runtime's POSIX gaps against wasi-libc (measured: `termios`, the `sigaction` family, `kill`, `mkstemp`, `mkdtemp`, `umask`, the `chown` family, `dirent.d_reclen`, and the field names of the `poll_oneoff` subscription). The link line: `--stack-first`, a 1 MiB stack. `--cc emcc` with this target is a coded error. A wasm step writes `<name>.wasm`. The function-pointer audit (D9). CI's WASI shards lose emsdk | | both WASI shards green with no emsdk step; CLI cases for the default compiler, `--cc emcc` and the extension; the toolchain gate's wasm items 1 and 2 ([`BUNDLED_TOOLCHAIN`](BUNDLED_TOOLCHAIN.md) §10) | S to M, 3 to 5 days | v0.3.1; earlier if someone is free, since nothing ties it to v0.3.0 |
| **W0b** | files on wasip1 through wasi-libc's preopened directories; the path operations' `ENOSYS` branch deleted; the skip list made again | W0 | each un-skipped file green under wasmtime; the tables of `plans/reference/WASM_SUPPORT.md` made from the pragmas | S, 2 to 3 days | v0.3.1 |
| **W4a** | the loader (`yo-loader.mjs`, a preview1 subset); `build.shared_library` on wasm (a reactor); `std/wasm/abi`'s `yo_alloc` and `yo_free`; the `loader` field of a build step (the builtin first, by the seed rule); `WASM.md` and `INSTALL.md` in both languages | W0 | a CLI case: a library module has `_initialize` and exactly the root's exports; the loader's tests under node (a string in and out, a missing import, a trap, the dead flag); the manual's examples run; the toolchain gate's item 3 | M, 4 to 6 days | v0.3.1 or v0.3.2 |
| **X1** | the example repositories: markdown-yo's npm package and demo; raylib-yo on raylib 6.2 with the memory platform and a platform file of its own; tetris-yo's loop as `init` and `frame` | W4a released | each repository's CI green with no emsdk; a headless Chromium loads markdown-yo's demo | M, 4 to 7 days | no Yo release |
| **E1** | `wasm32-unknown-emscripten` deleted: the triple, `--cc emcc`, `Platform.Emscripten`, `Pragma.SkipWasm32Emscripten` (`yo fix` deletes the line), the Emscripten branch of the runtime, three CI jobs | X1. If tetris-yo's build fails (a frame over 16 ms, or raylib drops its memory platform), E1 does not happen and the target stays as bring-your-own `emcc` with one build smoke | develop's battery green with the target and its jobs gone; a CLI case for the retired triple | S to M, 2 to 3 days | the release after X1; target v0.3.2 |
| **WL** | `wasm32-wasip1`'s default backend is LLVM | W0; LLVM the default on native | G-L of [`LLVM_BACKEND`](LLVM_BACKEND.md) §7.2 with wasmtime, for one triple | M | after v0.3.0; target v0.3.3 |
| **W4b** | `wasm32-unknown-unknown`: the triple, `extern("wasm:…")` and the boundary types, `yo_start`, `global_console`, `std/wasm/host`, the loader's `yo` module and `yo_abi`, the test runner on node | WL; F1 to F4 of [`FREESTANDING`](FREESTANDING.md) | the floor subset of the language suite green under node on the LLVM backend; an assertion that a module with no `std/wasm/host` has no imports; markdown-yo's module built for it with no imports; the toolchain gate's item 4 | M | v0.3.4 or v0.3.5 |
| **FA** | tasks on the floor: `JsLoop`, tokens, `yo_complete` | GI ([`USER_DEFINED_IO_EXECUTORS`](USER_DEFINED_IO_EXECUTORS.md)), W4b | FREESTANDING's | M | after GI |

**What each wasm target promises** is VERDICTS-140's part A. **Breaking changes**, each with its coded
diagnostic or its `yo fix`, are its part F.
