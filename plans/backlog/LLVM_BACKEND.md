# An LLVM IR backend beside the C backend, and a self-contained release bundle

**Status: PROPOSAL, a draft opened for review on 2026-12-25. Not adopted, not
scheduled, nothing built. Written at a contributor's request, not the
maintainer's, and not reviewed by the maintainer. Until a verdict rules on §3,
the roadmap's non-goal stands ("A native or LLVM backend",
[`ROADMAP.md`](../ROADMAP.md), Non-goals).**

> **How to read it.** It answers one question in two halves that can be ruled on
> apart: a release that needs nothing else installed (§2.4, §5), and a second
> printer that writes LLVM IR instead of C (§2.1 to §2.3, §2.5, §2.6, §3, §4).
> The audit behind each is §2. **M** marks a figure counted on one machine for
> this document (WSL2, AMD Ryzen AI Max+ 395, clang 21.1.8, zig 0.16.0); **R**
> marks a figure read from the tree at `origin/develop` `94db106f53` or from a
> named plan; *Judgment* marks an assessment; *Recommendation* marks what the
> proposal asks for. §9 lists what was not measured.

Touches: LOWERED_IR.L-D1, TARGET_TRIPLES.rust-triple

The second row is kept, not changed: the backend is a flag, not a triple (D2,
as [`DIRECT_WASM_BACKEND.md`](DIRECT_WASM_BACKEND.md) D1). The first would gain
one reader ("the C emitter, an LLVM IR emitter, a WebAssembly emitter, the
analyses and the proved core read it"). No registry row is written until a
verdict adopts §3.

## 0. The answer in short

- **The assumption holds.** An LLVM IR printer needs everything the C printer
  needs from YIR, and a few facts more (D4). It cannot start before
  [`LOWERED_IR.md`](LOWERED_IR.md) L7, which deletes the tree emitter (v0.2.99
  by that plan's §14.3). A prototype may read the bodies the YIR knob prints
  from v0.2.96, on a branch only.
- **A Zig-like bundle does not need the LLVM backend.** What makes Zig's
  download self-contained is a C compiler, linkers and libc inside the tarball.
  Shipping those beside `yo` is a smaller project than the backend. It can land
  as soon as it is adopted, and it removes today's rule that "a working C
  compiler is part of every install" (`docs/en-US/INSTALL.md`).
- **The bundle cannot be made from Zig.** `zig cc` 0.16.0 does not read LLVM IR
  text (M: `-x ir` and `-x llvm` both give "language not recognized"); a real
  clang does (M). A bundle that carries the LLVM backend carries a real clang.
- **Performance is not a reason.** The gap to Rust that
  [`CODEGEN_PERFORMANCE.md`](CODEGEN_PERFORMANCE.md) measured is the integer
  overflow trap. M: in one loop the trap costs 2.6x in the C the emitter writes
  today, 1.9x when the check is an IR intrinsic, and 1.7x when the C trap uses
  the compiler's `__builtin_add_overflow`. Only an unchecked loop reaches 1.0x.
  IR does not remove the check.
- **What the backend costs:** a second printer, a second run of every gate, the
  C ABI at the boundary for each triple, debug metadata of its own, and a
  toolchain to build or trim and ship for each of the six release targets.

*Judgment:* the bundle is the valuable half and the cheap half. The backend is
feasible once YIR is complete. It buys one explicit IR between Yo and the
optimiser. Whether it becomes the default should follow gates, not a date.

## 1. What was asked

1. Keep the C backend.
2. Add an LLVM backend.
3. Later, make the LLVM backend the default.
4. Pack the release the way Zig does, so a user installs nothing else.
5. The assumption: the LLVM backend can come only after YIR is complete.

(1) and (5) are kept as stated. (2), (3) and (4) are named together but are
not one chain: (4) does not need (2), and (2) alone does not give (4).

## 2. The audit

### 2.1 Can it start before YIR is complete?

No, in the shape every plan records: a printer over YIR.
[`DIRECT_WASM_BACKEND.md`](DIRECT_WASM_BACKEND.md) made the same move for wasm
on 2026-12-23 (its amendment: W2 is `LOWERED_IR`), and `L-D7` says the tree
emitter takes fixes only until it is deleted. A printer over today's evaluated
tree would duplicate the facts only the emitter knows (its census: 176 rows, 48
recorded, 98 derived, 30 emitter-only) and would die with the tree emitter.

LOWERED_IR §14.3 gives the dates. "A row is a target, as in the roadmap."

| Release    | What YIR offers a printer (R: LOWERED_IR §14.3)                                                             |
| ---------- | ----------------------------------------------------------------------------------------------------------- |
| v0.2.94    | Step 0, all off by default. Nothing is printed.                                                             |
| v0.2.95    | Lowered. Every body that does not suspend lowers complete; `yo check --emit-yir`.                           |
| v0.2.96    | Printed, behind the knob: `YO_EMIT_VIA=auto` prints every non-suspending function from YIR.                 |
| v0.2.97    | Frames, behind the knob: `YO_EMIT_VIA=yir` compiles the suite, std and the compiler.                        |
| v0.2.98    | The default flips: YIR is the emitter; the tree emitter stays behind `YO_EMIT_VIA=tree`.                   |
| v0.2.99    | The tree emitter is deleted. The form is the only input. A second printer starts here.                     |

Its §8.2 says L4 to L7 "run as one campaign with no other emitter feature
beside it". So the earliest start on `develop` is after v0.2.99.

### 2.2 What the C compiler does for Yo today, and what a printer must do itself

`DIRECT_WASM_BACKEND.md` §2 lists this for wasm. The rows change little for
LLVM IR; the third column does. Counts are occurrences under `src/codegen` (R).

| The C path gets it from  | Today (R)                                                                                                     | An LLVM IR printer must                                                                                     |
| ------------------------ | ------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------- |
| Layouts                  | C declarations; Yo computes its own, and a YIR `const` may be a size or alignment "which only the C compiler may know" | State every size, offset and alignment, over a `target datalayout` that matches clang's for the triple       |
| Types                    | `struct` and `union` (58 `union` sites), `_Atomic` (79 sites)                                                 | Structures with explicit padding; unions as storage plus casts; atomics as `load atomic`, `atomicrmw`, `cmpxchg`, `fence` |
| Calling convention       | clang's front end: how each triple passes and returns aggregates, varargs, symbol names                        | The C ABI at `extern("c")` and exported symbols only (D8)                                                  |
| Local variables          | C locals                                                                                                      | An `alloca` for each YIR local and place; the optimiser lifts most of them                                 |
| Control flow             | `if`, `switch`, 25 `goto` sites, the numbered `suspend` statement                                             | Basic blocks and phis, written by the printer                                                               |
| Checked arithmetic       | Trap helpers such as `__yo_add_chk_s64` (`src/codegen/c/collection.yo`), compiled with `-fwrapv`              | `add` with no flags, or `llvm.sadd.with.overflow` plus a branch (D7)                                       |
| Raw memory                | `memcpy`, `memset`                                                                                            | `llvm.memcpy`, `llvm.memset`                                                                                |
| Math and formatting      | libm, `snprintf("%g")`                                                                                        | The same libc functions, declared. No change                                                                |
| Thread-local storage     | `_Thread_local` (105 sites), `__thread` (3)                                                                   | `thread_local` globals                                                                                      |
| The emitted prelude      | 220 `#define` lines, 226 `static inline`, 11 `_Static_assert`                                                 | Stay C, compiled and linked (D6), until the printer writes them as IR                                |
| Attributes                | 13 `__attribute__` sites (`weak`, `always_inline`, `noinline`, `cold`, `error`, `aligned`)                   | Each mapped by hand; one with no IR form keeps a C shim                                                     |
| The runtime               | 18,015 lines of emitter source in seven `runtime*.yo` files under `src/codegen/async`, C templates for one OS each | Unchanged: compiled from C (D6)                                                                    |
| Debug information        | `#line` in the C, `-g` to the compiler                                                                       | `!DIFile`, `!DISubprogram`, `!DILocation` (D9)                                                              |
| Sanitizers                | `-fsanitize=...` on C input                                                                                  | The same flags on IR input (D10)                                                                            |
| Optimisation              | `-O2`, `-flto=thin`                                                                                          | The same. The optimiser is LLVM in both                                                                      |
| Diagnostics               | C compiler errors, mapped to Yo lines by `#line`                                                             | Verifier and backend errors with no Yo line unless D9 is done                                              |

The optimiser is the same in both columns: clang *is* LLVM's front end for the
C. What changes is who writes the IR: clang, from C, or `yo`, from YIR.

### 2.3 The central mechanism, probed

The shape `CODEGEN_PERFORMANCE.md` records for a reopened backend is "an
optional `--backend llvm` for release builds (`.ll` text, compiled by clang)".
Whether that works decides the bundle. One 22-line IR module (a constant, a
call to `puts`, a call to `llvm.trap` behind a branch) was fed to each compiler
on this machine (M).

| Input                         | Compiler     | Result (M)                                                                                          |
| ----------------------------- | ------------ | --------------------------------------------------------------------------------------------------- |
| IR text, `-x ir`              | clang 21.1.8 | Compiles, links with libc, runs and prints `hello`. A variant whose branch traps exits 132 (SIGILL). |
| IR text, `-x ir`              | zig 0.16.0   | `error: language not recognized: 'ir'`                                                              |
| IR text, `-x llvm`            | zig 0.16.0   | `error: language not recognized: 'llvm'`                                                            |
| IR text                       | gcc          | "language ir not recognized"                                                                        |
| IR text, `-fsanitize=address` | clang 21.1.8 | Links and runs; the binary has 655 `__asan` symbols, 0 without                                     |
| IR text, `-g`, no `!llvm.dbg` | clang 21.1.8 | No `.debug_line` section and 0 `DW_TAG_subprogram` entries. The same program from C has both.       |

Three conclusions. A real clang is the only compiler of the four that reads IR
text, so the bundle for the backend is a clang, and Zig's is not one. Zig
exposes no IR tool either (its subcommands are build-exe, build-lib, build-obj,
test, run, cc, ar, dlltool, ranlib, rc). The sanitizer runtime links over IR
input. And `-g` adds nothing to IR that carries no debug metadata: line
information is the printer's to write.

Not probed: that ASan instruments the IR's own loads and stores (only the
runtime's presence was counted), UBSan, TSan and LSan over IR, `emcc` with IR
input, and one clang invocation mixing C and IR files.

### 2.4 The release bundle today, and how Zig packs

Today (R: `.github/workflows/release.yml`, "Assemble the bundle"): one tarball
per target holds `bin/yo`, `std/` (tests removed), `vendor/mimalloc`, `pack/`,
`docs/en-US/` and `LICENSE.md`. v0.2.93's tarballs are 9 to 17 MB each. Beside
them, one `yo.c.gz` per target (16 MB), compiled by "any C compiler" with
`cc -std=c11 -fno-strict-aliasing -fwrapv -w -O2 yo.c -o yo -lpthread -lm`.

The compiler is not in the tarball. The installers ask for it:
`scripts/install.sh` ("a C compiler (clang or gcc): REQUIRED; `yo compile`
invokes it", and it installs clang through `apt` when none is found);
`scripts/install.ps1` (`winget install --id LLVM.LLVM`). On Windows clang
"requires a linker and Windows SDK headers", so Visual Studio or its Build
Tools are needed, or `--cc zig` (`docs/en-US/INSTALL.md`).

Zig's download (ziglang.org/download, 0.17.1) is 51 to 96 MiB compressed for
each of its six hosts. It holds one binary (210 MB on disk here for 0.16.0)
with a C compiler (`zig cc`), linkers and libc for many targets compiled in,
plus libc headers and sources. The 1.8 GiB that `DIRECT_WASM_BACKEND.md` §1
records for zig is a nix closure, which counts its dependencies too, not a
distribution size.

Four things stay C whatever the backend (R): `vendor/mimalloc` (55 C files,
29,984 lines, 6.7 MB, shipped as source); the per-OS runtime templates in §2.2;
the headers that 23 std modules include (27 `c_include` sites, `std/libc/*`
and `std/heap/mimalloc.yo`); and `yo.c` itself.

### 2.5 Would it make programs faster?

`CODEGEN_PERFORMANCE.md` says no, with three reopen conditions (its
Non-goals, recorded 2026-10-08): reopen only if, after CP1 and CP2 land, CP0's
paired suite still shows a gap that is persistent, attributable to "metadata
or lowering the C path cannot express", and worth its cost. This section
settles none of them; it asks only whether IR removes the gap that plan
measured, and finds that it does not.

**"The integer overflow trap is the whole integer-loop gap."** Replacing
`i + 1` and `acc + x` with `wrapping_add` took its `sum_index` from 5.7x to
parity. The trap is `__yo_add_chk_s64`: a wrapped add, a sign test, a call to
`__yo_ovf_trap` on the cold path.

One loop was written five ways to see whether IR changes that (M). It sums
67,108,864 `int32` values into an `int64` and checks both adds, as that plan's
loop does. Each number is the best of 9 in-process runs, over 10 processes.
All five print the same sum.

| Version                                                                                                     | Vectorised | Min / median / max, ms |
| ----------------------------------------------------------------------------------------------------------- | ---------- | ---------------------- |
| C, unchecked adds (`-fwrapv`)                                                                                | yes        | 24.1 / 33.0 / 45.3     |
| C, the trap as the emitter writes it today                                                                   | no         | 69.5 / 85.2 / 107.0    |
| C, the trap as `__builtin_add_overflow`                                                                      | no         | 40.8 / 56.4 / 71.4     |
| IR, `llvm.sadd.with.overflow` plus a branch to a `noreturn` trap that calls `abort`                          | no         | 49.2 / 61.4 / 67.3     |
| IR, `add nsw`, no check (undefined on overflow; the reference)                                               | yes        | 28.0 / 35.6 / 41.2     |

By the medians: the trap costs 2.6x in the C of today, 1.9x in checked IR and
1.7x in C with the builtin. clang's remark is the same for the checked loops:
"loop not vectorized: Cannot vectorize potentially faulting early exit loop"
(C) and "Cannot vectorize early exit loop" (IR). A branch out of the loop
stops the vectoriser in both languages.

Two findings beside the table. First, the C emitter can get a gain of the same
size without a backend: `__builtin_add_overflow` is used nowhere in
`src/codegen` today (R) and `CODEGEN_PERFORMANCE.md` does not name it (R). Its
CP2f, the range pass over YIR's `check` statements, is what reaches parity, and
KE's proved-check erasure is the other route. Second, a check whose trap has
no observable effect is deleted, and legally: with an empty trap body the
checked IR loop ran at parity, and the optimised module held no check. In IR a
flag or an effect is a contract (D7).

One loop on one machine is not CP0's suite. It is enough to say the trap is
not cheaper because the input is IR.

### 2.6 What IR would add, and what it would not

*Judgment.*

- **An explicit interface.** `-fno-strict-aliasing` and `-fwrapv` exist to
  switch C's undefined behaviour off. In IR the printer states what each
  operation means and adds nothing it has not established (D7). This is the one
  durable gain beyond packaging.
- **The check as an intrinsic.** §2.5: 1.9x against 2.6x, and most of that is
  available in C.
- **Sanitizers over Yo's own operations**, once D9 is done, instead of over C
  temporaries. Not measured.
- **No C front end in the compile.** The compiler's single-file build hands
  clang a 143 MB `yo.c`
  ([`CHUNKED_C_EMISSION.md`](../reference/CHUNKED_C_EMISSION.md)). Not
  measured for IR text.

It would not add speed (the optimiser is LLVM either way), portability (C is
more portable than one IR version), or verification: `K-D9` takes obligations
from YIR, before either printer.

### 2.7 The plans it meets

| Plan                                                    | What it says (R)                                                                                                     | What a verdict would change                                                        |
| ------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------- |
| [`ROADMAP.md`](../ROADMAP.md)                           | Non-goal: "A native or LLVM backend". Ruling 1 of VERDICTS-128: every future item is in a v0.3.x release, the unscheduled list, or closed | The non-goal line, and a row in the unscheduled list or a release                 |
| [`CODEGEN_PERFORMANCE.md`](CODEGEN_PERFORMANCE.md)      | Non-goal with three reopen conditions; the shape if reopened is this document's D2 and D3                              | Its Non-goals paragraph                                                             |
| [`DIRECT_WASM_BACKEND.md`](DIRECT_WASM_BACKEND.md)      | D1 (a flag, not a triple), D14 (the C backend is the oracle); "LLVM as a library" rejected; W3 is its own binary encoder | W3, if D13 is taken: LLVM's WebAssembly backend would be the encoder               |
| [`LOWERED_IR.md`](LOWERED_IR.md)                        | L-D1 lists the form's readers; the C printer takes "all of it"                                                       | `L-D1` gains a reader                                                              |
| [`PORTABLE_C_DISTRIBUTION.md`](../reference/PORTABLE_C_DISTRIBUTION.md) | `yo.c` runs wherever any C compiler runs                                                                       | Nothing (D5)                                                                       |
| [`RELEASE_ASSET_TRIPLES.md`](../reference/RELEASE_ASSET_TRIPLES.md)       | Six bundle targets; Linux gnu as portable C only                                                              | Each asset would hold a toolchain (§5)                                              |
| [`NO_LIBC_BY_DEFAULT.md`](NO_LIBC_BY_DEFAULT.md)        | A link mode, not a triple; the compiler, the seed and the portable C stay hosted                                      | Nothing: the bundle links a libc                                                   |
| [`PROVEN_CORE.md`](PROVEN_CORE.md)                      | P4 validates emitted C against Core; research-grade, not in 0.3.x                                                      | P4 would stand per printer. A Lean 4 framework over LLVM IR exists in research form (`scidonia/lean-llvm`, found by search, not evaluated); Vellvm and Alive2 are Coq |

## 3. Design decisions

Each one states the choice and a recommendation. The open ones become
`issues/questions/` docs when LB0 starts.

**D1: Two pieces, ruled on apart.** (a) The bundle: a toolchain beside `yo` in
the tarball. (b) The backend: an LLVM IR printer over YIR. (a) delivers the
self-contained install on its own and is needed by (b). *Recommendation:* rule
on them separately and do (a) first.

**D2: The backend is a flag, not a triple.** `--backend c|llvm` on `compile`,
`build` and `test`, and a `backend` field on `build.executable` (as
`DIRECT_WASM_BACKEND.md` D1). The triple names where the program runs. The
field is a new build builtin, so it follows the seed rule in `AGENTS.md`: the
builtin lands first, the `std/build.yo` wrapper waits for `SEED_VERSION`.
*Recommendation:* default `c` until LB6's gates.

**D3: LLVM is never linked into the compiler.** `yo` stays a C-built program
that writes IR text. A clang driver compiles it. Linking LLVM as a library was
rejected for wasm ("a larger dependency than the one being removed",
`DIRECT_WASM_BACKEND.md` §2); it would also end the portable-C bootstrap,
because `yo.c` could no longer be built by any C compiler.

**D4: The printer prints YIR only.** Every fact it needs is a YIR fact. On the
C printer's list it adds three: the layout of every type, the ABI class of
each boundary function, and a source location per statement. *Recommendation:*
start after LOWERED_IR L7. A prototype may read the knob's output from v0.2.96
on a branch, and merges nothing.

**D5: C stays canonical.** The seed chain, `yo.c`, `--emit-c` and every gate
that exists today stay on C. The LLVM backend adds gates; it replaces none.

**D6: A C compiler stays in the bundle whatever the backend.** It compiles the
runtime templates, `vendor/mimalloc`, the headers that 23 std modules include,
and `yo.c`. Self-contained means the user installs nothing else, not that no C
compiler exists.

**D7: The printer emits no undefined behaviour it has not established.** No
`nsw`, `nuw`, `inbounds`, `noalias` or `!tbaa` without a pass that proves the
precondition; a value that may be uninitialised is `freeze`d before use; the
trap is observable. A wrong flag is a miscompile with no C to bisect in. Each
flag the printer ever emits is listed in this document with its proof
obligation.

**D8: The C ABI lives at the boundary only.** Functions declared `extern("c")`
and exported symbols get what clang emits for the same C signature on that
triple, found by compiling the C printer's declarations with `-emit-llvm`. Yo's
own calls use one convention the printer picks once. *Recommendation:* a
differential gate that calls every boundary function through both backends.

**D9: Debug information is the printer's.** `#line` has no IR form. The printer
writes `!DIFile` and `!DILocation` per statement, then types. Measured (§2.3):
without them `-g` produces no line table.

**D10: Sanitizers stay clang's passes over the IR.** The flags do not change.
What they instrument becomes Yo's own loads, stores and arithmetic.

**D11: The bundle carries a real clang and lld, not Zig.** §2.3. The tarball
gains a `toolchain/` directory (§5). `yo` finds it by walking up from its own
executable, as it finds `std/` today; `--cc` and a `--toolchain <dir>` flag
override it.

**D12: The default flips by gates, per platform, not by date.** §4 lists them.

**D13: WebAssembly through LLVM is a question for the maintainer.** LLVM has a
WebAssembly backend and `wasm-ld`; wasi-libc is built with clang. That could
replace `emcc` for `wasm32-wasip1` and become `DIRECT_WASM_BACKEND.md`'s W3,
or duplicate it. `wasm32-unknown-emscripten` stays C-only. The Emscripten-only
POSIX of the runtime templates is that plan's W0 either way.

**D14: Performance is not the reason.** §2.5. The reopen conditions of
`CODEGEN_PERFORMANCE.md` stand as written for the performance case.

## 4. Phases and gates

Sizes are first-cut estimates for sequencing only (S, M, L, XL). Each phase
ends green on its own gate and leaves the tree shippable. LB1 does not wait for
LOWERED_IR.

| Phase | Deliverable                                                                                                                                 | Gate                                                                                                                                    | Size |
| ----- | ------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------- | ---- |
| **LB0** | A verdict on §3: adopt or close; rule on D1's split and on each question in §7                            | A VERDICTS document and its registry rows; the roadmap's non-goal line rewritten                                                        | S    |
| **LB1** | The bundle without LLVM: a clang, lld and the libc of each host in the tarball; `yo` finds it; the installers stop asking for a compiler | On a clean machine for each of the six targets: install the tarball, build the quick-start program and the compiler, with no other toolchain on `PATH` | M    |
| **LB2** | The type and layout model, and the differential layout gate (after LOWERED_IR L7)                                                          | Size and offset of every type agree with the C printer's declarations on every release target                                          | M    |
| **LB3** | The printer for non-suspending bodies; `--backend llvm`; `--emit-llvm`                                                                     | The language suite's files that do not suspend pass under both backends; the generated-program job under both                            | L    |
| **LB4** | The rest: frames, async, generators, closures, `Dyn`, atomics, thread-local storage, the boundary ABI (D8)                                 | Whole language suite, std suite, internal tests and CLI goldens under both; twin compilers; the per-function switch bisects a difference | XL   |
| **LB5** | Debug metadata (D9) and the sanitizers (D10)                                                                                               | Breakpoints and Yo lines in gdb and lldb on two hosts; the ASan, UBSan and TSan legs green through LLVM                                  | L    |
| **LB6** | Default for user builds where the bundle is installed; C for the bootstrap (D5)                                                             | G1 to G6 below                                                                                                                          | M    |
| **LB7** | WebAssembly through LLVM, if D13 is taken                                                                                                  | `yo test --target wasm32-wasip1 --backend llvm` on the suite under wasmtime                                                            | L    |

**Oracles.** They reuse what `LOWERED_IR.md` §8.2 defines for the C printer:
the generated-program job under both printers; the suites under both; twin
compilers, where a `yo` built through LLVM prints C byte-identical to one
built through C; the fixpoint with a stage built through LLVM; and the
per-function switch, which turns one printer on for one function and so
bisects a difference to a function.

**The gates of LB6, the default:**

- **G1.** Every CI leg green through LLVM on all six release targets, macOS,
  Windows and Linux arm64 included, for one whole release cycle.
- **G2.** Twin compilers: byte-identical C from the two, over the corpus.
- **G3.** LB5's gates: debug lines and the three sanitizers.
- **G4.** CP0's paired suite shows no program slower through LLVM than through
  C beyond noise, and compile time within a bound the verdict sets.
- **G5.** Bundle size and download within a budget the verdict sets (§9: not
  measured).
- **G6.** `--backend c` documented on every command, and the CLI goldens
  recorded for the new flags.

## 5. The bundle

Today's tarball plus one directory (the names under `toolchain/` are a
proposal; the rest is R):

```text
yo-v<version>-<asset triple>.tar.gz
  bin/yo
  std/  vendor/mimalloc/  pack/  docs/en-US/  LICENSE.md
  toolchain/
    bin/clang            the driver: compiles IR text (-x ir) and C
    bin/ld.lld  lld-link  wasm-ld
    lib/yo/<triple>/     libc, startup objects, compiler-rt builtins, headers
    LICENSE.*            the toolchain's licences
```

Licences are compatible (R): Yo is Apache-2.0 WITH LLVM-exception, as LLVM and
Clang are; Zig is MIT. A bundle ships their licence texts beside `LICENSE.md`.

| Host                            | What the toolchain needs                                          | Open                                                                       |
| ------------------------------- | ----------------------------------------------------------------- | -------------------------------------------------------------------------- |
| Linux x86_64 and arm64 (musl)   | musl, startup objects, compiler-rt. The release already builds with musl | Whether glibc hosts get the musl toolchain too (a static `yo` already does) |
| macOS x86_64 and arm64          | libc headers, libSystem stubs, a linker                           | Which SDK parts may be shipped, and under what licence (§9)                 |
| Windows x64 and arm64 (msvc)    | A linker, import libraries, the CRT                               | The Windows SDK is not shipped by other bundles; Zig uses mingw-w64 instead. Whether `*-windows-msvc` keeps meaning MSVC's libraries is a question for the maintainer |

Building LLVM for each host is a release-engineering cost that this document
does not size: build clang and lld from source with only the needed targets, as
Zig does, or trim the official binaries. Either is a new job in
`release.yml` per host.

## 6. What changes in other documents when a verdict adopts it

Nothing, in this draft. When a verdict adopts §3: `ROADMAP.md` (the non-goal
line, and a row in the unscheduled list or in a release);
`CODEGEN_PERFORMANCE.md` (its Non-goals paragraph);
`DIRECT_WASM_BACKEND.md` (W3, if D13); `DECISIONS.tsv` (a row per decision,
and `L-D1`'s list of readers); `AGENTS.md` (the architecture line "compiles Yo
to C11 and hands the C to a system C compiler"); `pack/context.md`;
`docs/en-US/INSTALL.md` and `docs/zh-CN/` ("a working C compiler is part of
every install"); `scripts/install.sh` and `scripts/install.ps1`; and
`.github/instructions/`.

## 7. Questions for the maintainer

1. **D1:** is the bundle wanted without the backend, and before it?
2. **D3:** is "LLVM as a library" closed, as it was for wasm?
3. **Windows:** MSVC's libraries and SDK in a bundle, or mingw-w64 under the
   `msvc` triple's name, or no bundle on Windows?
4. **macOS:** may SDK headers and libSystem stubs ship in the tarball?
5. **Toolchain source:** build clang and lld from source per release, or trim
   the official binaries? Which LLVM version is pinned, and what is the oldest
   system clang the backend accepts?
6. **D8:** clang-compatible IR at the boundary, or C shims?
7. **D13:** is LLVM the WebAssembly encoder, making `DIRECT_WASM_BACKEND.md` W3
   a different plan?
8. **LB6:** which commands flip, and what are G4's and G5's numbers?
9. **§2.5:** is `__builtin_add_overflow` worth a PR on the C trap before CP2f?
10. **Where** in the v0.3.x series, if anywhere, does LB0 sit?

## 8. Costs and risks

- **The gate surface doubles.** Every suite, every sanitizer leg, every native
  leg and the fixpoint run twice.
- **IR text is not a stable interface.** Opaque `ptr` became the default in
  LLVM 15 and typed pointers were removed after it. The bundle pins one
  version; a system clang needs a version check.
- **Undefined behaviour (D7).** Poison, `nsw`, `inbounds` and an uninitialised
  load are where an IR printer is wrong in ways C is lenient about. Raw
  operations are written inside `unsafe(...)` since #2717, which bounds where
  an uninitialised read can come from.
- **The ABI at the boundary (D8).** "Raw IR does not inherit clang's
  calling-convention and struct-passing decisions" (`CODEGEN_PERFORMANCE.md`).
- **Diagnostics.** An LLVM verifier message names an IR value, not a Yo line.
- **Release engineering.** A toolchain per host to build or trim, sign, and
  ship: larger assets, longer release runs, more to redo when a run is red.
- **Attention.** It competes with the ordered themes of the 0.3.x series.

## 9. Not measured, not verified

- The size and download weight of a clang, lld and libc bundle per host. The
  data points are Zig's downloads and three nix store paths on this machine
  (clang 51 MB, llvm 117 MB, lld 42 MB on disk), which are not a bundle.
- Compile time of IR text against C for a program the compiler's size.
- That ASan instruments IR loads and stores, and UBSan, TSan and LSan over IR.
- One clang invocation mixing C and IR files; `emcc` with IR input.
- Program performance through two real printers on CP0's suite. §2.5 is one
  loop on one machine under WSL2, with ranges that overlap between the builtin
  and IR rows.
- Which SDK parts Apple and Microsoft allow a bundle to ship. Zig's choices
  are described from memory of its documentation, not checked for this
  document.
- Whether `scidonia/lean-llvm` is mature enough for P4.
- Layout agreement between the two printers on any type or target.

## 10. How to re-derive the figures

- **§2.3:** write a module with `target triple`, a `declare i32 @puts(ptr)`, a
  `define i32 @main()` that branches to `call void @llvm.trap()` and
  `unreachable`, and run `clang -x ir f.ll -o f`, `zig cc -x ir f.ll`,
  `gcc -x ir f.ll`. After `-fsanitize=address`, count with
  `nm f | grep -c __asan`. After `-g`, count with
  `objdump --dwarf=info f | grep -c DW_TAG_subprogram` and look for
  `.debug_line` in `readelf -S f`; build the same program from C beside it.
- **§2.5:** one `noinline` function summing an `int32` array into an `int64`
  with both adds checked, timed by `clock_gettime` around the call, best of 9,
  10 processes, at `-O2 -fwrapv` for C and `-O2` for IR. The IR check is:

```llvm
%sum = call { i64, i1 } @llvm.sadd.with.overflow.i64(i64 %acc, i64 %x)
%value = extractvalue { i64, i1 } %sum, 0
%over = extractvalue { i64, i1 } %sum, 1
br i1 %over, label %trap, label %ok

trap:
call void @yo_ovf_trap()
unreachable
```

- **R figures:** `grep -c` under `src/codegen` for each construct;
  `.github/workflows/release.yml` for the bundle; `scripts/install.sh` and
  `docs/en-US/INSTALL.md` for the requirement.
