# VERDICTS-113 — C0 Generation B: the compiler has two roots, `src/main.yo` (heap per target) and `src/main-system.yo`; the CLI moves to `src/cli.yo` (Fable 5.2, 2026-12-12)

Status: the verdict as delivered, on the four questions of the C0 Generation B lane (`v88-zsa`).

Fact base: `origin/develop` `01c9756f9`, read. **measured** = run with the installed seed `yo 0.2.87`, or counted on that commit. **read** = from source. *Judgment* = an assessment. No compiler was built. The probes are in `v113-probes/`.

## Verdict

| Q | Ruling | Confidence |
| --- | --- | --- |
| Q1, the heap per target | **Adopt (a):** a comptime `cond` on the compile target in the root, each arm importing its own heap module. Reject `heap.PlatformDefault` | 85% |
| Q2, where the declaration lives | **Adopt (a), with three amendments.** (1) The body module exports `cli_main`, not `main`, so `src/cli.yo` is not a root. (2) The second root is named for what it declares: `src/main-system.yo`, not `main-portable.yo`. (3) Every arm of the portable `yo.c` is emitted from it. Reject (b), (c) and any relaxation of E0960 | 80% |
| Q3, a library's heap | **Adopt (b), with two amendments.** (1) E0960's library half is reworded in c0b-1: today it states option (a). (2) The heap mix is filed now as a bug with a severity, and its error lands no later than c0b-3. It does not block c0b-1 | 75% |
| Q4, the split | **Adopt, with additions to c0b-1** (three scripts break otherwise, listed below), one measurement, and one rule: TLSF is ported once, in A3, in a form the global face can use. c0b-3 is not seed-gated on v0.2.88 and may land earlier if c0b-2 is done | 80% |

## What was measured

