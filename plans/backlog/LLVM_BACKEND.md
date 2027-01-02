# The LLVM backend: the default before v0.3.0, with the C backend kept

**Status: BUILT, and the default on Linux, macOS and Windows. The C backend stays (`--backend c`), and the WebAssembly targets use
it. Decided 2026-12-25; the plan below was written before the work. The maintainer decided the three points that were open. The design adviser
audited the proposal of PR #2738 again and wrote this plan under the standing instruction to take the adviser's
recommendation on a design matter; the ruling and its reasons are
[`VERDICTS-137`](../verdicts/VERDICTS-137-llvm-is-the-default-backend-and-c-stays.md). Registry rows:
`LLVM_BACKEND.LB-D1` to `LB-D10`.** §12 lists what the maintainer may want to overturn.

> **The maintainer, 2026-12-25:** "Please take over the PR 2738 and do a thorough audit on LLVM backend again. I would
> like to make it the default backend while still maintaining the C backend, like Zig. And I also would like to have it
> shipped before v0.3.0 so please also plan it and update the ROADMAP.md."

> **The maintainer, 2026-12-29:** "Lets make sure the roadmap has Windows using llvm backend by default as well before
> v0.3.0"

The second sentence overturns row 2 of §12: Windows was allowed to flip after v0.3.0, and now v0.3.0 waits for it.

So three things are not open: LLVM becomes the default, the C backend is maintained, and it ships before v0.3.0. This
document is how, in what order, and what it costs and moves.

**M** marks a figure measured for this plan on 2026-12-25 (machine L: WSL2, Ryzen AI Max+ 395, loaded; clang 18.1.8 to
22.1.8, zig 0.16.0, emscripten 4.0.12; the Mac mini for Apple clang 21.0.0). The commands and the raw tables are in
the coordination log `coord-logs/v94/llvm/measurements.md`, and §11 says how to repeat each. **R** marks a fact read
from the tree at `origin/develop` `c2eb64adf8` or from a named source. *Judgment* marks an assessment: every size and
every date in this file is one. Nothing was built.

The first draft of this file was a proposal by another tool, for an optional backend after v0.2.99. Its probes of
clang, gcc and the sanitizer link, and its overflow-check timings, are kept in §11 with their source. §10 lists what
it had wrong.

Touches: LOWERED_IR.L-D1, LOWERED_IR.default, TARGET_TRIPLES.rust-triple, PROOF_KERNEL.K-D13

`L-D1` gains a reader. `L-D7`'s fixes-only rule for the old emitter ended with that emitter in v0.2.99; a second reader
of the form never fell under it (LOWERED_IR §16). `default` is kept: the C printer writes what LLVM's leaves. `rust-triple` is kept: the backend is a flag, never a triple. `K-D13` is kept, without
the freeze it amended (`AGENTS.never-freeze`).

## 1. The decisions

| # | Question | Decision |
| --- | --- | --- |
| LB-D1 | What ships, and when? | **LLVM is the default backend before v0.3.0, per target and by gate (§7), and the C backend stays a maintained backend with jobs of its own (§7.3).** v0.2.100 flips Linux and macOS, and v0.2.101 at the latest Windows: v0.3.0 waits for all three (*amended 2026-12-29*). `wasm32-wasip1` stays on C until its own gate after v0.3.0, and `wasm32-unknown-unknown` prints IR from its first day (*amended 2027-01-01*, VERDICTS-140) |
| LB-D2 | How does `yo` produce LLVM input? | **It writes LLVM IR text, and a clang driver compiles it.** LLVM is never linked into `yo`. The text is a subset that clang 17 to 22, Apple clang from 16 on and `zig cc` read (M), with a table for the spellings that differ by version. A bitcode writer behind the same writer interface is the named fallback, with its triggers (§3.2) |
| LB-D3 | What is replaced? | **One function body at a time.** An IR-printed function has the symbol, the C ABI signature and the layouts of the C that the C backend prints for it. So the backends mix function by function inside the chunked-emission layout: the shared header and chunk 0 stay C, and a chunk's bodies may be IR (§3.1) |
| LB-D4 | Who knows a layout? | **Yo computes it, and the C compiler checks it.** `layout_of(type, triple)` by C's rules; the C backend prints one `_Static_assert` per type and field, so every C compile of every CI leg checks the engine. What only C defines (an extern type, a type of the runtime's header) is asked of clang once and cached (§3.3) |
| LB-D5 | Who knows the C ABI? | **Yo lowers each C prototype itself, and clang checks every one.** Four families of rules. clang prints the lowered signature of any prototype for any triple on one machine with no sysroot (M: seven tried), and that is the oracle, on every prototype of the corpus (§3.4) |
| LB-D6 | What stays C? | **Everything only C can say.** The runtime templates, mimalloc, every name of a `c_include` (a macro, an inline function, a renamed symbol), a varargs body, the `main` wrapper. They are in the C unit, which the C backend's own printers write (§3.5) |
| LB-D7 | Undefined behaviour? | **The printer writes no flag, attribute or `unreachable` whose condition it has not established.** Each one it ever writes is a row of §3.6 with its proof and its switch |
| LB-D8 | What of the facts C cannot say? | **None before v0.3.0.** `noalias`, `dereferenceable`, `!range` and `llvm.assume` are worth having (M: 3.1x on a struct updated through `&mut`), and each rests on the borrow checker or the prover being right. They come after B4 has decided for a release, each behind its own gate (§3.7) |
| LB-D9 | A machine without clang? | **An error that names the two remedies, never a switch of backend.** The default backend is a function of the target alone. *Amended 2026-12-25:* Yo bundles its own clang and lld, the default driver ([`BUNDLED_TOOLCHAIN`](BUNDLED_TOOLCHAIN.md), VERDICTS-138); "no toolchain is bundled before v0.3.0" is deleted |
| LB-D10 | When does it start? | **Now, beside the YIR campaign, as a reader of the form** with the status KY has (LOWERED_IR §16). It is one step behind the C printer and in no gate of the campaign. YIR gains four things while its lanes are open (§4) |

## 2. What "like Zig" means

Read from Zig's repository and release notes (R; §11 has the sources).

