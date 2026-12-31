# Compile time and disk: faster than Rust, smaller than Rust

**Status: PROPOSED 2026-12-27. The goal is decided (`COMPILE_TIME.goal`); the orders of §5 and §7 are accepted by
the coordinator. B1 (#2794) and B2a (#2798) landed in v0.2.95. A1 was tried on Linux with a throwaway probe and is
decided: build it (§5.3). Nothing else is built.**

**The goal** (maintainer, 2026-12-27): *Yo compiles faster than Rust and uses less disk than Rust, at the least; as fast
as Blood, Silk and Zig if possible.*

This plan orders the work that serves that goal. It does not repeat the plans that hold the details:
[`EVALUATOR_PERFORMANCE`](EVALUATOR_PERFORMANCE.md) (items EP1 to EP18), [`PARALLEL_COMPILATION`](PARALLEL_COMPILATION.md)
(P0 to P5), [`CHUNKED_C_EMISSION`](../reference/CHUNKED_C_EMISSION.md), [`LLVM_BACKEND`](LLVM_BACKEND.md),
[`BUNDLED_TOOLCHAIN`](BUNDLED_TOOLCHAIN.md).

**M** marks a number measured for this plan on 2026-12-27, **R** one read from a log or a source, **E** an estimate. The
machine is the Linux box (32 threads, WSL2) with 10 to 14 other jobs on it, unless "M4" is written. Its seconds move by
half from one hour to the next, so compare within a table and not between tables. Instruction counts do not move.

## 0. The answer

1. **There are two problems, and they have different answers.** (A) A small program: Yo needs 14 s where rustc needs
   1.1 s, and 0.3 s with a fast linker. (B) The compiler's own build: 824 s on the M4. A comes first, because every
   user meets it on every command.
2. **A is one cost: the prelude and std are evaluated again by every process.** The user's own file is 0.3 s of a 14 s
   check. No tuning gives the factor of 10 and more that is needed. The evaluated state has to be stored once per
   toolchain, and the form to build is a **process image** (§5).
3. **B has one large mistake and then a long tail.** One quadratic sort was 30% of an emission. It is fixed (B1).
   After it, evaluation is about three quarters of what is left, and no function in it is above 8%.
4. **Yo already uses less disk than Rust per project** and per toolchain; what it lacks is cleaning up (§6).
5. **A 4-second self-build is not reachable by tuning** (§4.3).

## 1. Where Yo stands against the goal

One small program, from source to a debug executable (M, the median of five runs, load 12 to 14; `yo check` of the
second program was as slow as its whole compile, which is the noise of this machine):

| Program | `yo check` | `yo compile -O0` | `rustc` metadata only | `rustc` debug | `rustc -O` | `zig` debug |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `println`, released v0.2.94 (static musl) | 9.9 s | 16.4 s | 0.07 s | 1.09 s | 1.13 s | 1.18 s |
| `println`, this tree (glibc) | 13.1 s | 14.3 s | | | | |
| with `ArrayList` and `HashMap`, v0.2.94 | 20.7 s | 23.8 s | 0.07 s | 0.89 s | 1.10 s | |
| the same, this tree | 14.0 s | 13.9 s | | | | |

**The 1.1 s are not rustc's.** On this machine every link goes through a wrapper script of Nix that costs 0.5 to 0.7 s,
nearly all of it waiting. The same rustc with lld takes **0.3 s** (M, three runs), 0.07 s without the link. Yo's own link
has the same wrapper. The number to beat is 0.3 s, and §8 uses it.

A markdown renderer: markdown-yo (48,331 lines with its data tables, two artifacts, optimized) beside a program on
`comrak` 1.4.0 (26 crates). They are not the same program; the pair shows the order of size.

| Step | markdown-yo, `yo build install` (M) | `comrak`, `cargo build` / `--release` (M) |
| --- | ---: | ---: |
| Clean | 274 s | 38.6 s / 28.8 s |
| Nothing changed | 17.2 s | not measured |
| One line changed | 232 s | 4.1 s / 3.9 s |
| Output on disk | 43 MB, of which 42 MB is C text | 240 MB / 81 MB |

Two rows matter as much as the first table. **A build with nothing to do takes 17 s**, because `build.yo` itself is a
program that imports std. **One changed line costs a whole build**, because nothing evaluated is kept between processes.

The compiler itself:

| Phase | This box, M | M4, R (2026-12-27) |
| --- | ---: | ---: |
| Prelude | 5 s | |
| Evaluation of 495 modules | 1,508 s | |
| Codegen, collect | 297 s | |
| Codegen, emit | 881 s | |
| All of the emission | 2,692 s | 712 s |
| `clang -O2` | about 1,140 s, two at once | 112 s |
| Peak memory | 7.2 GB | 7.9 GB |

On the M4 a full rebuild was 210 s on 2026-08-23 (R). The source grew 2.7 times since then and the time 3.9 times.

## 2. The profile

Stack samples of one emission of `src/main.yo` (46,103) and of one `check src/main.yo` (151,053, whole stacks).

### 2.1 Codegen (a third of the emission)

| Share of codegen | What | Kind |
| ---: | --- | --- |
| 67% | `generate_type_declarations` (`src/codegen/types/generation.yo`): the order of about 7,500 type declarations | A scan of every type for every type, cloning each entry and hashing its id. **B1** |
| 17% | `collect_type` and `collect_types_of_registered_functions` | Repeated walks: `type_key` 14%, origin walks 10% |
| the rest | Function bodies, 100 to 140 s of the 2,692 | |

So the "emit is 29%, fork it" of [`PARALLEL_COMPILATION`](PARALLEL_COMPILATION.md) P3 was mostly this sort (a judgment:
the sort was not profiled then). **P3 has no reason left**: forked emitters would act on about 5%.

### 2.2 Evaluation

`check src/main.yo` is 3,968 G instructions (M; the ratchet had 3,847 G on 2026-12-20). By the first compiler function on
the stack:

| Share | Function | Kind |
| ---: | --- | --- |
| 7.9% + 2.9% | `_id_already_visited_type`, `_collect_some_types_into` | List scan: the visited list of a type walk is searched from the start at each step |
| 6.8% | `merge_and_check_envs` | Repeated walk: every variable of every frame, after each `cond` and `match` |
| 4.7% | `_frame_index_for` | Rebuilt name indexes, string keys |
| 2.7% | `generic_impl_entry_count` | A contract: it clones every registry list to count it (§3) |
| 2.4% + 1.1% | `_intern_key_into`, `_type_key_at` | String keys for types |
| 2.3% | `_carries_origin_inner` | Repeated walk of a type |
| 2.2% | `_canonical` (`module-loader.yo`) | A path hashed for each visibility question |
| 2.1% + 1.9% | `expr_info_table_get`, `get_func_type` | Hash lookups |
| 1.5% | `_classify_message` | Diagnostics built by trials that fail, then dropped |
| 1.4% | `function_param_mutation_mask` | Repeated walk of a body |

Against [`EVALUATOR_PERFORMANCE`](EVALUATOR_PERFORMANCE.md) §0, by category:

| Row of §0 | Then | Now | |
| --- | ---: | ---: | --- |
| The CTFE memo lookup | 25.8% | 1.5% | gone (EP1) |
| `_impl_type_captures_sig` | 8.1% | 1.8% | gone (EP2) |
| Generic-impl matching | 8.0% | 12.5% | still there: EP3 (c) and (d) are not built |
| Move-only and needs-drop questions | 4.9% | 7.8% | still there |
| Frame name-index builds | 4.2% | 4.7% | still there (EP4) |
| Module body summaries | 3.6% | 5.1% | still there |
| Specialization, re-evaluated per instance | 23.3% | 24.0% | still there (EP11 (b)) |
| `merge_and_check_envs` | 2.0% | 6.8% | new in the first rows |
| Clauses that walk | not listed | 2.7% and more | new (§3) |

A plain compile does not pay for YIR: none of the 46,103 samples has a frame of `src/yir`, `src/evaluator/yir-build`,
`src/evaluator/loans` or the verifier (M). When the loan-facts pass becomes the borrow checker (v0.2.96), it will; the
pass needs a row here from its first day.

### 2.3 A small program

| | Instructions, `check` | Samples under a function body |
| --- | ---: | ---: |
| Empty `main` | 12.6 G | 34% |
| `println` | 28.4 G | not sampled |
| `println`, `ArrayList`, `HashMap` | 37.4 G | 66% |

Collect and emit are 0.07 to 0.2 s. The C step is 1.4 s inside `yo compile`. Taken apart by hand, `clang -O0` on the
406 KB of C is 0.5 s, 0.34 of it reading the C and its 67 headers, and the link is 0.65 s through the wrapper and 0.15 s
with lld (0.06 for lld itself).
v0.2.95 stops building mimalloc at each compile (#2775), which the released v0.2.94 of §1 still does.

## 3. Contracts the compiler checks at run time

The compiler's source has 3,421 clauses (2,987 `ensures`, 434 `requires`), and every one runs in the built compiler.
Replacing all of them by `true` and building both versions the same way gives:

| Input | With the clauses | Without | They cost |
| --- | ---: | ---: | ---: |
| `println`, `ArrayList`, `HashMap` | 42.9 G | 40.1 G | 6.4% |
| `src/lexer.yo` | 90.5 G | 85.9 G | 5.1% |
| `src/main.yo` | 4,333.6 G | 4,166.8 G | 3.8% |

std's own clauses stay in both versions, so this is the cost of `src/`'s clauses only.

On the large input nearly all of it is one question, the first row below: answering it without a clone (B2a) takes 168 G
away, as much as removing every clause. On small inputs a few per cent may be left for the others; that was not taken
apart.

**What this does not say.** The maintainer wants contracts proved and then erased in users' programs
([`PROVED_BY_DEFAULT`](PROVED_BY_DEFAULT.md)), and nothing here is a reason to slow that work. The table covers the
clauses of the compiler's own source and nothing else. What std's clauses cost, and what a user's clauses cost in a
user's program, is not measured yet; a clause inside a hot loop can cost far more than these do.

The instruction counts of this section are of develop `7b71610839`, a day's work after the tree of §2.2.

3,011 of them compare fields, tags and lengths. 410 call something that searches, hashes or walks. Those are the class to
look at; the sites that matter for time, and what to do with each:

| Clause of | Calls | Keep in a release build? |
| --- | --- | --- |
| `inherent_impl_providers`, `_find_associated_type_in_impls`, `_headers_of`, `_abstract_associated_type`, `_register_checked_generic_impl` | `generic_impl_entry_count`: clones every bucket. 2.7% of a check, nearly all from the first | Yes. The count reads the lists in place now and clones nothing: §7.1, B2a |
| `generic_impls_snapshot`, `type_trait_methods_snapshot` | the same kind of count | Yes: called by the LSP's leak gate only |
| `fn_params` | `get_func_type` and `fn_param_slots`: the lookup its cache exists to avoid, 0.5% | No: move it to a test |
| `somes_all_opaque_values`, `type_has_unresolved_impl`, `bound_types_conflict`, `_type_is_closed`, `_names_type_variable`, `_names_type_variable_or_impl` | `get_all_some_types`: a second walk of the type, 0.3% | No: each repeats the walk its body has just made |
| `nominal_may_carry_origin`, `_holds_unnamed_origin`, `_origin_held_by`, `_type_origin_excess`, `associated_type_*`, `_associated_type_spelled`, `_layout_carries_origin`, `_type_holds_storable_loan` | `type_carries_origin`: a walk per call | Decide after the loan-facts pass, which owns these functions, is the borrow checker |
| `_note_origin_computed`, `settle_literal_component`, `argument_origin_type` and 14 more | `expr_info_table_get`: one hash lookup | Yes: under 0.05% together in the samples |
| `_type_bound_to_name`, `_value_bound_to_name`, `clause_trait_of`, `place_is_behind_reference`, `_wall_origin_name_is_static` | `get_variables_from_env`: builds a list to ask whether it is empty | Yes, with a "has a variable" question that builds nothing |
| `type_is_trivial_drop`, `_drop_does_nothing` | `type_contains_rc_cell_or_move_only`: a walk | No: move to a test |
| `_same_type` (YIR) | `type_key` of both types | No: it renders both types to compare handles |
| The kernel (`src/kernel/*`, 11 clauses) | `env.find` | Yes: the kernel is the part that must check itself |
| The rest (`.contains` and `.starts_with` on short strings, `contains_key` of a side table) | constant or short | Yes |

**A rule for new clauses**: a clause may read fields and ask one table; a clause that walks a type, a list or a registry
belongs in a test. A script in `scripts/` that lists the second kind would keep it so.

## 4. What the others do

### 4.1 Silk (commit `3a453827c`, source read, nothing run)

The claim of 4 seconds is right for what it measures. In CI run 52042060945 a compiler with no cache, `--backend=direct
-O0`, prints its last diagnostics 3.25 s after the step starts on a 4-core Linux runner, and 7.3 s on macOS (R). It is an
unoptimized build through Silk's own x86-64 backend and linker, on several threads. An optimized one is about 87 s with
the stages around it (R). The compiler is 496,619 lines without comments and tests; Yo's `src/` is 333,717.

| Silk's choice | Applies to Yo? |
| --- | --- |
| A type is a 32-bit index into an interned table; identifiers are interned | Yes: EP9 and EP10. Every walk of §2.2 becomes a lookup |
| Memory is left to the exit; a build makes a few hundred thousand allocations | In part: a check in Yo makes 2.3 billion. Ids remove most of them |
| Imports are a strict graph without cycles, and modules are compiled on several threads, each with its own arenas | No, as it is: Yo's `::` and `impl` are order-independent and demand-driven, and cycles are legal |
| Bodies are skipped by matching braces and parsed later | In part: parsing is 1.2% in Yo; checking bodies on demand (EP12) is the useful half |
| Compile-time functions run over a typed tree with a budget | No: in Yo types are values of the same evaluator, so evaluation cannot be put after checking |
| A direct backend and a linker of its own | Not now (§4.4) |
| `silk warm` compiles std ahead | Yes: §5 |

### 4.2 Blood (commit `13b4b35d`, source and CI logs read, nothing run)

The coordinator's reading of its CI is right: the seed builds the compiler in 61 to 66 s on 16 virtual cores; the
stage-2 step is 111 to 121 s on Linux and 292 to 311 s on macOS; its `ci.yml` records 1,164.7 s with one worker and two
LLVM threads against 431.4 s with six cores.

One Linux job with 8 virtual cores (160919518228) prints its own profile: **106.6 s of wall time: check 30.3 s, emit
17.4 s, LLVM 49.9 s over 278 modules, link 0.3 s**, 9.3 GB peak. The check used 177.6 CPU seconds and LLVM about 395. So
its self-build is roughly 650 to 700 CPU seconds, near Yo's 824 on one M4 core (different machines: the same order, no
more). **Blood is not fast because it does less. It uses the cores.**

It splits the work three times: queries of the checker run on workers against tables that do not change within a round,
and one thread admits their results in a fixed order; code is emitted into 128 or 256 shards chosen from the program
alone; each worker holds LLVM in its own process space and takes shards by cost. Its values have one owner and no counts.

**What stops Yo** is in [`PARALLEL_COMPILATION`](PARALLEL_COMPILATION.md) §2: hundreds of module-level mutable variables,
non-atomic `Rc` on every tree, and one evaluation order that the output depends on. Without removing any of that, forked
or separate processes can do: clang on chunks (B3), one child per entry file of `yo check <dir>` and of the tests (EP16,
P4). They cannot split the evaluation of one program.

### 4.3 Is a 4-second self-build reachable?

No, not by the items of this plan. After B1 to B5 the estimate is 250 to 300 s on the M4 (E). Four
seconds needs all of: types and names as ids; a check of a body that does not depend on the order of the others, so that
cores can be used; no instance evaluated twice; and a backend that does not go through clang. The second is a change of
the evaluator's model, and for a language whose types are compile-time values it is research. **Blood's figure, one to
two minutes on 8 cores, is the reachable neighbour**, and it needs the threads of B6.

### 4.4 A direct backend

Not in this plan. For a small program the C step falls to a few tenths of a second by A3, and for the self-build an
unoptimized clang run is 161 G instructions in all (R, LLVM_BACKEND §3.8), about 3 s on 8 cores (E). A direct backend
would save part of that and cost a second code generator for each target, beside two that are already planned. Look at it again when evaluation is under 30 s.

## 5. Order A: a small program, and an edit

| | Item | Expected | When |
| --- | --- | --- | --- |
| **A1** | The evaluated prelude and std are stored once per toolchain, as a process image | `check` of a small program from 10 to 13 s to about 0.5 s (E); a build with nothing to do from 17 s to under 1 s (E) | Linux v0.2.98 (it was v0.2.97), macOS and Windows v0.2.98 |
| **A2** | Bodies of std checked on demand (EP12) | At most 3 times without A1 (M: 66% of the samples are under a body); with A1, a smaller image and a cheaper first run | v0.2.98 to v0.2.100 |
| **A3** | lld as the linker, from the bundled toolchain; a runtime template that a program does not use is not in its C. Then ask [`BUNDLED_TOOLCHAIN`](BUNDLED_TOOLCHAIN.md) BT-D8 again (no precompiled runtime): its condition, a C unit above half of an ordinary build, holds once A1 is in | The C step from 1.4 s to 0.65 s with lld alone (M, by parts), to about 0.3 s with less C (E), to about 0.1 s with a precompiled runtime (E) | lld with the bundle, v0.2.97 to v0.2.99; BT-D8 at v0.2.100 |
| **A4** | Disk: a cap and automatic cleaning (§6) | | v0.2.97 |
| **A5** | The same image for a project: `yo-out` keeps the session, and an edit re-evaluates the changed module and what depends on it, as `check --watch` does (`mm_revalidate_plan`). What it costs is measured (§5.9) | An edit in markdown-yo: 3 s of evaluation in a leaf module, 14 s in one that most import (M, by `check --watch`), where the whole check takes 95 s | Directly after step 3 of A1 on Linux |

### 5.1 A1: which form

Measured for it: at the end of a `check`, the pages of the compiler's heap that hold data, and what is in them.

| Evaluated | Heap | gzip -6 | Words that point into the executable |
| --- | ---: | ---: | ---: |
| The prelude | 107 MB | 14 MB | 596 |
| The collections program | 161 MB | 26 MB | 602 |
| 95 public modules of std (72 s to evaluate) | 344 MB | 54 MB | 602 |

| | Process image | Warm process | Serialized interface |
| --- | --- | --- | --- |
| What it is | The heap after std is evaluated, written to a file and mapped at the same address, plus the module variables | A resident process that has evaluated std and forks a child per request (EP13) | A file per module with its names, types, impls and the bodies that generics need |
| Platforms | Linux, macOS, Windows: each can map a file privately at a chosen address | Not Windows, which has no `fork`; there a server must reset its state after each request | All, and a file could serve every host |
| When std, the compiler or a flag changes | The key is the hash of all three; another key is another file, and no file means today's path. The content is never interpreted, so it cannot be half right | The process must notice and restart; a stale one gives wrong answers | The same key, and a format to version with every change of the evaluator |
| Disk | 107 to 344 MB unpacked, 14 to 54 MB in the download | None; 150 to 400 MB of memory while it lives | 10 to 30 MB (E) |
| Addresses that change from run to run | The heap is at a fixed address, so its own pointers hold. About 600 words point into the executable and are corrected at load | None | None |
| The first run | None if it is shipped; else one evaluation, 5 to 72 s here | Full price, and again in each container and CI job | None if it is shipped |
| Can a release ship it? | Yes, per host: the finished binary writes it in the release job | No | Yes |
| Loading | Pages come in when touched; a few tens of milliseconds (E) | A fork | Rebuilding about 36 million words of graph (M: the non-zero words of the 95 modules), unless reading is lazy |
| Work | Small and at the edges: an allocator, a table of variables, a loader | Small on Unix; a protocol, a lifetime and permissions | Thirty registries and four id counters given a stable form; it waits for EP9 and EP10 |

**Position: the process image.** It is the only form that a release can ship, that gives the first run and a CI job the
same speed as the tenth, and that no later change of the evaluator breaks. EVALUATOR_PERFORMANCE §7 rejected "a
serialized prelude" and that reason still holds for the third column. It does not touch the first, where nothing is
serialized. The warm process is not built. The interface is the right form for the modules of a user's project one day,
because it is small and per module; it comes after types and names are ids.

### 5.2 A1: what to build

1. **std's modules get names that do not hold a directory.** The key of a module and the id of each function hold the
   absolute path of std today, so an image made in the release job would carry the build machine's paths. Use
   `std:/collections/hash-map.yo`, and turn it into a path only where a file is opened or a position is printed. This is
   worth having alone: the same program gives the same C on every machine.
2. **A census of the module variables** of `src/` and of the std modules the compiler uses (a text search finds about
   860). Each is one of: part of the evaluated state (goes in the image), a fact of the process (arguments,
   environment, working directory, options, handles, timers: never in the image), or a cache that may be dropped. The
   list is a file, and a new variable without a line in it fails a check. **This is the part that can go wrong
   silently, so it comes before the loader.**
3. **The emitted C can name its module variables**: a builtin that the compiler alone uses gives a table of address and
   size. A custom section would not do, because some are thread-local.
4. **An image heap.** While an image is made, the root's `global_allocator` takes blocks from one region at a fixed
   address with `std/heap/tlsf.yo`'s algorithm. In a normal run it is today's allocator with one comparison in `free`
   and `realloc`: a block inside the image is never given back. Writes to counts in the image copy that page.
5. **Write.** At a point where no evaluation is open: the used part of the region, the variables of class one, and the
   list of words that point into the executable. The list is found by a scan and proved by making the image twice at two
   load addresses: the two files may differ in exactly those words.
6. **Load.** Map the file privately at the address (`mmap` with "fail if taken" on Linux and macOS, `MapViewOfFileEx`
   with copy-on-write on Windows), correct the listed words, copy the variables. If the address is taken, the key
   differs, or a sanitizer is in the binary, evaluate as today, and say so under `--verbose`.
7. **Which modules**: the prelude, `std/build`, and what `fmt`, `string`, `collections`, `io`, `fs` and `process` reach.
   A module outside the set is evaluated on top. The set grows when A2 makes a module cheap to hold.
8. **Which key**: the build id of the executable, the hash of std's tree, the target, and every option that evaluation
   can read. An image for another target is made on first use and lives in the cache, under §6's cap.

**A module in the image that the program does not import must have no effect.** An impl is looked up through the
importing module's closure, which should give this; it is the claim to test first.

| Step | One PR each | Gate |
| --- | --- | --- |
| 0 | The C does not depend on modules the program does not use: three PRs, one per cause (§5.3) | The CLI case `an-unused-module-leaves-the-c-unchanged` |
| 1 | std's module names (item 1) | The C of ten programs is the same from two different std directories |
| 2 | The census and its check (item 2) | The check fails on a variable added without a line |
| 3 | The loader on Linux behind `YO_IMAGE=<file>` (items 3 to 6) | `check` of the `println` program at most 1.0 s on this box; the C of every program of the comparison set, and of the language suite's test programs, byte-identical with and without the image; the conditions of §5.3 |
| 4 | On by default on Linux, written by the release job, shipped packed | The language suite and the CLI cases both ways; the disk budget of §5.4 |
| 5 | macOS, then Windows | The same on each platform |

If step 3 finds that the C cannot be made identical with modules present that are not imported, the image holds the
prelude alone. That gives about 4.5 of the 10 s and A2 has to carry the rest.

### 5.3 The probe: go

2026-12-27, Linux x86-64, glibc. The C that develop's compiler (f032039a79) emits for itself was patched by hand: an
allocator that takes every block from one region at a fixed address while an image is made, a writer, a loader that maps
the file privately. The code is thrown away. The image holds the prelude and the base set of item 7.

**What it saves** (M, `instructions:u`, one binary with and without its image):

| | `println`, check | collections, check | `println`, to C | collections, to C |
| --- | ---: | ---: | ---: | ---: |
| Evaluated as today | 26.94 G | 35.49 G | 26.72 G | 35.64 G |
| With the image | 0.113 G | 0.73 G | 0.276 G | 1.29 G |

In time, the median of five at a load of about 45 on 32 threads: check 0.16 s and 0.98 s, to C 0.52 s and 1.54 s. A
whole `yo compile -O0` of `println` was 3.9 s of wall time and 2.5 s of CPU, nearly all of it the C compiler's. No Rust
or Zig program ran beside it, so this says nothing yet about the goal.

**What it costs to load**: 49 words to correct and 0.3 to 0.7 ms in most runs. A process that checks `println` touches
93 MB of the image.

**What breaks, and what each needs.**

1. **The C differs.** Names hold numbers that count what was read before: expression ids and the counters of hidden
   names; the count of instances in an enum's type key, and the ids of type variables in the types of generic
   definitions, which had no use in the C; and every generator the evaluator ever made got a frame. A program that
   imports a module and does not use it shows the same differences with no image. Step 0 fixes them. `yo compile` on a
   `*.test.yo` emits no test, so a comparison needs programs with a `main`.
2. **The image was used where it did not fit.** The probe checked the build only. A wasm program was accepted that must
   be rejected, because the image was made for Linux, and options that evaluation reads (`--report`, the `YO_*` knobs, another std)
   had no effect. 14 of 384 CLI cases failed with it; some only because the probe's wrapper prints progress lines, and
   the cases were not run without the image beside it. **Condition**: the target, the options, the debug knobs, std's content and the
   build id are compared before anything of the image is used, and a mismatch evaluates as today. Each of those 14
   becomes a test. `yo --verbose` says why; nothing else does.
3. **One to three words point outside.** Two are addresses in the main thread's stack: finished continuations
   (`__yo_continuation_t`) in the async runtime's per-thread pools, written over before they are read. The third is no
   address: two token offsets, `0x774b` and `0x76ed`, that together look like one. So one scan cannot tell a pointer
   from data, inside the executable's range either. **Condition**: the writer empties the pools, makes the image twice
   at two load addresses, corrects exactly the words that moved with the executable, and refuses to write when a word
   moved with anything else.
4. **Threads and files**: nothing. The evaluator has one thread and holds no file open at the point of writing.

### 5.4 The disk budget

The image that serves `to C` as well as `check` is 448 MB, 409 MB of it live data, so closing gaps gains little. One that
serves `check` alone is 233 MB. Packed with LZ4 they are 65 and 36 MB, with zstd -19 the larger is 31 MB.

Can the packed file be the only copy? Measured with 64 KB blocks unpacked on first touch, and with the whole unpacked at
the start by 8 threads (M, median of five, wall / CPU seconds, load 50 to 59, LZ4 level 9):

| | Mapped as it is | On first touch | All at once, 8 threads |
| --- | ---: | ---: | ---: |
| `println`, check | 0.40 / 0.22 | 1.11 / 0.62 | 0.80 / 1.37 |
| collections, check | 1.72 / 0.97 | 2.33 / 1.46 | 1.90 / 1.91 |
| `println`, to C | 0.83 / 0.56 | 1.93 / 1.13 | 1.38 / 2.60 |
| collections, to C | 2.62 / 1.76 | 3.34 / 2.28 | 2.73 / 3.29 |

No: it adds 0.4 to 2.0 s of CPU to every command, and the check of a `println` takes 0.22. First touch has a second
fault: a system call that is given a string in a block not yet unpacked fails instead of unpacking it (known from
`mprotect`, not met in the probe).

So the image lies unpacked in the toolchain, as `std.img` beside `std/`. The release archive packs it for the download, the
release job writes it with the binary that ships, and it goes when its version's directory goes: there is no second copy,
no cache and nothing to clean. The image is for one target, the one of the glibc host that writes it. On Alpine the same
binary has the target `*-unknown-linux-musl`, so it evaluates std there as before. **The budget, for step 4**:

| | As probed (M) | Budget | As built (M) |
| --- | ---: | ---: | ---: |
| In the download, packed | 31 MB (zstd), 65 MB (LZ4) | 40 MB | **32 MB** (gzip, as the archive is; `xz -6` 21 MB) |
| On disk, one image for `check` and `to C` | 448 MB | **280 MB** (250 MB until 2026-12-30: std grows with each batch) | **233 MB** |
| A toolchain with everything (51 MB, `yo-cc` 106 MB, the image) | 605 MB | **under 450 MB**; Rust has 624 MB | 390 MB |

448 MB did not ship. What went, by what the image of a stage 2 weighed after each step (file size; 560 MB at step 3):

| | MB |
| --- | ---: |
| Captured scopes share their lists | 490 |
| Small blocks without headers; name indexes made again; an `ExprInfo` of 12 words; the bodies of generic definitions left out | 419 |
| Generic `impl` members left out, five marks in one word, captured scopes read in place | 391 |
| The scopes and records of failed trials given back (the bug of a swallowed error that turned the release of scopes off, 2026-12-16) | 285 |
| A function's definition scope read in place | 236 |
| Two weeks of std and evaluator on top (batch 3 of v0.2.97) | 245 |
| Blocks of 24 and 56 bytes take that, not the next multiple of 16 | 233 |

What the 233 MB hold (M; `YO_IMAGE_VERBOSE=1` prints it by type when an image is written, the strings are from a scan of the
file):

| | MB |
| --- | ---: |
| Strings: 24 of names, of which 11 are distinct, and 13 of module texts and other bytes | 37 |
| The records of expressions, with their cells | 28 |
| AST nodes | 24 |
| Type nodes | 16 |
| Variables, with their cells | 13 |
| Tokens | 10 |
| The heads of strings | 9 |
| Compile-time values | 7 |
| Free, or not of a typed value | 12 |
| The smaller rows: tables, scopes, functions, lists | 77 |

No part shrinks the whole by a third. Of the modules, each measured alone over the strings, `fmt`, `error` and `assert`
(108 MB) and with its own imports, so that the numbers overlap: `fs` 84, `ordered-map` 37, `hash-set` 33, `time` 31,
`hash-map` 29, `process` 27, `btree-set` 22, `btree-map` 13, `bufio` 10, `deque` 7, `path` 6, `cli` 5, `build` 1.

**The heap costs nothing without an image**: a block is one question before mimalloc's function, and what the heap does
else is out of line. The first form had it inline, and the registers that it needs were saved at each of five million
blocks: a `println` to C took 16.77 G instructions instead of 14.83 (M; 14.71 without the image's heap).

The compiler itself gained the same: the check of a `println` without an image takes 122 MB and 19.7 G instructions
(151 MB and 21.5 G before the last row of the table), and with it 136 MB and 0.25 G. On the evaluator batch of v0.2.97 the
same check takes 119 MB and 15.2 G without an image, and 133 MB and 0.25 G with it (M, load 30 to 40).

With the image `yo test` over a twelfth of the language suite (41 files, 654 tests) takes 302 G instructions instead of
1,612, clang and the tests included (M, x86_64 Linux; 13 minutes at load 28, 19 without it at load 14 to 18).

A second lane can start steps 1 and 2 now; neither touches `src/evaluator/calls`, origins or borrows, which are
the loan-facts pass's until v0.2.96 is cut.

### 5.5 A checkout costs the same wherever it is

**The guarantee** (maintainer, 2026-12-27: *guarantee the compilation speed across git worktrees*; registry:
`COMPILE_TIME.path-free`). The same content in two directories gives

1. the same C, byte for byte, however the entry file is typed,
2. the same instruction count and peak memory, within 1%,
3. one build: what the first directory built, the second one copies, unless making it takes less (§5.10).

`scripts/bootstrap/worktree_gate.sh` checks all three, and that a build after an edit equals a clean one. CI runs it on
a small project on every develop push (`memory-ratchet`, part `work`), and on `scripts/build-site.yo` once a day
(`worktree-gate.yml`), which takes 19 minutes on this box. The daily run also checks that std, which lies in this
repository, is checked as std (76 s). The CLI case `shared-build-in-another-checkout` checks point 3
in every battery.

**The keys.** A module's key holds no directory: `std:/…`, `root:/…` for the project (the directory of the nearest
`yo.toml`, else of the nearest `build.yo`, else the target's own), `store:/<hash>/…` for a fetched package. `file://…` stays for any other file. A
module beside the root, in its repository or in a package it depends on by path, is `root:/../…`. `module_fs_path` turns
a key into a path, to open the file or to print a position; diagnostics print what they printed before
(`module_text`, and `scripts/cli-diff-test.sh` fails a case whose output holds a key). A file of std or of a package has
its key through a symlink too; two paths inside one project, one through a symlink, are two modules, since their relative
imports name different files. The language
server, `yo fix`, `yo doc` and `yo effects` name no root and work with paths.

**The shared cache** (`src/shared-cache.yo`), in `<cache>/objects/`:

- *Objects.* A C unit's object is named by the hash of the unit, the shared header, what the C headers give it (the
  preprocessor's output over every preprocessor line of the program), the flags, the C compiler, and the variables it
  reads. Debug information adds the unit's path.
- *Finished builds.* What a build reads is known only after it, so it is found in two steps. The key is the hash of what
  is known before: the bytes of the running compiler, the options, every `YO_*` variable but the ones listed as harmless,
  the C compiler, the linker and the libraries in its search path. Each record under the key lists every input: modules,
  manifests and lock files, C headers (by content, and by what they give), the files the linker names with `-t`, and the
  files whose appearance would change what is read. All are compared before the artifact is used.
- *The shell.* `nix develop` puts `<where it was entered>/outputs/out/lib` into the search path of every program. Nothing
  makes that directory, and it would make each checkout's programs differ, so `compile` leaves it out.
- An entry is written under a name of the process and renamed, so two builds may run at once.
- `YO_CACHE_MAX` caps the directory (§6), oldest use first. `--no-cache` turns all of it off.

What is not shared: Windows, wasm, `zig` and `emcc`; debug information on macOS; C options that name a file or this
processor (`-march=native`). A build that comes from the cache prints its warnings again.

**Not yet**: a checkout that differs in one file is evaluated again in full, and only the C units that did not change
come from the cache. The project image does that (A5). What it can take from here:

| Of the shared cache | For a project image |
| --- | --- |
| The names of modules (`root:/…`, `store:/…`, `std:/…`) | As they are. State that holds no directory can be mapped in any checkout |
| The compiler's content hash and the `YO_*` variables (`compiler_content_id`, `yo_environment`) | As they are: the conditions "build id" and "knobs" of §5.3 |
| The options (`shareable_options`) | Only those that evaluation reads. The C compiler, the linker, their environment, `--optimize` and `-o` are no part of an image's key, so a debug and a release build share one |
| The records `yo`, `file` and `absent`: modules, manifests, files read at compile time, and files whose appearance would change what is read | The same lines, with another use. For a finished build one difference means a miss. For an image the lines that differ are the list of changed modules that `mm_revalidate_plan` starts from |
| The records `headers`, `flag`, `say`, `err` | Not needed: they are about the C compile and the link |
| A name under the process, then a rename; `YO_CACHE_MAX` and the oldest use first | As they are |

So an image is found in two steps as well: the key without the module contents, then the record with the fewest
differences instead of the one with none.

### 5.6 An edit compiles the C units it changes, and no other

**Goal** (v0.2.97): after an edit that adds one generic instance, only the units whose code changed compile again. Before
this, all did: the 21 units with code, for one new `ArrayList(_P)` in a program that reads `src/parser.yo`. Two causes, each fixed at
its source.

**1. Each unit carries the declarations it reaches; there is no shared header.** The text that was `<base>_shared.h` is
split into declarations (`src/codegen/unit-declarations.yo`). A unit's file is what it mentions, what those mention, and
so on, then its functions. The object's key is the hash of that one file. A declaration that was left out by mistake
is a C error: an unknown type, an undeclared name, `-Werror=implicit-function-declaration`, or `sizeof` of an incomplete
type. What C would accept in silence is excluded by construction:

| What C accepts | Why it cannot happen |
| --- | --- |
| A macro that is missing (`#if NAME` is then 0), a pragma, an `#include` | Every preprocessor line, and everything between `#if` and `#endif`, is in every unit. What these mention is reached from every unit |
| Another declaration of the same name that says more: a definition beside a prototype, an attribute, an alignment, `inline`, `weak` | All declarations of one name travel together |
| An `__attribute__` line of its own, also one inside `#if` | It is part of the declaration that follows it. If the `#if` holds nothing but such a line, both go to every unit |
| A declaration that does something without being mentioned: `constructor`, `used`, `section`, `asm` at file scope | In every unit, as before |
| Text the splitter does not understand | In every unit |
| `_Static_assert` | In unit 0, which every program has. It holds or fails for the program, not for a unit |

So a unit sees what it saw before, less declarations of names that it does not contain. Reaching stops nowhere: a
type behind a pointer comes too. That is more than C needs, and it keeps the first row's argument simple.

**The order in a unit is its own.** The emission meets types and functions in an order that one more instance changes, and
eight units differed in nothing else. So the declarations are sorted by kind and text, each after those that C must have
read before it (a layout after the layouts it holds by value), and the functions by name. A wrong order is a C error too.
A `#pragma` or `#undef` among the declarations keeps the order of the text for all of them, since there C would accept
another order in silence. Today there is none.

**2. A number in a name is not an order in the program.** These were:

| The number of | Was | Is |
| --- | --- | --- |
| A function, among those made at one position (one per instance) | Its order in the emission | A hash of its own type and of the function around it, both without counts; the order only when two agree |
| A type variable in a key | Its order in the emission | Its order in that key |
| The captures of a closure, a generator | The row, the column and the offset in the file, so an edit above renamed them | The place in the enclosing top-level statement, as for functions |
| A static that holds a constant; a header check (E0638) | Its order in the emission | A hash of the constant; its place among the checks sorted by place |
| A local (temporaries, loop labels, hidden bindings) | Its order in the program | Its order in the function. Done on the finished text of a unit, for names that one function alone contains, so the one-file C is as it was |

**Measured** (2026-12-28, instructions, Linux x86-64, 32 units by module):

| | Before | After |
| --- | ---: | ---: |
| Units compiled again in the program above, of 21 with code: a string | 1 | 1 |
| ... a body in `src/expr.yo` | 21 | 1 |
| ... one new instance, `ArrayList(_P)` | 21 | 6, 35% of the bytes |
| ... that instance: clang at `-O0` over the units compiled again | 18.1 G | 4.0 G |
| ... the same at `-O2` | 40.0 G | 9.4 G |
| `src/main.yo`: the text of all units with their declarations | 422 MB | 152 MB |
| `src/main.yo`: clang at `-O0`, all units, nothing cached | 309 G | 243 G |
| `src/main.yo`, units compiled again, of 32: a string in `src/cli.yo` | not measured | 1 |
| ... a body in `src/utils.yo` | not measured | 1 |
| ... one new instance, `ArrayList(_Probe)` in `src/cli.yo` | not measured | 6, 34% of the bytes |
| ... that instance: clang at `-O0` over the units compiled again | 309 G if all 32 | 92 G |

- *The same code.* The 32 units of the compiler, in both forms, compiled at `-O2`: 24 objects are the same bytes, 8 have
  the same code and other names of local constants. (Before the functions were sorted, which moves them.)
- *The one-file C* of the program above is the old one with 2,032 names replaced one to one.
- *A clean build* saves clang's 66 G at `-O0`; splitting the text costs the emission 4 to 5 s. The emission itself is
  4,465 G, so an edit of the compiler still waits for that, and §5.2 to §5.4 are what shortens it.

**The limit.** A generic function's instances lie in the unit of the module that defines it, so a new `ArrayList(_P)`
compiles the unit of `array-list.yo` again, and that of the prelude for the drops. At `-O0` these two cost clang 0.8 G
and 1.2 G of the 4.0 G in the small program, and 30 G and 19 G of the 92 G in `src/main.yo`. In v0.2.97 this stays.

### 5.7 A round of `yo build --watch` begins with std evaluated

Built for v0.2.98, on Linux and macOS. The watch evaluates the modules of std that the last round used, and nothing of
the project. A round is a copy of the watch (`fork`), evaluates `build.yo`, and gives each compile to a copy of itself.
What a round evaluated ends with its process, so no later round sees anything of it. A change in std starts the watch
anew. On Windows a round is a new `yo build`, as before.

Wall time on a loaded machine, a round after an edit against a build of the same tree by a new process (M):

| Program | A round | A new process |
| --- | ---: | ---: |
| The cases of `tests/rebuild`, one to five files | 1.5 to 2.1 s | 14 to 22 s |
| markdown-it-yo, two artifacts | 47 to 48 s | 86 to 88 s |

The watch holds about 250 MB with markdown-it-yo (M). The project is evaluated as a whole in each round: that is
what A5 is about.

Where there is an image of std (§5.8) the watch takes that after its first round and evaluates only what a round used
beside it (`_hold_std`, `src/cli.yo`). It holds all modules of the image then, so it looks at all their files.

`scripts/bootstrap/rebuild_gate.py` compares each round with a clean build of the same tree: the C byte for byte, the
messages in their order, and the input lists.

A temporary's name counts how often its place in the source was evaluated, so a compile that starts from evaluated std
goes on from std's counts instead of 0 (`emission_occurrence_reset`). The image keeps them (`g_emission_occurrence`,
class `state`): a compile sets them to 0 before it takes the image, and a round that started with std does not.

**A module that is evaluated is not yet a module of the program.** A round holds what any artifact used, so the first
form gave a program the variables of `std/log` when another artifact of the build imports it. Now every module but
the prelude's sleeps until the program imports it, as those of the image do (`mm_put_modules_to_sleep`; the case
`a-variable-of-std-in-one-artifact` of `tests/rebuild`).

