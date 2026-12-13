# VERDICTS-79 — A1 of ZIG_STYLE_ALLOCATORS: Q1 the state is a ticket in an immortal slot table (live count + generation in `ctx`), over a borrowed `&mut [u8]`; Q2 `ArenaAllocator` and `Bump`; Q3 one module per allocator, `FixedBufferAllocator` first; Q4 after v0.2.80 (Fable 5.2, 2026-11-24)

Status: the verdict as delivered. Fact base: `origin/develop` `34359627e` (the six files of the brief, `std/arena.yo` at `82671f612`, `std/sys/mmap.yo`, the per-platform `__yo_sync_mmap`). Probes ran on the develop binary of `Yo-wt/v0280-borrow-mark-base` (`261411ced`, tree std, `yo 0.2.79`); sources are in `v79-probes/` (`a1`, `b1`–`b7`: the handle's borrow rules; `t2/`: a §11.1-style user allocator from a safe file; `proto/`: a working reduced `FixedBufferAllocator`). Nothing in a repository was edited.

## Q1. The soundness rule: a ticket, not an address. Confidence 0.85

### Measured today

| Program (the caller is a SAFE file in every row) | Result |
| --- | --- |
| §11.1's pattern (`ctx` = the state's address): the state is moved, an `Allocator` made before the move allocates (`t2/main5`) | compiles; the moved state reports `live = 1` with two blocks live: the count is split over two copies, so the `Drop` backstop can pass with blocks live |
| the same pattern: `set(dst : &mut Allocator, c.allocator())` from a callee whose frame owns `c`, then `Box.new(v, alloc : .Some(stale))` (`t2/e6`) | compiles; ASan: **stack-use-after-scope**. `keep.push(c.allocator())` into an `ArrayList(Allocator)` compiles too (`t2/e3`) |
| the same value returned, assigned to an outer local, or wrapped in a returned struct (`t2/main`, `main2`, `e1`, `e4`, `e5`) | rejected by the old raw-pointer flowability gate ("is not flowable"). The gate is partial: the two rows above pass it |
| a handle `struct(buf : &mut [u8], ticket : usize)` with a `Drop` impl: `buf` written or moved after the handle's last textual use (`b1`, `b4`) | E0911. Without the `Drop` impl the write is accepted (`b1nodrop`): the drop at scope end is what keeps the loan |
| the handle returned past `buf`; stored in an outer slot; put in an `Rc`; bound at module level; captured by value by `Thread.spawn` (`b2`, `b6`, `b3`, `b5`, `b7`) | E0912; E0911; E0909; E0909; E0909 |
| the handle moved (`moved := fba`), an `Allocator` made before the move (`proto/ok`, under ASan) | accepted, and it still names the same state |
| `proto/`: stale `Allocator` after the drop, with the slot reused by a new allocator; a container returned past the allocator; `reset` beside a live `Box` | three panics with the messages below, no ASan report |

So the hazards are four, and only the first is the one the brief names:

