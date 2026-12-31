# Zig's allocator catalog in Yo: `std/heap`, and the real arena

> **Trued 2026-12-22 (backlog cleanup, against `origin/develop` `3a4b8df9ab`):** Built: C0, A0 to A3, A6, and A4 in full (`std/heap/bump.yo`: #2578, #2596). Three sentences below are false today: "std/heap is not started" (the 2026-11-07 note), "The other std/heap allocators and the rest of the plan are not started", and "Nothing here is started". Every allocator of §3's catalog exists. Not built: A5 (`SmpAllocator`, a go/no-go decision), `ThreadSafeAllocator` (§3.8), per-block allocation sites in the debug allocator (§3.5; the `caller_location` it waited for has landed), `alloc_with` (§4.3), `noalloc` (§7.6), and §8's `IoOps`/`Io.from` (USER_DEFINED_IO_EXECUTORS EX-3). One A4 bug is open: `issues/2026-12-21-binding-an-arena-alloc-through-a-reference-parameter-is-e0951.md`. §1's "Yo today" column and §4.4's `new_in(arena.allocator())` describe the tree before A1.
>
> **Trued 2026-11-07 (plans audit after VBD):** Status: BACKLOG (2026-10-21), updated 2026-11-07. A0 (interface v2: alignment, sized free) landed, and A2's `--allocator debug` landed as #1580. std/heap is not started and begins with phase C0 (§7), the root `global_allocator` declaration, moved here from ALLOCATOR_PLACEMENT step C when that plan landed (`plans/reference/ALLOCATOR_PLACEMENT.md`). The collector is deleted (decision 48 W6b). Read `with_allocator`/`new_in` as `alloc : .Some(a)`.

**A6 built 2026-12-04 (v0.2.85):** `std/heap/pool.yo`'s `MemoryPool(T)`, as
§3.10 now reads. **A1's first piece built the same day:** `AllocOps`,
`Allocator.from` and `Allocator.from_raw` in `std/allocator.yo` (§8), every
counting allocator in `tests/` and both manuals moved to them, and T6's grep
gate (`scripts/check-allocator-tables.sh`). **A1's second piece built
2026-12-05:** `std/heap/registry.yo` and `FixedBufferAllocator` (§3.2), its
ticket passed through `Allocator.from_raw` (§8.6). **A1's pieces 3–5 built
2026-12-06 (branch `heap/a1-catalog`):** `StackFallbackAllocator`,
`FailingAllocator` and `LoggingAllocator` (§3.2, §3.6, §3.7), `CAllocator`
(§3.4), and `std/sys/pages` with `PageAllocator` (§3.1), each with its *as
built* note, and the catalog section of both manuals in both languages.
Row 13 (VERDICTS-79: the owner's frame left early runs the drop check) moved
from `unwind` to an early `return` with ERRORS_AS_VALUES E-5a (v0.2.86): the
`std/heap/fixed-buffer.test.yo` test and the cli-case
`heap-fixed-buffer-early-return-runs-the-drop-check`; A1 is complete. **A3 built
2026-12-12 (v0.2.88, branch `v0288/a3`):** `std/heap/arena.yo`'s
`ArenaAllocator` and `ResetMode`, and `std/heap/tlsf.yo`'s `TlsfHeap` and
`TlsfAllocator`, as §3.3's and §3.9's *as built* notes read. **A4's std half
built 2026-12-21 (v0.2.91, branch `v0291/arena-std`):** `std/heap/bump.yo`'s
origin `Arena`, as §4.3's last note and §4.5 read. The other `std/heap`
allocators and the rest of the plan are not started.

**C0 Generation A built 2026-12-09 (v0.2.87, branch `v0287/c0-gen-a`):** the root
`global_allocator` declaration, `GlobalAlloc` (`std/heap/index.yo`), `SystemAlloc`/`System`
(`std/heap/system.yo`), the direct-call entry points, the debug arm over a declared heap, errors
E0960–E0965, `link_bundled` and both `__yo_build_executable` arities; §7.1's *As built* note lists
what it covers and what waits. **C0 Generation B part 1 (c0b-1) built 2026-12-12 (v0.2.88, branch `v0288/c0b`;
`plans/verdicts/VERDICTS-113-c0-genb-roots.md`):** `std/heap/mimalloc.yo`, the aligned free with its alignment, and
the compiler's two roots (`src/main.yo` per target, `src/main-system.yo`) over `src/cli.yo`; §7.1's second *As built*
note. **C0 Generation B parts 2 and 3 (c0b-2, c0b-3) built 2026-12-12 (v0.2.89, branch `v0289/c0end`;
`plans/verdicts/VERDICTS-115-c0end-heap-tlsf-debug.md`):** `heap.Tlsf` and `heap.Debug`, the generic-impl entry-point
fix, and the deletions (`--allocator` on compile and build, `--heap-size`, `--debug-heap`, `AllocatorKind`, the
nine-argument `__yo_build_executable`, the fixed arm, E0964); a declared heap that links a Yo library is E0966; §7.1's
third *As built* note. C0 is complete.

**Status: BACKLOG — drafted 2026-10-21 at the maintainer's request** ("I
was expecting we have real arena … I expect Yo to have all the kinds of
allocators that Zig supports, such as page_allocator, FixedBufferAllocator,
ArenaAllocator, SmpAllocator, c_allocator"). Nothing here is started; the
first phase is C0 (§7), the root `global_allocator` declaration. It
builds on three landed or queued pieces and changes none of them:
`plans/reference/EXPLICIT_ALLOCATORS.md` (the `Allocator` value, the owner
prefix, the scope), the allocator interface version 2 queued after V2b
(`plans/archive/VALUES_BY_DEFAULT.md` §6 "After V2b: the allocator interface,
version 2"), and `plans/backlog/REFERENCES_AND_ORIGINS.md` (the `Origin`
kind), which is what makes the real arena typeable. It supersedes the
"not possible without lifetimes" half of
[`ARENA_ALLOCATOR_FEASIBILITY.md`](../archive/ARENA_ALLOCATOR_FEASIBILITY.md) §0 (3)
and §4.3 (Option C′), whose analysis stays the record of why the DYNAMIC
forms cannot drop reference counting.

**Amended 2026-10-24 (maintainer adopted the allocator verdict,
[`ALLOCATOR_PLACEMENT.md`](../reference/ALLOCATOR_PLACEMENT.md)):**

- **No scope.** `with_allocator`, `current_allocator` and `Arena.scoped`
  are deleted in that plan's B1 (v0.2.71), and the thread-local in its B2
  (v0.2.72). A creation without `alloc :` goes to the global allocator.
- **Placement by argument.** Every allocator in §3 is used through the one
  defaulted `alloc : Option(Allocator)` argument that `rc`/`box`/`arc`
  have; the containers gain it in B2, which deletes
  `new_in`/`with_capacity_in`. Where a section below says "usable with
  `with_allocator`" or "through the scope", or spells `new_in(a)`, read
  `alloc : .Some(a)`.
- **The process heap is a root declaration** (phase C0, §7): `global_allocator :: heap.Mimalloc;`, `heap.System` when
  absent. `std/heap/{system,mimalloc,tlsf,debug}` are the catalog's first
  modules, each with a global face and a value face (§3.4's `CAllocator`
  is `system`'s value face, §3.9's `TlsfAllocator` is `tlsf`'s, §3.5's
  `DebugAllocator` is `debug`'s). `--allocator` on compile and build,
  `--heap-size`, `--debug-heap` and `build.AllocatorKind` are deleted
  there. `yo test --allocator debug` is the one surviving flag.
- **Rejected:** a `ctl` `Alloc` effect (§6), and the same-day "hybrid"
  draft that kept `with_allocator` as a scoped handler
  (`ALLOCATOR_PLACEMENT.md` §8, in `plans/reference/`).

**Amended 2026-10-24 (maintainer decision: `std/arena` deleted):** the
one-region `Arena` (a bump region with a generation-stamped state table,
`deinit`/`reset` panics while blocks are live, the `--debug-heap` arena
listing) is deleted, not moved. `FixedBufferAllocator` (A1) and
`ArenaAllocator` (A3) are new allocators written on this plan's terms, and
the real arena is A4. Until A1/A3 land, std ships no arena; that gap is
accepted. Every "`std/arena` moves", "re-exported" or "today's `Arena`"
below is history: there is nothing to move and no re-export (no
backward-compatibility scaffolding). Tests that used `Arena` as "some
explicit allocator" now use `Allocator.global()` or a counting allocator
defined in the test file.

**Amended 2026-10-25 (the two faces have two interfaces,
[`ALLOCATOR_PLACEMENT.md`](../reference/ALLOCATOR_PLACEMENT.md) §11):** the "global
face and value face" above are written against different interfaces.

- **The value face** is this plan's §3: a state value whose `.allocator()`
  packs `{ctx, vtable}`. It uses the `AllocatorVTable`, version 1 now and
  version 2 after A0, and its blocks carry the owner prefix.
- **The global face** is a `GlobalAlloc` impl on the declared value's type.
  `GlobalAlloc` is the libc family: `alloc` and `realloc` with an alignment,
  and an **unsized** `free` with the alignment, because global blocks are
  untagged and carry no extent. Its methods take the static as
  `state : *Self`. They are initialized lazily on first call, and they may
  create no block.

So `heap.Tlsf` (global) and §3.9's `TlsfAllocator` (value) are two
implementations of one algorithm. The global one is thread-safe (today's C
uses an `atomic_flag` spinlock), and the value one is single-threaded unless
it is wrapped (§3.8). A user writes either face the same way std does; the
examples are in `plans/reference/ALLOCATOR_PLACEMENT.md` §11.1 (the value
face) and §7.4 here (the global face). The decisions C1–C7 are in §7.3.

**Checked 2026-11-15 against the post-VBD language (at the maintainer's
request: "does it fit, and how long").** *Judgment* marks an estimate.

- **The library part fits unchanged.** A1, A3, A6 and A2's value face are
  std over the version-2 interface, which landed. The dynamic rule of §2
  (`reset` and `deinit` panic while a block is live) is still required: Yo
  keeps one `ArrayList(T)` type and routes frees by owner prefix, so a
  container placed in an arena carries no static tie to it.
- **Read these spellings as their post-VBD forms:** `View(T, p)` is a slice
  reference, `&([T], p)` or `&mut([T], p)` (decision 49); every "cycle
  collector" sentence is moot (decision 48); `Box(T)` "through the scope"
  (§3.10) is the `alloc :` argument.
- **A1 owns the one soundness decision left in the library part.** A
  `FixedBufferAllocator` over a borrowed buffer and a
  `StackFallbackAllocator` hand out an `Allocator` value, which is a
  type-erased `{ctx, vtable}` that a block's prefix stores; origins do not
  track it. So a state that dies with a block live must abort at run time,
  as the deleted `std/arena` did, and A1 must say how it knows.
  *Decided by `plans/verdicts/VERDICTS-79.md` Q1 (adopted 2026-11-24):* the
  state sits in a slot of `std/heap/registry.yo` and `ctx` is a ticket, so a
  stale value or a drop with a block live panics (§3.2, §8.6).
- **A4 needs more than §4.2 says.** Tried on `yo 0.2.77` and a develop
  build: the arena pattern with `&(T, arena)` results checks today (several
  results live at once; `reset` beside a live result is E0911). The planned
  `alloc(self : &Self, v : T) -> &mut(T, self)` does not: the definition is
  accepted and every call is rejected
  (`issues/fixed/2026-11-15-how-an-arena-lends-a-mut-reference-through-a-shared-receiver.md`).
  A4 therefore waits on three things, not one: N2c–N2f (a reference stored
  in a container or a cell is still E0909, on 2026-11-15), the interior-mutability question
  (`issues/fixed/2026-11-11-how-the-checker-knows-a-type-is-interior-mutable.md`),
  and that new question. `reset`'s exclusivity is body-independent only
  from rule G (v0.2.79).
  **K1 (v0.2.91, N2d's cell half):** a reference under an `UnsafeCell`
  (std's inline `Cell(T)`, a user cell) is invariant, not walled, so a node
  link `Cell(Option(&(Node(p), p)))` is accepted; the cycle gate's K1 half
  is `tests/origins/unsound/k1-cycle-pos.yo` and `k1-cycle-reset-pos.yo` (a
  stand-in bump arena with `&(T, self)` results; the `&mut(T, self)` form
  waits for L).
- **Two things are called an arena** (§0 item 3): `ArenaAllocator`, whose
  misuse is a panic, and the origin `Arena`, whose misuse is a compile
  error. *Judgment:* settle the two names so that the difference is in
  them, before A3 ships the first.
- ***Judgment*, the time,** with one agent on the lane and a release every
  two weeks:

  | Piece | Work | Notes |
  | --- | --- | --- |
  | C0 (§7: `global_allocator`), this plan's first phase | 1 to 2 weeks | seed-gated: Generation A and B in two releases |
  | A1 | 1.5 to 2.5 weeks | seven allocators, three OS back ends and wasm, the stale-state rule |
  | A2's value face, A6 | 3 to 5 days each | allocation sites wait for `source_location` |
  | A3 | 1 to 2 weeks | |
  | A4 | 3 to 5 weeks | after its three prerequisites above; includes the `TrivialDrop` marker, a compiler change |
  | A5 | 1 week | a measurement with a go/no-go; a no-go archives it |

  The library part is 6 to 8 weeks, or 3 to 4 with A1, A3 and A6 on
  separate agents (they are independent modules). The whole plan is 2.5 to
  3.5 months, and A4 sets the end date.

**Amended 2026-12-02 (typed tables, §8; shared with
[`USER_DEFINED_IO_EXECUTORS`](USER_DEFINED_IO_EXECUTORS.md) §15):** the
maintainer asked whether a vtable value, and not a trait, is the right
interface for `Allocator` and `Io`, and approved the answer's direction.

- **The value does not change.** `Allocator` stays `{ctx, vtable}`, two
  words, with version 2's table and the owner prefix. `global_allocator`
  keeps its static dispatch through `GlobalAlloc` (§7.4).
- **A1 starts with a trait and two doors**: `AllocOps`, the safe
  `Allocator.from(&state)` and the pragma-gated `Allocator.from_raw(state)`
  (§8.3). Both are std functions, and no compiler change is needed (§8.4,
  probed).
- **No allocator in §3 writes a table.** Where a section below says "an
  `Allocator` value made by a `.allocator()` method on a state value", that
  method's body is one of the two doors.
- **The value carries no origin.** `from` accepts a state with the empty
  origin (`static`) only, and a local is E0923 there. A std allocator whose
  state is not static keeps it in a registry slot and passes the ticket to
  `from_raw` (§3.2, §8.6); a user's state on the stack uses `from_raw` and
  keeps `ALLOCATOR_PLACEMENT.md` §11.1's contract.
  This corrects one sentence of the approved direction, and the maintainer
  confirmed the correction on 2026-12-02 (§8.9, item 1).

The sections below keep their 2026-10-21 text otherwise.

## 0. Verdict

1. **Every allocator in Zig's `std.heap` is buildable in Yo**, as a std
   library over the version-2 `Allocator` interface, with no compiler
   change: `PageAllocator`, `FixedBufferAllocator`, `ArenaAllocator`,
   `CAllocator`, `DebugAllocator`, `FailingAllocator`, `LoggingAllocator`,
   `ThreadSafeAllocator`, `StackFallbackAllocator`, `MemoryPool(T)` (§3).
   The version-2 interface (alignment on `alloc`/`realloc`, size and
   alignment on `free`) is the one prerequisite: today's `alloc(ctx, size)`
   cannot serve a page-aligned or a header-free block, which is exactly why
   the maintainer queued version 2 on 2026-10-13.
2. **`SmpAllocator` is the one that is a project, not a library addition.**
   Zig's is a lock-free, per-thread general-purpose allocator for
   release builds. Yo already ships two general-purpose allocators (mimalloc
   and the TLSF `fixed` region) and routes cross-thread frees by owner, so
   the honest first step is to expose the TLSF heap as a `TlsfAllocator`
   over any backing allocator; a thread-local-slab `SmpAllocator` is then a
   measured follow-up against mimalloc, with a go/no-go (§3.9).
3. **"Real arena" means two different things, and Yo gets both — on two
   different dates.**
   - *Zig's `ArenaAllocator` as an `Allocator` value*: chunks from a backing
     allocator, `reset`, free-all at `deinit`. In the reference-counted
     model this is `std/arena` with a backing allocator and growable chunks
     (D8 in the landed record), and `deinit`/`reset` keep the landed rule:
     a **panic** while a block is still live, because an RC handle may still
     point into the region (§2). That is the checked arena, sound today,
     and it is NOT what the maintainer means by "real".
   - *A real arena* — bump allocation, no per-object count, no per-object
     free, free-all at scope end, a dangling handle a compile error — is
     Rust's `bumpalo` and needs the handle's lifetime to be a static
     property. `ARENA_ALLOCATOR_FEASIBILITY.md` rejected that in 2026-09
     because "lifetimes on types are refused by design". Decision 43's
     amendment reversed the premise: a reference is `&(T, p)` with `p` a
     declared place set. An arena is a place, and `arena.alloc(v)` returns
     `&mut(T, arena)`: a borrow the checker already knows how to freeze the
     arena under (O3: `reset`/`deinit` take `&mut self`, an access to
     `arena`, E0911 while any `&(T, arena)` lives), that cannot be stored
     where `arena` is out of scope (O4), and that is not `Escapable` (O10),
     so it never reaches an `Rc`, a global or another thread. No count, no
     header, no runtime check — the cycle collector never sees the arena
     because nothing in it is a cell. That is §4, phased at
     REFERENCES_AND_ORIGINS N2 (first-class storage), and it is the
     answer to the "is it possible, given the runtime" question: yes,
     because the arena's values are not runtime-managed at all.
4. **The cycle collector is not in the way.** It governs reference-counted
   cells. Every allocator in §3 serves cells by placement (the landed
   model: a cell placed by any allocator carries the owner prefix and is
   freed through it when its count reaches zero, by the collector or by a
   drop); the real arena of §4 serves no cells. The one interaction is
   `Drop`: a real arena runs no destructors at reset unless it walks a
   typed list (§4.3), the same choice `bumpalo` makes.

## 1. What exists, and what each Zig allocator maps to

| Zig | Yo today | Gap |
| --- | --- | --- |
| `std.mem.Allocator` (vtable + ctx) | `Allocator { ctx, vtable }`, `AllocatorVTable(alloc, realloc, free)` in `std/allocator.yo`; a scope (`with_allocator`) instead of an allocator parameter on every call | version 2: alignment, sized `free` (queued) |
| `page_allocator` | none; `--allocator` picks the process heap | §3.1 |
| `FixedBufferAllocator` | none (`std/arena`, a bump region with a checked end over a heap-allocated region, was deleted 2026-10-24) | the whole allocator, over a caller-provided buffer; `reset`; §3.2 |
| `ArenaAllocator` (chunks over a backing allocator) | none (`std/arena` deleted 2026-10-24) | the whole allocator: backing allocator, growable chunks, `reset` modes; §3.3 |
| `c_allocator` / `raw_c_allocator` | `GlobalAllocator` IS libc under `--allocator system`, but not under `mimalloc` or `fixed` | an allocator that is libc whatever `--allocator` says; §3.4 |
| `smp_allocator` (0.14) | `--allocator mimalloc` (process-wide); the TLSF `fixed` region | a Yo-written general-purpose allocator as an `Allocator` value; §3.9 |
| `GeneralPurposeAllocator` / `DebugAllocator`, `std.testing.allocator` | `--allocator fixed --debug-heap` (leak oracle at exit); `--sanitize leak` (Linux only) | `ZIG_ADOPTION_CANDIDATES.md` Z11: `--allocator debug` and `yo test --allocator debug`; §3.5 |
| `FailingAllocator` | none | §3.6 |
| `LoggingAllocator`, `ScopedLoggingAllocator` | none | §3.7 |
| `ThreadSafeAllocator` | none (the deleted `std/arena` locked itself, D3) | a wrapper for allocators that do not; §3.8 |
| `StackFallbackAllocator` | none | §3.2 |
| `MemoryPool(T)` | none | needs sized `free`; §3.10 |
| `wasm_allocator` | the C heap through emscripten | `PageAllocator` on `memory.grow`; §3.1 |
| a real arena (`bumpalo`) | none, rejected in 2026-09 | §4, at origins N2 |

## 2. Why the (deleted) `std/arena` was not Zig's arena, and §3's must not be

Zig's `ArenaAllocator.deinit` frees every chunk, and a pointer still held
into one is a use-after-free the language does not detect. Yo's `Arena`
serves reference-counted cells and container buffers whose owners are
ordinary values anywhere in the program: an `Rc` handle copied out of the
scope, a `String` moved into a global, a task's state machine. The landed
design therefore makes `deinit` **panic while any block is live**
(`plans/reference/EXPLICIT_ALLOCATORS.md`), and
`ARENA_ALLOCATOR_FEASIBILITY.md` §3.3 records why a silent free-all is
unsound in this model: a buffer that grew inside the scope belongs to an
owner outside it. Every allocator in §3 keeps that rule. What changes the
rule is not a different allocator but a different kind of handle — one
whose type says it cannot leave the scope. That is §4.

Two consequences the plan keeps explicit:

- **Placement, not lifetime** stays the model for every `Allocator` value
  (§3). An `Allocator` never frees a block ahead of its last reference.
- **Reset is a checked operation.** `ArenaAllocator.reset` and
  `FixedBufferAllocator.reset` panic while a block is live, as `deinit`
  does today, with the same message shape and the same `--debug-heap`
  listing. `abandon()` stays the process-lifetime escape.

## 3. The catalog, on the version-2 interface

All of it is std, under one directory, `std/heap/` (Zig's name; the
2026-10-21 text moved `std/arena` there with a re-export, moot since it was
deleted 2026-10-24). Each allocator is an `Allocator` value made by a
`.allocator()` method on a state value, as the deleted `Arena` did; each is usable with `with_allocator`,
`new_in`/`with_capacity_in`, and `Allocator.alloc`/`free` under
`pragma(Pragma.AllowUnsafe)`. The owner prefix (16 bytes, or `max(16,
align)` under version 2) stays on every block an explicit allocator hands
out; that is the cost of frees routing by owner, accepted in the landed
design.

### 3.1 `PageAllocator`

`mmap`/`munmap` (POSIX), `VirtualAlloc`/`VirtualFree` (Windows), through a
new `std/sys/pages.yo` (`page_size()`, `map(len) -> ?*u8`, `unmap(ptr, len)`,
runtime functions over the platform headers: `mmap(MAP_PRIVATE | MAP_ANON)`,
`VirtualAlloc(MEM_RESERVE | MEM_COMMIT)` / `VirtualFree(MEM_RELEASE)`), not
`std/sys/mmap.yo`, which returns errno-encoded pointers, maps a file section on
Windows and mirrors flag values in Yo (VERDICTS-79 Q3). The payload is
`max(16, align)` bytes past the mapping, so a block is page-aligned only when
asked for `align = page_size()` (at the cost of one page); an alignment above
the page size needs over-map-and-trim on POSIX and Zig's reserve, release,
re-reserve loop on Windows. `realloc` is `mremap` where it exists and copy
elsewhere. Every other allocator takes its backing allocator as an explicit
argument; none defaults to this one. Thread-safe by construction (the
kernel's). A stateless unit type, `PageAllocator.allocator()`, the one
spelling every allocator has (not a `PAGE_ALLOCATOR` constant), built by the
safe `Allocator.from` over a module-level state with a `Sync` impl (§8.6). Importing
`std/heap/page` on wasm is a compile error that says why: both wasm targets
have a libc whose heap owns `sbrk`, and a second grower under it is unsound.

*As built (2026-12-06, branch `heap/a1-catalog`):* `std/sys/pages.yo` has
`page_size()` (asked from `sysconf`; the constant 4096 on Windows, the 64 KiB
wasm page), `round_up`, `map`, `map_aligned`, `unmap`, `unmap_tail` and `remap`
(Linux's `mremap`, `.None` elsewhere). The bindings are libc headers:
`std/libc/mman.yo` (`<sys/mman.h>`), `sysconf` in `std/libc/unistd.yo` and the
`VirtualAlloc` family in `std/libc/windows.yo`, imported inside the folded
`cond` arm that calls them, so no header reaches another platform's C, and the
flag names reach the C, which gives them their values. No runtime change was
needed. `PageAllocator` is as written above. The Windows and POSIX back ends
were evaluated and emitted for `x86_64-pc-windows-msvc`, `aarch64-apple-darwin`
and `x86_64-unknown-freebsd`, and ran on Linux only: the other OS legs are
CI's. `tests/cli-cases/heap-page-allocator-is-a-compile-error-on-wasm` is the
import error.

### 3.2 `FixedBufferAllocator` and `StackFallbackAllocator`

**Decided by VERDICTS-79 Q1/Q3 (adopted 2026-11-24).** Every stateful
allocator of §3 keeps its state in a slot of `std/heap/registry.yo`'s
process-wide table (chunks that double in size and never move or die; a slot
is never released), and `Allocator.ctx` is a ticket: the slot's index in the
low half of the word and the generation in the high half. The slot counts the
blocks handed out and not freed (exact: every free arrives through the owner
prefix, which stores the ticket). Dropping or resetting the allocator with a
non-zero count panics; dropping it at zero adds one to the generation, so
every `Allocator` value and prefix made for it is stale and a vtable call
through one panics after touching only the slot. Every vtable call, `reset`
and the drop hold the slot's spinlock. A slot whose generations run out is
retired. This is the mechanism the deleted `std/arena` had; an address in
`ctx` is unsound for std because an `Allocator` value can outlive the state
or watch it move (VERDICTS-79 hazards 2 and 3,
`issues/fixed/2026-11-24-an-allocator-value-outlives-its-state-through-a-reference-store-a-call-argument-or-a-push.md`).

`FixedBufferAllocator` (`std/heap/fixed-buffer.yo`) is a bump allocator over
a BORROWED buffer: `struct(buf : &mut [u8], ticket : usize)` with a `Drop`
impl that closes the slot. `new(buf : &mut [u8]) -> Self`,
`allocator(self : &Self) -> Allocator`, `reset(self : &mut Self)`,
`capacity`, `used_bytes`, `live_blocks`. Freeing the most recent block gives
its bytes back (Zig's rule); `realloc` grows or shrinks the most recent block
in place and moves any other that grows. The borrow is what makes it sound:
the buffer cannot be read, written or moved while the handle lives (E0911,
through the drop), and the handle cannot be returned past the buffer (E0912),
stored in an outer slot (E0911), an `Rc`, a global or a thread's captures
(E0909). The chain: blocks die before the handle (dynamic, the count), the
handle dies before the buffer (static, the origin). The handle is move-only
and freely movable. No `abandon()`, no `deinit()`, no
`thread_safe_allocator()`: the drop is the end, and the lock is not optional.

*As built (2026-11-24, branch `heap/a1-registry-fixed-buffer`; moved onto
the doors 2026-12-05):* `_FixedBufferKind`, a fieldless type, implements
`AllocOps`; its `state : *Self` is the ticket, and `allocator()` is
`Allocator.from_raw` over the ticket, so std/heap writes no table. The static
half needed one compiler fix. std's dropck exemption
(`nominal_drop_uses_roots`, `src/evaluator/values/impl.yo`) treated a std
`Drop` type as a borrowing guard only when it spells an origin parameter, so
`FixedBufferAllocator`, whose origin is elided by its `&mut [u8]` field, got
no drop-liveness: the buffer could be written after the handle's last use
with blocks live, and the handle could be stored in an outer slot. The
exemption now also counts an elided origin
(`issues/fixed/2026-11-24-std-dropck-skips-a-std-drop-type-whose-origin-is-elided.md`).
Row 14 (an aborted task owning the buffer and the handle) is defined: the
abort drops the task's locals, so the drop check panics while a block the task
sent out is live (`tests/cli-cases/heap-fixed-buffer-aborted-task-runs-the-drop-check`).

`StackFallbackAllocator`: a buffer served first, a fallback allocator after;
Zig's `stackFallback(N, fallback)`. It takes a borrowed buffer too,
`new(buf : &mut [u8], fallback : Allocator) -> Self`, and is not generic in
`N`: an inline `Array(u8, N)` in a movable value would relocate the bytes
under live blocks, and nothing could observe it.

*As built (2026-12-06):* `std/heap/stack-fallback.yo`; the record is
`{base, len, top, fallback}`, the fallback `Allocator` a field of it. Every
block belongs to the allocator, whichever of the two served it: a release
arrives through the owner prefix and is passed to the fallback allocator's own
vtable for a block it served. In the buffer the rule is Zig's, and one rule for
both bump allocators: a block is the most recent one exactly when it ends at
the bump offset (`used_bytes()`), so freeing it gives its bytes back and it
resizes in place; the alignment padding in front of a block stays taken until
`reset`. Any other buffer block that grows moves, to the buffer or to the
fallback allocator. Building it showed that `FixedBufferAllocator` decided by a
`last` offset instead, and gave nothing back for a block that had become the
most recent one
(`issues/fixed/2026-12-06-fixed-buffer-allocator-does-not-give-back-a-block-that-became-the-most-recent-one.md`).

### 3.3 `ArenaAllocator`

Zig's: a linked list of chunks from a backing allocator, growing
geometrically; `reset(.free_all | .retain_capacity | .retain_with_limit)`;
`deinit` frees every chunk. Yo's: the same chunk list over any
`Allocator` (this lands D8's "explicit backing-allocator parameter"), the
same three reset modes, and the §2 rule on `reset` and `deinit`. It keeps
per chunk the bookkeeping the deleted `Arena` kept per block (the live
count, the most-recent-block offset for in-place `realloc`).
Cross-thread: an `Arc` placed in an arena may be dropped on another
thread, so the arena is self-locking (D3), as the deleted one was.

*As built (2026-12-12, branch `v0288/a3`):* `std/heap/arena.yo`. The state is a
registry slot (§3.2) whose record is `{backing, head}`: the backing `Allocator`
and the newest chunk, which links the older ones. A chunk is a raw block of the
backing allocator's own table (no owner record of the arena's), 16-aligned, with
a `{next, cap, top}` header; the first is 4096 bytes, each later one half as
large again as the newest, or as large as the block needs. The bump rule is
`FixedBufferAllocator`'s, applied to the newest chunk: a block is the most recent
one exactly when it ends at that chunk's bump offset, so freeing it gives its
bytes back and it grows or shrinks in place while the chunk has room; any other
block that grows moves. The live count is the slot's, one per arena, not one per
chunk: chunks are only returned at `reset` and the drop, both of which need the
whole arena empty. `reset(mode : ResetMode) -> bool` with `FreeAll`,
`RetainCapacity` and `RetainWithLimit(limit : usize)`, Zig's three modes: the
retained chunk is the newest one, resized through the backing allocator's
`realloc` to the total (or the limit) after the older chunks are returned, and
`false` means that `realloc` failed and the newest chunk was kept as it was.
`new(backing : Allocator)` takes the backing allocator explicitly, like every
allocator here. The handle owns no borrow, so unlike `FixedBufferAllocator` it may
be returned, stored or sent to a thread. **The two names (§0 item 3) are settled
by the suffix:** `ArenaAllocator` is an `Allocator` value whose misuse panics;
A4's origin arena, whose misuse is a compile error, must not take a name ending
in `Allocator`. Tests: `std/heap/arena.test.yo`, `arena-raw.test.yo`, and the
cli-cases `heap-arena-dropped-with-a-live-block-panics`,
`heap-arena-reset-with-a-live-block-panics` and
`heap-arena-stale-allocator-panics`.

### 3.4 `CAllocator`

libc `malloc`/`free`/`aligned_alloc`, whatever `--allocator` the program
was built with. Its uses: a buffer handed to a C library that will `free`
it (or that was `malloc`ed by C and must be freed by C), and escaping the
fixed region for one allocation under `--allocator fixed`. Under
`--allocator fixed` the global family is NOT libc (the region has one
family, `std/allocator.yo`'s table), so `CAllocator` is the only way to
reach libc there, and the owner prefix is what keeps a `CAllocator` block
from ever entering the region's `free`. A `RawCAllocator` (Zig's
`raw_c_allocator`, no alignment handling) is not needed: version 2 carries
the alignment.

*As built (2026-12-06):* `std/heap/system.yo`, a stateless kind: `CAllocator`
implements `AllocOps` and `Sync()`, and `allocator()` is
`Allocator.from(&_STATE)`; this settles T7. An alignment of 16 or less takes
`malloc`/`realloc`/`free`; a larger one takes the aligned family
(`aligned_alloc` with the size rounded up, `_aligned_malloc` on Windows),
which `realloc` never sees. *A correction to the first use above:* a
`CAllocator` block carries the owner prefix, so its pointer is not one a C
library can `free`. A buffer a C library will free itself, or one it
`malloc`ed and Yo must free, is exchanged with `std/libc`'s `malloc` and
`free`, which pass libc's own pointer. `CAllocator` serves the second use, a
block outside the fixed region (the cli-case
`heap-c-allocator-places-outside-the-fixed-region`).

### 3.5 `DebugAllocator`, `--allocator debug` and `yo test --allocator debug`

*2026-10-24:* the global face landed as `--allocator debug` (#1580). At
C0 (§7), `yo compile`/`yo build` lose the flag (a
program that wants the tracker declares `global_allocator ::
heap.Debug(…)` over a backing heap), and `yo test --allocator debug`
stays as the one surviving `--allocator` spelling, wrapping whatever the
root declares. DECIDED (VERDICTS-115): `heap.Debug(B)` is a tracking
wrapper over any `GlobalAlloc` (fill, poison, double-free and foreign-free
aborts, live and peak counts, an optional line at exit) and judges
nothing; the leak verdict (exit 23) is the compiler's check, reached only
through `yo test --allocator debug`. Built in v0.2.89 (§7.1).

`ZIG_ADOPTION_CANDIDATES.md` Z11, adopted there with a "medium, high
value" verdict; it is listed here because it is the allocator most users
of the catalog reach for first. Two faces of one thing: a `DebugAllocator`
value (a tracking wrapper over any backing allocator: per-block site and
size, freed blocks poisoned and quarantined, double-free and size-mismatch
aborts, a leak table at exit) and `--allocator debug`, the same tracker as
the process allocator, with `yo test --allocator debug` failing a test
that ends with live blocks — `std.testing.allocator`. The allocation site
comes from Z4's `source_location`; until Z4 lands the table carries the
type name and size. It works on every platform, including the ones where
AddressSanitizer is hollow, which is why the leak gates in the tree are
waiting for it.

### 3.6 `FailingAllocator`

A wrapper that returns `null` after N allocations (`fail_index`), with
`resize` and `remap` failures as separate counters, for testing
out-of-memory paths — the `AllocError` the interface already defines. It
is also the harness that makes the "an allocation through a released
arena panics" tests deterministic.

*As built (2026-12-06):* `std/heap/failing.yo`, a registry kind.
`new(child : Allocator, fail_index : usize)`: the call whose number is
`fail_index` is refused, and so is every later call of that kind; `alloc` and
`realloc` are counted separately, each from 0; `free` is never refused. A
refused call returns `.None`, which a container's `try_` operation reports as
`AllocError.OutOfMemory`. `has_induced_failure()` says whether a call was
refused.

### 3.7 `LoggingAllocator`

A wrapper that writes one line per `alloc`/`realloc`/`free` to a `Writer`
(`std/io`), with the success/failure branch at a configurable level. The
`--debug-heap` exit report is the batch form; this is the streaming one.

*As built (2026-12-06):* `std/heap/logging.yo`, a registry kind. The lines go
through `std/log`, not `std/io`'s `Writer`, which is async: target `heap`, one
line per call at the level `new(child, level)` takes, subject to the log's
filter (Zig's `std.log` route). A line names the call and the raw block's sizes
and alignment; a refused call's line says so. The line is written after the
slot's lock is released, so a sink may free a block placed in the allocator.

### 3.8 `ThreadSafeAllocator`

**Leaves A1 (VERDICTS-79 Q1).** It was a mutex around an allocator whose
`free` is not thread-safe, needed for a `FixedBufferAllocator` shared across
threads. Every std allocator of §3 now holds its registry slot's spinlock in
every vtable call, so none needs it. A user allocator that is not thread-safe
can still be wrapped; whether std ships the wrapper for that is left open.

### 3.9 `TlsfAllocator`, then `SmpAllocator` (measured)

The TLSF heap behind `--allocator fixed` is a complete general-purpose
allocator written in the emitted C (`src/codegen/c/allocator_fixed.yo`),
O(1), bounded fragmentation, with aligned allocation and the maximality
invariant stress-tested. Step one exposes it as `TlsfAllocator.new(region)`
over any backing allocator's block (a page from §3.1, a static array): a
general-purpose allocator as an `Allocator` value, which is the building
block Zig's `SmpAllocator` and `GeneralPurposeAllocator` are made of. It
is single-threaded unless wrapped (§3.8), exactly like Zig's.

`SmpAllocator` proper is Zig's 0.14 design: per-thread size-class slabs,
a global free list for cross-thread frees, no locks on the fast path. Yo's
frees already route by owner prefix, so a remote free can push onto the
owning thread's list without the vtable knowing. The honest position: Yo
has mimalloc, which is this design done by a team that benchmarks it for a
living, and selecting it is one flag today (`--allocator mimalloc`) and,
from C0 (§7) on, one declaration
in the root module: `global_allocator :: heap.Mimalloc;`. A Yo-written `SmpAllocator`
is justified only if it wins on a measured workload where mimalloc cannot
be used (a freestanding target, where `fixed` is today's answer) or if it
beats mimalloc on the compiler's own allocation profile (CP0's counters).
It is phase A5 with a go/no-go, not a commitment.

*As built (2026-12-12, branch `v0288/a3`; VERDICTS-113 Q4: TLSF is ported once, here):* `std/heap/tlsf.yo`.
`TlsfHeap` is `src/codegen/c/allocator-fixed.yo`'s algorithm in Yo: the 32 by 32 classes, the two bitmaps, the
two-word block header with the free and previous-free bits, the control block at the region's start and a sentinel
header at its end, immediate merging on both sides, in-place `realloc` into a free neighbour, and an aligned block cut
from a larger one whose misaligned front goes back to the pool (or to the free block before it). Its state is
`struct(base : ?*u8, len : usize, ready : bool)`: no heap block and no pointer but the region's, set up by the first
call (`ensure_ready`), so c0b-2's `heap.Tlsf` adds a `GlobalAlloc` impl and a lock over it without rewriting the
algorithm. It takes no lock; the owner serializes. `TlsfAllocator` is the value face over a borrowed buffer, as
`FixedBufferAllocator` is (a registry slot, the slot's lock, the drop check, the ticket). The region is trimmed to
16-byte boundaries and to 4 GiB less 17 bytes (the classes' range). "Over any backing allocator" above is a borrowed buffer, which
any allocator's block can be lent as. Tests: `std/heap/tlsf.test.yo`, `tlsf-raw.test.yo` (whose stress harness runs
20,000 random allocations, frees and reallocs over a 4 MiB page block, checks every byte of every live block, and
ends with one block of 7/8 of the region), and the cli-case `heap-tlsf-dropped-with-a-live-block-panics`.

### 3.10 `MemoryPool(T)`

A size-class pool for one type: a free list threaded through free slots,
no per-block header, `create() -> ?*T` / `destroy(*T)` under
`AllowUnsafe`, and `Box(T)` placement through the scope for safe code. It
is the one allocator that strictly needs version 2's sized `free` (a pool
has no header to read the size from), which is why it is the last
library item.

*As built (A6, 2026-12-04):* `std/heap/pool.yo` (VERDICTS-79 Q3's module
name). `MemoryPool(T).new(alloc : …)` grows by chunks from the backing
allocator (the global one by default, the containers' argument), 8 slots
first and then doubling the pool; `bounded(n, alloc : …) -> Result(Self,
AllocError)` takes all `n` slots in one chunk and never grows.
`create(self : &mut Self, v : T) -> Result(*T, AllocError)` moves `v` into a
slot (E-3's shape; no uninitialized `*T` is handed out), and
`.Err(AllocError.OutOfMemory)` is a full bounded pool or a refused chunk.
`destroy(self : &mut Self, p : *T)` drops the value in place. A slot is
`max(size_of(T), size_of(*void))` rounded to `max(align_of(T),
align_of(*void))`; each chunk carries one header and its owner prefix.
§2's rule holds: the pool's `Drop` panics while an item is live, then
returns every chunk. It is not an `Allocator` value: Box placement in a
pool waits for A1's doors and VERDICTS-79's slot table (§8.8, "A6").

## 4. The real arena: an origin, not an allocator

### 4.1 What it is

```yo ignore
{ Arena } :: import("std/heap/bump");
parse :: (fn(src : &String) -> Ast)({
  mut(arena) := Arena.new(PageAllocator.allocator()); // chunks from any backing allocator
  tokens := tokenize(src, &arena);                    // -> View(Token, arena): a slice of arena memory (§4.4)
  tree := build(tokens, &arena);                      // the root is &(Node(arena), arena); children too
  tree.to_owned()                                     // copies out what outlives the arena
});                                                   // arena dropped: one free per chunk, no walk
```

- `Arena.alloc(self : &Self, v : T) -> &mut(T, self)` — the declared
  origin is the arena's place. A node type that holds children spells them as
  links or an arena-allocated slice, never an owning `ArrayList` (which fails
  `T <: TrivialDrop`):
  `Node :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(kind : Kind, kids : &(Node(p), p)))`,
  or a child link chain `next : Option(&(Node(p), p))` / an `alloc_list`
  slice (§4.4). Nothing allocated in the arena has a count or a header;
  `alloc` is a bump and a copy.
- **Lifetime is the checker's.** `reset`/`deinit` take `&mut self`, an
  access to the arena's place, so they are E0911 while any `&(T, arena)`
  is live (O3 step 2); dropping the arena with a handle live is the same
  error; a `&(T, arena)` cannot be returned past the frame that owns
  `arena` (the return rule), stored where `arena` is out of scope (O4), or
  placed in an `Rc`, a global or a spawned task (O10, `Escapable`). The
  `to_owned` copy at the end is spelled, as everything else in Yo is.
- **`alloc` through a `&Self` receiver.** Allocation must not freeze the
  whole arena exclusively (every node would conflict with every other), so
  the bump pointer is interior state: a `Cell`-like field the arena writes
  through `&self` — the same `RefCell`-free interior write `Mutex.lock`
  does on its atomic. It is the one place the design leans on
  `AllowUnsafe` inside std, as every allocator does.
- **No cycle collector involvement.** Arena values may point at each other
  freely (`kids` above); nothing is counted, so a cycle among arena values
  costs nothing and leaks nothing: the chunks go at `deinit`. That is the
  property Rust's `bumpalo` has and Yo's `Rc` graphs do not.

### 4.2 What it needs from the language

Only what `REFERENCES_AND_ORIGINS.md` already plans: N1's `&(T, p)` and
the checking rules, N2's first-class storage (an `ArrayList(&(Node, p))`
inside an arena-allocated struct). No new kind, no new rule. The
`ARENA_ALLOCATOR_FEASIBILITY.md` Option C′ machinery (a `ctl`-like
frame-boundness walk, a viral type marker) is not built: origins are that
walk, generalized.

### 4.3 `Drop` and the typed walk

`bumpalo` runs no destructors; Zig's arena runs none. Position: the same,
by a bound — `alloc` requires `T <: TrivialDrop`, a structurally derived
prelude marker (no `Drop` impl, no `Rc`/`Arc`/`Box`/buffer-owning field),
so an arena value can hold integers, `&(T, arena)` references and
`Copy` data, and never a `String` or an `Rc`.

**Built in v0.2.91 (lane `arena-t`, T):** the prelude declares `TrivialDrop`,
`type_is_trivial_drop` rewrites the predicate as
`!type_contains_rc_cell_or_move_only(T)` (decision 36's flip is not read: a
plain non-`Copy` struct owns nothing and passes; the study's
`!type_needs_drop(T)` was written loosely and is wrong after decision 36),
the bound is checked at `Escapable`'s two sites with its own error E0950,
`impl(T, TrivialDrop())` / `impl(T, !TrivialDrop)` are rejected, and
`trivial-drop.test.yo` pins the rows. A genuinely open type variable defers to
`true` (re-judged at its instantiation); a bare `Impl(...)` existential whose
witness is unresolved answers `false` (there is no later instantiation at which
its captures become known). `Cell(Option(&T))` fails the bound
today because today's `Cell(X)` is `Box`-backed; the row flips when K1-cell
(lanes `cells-u0`/`k1`, K1 step 3) makes `Cell(T)` an inline `UnsafeCell(T)`
newtype.

**Built in v0.2.91 (lane `arena-c`, RN and L):** RN fixed the two origin bugs
a recursive `Node(p)` hit (a type constructor's leaked recursion placeholder,
and `&Node` in its own definition reported as a borrow marker) and coded the
call-site error E0951. L (`ZIG_STYLE_ALLOCATORS.A4-lend`, option 2 of
`issues/fixed/2026-11-15-how-an-arena-lends-a-mut-reference-through-a-shared-receiver.md`):
`alloc(self : &Self, v : T) -> &mut(T, self)` is accepted when `Self` holds an
`UnsafeCell`; each result's loan on the arena stays shared, so results
coexist and `reset`, a move or a drop with one live is E0911; a `&mut` result
naming a `&` parameter with no `UnsafeCell` is E0951 at the definition.

**Built in v0.2.91 (lane `arena-std`, A4's std half):** `std/heap/bump.yo`'s
`Arena` (`ZIG_STYLE_ALLOCATORS.A4-arena`). `new(backing : Allocator)`;
`alloc(v)` with `T <: TrivialDrop` and `alloc_dropping(v)` with
`T <: Escapable` (rule D below), both `-> &mut(T, self)`; `alloc_list(n,
fill)` (§4.4); `capacity()`; `reset()` (`&mut self`); the drop. The state is
an `UnsafeCell` over the newest chunk's address, the chunks' total and the
newest destructor record's address, held as numbers so that safe code may name
`&Arena` (a parameter type carrying a raw pointer is rejected in a safe file);
it is read through `raw_get` inside projections, since the v0.2.90 seed rejects
`UnsafeCell.get` at a concrete type (E0921). Chunks are 4096 bytes first, then
half as large again, as A3's; a refused chunk panics with out of memory.
`reset` keeps one chunk as large as all of them (Zig's `retain_capacity`, so
rounds of one size settle on one chunk); there are no reset modes.
`alloc_dropping` writes a three-word record (next, value, destructor) in the
chunk before the value and links it into the state; `reset` and the drop run
the destructors newest first, then free the chunks. The acceptance rows, the
typed cycle and the `alloc_dropping` rows are in `tests/arena-origin.test.yo`
(the seed checks `std/`, derives no `TrivialDrop`, and rejects K1's inline
`Cell(T)` at a concrete type with E0921, so no std file may name `Cell(i32)`
until `SEED_VERSION` carries K1): E0911 at `reset`, at `drop(arena)`, at a move and at the
arena's scope end with a holder live; at return the code is the return rule's
E0912, not E0911 (the A4 row's wording), since a reference into a returning
frame's local is what E0912 names; and the rules U, P and D rows of the
L-origin ruling's §4 over `Arena`. `reset` while a reference copied out of
an arena value through a handle (`o := b.next`) is live is E0911 since H1's
fix
(`issues/fixed/2026-12-21-a-reference-read-out-through-a-reference-handle-does-not-keep-its-origin-borrowed.md`;
the row is `tests/origins/unsound/h1-arena-reset-live-read-out.yo` and
`tests/arena-origin.test.yo`); it was parked under G1
(`FABLE-PREEXISTING-S1-CUT-RULING-2026-12-21` §3) until then. A cycle among arena values: the typed cycle (a `Cell(Option(&(N(p),
p)))` back link, closed with `set`) is accepted since K1 made `Cell(T)` an
inline `UnsafeCell(T)`, and `tests/arena-origin.test.yo` walks it and checks
the `FixedBufferAllocator` backing gets every chunk back at the drop; chunks
freed without a walk are also tested over a raw-pointer ring of 3000 nodes in
`bump-raw.test.yo`. Found on the way: the L holes (fixed by the
next note), one still open
(`issues/2026-12-21-binding-an-arena-alloc-through-a-reference-parameter-is-e0951.md`),
`issues/fixed/2026-12-21-a-generic-functions-clause-cannot-name-its-type-parameter.md`
(fixed in v0.2.92), and
`issues/fixed/2026-12-21-a-reference-local-stored-in-a-holder-declared-over-its-referent-is-e0923.md`,
fixed with H1.

**Fixed in v0.2.91 (lane `v91-fix-l-origin`, `FABLE-L-ORIGIN-HOLE-RULING-2026-12-21`):** L as first built
rooted a result at the arena only, so a reference the stored value carried was forgotten
(`issues/fixed/2026-12-21-an-arena-alloc-drops-the-origins-its-by-value-argument-carries.md`), and a reborrow
of a handle stored in a holder (`last = .Some(&a.*)`) did not freeze the handle
(`issues/fixed/2026-12-21-a-stored-reborrow-of-an-arena-handle-does-not-freeze-the-handle.md`; its plain
`a := &mut x` twin was older,
`issues/fixed/2026-12-21-a-stored-reborrow-through-a-mut-reference-binding-does-not-freeze-the-binding.md`).
The rule now has three parts. **U:** the result of a cell-lend call holds what every other argument holds, each
in its own mode (`projection_call_root_args` marks them `stored`; a temporary is R-TEMP; a forwarder passing
its own local is E0912). **P:** a `&mut` reference binding whose entries a join keeps in its place is pinned
in the stored reborrow's mode from the store to the binding's scope end. **D:** `alloc_dropping` takes
`T <: Escapable`, since the arena reads the value again at `reset` (the arena-std branch). The callee's
promise: the referent is unaliased; it holds nothing but what the call's arguments carry; the callee does not
read it after returning, except in the destructor of an `Escapable` value. Accepted limits: the union
freezes an argument the callee never stores, and a pin lasts to the handle's scope end and survives a
re-point; a referent place per allocation would give Rust's precision (a v0.2.92 question).

A second entry point,
`alloc_dropping`, records a `(type id, offset)` pair per block in a side
list and runs the drops in a linear walk at `reset`/`deinit` — Option C′'s
4–8-byte prefix, opt-in per allocation, so the common case stays
header-free. Both entry points are decided here; `alloc_dropping` may land
in a later PR than `alloc`.

### 4.4 Allocating containers in the arena

Two shapes, both legal, deliberately different:

- `ArrayList(T).new_in(arena.allocator())` — §3's model: the buffer is a
  counted-owner block in the arena's chunks, routed back by its prefix,
  checked at `deinit`. Placement.
- `arena.alloc_list(n) -> View(T, arena)` — a fixed-capacity slice of
  arena memory with the arena's origin, no owner, no prefix. Lifetime by
  type. `View(T, p)` is RUST_ADOPTION_CANDIDATES L1's borrowed view, which
  N2 lands in std.
  *As built (v0.2.91):* `alloc_list(n, fill) -> &mut([T], self)` with
  `T <: Copy`: a `[T]` must be initialized, so the call takes the value its
  `n` elements start as (Rust's `bumpalo::alloc_slice_fill_copy`). `View(T, p)`
  is `&([T], p)` since decision 49.

The first exists from phase A3; the second from A4.

### 4.5 The benchmark (A4's gate, measured 2026-12-21)

`scripts/bench-arena-tokenizer.sh` builds `scripts/bench/arena-tokenizer.yo` at
`--optimize 2` and runs each mode 7 times, interleaved; the figure is the
median wall-clock ns per token of a round, which tokenizes a 1 MiB source
(248,822 tokens: identifiers, numbers, a string literal, punctuation), keeps
every token alive to the round's end, walks them once for a checksum, then
frees them. The tokenizing is the same in every mode; what differs is the
allocation:

| Mode | What a round allocates and frees | ns/token | vs `heap` |
| --- | --- | --- | --- |
| `heap` | a `Box` per token from the program's default heap, the boxes in an `ArrayList`; the list's drop frees each box | 89.010 | 1.00 |
| `arena` | the same boxes and list placed in A3's `ArenaAllocator`; the drops give the blocks back, then `reset(ResetMode.RetainCapacity)` | 47.246 | 0.53 |
| `bump` | `Arena.alloc` per token, each linking the one before by an arena reference (no list); `reset()` | 13.177 | 0.15 |

Measured once with stage 1 `bin-r2` (built from branch `v0291/arena-std` at
`ec0fdcdc10`, on develop with K1 and the L fix) on the branch at `fb0f626bbf`
(both replayed later onto develop's `_UcH` fix, `src/` and `std/` unchanged),
x86_64 Linux, 32 cores shared with other jobs, among them this branch's
cli-diff run (load average 6.8 to 7.3 during the run), the default C compiler
inside `nix develop`. (The first run, with a stage 1 from develop `425e1e8ea3`
before K1, read 91.311, 53.220 and 14.745: ratios 0.58 and 0.16.) Wall clock on a shared box, so the ratios are the reading, not
the nanoseconds. The `bump` mode also skips the list's buffer and the per-box
owner prefix, which is part of what the origin arena saves; the A4 gate asks
for the numbers, not a threshold. §6's "build in place" question stays open:
the copy into the arena is not separated out here.

## 5. Phases

| Phase | Lands | Needs | Gate |
| --- | --- | --- | --- |
| C0 | the root `global_allocator :: <value>` declaration and the `GlobalAlloc` trait; `std/heap/{system,mimalloc,tlsf,debug}.yo` as its first implementors; `--allocator` (compile and build), `--heap-size`, `--debug-heap` and `build.AllocatorKind` deleted (§7). **Generation A built 2026-12-09** (v0.2.87; §7.1 *As built*). Generation B: c0b-1 in v0.2.88 (the compiler's roots, `std/heap/mimalloc.yo`); **c0b-2 and c0b-3 built 2026-12-12** (v0.2.89; `heap.Tlsf`, `heap.Debug`, the deletions) | a seed that carries Generation A (Generation B declares `global_allocator` in `src/main.yo`) | §7.2 |
| A0 | the allocator interface, version 2 (alignment; sized `free`) — already queued in `VALUES_BY_DEFAULT.md` §6 after V2b; this plan adds nothing to it | V2b | that item's tests |
| A1 | `AllocOps`, `Allocator.from` and `Allocator.from_raw` in `std/allocator.yo` first (§8, added 2026-12-02; **built 2026-12-04**, with the tests and manuals moved and the grep gate). Then `std/heap/`, one module per allocator, no re-exporting `index.yo` (VERDICTS-79 Q3), each allocator an `AllocOps` impl, in four PRs: (1) `registry.yo` + `fixed-buffer.yo` (`FixedBufferAllocator`), rows 1–14, docs, the pack (**built 2026-12-05**); (2) `stack-fallback.yo`, `failing.yo`, `logging.yo` (a slot each) (**built 2026-12-06**); (3) `system.yo` (`CAllocator`) with the `--allocator fixed` cli-case (**built 2026-12-06**); (4) `std/sys/pages.yo` + `page.yo` (`PageAllocator`), meant to be the only PR that touches codegen's runtime (**built 2026-12-06** through libc headers: no runtime change). A registry kind's ticket rides `from_raw` over a fieldless kind type; a stateless kind uses `from` (§8.6). No thread-safe variant and no `ThreadSafeAllocator` (§3.8) | A0 for page alignment | each allocator's unit tests; every existing counting-allocator test, moved to the doors; a cli-case under `--allocator fixed` using `CAllocator`; §8's gates: a local at `from` is E0923, a chunked build gives one table per implementor (TR3), no `AllocatorVTable(` literal outside `std/allocator.yo` and the one test of the raw literal. *Run 2026-12-06 on `heap/a1-catalog`, Linux x86_64 with the stage 1; the other OS legs are CI's. Row 13's test and cli-case landed with E-5a (an early `return`, since `unwind` is deleted)* |
| A2 | `DebugAllocator`, `--allocator debug`, `yo test --allocator debug` (Z11) | Z4 for sites, optional | the leak gates in the tree switch to it; a double-free and a size-mismatch abort test |
| A3 | `ArenaAllocator` over a backing allocator with the three reset modes; `TlsfAllocator` over a region. TLSF is written once here, in `std/heap/tlsf.yo`, constant-emittable and lazily initialized; c0b-2 adds its `GlobalAlloc` impl (VERDICTS-113). **Built 2026-12-12** (v0.2.88) | A1 | reset-while-live panics; `Arc` dropped on another thread into an arena chunk; TLSF's stress harness over a page block |
| A4 | the real arena (§4): `std/heap/bump.yo`, `alloc` with `TrivialDrop`, `alloc_list`, `alloc_dropping`. **std half built 2026-12-21** (v0.2.91, branch `v0291/arena-std`; §4.3's note; the benchmark in §4.5). E0911 at `reset` while a reference read out through a handle is live landed with H1's fix (`tests/origins/unsound/h1-arena-reset-live-read-out.yo`) | REFERENCES_AND_ORIGINS N2 | a dangling arena handle is E0911 at `reset`, at drop and at return; a cycle among arena values frees with the chunks; a tokenizer benchmark against A3's `ArenaAllocator` and the global heap, numbers recorded here |
| A5 | `SmpAllocator`, go/no-go | A3, CP0's counters | ≥ mimalloc on the compiler's allocation profile, or a freestanding target that needs it; otherwise archived with its numbers |
| A6 | `MemoryPool(T)` (**built 2026-12-04**, `std/heap/pool.yo`) | A0 | header-free create/destroy; pool exhaustion returns `AllocError` (`std/heap/pool.test.yo`); a pool dropped with a live item panics (cli-case `heap-memory-pool-dropped-with-a-live-item-panics`) |

Each phase is one PR, Generation A where the compiler is touched (C0's
declaration, A2's flag), library-only otherwise. Docs:
`docs/en-US/EXPLICIT_ALLOCATORS.md` and `MEMORY_SAFETY.md` gain a catalog
section, in both languages, per phase.

## 6. Open questions, with positions

- **`std/heap/` or flat `std/`?** Position: `std/heap/`, Zig's name. (The
  2026-10-21 text re-exported `std/arena` for one seed; moot since its
  deletion on 2026-10-24.)
- **Should `with_allocator` scopes accept the real arena?** *(Moot since
  2026-10-24: the scope is deleted, `plans/reference/ALLOCATOR_PLACEMENT.md`; the
  position below still holds for the `alloc :` argument.)* No: the scope
  places counted cells, the real arena holds uncounted values; mixing them
  through one `Allocator` value would reintroduce the §2 hazard. The real
  arena has no `.allocator()` method.
- **Is `TrivialDrop` a new marker or `Copy`?** `Copy` is too narrow (a
  `&mut(T, arena)` holder is not `Copy`, an arena node with a `&mut` child
  must be allocatable). **Decided and built in v0.2.91 (T):** a new structural
  prelude marker derived like `Escapable` — `!type_contains_rc_cell_or_move_only(T)`
  — named `TrivialDrop`, its bound failure E0950,
  `plans/DECISIONS.tsv` `ZIG_STYLE_ALLOCATORS.TrivialDrop`.
- **Should `alloc` take the value or build in place?** Rust's `bumpalo`
  takes the value (a copy into the bump pointer). A placement form
  (`alloc_with(f)`) is a later addition if the copy shows up in A4's
  benchmark.
- **Alignment of arena values.** Version 2's `align` applies; before it,
  `align_of(T)` rounded to 16, as every block today.
- **Does the real arena need `Send`?** No: `&(T, arena)` is never `Send`
  (O4), and the arena state is move-only and not shared. A per-thread
  arena is one arena per thread.
- **Should allocation be a `ctl` algebraic effect (`Alloc`)?** No
  (maintainer, 2026-10-24). A control-bound value may not be a
  heap-allocation type parameter or a module-level binding
  (`plans/archive/EXPLICIT_EFFECTS.md` §4, "Handler value unwind-escape
  restrictions"), so a growable container could not keep the allocator its
  growth needs. Allocation also never discards its continuation, so `ctl`
  buys nothing. Nor is it a resuming handler: the same decision deletes
  `with_allocator`, because a scoped handler is dynamic scoping. Placement
  is the `alloc :` argument at the creation site, the program's heap a
  root declaration, and frees go by owner prefix. The design and the other
  rejected alternatives (Zig's allocator parameter, a declared or inferred
  effect, the hybrid, `Vec<T, A>`, an implicit context) are in
  [`ALLOCATOR_PLACEMENT.md`](../reference/ALLOCATOR_PLACEMENT.md) §8.

## 7. C0: the root `global_allocator` declaration

The first phase, before A1. C0 lands the root declaration that selects the process heap and the first four
`heap.*` modules; A1 adds the rest of the catalog. The placement face it sits beside (`alloc : .Some(a)`, the `Allocator` handle, the owner
prefix) landed and is the record in `plans/reference/ALLOCATOR_PLACEMENT.md`, which has the verdict, the four rules,
the rejected alternatives and §11.1, the placement allocator a user writes. Generation A is built (2026-12-09,
§7.1 *As built*), and so is Generation B's first part (2026-12-12, `heap.Mimalloc` and the compiler's roots);
`heap.Tlsf`, `heap.Debug` and the deletions are parts 2 and 3.

### 7.1 The declaration: Generation A, std, Generation B

- **Generation A (compiler).**
  - Read `global_allocator` from the entry module. **The declaration's nature (2026-10-25):** the *choice* is
    comptime, the *instance* is a runtime static the compiler emits.
    - `global_allocator :: <expr>;` binds a comptime **value** whose **type** implements `GlobalAlloc` (§7.4).
      That type can be any type: one of std's `heap.*` or the user's own. A value, not a type, because the value
      carries the configuration and the initial state together (`heap.Tlsf(region : …)`). A parameterless
      allocator is a unit-struct constant (`System :: SystemAlloc();`).
    - The value must be **comptime-evaluable** and **constant-emittable**: no heap value anywhere in it, and a
      pointer only if it is null, a function, or `addr_of` of a `::` constant (all three are valid C static
      initializers; `ALLOCATOR_PLACEMENT.md` §11.1's `_VTABLE` constant emits as one). The compiler emits it once, as a C static
      initializer (`static <T> __yo_global_allocator = {…};`). It is not assigned in `__yo_main_module_init`:
      module-level initializers run inside that function, in an order no assignment can be guaranteed to
      precede (`src/codegen/functions/generation.yo:1630-1646`), and the runtime's own blocks and C static
      constructors allocate before it runs.
    - **Reaching the live static.** `addr_of(global_allocator)` names `__yo_global_allocator` itself, and std
      exports an accessor for other modules (a counter's `live(state : *Self)` reads through it). A by-value use
      of `global_allocator` is an error: it would copy the initial state. This differs from any other `::`
      constant, whose `addr_of` makes its own static and whose by-value read gives the initial value.
    - **Library builds. DECIDED (VERDICTS-113, option (b)):** a library keeps its own entry points, and its
      blocks come from the C library's heap. A library that declares is E0960. A program whose root declares a type
      other than `SystemAlloc` and links a Yo library is a build error that names the library
      (`issues/fixed/2026-12-12-a-program-on-a-declared-heap-frees-a-yo-librarys-blocks-into-that-heap.md`, due with
      c0b-3).
    - State that needs runtime setup (a region's headers, an `mmap`, a lock word) is stored in its "not yet"
      form (zero, `.None`), and the allocator initializes it **lazily on its first call**, behind a flag it owns.
      There is no `init` hook (§7.4).
    - Why `::` and not `:=`: the binding is the comptime choice. Untagged blocks must all come from one allocator
      for the life of the process, allocation starts before `main`, and mimalloc is a link decision, so the choice
      can never change at run time. The mutable thing is the static's interior, which only the allocator's own
      methods touch.
  - Codegen: the six `__yo_*` entry points (`src/codegen/c/collection.yo:187-270`, today one `#define` arm per
    `--allocator`) become `static inline` wrappers that call `T`'s `GlobalAlloc` methods directly on
    `&__yo_global_allocator`, with no vtable (§7.4 "Wiring").
  - The ten codegen and build sites that compare an allocator name read its tag: `src/codegen/c/collection.yo:190`, `:197`, `:202`,
    `:267`; `src/codegen/functions/generation.yo:1154`, `:1587`, `:1815`; `src/codegen/functions/gc_runtime.yo:1296`;
    `src/codegen/types/generation.yo:1167`; `src/build_runner.yo:2013`. `src/main.yo`'s flag handling compares the
    name too: the compile path's validation (`:6996`, `:7003`, `:7016`), `:7136`, `:7169` and the link step
    (`:7817`, `:7837`, `:7844`); the test path's validation (`:9075`, `:9080`, `:9093`) and its debug-allocator
    reads (`:9336`, `:9675`, `:9892`, `:9993`). The compile path reads the declaration instead; the test path
    keeps only `debug`.
  - Errors:
    1. `global_allocator` declared outside the entry module, or in a library build (the message names the root).
    2. A value that is not comptime-evaluable, or not constant-emittable (it holds a heap value, or a pointer
       that is not null, a function or `addr_of` of a `::` constant); also a by-value use of `global_allocator`.
    3. A value whose type has no `GlobalAlloc` impl.
    4. `heap.Mimalloc` on wasm (`--allocator mimalloc` with a wasm target has been an error since 2026-10-24).
    5. The `heap.Tlsf` constructor's compile-time check (a region under 64 KiB or over 4 GiB less 17 bytes), on every target.
    6. A `GlobalAlloc` method that allocates through the global allocator: a runtime abort under the debug wrapper
       now, a compile error once §7.6's `noalloc` exists (§7.3 C5).
  - Add a module-level link-source declaration, so that reaching `std/heap/mimalloc` links
    `vendor/mimalloc/src/static.c`. **Decided 2026-10-24 (maintainer), and already implemented for `--allocator
    mimalloc` ahead of this step:** a missing `vendor/` is a hard error that names the path
    (`_require_bundled_mimalloc` in `src/main.yo`), and the emitted C's mimalloc block is `#error` without
    `<mimalloc.h>` (`src/codegen/c/collection.yo`). The link-source declaration carries the same error over
    (`issues/retired/explicit-allocator-mimalloc-falls-back-to-malloc-when-vendor-is-missing.md`, §7.3 "A missing `vendor/mimalloc`").
  - `__yo_build_executable` accepts both arities: slot 4 is the allocator and slot 8 the heap size
    (`src/evaluator/builtins/build.yo:1228-1229`; `std/build.yo:355`).
- **std.** `std/heap/{system,mimalloc,tlsf,debug}.yo` plus `index.yo`, the catalog's first face
  (A1). `heap.Tlsf` is a TLSF heap over a static region the root declares: `_HEAP :: Array(u8, N).comptime_fill(u8(0));`
  and a value that holds `addr_of(_HEAP)` (VERDICTS-115). Its constructor checks the size at compile time.
  `report_at_exit` replaces `--debug-heap`. A std use of the link-source builtin waits for a seed that carries it (the
  E0401 rule in AGENTS.md). `GlobalAlloc` (§7.4) is declared in `std/heap/index.yo`, and the four modules are
  its first implementors. `heap.Tlsf` is `src/codegen/c/allocator_fixed.yo`'s C ported to Yo, the reference
  example of lazy initialization. `GlobalAllocator`'s static surface (`std/allocator.yo:94-176`) then calls the
  declared allocator, and `__yo_aligned_free` takes the alignment (§7.3 C3).
- **Generation B (on that seed).**
  - `src/main.yo` is the root: the declaration and `main`. The CLI is `src/cli.yo` (the former `src/main.yo`), which
    exports `cli_main` and no `main`. `src/main-system.yo` is the second root, `global_allocator :: System;`.
    `build.yo` drops `host_allocator`.
  - **DECIDED (VERDICTS-113): the per-target heap** is a comptime `cond` on `platform` in `src/main.yo`, `Mimalloc` on
    Linux and `System` elsewhere, each arm importing its own module. No `heap.PlatformDefault`.
  - **Three pieces (VERDICTS-113 Q4).**
    - **c0b-1 (v0.2.88):** `std/heap/mimalloc.yo`; `__yo_aligned_free` takes the alignment (C3); the two roots and
      `src/cli.yo`; `build.yo` drops `host_allocator`; every `--allocator` on a compile of `src/main.yo` goes, seed-run
      steps included; the portable `yo.c` arms are emitted from `src/main-system.yo`;
      `scripts/bootstrap/libc_mimalloc/mimalloc.h` gains `mi_malloc_aligned` and `mi_realloc_aligned`;
      `fixpoint_only.sh` links mimalloc when the stage-2 C includes it; `.github/actions/build-stage1`'s `allocator`
      input picks the clang line only; seed-run commands over `src/main.yo` in live docs gain `--std-path ./std`;
      `tests/internal/compile.test.yo` imports `src/cli.yo`; E0960's library message says a library's blocks come
      from the C library's heap; a cli-case emits the per-target root for wasm.
    - **c0b-2 (v0.2.89):** `heap.Tlsf` (a `GlobalAlloc` impl over A3's `std/heap/tlsf.yo`) and `heap.Debug`.
    - **c0b-3 (v0.2.89, or v0.2.88 if c0b-2 is done; not seed-gated):** the deletions and the sweep below, and the
      library-link build error.
    - **Order (VERDICTS-115):** the generic-impl entry-point fix (finding 1) first, then `heap.Tlsf`, then
      `heap.Debug`, then the rest of c0b-3; the fixed arm leaves in the PR that moves its cases to `Tlsf` roots.
  - **With it:** `test.yml`'s `test-native` step "--allocator mimalloc on Windows (a user program)" was added on
    2026-10-27, when the Windows suite legs moved to the system allocator the bundles ship. Since then it is
    the only CI coverage of mimalloc on Windows. The sweep below converts it rather than deleting it: it becomes
    a test root declaring `global_allocator :: heap.Mimalloc;`, compiled and run on each Windows leg.
  - Deleted: `--allocator` on compile and build, `--heap-size`, `--debug-heap`, `build.AllocatorKind`
    (`std/build.yo:57-78`, default `:146`) and the ten-argument arity.
  - Kept: `yo test --allocator debug`, forwarded to the batch compile as an internal flag valid only with
    `--test-harness`.
  - The sweep covers 13 `--allocator` uses in `test.yml` (counted before 2026-10-27; add the Windows mimalloc step above), 10 in `release.yml` and 2 in `fixpoint-arm64.yml`, 16
    cli-cases, 6 docs files per language, 2 instruction files and 3 skills. `markdown_yo`'s `build.yo` drops its
    two `AllocatorKind.System` lines (16 and 25) in a companion release.
- *As built (Generation A, 2026-12-09, lane v87-c0).* Decided with the coordinator on 2026-12-09:
  - **The declaration.** The entry module's module-level `global_allocator :: <value>;` is bound as a `::` constant,
    then checked and recorded (`_declare_global_allocator`, `src/evaluator/exprs/initialization-assignment.yo`):
    E0960 outside the entry module (the entry is the module `mm_eval_entry_exprs` evaluates), E0961 for a type that
    needs drop or a part no C static initializer holds, E0962 when `(Self <: GlobalAlloc).alloc` (and `realloc`,
    `free`) does not resolve. The binding then becomes an extern-C global named `__yo_global_allocator`; an atom
    reading it is E0963 unless it is the operand of an `addr_of`. A not-comptime value stays the `::` binding's own
    diagnostic. All six codes have `yo explain` entries.
  - **Codegen.** The static is a constant initializer in the declarations section (chunked: `extern` there, the
    definition in chunk 0), followed by `static inline __yo_ga_alloc/realloc/free`, which call the three methods'
    registered C names on `&__yo_global_allocator`; the header's six entry points wrap them (`__yo_calloc` checks the
    product and zeroes). The methods, and every function the value holds (a hook field in its initializer), are
    collected beside the module's exports (`collect_global_allocator_functions`). `yo compile` says "Using the root
    module's global_allocator" in place of "Using system allocator".
  - **Flags in Generation A (fork, decided).** No declaration keeps every `--allocator` arm as it was. A declaration
    with `--allocator fixed` or `mimalloc` (and so `--heap-size`, `--debug-heap`) is E0964. `--allocator debug` wraps
    the declared heap: the tracker's raw blocks come from `__yo_ga_alloc`/`__yo_ga_free`, its tables stay on libc,
    and a thread-local flag set around those calls makes a re-entrant `__yo_debug_*` abort with "the global allocator
    allocated through itself" (error 6, C5). `--allocator system` is the default and means no choice.
  - **Library builds (fork Q1, decided (b)).** A library that declares the name is E0960 (judged in `run_compile`,
    which knows the build kind); its entry points stay the flag's. The sharing rule above is the open question doc.
  - **C3.** Every arm's `__yo_aligned_free` takes one argument or two (`__YO_ALIGNED_FREE_1`/`_2`, picked by
    argument count), so Generation B's std can pass the alignment while built by a seed that carries this. Until then
    the declared arm raises the aligned family to at least 32 bytes, so the one-argument free, which knows only the
    family, routes as the block was made (`SystemAlloc` on Windows: `_aligned_free`).
  - **C7.** `__yo_atomic_fetch_add_size_t` and `__yo_atomic_fetch_sub_size_t` in `std/libc/stdatomic.yo`, emitted
    by the compiler beside the other `size_t` atomics. A user file may not name a `__yo_` symbol (E0407), so §7.4's
    example could not import the externs it names: `stdatomic` also exports `atomic_load_size_t`,
    `atomic_store_size_t`, `atomic_exchange_size_t`, `atomic_compare_exchange_size_t`, `atomic_fetch_add_size_t`
    and `atomic_fetch_sub_size_t`, plain functions over them, and §7.4's `_bump` loop becomes one
    `atomic_fetch_add_size_t`.
  - **`SystemAlloc` is `Copy`.** `global_allocator :: System;` copies a `::` constant, which a type that is
    neither `Copy` nor `Clone` refuses (E0901); a user's unit-struct constant needs the same `derive`. The
    E0961 heap test is `type_contains_rc_cell_or_move_only`, not `type_needs_drop`: an inline atomic lacks
    `Copy` without owning anything.
  - **The link-source declaration (fork Q2, decided).** A narrow builtin, `link_bundled("mimalloc")` at a module's
    top level: the link step adds `vendor/mimalloc/src/static.c`, its include directory and `-DMI_BUILD_RELEASE`,
    and requires the directory as `--allocator mimalloc` does (the error names the path). An unknown name lists the
    known ones, mimalloc on wasm is error 4, and a call inside a function is rejected, all E0965.
  - **`__yo_build_executable`** reads nine arguments (allocator in slot 4, heap size in slot 8) or seven (neither).
  - **std (VERDICTS-79 Q3 supersedes §7.4's `import("std/heap")` spellings).** `std/heap/index.yo` holds
    `GlobalAlloc` only; `std/heap/system.yo` gains `SystemAlloc` and its value `System` beside `CAllocator`
    (`realloc` above an alignment of 16 is `.None`: C11 has no aligned realloc). So §7.4's example reads
    `{ GlobalAlloc } :: import("std/heap")` and `{ System, SystemAlloc } :: import("std/heap/system")`.
  - **Found on the way.** A method that shares its name with a field cannot be called as `Type.method(&v)` (the
    field's type wins:
    `issues/fixed/2026-12-09-a-type-qualified-call-to-a-method-named-like-a-field-resolves-to-the-field.md`), so the docs'
    and tests' `LiveCount` keeps its count in a field named `blocks`.
  - **Not built here.** `std/heap/mimalloc.yo` uses `link_bundled`, so it waits for the seed (parked in
    `plans/backlog/SEED_VERSION_AUTOMATION.md`); `heap.Tlsf` (error 5) and `heap.Debug` are std work due before
    Generation B deletes `--allocator fixed`; error 6's compile-time form waits for §7.6.
- *As built (Generation B part 1, c0b-1, 2026-12-12, lane v88-zsa; VERDICTS-113).*
  - **`std/heap/mimalloc.yo`:** `MimallocAlloc` and `Mimalloc`, `link_bundled("mimalloc")` at the top; `alloc` and
    `realloc` are `mi_malloc_aligned` and `mi_realloc_aligned`, `free` is `mi_free` (one family).
  - **C3, the std side:** the prelude's `__yo_aligned_free(ptr, alignment)`, `Box`'s aligned cell passes its
    alignment, and `GlobalAllocator.aligned_free(ptr, alignment)` takes the alignment the block was allocated with
    (raised to `sizeof(*void)` as `aligned_alloc` raises it). Every codegen arm defines `__yo_aligned_free(p, a)`
    alone: the arity picker, `__YO_ALIGNED_FREE_1/_2` and the declared arm's `__YO_GA_ALIGNED` are gone, so a
    declared heap's `free` is told the alignment its `alloc` was given.
  - **The roots.** `git mv src/main.yo src/cli.yo`; its `main` became `cli_main`, its only export besides the five
    functions `tests/internal/compile.test.yo` imports. `src/main.yo` is the per-target `cond` root and
    `src/main-system.yo` the `System` root, each `main :: (fn(io : Io) -> unit)(cli_main(io));`. A directory `check`
    of `src/` checks both roots, each as its own entry. `build.yo` names no heap.
  - **E0960 in a library build** now says a library's blocks come from the C library's heap and a library does not
    choose a heap (diagnostic, `yo explain` in both languages, the `global-allocator-in-a-library` golden).
  - **CI and scripts:** `--allocator` left every compile of `src/main.yo` (seed-run ones included; the seed carries
    E0964); the portable arms (`release.yml`'s four cross-emitted ones and the two Linux ones) come from
    `src/main-system.yo`; the `bundle_allocator`/`allocator` matrix fields are the expected heap, read by the clang
    lines and `scripts/assert-binary-allocator.sh`; `.github/actions/build-stage1`'s `allocator` input picks the
    clang line only; the stand-in `scripts/bootstrap/libc_mimalloc/mimalloc.h` maps `mi_malloc_aligned` and
    `mi_realloc_aligned`; `fixpoint_only.sh` links the bundled sources when the stage-2 C includes `<mimalloc.h>`.
  - **Tests:** the cli-case `global-allocator-per-target-root-on-wasm` (Q1 condition 3); the heap mix is
    `issues/fixed/2026-12-12-a-program-on-a-declared-heap-frees-a-yo-librarys-blocks-into-that-heap.md` (S2, due with
    c0b-3).
- *As built (Generation B parts 2 and 3, c0b-2 and c0b-3, 2026-12-12, lane v89-c0end; VERDICTS-115).*
  - **Finding 1, the generic impl as the declared heap.** The declaration records three synthesized entry functions,
    each calling `(T <: GlobalAlloc).alloc` (`realloc`, `free`) on the declared type, so the call specializes a
    generic impl's method; the wrappers no longer name unspecialized methods
    (`issues/fixed/2026-12-12-a-generic-impl-of-globalalloc-as-the-declared-heap-emits-c-that-does-not-compile.md`;
    cli-case `global-allocator-generic-impl`).
  - **`heap.Tlsf` (`std/heap/tlsf.yo`).** `TlsfAlloc(N)` holds `region : *Array(u8, N)` and a `TlsfHeap` behind a
    compare-and-swap spin lock; the heap is laid over the region on the first call, which also registers the atexit
    report through a `::` atomic slot. `Tlsf(region : addr_of(_HEAP), report_at_exit : …)` checks 64 KiB ≤ N ≤
    4 GiB − 17 bytes at compile time. `TlsfHeap`'s two aborts are `__yo_panic` with literal messages (finding 3); a
    block that merges into its free lower neighbour has its own header marked freed, so its second free aborts too
    (`issues/fixed/2026-12-14-a-tlsf-double-free-of-a-block-merged-into-its-lower-neighbour-is-not-detected.md`). Counts:
    `live_blocks`, `live_bytes`, `peak_bytes`, `allocations`, `capacity`; `report` prints the exit line on demand.
    A root that declares it needs `Pragma.AllowUnsafe` (`addr_of` is a raw pointer). The methods share code through
    free functions (finding 2, `issues/2026-12-12-a-sibling-call-in-a-value-generic-impl-checks-the-value-parameter-as-a-type.md`).
    The region's compile cost is finding 4
    (`issues/2026-12-12-a-zero-filled-comptime-array-costs-34-bytes-an-element-to-compile.md`).
  - **`heap.Debug` (`std/heap/debug.yo`).** `DebugAlloc(B)` over any `GlobalAlloc`: a four-word header before each
    payload (check word, size, alignment, offset), 0xAA fills and 0xDD poison, double-free and foreign-free aborts read
    from the check word, a thread-local re-entry guard, counts as API and an optional line at exit. It judges nothing.
  - **The deletions.** `--allocator`, `--heap-size` and `--debug-heap` left `compile` and `build`; `AllocatorKind`
    and the nine-argument `__yo_build_executable`; `src/codegen/c/allocator-fixed.yo` and the mimalloc define arm;
    E0964 (retired). `CodeGenContext` carries `debug_allocator : bool`; `yo test --allocator debug` passes it to the
    batch compile as `--test-debug-allocator`, rejected without `--test-harness`.
  - **E0966.** `yo build` passes every Yo library an executable links (transitively) as `--linked-yo-library`; a
    root declaring a heap other than `std/heap/system`'s `SystemAlloc` then fails naming the library
    (`issues/fixed/2026-12-12-a-program-on-a-declared-heap-frees-a-yo-librarys-blocks-into-that-heap.md`).
  - **Cases.** The fixed-arm cases are `Tlsf` roots (`global-allocator-tlsf-root`, `-oom`, `-oom-shapes`,
    `heap-c-allocator-places-outside-the-tlsf-region`); the three count cases declare `Tlsf` with
    `report_at_exit : true` in the test file; the Windows mimalloc step compiles a root that declares `Mimalloc`.
- **Seed steps.** The seed carries E0964, so `--allocator mimalloc` leaves every compile of `src/main.yo` in c0b-1,
  seed-run steps included.

### 7.2 Tests

- **C0.** Each `heap.*` root runs a container, `rc`, `dyn` and `io.async` workload. The three declaration errors and
  mimalloc-on-wasm fail to compile. The cli-case without `vendor/` (`tests/cli-cases/compile-allocator-mimalloc-missing-vendor`,
  landed with the `--allocator` error) moves to the root declaration and still fails naming the path.
  `yo test --allocator debug` fails a leaking test (the existing Z11 case). Added 2026-10-25 for §7.4:
  - **A user-written global allocator.** The root declares §7.4's `LiveCount` example and reads the count
    through `addr_of(global_allocator)` (§7.1, "Reaching the live static"). Inside `main`, the count before and
    after a scoped workload is equal. A module-level initializer's allocation shows as a count ≥ 1 at `main`'s
    entry (module globals are never dropped, `src/codegen/c/allocator_debug.yo:18-19`). A spawned thread's
    workload leaves the count unchanged after `join`. A second root uses an allocator with lazily initialized
    state, and its first allocation comes from a module-level initializer.
  - **The declaration rules.** Each of §7.1's errors 1–3 is a compile error with its message: a declaration in a
    non-root module and one in a library build; a value holding a `String`, one holding a pointer that is not
    null, a function or `addr_of` of a `::` constant, and a by-value use of `global_allocator`; a type with no
    `GlobalAlloc` impl. A value holding a function pointer compiles.
  - **A library and a program.** A `System` root receives a `String` from a static library and frees it; a
    `LiveCount` root that links the same library fails `yo build`, naming the library (VERDICTS-113 Q3).
  - **The debug wrapper over a user allocator.** `yo test --allocator debug` over that root reports a leak, and its
    report counts blocks that came through `LiveCount`'s `alloc`. A `GlobalAlloc` whose `alloc` builds a `String`
    aborts with "the global allocator allocated through itself" (error 6).
  - **`heap.Tlsf` and `heap.Debug` (VERDICTS-115).** A double free under a `Tlsf` root aborts (one case frees a block
    that merged into its free lower neighbour, `heap-tlsf-double-free-after-a-merge-aborts`), and under a `Debug`
    root; a threaded workload on a `Tlsf` root; a generic impl as the declared heap compiles and runs; a region
    under 64 KiB fails to compile. *As built:* neither heap can check a second free once a later allocation has
    reused the memory of the block's header; the manual says so.
  - **The hot path.** Under `--optimize 2`, the emitted C of a `heap.System` root calls `malloc` from
    `__yo_malloc` with no indirect call. `check src/main.yo` allocation counts and RSS stay within the
    ratchets. The before and after of `check ./src` on a stage-2 binary (wall, peak RSS, without `--emit-c`) are recorded
    with c0b-1.
  - **One family.** A `heap.System` block allocated with `align` 64 is released through the same `free`, which
    `align` routes (a Windows CI job).

### 7.3 Open questions and decisions

**Open questions.**

- **The portable-C arm's allocator. DECIDED (VERDICTS-113):** `src/main-system.yo`. Every arm of the portable `yo.c`
   is emitted from it.
- **A missing `vendor/mimalloc` under C0. Resolved 2026-10-24 (maintainer): a hard error.** The position was
   the question's own recommendation, option 2: a hard error that names the path, and `#error` in the emitted C. The
   maintainer confirmed it and asked for it now, so it landed for today's `--allocator mimalloc` before C0
   (`issues/retired/explicit-allocator-mimalloc-falls-back-to-malloc-when-vendor-is-missing.md`); C0 keeps it.

**DECIDED 2026-10-25 (maintainer adopted every recommendation).** C1–C5 come from the advisor's design (§7.4). C6
and C7 came up while the examples were checked against v0.2.70. Each item states the recommendation the maintainer
adopted on 2026-10-25.

- **C1. A value, not a type: DECIDED.** `global_allocator :: heap.X(...)` binds a comptime value whose type implements
  `GlobalAlloc`. **Recommendation:** adopt. A type alone cannot carry `Tlsf`'s region size or `Debug`'s report
  flag. A parameterless allocator is a unit-struct constant, so `global_allocator :: heap.Mimalloc;` reads the
  same as before.
- **C2. `GlobalAlloc` is a separate, unsized interface: DECIDED.** It is the three-function libc family of §7.4
  (`alloc` and `realloc` with an alignment, `free` with the alignment but no size), distinct from the placement
  vtable. **Recommendation:** adopt. A global block is untagged and has no extent, and `__yo_rc_free(void*)`
  (`src/codegen/types/generation.yo:1108`, `:1133`) knows neither its size nor its type. The alternative, a sized
  free for every global block, puts a per-type release path into every `__yo_rc_free` call.
- **C3. `__yo_aligned_free` gains an `align` argument: DECIDED.** **Recommendation:** adopt, as a small std change in
  C0's Generation A, so `GlobalAlloc` stays one family. It also removes the two-family hazard
  (`std/allocator.yo:77-93`) for every allocator except Windows' libc, where `heap.System` routes by `align`.
- **C4. A missing `vendor/mimalloc` is a hard error: DECIDED** (maintainer, 2026-10-24; landed for `--allocator mimalloc` ahead of this phase, `ALLOCATOR_PLACEMENT.md` §10.1). The link-source declaration keeps the same error.
- **C5. The re-entry check is runtime-only, under `--allocator debug`, until `noalloc`: DECIDED.**
  **Recommendation:** adopt, and do not delay C0 on §7.6. The debug wrapper keeps a thread-local re-entry flag
  and aborts with "the global allocator allocated through itself". Once `noalloc` lands, every `GlobalAlloc`
  impl is implicitly `noalloc`, and re-entry becomes a compile error.
- **C6. How the `GlobalAlloc` methods reach the static: DECIDED (found while writing).** The advisor's draft
  takes `self : &Self`, as Rust's `GlobalAlloc` does. In Yo today a `&T` parameter reaches C **by value**. The
  probe (2026-10-25, v0.2.70, `--emit-c`): a method `(fn(self : &Self) -> Allocator)` on a one-field struct
  compiles to `f(__yo_t_… __yo_v_self)`, and `addr_of(self)` inside it is `(void*)(&__yo_v_self)`, the address
  of the parameter's copy. So an atomic update through `self` would change a copy of the static, and an address
  taken from `self` dangles. **Recommendation:** each method takes `state : *Self`, a raw pointer to the static.
  This is true on every seed, independent of how decision 43 and V5 lower `&T`. It is also honest: every write
  is already a raw or atomic store under `AllowUnsafe`, and the placement face's `ctx` is the same kind of pointer.
  Do not use `&mut Self`: every thread calls through the one static concurrently, so it would claim an exclusive
  access that does not exist. **This is final, not provisional:** decision 34 lowers `x : &T` to `T x` for a
  small `Copy` `T` permanently, and to `const T*` otherwise, where a write through it is E0908
  (`plans/archive/VALUES_BY_DEFAULT.md:251`, `:2264-2267`, `:2598`). Neither form is a writable address of the static,
  so `&Self` can never be the `GlobalAlloc` receiver. The maintainer confirms the spelling, not a revisit date. Whether the compiler should reject `addr_of` of a `&T` parameter at all was filed as a question and is decided (maintainer, 2026-10-25): it is error E0921, for the parameter and for any place inside it, so the `self : &Self` receiver above no longer compiles (`issues/retired/2026-10-25-should-addr-of-a-borrowed-parameter-be-rejected.md`). The implementation found that today every `&T` parameter of a non-projection function reaches C by value, whatever the size of `T` (`fn_param_is_ptr_borrow`, `src/types/utils.yo`); only a projection's (`-> &T`, decision 24) is a pointer, and that one keeps `addr_of`.
- **C7. Atomics in a `GlobalAlloc` state: DECIDED (found while writing).** The advisor's draft allows
  `std/sync/atomic`. Its types are `atomic(ref(struct((*) : …)))` (`std/sync/atomic.yo:1295`), heap cells, and
  **they stay cells after V5**: V5 Generation A rewrites every `Atomic*` type onto `__yo_atomic_cell(State)`
  (`plans/archive/VALUES_BY_DEFAULT.md:731-734`, `:5456-5461`; `plans/archive/VBD_RELEASE_SCHEDULE.md:219`), which is
  one allocation with the count header (`:615-635`). So a state holding an `AtomicUsize` is never
  constant-emittable, and making one allocates. The supported state for a `GlobalAlloc` is
  `std/libc/stdatomic.yo`'s inline `atomic_size_t` (and its siblings) with the `__yo_atomic_*` externs; a probe
  (2026-10-25, v0.2.70) shows `LiveCount(live : atomic_size_t(usize(0)))` bound with `::` emitting
  `static … __yo_cptr_0 = { .__yo_v_live = 0 };`. §7.4's example uses it. **Recommendation:** add
  `__yo_atomic_fetch_add_size_t`/`__yo_atomic_fetch_sub_size_t` to `std/libc/stdatomic.yo` (today it has only
  load, store, exchange and compare-exchange, `:256-268`, hence the example's CAS loop) in C0's Generation A.
  The alternative, a std inline value-atomic type, is a larger decision that VBD has not taken; it is not needed
  for C0.

### 7.4 The global face: what a user writes

**The declaration** (§7.1): the root module binds a comptime value whose type implements `GlobalAlloc`.

```yo ignore
// The root module.
heap :: import("std/heap");
_HEAP :: Array(u8, usize(64) * usize(1 << 20)).comptime_fill(u8(0));
global_allocator :: heap.Tlsf(region : addr_of(_HEAP), report_at_exit : true);
```

**The trait: the libc family, three functions, an unsized `free`, one family.** The receiver is `state : *Self`,
§7.3 C6's recommendation. The advisor's draft had `self : &Self`, which does not reach the static in Yo today.

```yo ignore
GlobalAlloc :: trait(
  alloc : (fn(state : *Self, size : usize, align : usize) -> ?*void),
  realloc : (fn(state : *Self, ptr : ?*void, new_size : usize, align : usize) -> ?*void),
  free : (fn(state : *Self, ptr : ?*void, align : usize) -> unit)
);
```

- **Shared, never exclusive.** Every thread calls through the one static concurrently, so all mutation is atomic,
  or a raw store under the implementor's own lock, under `AllowUnsafe`. Rust's `GlobalAlloc` takes `&self` for the
  same reason. Yo spells it as a raw pointer because a Yo `&T` is not an address (§7.3 C6).
- **`align` everywhere.** One family serves both `__yo_malloc` (`align = 16`) and `__yo_aligned_alloc`. `free`
  takes `align` so that `heap.System` on Windows can route `align > 16` to `_aligned_free` without a second
  family (§7.3 C3).
- **`__yo_calloc`** is `alloc` plus `memset` in the compiler's wrapper. It is not a trait method: `heap.System`
  loses nothing measurable, and the rule stays small.
- **Unsized `free`.** A global block is untagged and has no extent, and `__yo_rc_free` (`src/codegen/types/
  generation.yo:1108`, `:1133`) knows neither its size nor its type. So a global allocator keeps its own size
  bookkeeping, as `malloc` does. A sized global free would put a per-type release path into every untagged free
  (§7.3 C2).

**State and initialization.** The state is the declared value's fields, constant-initialized. Anything that needs
runtime setup (the TLSF region's headers, an `mmap`, a lock word) is stored in its "not yet" form (zero,
`.None`), and the allocator initializes it **lazily on its first call**, under a once-protocol it owns: a lock,
or a state word claimed by compare-exchange (`uninit → initializing → ready`, with the losers waiting for
`ready`). A bare "initialized" flag is not enough, because two threads can both see it clear and both initialize.
There is no `init` hook. The compiler cannot run one before the runtime's own first blocks, before `__yo_main_module_init`'s
module-level globals, or before C static constructors. mimalloc and Rust make the same choice. `heap.Tlsf` already
works this way in C (`src/codegen/c/allocator_fixed.yo:281-301`: `__yo_fixed_ensure_init` runs on first touch,
inside the `atomic_flag` spinlock every call already holds), and its port to Yo is the reference example.

**What a `GlobalAlloc` method may use.** It may not create any block: no container, no `String`, no interpolation,
no `rc`, no `Mutex` (its cell is a block). That also excludes `std/sync/atomic`'s types, which are heap cells and
stay cells after V5 (§7.3 C7). The method may use `std/libc/stdatomic.yo`'s inline atomics, raw memory,
`heap.Page` as backing (A1), `heap.System` and `extern` C. It must never back itself with
`GlobalAllocator.*`, which after C0 *is* the declared allocator. C0 ships a runtime guard only in the
debug wrapper: a thread-local re-entry flag that aborts with "the global allocator allocated through itself". The
compile-time check is §7.6's `noalloc`, applied implicitly to `GlobalAlloc` impls once it lands. Without the debug
wrapper, re-entry is unbounded recursion, or a silent deadlock when the method holds its own lock.

**The contract the C wrappers rely on.**

- **Failure is `.None`.** `alloc` and `realloc` return `.None` (NULL) on failure and never panic; the wrapper
  calls `__yo_alloc_fail` (`src/codegen/c/collection.yo:270`), which reports and aborts.
- **Alignment.** The result is aligned to `max(align, 16)`.
- **`realloc` keeps `min(old, new)` bytes** and moves the block if it must; on failure it returns `.None` and
  leaves the old block untouched. The allocator learns `old` from its own bookkeeping (the unsized interface).
- **`free(.None)` does nothing.**
- **`__yo_calloc`** is the wrapper's: it checks `nmemb * size` for overflow (a failure, as above), then calls
  `alloc` and zeroes the block.
- **The static is never dropped.** A `Drop` on the type never runs for the global instance; a type that also
  serves as a placement allocator (`ALLOCATOR_PLACEMENT.md` §11.1) gets its `Drop` only on its placement values.

**Scope: what the declared allocator serves.** Only Yo's six `__yo_*` entry points: every untagged block, plus
`GlobalAllocator.*`. It does not see libc's own allocations, the runtime's C-side buffers (the Windows TLS shim's
raw `realloc`/`free`/`calloc`, `src/codegen/async/runtime_io_common.yo:2141`, `:2172`, `:2223`; the debug
tracker's tables, `src/codegen/c/allocator_debug.yo:247`, `:326`, `:588`), or any foreign C. A buffer that crosses
into or out of C is freed by the family that made it: `std/env.yo:400-415` hands `realpath` its own buffer for
exactly this reason.

**An example: a global heap that counts its live blocks over `heap.System`.** The method bodies are
the ones type-checked on 2026-10-25 (v0.2.70) as free functions over a module-level `:=` state. The `impl`,
`GlobalAlloc` and `heap` are C0's.

```yo ignore
// counting_heap.yo
pragma(Pragma.AllowUnsafe);
heap :: import("std/heap");
{ GlobalAlloc, SystemAlloc } :: import("std/heap");
{ atomic_size_t, memory_order_relaxed, __yo_atomic_load_size_t, __yo_atomic_compare_exchange_size_t } ::
  import("std/libc/stdatomic");

// Configuration and state in one constant-emittable value: no heap value, no non-null pointer.
LiveCount :: struct(live : atomic_size_t);

_bump :: (fn(cell : *atomic_size_t, up : bool) -> unit)({
  (mut(current) : usize) = unsafe(__yo_atomic_load_size_t(cell, memory_order_relaxed));
  (mut(swapped) : bool) = false;
  while(!swapped, {
    next := cond(up => current.wrapping_add(usize(1)), true => current.wrapping_sub(usize(1)));
    swapped = unsafe(
      __yo_atomic_compare_exchange_size_t(cell, addr_of(current), next, memory_order_relaxed, memory_order_relaxed)
    );
  });
});

impl(
  LiveCount,
  GlobalAlloc(
    alloc : (fn(state : *Self, size : usize, align : usize) -> ?*void)({
      block := SystemAlloc.alloc(addr_of(heap.System), size, align);
      cond(
        block.is_some() => _bump(addr_of(state.*.live), true),
        true => ()
      );
      block
    }),
    realloc : (fn(state : *Self, ptr : ?*void, new_size : usize, align : usize) -> ?*void)(
      SystemAlloc.realloc(addr_of(heap.System), ptr, new_size, align)
    ),
    free : (fn(state : *Self, ptr : ?*void, align : usize) -> unit)({
      cond(
        ptr.is_some() => _bump(addr_of(state.*.live), false),
        true => ()
      );
      SystemAlloc.free(addr_of(heap.System), ptr, align);
    })
  ),
  live : (fn(state : *Self) -> usize)(unsafe(__yo_atomic_load_size_t(addr_of(state.*.live), memory_order_relaxed)))
);
export(LiveCount);

// The root module.
{ LiveCount } :: import("./counting_heap.yo");
{ atomic_size_t } :: import("std/libc/stdatomic");
global_allocator :: LiveCount(live : atomic_size_t(usize(0)));
// `addr_of(global_allocator)` is the running static; `LiveCount.live(global_allocator)` would be an error.
live_blocks :: (fn() -> usize)(LiveCount.live(addr_of(global_allocator)));
```

**Wiring and the hot path.** The calls are direct, with no vtable. The compiler emits
`static <T> __yo_global_allocator = {…};` and, for each of the six names that `src/codegen/c/collection.yo:187-270`
defines today, a wrapper such as
`static inline void* __yo_malloc(size_t n) { return <mangled T.alloc>(&__yo_global_allocator, n, 16); }`. These
wrappers replace the per-`--allocator` `#define` arms. `heap.System`'s `alloc` is one extern call, so under `-O2`
the wrapper folds to `malloc`, and the self-hosted compiler pays nothing. `heap.Mimalloc` is the same struct with
methods that call `mi_*`. Its module's link-source declaration pulls `vendor/mimalloc/src/static.c` into the link
(`src/main.yo:7815`), and a missing `vendor/` is a hard error (§7.3 "A missing `vendor/mimalloc`").

**`yo test --allocator debug` does not replace the declaration.** `heap.Debug` is Z11's tracker. Under the flag,
the compiler emits the debug arm with its backing calls bound to the declared `GlobalAlloc` instead of libc. A leak
report is then still about the user's heap, and the re-entry guard runs on it. DECIDED (VERDICTS-115):
`heap.Debug(B)` is a tracking wrapper over any `GlobalAlloc`: fill, poison, double-free and foreign-free aborts, live
and peak counts, an optional line at exit. It judges nothing. The leak verdict (exit 23) is the compiler's check,
reached only through `yo test --allocator debug`; a program asserts on `heap.Debug`'s counts.

**Errors.** These are §7.1's list, items 1–6.

### 7.5 Comparison

- **Rust.** `GlobalAlloc` on a `static`, with `&self` and a sized `dealloc`. Rust knows every layout statically.
  Yo's untagged RC blocks do not know theirs, hence the unsized `free`. A Rust `&self` is an address and a Yo `&T`
  is not, hence `*Self` (§7.3 C6).
- **Zig.** There is no global allocator at all: every call takes an allocator. That was rejected (`ALLOCATOR_PLACEMENT.md` §8 item 2)
  because interpolation, tasks and `dyn` have no slot for one.
- **Odin.** An implicit `context.allocator`, the dynamic scoping this plan deleted.
- **C.** Link-time `malloc` interposition replaces every caller's heap, libc's and foreign code's included. Yo's
  declaration replaces only Yo's `__yo_*` entry points (§7.4 "Scope"), as mimalloc's link line does today:
  `vendor/mimalloc/src/alloc-override.c` compiles only under `MI_MALLOC_OVERRIDE`, which the link step does not
  define (`src/main.yo:7815-7833`), and the emitted C renames `__yo_malloc` to `mi_malloc`
  (`src/codegen/c/collection.yo:207-212`).

### 7.6 Backlog note: `noalloc`

A checked `noalloc` function marker would mark the side that carries information: the 12 % of functions that never
allocate. It would serve real-time code and fixed-region users. A `noalloc` function may call only `noalloc`
functions and may create no block. A `dyn` or function-pointer call is not `noalloc` unless its type says so. It
is designed after decision 43 N1 (`plans/backlog/REFERENCES_AND_ORIGINS.md`), whose function-type machinery it
reuses. Nothing is scheduled.

## 8. Typed tables: the `AllocOps` trait and `Allocator.from` (shared with `Io`)

**Status: amendment, proposed 2026-12-02 (Fable 5.2). The maintainer approved
the direction the same day: keep the `{ctx, vtable}` value, declare a trait,
build the value from an impl, change no layout. T4 corrects one sentence of
that direction. The maintainer adopted every §8.9 recommendation the same day. Nothing is
built. A1 builds the allocator half. EX-3 of
[`USER_DEFINED_IO_EXECUTORS`](USER_DEFINED_IO_EXECUTORS.md) builds the `Io`
half, and that plan's §15 holds what is specific to `Io`.** **The allocator half is
built (A1's first piece, 2026-12-04): `std/allocator.yo` declares `AllocOps`;
the table is built in the private generic `_ops_table`, which infers `T` from
the state's pointer (an explicit `T` argument is E0603) and casts `ctx` with
`unsafe.cast` (§8.7, no null test).** The fact base is
`origin/develop` `1a24acfbc`. *Judgment* marks an assessment.

The maintainer asked, on 2026-12-02:

> For Allocator and Io, we are using an interface of vtable instead of a trait
> like Rust. Is that a good design?

**The answer.** Yes, for the value. Its weak spot is how a value is built, and
a trait fixes that without changing the value.

1. `Io` and the placement `Allocator` stay two-word `{ctx, vtable}` structs
   (§8.1).
2. Each table gets a trait with one member per entry: `AllocOps` here, `IoOps`
   in the executors plan (working names).
3. `Allocator.from(&state)` and `Io.from(&state)` build the value from an
   impl. They are std functions, not builtins: no compiler change is needed
   (§8.4, probed).
4. The value carries no origin. `from` takes `&(T, static)`, so the lifetime
   is checked once, where the value is made (§8.6).
5. `from_raw` is the same construction for a state that is not static. It
   needs `pragma(Pragma.AllowUnsafe)` and keeps today's lifetime contract.

### 8.1 Why the value stays a `{ctx, vtable}` pair

- **No generic contagion.** A trait parameter would put the implementation
  in every type that holds one: `ArrayList(T, A)`, `Future(T, X)`. Both are
  rejected (`ALLOCATOR_PLACEMENT.md` §8, `Vec<T, A>`; the executors plan's
  §13). With a value, std is compiled once, not once per implementation.
- **One concrete type where it is stored.** `Future(T)` has no `Io`
  parameter (E-6), an embedded frame has a fixed `Io io;` slot (AFA-3), and
  a placed block's prefix stores its owner as two words
  (`std/allocator.yo`).
- **Chosen at run time.** A simulated `Io`, a decorator, and `alloc :
  .Some(a)` at one creation site. (The scope `with_allocator` is deleted;
  the argument is the run-time choice.)
- **A C ABI.** The native `Io` table is emitted C
  (`__yo_io_native_vtable`), and emitted C calls the allocator slots when
  it releases a placed block.
- **The hot path does not pay.** An `io.await` inside a task calls no entry
  (the IO plan's §2.1). An allocation is one indirect call.

**Static dispatch stays where the choice is fixed for the whole program:**
`global_allocator` with the `GlobalAlloc` trait (§7.4), direct calls, no
table.

### 8.2 The weak spot

`tests/fixtures/counting-allocator.yo` and `tests/async/io-interface.test.yo`
show today's way to build a value:

- **The table is filled by hand.** Each entry takes `ctx : ?*void` and casts
  it back. Nothing ties the type behind `ctx` to the functions in the table.
- **`ctx` is a raw address with no lifetime.** The value is `Copy` and
  escapable, so `Io(ctx : &self, vtable : &MY_VTABLE)` over a stack `self`
  (the IO plan's §2.2) dangles if a copy outlives the frame. The rule is a
  documented contract (`ALLOCATOR_PLACEMENT.md` §11.1 "Lifetime"; the
  executors plan's R3).
- **Every module that builds a value needs the pragma**, because a struct
  literal with a raw-pointer field does: std, 12 test files, and the
  examples in `docs/*/EXPLICIT_ALLOCATORS.md`.
- **A decorator copies the native table** and swaps entries. The entries it
  did not swap then receive the decorator's `ctx`. That works only because
  the native wrappers ignore `ctx` (`emit_io_native_definitions`,
  `src/codegen/functions/generation.yo`), so a decorator over a decorator
  cannot be built that way.

### 8.3 Decisions

| | Decision |
| --- | --- |
| **T1** | **`Allocator` and `Io` stay named structs.** Neither becomes `Dyn(AllocOps)` or `Dyn(IoOps)` (§8.5). Layout, field names, size, `Copy`, the `Send`/`Sync` impls and every call site are unchanged |
| **T2** | **One trait per table, one member per entry, same labels.** The receiver is `state : *Self` where the entry has `ctx : ?*void`, as `GlobalAlloc`'s is (§7.3 C6): it is the `ctx` word, for a registry kind a ticket (§8.6). Implementing the trait needs the pragma, because its receiver is a raw pointer |
| **T3** | **`from` is the safe door**: `Allocator.from(state : &(T, static))` with `T <: AllocOps`. It is a generic std function. Its body builds the table, one `static` instance of the declared table struct per `T`, and packs the state's address with it |
| **T4** | **The value carries no origin.** The origin of `&state` is checked at `from` and must be empty (`static`); a local is E0923 there. The value stays `Escapable`, so every place that stores one (a block prefix, a task frame, a module-level binding) accepts it as today |
| **T5** | **`from_raw(state : *T)` is the unsafe door.** It builds the same table from the same impl and checks no lifetime. Its contract is `ALLOCATOR_PLACEMENT.md` §11.1 "Lifetime", unchanged, for a user's state on the stack. A std registry kind passes its ticket through it as the `ctx` word (§8.6) |
| **T6** | *(Superseded 2026-12-24 by VERDICTS-112's Generation B: an `Allocator`'s words are private to std, so a table written outside std has no way in; `scripts/check-allocator-tables.sh` holds std to `std/allocator.yo`.)* **A hand-written table stays legal under the pragma**, which it already needs. std keeps three: the global table (`_GLOBAL_VTABLE`, whose shape codegen reads), the native `Io` table (emitted C), and the value std rebuilds from a block's prefix. A grep gate holds the rest of `std/` and `tests/` to the doors |
| **T7** | **`Allocator.from` also requires `T <: Sync`.** `Allocator` is `Send + Sync` unconditionally and `free` can arrive on any thread, so the safe door asks the state's type to say so. A single-threaded state uses `from_raw`, or `ThreadSafeAllocator` (§3.8) |
| **T8** | **`GlobalAlloc` and `AllocOps` stay two traits.** They are the two interfaces of the 2026-10-25 amendment: an unsized `free` for untagged global blocks, a sized one for placed blocks. One type may implement both |

*Judgment:* T1 to T3, T5, T6 and T8 at about 0.9. T4 at about 0.85; it is the
point the maintainer has not seen in this form. T7 at about 0.7.

### 8.4 The door

The block below is complete and runs today. Probed 2026-12-02 with a `yo
0.2.82` built that day from a develop-based branch (`4c7d908a7`), against this
tree's `std/`: it prints `1` and `7`.

```yo
pragma(Pragma.AllowUnsafe);
{ GlobalAllocator } :: import("std/allocator");
{ println } :: import("std/fmt");
{ AtomicUsize, MemoryOrder } :: import("std/sync/atomic");

// std/allocator.yo (A1). One method per `AllocatorVTable` entry, same labels, `state : *Self` for `ctx`.
AllocOps :: trait(
  alloc : (fn(state : *Self, size : usize, align : usize) -> ?*void),
  realloc : (fn(state : *Self, ptr : ?*void, old_size : usize, new_size : usize, align : usize) -> ?*void),
  free : (fn(state : *Self, ptr : ?*void, size : usize, align : usize) -> unit)
);
// `Allocator.from` in A1; a free function here so the block runs on today's std.
allocator_from :: (fn(generic(T : Type), state : &(T, static), where(T <: (AllocOps, Sync))) -> Allocator)({
  // One table per `T`: the generic body is specialized per type, and `addr_of` of a `::` value is a C static.
  table :: AllocatorVTable(
    alloc : ((ctx : ?*void, size : usize, align : usize) -> T.alloc((*T)(ctx.unwrap()), size, align)),
    realloc : ((ctx : ?*void, ptr : ?*void, old_size : usize, new_size : usize, align : usize) -> T.realloc((*T)(ctx.unwrap()), ptr, old_size, new_size, align)),
    free : ((ctx : ?*void, ptr : ?*void, size : usize, align : usize) -> T.free((*T)(ctx.unwrap()), ptr, size, align))
  );
  // `&(T, static)` reaches C as a pointer, so this is the state's own address.
  Allocator(ctx : .Some((*void)(addr_of(state.*))), vtable : addr_of(table))
});

// An implementor: the pragma is here, with the raw receiver, and nowhere else.
Counting :: struct(live : AtomicUsize);
impl(
  Counting,
  AllocOps(
    alloc : (fn(state : *Self, size : usize, align : usize) -> ?*void)({
      unsafe(state.*.live.fetch_add(usize(1), MemoryOrder.Relaxed));
      GlobalAllocator.aligned_alloc(align, size)
    }),
    realloc : (fn(state : *Self, ptr : ?*void, old_size : usize, new_size : usize, align : usize) -> ?*void)(.None),
    free : (fn(state : *Self, ptr : ?*void, size : usize, align : usize) -> unit)({
      unsafe(state.*.live.fetch_sub(usize(1), MemoryOrder.Relaxed));
      GlobalAllocator.aligned_free(ptr);
    })
  )
);
COUNTING := Counting(live : AtomicUsize.new(usize(0)));

main :: (fn() -> unit)({
  a := allocator_from(&COUNTING); // a module-level binding: the empty origin
  b := Box.new(i32(7), alloc : .Some(a));
  live := COUNTING.live.load(MemoryOrder.Relaxed);
  println(&live); // 1
  println(&b.*); // 7
});
export(main);
```

What the probe showed:

- **The table is the declared struct.** The emitted C has one `static`
  `AllocatorVTable` per implementor (two implementors gave two tables, and
  each dispatched to its own impl). An entry is a `static inline` function
  with the entry's own signature, whose body is the cast and one direct call
  to the impl's method.
- **`ctx` is the state's own address.** A `&(T, static)` parameter reaches C
  as a pointer (`_slot_spells_static` in `fn_param_is_ptr_borrow`,
  `src/types/utils.yo`). A plain `&T` parameter reaches C by value, and its
  `addr_of` is E0921 (§7.3 C6), so the `static` in the signature is
  load-bearing twice: for the lifetime and for the address.
- **The checker already guards the door** (§8.6): a local is E0923, a
  `mut(G)` binding is E0916, a state that is not `Sync` is E0602.
- **The table is built in the generic body.** The same table returned
  from a `(fn(comptime(T) : Type) -> comptime(AllocatorVTable))` function
  passed `yo check` and failed in the C compiler before v0.2.99
  (`issues/fixed/2026-12-02-a-closure-in-a-comptime-function-that-names-its-type-parameter-emits-the-parameter-unresolved.md`).

`from_raw` is the same body over `state : *T`, with no `Sync` bound.

### 8.5 Why not `Dyn`

A trait object in Yo is already a `{data, vtable}` pair, so the question is
fair. `Dyn(T)` itself is unsized (by value it is E0619). The two-word form is
the reference `&Dyn(T)`, made only by `dyn(&v)`.

| | `&Dyn(AllocOps)`, `&Dyn(IoOps)` | The named struct and `from` |
| --- | --- | --- |
| The value in C | `{void* data; const <Dyn>_vtable* vtable;}`: the same two words in the same order | `{ctx, vtable}` |
| The table in C | Compiler-private: `__yo_type_id`, `size`, `align`, `drop_in_place`, `clone_into` and four cell slots come before the first method (`generate_dyn_vtables`, `src/codegen/functions/dyn.yo`) | The declared struct, filled by label. The native `Io` table and the placed-block release path are emitted C written against it |
| The receiver | Object safety needs `self : &Self` or `&mut Self`. A `&Self` receiver reaches the method by value (decision 34): the dyn wrapper passes `*(T*)data`, a copy of the state on every call, and a write to it is lost. That is why `Cell` boxes its slot and `GlobalAlloc` takes `*Self`. `&mut Self` claims an exclusive access that a `Copy` handle and a re-entrant `run_until` contradict | `state : *Self`. Such a member has no dyn slot (E0614); a thunk calls it directly |
| `Copy` | `&Dyn(T)` is `Copy`; `&mut Dyn(T)` is not | derived, as today |
| `Send` and `Sync` | `&X` is `Send` when `X` is `Sync`, so `&Dyn(IoOps)` is `!Send` with nothing written. `Allocator` would be `&Dyn(AllocOps, Sync)` | the written impls, as today |
| The native implementation | `dyn(&v)` needs a Yo value `v`. The native `Io` has none: its `ctx` is the thread's loop and its table is defined in C. The type id, size and drop slots would have nothing to hold | `Io.native()` and `Allocator.global()` stay as they are |
| The block prefix | std rebuilds an `Allocator` from two raw words it reads back from a block. A reference cannot be rebuilt from words | a struct literal under the pragma, as today |
| Versioning | The dyn table's layout changes with codegen and has no version | `AllocatorVTable` version 2 is frozen. A version 3 changes the struct, the trait and `from` in one PR, and every impl stops compiling until it follows |
| A static origin | Expressible: `&(Dyn(T), static)`. This is not the obstacle. `Dyn(Trait, p)`, the payload bound, is not built (the evaluator answers "arrives with first-class storage"); only the reference carries an origin | `from` takes `&(T, static)` |
| What the compiler recognizes | — | `Io` by name: the `main` wrapper, `entry_param_c_value`, `io_native_needs_reactor`, the `io.async`/`await`/`spawn` markers |

**Verdict: named structs.** The value's two words match a trait object's; the
table, the receiver, the native implementation and the prefix do not. What
`from` takes from `Dyn` is the idea of a thunk that casts the data word and
forwards, and a generic function body already writes that.

### 8.6 Origins: checked at the door, not carried

The approved direction said the value "carries the origin of `&impl`, the way
`Dyn(...)` already does". Checked against the plans, the value cannot carry
one, and it does not need to.

**Where a trait object's origin lives.** On the reference: `dyn(&v)` is
`&(Dyn(T), v)`. To carry an origin, `Allocator` and `Io` would each need an
origin parameter (a hidden one, as any struct with a `&` field has).

**What an origin parameter would cost.**

| Where a value goes | With an origin parameter `p` |
| --- | --- |
| A placed block's prefix | Two raw words. No origin can follow them; `ALLOCATOR_PLACEMENT.md` §11.1 says so and calls the value "escapable by design" |
| Across a thread (`Allocator` is `Send + Sync`) | A type with an origin parameter is not `Send` (O4) |
| `io.spawn`: the task's frames hold the receiver in their `Io io;` slots and the task is detached | The receiver must be `Io(static)` (O10: a spawned value is `Escapable`). By O2 every `io : Io` in a signature is then a fresh, rigid origin, so every function on a path to a spawn must spell `Io(static)`. That is a function color, and the contagion §8.1 exists to avoid. `io.spawn(` appears in 6 std files and 61 files of `src/` and `tests/` |
| A module-level binding, an `Rc` or `Arc` payload, an `extern` signature | Rejected (O4), and so is every struct that has an `Io` or `Allocator` field |

**So the origin is checked once, where the value is made** (T4).

| Written | Result |
| --- | --- |
| `Allocator.from(&G)`, `G` an unmarked module-level binding | Accepted. A lend of a never-written module-level binding has the empty origin (decision 47). The state changes through atomics, a lock, or raw stores in the impl |
| `Allocator.from(&local)` | **E0923**, at the argument: "its type is declared over the empty origin `static` […] and the value holds `local`" |
| `Allocator.from(&MG)`, `mut(MG)` at module level | **E0916**: a mutable module-level binding is lent to a call |
| `Allocator.from(&G)`, `G`'s type not `Sync` | **E0602**, naming the bound (T7; `Io.from` has no such bound) |
| `Allocator.from_raw(addr_of(local))` | Accepted in a file with the pragma. The contract is the author's |
| `Allocator(ctx : …, vtable : …)` | As today: legal only where a raw pointer is, which is a file with the pragma |

- **No `Escapable` bound is needed on `T`.** A module-level binding accepts
  no origin parameter (O4), so a state behind `&(T, static)` borrows nothing
  shorter than the program.
- **O10 is untouched.** `Allocator` and `Io` stay `Escapable`, and
  `&(T, static)` is `Escapable` too (O1). No position is added, and no error
  code.
- **A block's prefix needs nothing.** The value it erases has nothing to
  lose: the state is immortal, or the value came through `from_raw`.

**What the door does not cover.** A state that is not static: a
`FixedBufferAllocator` over a borrowed buffer, a `StackFallbackAllocator`, a
test's counting allocator declared in a function. Its type may carry an origin
(the buffer's), and its place is a local, so `from` rejects it both ways.

- **std's non-static allocators follow VERDICTS-79 Q1** (ruling of
  2026-12-05: the tickets decide what `ctx` holds, the doors decide who builds
  the table). The state lives in a slot of `std/heap/registry.yo`, and `ctx`
  is the slot's ticket. Each kind implements `AllocOps` on a fieldless type of
  its own, whose `state : *Self` is the ticket word and is never dereferenced,
  and its `.allocator()` is `Allocator.from_raw(<the ticket as *Kind>)`. A
  stale value, and a drop or `reset` with a block live, panic. An address in
  `ctx` is out for std: VERDICTS-79 measured undefined behaviour from safe code
  with it (a state that dies under a live value, a moved state splitting its
  count). A stateless kind (`CAllocator`, `PageAllocator`) uses the safe
  `from` on a module-level state with a `Sync` impl.
- **A user's allocator in a pragma file** keeps `ALLOCATOR_PLACEMENT.md`
  §11.1's contract: the state outlives every block and every copy of the
  value, it does not move, and its `Drop` panics with a block live.

**Rejected: an origin parameter on `Allocator` alone** (`fba.allocator()`
typed `Allocator(self)`). It would catch a value that outlives its state,
which the contract only documents. It would not catch a block that does: the
prefix erases the origin, so `Drop` stays the backstop. It also ends
`Allocator`'s unconditional `Send`, and gives every wrapper that holds a
backing allocator an origin parameter. It is additive later (an origin is
erased from layout and from type identity, O1), so nothing in A1 has to
prepare for it.

### 8.7 Performance

- **The value and the call site are unchanged**: two words, one load and one
  indirect call.
- **The table is the same struct**, one `static` instance per implementor
  type. It has no type id, no size and no drop slot.
- **An entry is the hand-written entry.** Today's entry casts `ctx` in its
  first line and does the work. The generated entry casts `ctx` and calls
  the impl's method, and both are `static inline` in one translation unit,
  so at `--optimize 1` and above they are one function.
- **What differs.** At `--optimize 0` an entry costs one extra direct call.
  The probe's `ctx.unwrap()` is a null test per call; `from` never stores
  `.None`, so A1 writes the conversion unchecked and confirms it on the
  emitted C. Under `--emit-chunks` the thunk and the method may sit in
  different chunks; the thin LTO that the flag implies joins them (to
  confirm in A1).

### 8.8 Stages, and what v0.2.84 to v0.2.86 must do

| Piece | Stage | Seed | Content |
| --- | --- | --- | --- |
| `AllocOps`, `Allocator.from`, `Allocator.from_raw` | **A1** (v0.2.85), first commit | none: std only, in `std/allocator.yo`, where `Allocator`'s methods already live. *Judgment:* it uses nothing the v0.2.82 seed lacks; A1 confirms with `yo check ./std` under the seed | A1's allocators implement `AllocOps`. The counting allocators of 12 test files and both `docs/*/EXPLICIT_ALLOCATORS.md` move to it. T6's grep gate. `ALLOCATOR_PLACEMENT.md` §11.1's example is rewritten |
| `IoOps`, `Io.from`, `Io.from_raw` | **EX-3** (after AFA-8) | none expected | The executors plan's §15 |
| "A hand-written table needs the pragma" | no stage | | True today: a struct literal with a raw-pointer field needs it. What the two stages change is that nothing else has to write one |

**What the lanes in flight must do.**

- **A1 (v0.2.85)** starts with the trait and the two doors, and adds no
  hand-written `AllocatorVTable` literal to `std/heap`. It decides T7 with
  its first single-threaded allocator. *Done 2026-12-06:* T7 is decided by
  `CAllocator` and `PageAllocator`, stateless kinds through the safe door with
  a `Sync` impl. v0.2.85 ships `std/heap`'s `FixedBufferAllocator`,
  `StackFallbackAllocator`, `FailingAllocator`, `LoggingAllocator`,
  `CAllocator`, `PageAllocator` and `MemoryPool(T)`, every one through the
  doors.
- **A6** (`MemoryPool(T)`) is not an `Allocator` value in §3.10. If it gains
  an `.allocator()`, it uses the doors.
- **C0** (v0.2.87) keeps `GlobalAlloc`'s `state : *Self` receiver, which T2
  copies, and keeps the two traits apart (T8).
- **AFA-3, AFA-4, AFA-5 and E-6a to E-6c: nothing.** `Io` keeps its two
  words, so the frame's `Io io;` slot, `io_offset` and `BoxFuture` are
  untouched.
- **Nobody renames `ctx` or `vtable`, or retypes `ctx : ?*void`.** Codegen
  reads both fields by label (`emit_io_native_definitions`), std reads them
  back from a prefix, `std/sys` calls through them at 62 sites, and
  `Allocator.global()` uses `ctx : .None`.
- **Every table entry keeps `ctx : ?*void` first.** Codegen already refuses
  an `IoVTable` field that does not; the doors rely on the same rule for
  `AllocatorVTable`, and for `submit`, `schedule` and `post` when they
  arrive.

### 8.9 Risks and open questions

| | Risk | Answer |
| --- | --- | --- |
| TR1 | **The safe door covers static states only**, so the allocators people write first (a buffer on the stack) still end in `from_raw` and a contract | Stated in §8.6. The door still removes every hand-written table, and it makes a module-level allocator (§3.1's `PageAllocator`, a counting allocator) safe end to end |
| TR2 | **The thread contract is declared, not proved.** A member writes through a raw `state`, so `Sync` on the type is the author's claim | The same claim `impl(Allocator, Sync())` makes for everyone today. T7 moves it to the type that can answer for it |
| TR3 | **One table per implementor across translation units.** `Allocator.same` compares the `vtable` word; under `--emit-chunks` a table must not be emitted once per chunk | A1 adds a chunked cli-case: two calls of `from` for one `T` in two modules give `same == true` |
| TR4 | **The table cannot be factored into a comptime function** until the filed codegen issue is fixed (§8.4) | Build it in `from`'s body. `from_raw` shares it through a private generic function |
| TR5 | **A seed older than the forms §8.4 uses** would fail `yo check ./std` | A1's first gate |

**Decided 2026-12-02: the maintainer adopted every recommendation below.**

1. **T4: the origin is checked at `from` and the value carries none.** This
   replaces "the value carries the origin of `&impl`". *Recommendation:*
   confirm. The cost is TR1.
2. **T7: a `Sync` bound on `Allocator.from`.** *Recommendation:* yes. Without
   it the safe door hands out a `Send + Sync` value over a state that never
   claimed either.
3. **The names** `AllocOps`, `IoOps`, `from`, `from_raw`. *Recommendation:*
   keep them. `Alloc` would read as `GlobalAlloc`'s twin and invite
   implementing the wrong one.
4. **A second safe source of `static`: `Box.leak(b) -> &(T, static)`**, for a
   state made at run time (one executor state per worker). It is not in the
   prelude. *Recommendation:* add it with the first implementor that needs
   it, which is EX-3, not A1. `yo test --allocator debug` must then treat a
   leaked state as reachable, as it treats what a module-level global holds.
5. **An origin parameter on `Allocator` for stack states** (§8.6,
   "Rejected"). *Recommendation:* no. Revisit only if A1's stale-state
   decision asks for it.