| Fact | Result | Label |
| --- | --- | --- |
| The per-target `cond` root (the lane's probe, re-run) | Emits for six targets all succeed. `linux-gnu` and `linux-musl`: the C names `mimalloc.h` and `mi_malloc_aligned`. `aarch64-apple-darwin`, `x86_64-pc-windows-msvc`, `wasm32-wasip1`, `wasm32-unknown-emscripten`: no mention, and no E0965 on wasm | measured |
| An untaken arm's import is not evaluated | Already load-bearing in std: `std/fs/temp.yo:83-84`, `std/sys/pages.yo:47-50`, `:257-258` import `../libc/windows` inside a `platform` arm | read |
| `platform` | `__yo_process_platform()`, folded from the target (`std/process/index.yo:30`). `build.yo`'s `host_allocator` reads `build.target_host`, the build host | read |
| Linux targets | Four triples (`std/build.yo:110`), exactly the four `host_allocator` lists. `Platform.Linux` covers them and nothing else | read |
| A test that imports a root with a declaration | E0960, naming the generated batch file as the root | measured |
| Importers of `src/main.yo` | One: `tests/internal/compile.test.yo:36` (five functions, `run_compile` among them) | measured (grep over `src/`, `std/`, `tests/`) |
| A root that imports `main` from a body module and re-exports it | Compiles and runs, with and without a declaration | measured |
| The body module compiled as a root, when it exports `main` | Builds and runs on the system heap; the only sign is the line "Using system allocator" | measured |
| The body module compiled as a root, when it exports another name | The link fails: `undefined reference to 'main'` | measured |
| A root whose `main` wraps the body's function, `main :: (fn(io : Io) -> unit)(cli_main(io));` | Compiles and runs. The proposed roots pass `yo fmt --check` | measured |
| `src/main.yo` today | 12,995 lines. `main` is three lines over `_run_main` (`:12992-12995`) | read |
| `compile src/main.yo` in the tree | 200 lines; 54 outside `plans/`, `issues/` and `code-reviews/` (18 in workflows, 14 in `scripts/bootstrap`). The lane's "about 300" is high | measured |
| The seed's bundled std | Has no `std/heap/mimalloc.yo`: a seed-run `check` or `compile` of the new root without `--std-path ./std` stops at "Module not found" on Linux | measured |
| `seed-cross-emit` | Emits the bundle C and the portable arm with the same flags today: all four legs have `bundle_allocator: system` (`release.yml:657-662`) | read |
| The Linux portable arms | `release.yml:1302`, emitted by the shipped musl binary with `--allocator system`; the two Linux legs are the only arms whose bundle heap differs from the portable heap | read |
| `scripts/bootstrap/libc_mimalloc/mimalloc.h` | Maps `mi_malloc`, `mi_calloc`, `mi_realloc`, `mi_free`, `mi_aligned_alloc`. The lane's `std/heap/mimalloc.yo` calls `mi_malloc_aligned`, `mi_realloc_aligned`, `mi_free` | read |
| `scripts/bootstrap/fixpoint_only.sh:15`, `:43` | Emits stage 2 with no `--allocator` and compiles it with a clang line that has no mimalloc sources | read |
| The declared-heap entry points | `__yo_malloc(n)` is `__yo_ga_alloc(n, 16)`; `__yo_calloc` is `alloc` plus a zeroing pass (`src/codegen/c/collection.yo:139-148`). The `--allocator mimalloc` arm maps them to `mi_malloc` and `mi_calloc` (`:114-115`) | read |
| Libraries in `std/build.yo` | `StaticLibrary` and `SharedLibrary` have no `allocator` field. A program reaches a Yo library through `extern("Yo", ...)` (`tests/cli-cases/build-link-static`) | read |
| E0960 in a library build | "the program that links the library chooses the process heap" (`src/main.yo:5791`); `yo explain`: "its blocks are freed by the program that links it" (`src/diagnostics-registry.yo:1184`) | read |

## Q1: the heap per target is a `cond` in the root

Adopt (a). The root reads:

```yo
//! The root of the `yo` binary: its heap and its entry point.
//!
//! The heap is chosen per compile TARGET. Each arm imports its own module:
//! importing `std/heap/mimalloc` is what links the bundled mimalloc, so the
//! import must not sit at the top of this file.
{ platform, Platform } :: import("std/process");
{ cli_main } :: import("./cli.yo");
global_allocator :: cond(
  (platform == Platform.Linux) => {
    { Mimalloc } :: import("std/heap/mimalloc");
    Mimalloc
  },
  true => {
    { System } :: import("std/heap/system");
    System
  }
);
main :: (fn(io : Io) -> unit)(cli_main(io));
export(main);
```

Reasons:

- **The table is the compiler's, not std's.** Linux has mimalloc because the bundles are musl and musl's malloc is slow. macOS and Windows have the system heap because mimalloc measured slower on this compiler's workload (`build.yo:29-38`, `plans/reference/WINDOWS_ALLOCATOR_DECISION.md`). Those are benchmarks of one program. A `heap.PlatformDefault` would publish them as a property of the platform, and every program that named it would link a vendored C library on Linux without saying so.
- **It is explicit.** The reader of the root sees which heap each target gets and where the link decision is made. `PlatformDefault` hides both behind a name.
- **It needs nothing new.** The declaration takes any comptime value; a `cond` whose arms have different types works on the seed (measured). Pruning an untaken arm's import is what std already depends on.
- **It fixes the host-for-target bug.** `host_allocator` asks which machine runs the build. A cross build to macOS from Linux gets mimalloc today. `platform` is the target.

Conditions:

1. The predicate is `platform == Platform.Linux`. It equals the four triples and needs no list.
2. Each import stays inside its arm. An `import("std/heap/mimalloc")` at the top of the file links mimalloc on every target and is E0965 on wasm. The module comment says so.
3. One cli-case pins the property the release depends on: a root with this `cond`, compiled with `--target wasm32-wasip1 --emit-c --skip-c-compiler`, succeeds and its C does not name mimalloc. `link-bundled-mimalloc-on-wasm` is the neighbour.
4. The workflows' per-target allocator fields (`matrix.allocator`, `bundle_allocator`) stop being arguments to `yo compile`. They stay as the expected value: they pick the hand-written clang line and feed `scripts/assert-binary-allocator.sh`. That makes the assertion the per-target test of this `cond` on every leg that has one.

## Q2: two roots and a body module

Adopt (a): `git mv src/main.yo src/cli.yo`, a new root `src/main.yo`, a second root for the system heap.

**The split is forced, and not by the test.** §7.3 needs two programs that differ only in their heap. Two programs are two roots, and each must reach the same `main`. A root cannot import the other root, because the other root declares (E0960, measured). So `main`'s body must live in a third module that declares nothing. The only free choice is which file keeps the name `main.yo`.

**The new root keeps the name.** Under (b) the 54 live `compile src/main.yo` lines, and every developer's habit, would build a compiler on the system heap with no diagnostic. Under (a) they build the declared one. `check src/main.yo` still evaluates the whole compiler through the import, so the two memory ratchets and the measurements quoted in `src/` comments keep their meaning.

**Alternatives that keep one root, rejected:**

- *E0960 relaxed for a module a test imports.* The declaration would then either be ignored or be adopted by the test binary. Ignored, a line that chooses the heap does nothing depending on who imports the file, which is what E0960 exists to prevent. Adopted, `compile.test.yo` links mimalloc because of a file it imports. Neither gives the portable arm its root.
- *`compile.test.yo` imports another module* (the five functions move to a `src/compile-command.yo`). It removes the test's import and leaves §7.3 unsolved: the second root still needs `main` from a module that does not declare. It is a fair refactor on its own merits and is not part of C0.
- *(c), a comptime build knob.* A new builtin, so a new Generation A and one more release. It also keeps a flag that selects the heap, which is what C0 deletes.

**Amendment 1: `src/cli.yo` exports `cli_main`, not `main`.** If the body keeps `export(main)`, `yo compile src/cli.yo` builds a working compiler on the system heap, silently (measured). That is option (b)'s hazard under a new file name, and it makes the system root a second spelling of something the tree already has. Renaming two lines (`main ::` and `export(main)` at `src/main.yo:12992-12995`) makes `src/cli.yo` a module only: compiled as a root, it fails to link. Each root then writes `main :: (fn(io : Io) -> unit)(cli_main(io));`. The rename stays above git's similarity threshold, so history follows the file.

**Amendment 2: the second root is `src/main-system.yo`.**

```yo
//! The `yo` binary on the C library's heap, on every target: its C needs
//! nothing outside libc. The portable `yo.c` is emitted from this root.
{ System } :: import("std/heap/system");
{ cli_main } :: import("./cli.yo");
global_allocator :: System;
main :: (fn(io : Io) -> unit)(cli_main(io));
export(main);
```

A second root is the exact design for §7.3. The portable file must compile with `cc yo.c -lpthread -lm`, and the property "links nothing bundled" is a property of a program, which the root states. The alternative of emitting the portable arm from `src/cli.yo`, relying on "no declaration means `System`", would rest the release's libc-only guarantee on the absence of a line. The name follows what the file declares rather than its first consumer: the two roots differ in one thing, the heap. A compiler under a sanitizer or an allocation counter on Linux wants this root too, and `main-portable.yo` would misname that use.

**Amendment 3: every arm of the portable `yo.c` comes from `src/main-system.yo`,** the four cross-emitted ones included. On macOS and Windows `src/main.yo` also resolves to `System`, so one emit could serve both today. Do not couple them: the job already pays for two emits per leg, and a later change to the `cond` must not change what the portable file needs. `release.yml:660` and `:1302` name the new root; `:657` drops `--allocator`; the `bundle_allocator` field stays as the expectation (Q1 condition 4).

## Q3: a library keeps its own heap entry points

Adopt (b), and retire the question to `issues/retired/` with the decision.

The reason is what a library artifact is. `build.static_library` and `build.shared_library` produce C-ABI artifacts for any host; the runtime helpers inside one are already `static` copies. Yo code that should share a program's heap is imported as source, and then shares it by construction. Option (a) would make every Yo library unlinkable from C in order to share one of several duplicated runtime parts. Option (c) is not portable to COFF.

Under (b) the rule is simple to state: **a library's blocks come from the C library's heap, always.** A library has no `allocator` field in `std/build.yo`, cannot declare (E0960), and after c0b-3 has no flag.

Amendments:

1. **Reword E0960's library half in c0b-1.** The diagnostic and `yo explain` give option (a)'s reason ("the program that links the library chooses the process heap", "its blocks are freed by the program that links it"). Under (b) the second sentence describes the bug. New reason: a library's blocks come from the C library's heap, the one any host shares; a library does not choose a heap. Both languages, the cli-case `global-allocator-in-a-library` and its golden.
2. **File the mix now, as a bug.** A program on a heap other than libc's (`allocator : Mimalloc` today, a declaration since v0.2.87) that links a Yo library and receives a `String` from it frees a libc block into its own heap. That is reachable on develop. It gets an `issues/` doc with a severity (S2: heap corruption with no diagnostic; the `extern("Yo", …)` declaration is the only trusted step), the reproducer and a failing test. The fix is the question doc's: `yo build` fails, naming the library, when an executable whose root declares a type other than `SystemAlloc` links a Yo library. It lands no later than c0b-3. c0b-1 does not wait for it: the compiler links no Yo library.
3. **No opt-in shared heap is planned.** `shared_heap : true` has no user. Reopen it when one exists.

## Q4: the split

Adopt: c0b-1 in v0.2.88, then A3, then c0b-2 and c0b-3 in v0.2.89.

The intermediate state is coherent, because Generation A defined it: flags still work for programs without a declaration, and a declaration with `--allocator mimalloc` is E0964. One consequence follows from the seed already carrying E0964: **every `--allocator mimalloc` on `src/main.yo`, seed-run steps included, goes in the same PR as the declaration**, and so does `build.yo`'s `host_allocator`. §7.1's "Seed steps … keep the flag until `SEED_VERSION` carries Generation B" is no longer true.

**c0b-1 also contains these, or the develop battery goes red:**

| Item | Why |
| --- | --- |
| `scripts/bootstrap/libc_mimalloc/mimalloc.h` gains `mi_malloc_aligned` and `mi_realloc_aligned` | The memory-ratchet job compiles the stage-2 C against this stand-in (`test.yml:2110`); the new C calls the aligned names |
| `scripts/bootstrap/fixpoint_only.sh` links mimalloc on Linux | Its stage-2 emit becomes mimalloc-flavored; the clang line has no `static.c` and no include path |
| `.github/actions/build-stage1`: the `allocator` input selects the clang line only | It passes `--allocator ${{ inputs.allocator }}` to a compile of `src/main.yo` |
| `--std-path ./std` on every seed-run command over `src/main.yo` in live docs | The seed's std has no `std/heap/mimalloc.yo`: `AGENTS.md:125`, `:151`, `CONTRIBUTING.md:59` and its zh-CN twin, `testing.instructions.md:323`, `src/README.md:90`. It can go again when `SEED_VERSION` is v0.2.88 |
| `tests/internal/compile.test.yo:36` imports `../../src/cli.yo` | The only importer |
| `AGENTS.md`, `src/README.md`, the instruction files that locate a function "in `src/main.yo`" | The functions are in `src/cli.yo` |
| Q1's cli-case, Q3's reworded E0960 | Above |

**One measurement, recorded in the PR.** On Linux the compiler moves from `mi_malloc` and `mi_calloc` to `mi_malloc_aligned(n, 16)` and to `alloc` followed by a zeroing pass. The second can raise RSS: `mi_calloc` skips zeroing fresh pages, and a zeroing pass touches them. Measure `check ./src` on a stage-2 binary before and after (wall, peak RSS, without `--emit-c`). This is a number for the release notes, not a gate. If it is large, see "What would change my mind".

**One TLSF port.** A3 ships `TlsfAllocator` over a region, and c0b-2 ships `heap.Tlsf`, the global face of the same allocator (§3.9, §7.1). A3 writes it in `std/heap/tlsf.yo` with state that is constant-emittable and initialized on first use, which is what E0961 demands of a global allocator. Then c0b-2 adds a `GlobalAlloc` impl and `heap.Debug`, and does not rewrite the algorithm.

**c0b-3 is not held by the seed.** Seed 0.2.87 accepts `__yo_build_executable` with seven arguments, and after c0b-1 no seed-run step passes `--allocator` for the compiler. If c0b-2 is done before the v0.2.88 cut, c0b-3 may land in v0.2.88. The plan of record stays v0.2.89.

## Plan edits

`plans/backlog/ZIG_STYLE_ALLOCATORS.md`:

- **§7.1, Generation B, the OPEN item (2026-10-27):** replace with "DECIDED (VERDICTS-113): a comptime `cond` on `platform` in `src/main.yo`, `Mimalloc` on Linux and `System` elsewhere, each arm importing its own module. No `heap.PlatformDefault`."
- **§7.1, Generation B, first bullet:** "`src/main.yo` is the root: the declaration and `main`. The CLI is `src/cli.yo` (the former `src/main.yo`), which exports `cli_main` and no `main`. `src/main-system.yo` is the second root, `global_allocator :: System;`. `build.yo` drops `host_allocator`."
- **§7.1, Generation B:** add the three pieces: c0b-1 (v0.2.88), c0b-2 and c0b-3 (v0.2.89), with Q4's table as c0b-1's contents.
- **§7.1, "Seed steps":** replace with "The seed carries E0964, so `--allocator mimalloc` leaves every compile of `src/main.yo` in c0b-1, seed-run steps included."
- **§7.1, "Library builds":** replace the open note and the `extern` paragraph with "DECIDED (VERDICTS-113, option (b)): a library keeps its own entry points, and its blocks come from the C library's heap. A library that declares is E0960. A program whose root declares a type other than `SystemAlloc` and links a Yo library is a build error that names the library (`issues/<the filed doc>`, due with c0b-3)."
- **§7.2, "A library and a program":** replace with two cases: a `System` root receives a `String` from a static library and frees it; a `LiveCount` root that links the same library fails `yo build`, naming the library.
- **§7.2, "The hot path":** add the before and after of `check ./src` on a stage-2 binary, recorded with c0b-1.
- **§7.3, "The portable-C arm's allocator":** "DECIDED (VERDICTS-113): `src/main-system.yo`. Every arm of the portable `yo.c` is emitted from it."
- **§5, row C0:** "Generation B: c0b-1 in v0.2.88 (the compiler's roots, `std/heap/mimalloc.yo`), c0b-2 and c0b-3 in v0.2.89."
- **§5, row A3:** "TLSF is written once here, in `std/heap/tlsf.yo`, constant-emittable and lazily initialized; c0b-2 adds its `GlobalAlloc` impl."

`plans/ROADMAP.md`: the v0.2.88 row reads "C0 Generation B, part 1 (the compiler declares its heap), A3"; the v0.2.89 row gains "C0 Generation B ends (`heap.Tlsf`, `heap.Debug`; `--allocator` on compile and build, `--heap-size`, `--debug-heap` and `AllocatorKind` deleted)".

`AGENTS.md`:

- Architecture table: `src/main.yo` is "The root: the compiler's heap (`global_allocator`, per target) and `main`"; add `src/cli.yo`, "CLI entry point and subcommand dispatch", and `src/main-system.yo`, "The root on the C library's heap; the portable `yo.c` is emitted from it".
- "Reading historical documents": add a row, "a function or line 'in `src/main.yo`' in a record before v0.2.88" reads as `src/cli.yo`.
- Build block: `yo compile src/main.yo --skip-c-compiler --std-path ./std`.

`issues/retired/2026-12-09-does-a-yo-library-share-the-heap-of-the-program-that-links-it.md` (filed under `issues/questions/`): moved to `issues/retired/` with a `## Decision` naming option (b), this verdict and the filed bug.

## What would change my mind

- **Q1.** A path that evaluates both arms of a comptime `cond` (the LSP, `yo doc`, a future whole-program check), since then the wasm arm is E0965 and macOS links mimalloc; the cli-case is there to catch it. Or a second program in the tree that needs the same table: then the table gets a name in that program's package, still not in std.
- **Q2.** A root-level declaration other than the heap that the portable build must also set differently. The second root would then be a build variant and `main-portable.yo` the better name. Or evidence that the `main` wrapper changes the emitted entry path; the probe shows none.
- **Q3.** A user who needs a Yo library and a Yo program on one custom heap. That is the opt-in form of option (a), designed then.
- **Q4.** A stage-2 `check ./src` that loses more than about 5% wall or RSS to the zeroing pass. The response is an `alloc_zeroed` member on `GlobalAlloc` with a default body, which is a compiler change and so its own two generations. It would be decided before c0b-3 deletes the `--allocator mimalloc` arm, which is the fallback until then.

## Findings

1. E0960's library message and its `yo explain` text state option (a)'s rule. Reworded in c0b-1 (Q3).
2. A program on a non-libc heap that links a Yo library frees the library's blocks into its own heap. Reachable today with `allocator : Mimalloc`; to be filed (Q3).
3. `seed-cross-emit` emits the same C twice per leg since all four legs became `system`. Left as it is: after c0b-1 the two emits come from two roots.
4. §7.1's "Seed steps" paragraph contradicts E0964 as built (Q4).
5. `AGENTS.md:125` and `:151` run `yo compile src/main.yo` without `--std-path`. That already resolves the seed's bundled std; after c0b-1 it fails on Linux (Q4).