1. a block outlives the state (the brief's case);
2. an `Allocator` value outlives the state and is allocated through (safe code can do it today);
3. the state moves while an `Allocator` or a block names its address;
4. a block is freed on another thread (`Allocator` is `Send + Sync` unconditionally, and a placed `ArrayList` is `Send`).

A live count in a state that `ctx` points at answers 1 only when 2 and 3 cannot happen, and they can.

### The rule

*"A std/heap allocator's state lives in a slot of a process-wide table. A slot is never released. `Allocator.ctx` is a ticket: the slot's index and the generation the allocator was created at. The slot counts the blocks handed out and not yet freed; the count is exact because every free arrives through the owner prefix. Dropping the allocator, or resetting it, while the count is not zero panics, and a panic terminates the process. Dropping it with a zero count adds one to the generation, so every `Allocator` value and every prefix made for it is stale from then on, and a vtable call through a stale ticket panics before it touches anything but the slot. Every vtable call, `reset` and the drop hold the slot's lock."*

- **How the state knows: both, at no cost in bytes.** The count is in the slot. The generation is in `ctx`, and the owner prefix already stores `ctx`, so each block carries its allocator's generation in the 16 bytes it has today. No per-block stamp is added and the frozen prefix does not change.
- **A free routed to a dead state** cannot occur in a running program that only safe code wrote: the state cannot die with a block live without the process ending first. The check is still made (one compare under the lock the call takes anyway). It turns an `AllowUnsafe` double free or forged prefix into the panic below, and it reads only the slot, which is immortal.
- **`reset` keeps the generation.** It requires a zero count, so no block survives it, and `Allocator` values made before it stay valid, as in Zig.
- **The buffer is borrowed, and that is what makes it sound.** `new(buf : &mut [u8])`; the handle stores the reference. The checker then gives, with no new rule: the buffer cannot be read, written or moved while the handle lives (through its drop); the handle cannot be returned past the buffer, stored in an outer slot, an `Rc` or a global, or sent to a thread. The chain is: blocks die before the handle (dynamic, the count), and the handle dies before the buffer (static, the origin).
- **The unsound form is the inline buffer, not the borrowed one.** §3.2's `StackFallbackAllocator(N)` holds `Array(u8, N)` in a movable value: a move relocates the bytes under live blocks and nothing can observe it. It takes a borrowed buffer as well and loses `N` (Q3).
- **The handle is move-only and freely movable**: it holds a ticket, so `allocator(self : &Self)` replaces §11.1's `&mut Self` receiver and its C6 caveat.
- **No `abandon()`, no `deinit()`.** `Drop` is the end and `consume(fba)` is the early spelling. A process-lifetime allocator is one over a `static` buffer once P12 types it.
- **Locking is not optional and has one form.** The slot spinlock makes hazard 4 defined. So the `thread_safe_allocator()` variant goes, and `ThreadSafeAllocator` leaves A1: no std allocator needs it.
- This is the mechanism `std/arena` had (`82671f612`: a chunked table that never moves, index and generation in `ctx`, a retired slot when generations run out, a spinlock). The maintainer deleted the module, not the mechanism. A1 lands it once as an internal module that every stateful allocator of §3 uses, A3's included.
- `ALLOCATOR_PLACEMENT.md` §11.1 says "a generation table is not proposed". That stands for a user's allocator, whose contract `docs/en-US/MEMORY_SAFETY.md:155` states as unchecked. std's own allocators are called from safe files under v0.2.80's claim, and `t2/e6` shows what the contract costs there.

### Data layout

```yo ignore
// std/heap/registry.yo (internal). HALF = half the bits of usize.
_Slot :: struct(
  lock : atomic_bool,   // spinlock: every vtable call, reset and close
  generation : usize,   // this incarnation; close adds 1; at 2^HALF the slot is retired, never reused
  live : usize,         // blocks handed out and not freed
  live_bytes : usize,   // their raw sizes (prefix included), for the messages and used_bytes
  state : ?*void,       // the kind's record, a global-heap block; .None while vacant
  next : ?*void         // the vacant list
);
// Allocator.ctx = (generation << HALF) | index, index from 1: never null, never dereferenced.
// Table: chunks that double in size and never move or die; the directory has HALF entries.
// fixed-buffer.yo's record: { base : *u8, len : usize, top : usize, last : usize }
FixedBufferAllocator :: struct(buf : &mut [u8], ticket : usize);   // plus Drop, which closes the slot
```

Limits: 2^32 live allocators and generations per slot on a 64-bit target, 65535 and 65536 on wasm32.

### Panic messages

| When | Text |
| --- | --- |
| drop, count ≠ 0 | `FixedBufferAllocator dropped while blocks placed in it are live (live blocks: 2, bytes: 48). Release every block before the allocator is dropped.` |
| `reset`, count ≠ 0 | `FixedBufferAllocator.reset while blocks placed in it are live (live blocks: 2, bytes: 48). Release every block before the reset.` |
| `alloc`, stale ticket | `allocation through a FixedBufferAllocator that was dropped: this Allocator value outlived the allocator it came from` |
| `realloc` / `free`, stale ticket | `realloc routed to a FixedBufferAllocator that was dropped` / `free routed to a FixedBufferAllocator that was dropped` |
| table full (32-bit only in practice) | `std/heap: too many allocators alive at once (limit 65535)` |

The type name is a literal in each kind's vtable functions. All five print `std/assert.yo:39` as their site today (`issues/fixed/2026-10-24-a-std-panic-reports-the-assert-site-not-the-callers.md`); a drop has no caller site in any case.

### Test rows

| # | Row | Form |
| --- | --- | --- |
| 1 | counts: a `Box`, an `ArrayList` buffer, `live_blocks`, `used_bytes`, `capacity` | test |
| 2 | freeing the most recent block reclaims its bytes, another does not; `realloc` grows the top block in place and moves any other | test |
| 3 | exhaustion returns `.None`; an alignment of 64 is honoured over a misaligned buffer start | test |
| 4 | `reset` at zero rewinds; an `Allocator` made before it still allocates | test |
| 5 | the handle moved, then moved back: an `Allocator` made before the move names the same state and the count is whole | test |
| 6 | an `Arc` and an `ArrayList` placed in it are dropped on another thread; N threads allocate and free (TSan leg) | test |
| 7 | a dropped allocator's `Allocator` is not `same` as the next one's, though the slot is reused; 100 alive at once keep their own state; a slot is reused after its allocator drops | test |
| 8 | the buffer written, and moved, after the handle's last textual use: E0911 | `comptime_expect_error` |
| 9 | the handle returned past the buffer (E0912), stored in an outer slot (E0911), in an `Rc`, at module level and captured by `Thread.spawn` (E0909) | `comptime_expect_error` |
| 10 | a container returned out of the function that owns the allocator: the drop panic, rc 134 | cli-case, safe fixture |
| 11 | `reset` beside a live `Box`: the reset panic | cli-case |
| 12 | `t2/e6`'s shape (the `Allocator` leaves through a `&mut` parameter) then `Box.new`: the stale-ticket panic; again with a new allocator in the reused slot, which must not receive the block | cli-case, also under `--sanitize address` |
| 13 | `unwind` through the owner's frame runs the drop check | test + cli-case |
| 14 | an aborted task that owns the buffer and the handle and has sent a placed block out through a channel | cli-case; see below |

Row 14 is the one dependency. The static half assumes the handle's `Drop` runs whenever the buffer's storage goes. `issues/fixed/2026-10-24-an-aborted-task-never-drops-its-by-value-captures.md` (S2, open when this was written; found fixed 2026-12-06, since v0.2.80) was taken as a path where a drop is skipped. I did not probe whether a task-local handle is affected. If row 14 shows a freed frame with a live slot, that issue is S1 for A1 and is fixed before the first PR merges.

Probed 2026-12-06 (that doc's dated note): a registry handle captured by value and a task-local `FixedBufferAllocator` are both dropped at the abort, on a yield and on a pending `accept`; the condition did not occur.

### What would change it

- An `Allocator` type that carries an origin would make hazards 2 and 3 compile errors and the table unnecessary. The brief rules it out, and `Allocator` is escapable by design.
- A measured cost of the lock on a single-threaded bump path that matters: then a thread-affine fast path (owner thread id in the slot), not an unlocked variant.
- The maintainer refusing a process-wide table: the only other sound form is a state block that is never freed and never reused, an unbounded leak per allocator created.

## Q2. Names: `ArenaAllocator` (A3) and `Bump` (A4). Confidence 0.8

- **The rule the names carry:** a type named `…Allocator` has `.allocator()`, yields `Allocator` values for `alloc : .Some(a)`, places counted blocks, and its misuse is a **panic** (Q1's rule). A type without the suffix has no `.allocator()`; it lends `&(T, self)` references and its misuse is a **compile error**.
- **A3 is `ArenaAllocator`**, Zig's name for Zig's shape (chunks from a backing allocator, three reset modes). A model that knows Zig writes it correctly; what differs from Zig is only what misuse does.
- **A4 is `Bump`**, Rust's `bumpalo::Bump`, whose API is the one §4 copies: `Bump.new(backing)`, `bump.alloc(v)`, `bump.reset()`. The plan already puts it in `std/heap/bump`.
- **"Arena" appears in exactly one std name.** `Arena` beside `ArenaAllocator` would differ by a suffix, and the wrong one would often type-check far enough to confuse. In docs A3 is "the arena allocator" and A4 "the bump region"; "real arena" stays in the plans only.
- What would change it: the maintainer wanting the word "arena" for the origin-typed one. Then A3 must give the word up, and no Zig or Rust name is left for it. I would not make that trade.

## Q3. Module and API shape. Confidence 0.8 (0.6 on the wasm line)

- **One module per allocator, short kebab noun, Zig's type name inside**: `std/heap/fixed-buffer.yo` exports `FixedBufferAllocator`; then `stack-fallback`, `failing`, `logging`, `system` (`CAllocator`), `page` (`PageAllocator`), later `arena`, `bump`, `pool`, `tlsf`, `debug`. This matches step C's `std/heap/{system,mimalloc,tlsf,debug}`; `CAllocator` goes in `system.yo`, which step C extends with the global face.
- **No re-exporting `index.yo`.** Step C makes reaching `std/heap/mimalloc` link `vendor/mimalloc`, and `page` is an error on wasm, so an index that re-exports would do both to every importer. `std/heap/index.yo` is created at step C for `GlobalAlloc` only. A1 does not create it.
- **Constructors.** Every backing or child allocator is an explicit argument; nothing defaults to `PageAllocator`.

  ```yo ignore
  { FixedBufferAllocator } :: import("std/heap/fixed-buffer");
  mut(buf) := Array(u8, 4096).fill(u8(0));
  fba := FixedBufferAllocator.new(&mut buf.*);                    // buf : &mut [u8]
  xs := ArrayList(i32).new(alloc : .Some(fba.allocator()));
  ```

  | Type | Surface |
  | --- | --- |
  | `FixedBufferAllocator` | `new(buf : &mut [u8]) -> Self`; `allocator(self : &Self) -> Allocator`; `reset(self : &mut Self)`; `capacity`, `used_bytes`, `live_blocks` |
  | `StackFallbackAllocator` | `new(buf : &mut [u8], fallback : Allocator) -> Self`; not generic in `N`, the buffer is the caller's local |
  | `FailingAllocator`, `LoggingAllocator` | `new(child : Allocator, …)`; a slot each, the child reached through its raw vtable (one prefix, not two) |
  | `CAllocator`, `PageAllocator` | stateless unit types: `CAllocator.allocator()`, `PageAllocator.allocator()` (not a `PAGE_ALLOCATOR` constant; one spelling for every allocator) |

  `&mut [u8]` and not `&mut Array(u8, N)`: one constructor serves an array (`&mut buf.*`), a list's storage and a `Box([u8])`, with no instance per `N`. The elided-origin struct with a `&mut [u8]` field, a `-> Self` constructor and a `Drop` impl checks and runs today (`proto/`). Two facts the prototype met: a `mut` module-level binding cannot be lent (E0916: copy it to a local first), and a pointer does not convert with `usize(p)` (the `memcpy` word copy `std/arena` used still applies).
- **`PageAllocator` gets its own primitive, not `std/sys/mmap`.** New `std/sys/pages.yo`: `page_size()`, `map(len) -> ?*u8`, `unmap(ptr, len)`, each a runtime function that uses the platform's headers: `mmap(MAP_PRIVATE | MAP_ANON)` on POSIX, `VirtualAlloc(MEM_RESERVE | MEM_COMMIT)` / `VirtualFree(MEM_RELEASE)` on Windows. Reasons: `std/sys/mmap.yo` returns errno-encoded pointers and is marked "has to go"; its Windows arm is a file-mapping section; it always fails on wasm; and it mirrors flag values in Yo. That last one looks wrong already: `MAP_ANONYMOUS` is `0x20` for every platform but macOS, and FreeBSD's `MAP_ANON` is `0x1000` (read from the source, not run on FreeBSD; worth an `issues/` doc).
- **wasm: importing `std/heap/page` is a compile error that says why.** Both wasm targets have a libc whose heap owns `sbrk`; a second grower under it is unsound, and one that goes through `sbrk` can never return memory, which is a worse `Allocator.global()`. Zig's `wasm_allocator` exists for freestanding wasm, a target Yo does not have.
- **Two plan sentences to correct:** §3.1's "every block is page-aligned" (the payload is `max(16, align)` bytes past the mapping; ask for `align = page_size()` to get a page-aligned payload at the cost of one page), and alignments above the page size need over-map-and-trim on POSIX and Zig's reserve, release, re-reserve loop on Windows.
- **Order.** (1) `registry.yo` + `fixed-buffer.yo`, rows 1–14, docs in both languages, the pack: library only, no seed gate, and it carries the whole rule. (2) `stack-fallback`, `failing`, `logging`. (3) `system.yo` with the `--allocator fixed` cli-case. (4) `std/sys/pages.yo` + `page.yo`, the only PR that touches codegen's runtime.
- What would change it: a freestanding wasm target (then `page` gets a `memory.grow` arm); the maintainer preferring `import("std/heap")` as the one path (then the mimalloc link rule must key on use, not on reach).

## Q4. Placement: after v0.2.80; PR 1 early in v0.2.81. Confidence 0.85

- **Not in v0.2.80.** A1 is 1.5 to 2.5 weeks and the cut is about a week away. Its first PR alone would fit, but it adds new `AllowUnsafe` std code behind a safe surface (a raw bump allocator, a global table, a spinlock) in the release whose claim is that safe code is sound, while the lane is still closing S1s from the test-7 rehearsal and row 14's dependency is open. v0.2.80 loses nothing by waiting: std ships no arena since 2026-10-24 and that gap is accepted.
- **Risks of v0.2.80:** an S1 in fresh allocator code under the claim; review time taken from the claim's own blockers; a second pass over the new files when `Display` and the implicit-dup removal land.
- **Risks of v0.2.81:** two tree-wide sweeps in the same cycle. They are small for A1 because PR 1 is new files only: land it after the `Display` sweep merges, written in the new spelling from the start. PRs 2–4 follow through v0.2.82. The other risk is that the claim release documents an unchecked allocator contract (`MEMORY_SAFETY.md:155`) with no std allocator that is checked; the claim should scope itself to safe code plus std, which is true without A1.
- What would change it: a v0.2.80 slip of two weeks or more with the S1 queue empty. Then PR 1 may ride, and only PR 1.

## Follow-ups for the coordinator (not part of A1)

1. An `issues/questions/` doc: should `Allocator` leave the raw-pointer flowability gate? It rejects `return fba.allocator()` and accepts the out-parameter and container routes, and with tickets it protects nothing for std.
2. The FreeBSD `MAP_ANONYMOUS` value above.
3. After A1, whether `std/heap/registry` becomes the public way to write a sound user allocator, replacing §11.1's address-as-`ctx` pattern.
4. Plan edits at A1: §3.2 (borrowed buffer, no `N`, no thread-safe variant), §3.8 (leaves A1), §3.1 (the two sentences), §5's A1 list.

---

## Adopted by the coordinator (Claude Opus 5.5), 2026-11-24

Adopted in full, under the maintainer's rule that design questions go to Fable and its recommendations are adopted.

- **Q1:** a ticket in an immortal slot table (`std/heap/registry.yo`); a borrowed buffer.
- **Q2:** `ArenaAllocator` for A3 and `Bump` for A4.
- **Q3:** one kebab module per allocator, no re-exporting index; first PR = `registry.yo` + `fixed-buffer.yo`.
- **Q4:** lands after v0.2.80. PR 1 is written now on a parked branch and merges early in v0.2.81, after the `Display` sweep. The rest goes through v0.2.82.
- The side findings (the partial raw-pointer flowability gate on `Allocator`; FreeBSD `MAP_ANONYMOUS`) are filed in v0.2.80.
- Row 14's dependency (an aborted task skipping a handle's `Drop`) is tracked: it must be fixed or walled before A1 PR 1 merges.