### 5.8 Step 3 as built

`src/std-image.yo` writes, checks and maps the image, `src/image-heap.yo` is the compiler's heap on Linux, macOS and Windows.
`yo __std-image <out> <command...>` writes one, `YO_IMAGE=<file>` uses it, `YO_IMAGE_VERBOSE=1` says `used` or why not.
Nothing uses one unasked: that is step 4.

- **Where the blocks are.** A process that writes an image takes every block from one region at a fixed address. A process
  that uses one has the region mapped (`MAP_PRIVATE`): a block in it is never given back, and one that grows moves out.
- **Which variables.** Codegen gives a compiler the table of its module variables, and the census
  (`src/module-variables.tsv`) says which hold evaluated state. A variable without a line stops the writer; before
  that, `scripts/check-module-variables.py` fails (CI `tree-hygiene`). So an image needs a compiler that a compiler with
  this code built.
- **What is no data becomes zero.** The C compiler copies a value with its padding, which holds what lay on the stack
  before: parts of addresses, and in a binary with a stack protector its random word. A glibc build had 21 such words,
  the static musl build that a release ships 4,924. So codegen gives a compiler a second table, of what each type of its
  state holds (`src/layout/padding.yo`, from the layouts that `YO_LAYOUT_CHECK` compares with the C compiler's), and the
  writer walks the state by it (`src/image-padding.yo`): the padding of every value, the bytes that a variant leaves
  unused, and a buffer past its container's length.
- **Which words move.** The image is written twice, by two processes. After the clearing a word may differ only by as much
  as the executable moved; each such word is listed and corrected at load (2,080 of them). Any other difference is an
  error that names the word's type and the byte in it. No rule guesses from a word's value what it is.
- **When it fits.** The executable (by a hash of its content, so a copy keeps its image), the target, the options and
  `YO_*` variables that evaluation reads, and the text of each module in it are compared before anything of it is used. If
  one differs, std is evaluated as without an image. Where std is does not matter: evaluated std holds about 4,800
  positions as text, for messages, and each names its module (`std/prelude.yo:7486:8`); an anchor (`-->`) gets std's
  directory when it is printed.
- **What holds it to that**: `scripts/check-std-image.sh <stage 2>` (CI, `bootstrap-fixpoint-stage3`). It compares the C
  and the messages with and without the image, for programs that compile and programs that do not; tries a wrong target,
  option, knob, std, and damaged files; lets two processes write one image at a time; and runs the 14 CLI cases of §5.3.

What it does (M; a stage 2 of 998c66c7d3 on batch 8, x86_64 Linux, each count the same in three runs, load 22; CPU seconds
are of a shared machine):

| | Without an image | With the image |
| --- | ---: | ---: |
| `println`, `check` | 21.33 G instructions, 13.9 s CPU, 162 MB resident | 0.25 G, 0.2 s, 191 MB |
| `println`, to C | 20.90 G, 13.0 s, 226 MB | 0.38 G, 0.5 s, 357 MB |
| `println`, to a program (`-O0`, clang included) | 13.6 s | 1.7 s |
| `ArrayList` and `HashMap`, `check` | 28.53 G | 0.65 G |
| `ArrayList` and `HashMap`, to C | 28.37 G | 1.11 G |
| `yo test tests/try.test.yo` | 32.5 s | 12.5 s |
| `yo test tests/closure.test.yo` | 35.0 s | 17.6 s |

`yo build` takes std for `build.yo` from the image too (M; stage 2 on v0.2.98's first batch, x86_64 Linux, three runs each,
the compiler and what it starts, C compiler and linker included):

| `yo build` of a `println` program | Without an image | An image for the compile alone | For `build.yo` too |
| --- | ---: | ---: | ---: |
| Nothing to do | 9.5 G instructions | 9.5 G | 0.26 G |
| After an edit | 31 G | 14.6 G | 5.4 G |

An image for `check` is 202 MB on disk, one for `compile` 490 MB (269 and 560 MB before captured scopes shared their
lists); writing one takes two evaluations of std. The mapped pages count as resident memory once they are read, which is
the 30 and 130 MB more. The 490 MB are why no image ships yet (§5.4).

### 5.9 What A5 costs

A5 stores the evaluated modules of a project over the image of std. `check --watch` already does the second half, an edit
in a process that holds the session, so its rounds give the time to expect after the image is mapped. One line changed
in the body of one function, the compiler of v0.2.95's last gate, load about 25 on 32 threads (M, seconds, two edits each):

| | Whole check | Edit in a leaf module | Edit in a module that most import |
| --- | ---: | ---: | ---: |
| markdown-yo 0.0.40 | 91 to 99 | 2.9 and 2.8 (`block/hr.yo`) | 14.3 and 14.6 (`common/utils.yo`) |
| `src/main.yo` | 1664 | 42 and 40 (`version-cache.yo`) | 213 and 179 (`utils.yo`) |

How large the image is, with the modules of the project added to those of std (M, a trial that is not in the tree):

| `check`'s image of | On disk | `check` with nothing changed |
| --- | ---: | --- |
| std | 273 MB | |
| std and markdown-yo | 744 MB | 176.5 to 0.18 G instructions, 95 ms |
| std and `src/main.yo` | more than 4 GiB: the writer's region was full after 56 minutes | |

After step 4 the image of std and markdown-yo, for `check`, is 535 MB. With it a `check` with nothing changed takes 0.65 G
instructions, 0.48 s CPU and 224 MB resident; without any image 148.1 G, 124 s and 455 MB. `src/main.yo` was not tried
again: its `check` takes 2,535 MB resident, 2,560 before step 4, so it may still not fit into the region.

**What works today is std's image only.** The trial had no check that a file of the project is the one it was made from: an
edited file would not have been noticed. A5 is that check, and the rounds of `check --watch` over the mapped state.

Two limits that the image of std does not have:

1. **A layer over another one must hold the words of the lower layer that evaluation changed.** Evaluating a project
   writes into the blocks of std's image: counts, caches, lists of impls. The upper layer is its own blocks and those
   changed words.
2. **One `TlsfHeap` holds at most 4 GiB**, so the region of one layer does too.

**The design** (not built):

1. **One layer, not two.** The project's image holds std's blocks as well, so there is no list of changed words. The
   allocator's state lies in the region (`src/image-heap.yo`), so a process that has mapped an image can go on taking
   blocks where the writer stopped, and store the whole region again.
2. **One writer.** std's image is written twice to find the words that move with the executable. A project cannot be
   evaluated twice for that. Yo's Linux release is a static executable at a fixed address, so none of its words move; a
   position-independent build of the compiler (a developer's) refuses to write a project's image. macOS moves every
   executable: there the process must start itself again without that (`posix_spawn` can ask for it).
3. **The start of a command.** The key as for std's image, and the path and content hash of every file evaluated. Files
   that differ go through the rounds of `check --watch` (`mm_revalidate_plan`, else the whole module and those that
   import it); a file that is new, or gone, is one of them.
4. **The end.** After the messages are printed and the command's status is known, a child (`fork`) writes the region to a
   new file and renames it, so the caller does not wait. One file per project and set of options, replaced each time.
5. **What must hold first**: a round gives the messages that a whole check gives. Two faults were found in the rounds in
   December 2026 (`issues/fixed/2026-12-28-check-watch-reports-e0601-for-one-type-after-an-edit-in-a-dependency.md`,
   `issues/2026-11-19-check-watch-reports-e0920-on-unchanged-lines-the-cold-check-accepts.md`, still open). A test that
   makes random edits in markdown-yo and in std, and compares each round with a whole check, comes before the default
   (`scripts/check-watch-rounds.py`, since v0.2.97).

**A second design, forward only** (proposed 2027-01-01, not built, not decided). An image is taken as it is, and nothing in it is
ever evaluated again: a module that changed, and the modules that import it, are simply not in the image that the build
takes. So it needs no round of `check --watch`, and it is right for the reason that std's image is right.

*It works with what exists* (M; markdown-yo 0.0.42 put into a copy of std, so that `yo __std-image` takes its modules; to C,
the entry file outside of the image):

| | Without the project's modules in the image | With them |
| --- | ---: | ---: |
| markdown-yo | 156.9 G, 139 s CPU (no image at all) | 13.7 G, 12.6 s; the same C, byte for byte |
| the same with its two largest generated tables emptied | 57.0 G, 48.5 s | 5.1 G, 4.5 s; the same C |

*What an edit costs then*: the changed module and all that import it. From the time of each of the 68 modules
(`--profile-json`, 102.7 s together), every module as likely to be edited: 4.2 s in the median and 9.0 s in the mean. For `block/hr.yo`
it is 3.8 s, where a round of the watch takes 2.4 s; for `common/utils.yo` 24.7 s against 5.2 s.

*Which image* (E, computed from the same times): modules are evaluated in the order of how many others import them, and
the image is stored in layers, each the pages that differ from the layer below. An edit takes the deepest layer that holds
neither the changed module nor one that imports it. With three layers the first edit of a module costs 25 s in the mean, and with
eight 20 s. The build after it puts that module and its importers last, so the next edit of it costs the 4.2 and 9.0 s above.

*What has to be built*: a process that uses an image goes on taking blocks in its region and stores it again (points 1, 2 and
4 of the design above, unchanged); layers; and the key of point 3, where a file that differs only chooses the layer.

*The price is disk* (M): std alone 238 MB, the project's code 129 MB more, and its two generated tables (33,000 lines) 417 MB
more, 12.6 KB a line. Rust's whole debug directory for `comrak` is 240 MB. `gzip -1` makes the 785 MB 117 MB, in 10 s, which
is too slow to do on each build. So the first piece would be to find what a finished body leaves behind that no later module
and no codegen reads, now that the tree emitter is gone. That lowers the peak memory of every compile too (690 MB here).

*Against the rounds*: they save 1 to 20 s more for an edit, but each depends on every state that an evaluation leaves being
taken back rightly, and for a compile the C has to be the same as well, which nobody has tried.
`scripts/check-watch-rounds.py` found no wrong round in 80 random
edits of markdown-yo, each made and taken back (seed 101, the two largest tables emptied). It compares the messages, and no C.

### 5.10 What a small build costs once std comes from its image

`println` in one line, one word edited between two runs, x86_64 (M; instructions of `yo` and all its children; a shared
machine, load about 40, so the seconds are CPU seconds and only their proportions count):

| | Instructions | CPU |
| --- | ---: | ---: |
| `yo compile`, the shared build on (the default) | 3.55 G | 3.3 s |
| `yo compile`, `YO_BUILD_NO_CACHE=1` | 1.11 G | 1.8 s |

Two thirds were the bookkeeping of the shared build (§5.5), which pays only when std is evaluated: five more runs of the C
compiler (`--version` twice, `-print-prog-name=ld`, `-print-search-dirs`, `-M`, `-E -P -dD`; 0.8 G) and SHA-256 over the
18 MB of libraries and headers that the compile read (1.6 G). A hit is not cheaper than the compile either: it hashes the
same files.

So (v0.2.99), when std comes from its image:

- a program with less than 1 MB of C, or 512 KB with `--optimize`, is neither looked up nor kept, and one unit of it is
  compiled and linked by one command (`_too_small_to_share`, `src/cli.yo`; the numbers behind the limit are in §5.11);
- the C compiler and `pkg-config` are asked for the second half of a key only when a build under the first half exists, or
  when there is a build to keep;
- the list of headers comes from the compile itself (`-MD`), for the depfile of `yo build` too;
- OpenSSL is linked only for a program that calls std's TLS runtime or has C of its own.

No answer of the C compiler and no hash of a file is kept between two runs, so none can be out of date.

Measured after it (M; stage 2, x86_64 Linux, the image used in every run, instructions of `yo` and all its children; two
runs each, equal within 1%):

| | Before | After |
| --- | ---: | ---: |
| `yo build` of `println`, after an edit | 5.35 G | 1.99 G |
| `yo compile` of `println` (135 KB of C), after an edit | 3.55 G | 1.03 G |
| the same, nothing edited | 2.30 G | 1.03 G |
| the same with `--optimize 2`, after an edit | 3.70 G | 1.15 G |
| `HashMap`, `BTreeMap` and `ArrayList` (333 KB of C), after an edit | 4.72 G | 2.22 G |
| the same, nothing edited | 2.31 G | 2.22 G |
| the same with `--optimize 2`, after an edit | 5.90 G | 3.34 G |
| the same with `--optimize 2`, nothing edited | 2.34 G | 3.34 G |

The last row is the price: a program just below the limit that is optimized and compiled again unchanged was a copy, and is
compiled now. `yo build` does not ask for that: it sees by itself that nothing changed (0.26 G).

### 5.11 What is left of a small build

Where one hit of the shared cache pays for one miss (M; x86_64 Linux, clang 21, the image used in every run,
instructions of `yo` and all its children, 2026-12-31):

| | C | not shared | a miss | a hit |
| --- | ---: | ---: | ---: | ---: |
| a program that reads a file | 860 KB | 3.0 G | 4.5 G | 1.6 G |
| the same, `--optimize 2` | 860 KB | 9.1 G | 10.7 G | 1.7 G |
| http-server-demo-yo | 1.2 MB | 8.0 G | 9.5 G | 1.6 G |
| the same, `--optimize 2` | 1.2 MB | 17.7 G | 19.3 G | 1.7 G |
| markdown-it-yo | 3.6 MB | 29.1 G | 31.4 G | 2.5 G |

A miss costs 1.5 G more than no cache, so a hit has to save as much: the compile must cost 3.1 G. The first program is
just below that without optimization, and the limit stands above it. The price is a second checkout of such a program:
it compiles for 3.0 G what it could have copied for 1.6 G.

The parts of a compile without the cache (M):

| | `yo`, to the C | `cc1` | of that, headers | GNU `ld` | `ld.lld` |
| --- | ---: | ---: | ---: | ---: | ---: |
| `println` | 0.26 G | 0.49 G | 0.25 G | 0.21 G | 0.06 G |
| `HashMap`, `BTreeMap`, `ArrayList` | 1.05 G | 0.90 G | 0.29 G | 0.21 G | 0.06 G |
| a program that reads a file | 0.67 G | 1.74 G | 0.34 G | 0.21 G | 0.06 G |

- **The compiler is asked once** (`src/cc-answers.yo`): `clang -###` gives its version, its linker and the directories
  of that linker in one run, and a `yo` gives the answers to the ones it starts. Each question cost 0.04 G, and 0.08 G
  through Nix's wrapper. Nothing is kept between two runs of `yo`.
- **`ld.lld` links the program** on Linux when it stands beside the clang of the build, `--target` is this machine and
  `--cflags` has no word for the linker (`_quick_linker`, `src/cli.yo`).
- **A small program does not read headers that nothing in it needs.** `<math.h>` was in every program for the spelling of
  infinity and NaN and for `fmod`; the C has gcc's and clang's builtins for them now. The synchronous system helpers (files,
  signals, the terminal, sockets) and their headers are there only when the program calls one of them, starts a task or a
  thread, or uses TLS (`_needs_sys_runtime`, `src/codegen/functions/generation.yo`). A program that names something of C
  itself (`c_include`, `extern`) has all of it as before, since its C may lean on them. `clang -c` of that C, x86_64
  Linux (M):

  | | before | without the helpers | without `<math.h>` too |
  | --- | ---: | ---: | ---: |
  | `println` | 0.53 G | 0.47 G | 0.34 G |
  | the same, `-O2` | 0.65 G | 0.59 G | 0.46 G |
  | `HashMap`, `BTreeMap`, `ArrayList` | 0.98 G | 0.92 G | 0.79 G |
  | the same, `-O2` | 2.11 G | 2.05 G | 1.91 G |
- **Not done, waits until LLVM is the default on Linux: the async runtime as an object of its own.** It is the same 184
  functions of C in every program with `io.async`, compiled again each time. In a shared object the program that reads a
  file costs 1.27 G instead of 1.68 G in `cc1`, and 4.80 G instead of 8.24 G with `--optimize 2` (M, by hand).

### 5.12 An edit of one line in a project: the ranking for v0.3.1

markdown-yo 0.0.42 (70,530 lines, 45,000 of them generated tables), one number changed in the body of one function of a leaf
module (`block/hr.yo`), std from its image, the bundled toolchain (M, 2027-01-01, x86_64 Linux, instructions of `yo` and all
its children):

| | Debug (`-g`, C in 4 units) | `ReleaseFast` (one C file) |
| --- | ---: | ---: |
| The project's modules are evaluated | 123 G | 123 G |
| Codegen: collect and emit | 10 G | 10 G |
| The C is cut into units, each with the declarations it reaches | 18 G | |
| The keys of the shared build, the link | 9 G | 225 G, with the C compiler |
| The C compiler | 3 G, 1 unit of 4 | |
| **The edit** | **163 G**, 156 s CPU | **359 G**, 268 s CPU |
| A clean build | 204 G | 358 G |
| Nothing to do | 0.6 G | 0.6 G |

68 of the 102 seconds of evaluation are the two largest tables (`emoji-data.yo`, `entities.yo`), which nobody edits. The
same edits in `check src --watch`, which holds the evaluated modules: 2.4 s in the leaf module, 5.2 s in one that most import
(`common/utils.yo`; it was 14 s in v0.2.95).

| Rank | Item | An edit saves | What it is |
| --- | --- | ---: | --- |
| 1 | A5, the project's image (§5.9) | about 120 G, debug and release | Large: the image's writer for a project, the choice of the image at the start, and less on disk |
| 2 | The C of an optimized program in units | 190 G of a release edit | The compiler can do it (`--emit-chunks`, `--no-chunk-lto`: 351 to 161 G). The program runs 11% more instructions without optimization across units, and with ThinLTO the edit stays at 339 G, since the link optimizes every unit again. **A question, not a repair**: `cargo build --release` does not compile incrementally either |
| 3 | The text of the units | up to 18 G of a debug edit, but 3 s of its 156 s (samples of CPU time) | Small. It is read and written byte by byte, seven times over, and all of it for each edit |
| 4 | The keys of the shared build | up to 9 G | Small to middle: a build that will not be found is hashed in order to be kept |
| 5 | Codegen for the functions that did not change | up to 10 G | Middle; only after A5, since the printed text of a function has to be kept with the image |

A call in a function's body costs the evaluator about 3 M instructions (M: programs of 400 to 3,200 calls), and more in a very long
function: 5.5 M at 3,200 calls in one. That is EVALUATOR_PERFORMANCE's subject. It shortens a clean build too, and a factor
of two there is worth 60 G here.

**Order.** A5 first: it is most of the edit in both columns, and nothing else is a tenth of it in seconds. §5.9 has two
designs for it, and the second needs no round of the watch. After A5 about 40 G are left, and 3, 4
and 5 are ranked again then.

## 6. Disk

| | Yo | Rust |
| --- | ---: | ---: |
| The toolchain | 51 MB without a C compiler, plus `yo-cc` at 106 MB unpacked (R) and an image: **under 450 MB** by the budget of §5.4, 636 MB with the image as probed (M) | 624 MB |
| A `println` program | under 1 MB | 4.9 MB (`target`, debug and release) |
| A markdown renderer | 43 MB | 240 MB debug, 81 MB release |
| The compiler itself | 176 MB, of which 151 MB is `yo.c` | |
| Caches kept across projects, this machine | 1.4 GB: 19 toolchains (about 900 MB), `solvers` 188 MB that nothing uses since v0.2.92, `verify-cache` 142 MB in 35,332 files, packages 126 MB | 1.7 GB in `~/.cargo` |

Zig's global cache on the same machine is 4.0 GB. Blood caps its cache and removes the oldest entries by itself, with a
lock and a pause between two cleanings (`compiler/drive/cache/prune.blood`).

What to do (A4):

1. **Clean up without being asked.** After a build, at most once a day: toolchains that no recorded project pins and
   that are not among the two newest; `yo_tmp_*` directories older than a day (39 here); `solvers/`; then the least
   recently used of `objects/` (done with §5.5), `verify-cache/` and images until the cache is under a cap. **Default
   1 GB**, `YO_CACHE_MAX` to change it. Packages are not counted: `yo cache gc` already knows which ones a project needs.
2. **Do not leave the C behind.** 42 of markdown-yo's 43 MB are C text next to the program it became. Write it to a
   temporary file unless `--emit-c-to` or a build option asks for it. `scripts/make-portable-c.sh` and the gates that
   read `yo-out/**/yo.c` ask for it.
3. **One image per installed toolchain**, removed with it.

## 7. Order B: the self-build

The letters are this plan's own: the "B3" and "B4" of the roadmap are steps of the loan-facts pass.

| | Item | Expected | When |
| --- | --- | --- | --- |
| **B1** | The order of the type declarations in linear time | 30% less time and 56% fewer instructions for an emission (M) | done, v0.2.95 (#2794) |
| **B2** | Scans and clauses that walk: the count of the impl registry (B2a), a visited set in `_collect_some_types_into`, a remembered answer in `_canonical`, the clauses §3 says to move | 10 to 15% of evaluation (E: the rows of §2.2 it touches add up to 17%) | v0.2.96 |
| **B3** | The development build: `scripts/dev-build.sh` builds with the newest compiler and keeps what it built for every worktree; `yo test --together` puts many test files in one binary. The C stays one file: chunks make a slower compiler (§7.3) | The same tree a second time: 2 s (M) | v0.2.96 |
| **B4** | `merge_and_check_envs`, `_frame_index_for` (EP4) and generic-impl matching (EP3 (c), (d)) | 10% of evaluation (E) | v0.2.97, after the loan-facts pass |
| **B5** | Types and names as ids (EP9, EP10); an instance is not evaluated again (EP11 (b)); literal tables read without evaluating each element (the two of markdown-yo are 94 s, 6% of evaluation) | Evaluation to about half (E); EP11 (b) alone up to 24% | v0.2.98 to v0.3.x |
| **B6** | Threads: one session object, trees that no longer change, then bodies on workers (P5) | 3 to 4 times on 8 cores (E, from Blood's check: 177.6 CPU seconds in 30.3) | v0.3.x |

Dropped: forked emission (P3), §2.1.

**What not to touch.** The old C emitter is replaced by a printer that reads YIR (v0.2.96 to v0.2.98) and deleted in
v0.2.99 ([`LOWERED_IR`](LOWERED_IR.md) §14), so nothing here speeds up the emission of bodies. The file of B1 is
outside that: type declarations are kept by both printers. The loan-facts pass edits origins, borrows and
`src/evaluator/calls` in v0.2.96; `_carries_origin_inner`, `merge_and_check_envs` and the early-exit walks of
`begin.yo` wait for it.

### 7.1 The first two pull requests

**B1, landed (#2794, v0.2.95).** `generate_type_declarations` keeps the graph as indexes: the number of types
each entry waits for, and the list of entries that wait for it. The emission reads an entry by its index. The C of
`src/main.yo` and of 21 test programs is byte-identical. Both compilers side by side on this box, `src/main.yo`:

| | Before | After |
| --- | ---: | ---: |
| Instructions | 11,956 G | 5,220 G |
| Codegen, emit | 784 s | 119 s |
| The emission | 2,266 s | 1,580 s |

**B2a, landed (#2798, v0.2.95).** `generic_impl_entry_count` adds the lengths of the lists in place. A
separate counter would have to be kept right by every push and purge. `check
src/main.yo`, both compilers built from the same tree by v0.2.94 and linked to glibc's `malloc` for the count (M):

| | Before | After |
| --- | ---: | ---: |
| Instructions | 4,435 G | 4,267 G (-3.8%) |
| Allocation calls | 2,547 M | 2,282 M (-10.4%) |

**B2.** Files: `src/evaluator/values/impl.yo`, `src/types/utils.yo`, `src/evaluator/module-loader.yo`,
`src/evaluator/utils.yo` (`fn_params` only).

1. `_collect_some_types_into` keeps its visited handles in a set once the list is longer than eight, and compares
   handles before id strings.
2. `_canonical` remembers the last path it was asked for, beside its table.
3. The clauses that §3 answers "No" become assertions in the internal tests of their functions.

Gate: `check src/main.yo`, `check ./std` and the C of `src/main.yo` unchanged; the instruction ratchet
(`scripts/bootstrap/memory-ratchet.tsv`) lowered in the same PR. Expected, after B2a: 10 to 15% off the 4,334 G of today's develop (E).

**The evaluator asks less twice, landed (v0.2.97).** Ten steps on one theme, B2 and a part of B4 among them: an
answer is remembered for as long as what it was read from stands. The memos are keyed by type object or by type key and
rest on epochs that move only when a registry gets an entry that somebody asked for and did not find
(`note_type_fact_missing`, `src/types/string.yo`). `YO_DEBUG_TYPE_KEY_MEMO_CHECK=1` finds each remembered answer again
on every hit and aborts on a difference. One tree, the C of `src/main.yo` byte-identical (M):

| Instructions | Before | After |
| --- | ---: | ---: |
| `check ./src` | 3,661.0 G | 2,183.9 G (-40.3%) |
| The emission of `src/main.yo` | 4,232.0 G | 2,654.1 G (-37.3%) |
| `check ./std` | 144.2 G | 112.1 G (-22.2%) |

What is left has no large row: no function of the evaluator itself is above 3% of a check.

### 7.2 Decisions of older plans to reopen

- **The allocator on macOS.** Yo links the system's, because mimalloc was slower there. It was then compiled in debug
  mode. With a release build of it put under the same compiler on the M4, `check src/lexer.yo` runs 25% fewer
  instructions and 12% less CPU time, and `check src/evaluator/utils.yo` 15% and 3% (M, four rounds and one). A small gain,
  for a small change in `src/main.yo`.
- **The C compiler of `nix develop`.** The same C runs 11% more instructions when this box's clang builds it than when
  the Mac's does (M: 102.9 G and 92.8 G for `check src/lexer.yo`). The hardening flags that the Nix wrapper adds are
  about half of it (97.0 G with them off); the rest is the other clang. So two binaries are compared only when one C
  compiler built both. Yo's own code did not change here: the C that v0.2.94 emits for the compiler and the C that
  today's compiler emits, built by one clang, run within 0.03% of each other.
- **The Linux release is static musl.** It was 1.64 times slower than a glibc build of the same source on 2026-11-10 (R).
  §1's pair cannot decide it: the two binaries are different sources, and the musl one is faster on one program and
  slower on the other. It needs its own measurement, in one source and with instructions counted.

### 7.3 Why a compiler built from chunks is slower

`check src/token.yo` with compilers built from about the same source (v0.2.95), C by clang 21 at `-O2`, no hardening flags (M, 2026-12-28).
A chunked build is 32 units, by module, linked with lld and ThinLTO:

| The C of the compiler | Instructions |
| --- | ---: |
| One file | 37.1 G |
| Chunks, ThinLTO as `yo compile` asks for it | 43.5 G |
| `-import-instr-limit=1000` (default 100) | 43.5 G |
| `-inline-threshold=325` (default 225) | 40.8 G |
| Both limits | 38.7 G |
| Functions that only one unit uses are `static` again (21,577 of 43,141) | 41.8 G |
| `static` again, and both limits | 37.0 G |

So two things are lost, and both can be had back. Chunked emission takes `static` off every function, and clang inlines
a function with one caller far more readily when nothing else can call it. And ThinLTO imports only small functions.

So an optimized `--emit-chunks` build has the repair since 2026-12-28 (`_ca_function_homes` in `src/codegen/chunk-assembly.yo`): a
function named in one chunk only keeps `static`, with its prototype in that chunk alone, and the ThinLTO link inlines up to 325. `check
src/token.yo` then cost 39.2 G, and the link 1,578 G where it cost 1,614 G. The import limit stays at its default: 1,000 brought the
check to 37.0 G and the link to 2,290 G. Finding the functions costs an emission in chunks 61.5 G, 1.2% of it.

**On many cores the units win** (M, 2026-12-29; `src/main.yo` of v0.2.97 in 32 units by module with the declarations of §5.6; clang and
lld 21, 8 jobs; Ryzen with 32 threads at a load of 20 to 45, one run each; the last column is `check src/token.yo` with that compiler):

| The C of the compiler | clang and link | Wall time | The compiler |
| --- | ---: | ---: | ---: |
| One file, `-O2` | 1,993 G | 1,500 s | 30.9 G |
| 32 units, `-O2`, ThinLTO | 2,540 G | 286 s | 31.6 G |
| 32 units, `-O2`, no LTO | 1,304 G | 154 s | 63.4 G |
| 32 units, `-O0` | 240 G | 30 s | 284.6 G |

- One file is one thread.
- Without LTO the compiler does twice the work: one `check ./src` with it loses more than the build saved.
- Memory at 32 units: the 8 compiles together peak at 2.4 GB, the link with 8 threads at 1.6 GB. The link of 512 units peaks at 1.2 GB
  with 8 threads (202 s) and 2.4 GB with 32 (139 s).
- The Mac mini (M4, 10 cores, Apple's clang and `ld`, 8 jobs, 2026-12-30): one file 262 s; 512 units 24 s and the link 83 s, after a
  string in `src/cli.yo` 1.4 s and 10 s. The compiler from units runs 3.4% more instructions (`check src/token.yo`: 32.5 G and
  31.5 G). The build never held more than 4.0 GB, in the emission; with one file 5.1 GB.
- A real `yo build -Dunits=512` on Linux at a load of 25: 1,628 s, of them about 90 s for the compiles and 185 s for the link.
- The default build of 512 units on Linux, in a cgroup of 8 GB without swap (`yo build --cc clang`, clang and lld 21, 8 jobs,
  2026-12-30): it finishes without an OOM kill, and the cgroup's peak, page cache included, was 7.7 GB.
- **An edit makes the link work again** for each unit that takes a function from the edited one: LLVM keys the result of a unit by the
  whole content of every unit it takes from. Nearly all of 32 units take from each other. So more units help, although the
  declarations that each carries grow the C from 161 to 184 MB (another emission of nearly the same source; the seconds are compile +
  link):

| Units | A clean build | The compiler | A string in `src/cli.yo` | A body in `src/utils.yo` |
| ---: | ---: | ---: | ---: | ---: |
| 32 | 70 + 195 s, 2,542 G | 31.7 G | 26 + 182 s, 31 units linked again | 5 + 179 s, 32 units |
| 128 | 63 + 190 s, 2,725 G | 32.0 G | 10 + 158 s, 65 units | 2 + 189 s, 104 units |
| 512 | 66 + 169 s, 2,998 G | 32.0 G | 9 + 52 s, 7 units | 2 + 117 s, 169 units |

- On `check ./src` the compiler from 512 units runs 3.8% more instructions than the one from one file: 4,083 G and 3,933 G (M,
  2026-12-30).
- It emits the same C as the one from one file (M: 32 units, `src/main.yo`, 182,729,558 bytes).
- Taking less does not help: in 32 units with `-import-instr-limit` at 30, 10 and 5 the link after a string still costs 98%, 91% and
  77% of a clean one, and the compiler 35.7 G, 45.0 G and 46.6 G.

What follows from it:

- **`yo build -Dunits=512`** builds the compiler that way (`build.yo`). `yo build` passes `--chunk-by module --chunk-fallback` for an
  optimized artifact with `emit_chunks`: with gcc, or where no linker of clang reads bitcode, it is one file, and a line says why. The
  link runs on `lld` where clang finds one and keeps its results among the shared objects. Since the seed v0.2.97 it is the
  default on Linux and macOS, where it was measured. What is released and what CI measures stays one file (`-Dunits=1`).
- **For a user's `yo build`** nothing changes: a debug build has units and no LTO, an optimized one is one file unless its build file says
  otherwise. For clang and the link on
  the same machine: 140 KB of C (`println`) take 1.8 s as one file and 2.4 s in 8 units, 3.7 MB (a program that reads `src/parser.yo`)
  27 s and 13.5 s, in 32 units 19 s. So it pays from about 1 MB of C, with few units for a small program.

### 7.4 A released compiler is compiled with a profile (v0.2.98)

clang can inline and lay out a program by the counts of an earlier run: build the C to count (`-fprofile-generate`), run some
programs with it (the training), and build the same C again with the counts (`-fprofile-use`). The C stays the same, and so does
what the compiler emits; only its machine code changes. `scripts/release-profile.sh` does it, in the job that ships the binary.

**What it brings, on programs that were not in the training** (M, 2026-12-30: the C of v0.2.97's third batch in one file at `-O2`,
clang 21, Linux, mimalloc; the two compilers run at the same time on two pinned cores, then change places; every pair is
listed; the last three programs were paired with another setting, in the next table):

| The program | Instructions | Cycles |
| --- | ---: | ---: |
| `check ./src` | 2,075 G to 1,510 G (-27.2%) | -27.7%, -23.8% |
| The emission of `src/main.yo` | 2,405 G to 1,781 G (-26.0%) | -23.4%, -20.8% |
| The emission of markdown-yo | 174.3 G to 132.8 G (-23.8%) | not paired |
| `check ./std` | 104.2 G to 73.9 G (-29.1%) | not paired |
| The emission of a hello | 14.7 G to 10.3 G (-29.9%) | not paired |

**The settings that were compared** (M; G instructions, and G cycles of two runs. The plain compiler ran in a pair with "frontend
counts", which ran in a second pair, an hour later, with "IR counts": compare cycles within a pair only):

| | Plain `-O2` | `-O3` | Frontend counts (`-fprofile-instr-generate`) | IR counts (`-fprofile-generate`) |
| --- | ---: | ---: | ---: | ---: |
| markdown-yo | 174.3 | 172.7 | 151.9 | **132.8** |
| `check ./std` | 104.2 | 103.3 | 79.8 | **73.9** |
| A hello | 14.7 | 14.6 | 11.2 | **10.3** |
| markdown-yo, cycles, pair 1 | 209, 205 | | 171, 170 | |
| markdown-yo, cycles, pair 2 | | | 182, 162 | 152, 150 |
| The binary | 26.9 MB | 27.6 MB | 25.4 MB | 35.9 MB |

- **Counts in LLVM's IR are the fastest; the binary is a third larger.** Speed decides (maintainer, 2026-12-30). `-O3` brings
  less than 1%, with counts nothing.
- **The training**: `yo check` of nine files of the language suite (async-await, rc, comptime, move-only, basic, dyn, coroutines,
  iterator-combinators, closure-capture-list) and the emission of twelve programs of `tests/codegen-bootstrap`. Closures, `async`
  and `Dyn` are among them. No program of the first table is, and no source of the compiler. All of them read the prelude and
  parts of std, as every program does. `yo test` cannot train: its children end with `_exit`, which writes no counts.
- **The output is the same** (M): the compiler with the profile emits `src/main.yo` byte for byte as the plain builder does, and
  markdown-yo, the hello and the 146 programs of the codegen corpus as the plain compiler of the same C does.

**A profile fits only the C it was made from.** It finds a function by its C name, and it checks the shape of the function: of its
source for frontend counts, of its LLVM IR for IR counts. clang drops the counts that do not fit and says so only when asked.

- Counts of the C that the stage before had written gained 2% on a hello where the C's own gained 24%: the names of the functions differ
  between the two (M). So the training runs on the C that ships.
- IR counts of one architecture on the other of the same system do not fit 2,460 functions of linux-arm64, 3,246 of macos-x64 and
  1,671 of windows-arm64 (M, run 52678049202). So each target counts for itself.
- Frontend counts are the opposite: those of linux-x64 fitted on the four other targets where it was counted (not
  macos-x64) but for 0 to 11 functions (M, runs 52641092258 and 52644711176). They gain less.

**What the release does.** `musl-bundle` (both architectures) compiles its stage-2 C this way inside Alpine, and
`seed-bundles-cross` the C of macos-arm64, macos-x64 and windows-x64. The script fails the job when a training program writes no
counts, when more than 1% of the functions have no counts that fit, and when the finished compiler emits other C for the twelve
programs than the counting build. The Linux jobs keep their own gate: the shipped binary emits the tree again and must give the C it
was made from. `profile=false` at the dispatch gives the plain builds back.

**The five targets on GitHub's runners** (M, 2026-12-30: the C of v0.2.96, two or three runs each on shared machines; Linux and macOS
are user time, Windows wall time; the times of the script are its counting build, training, and build with the counts; the plain
compile on Linux includes the installation of Alpine's packages):

| Target, clang | `check ./std` | A hello | The plain compile | The script |
| --- | ---: | ---: | ---: | ---: |
| linux-x64 musl, 17 | 18.4, 18.0 s to 13.9, 13.8 s | 2.7, 2.7, 2.7 s to 2.0, 2.0, 2.0 s | 398 s | 603 + 40 + 705 s |
| linux-arm64 musl, 17 | 32.6, 33.3 s to 28.7, 28.8 s | 4.7, 4.9, 4.7 s to 4.3, 4.2, 4.4 s | 641 s | 1,210 + 69 + 1,099 s |
| macos-arm64, Apple 21 | 29.5, 34.1 s to 21.4, 21.7 s | 3.7, 5.4, 3.8 s to 3.4, 3.6, 3.5 s | 528 s | 787 + 71 + 933 s |
| macos-x64, Apple 21 | 61.4, 60.1 s to 51.4, 50.7 s | 8.6, 8.7, 8.9 s to 7.1, 7.8, 7.6 s | 931 s | 1,312 + 152 + 1,142 s |
| windows-x64, 20 | 28.1, 28.5 s to 22.4, 22.3 s | 4.0, 3.9, 3.9 s to 3.1, 3.0, 3.1 s | 226 s | 327 + 55 + 358 s |

In all five every function has counts that fit, and the finished compiler emits the twelve programs as the counting build does. On the
four targets where it was tried (all but macos-x64) it also emits `src/main.yo` as the C it was made from.

The emission of `src/main.yo` on the two Linux targets, one run each: 519 s to 462 s and 891 s to 800 s.

**The time.** The release of v0.2.96 took 88 minutes, and linux-arm64-musl was its longest job with 83. The script adds 29 minutes
there, 16 to linux-x64-musl, 28 to macos-x64, 21 to macos-arm64 and 9 to windows-x64 (M). The other four still end before
linux-arm64-musl, whose two later emissions get about 3 minutes shorter. So a release takes about 115 minutes (E).

**What stays as it is:**

- **windows-arm64 is compiled plain.** LLVM's installer has no counting runtime for arm64. Frontend counts of windows-x64 gained
  20% there (M); that costs a second counting build in the windows-x64 job and a job that waits for it.
- **`yo.c`** is published as before, and whoever builds from it gets the plain compiler.
- **A development build** has no profile. In units it would gain (`check src/build-runner.yo`: 2,660 G to 2,030 G with counts of
  `check src/token.yo` and a small emission, M), but its clean link costs 3,298 G where it cost about 2,240 G, and the profile
  ages with each edit.

## 8. Targets

Same machine, same hour. Every column after the first is estimated.

| | v0.2.94 | v0.2.96 | v0.2.98 | v0.2.100 | v0.3.x |
| --- | ---: | ---: | ---: | ---: | ---: |
| `println`, source to program, both with lld (rustc 0.3 s) | 45 times | 35 | 4 | 2 | **under 1** |
| A build with nothing to do | 17 s | 14 s | 1 s | under 1 s | under 1 s |
| One line changed in markdown-yo | 232 s | 190 s | 120 s | 80 s | 5 s (A5) |
| Self-build, M4 | 824 s | 480 to 520 s | 400 s | 250 to 300 s | 80 to 120 s with B6 |
| Toolchain on disk, Rust 624 MB | 51 MB | 51 MB | under 450 MB (§5.4) | under 450 MB | under 400 MB |

**For the smallest program the goal is reached last.** A1 brings Yo from 14 s to about 1.2 s; what is left is mostly
reading C, and rustc has 0.3 s because its std is compiled already. Going under it needs the question of BT-D8 answered
the other way, or a body printed as LLVM IR with no C unit beside it. Say "faster than Rust" for this row only when the
benchmark prints a ratio under 1.

**For a program with dependencies the comparison is kinder**: `comrak` and its 26 crates take 39 s to build in debug.
There a clean build is within reach through B2 to B5, and an edit only through A5. Zig's debug build of a `println` is
0.9 to 1.2 s here with its cache warm, so the same row covers it. Blood and Silk are B6's question.

## 9. The benchmark

`scripts/bench/compile-time.py` compares Yo with rustc and zig on one machine. It reports and gates nothing; the
instruction ratchet gates.

- **Programs**, in `tests/bench/compile-time/`, each in the three languages: an empty `main`; `println`; `println` with
  `ArrayList` and `HashMap`.
- **Steps**: check, debug build and release build of each; and for the last one as a project of `yo build` and `cargo
  build`: a clean build, a build with nothing changed, a build after one string in `main` changed.
- **For each**: the median wall and CPU time, the bytes in the output directory, and the ratio Yo ÷ rustc of the same
  run. `--json` appends one line per step. The ratio is what is compared between releases, because machines differ.

One run each on 2026-12-28 with the compiler of v0.2.95's last gate, load 17 on 32 threads (M, wall seconds). It says where Yo stands before A1; it
is one run, so read the ratios to one digit:

| | Yo | rustc 1.97 | zig 0.16 | Yo ÷ rustc |
| --- | ---: | ---: | ---: | ---: |
| `println`, check | 13.8 | 0.40 | 1.3 | 35 |
| `println`, debug build | 14.5 | 1.6 | 1.4 | 9 |
| collections, check | 18.0 | 0.55 | 1.2 | 33 |
| collections, debug build | 19.5 | 1.7 | 1.4 | 12 |
| project, clean | 24.9 | 7.9 | | 3 |
| project, nothing changed | 5.8 | 3.9 | | 1.5 |
| project, one string changed | 23.9 | 5.3 | | 4.5 |

rustc links with the C compiler's linker here, not lld, so its builds are slower than the 0.3 s of §8; and `cargo` is
rustup's, which adds to each of its commands. Its CPU time for the project was 3.0, 0.3 and 0.9 s.

Not in it yet: markdown-yo beside `comrak`, the compiler itself, the bytes of the installed toolchain, and a job that
runs it weekly and at each release.

## 10. Not checked

- §5.3 is one Linux machine and one base set. No image was made with a sanitizer.
- No C was byte-identical with the image in the probe; that is step 0's work.
- The B rows are shares of a profile on a loaded box. Shares overlap, so they do not add up.
- How many chunks one edit makes dirty was not measured. Function names are hashes of a position now, not numbers from a
  counter, so CHUNKED_C_EMISSION's caveat that every edit renames later modules is out of date; an edit still moves the
  positions below it in its own file.
- No Windows machine was used.