| | Zig | Yo, by this plan |
| --- | --- | --- |
| Which builds use LLVM | Release builds, and Debug where no backend of its own is ready. Since 0.15.1 its own x86_64 backend is the Debug default, except on NetBSD, OpenBSD and Windows | Every build of a flipped target. Yo has no backend of its own and plans none |
| How LLVM input is made | Its own writer: "Zig now generates LLVM bitcode module files directly and then passes those to LLVM" (0.12.0). A compiler built without LLVM "can still produce `.bc` files", to be compiled "via separately installed Clang" | Its own writer of IR text, compiled by a separately installed clang. Text first, because it can be read, diffed and verified by `llvm-as`; bitcode is the fallback (§3.2) |
| Is LLVM linked in | Yes today, and the plan is to stop: "make the main zig executable no longer depend on LLVM, LLD, and Clang libraries" (issue 16270, open). The reasons given: a compiler that only a C compiler is needed to build, a binary of 5 MiB in place of 150 MiB, fewer problems with distributions | Never. `yo` stays a program that `yo.c` and any C compiler build |
| What the C backend is for | The bootstrap: `cc bootstrap.c` builds a `zig2` with no LLVM in it. And a target LLVM lacks | The bootstrap (`yo.c`, the seed chain, CI's cross-emit), gcc, the two wasm targets, and the C unit of every LLVM build |
| How the C backend stays working | Every build from source goes through it | The same, and §7.3: every LLVM build compiles C that the C backend's declaration printers wrote, the twin compilers compare the two on every battery, and one workflow runs the suite through C |
| What Zig gave up | A build without LLVM lacks "Release mode optimizations", the "Ability to compile C, C++, Objective-C, and Objective-C++ files", the "Ability to provide libc when cross-compiling" and more. Each release is tied to one LLVM (0.15.1: LLVM 20.1.8) | Without a clang the default backend does not run, and `--backend c` with gcc does. Yo is tied to a range of clang versions, not to one, and pays for that with the version table |
| The toolchain in the download | clang, lld and libc for every target in one binary | Not in this plan's releases (§3.9) |

What fits Yo: the writer of its own, the separate clang, the C backend as the bootstrap, and a default that follows
gates. What does not: linking LLVM (Zig is leaving it), a backend of Yo's own (nobody asks for one), and the bundled
toolchain as a condition of the flip (macOS and Windows users have a clang already, §3.9).

## 3. The design

### 3.1 The unit: a body, inside the chunked layout

[`CHUNKED_C_EMISSION`](../reference/CHUNKED_C_EMISSION.md) already splits a program (R: `src/codegen/chunk-assembly.yo`):
one shared header (the headers, every type declaration, every prototype, and the helpers that are `static` in each
unit), chunk 0 (module-level variables, the runtime, the `dyn` scaffolding, the `main` wrapper), and chunks of function
bodies whose prototypes are external. **The LLVM backend is that layout with the bodies printed as IR.** The header and
chunk 0 stay C and are "the C unit".

This needs one rule, LB-D3: for the same YIR body the IR function and the C function are interchangeable at link time.
The same symbol name (from `functions/declarations.yo`, shared), the same signature after the C ABI (§3.4), the same
size, alignment and offsets for every type (§3.3).

What the rule buys:

- **`auto` from the first day.** The per-function switch of LOWERED_IR (`YO_EMIT_VIA`) gets a third printer: IR, else C
  from YIR, else the tree emitter while it exists. A body the IR printer lacks is printed as C and counted, by printer
  and by reason. The whole compiler builds through the backend while the count falls, which is how the campaign
  converges its own printer.
- **The printer prints bodies only.** Globals, constant data, the `dyn` tables and wrappers, constructors, the drop
  glue and the `main` wrapper are printed by `functions/` and `types/` as C today (R), and they stay so until a
  measurement says one should move (§3.8).
- **Bisection is the same switch** (§7.4).
- **An exported symbol and a callback mean the same** under both backends.

**What the mixing does not cover:**

| Not covered | Why | What is done |
| --- | --- | --- |
| A function that is `static` or `static inline` in the shared header: the counts of a cell (`__yo_incr_rc`, `__yo_decr_rc`), `__yo_drop_<T>`, the constructors, the `dyn` wrappers, the atomics (R: the header keeps a copy in every unit) | An IR chunk includes no header, so it has no copy | In an LLVM build chunk 0 defines each one an IR body calls once, with hidden visibility, and the IR declares it. It is inlined under ThinLTO (M: none of three C helpers was left as a call in an IR function) and is a call without it. The hot ones are then written in IR (§3.8) |
| A runtime entry that is a macro over a type name | A macro is no symbol | It gets a C function for each type it is used at, in the C unit, or the printer writes it in IR. The table of R3 (§4) says which entries these are |
| A name of a `c_include` | It may be a macro (`errno`, `EAGAIN`, `atomic_load`), an inline function, or a symbol the header renames (`stat` on x86_64 macOS) | Always through the C unit (§3.5). An `extern("c")` name is a symbol and is called directly |
| The two wasm targets | Mixing works there (M: `emcc main.c helper.c w.ll`, with and without ThinLTO, runs), but an indirect call traps when the function type differs at all, and nothing gates the 32-bit layout or the wasm32 ABI yet | They stay on C until their own gate (§3.10) |
| Sanitizer builds | ASan and TSan instrument an IR function only if it carries the attribute (M); UBSan has no pass over IR at all (M) | The printer writes the attributes, so a mixed build is instrumented in both halves for ASan and TSan. UBSan sees only the C-printed functions: `ubsan.yml` stays a job of the C backend, and the printer has a self-check mode for IR (§3.8) |
| Source-based coverage (`-fcoverage-mapping`) | The C front end writes the map (M: nothing over IR) | gcov-style coverage works from debug locations (M). Yo has no coverage command today (R), so nothing is lost |
| An optimized build without LTO | A helper of the C unit is then a call from IR | Optimized LLVM builds link with ThinLTO, as chunked builds do today |

### 3.2 The interface: text, to a clang process

| Option | For | Against | Ruling |
| --- | --- | --- | --- |
| **IR text to clang** | A person and a model can read it; `llvm-as` verifies it; a type error is reported with its line (M: `err.ll:17:17: error: '%i' defined with type 'i64' but expected 'i32'`); the writer is small | LLVM promises nothing of the text: "The textual format is not backwards compatible... there are no specific promises" (R: Developer Policy) | **Chosen** |
| Our own bitcode writer | The only promise LLVM makes: "The current LLVM version supports loading any bitcode since version 3.0", and a newer release "cannot miscompile" older bitcode (R). Zig does this | A bit-stream writer with abbreviations, and the metadata records for debug information: about 3,000 to 5,000 lines (*judgment*). Nothing a person reads. Debug metadata "is currently dropped during upgrades" (R), so the promise does not cover what needs it most | The fallback |
| libLLVM linked into `yo` | No text, no process | `yo.c` no longer builds with any C compiler; each release tied to one LLVM; a dependency of more than 100 MB in the seed chain; Zig is removing exactly this | **Rejected**, as [`DIRECT_WASM_BACKEND`](DIRECT_WASM_BACKEND.md) §2 rejected it |

**The writer is an interface, the text is one serializer.** The printer calls `emit_load`, `emit_call`, `emit_br` and
gets value ids back; nothing above the writer formats a line. A bitcode serializer can then replace the text without a
change to the printer. It is built when one of these happens: a clang release reads the subset differently and the
version table cannot express it; the table passes about twenty rows; or reading text is measured as a real share of
the compile. The first measurement of that share (§3.8): text costs over bitcode 1.6% of an `-O2` compile (24 to 26 of
1,600 billion instructions, 1 to 2 s for the whole compiler), 4% of the ThinLTO compile step, and 16% of an `-O0`
compile from text (20 of 125, about 1 s).

**The subset.** Opaque `ptr`, integer and float types, arrays and literal structs only where the C ABI passes or
returns one, `alloca`, `load` and `store` with explicit alignment, `getelementptr i8` with a byte offset, the
arithmetic and comparison instructions with no flag, casts, `call`, `br`, `switch`, `ret`, `unreachable` after a call
that does not return, `llvm.memcpy`, `llvm.memset`, the `with.overflow` intrinsics, `llvm.trap`. No `nsw`, `nuw`,
`inbounds`, `noalias`, `!tbaa`, `undef` or `poison` (LB-D7). **No named struct type and no typed field index:** a
field is a byte offset from §3.3, and a local is an `alloca` of bytes with its alignment. That leaves one layout
authority in place of two, and it costs nothing (M: at `-O2` clang's own typed field access is printed as the same
`getelementptr i8`, and the byte `alloca` is split and removed as the typed one is).

**The version table.** One conservative text, with atomics, thread-local storage, line metadata and a varargs call
in it, was read by LLVM 15, 17 and 18 to 23 (M): eight major versions. What is newer is refused by an older reader
with an error that names the construct (M): `getelementptr inbounds nuw` before 19, `captures(none)` before 20, the
one-argument `llvm.lifetime` of 22 before 22, and the debug records (`#dbg_value`) that clang 19 writes, by 18. So
the printer writes the old spelling wherever every reader takes it, and a spelling that must differ is a row keyed by
the clang it will hand the file to (the driver already asks each compiler for its version). In `text.yo` the table is
`SPELLINGS`: every intrinsic and attribute the text names, each with one row from the floor (clang 17) on. No row for a newer clang
exists, because none was needed (M: clang 18.1.8, 19.1.7, 20.1.8, 21.1.8 and 22.1.8 read one text that uses every
instruction the writer has, at `-O0` and `-O2`, and the program gave C's answers; `zig cc` 0.16.0 too).

**What the measurement says of bitcode.** The promise runs one way. Bitcode written by LLVM 15 was read by 15, 17 and 18
to 23; bitcode written by 21 was refused by 18 (`Unknown attribute kind (102)`) (M). So the fallback, if it is built,
writes the dialect of the oldest supported LLVM, as the text does.

**The triple and the data layout.** clang replaces a different triple with a warning and a different data layout
**silently** (M: `p:32:32` on x86_64 gave rc 0). So the printer writes neither line and passes `--target`. That the
IR was written for the layout clang will use is checked by §3.3's oracle, not by clang.

**What stays true of the bootstrap.** `yo.c` is printed by the C backend and builds with any C compiler, as today. The
seed chain needs no clang: a seed builds the tree through `--backend c` on any host, and CI's cross-emit for the
native legs is C. The release binaries are built through C until a gate of their own (§8, v0.2.101).

### 3.3 Layout

**Landed for v0.2.94: `src/layout/`** (`shape.yo`, `layout.yo`, `c-unit.yo`), the first three points below. It is not
under `src/codegen/`, because the evaluator's `size_of` is to read it too. Until then `get_size_of_type`
(`src/types/utils.yo`) stays a second model, which the oracle compares with the first. Without a shape so far: an
`io.async` state machine and its frame (A3) and a `Dyn` vtable.

The C compiler laid out every type before, from the declarations `types/generation.yo` prints, and a YIR constant may
be `size_of(T)` left for it.

- **`type_shape(type)`** lifts what `types/generation.yo` decides while it prints into data: the fields in order, an
  enum's tag type and payload union, the dummy byte of a zero-sized type, the array wrapper, a fat pointer's two
  words, the `Dyn` pair, a cell's header. Both type printers read it. The C printer keeps printing the same C (the
  gate of that PR is byte-identical C).
- **`layout_of(type, triple)`** applies C's rules to a shape over a table of scalars per triple: size, alignment,
  offsets. The table has the traps: `long` (32 bits on Windows), `long double` (a different type on almost every
  triple), 128-bit integers, `usize` on wasm32.
- **The oracle.** Behind a knob, then always in CI, the C backend prints
  `_Static_assert(sizeof(T) == n && _Alignof(T) == a, …)` and one `offsetof` per field. A wrong engine is then a C
  compile error on the leg whose triple it is wrong for: Linux, musl, macOS, Windows, arm64, both wasm targets. This
  starts in v0.2.95, weeks before an IR function runs. (M: the compiler's own C declares about 13,800 structs, and
  20,000 such asserts of size and alignment over its types added 1.3% to `clang -fsyntax-only` of it, 0.1 s.)
- **The facts probe** (`src/codegen/llvm/probe.yo`). An extern type (`FILE`, `struct tm`, `pid_t`), a struct adopted
  under a `c_type` spelling and a type of the run time (its mutex, its atomics) have the layout the header gives them.
  `yo` asks the C compiler once per program: one C file that begins with the includes and the run time's declarations
  as they stand in the program's own C, then for each type one array (`sizeof`, `_Alignof`, its kind from `_Generic`,
  and the size and `offsetof` of each field the program declares) and one function that returns it. It is compiled to
  IR (`clang -S -emit-llvm`), of which the arrays and the `define` lines are read: a floating-point number in the
  return type says that C passes some of the type in such a register, which no size tells. A type C refuses (an
  incomplete struct) is left out and the rest are asked again. The answer becomes the type's shape, so `layout_of` and
  the ABI treat it like a type of the language; bytes that no declared field covers are integers in it. The program's
  body stays C, counted, for a type C says too little of: an aggregate of at most 32 bytes with a floating-point
  number that no declared field names, one aligned to more than 8 bytes, a field whose declared size is not C's. The
  answer is kept in the shared cache under the compiler, the flags and what the preprocessor makes of the file, so a
  changed header asks again. (The first measurement: one array, the same line from clang 18, 21, 22 and `zig cc`, 0.2
  to 0.4 s on a loaded machine.)

So `--emit-llvm` needs a clang at emission time for a program that lays out a C type, where `--emit-c` needs none.
That is accepted: Zig's `@cImport` needs the headers at compile time for the same reason.

### 3.4 The C ABI

"Raw IR does not inherit clang's calling-convention and struct-passing decisions" was
[`CODEGEN_PERFORMANCE`](CODEGEN_PERFORMANCE.md)'s reason against a backend, and it is the cost of LB-D3. Yo functions
take and return structs by value in C today (R). One prototype, five lowerings (M, clang 22, `adviser/abi.c`), for
`S12 f(S12 a, Str s, bool b, int8_t c)` with `S12` as `{ int64_t; int32_t; }` and `Str` as a pointer and a `size_t`:

| Triple | What clang declares |
| --- | --- |
| `x86_64-unknown-linux-gnu` | `{ i64, i32 } @f(i64, i32, ptr, i64, i1 zeroext, i8 signext)` |
| `aarch64-unknown-linux-musl`, `aarch64-pc-windows-msvc` | `[2 x i64] @f([2 x i64], [2 x i64], i1, i8)` |
| `aarch64-apple-darwin` | `[2 x i64] @f([2 x i64], [2 x i64], i1 zeroext, i8 signext)` |
| `x86_64-pc-windows-msvc` | `void @f(ptr sret(S12), ptr, ptr, i1 zeroext, i8)` |
| `wasm32-wasip1`, `wasm32-unknown-emscripten` | `void @f(ptr sret(S12), ptr byval(S12), ptr byval(Str), i1 zeroext, i8 signext)` |

- **Four families of rules**: System V x86-64 (a class per eight bytes, a count of free registers, `byval`), AAPCS64
  with its Darwin and Windows variants (16 bytes, homogeneous float aggregates), Windows x64 (1, 2, 4 or 8 bytes by
  value, else by pointer), wasm32. Yo's types are a small part of C's: no bit-field, no vector, no C++ class.
  *Judgment:* 1,200 to 2,000 lines. The anchor: rustc's files for the same four families are 270, 201, 70 and 81
  lines, with 956 shared (M: counted in rustc 1.99). The cases that bite are in the measured table of 14 shapes: an
  empty struct is nothing everywhere and an `i32` on Windows x64; `{char[3]}` is an `i24`; System V passes the last
  two of five 16-byte structs by `byval` when the registers run out.
- **The oracle is clang, on every prototype.** The shared header's types and prototypes, with the builtin headers only
  (`-ffreestanding -nostdinc -isystem <resource dir>`), compile for any triple on one machine with no sysroot (M: the
  seven triples above from the Linux box). The script takes the address of each function, reads clang's `declare`
  lines and compares the types and the ABI attributes (`sret`, `byval`, `zeroext`, `signext`, `alignstack`) with the
  printer's. It runs in CI over the compiler (M: about 44,000 functions), std and the suite for every triple Yo ships or tests (ten; x86_64 macOS is the one family not tried).
- **What it does not see** is a shape no test has. So the check is also a mode of the driver (`YO_ABI_CHECK=1`), on
  in every CI job, and cheap enough to leave on for a release build of a program with `extern` or exported functions.
- **Varargs.** A call of a C variadic function is an IR call with the variadic type, and the arguments are promoted as
  the FFI manual says (R). A Yo function that *reads* a variable argument list (`VaStart`) keeps its body in C:
  `va_arg` is the C front end's work on most targets.
- **`asm`.** Yo's `asm` is Rust-shaped (`{0}`, register classes; R: `src/codegen/exprs/asm.yo`), and rustc lowers the
  same shape to LLVM's inline assembly. The printer translates it; until then a body with `asm` is printed as C by
  the switch. `global_asm` is module-level and stays in the C unit.

### 3.5 The C unit and the boundary

| Thing | Today | Under the LLVM backend |
| --- | --- | --- |
| The runtime templates (R: 18,015 lines of C in seven `runtime*.yo` files, one OS each) | emitted into the program | unchanged, in chunk 0 |
| `vendor/mimalloc` (R: 55 C files) | compiled from source | unchanged. An allocation entry point is declared in IR with what its header says of it (`noalias` on the result, the size parameter) |
| A `c_include` function (R: 27 sites in 23 std modules; "Yo emits no prototype for a `c_include` function — the header's is the only one", FFI manual) | the name, as C text | a function of the C unit whose body is the call as C spells it. IR calls that. Inlined under ThinLTO, a call without it (M: with ThinLTO only `getc` and `__errno_location` were left of three such functions, and `EAGAIN` was an immediate in a compare) |
| A C object (`errno`, `stdout`, `EAGAIN`, `SIZE_MAX`) | the name, as C text; in YIR an ordinary `global` local told apart by its name | a getter in the C unit, and an address function when the body stores to it or takes its address. Needs A1 (§4) |
| A `Foreign` cast (to or from an extern type whose class the body does not know) | C's cast | a function of the C unit |
| An `extern("c")` function | a prototype and a call | a `declare` and a call, lowered by §3.4 |
| An `extern("Yo")` runtime symbol, a `RuntimeFn` | a call, or C spelled inline | a call when it is a function; R3's table says which are macros |
| An exported function, a callback handed to C | a C function | the same symbol and signature, by LB-D3 |
| Struct passing per triple | the C compiler | §3.4 |
| Thread-local storage, atomics | `_Thread_local`, `_Atomic` and the generic macros of `<stdatomic.h>` | module-level variables stay in chunk 0 behind their accessors; an atomic operation of std is a `c_include` name, so it goes through the C unit until the printer writes `atomicrmw` and `cmpxchg` (§3.8) |
| `main` | the C wrapper | unchanged, in chunk 0. On wasm clang's C front end names it `__main_argc_argv` (M: an IR `@main` linked by `zig cc -target wasm32-wasi` fails at run, `@__main_argc_argv` runs there and under `emcc`), one more reason it stays C |

### 3.6 Undefined behaviour

In C the emitter turns C's undefined behaviour off with `-fwrapv` and `-fno-strict-aliasing`. In IR nothing is
undefined unless the printer writes it so, and a wrong flag is a miscompile with no sanitizer behind it (M: UBSan does
nothing to IR). So:

- An operator is written with no flag. `Add` wraps. A check is a `with.overflow` intrinsic or a comparison, then a
  branch to a block that calls the panic function; `unreachable` follows only a call that does not return.
- An n-way `branch` on a tag has a default that traps, not `unreachable`.
- No `undef` and no `poison` is written. `Zeroed` is `zeroinitializer`. A local is an `alloca` and is stored before it
  is loaded, which the validator's rules say of the body; a knob zeroes every `alloca`, so a body that breaks the rule
  behaves the same on every run.
- Every `load` and `store` states the alignment `layout_of` gives. A float-to-integer cast is the saturating intrinsic
  (the language says so; R: `docs/en-US/SYNTAX.md`). A shift and a division sit behind their checks.
- No lifetime marker, except under ASan (§3.8).
- No `contract` or other fast-math flag: a floating-point operator rounds once per operation, as in Rust, and a fused
  result comes only from `mul_add`. The C path did not keep this when the plan was written (M: clang's default
  `-ffp-contract=on` fuses `((a * b) + c)` into one `fmadd` on arm64 and leaves it alone when a temporary stands
  between the steps, so 0.1 * 10.0 - 1.0 is 5.6e-17 one way and 0 the other). The C backend gets `-ffp-contract=off`
  in v0.2.94; without it the two backends, and the two C printers, would print different numbers from one body.

**Each thing beyond this is a row here before it is written**, with what establishes it:

| Written | Established by | From |
| --- | --- | --- |
| `nounwind` on every function | a panic ends the process; nothing unwinds (`ERRORS_AS_VALUES` E-5) | the first printer |
| `noreturn`, `cold` on the panic entry | its definition | the first printer |
| `uwtable` on every definition, on Windows | the x64 and the arm64 ABI: the system walks a stack through these tables, and takes a function without one for a function without a frame (M: 3 frames found of 26 on x64, §9). `llvm-body.test.yo` checks that each definition has it | the Windows probe, v0.2.97 |
| `sanitize_address`, `sanitize_thread` | the build's flag | the first printer |
| `"frame-pointer"="all"` or `"non-leaf"` on every definition, on macOS and in a sanitizer's build | what clang gives C there. `-fno-omit-frame-pointer` does nothing to IR, and a stack is walked by the frame pointers: without them the caller of a fault was missing from AddressSanitizer's report on macOS arm64 (M: run 53230709751). `llvm-body.test.yo` | the macOS rehearsal, v0.2.100 |
| `zeroext`, `signext`, `sret`, `byval` | the C ABI, checked by §3.4's oracle | the first printer |

Everything in §3.7 becomes such a row when its time comes.

**What C refused, and IR does not.** `-Werror=incompatible-pointer-types` stopped the build when the evaluator gave a
call the instance of another type: one struct's address where another's belongs. In IR every pointer is `ptr`, so the
same fault is a program that runs and is wrong (`101 101` for `101 102` with v0.2.98 and `--backend llvm`). And C
never refused a number of another type: it converts, on both routes. `src/codegen/yir/agree.yo` gives the check back,
stricter. It asks once for each lowered body, before either printer writes it, that each value and the place it goes to
have one type: a store, a field, an argument, a result, a new reference, a function taken as a value, the data of a
constant, the parameters of the body itself. Types are compared by their names in C, so by what the program is made of
and not by shape, through pointers, the length of an array and the signature of a function; a call against the
signature of the function that it really calls. A dropped `const` is a difference; `void*` is none; a slot that hides
its type (`Impl(...)`, a closure trait, a future) is let pass. The end is E1511 at the line of the program. The check of
the check is clang: each program that it refuses for its types through C has to be refused here first.

**Unwind tables.** A function with `nounwind` and without `uwtable` gets none (M: clang 21.1.8 for x86_64 Linux writes
no `.eh_frame` for the writer's text, and writes one for the same text with `uwtable` and for C). The writer adds the
attribute on Windows, with debug information and under a sanitizer. Whoever needs a backtrace in another build adds it.

### 3.7 Speed: what was missed, and why it waits

The proposal said "performance is not a reason", from one loop. Measured again over six kernels (M, §11):

| Fact | Yo has it from | Worth (M) | What it needs to be sound | When |
| --- | --- | --- | --- | --- |
| The overflow check as an intrinsic | the `check` statement | today's helper costs 1.5x to 2.0x over the intrinsic; the intrinsic is `__builtin_add_overflow` exactly (byte-equal machine code) | nothing | with the printer. The C backend may not use the builtin: its rule is C11 with no GNU extension (R: `c-codegen.instructions.md`) |
| `noalias` on an exclusive `&mut` parameter | the borrow checker | **3.1x** on three fields updated through `&mut`. Nothing on sum, copy and matrix, where clang writes a run-time overlap test, and the code halves there. C's `restrict` gives the same 3.1x | the checker being right: an alias it missed becomes a miscompile, where today it is a bug that still runs as written. Raw pointers in `unsafe` need a written rule. rustc kept this off for years because of miscompiles in LLVM and turned it on in 1.54, "as previously known miscompiles have been resolved" (R: rust-lang/rust 82834) | after B4 has decided for a release with no open S1 in its classes; a twin run with and without it on every battery; a registry row for the `unsafe` rule. **Not before v0.3.0** |
| `noalias readonly` on a `&T` whose type holds no cell | the same, and the walk for `UnsafeCell` | not measured | the same | the same |
| `dereferenceable(n) align a` | a reference is never dangling | let one loop be vectorized, and it was *slower* at SSE2 | the same | the same, on a measurement per program |
| `!range` on a tag or a `bool` load | the type | removed a tag test | no safe code writes another tag; a rule for `unsafe` | the same |
| `nonnull` | the type | nothing in any kernel | the same | with the others |
| `llvm.assume` where a proved check was erased | the kernel's proof (PROOF_KERNEL KE) | not measured | the proof being right; KE's nets N1 to N8 | after KE has held for a release; its own flag |
| `nsw` after the operator's own overflow check | the check | LLVM already deletes `i + 1` under `i < n` (M) | the check dominating | low value; not planned |

So IR does add speed that the C path cannot have without `restrict` and its own undefined behaviour, and every piece
of it turns a hole in the checker into a miscompile. With 11 S1s open on 2026-12-23 (R: the roadmap of that day) that
is not for the release that starts the 0.3 surface. [`CODEGEN_PERFORMANCE`](CODEGEN_PERFORMANCE.md) CP1a (`restrict`
in the emitted C) is replaced by the `noalias` row above, and CP0 measures both backends.

Not planned, and noted so nobody derives them again: LLVM's coroutine intrinsics in place of the frames pass (the
frame is laid out after optimization and is smaller, and the two backends would then have different frames),
`musttail`, and type-based alias metadata (Yo has no rule that would make it sound).

### 3.8 Debug information, sanitizers, LTO, parallel builds, compile time

- **Debug information is the printer's.** `-g` adds nothing to IR without metadata (M: no `.debug_line`). YIR has what
  is needed (R: a token with module, row and column on every statement, a declaration token and an owning region on
  every local). Rung 1: `!DICompileUnit`, `!DIFile`, `!DISubprogram`, `!DILocation`, which give line tables,
  breakpoints and Yo positions in sanitizer reports (M: `#0 … in read_at /src/dbg.yo:3:5`; gdb stops at
  `break m.yo:4` and prints a backtrace with Yo lines; about 150 bytes of text per function, 51 per distinct position
  and 10 per instruction).
  Rung 2: named locals with
  scalar and pointer types. Rung 3: aggregate types from `type_shape`. The flip needs rungs 1 and 2. The C path's
  `#line` shows C-level variables under mangled names today, so rung 2 is not a loss. **Written** for v0.2.98, the three
  rungs (`debug.yo`), when `-g` is asked: DWARF, and CodeView for the MSVC targets. A local that is in no slot of its
  frame, as a parameter passed by address or a local of a task, gets a slot with its address, and the debugger reads
  through it. `scripts/check-debug-info.sh <yo>` tests breakpoints, callers, locals and fields in gdb or lldb, and the
  lines of an ASan report. *Not written: a Yo enum is shown as its tag and its union, not as its active variant.*
- **ASan and TSan**: the attribute on every function when `--sanitize` asks (`src/sanitizer.yo`; M: without it the
  overrun and the race are missed with rc 0; with it both are caught). Under ASan the printer also writes
  `llvm.lifetime.end` at each `storage_dead` (M: ASan then reports `stack-use-after-scope`, and without the marker it
  does not). So use-after-scope tests the lowering's storage ends on every run, which no test does today. *Not written
  yet: a local of a loop's body is assigned again after its end, so its storage needs a `llvm.lifetime.start` too, and
  YIR states no point for one.*
- **UBSan**: none over IR. The overflow, shift, bounds and division checks are YIR's own and are always on. For the
  rest the printer has a **self-check mode** (`YO_IR_CHECK`): before a `load` or `store` through a computed pointer it
  tests null and alignment and traps. **Written** for v0.2.98 (`Writer.self_check`), for `memcpy` and `memset` too; the
  job `checks` of `backend-llvm.yml` runs the suite with it. `ubsan.yml` stays on the C backend, where it
  checks the lowering both printers share.
- **LTO across the C unit** works (M: ThinLTO and full LTO inline C helpers into an IR function; with GNU ld and the
  plugin too; `zig cc -flto` too).
- **`alwaysinline` is for what is small.** LTO brings both halves together, and then an attribute on one function forces
  copies along every path of calls. The step of a task had it until v0.2.98: a step holds a copy of each of its waits, a
  wait has the child's step in it, and the trees of tasks in the compiler came to 723 million lines of IR. The link took
  more than 28 GB. A step has the attribute now when it is a wrapper with one wait (`wraps_a_wait`, `suspend.yo`), as in
  C, and each wait is one call. The CLI case `backend-llvm-copies-no-tree-of-tasks` holds it.
- **Parallel and incremental builds** are the chunked layout as it is: N IR files, one clang each, the object cache
  keyed by content, a ThinLTO link. IR splits as C does (M: the compiler's bitcode cut in 8 by `llvm-split` compiles at
  `-O2` in 863 billion instructions in all against 1,564 whole, because no inlining crosses the pieces; the longest
  piece is 205, 27 s of CPU). The chunked C was not measured beside it.
  [`PARALLEL_COMPILATION`](PARALLEL_COMPILATION.md) is not changed. **Written** for v0.2.98 (`units.yo`): the module is
  split as text, by the name or the Yo module of each function, as the C is. Nothing in a unit counts across the units,
  so an edit changes the units it is in: a constant is named by what it holds and is private to each unit, a static is
  one hidden object, the debug information is numbered from the unit's own first use, and a function of the C unit is
  named by its text. *Not repeated yet: the attribute `static` that a C unit keeps for a function that only it calls.*
- **What moves from C to IR after the first printer**, in the order measurement gives: the counts of a cell and the
  panic entry (hot, and calls without LTO), constant data, the `dyn` wrappers, atomics, the drop glue. Each is a
  printer of its own, with the C twin kept for the C backend.
- **Compile time.** At `-O2` IR saves 1 to 3% of the C compile (with ThinLTO, nothing as text and 4%
  as bitcode). At `-O0`, the default of `yo compile` (R), it saves 22% as text and 35% as bitcode. What
  is saved is the C front end, and at `-O2` that is a small part: C to unoptimized IR is 107 of about 1,610 billion
  instructions. (M: the compiler's own C, 141 MB, for x86_64 Linux, clang 21.1.8 on the Mac mini, two rounds; the IR is
  clang's own from that C. Billions of instructions retired, because CPU seconds moved with the load: at `-O2` they
  changed order between the rounds.)

  | One file, `clang -c` | from C | from `.ll` | from `.bc` |
  | --- | --- | --- | --- |
  | `-O2` | 1,617 and 1,602 (214 to 226 s of CPU) | 1,591 and 1,590 | 1,567 and 1,564 |
  | `-O2 -flto=thin`, without the link | 831 and 834 (103 to 114 s) | 827 and 835 | 797 and 799 |
  | `-O0` | 161 and 162 (18 to 21 s) | 125 and 126 (11 to 12 s) | 105 and 105 (10 to 11 s) |

  The peak of memory is about the same (1.6 to 1.8 GB at `-O2`). The `.ll` is 322 MB, 2.3 times the C; the `.bc` is 59
  MB. **The time `yo` takes to print the text is unknown**, and the text of Yo's own printer will differ from clang's. A
  ThinLTO object made from IR is larger (54.7 MB against 32.1): it keeps the names LLVM gives its new values, which
  clang drops for C input only.

### 3.9 The toolchain

**What changes is smaller than it looks.** `--cc` takes `cc`, `gcc`, `clang`, `zig` and `emcc` (R). On macOS `cc` is
Apple clang. On Windows the compiler is clang with the Visual Studio linker and SDK, or `zig` (R: `INSTALL.md`). On
wasm it is `emcc`, which is clang. So the one user the flip changes is a Linux machine with gcc and no clang, and
`scripts/install.sh` already installs clang there when it finds no compiler (R).

| Compiler | Reads Yo's IR | Measured |
| --- | --- | --- |
| clang 17.0.6 to 22.1.8 | yes | M (mixing, sanitizers and LTO on 21.1.8; the probe line on 18 to 22; the ABI oracle on 22) |
| Apple clang 21.0.0, arm64 macOS | yes, with and without ThinLTO | M (`adviser/hm.ll` on the Mac mini) |
| `zig cc` 0.16.0 (clang 21.1.8 inside) | **yes, by the file's extension** (`x.ll`, `x.bc`); it refuses `-x ir`. Linked for `aarch64-linux-musl`, `x86_64-windows-gnu` and `aarch64-macos` from Linux. `-flto` with IR and C inlines the C. `-g` keeps the IR's lines. TSan links and reports; **ASan and MSan do not link** (Zig ships no runtime for them) | M, by the adviser and again by the measuring agent |
| `emcc` 4.0.12 | yes | M |
| gcc | no | M (the proposal's probe) |

**The rule (LB-D9).** The default backend of a target is a constant of the compiler, the same on every machine. The
driver then looks for a compiler that reads IR, in the order it uses today without gcc. If `--cc gcc` is given, or no
such compiler is found, or the clang is older than the floor, the build stops:

```text
error: the LLVM backend needs clang 17 or newer (Apple clang 16), or zig; found only gcc 14.3.0
  = help: install clang (scripts/install.sh does), or build this program through C: --backend c
```

It never falls back to C by itself: a program must not change its backend because of what is installed.

**The floor is clang 17, and Apple clang 16**, which is made from LLVM 17 (M, 2026-12-31: programs at `-O0` and `-O2`,
with debug information, with AddressSanitizer and as one file without ThinLTO, and 16 test files or directories, `std/collections`
among them). Clang 17.0.6 on Linux and Apple clang 16.0.0 of Xcode 16.0 to 16.2 on macOS run all of them. Clang 15 and 16
read the text too, but refuse the C beside it (`(atomic_bool)false`,
[`issues/2026-12-31-the-c-of-an-atomicbool-does-not-compile-with-clang-16.md`](../../issues/2026-12-31-the-c-of-an-atomicbool-does-not-compile-with-clang-16.md)).
Clang 14 has no opaque pointers and refuses the text.

**The bundle is its own plan** (amended 2026-12-25): the maintainer decided that Yo ships its own clang and lld before
v0.3.0, and [`BUNDLED_TOOLCHAIN`](BUNDLED_TOOLCHAIN.md) holds the design
([`VERDICTS-138`](../verdicts/VERDICTS-138-the-bundled-toolchain.md)). It is a separate piece of release engineering
with its own gate, and the flip does not wait for it. The candidates weighed here were Zig's own download as the toolchain (one file
per host with clang, lld and every libc; nothing to build; no ASan runtime; and Zig intends to move clang out of its
main binary one day) and a clang and lld built per host. The proposal's "the bundle cannot be made from Zig" came from
a wrong flag. Sizes in MB of 10^6 bytes (M, from LLVM's own release binaries of 23.1.5, which hold every target;
Zig 0.17.1 and Rust 1.101.0 from their download indexes, R):

| Host | clang, lld, clang's headers, builtins: stripped | the same, xz | Zig's download, with every libc | `rustc` component, for scale |
| --- | --- | --- | --- | --- |
| Linux x86_64 | 407 | 92 | 57 | 85 |
| Linux arm64 | 456 | 104 | 53 | 70 |
| macOS arm64 | 307 | 64 | 54 | 51 |
| macOS x86_64 | 283 | 66 | 60 | 61 |
| Windows x64 | 206 | 53 | 100 (zip) | 78 |
| Windows arm64 | 188 | 46 | 96 (zip) | 65 |

The first two columns hold no libc: musl adds 3.4 MB packed (R: Alpine's `musl-dev`), macOS needs the SDK, Windows the
CRT and SDK libraries. The sanitizer runtimes add 0.6 to 5 MB (LLVM ships none for Windows arm64). LLVM publishes no
macOS x86_64 build after 20.1.7 (R), so that row is 20.1.7. About a quarter of clang's symbols belong to targets Yo does
not have (M: 43 of 163 MB), and clang and lld each carry their own copy of LLVM, so a build of our own would be smaller;
none was made. Alpine's packages, which share one `libLLVM`, are 112 MB packed.

**Windows and macOS.** The MSVC triples keep meaning MSVC's libraries, linked by clang as today. The macOS SDK is the
user's Xcode tools, as today. Yo ships neither, so no licence question arises in this plan. A later bundle meets two (R,
the texts read on 2026-12-25; not legal advice):

- **Apple.** The Xcode and Apple SDKs Agreement (`apple.com/legal/sla/docs/xcode.pdf`), section 2.7: "unless otherwise
  expressly permitted by Apple in writing, You agree not to rent, lease, lend, upload to or host on any website or
  server, sell, redistribute, or sublicense the Apple Software and Apple Services, in whole or in part". Zig's download
  does hold a `libSystem.tbd` and 613 darwin headers; no statement of Zig or Apple about the `.tbd` was found.
- **Microsoft.** The Windows SDK's list of redistributable files (`learn.microsoft.com/en-us/legal/windows-sdk/redist`):
  the `.lib` files under `Lib\<version>\um` and `\ucrt` "may be distributed unmodified when built as part of your
  program". Headers are not on the list, and the MSVC toolset's own `lib` directory is not on Visual Studio 2022's
  (`learn.microsoft.com/en-us/visualstudio/releases/2022/redistribution`). Zig, llvm-mingw and Rust's `-gnu` target ship
  mingw-w64 in their place, under the Zope Public License 2.1.

### 3.10 Targets

| Target | Flips | Gate | Note |
| --- | --- | --- | --- |
| `x86_64-unknown-linux-gnu`, `-musl` | v0.2.100 | G-L (§7.2) on Linux | the release's musl build already compiles with clang (R) |
| `aarch64-unknown-linux-gnu`, `-musl` | v0.2.100 | G-L on the arm64 leg | |
| `aarch64-apple-darwin`, `x86_64-apple-darwin` | v0.2.100 | G-L on macOS | the Intel leg is the battery's slowest (R: `CI_ONE_HOUR`) |
| `x86_64-pc-windows-msvc`, `aarch64-pc-windows-msvc`, and their `-gnullvm` twins once BUNDLED_TOOLCHAIN S3 has them | v0.2.100, else v0.2.101; v0.3.0 waits for it | G-L on Windows | the largest runtime template (R: 5,808 lines), a second ABI family, `long` of 32 bits. The item with the least known about it, so its first program is run early (§8) |
| `wasm32-wasip1` | after v0.3.0, target v0.3.3 (step WL of DIRECT_WASM_BACKEND §9) | G-L with wasmtime | it stays on C until then. `usize` is 32 bits there, and the layout oracle checks it from v0.2.95 all the same |
| `wasm32-unknown-emscripten` | never | | it stays on C until it is deleted (step E1, VERDICTS-140) |
| `wasm32-unknown-unknown` | from its first day (step W4b) | the floor subset of the suite under node | a new target is born on the default backend. IR text with the wasm import and export attributes links beside C (M, 2027-01-01) |

`--backend llvm` works on a target before it flips, wherever the printer has its ABI family.

**[`DIRECT_WASM_BACKEND`](DIRECT_WASM_BACKEND.md).** Its W3, an encoder of Yo's own, is no longer the route to
WebAssembly without Emscripten: LLVM's WebAssembly backend through clang or `zig cc` is. W0 (the runtime without
Emscripten's POSIX) is still needed for that, and W1's Yo runtime is unchanged. The study stays a record.

**Changed on 2027-01-01 ([`VERDICTS-140`](../verdicts/VERDICTS-140-wasm-without-emscripten-and-the-floor.md)).** The
wasm rows above are that ruling's: Emscripten goes, so G-L for wasm is one triple under wasmtime, and W1's Yo runtime
is void. `emcc` is then no compiler of this backend at all (§3.9's table and E1507's text lose it at E1).

### 3.11 The surface

One flag, one build field, one emit flag, the error of §3.9. No syntax, no type, no std function a program calls.

| Surface | Meaning |
| --- | --- |
| `--backend llvm\|c` on `compile`, `build`, `test` | which printer prints the bodies. Default: the target's (§3.10) |
| `backend` on a build step in `build.yo` | the same. It is a new build builtin, so the seed rule of `AGENTS.md` applies: the builtin first with a CLI case, the `std/build.yo` wrapper when `SEED_VERSION` carries it |
| `--emit-llvm <path>` | writes the IR files and the C unit beside them, as `--emit-c` writes C. Under `--backend c` it is an error |
| `--emit-c <path>` | under `--backend llvm` it is an error that names `--backend c`. It does not switch the backend |
| `--cc` | the driver that compiles what was printed and links: `clang`, `zig`, `emcc`, and `cc` when it is a clang. `gcc` with `--backend llvm` is the error of §3.9 |
| `--sanitize`, `--optimize`, `--emit-chunks` | unchanged in meaning |
| `--line-directives` | the C backend's (`#line`). Under LLVM the debug flag gives debug metadata, and this flag is an error |
| `YO_BACKEND=llvm\|auto\|c`, `YO_BACKEND_C=<names or a hash range>`, `YO_ABI_CHECK`, `YO_IR_CHECK` | the knobs of development, the bisection and the self-checks. `auto` is not a public mode: a public build has no fallback |

**In v0.2.98** the options are public (`src/backend.yo`, `src/backend-options.yo`; the CLI cases `backend-llvm-*` and
`backend-of-a-build-step`). What the table does not say, decided there:

- The option goes before `YO_BACKEND`. `auto` is no value of it.
- The errors have codes: E1507 (the C compiler does not read the IR), E1508 (the target), E1509 (an option that the
  chosen backend has no place for), E1510 (a function that the printer cannot write). Each names `--backend c`.
- Without `--cc` the first of clang, `cc` and zig that reads the IR is taken, then a bundled toolchain that is installed.
  Apple counts its own versions: its floor is 17, which is LLVM 19 (16 is LLVM 17). `--cc gcc` is refused on macOS too,
  where it is Apple clang: the flags of a build follow the name.
- `emcc` compiles for wasm alone, so it is no compiler of this backend until the wasm targets are.
- `--emit-llvm <path>` names the IR file, and the C unit has its name: `<path without .ll>_chunk000.c`. It writes no
  second copy, as `--emit-c-to` does not.
- In a build file it is the field `backend : build.Backend.Llvm` (`.C`, `.Default`) of a step's config.
  `yo build --backend` goes before it for every step.
- A static library is an archive of two objects, the C and the IR, whose shared names end in a mark of the library's own
  ([issue](../../issues/fixed/2026-12-30-a-static-library-is-not-built-through-the-llvm-backend.md)).
- `--sanitize undefined` is refused, since LLVM has no such pass for IR: a check that passes without checking is worse
  than a refusal. `YO_BACKEND=auto` makes C of the whole program for it. The other sanitizers work (§3.8), so
  `yo test --backend llvm` has ASan as with C.

## 4. What YIR gains, while its lanes are open

Read against `src/yir/body.yo` and `src/evaluator/yir-build/` (R). The full text, with the rules for the printer
lanes, is [`LOWERED_IR`](LOWERED_IR.md) §16; this is the list.

| Id | Addition | Why |
| --- | --- | --- |
| **A1** | An extern is named as one in the body: `FnRef` says whether the callee is a Yo body, an `extern("c")` symbol, a `c_include` name (with its header) or a runtime symbol; a C object gets a local kind or a table row of its own | today a C object is a `global` local told apart by looking its name up in the evaluator's registry (`_is_extern_object`), and the header is in no type. In IR a macro is no symbol |
| **A2** | `asm` carries its operands' direction, register or class, modifier, clobbers and options | they are read from the node today |
| **A3** | A frame is data: its header, its frame locals in field order, and each slot's shape | two printers would lay one frame out twice; the slots are C macros over `sizeof` today |
| **A4** | The written meaning of each `prim` and `cast` where the comment implies "as C does" | the C printer inherits it from C; an IR printer writes it, and KY's operator table needs the same sentences |
| **R1** | The C prototype of a function is data from one function | the IR printer lowers that prototype; it invents no convention |
| **R2** | A step maps to a field through the type's field list | the same list feeds `type_shape` |
| **R3** | A runtime entry is a row: C name, signature, macro over a type name or not | §3.1's second row |
| **R4** | The per-function switch picks from a list of printers | §3.1's `auto` |

Sufficient as they are: provenance for debug information, the symbolic `SizeOf`, `AlignOf` and `TypeId` constants,
regions and `graph.yo` (LLVM takes any graph, so no dispatch as regions is needed), `check` as a statement, indexed
steps, statement order as evaluation order.

## 5. The lanes

A lane owns its files. `src/codegen/llvm/` and `src/layout/` are outside Z1 to Z4 of LOWERED_IR §14.7. Sizes
are lines of Yo, *judgment*; the anchor is the campaign's own (its C printer 6,000 to 9,000, its frames pass 5,000 to
7,000).

| Lane | Builds | Owns | Needs | Size |
| --- | --- | --- | --- | --- |
| `ll-layout` | `type_shape`, `layout_of`, the scalar table per triple, the `_Static_assert` oracle and its CI knob. **Landed** for v0.2.94: `YO_LAYOUT_CHECK` on the language suites of every leg, `scripts/check-layout.sh` for every triple | `src/layout/`, `src/codegen/types/layout-check.yo`; `types/generation.yo` prints from the shape, byte-identical C | nothing | 1,045, with its comments and contracts (estimate: 1,200 to 2,000) |
| `ll-abi` | the four families; the script that compares with clang's `declare` lines for every triple. **Landed** for v0.2.96, for all thirteen triples: System V x86-64 (Linux, FreeBSD, macOS), AAPCS64 with what macOS and Windows change, Windows x64 (MSVC, MinGW) and wasm32 (WASI, Emscripten), as `lower_signature` in `abi.yo`. `scripts/abi-oracle.sh` compares them on random shapes, and on every prototype of a program compiled with `YO_ABI_CHECK=dump`. The body printer does not ask for a signature yet | `src/codegen/llvm/abi*.yo`, `src/codegen/functions/abi-check.yo`, `scripts/abi-oracle.sh` | `ll-layout`; R1 | 1,013, with its comments and contracts (estimate: 1,200 to 2,000) |
| `ll-writer` (one author; the interface of this plan) | the writer interface, the text serializer, the version table. **Landed** for v0.2.95: the interface is the comment of `writer.yo` and its methods, `tests/llvm/program.ll` shows its text, and `tests/internal/llvm-text-clang.test.yo` has a clang read, link and run it | `src/codegen/llvm/writer.yo`, `text.yo` | nothing | 1,650, with its comments and contracts (estimate: 600 to 1,000) |
| `ll-body` (two or three lanes by family, as the C printer has) | places as offsets, operands, `prim`, `cast`, `check`, aggregates, calls, control flow from `graph.yo`, `drop` as a call of the glue. **Family 1 landed** for v0.2.95: places, operands, constants, `prim`, the numeric and pointer casts, aggregates, `check`, and `print_body`, which prints a whole function or gives back an `Unprinted` with a `Why` to count. **Family 2 landed** for v0.2.95: the object of a static and of a constant of an aggregate type, written from the form's data (`Static.value`, `Const.value`; `data.yo`), and a program (`tests/llvm/values.yo`) whose functions both backends answer. The object of a static is private to its module and writable; `ll-driver` gives modules that name one `Static.id` one object. Not in it: a function's address in a static. **Family 3** for v0.2.96: calls of every kind (`calls.yo`), a value of any type crossing one by §3.4, drops as calls of the glue, the address of a function, a closure's body, its record and its call. Left to C, each counted with its reason: suspending bodies | `src/codegen/llvm/{places,data,ops,calls,control}.yo` | the writer. Its tests build bodies with the `BodyBuilder` constructors, so they run on the seed with no stage 1; these files keep the import rule of `src/yir/` | 4,500 to 6,500 |
| `ll-driver` | **Written** for v0.2.96 behind `YO_BACKEND=c\|auto\|llvm`: one module per program, beside the chunked C (`driver.yo`). Not yet: more than one IR unit, and its cache. The whole lane: chunk 0's `__yo_ll_check_failed`, which a failed `check` calls (its C prototype is the comment of `check_failed` in `ops.yo`), IR chunks in the chunked layout, the header's helpers made external in chunk 0, the clang command, the third entry of the switch, the fallback count | `src/codegen/llvm/driver.yo`; lines in `chunk-assembly.yo` and in the driver part of `src/cli.yo` | `p-reach` and the switch of the campaign (R4) | 1,000 to 2,000 |
| `ll-boundary` | **Begun** for v0.2.96: a function of the C unit for each use of a header's function, of a C object, of the run time, of a vtable and of a `Foreign` cast (`boundary.yo`). For v0.2.97: the facts probe and its cache (§3.3, `probe.yo`), so a body may hold a type that only a header lays out. The whole lane: the `c_include` functions, C objects, `Foreign`, the facts probe and its cache | `src/codegen/llvm/boundary.yo`, `probe.yo` | A1 | 1,000 to 1,800 |
| `ll-frames` | a step function: frame locals by offset, the resume `switch`, an embedded child frame. **Written** for v0.2.97: `gen` and `coro`, that is the step, `next` or `resume`, `drop`, and the literal that makes a frame. The tasks of `io.async` too: the literal, a body that never waits, the step of one that does, the starts and the blocking waits. A wait, a start and the address of a field of a task's frame are functions of the C unit, which are inlined at the link; the run time's protocol is written once, by the C printer | `src/codegen/llvm/suspend.yo` | L6 and A3 | 1,000 to 2,000 |
| `ll-debug` | rungs 1, 2 and 3. **Written** for v0.2.98 (§3.8) | `src/codegen/llvm/debug.yo`, `src/debug-info.yo` | the writer | 2,000 to 3,000 |
| `ll-checks` | the sanitizer attributes, lifetime markers under ASan, `YO_IR_CHECK`, `YO_ABI_CHECK`. **Written** for v0.2.98, but for the markers | `src/codegen/llvm/writer.yo` | `ll-body` | 300 to 600 |
| `ll-asm` | the translation to LLVM's inline assembly. **Written** for v0.2.97: every operand kind, both x86 dialects, x86-64 and arm64. A `sym` of a header's function names a function of the C unit that calls it (v0.2.98). Left to C, counted: a `raw` constraint with a letter the table does not have, and a clobber LLVM would pass over without a word | `src/codegen/llvm/asm.yo` | A2, or the node until then | 400 to 700 |
| `ll-ci` | the legs, the twin compilers, the fixpoint through LLVM, the compiler matrix, `scripts/backend-bisect.sh`, `backend-c.yml`. **Written** for v0.2.98 as `backend-llvm.yml`, which is started by hand, with the generated programs (`scripts/backend-programs.py`) and the bisection. `backend-c.yml` runs the same jobs through C, by hand until the flip gives it a push to develop | `.github/workflows/`, `scripts/` | each of the above as it lands | scripts |
| `ll-surface` | the flags, the build builtin, the error, both manuals, the pack, `INSTALL`, `AGENTS.md`, the install scripts | `src/cli.yo` (flags), `docs/`, `pack/` | v0.2.98 | 800 to 1,500 and the docs |

14,000 to 23,000 lines, about one week of what the lanes add to `src/` (R: LOWERED_IR §14.2). As there, writing is
not the limit; the chain of §8 is.

**What a `drop` calls.** The name of a type's drop glue is made in one place, `CNames.drop_glue`, and both printers call
it. The body names no function: it says that a place is dropped, and with what type.

## 6. Where it sits beside the campaign

LOWERED_IR §8.2 says L4 to L7 "run as one campaign with no other emitter feature beside it". That sentence is about a
thing the tree emitter and the lowering must both learn: a new emitted form, a head, a drop point. A second reader
adds no twin to any fix, and KY was admitted beside the campaign on those terms on 2026-12-24
([`VERDICTS-136`](../verdicts/VERDICTS-136-prove-and-erase-in-stages.md)). The same terms hold here (LOWERED_IR §16):

1. It reads bodies in phase `emit` and writes none.
2. It lives in `src/codegen/llvm/` and `src/layout/`. It asks the interface's author for a change to
   `src/yir/` and the campaign's lanes for a change to theirs. Its three touch points with shared files are one PR
   each, announced: the shape in `types/generation.yo`, the external helpers in `chunk-assembly.yo`, the third entry of
   the switch.
3. It is in no gate of the campaign. A red LLVM leg holds no release before v0.2.100.
4. For build slots it comes after the campaign's serial link, the S1s that are fixed now, and KR and KE, which the
   maintainer asked for "as soon as possible" the day before this plan. Until L6 merges it comes after the rest of
   the kernel track too; from then on it is on v0.3.0's critical path and goes before that rest.

| From | The backend can | Because |
| --- | --- | --- |
| now | check layouts on every C compile; print hand-built bodies and have clang verify them | `src/yir/` is merged |
| CK1 (v0.2.95) | print every non-suspending body of `./src`, `./std` and the tests, and assemble each (no run) | the bodies are complete |
| `p-reach` and the switch (v0.2.96) | build and run programs under `auto` | the C printer catches what IR lacks |
| L6 (v0.2.98; it was v0.2.97) | everything, with no fallback | frames |

## 7. Gates, oracles, and the C backend afterwards

### 7.1 The oracles

| | Oracle | From |
| --- | --- | --- |
| OL1 | **Layout.** Every C compile asserts the engine's size, alignment and offsets | v0.2.95 |
| OL2 | **ABI.** clang's lowered signature equals the printer's for every prototype of the compiler, std and the suite, on every triple Yo ships or tests | with `ll-abi` |
| OL3 | **The IR is well formed.** Every printed file passes clang's parser and verifier | CK1 |
| OL4 | **Verdicts.** Every test file runs under both backends with the same verdict per test, or the difference is a filed fault of the C backend (LOWERED_IR §8.2's rule: the incumbent can be the wrong one) | v0.2.96, under `auto` |
| OL5 | **Twin compilers.** `yo` built through LLVM and `yo` built through C are one program, so for one input they print byte-identical C and byte-identical IR | v0.2.97 |
| OL6 | **The fixpoint through LLVM**: stages 2 and 3 print identical IR | v0.2.97 |
| OL7 | **Generated programs** under both backends with ASan: the same output and exit code | v0.2.97 |
| OL8 | **The switch.** Under `auto` a fallback is counted by reason; under `llvm` it is an error | v0.2.96 |
| OL9 | **One value, one type.** What clang refuses for its types through C, `agree.yo` has refused before (§3.6). `YO_BODY_TYPES=report` lets such a program go on to clang | before the flip |

### 7.2 The gate of the flip, per platform (G-L)

On one platform (Linux x86-64 and arm64 with gnu and musl; macOS on both chips; Windows on both), all of:

1. `--backend llvm`, no fallback, on the language suite, `yo test ./std`, every `tests/internal` file CI runs, the CLI
   cases and the example projects (OL4, OL8).
2. OL5 and OL6 on that platform. OL1 and OL2 green for its triples, with no type skipped but those the probe answers.
3. The ASan and TSan batteries through LLVM; the suite under `YO_IR_CHECK`; OL7. **On Windows** ASan on x64 alone, and
   no TSan: LLVM ships no TSan runtime for Windows and no sanitizer runtime at all for Windows arm64
   ([`BUNDLED_TOOLCHAIN`](BUNDLED_TOOLCHAIN.md) BT-D6 has the same table). In exchange the ASan and TSan batteries of
   Linux are a condition of the Windows flip too, and OL7 runs on both Windows chips (*ruled 2026-12-29*).
4. Debug rungs 1 and 2: a breakpoint on a Yo line and a named local in gdb or lldb; a sanitizer report with Yo
   positions.
5. The compiler matrix of that platform: the floor and the newest clang, Apple clang on macOS, `zig cc`.
   Not zig on Windows arm64, where the item is met by clang and the bundled toolchain. zig 0.16.0 fails there by itself
   (run 53034711945): its arm64 build crashed at 8 of 10 starts of `zig cc --version`, and its x64 build cannot compile its
   own UBSan library for `aarch64-windows-msvc` (`std/debug/SelfInfo/Windows.zig:670`, "@ptrCast increases pointer
   alignment"; the same on Linux), which `zig cc` links into every unoptimized program. Tried again with the next zig.
6. All of 1 to 5 green on **one commit**, in one complete run, with the parts that can be flaky (threads, async, timing)
   run many times side by side. There is no count of days or batteries (maintainer, 2026-12-30; `AGENTS.no-soak-time`).
7. No open issue about a wrong result that only this backend gives. None is known on 2026-12-30.
8. Published and not gating, by the standing rule that no performance gate delays a release: the time and the peak of
   the compiler's own build through each backend, and the run time of the compiler built through each.
9. The error of §3.9 and `--backend c` are in both manuals and in a CLI case.
10. The compiler builds itself through LLVM on a machine with 16 GB, and the peak of `yo` and clang together is not above
    that of C printed from YIR. Both printers keep the lowered bodies, whose memory is the YIR's to cut, so this is the
    route that shows what LLVM adds. **Met on Linux** (2026-12-31, run 52945461289, three rounds of each route in
    turn): x64, C 6,552, 6,547 and 6,459 MB, LLVM 6,290, 6,299 and 6,291; arm64, C 6,921, 6,982 and 6,990 MB, LLVM
    6,333, 6,307 and 6,325. The time is the same (753 to 866 s and 686 to 726 s, either route).
    **Met on macOS** (2027-01-01, a Mac mini M4 with 16 GB and Apple clang 21, idle, two rounds of each route in
    turn): C 7,414 and 7,387 MB, LLVM 6,761 and 6,716; 253 and 256 s through C, 270 and 270 s through LLVM.
11. The IR is in units like the C, with the same object cache: clang runs on several at once, and an edit compiles the
    units it changes and no other.

The flip is one commit per platform (a row of the default table), so it is reverted as one.

### 7.3 How the C backend is kept working

It has seven jobs after the flip, and each one fails loudly if the C backend rots:

| Role | What exercises it |
| --- | --- |
| The portable `yo.c` and install from source | `install-scripts.yml`; the musl leg's `gcc -fsyntax-only` |
| The seed chain and CI's cross-emit for the native legs | every battery: the native compilers are born as C |
| The C unit of every LLVM build | every build: the header and chunk 0 are the C backend's printers |
| The twin compilers (OL5) | every battery, one job |
| The suite through C | `backend-c.yml`: the language suite and std on Linux, and a program that gcc compiles. By hand until the flip of Linux, then on every develop push, not in `merge-gate`, green for a release cut, as `native.yml` is. The C fixpoint stays in `test.yml`. *Judgment:* 200 to 300 runner-minutes against the core battery's 1,700 |
| UBSan, gcc | `ubsan.yml` and the gcc legs are C by nature |
| The two wasm targets | their legs, until they flip |

**The rule for a change.** A new form of YIR lands with both printers, or with the LLVM printer and a row in
`tests/backend/known-failing.tsv` for C that names its issue; a release needs that file empty. It is L-D7's twin rule
with the roles turned.

**The battery's size.** Before the flip the LLVM legs come beside the campaign's eight, about six more jobs. After
v0.2.99 the campaign's comparisons with the tree emitter end and free about as many. After the flip the battery runs
what it runs today, through LLVM, and the C work is `backend-c.yml`. The one-hour core
([`CI_ONE_HOUR`](../CI_ONE_HOUR.md)) is not made longer by this plan. *Not measured.*

### 7.4 Bisecting one function

A test that fails through LLVM and passes through C: `YO_BACKEND_C=<range>` prints the functions whose name hashes
into the range as C inside the LLVM build (LB-D3 makes that a legal link). `scripts/backend-bisect.sh` halves the
range until one function is left and names it. The range is over the hash of the C name modulo 65,536. A failure that
needs two functions ends with a range that cannot be halved. *Not written: its IR beside clang's for the C twin.*

### 7.5 What is left to C

`YO_BACKEND=auto` leaves a function to C and says why. `scripts/count-llvm-left.sh <yo> <directory>` counts that over
every file of the language suite and of std (Linux x86-64; the files are emitted 16 to a program, and a function of std
counts once in each program that has it). A row that grows is a regression, and a PR that takes a reason away writes
its column here.

| What is left, of 55,385 functions in 32 programs (55,641 and 57,845 in the last two columns) | v0.2.96 | v0.2.97: types of a header, panics, `asm` | v0.2.97: `gen` and `coro` | v0.2.97: `io.async` |
| --- | --- | --- | --- | --- |
| It suspends, or starts or returns what suspends | 3,283 | 3,287 | 2,543 | 0 |
| A type that a C header or the run time lays out | 1,414 | 0 | 0 | 0 |
| A trait object: its count, its payload, its size | 192 | 0 | 0 | 0 |
| A type variable is open | 93 | 94 | 2 | 2 |
| A panic whose message is a `*(u8)` | 63 | 0 | 0 | 0 |
| Its body was not lowered | 42 | 42 | 42 | 44 |
| Another reason (35 of 40: the address of a function in a static) | 40 | 0 | 0 | 1 |
| An `asm` | 11 | 1 | 1 | 1 |
| Its C result is not what its signature says: a closure's record | 9 | 9 | 0 | 0 |
| **Left to C** | **5,147** | **3,433** | **2,588** | **48** |
| Without the first row | 1,864 | 146 | 45 | 48 |

A function that left with one reason may stay with another: the first and the fourth row grew by functions that have a
type of a header too. The third column counts the step of a generator and of a coroutine as a function, and the last
one the step of a task too. A type variable was open, and a closure's record no result, only in the signature the
printers were handed: an instance's result is the type of its body.

What is left to C: a body that was not lowered waits for the campaign ([the bodies the YIR printer leaves](../../issues/fixed/2026-12-28-bodies-that-do-not-suspend-and-the-yir-printer-leaves-to-the-old-emitter.md)),
and 35 of the 44 are trials of a generic definition. The two with an open type variable are trials too,
`MemoryPool(T)._slot_align` and `_slot_size`, which only other trials call. One is a call of a variadic C function
through its value, which goes through C since the count, and one an `asm` that names a symbol of a header.

### 7.6 The CLI cases through LLVM

`YO_BACKEND=llvm scripts/cli-diff-test.sh` scores the goldens of the default backend against LLVM. The first run
(run 52878591858, 2026-12-31, Linux x64, 880 cases) had 808 that passed, 62 that differed and 9 whose pattern matched
nothing. What each of the 71 is, and what became of it:

| Cases | Why they differed | Now |
| --- | --- | --- |
| `build-link-static`, `build-dep-artifact`, `build-manifest-in-dependency`, `build-parallel-jobs`, `build-cache`, `build-system-root-frees-a-yo-librarys-string`, `build-declared-heap-links-a-yo-library`, `global-allocator-in-a-library` | a static library was refused | repaired: an archive of the C and the IR ([issue](../../issues/fixed/2026-12-30-a-static-library-is-not-built-through-the-llvm-backend.md)) |
| `units-fall-back-to-one-c-file` | the linker reads no bitcode, and `--chunk-fallback` did nothing for IR | repaired: one file of IR and no ThinLTO; its own case is `backend-llvm-needs-no-lto-linker`. This one is about one C file: C |
| `audit-rc-write-census`, `compile-profile`, `compile-lowers-a-program-that-drops-a-counted-cell`, `yir-lowers-the-drop-function-that-codegen-writes-for-a-cell` | `--skip-c-compiler` had no C compiler to ask about the headers | repaired by `ir_compiler`: the first on `PATH` that reads the IR |
| `compile-a-c-include-declaration-that-disagrees-with-its-header-is-e0638` | a macro that needs a constant got a parameter; a wrong declaration was E1510 and not E0638; the errors came in another order | repaired: `backend-llvm-calls-what-a-header-says`, and the errors come in the order of the source through both |
| `unwrap-and-expect-need-no-unsafe` | E1510 for `f := Option(i32).unwrap` | repaired: such a value was a name that nothing defines, through both backends ([issue](../../issues/fixed/a-generic-types-function-taken-as-a-value-is-not-emitted.md)) |
| `a-constants-static-does-not-name-its-projects-directory`, `a-failed-body-gives-its-scopes-back`, `an-unused-module-leaves-the-c-unchanged`, `check-a-requires-over-compile-time-values-is-decided-at-the-call`, `compile-a-rest-pattern-binds-nothing`, `compile-asserts-every-runnable-clause`, `compile-erases-proved-checks`, `line-directives-c-error` | reads the C, or names the file for it | asks for C |
| `an-edit-compiles-only-the-units-it-changes`, `compile-emit-chunks`, `compile-emit-chunks-memory-cap`, `chunk-cache-names-the-c-compiler`, `chunk-cache-names-the-c-headers`, `compile-verbose-prints-cc-line`, `shared-build-names-the-c-compiler`, `mimalloc-object-cache` | counts the C's units or the runs of the C compiler; the IR has its own files, and `backend-llvm-writes-units` counts those | asks for C |
| `emit-via-auto-mixes-the-two-emitters`, `compile-prints-from-the-lowered-form`, `compile-report-prints-from-the-lowered-bodies`, `primitive-operator-lowering`, `async-await-fusion-lowered`, `-nested`, `-through-unsafe`, `-verdicts`, `the-evaluator-records-agree-with-the-emitter` | a report of the C emitters | asks for C |
| `a-generator-consuming-its-own-recursive-call-compiles-under-gcc`, `gcc-keeps-the-count-of-a-cloned-option`, `build-watch-warns-of-gcc-once-a-round`, `cc-bundled-runs-the-toolchain`, `cc-zig-is-given-its-own-triple` | the C compiler is gcc, or a script that only prints its arguments: neither reads IR | asks for C |
| `sanitize-undefined-accepted` | E1509: LLVM has no such check for IR | asks for C |
| `emit-via-yir-lends-a-bit-field` | a header's struct with a bit-field, by value: its layout is known to C alone | accepted: E1510 names the struct, says why and names `--backend c`; gcc refuses the struct through C too (E0638). In both manuals |
| 22 cases (`union-of-types`, `try-into-a-leaf-error-enum`, …) | the files a build leaves beside its output have other names: `<output>_ir.ll`, `<output>_chunk000.c`, `<output>_chunk_headers.c` where C leaves `<output>.c` | accepted: a run with another backend leaves them out of the comparison |
| `heap-logging-allocator-logs-its-calls`, `fix-rest-patterns-writes-the-rest-pattern` | a line that counts functions, which `YO_BACKEND` prints and `--backend` does not, or one that counts files | accepted, in the same way |

A case that asks for C has `backend=c` in its `opts` and runs through C in every run.

## 8. The schedule

A row is a target, as in the roadmap. The dates of v0.2.95 to v0.2.99 are the chain of LOWERED_IR §14.2 counted from
2026-12-23, and this plan adds a chain after its link 4. All *judgment*.

| Release | The campaign (unchanged) | The LLVM backend, beside it | About |
| --- | --- | --- | --- |
| v0.2.95 | Lowered; CK1 | A1 and A4 in the form. The layout oracle is on in CI on every leg (OL1). The writer and the body printer pass their tests on hand-built bodies. `ll-abi` passes OL2 on the compiler's prototypes. Nothing a user sees | 2026-12-30 to 2027-01-06 |
| v0.2.96 | The pass decides (B4); printed behind the knob | `YO_BACKEND=auto` builds and runs programs on Linux x86-64; the fallback count per reason is published and falls; every body of the corpus passes OL3; the boundary and the probe | 2027-01-04 to 01-16 |
| v0.2.97 | Frames behind the knob | Frames in IR. `YO_BACKEND=llvm`, no fallback, on the suite and std on Linux; ASan and TSan; OL5 to OL7 on Linux | 2027-01-09 to 01-28 |
| v0.2.98 | The default C printer is YIR's | macOS, Linux arm64, musl and Windows legs in `native.yml`; debug rungs 1 and 2; the compiler matrix; `--backend` and `--emit-llvm` public, default `c` | 2027-01-13 to 02-03 |
| v0.2.99 | The tree emitter is deleted | G-L's items 1 to 5 hold on Linux and macOS, on one commit. The language suite and std run through LLVM on both Windows legs, with each body left to C counted by reason. `backend-c.yml` exists | 2027-01-17 to 02-10 |
| **v0.2.100** | | **LLVM is the default on Linux and macOS** (G-L). Windows too if its gate holds. The release's own binaries are still built through C | 2027-01-27 to 03-02 |
| v0.2.101 | | **LLVM is the default on Windows** (G-L), if it missed v0.2.100. v0.3.0 waits for it. The release's binaries built through LLVM, when OL5 and OL6 hold on every release target; else that waits for v0.3.1 and does not hold v0.3.0 | one week after |
| **v0.3.0** | the notes and the docs pass | on a compiler whose default is LLVM on Linux, macOS and Windows, with no miscompile open that needs `--backend c` | when that holds |

**No waiting time is left in this path** (maintainer, 2026-12-30): the estimates below, and the dates of the table above, were made with 4
to 6 days for the count of G-L and 4 to 7 days with the default, which are gone. The work they name is still the work.

**The critical path** is the campaign's own up to L6, then: frames in IR and no fallback on Linux (5 to 9 days), the
other platforms with the twin compilers and the sanitizers (5 to 10 days, partly beside it), the count of G-L (4 to 6
days), v0.2.100 as the default (4 to 7 days). That is 18 to 32 days after L6, where the campaign alone needed 8 to
13. So **v0.3.0 moves by 10 to 19 days, about two weeks**: from "2027-01-22 to 2027-02-20" to "2027-02-01 to
2027-03-11". No date before 2027-02-01 can be supported, and the low end needs every link at its low end: plan on the
upper half.

**Windows is a link of that path since 2026-12-29**, and may be its last one. If it flips in v0.2.101 and not in v0.2.100,
v0.3.0 comes about a week later, so the range ends on 2027-03-18. The first programs ran on both chips on 2026-12-29 (§9),
and no blocker was found. **Left for G-L on Windows, after Linux passes it: 4 to 8 lane days**, a judgment. The driver, under
1 day; the suite and std with no fallback on both chips, the internal tests and the CLI cases, 1 to 3 days (the suite ran
there the same day, §9, and no failure was one of Windows; the internal tests and the CLI cases have not run); the twin
compilers and the fixpoint, 1 day; debug information as CodeView, 1 to 2 days on top of `ll-debug`,
which is not begun.

**What moves or is cut because of it.**

- v0.3.0, as above.
- The kernel track beyond KR and KE (K3, K4 onward) waits longer for build slots from L6 on (§6, item 4). KR and KE
  keep their targets, v0.2.98 and v0.2.99, and go first; KE already had "else v0.3.1".
- [`CODEGEN_PERFORMANCE`](CODEGEN_PERFORMANCE.md): its non-goal is deleted and CP1a is replaced (§3.7). CP0 and CP2f
  are unchanged.
- [`DIRECT_WASM_BACKEND`](DIRECT_WASM_BACKEND.md) W3 is superseded as the route (§3.10). Nothing was scheduled.
- v0.3.0's docs pass grows: the positioning line ("compiles to readable C11"), `INSTALL`, the FFI manual, `AGENTS.md`.
- Not cut: any S1 work, B4, the campaign's gates.

**Where it can stop and still ship.**

| After | State | Ship as |
| --- | --- | --- |
| v0.2.95's part | a layout engine checked on every C compile, and nothing else | v0.3.0 on the campaign's dates; the engine serves compile-time `size_of` and STABLE_C_ABI later |
| v0.2.97's or v0.2.98's part | `--backend llvm` works on Linux, default `c` | v0.3.0 with LLVM as an option. **This is what ships if G-L does not hold by about 2027-03-01**: the maintainer then chooses between waiting and a v0.3.0 whose default is C |
| v0.2.100 | the default on Linux and macOS | nothing yet: v0.3.0 waits for Windows. If that gate does not hold by about 2027-03-01, the maintainer chooses here too |
| v0.2.101 | the default on Linux, macOS and Windows | v0.3.0 |

**What would make me stop.** OL1 or OL2 finding a class of type the engine cannot lay out or pass as C does: then the
layouts and signatures of that class are asked of clang, which costs a front-end pass per build and removes the risk.
The fallback count stalling above zero for a week on one construct. A miscompile through LLVM that no oracle saw: the
missing oracle is added first and G-L is read again; a second one holds the flip until both are read.

## 9. Not measured, not verified

- **The time `yo` takes to print IR**, and the size and compile time of the IR of Yo's own printer. §3.8 compares C with
  the IR clang makes of the same C. The writer alone, on a generated module of 705,000 instructions (33 MB of text), took
  0.5 s to build the tables and 1.9 s to write the text (one run, a load of about 25). Small programs, where the headers and the process start weigh more, and the
  ThinLTO link are not measured either.
- **A bundle of our own**: a clang and lld built from source for the targets Yo has. §3.9 has LLVM's own binaries.
- **Windows, beyond the first programs.** Tried on 2026-12-29, on x64 with clang 20.1.8 and on arm64 with clang 23.1.3: five
  programs whose IR was written on Linux with `--target`, linked and run at `-O0` and `-O2`, with Microsoft's linker, with
  lld, and with ThinLTO through lld. They have panics, drops, trait objects, threads with thread-local variables, tasks,
  generators, frames of 48 KB, and structs of 1 to 24 bytes with floats that cross between IR and C. They print what
  they print on Linux, but for one line that showed a fault of every platform (a literal had no NUL at its end), and the
  one with the structs and the frames prints what it prints through C on the same machine. What the plan had read and not
  tried:
  - *Linking for the MSVC triples* works with both linkers. clang refuses ThinLTO without `-fuse-ld=lld`.
  - *Unwind tables* are needed (§3.6). On arm64 the system's walk found 2 frames in the program built through C as well, so
    that check says nothing there; the tables are in the object.
  - *Stack probes*: LLVM calls `__chkstk` where a frame needs it, with nothing in the IR.
  - *Thread-local storage*: a function of the C unit gives the address, so the IR has none.

  *The language suite and std* ran with `YO_BACKEND=auto` at `-O0` and no sanitizer, on x64 on 2026-12-29 and on arm64 on
  2026-12-30, there on Linux too (the first run of the suite through LLVM on that target):

  | Target | Functions from IR | Tests passed | Tests failed |
  | --- | --- | --- | --- |
  | Windows x64 | 110,187 of 110,236 | 8,468 | 49 |
  | Windows arm64 | 110,550 of 110,616 | 8,495 | 54 |
  | Linux arm64 | 114,259 of 114,301 | 8,535 | 54 |

  The 54 are one file, `tests/async/sm-ownership.test.yo`, which the front end refuses (E0644) with every backend; no other
  test failed on arm64. Of the
  66 that Windows arm64 left to C, 24 take or return a struct of a zero-length array by value: Microsoft's C gives it four
  bytes, which x64 passes and arm64 does not. They are printed since. 41 of the other 42 are left on Linux as well: trials of
  a generic definition, mostly.

  The 49 that x64 left to C: 41 with no lowered body (31 of them
  abstract trials), 4 calls of `BCryptGenRandom` (printed since), 2 with an open type variable, 1 call of a variadic C
  function value, and 1 enum whose tag Microsoft's `int` cannot hold, which C keeps by design. 49 tests did not pass on
  x64, 48 of them in one file that did not compile. Both causes are in the printer for every platform and reproduce on Linux.

  Not tried: `yo` itself built through LLVM there, ASan, debug information, `windows-gnu`.
- **A clang driver older than 18** (LLVM 15 and 17 were tried through `llc` and `llvm-as` only), LLVM 16, and
  Apple's clang beyond one file. That one text compiles on eight versions does not show that it means the same on
  each.
- **LSan; the sanitizer runtimes on macOS; ASan's use-after-scope above `-O0`.**
- **That a printer which copies clang's signatures links with C.** The ABI table is clang's output; no program was
  linked across a hand-lowered signature and a C one.
- **Every size and every date.** The ranges of §8 are not derived from the measurements of LOWERED_IR §14.2.
- **That chunk 0 can define the header's `static` helpers once** for IR callers without changing the C backend's own
  output. Read from `chunk-assembly.yo`'s rule, not tried.
- **That no callback or exported function of std, the tests or the examples has a shape outside the four ABI
  families.** OL2 will say.
- **`noalias` on a call that is inlined**, whole programs, AVX2 and arm64 (the measuring agent's own list).
- **The battery's growth** (§7.3) is counted from the job list, not run.
- **Zig** was read through its release notes, its README and one issue, not its source; the ABI code of rustc and of
  Zig was not read for this plan.

## 10. What the proposal had wrong, and what is kept

| The proposal | What was found |
| --- | --- |
| "It cannot start before LOWERED_IR L7"; a prototype "on a branch only" | It starts now, as a reader beside the campaign, as KY did (§6) |
| "The bundle cannot be made from Zig. `zig cc` 0.16.0 does not read LLVM IR text" | It reads `x.ll` and `x.bc` by extension and links them for other targets (M). Only `-x ir` is refused |
| "Performance is not a reason"; "It would not add speed" | `noalias` is 3.1x on one kernel (M). It was right that the trap is not cheaper as IR than as the builtin, and it could not know that most of the rest is unsound to switch on today |
| D10: "Sanitizers stay clang's passes over the IR. The flags do not change" | Without a function attribute ASan and TSan instrument nothing and miss the bug with rc 0; UBSan has no pass over IR (M) |
| Its question 9: use `__builtin_add_overflow` in the emitted C | The C backend's rule forbids GNU extensions (R) |
| D8: "Yo's own calls use one convention the printer picks once" | The opposite is decided: the C ABI everywhere, so the backends mix by function (LB-D3) |
| D5: every gate stays on C, and "the gate surface doubles" | The battery moves to LLVM and the C backend gets seven bounded jobs (§7.3) |
| A data layout "that matches clang's" | clang replaces a wrong one silently (M). The check must be Yo's own (OL1) |
| D11, D6: the backend needs a clang in the bundle | macOS and Windows already use clang or zig (R); only a Linux machine with gcc alone changes |
| D13: wasm through LLVM is "a question" | `emcc` compiles such IR beside C today (M) |
| IR text against bitcode | not considered; LLVM promises compatibility for bitcode only (R) |

Kept from it: the table of what the C compiler does for Yo (its §2.2, now §3.5), the probes of §11, the rule against
undefined behaviour (its D7, now LB-D7), the flag in place of a triple (its D2), LLVM never linked (its D3), and the
counts of the tree.

## 11. Measurements, and how to repeat them

The measuring agent's file is `coord-logs/v94/llvm/measurements.md` (its section numbers below); the adviser's probes
are in `coord-logs/v94/llvm/adviser/`. The coordination log is outside the repository, so what the plan leans on is
repeated here.

- **The proposal's probes (clang 21.1.8, zig 0.16.0, gcc).** A 22-line module with a `puts` call and `llvm.trap`
  behind a branch: clang compiles, links and runs it, and the trapping variant exits 132; gcc says "language ir not
  recognized"; with `-g` and no metadata there is no `.debug_line`. Its loop of 67,108,864 checked adds: 2.6x for
  today's helper, 1.9x for the IR intrinsic and 1.7x for the builtin over the unchecked loop, by medians whose ranges
  overlap.
- **Sanitizers over IR (its §3).** `clang -O1 -fsanitize=<s> main.c <x>.ll`, the same IR with and without the function
  attribute. Address: missed without, `heap-buffer-overflow` with. Thread: missed without, `data race` with.
  Undefined: nothing, and there is no attribute to add. With hand-written `!DILocation`s the reports carry `dbg.yo`
  lines. `--coverage` works from debug locations; `-fprofile-instr-generate -fcoverage-mapping` writes nothing.
- **Mixing (its §4).** `clang -O2 [-flto=thin] -fuse-ld=lld main.c helper.c plain.ll twice.bc`: runs; at `-O2` the
  three helper calls remain in the IR function, with ThinLTO or full LTO none does. `-march` reaches IR. A different
  triple is replaced with a warning, a different data layout silently. `emcc -O2 main.c helper.c w.ll w2.ll` runs
  under node.
- **Facts (its §5).** Six kernels from clang's own unoptimized IR with only the parameter attributes rewritten. The
  struct through `&mut`: 0.830 ns per element in C and in plain IR, 0.264 with `noalias` and with C's `restrict`.
  Overflow: no check 0.264, today's helper 0.823, the builtin 0.532, and the IR intrinsic gives the builtin's machine
  code.
- **`zig cc` (adviser).** `zig cc h.ll -o h` runs; `-target aarch64-linux-musl`, `x86_64-windows-gnu` and
  `aarch64-macos` link; `zig cc -O2 -flto m.ll shim.c mainw.c` leaves no call of the two C shims in the IR function;
  `-fsanitize=thread` links and runs; `-fsanitize=address` fails with `undefined symbol: __asan_init`.
- **The facts probe (adviser, `probe.c`; its answers, R4).** One array of `sizeof`, `_Alignof`, `offsetof` and
  `__builtin_constant_p` values through `clang -S -emit-llvm -o -`: one line, the same from clang 18 to 22, 0.27 to
  0.42 s wall with four system headers.
- **Versions (its §6).** Each of clang 18 to 22 writes a seven-function C file as text and as bitcode (`-O2 -g -S` and
  `-c -emit-llvm`), and each compiles all of them (`-O2 -c`). Every newer one reads every older file. Bitcode is refused
  by every older version; text by 18 for 19 and later, by 19 for 21 and later, by 20 and 21 for 22. The conservative
  text is one function with the constructs §3.2 names, `nocapture`, `dereferenceable`, `inbounds`, `!range`, `!prof`,
  `freeze` and the two-argument `llvm.lifetime`: compiled by `llc -O2 -filetype=obj` of 15.0.7 and 17.0.6, by `clang -O2
  -c` of 18 to 22 and of the official 23.1.5.
- **The ABI, 14 shapes (its §7).** For six triples, `clang --target=<t> -O1 -Xclang -disable-llvm-passes -S -emit-llvm`
  on one `void take(T)` and one `T give(void)` per shape, then the `declare` lines. The shapes: `{int}`, two and three
  `int64_t`, two `double`, three `float`, `double` with `int64_t`, `char` with `short` and `int`, three `int`,
  `char[3]`, an empty struct, a 16- and a 32-aligned one, a union, `__int128`. The line counts of rustc's files are `wc
  -l` over `rustc_target/src/callconv` of 1.99.1.
- **Offsets (its R8).** `getelementptr %T, ptr %p, i32 0, i32 2` and `getelementptr i8, ptr %p, i64 16` in two
  functions, `alloca %T` and `alloca [24 x i8], align 8` in two more, through `clang -O2`: the same instructions in each
  pair.
- **Debug lines (its R11).** Two functions with rung 1's metadata, `clang -O0`, then `break m.yo:4`, `run` and `bt` in
  gdb 16.
- **wasm `main` (its R12).** One IR function under four names, linked by `emcc` 4.0.12 and by `zig cc -target
  wasm32-wasi` (run by wasmtime 38). `main` runs under `emcc` only, `__main_void` under wasmtime only,
  `__main_argc_argv` under both.
- **The ABI oracle (adviser, `abi.c`).**
  `clang --target=<t> -ffreestanding -nostdinc -isystem $(clang -print-resource-dir)/include -S -emit-llvm -o - abi.c`,
  then read the `declare` lines: §3.4's table.
- **Apple clang (adviser, `hm.ll`).** `clang -O2 hm.ll` and `clang -O2 -flto=thin hm.ll` on the Mac mini (Apple clang
  21.0.0, arm64): both run.
- **Compile time (its §1).** Input: the single C file of the compiler (`yo compile src/main.yo --std-path ./std --target
  x86_64-unknown-linux-gnu --optimize 2 --skip-c-compiler --emit-c-to yo.c`), 141.2 MB, 1,859,864 lines. Machine: Mac
  mini M4, shared, nixpkgs clang 21.1.8. With `F="--target=x86_64-unknown-linux-gnu -std=c11 -fno-strict-aliasing
  -fwrapv -Wno-everything -fPIC"` plus the Linux headers, and `O` one of `-O0` and `-O2`: `clang $F $O -S -emit-llvm
  -Xclang -disable-llvm-passes yo.c -o yo.ll` (`-c` in place of `-S` for `yo.bc`), then `/usr/bin/time -l clang … $O -c`
  on `yo.c`, `yo.ll` and `yo.bc`; the row is "instructions retired". C to `.ll` takes 107 (12 to 16 s), `-fsyntax-only`
  55, `.ll` to `.bc` 79. The three objects have the same size within 8 bytes (28.0 MB at `-O2`, 37.7 at `-O0`). On the
  Linux box, one round at a load of 26 to 32: C to `.ll` 96.5 and the `-O2` compile from C 1,484, the same share (6.5%).
- **Splitting (its R13).** `llvm-split -j8 yo.bc -o part` (83, 10 s), then `clang $F -O2 -c -x ir partN` one at a time,
  no LTO: 102, 205, 87, 133, 78, 94, 84 and 80.
- **The cost of the asserts (its R5).** The same C with 20,000 `_Static_assert(sizeof(struct T) == n, "")` and
  `_Alignof` lines over 6,185 of its types, the numbers from clang: `-fsyntax-only` goes from 54.8 to 55.6 (three rounds
  each, 8.1 against 8.2 s of CPU).
- **Bundle sizes (its §2).** The archives `LLVM-23.1.5-Linux-X64.tar.zst` and its siblings from
  `github.com/llvm/llvm-project/releases`, read with `zstd -dc --long=31`; `llvm-strip` on `bin/clang` and `bin/lld`;
  one tar with `lib/clang/<version>/include` and the builtins, through `xz -9` (Linux x86_64) or `xz -6` (the others).
  The shares per target: `llvm-nm -S` over the unstripped Linux clang, summed by the target's name in the symbol. Only
  the Linux x86_64 clang was run; it needs glibc 2.34 and libstdc++. Alpine: the sizes in `APKINDEX` of edge (clang,
  clang-libs, clang-headers, llvm-libs, lld-libs 23.1.8 and their C++ runtime).
- **Counts (M).** `grep` over the compiler's own emitted C of 2026-12-25, 141 MB: about 13,800 struct declarations,
  about 44,000 function definitions, 139 uses of `_Alignas`.
- **Sources read.** LLVM's Developer Policy, "IR Backwards Compatibility" (`llvm.org/docs/DeveloperPolicy.html`).
  Zig's release notes for 0.12.0 and 0.15.1 (`ziglang.org/download`), its README on building without LLVM
  (`codeberg.org/ziglang/zig`), and issue 16270 (`github.com/ziglang/zig`). The Rust reference, "Behavior considered
  undefined", and rust-lang/rust pull request 82834.

## 12. What the maintainer may want to overturn

1. **v0.3.0 moves by about two weeks** (§8), and it carries a default that is one to two weeks old. The C backend is
   one flag away for good, which is what makes that acceptable.
2. ~~Windows may flip after v0.3.0.~~ Overturned by the maintainer on 2026-12-29: v0.3.0 waits for Windows (§3.10, §8).
3. A machine with only gcc gets an error (§3.9). ("No bundled toolchain before v0.3.0" stood here until 2026-12-25; the
   maintainer overturned it, [`BUNDLED_TOOLCHAIN`](BUNDLED_TOOLCHAIN.md).)
4. **The C ABI for Yo's own calls** (LB-D3, LB-D5): about 1,500 lines the proposal's design did not need, bought for
   mixing by function, `auto`, and one meaning for an exported symbol.
5. **None of the facts that make programs faster before v0.3.0** (§3.7).
6. **Text, not bitcode** (§3.2).
7. **The surface is one flag, one emit flag and one build field** (§3.11).

## 13. What changes in other documents

With this PR: [`VERDICTS-137`](../verdicts/VERDICTS-137-llvm-is-the-default-backend-and-c-stays.md), the registry
rows, LOWERED_IR §16 and its marks, the dated notes of CODEGEN_PERFORMANCE and DIRECT_WASM_BACKEND, and
`plans/README.md`. The roadmap's rows and its non-goal line go in by the roadmap's own PR.

When the backend lands, by the release that makes each true: `AGENTS.md` (the architecture paragraph and its diagram),
`pack/context.md`, `docs/en-US/INSTALL.md`, `FFI.md` and their `docs/zh-CN/` twins, `scripts/install.sh` and
`install.ps1`, `.github/instructions/` (a file for `src/codegen/llvm/`), the README's positioning line, and
[`PORTABLE_C_DISTRIBUTION`](../reference/PORTABLE_C_DISTRIBUTION.md) (a note: `yo.c` is the C backend's output).
