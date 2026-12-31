# VERDICTS-133 — the raw-pointer flow rule judges `Allocator` and `Io` only for one release, then is deleted (design advisor Fable, 2026-12-23)

**Landed in full, v0.2.94 (UA-B):** the rule is deleted (`flow_rule_judges`, the five gate sites, `require_raw_ptr_arguments_outlive_written_places`, and `is_flowable_expr` with its options, which had no other caller), and `Counting.allocator` takes `state : *Self`.

Status: **Adopted 2026-12-23 by the coordinator, under the maintainer's standing delegation to Fable.** The first half lands with VERDICTS-112 Generation A (v0.2.93): `flow_rule_judges` (`src/types/utils.yo`), the raw iterators that borrow their collection, and the manual text. The deletion of the rule is Generation B's. The registry row is `VERDICTS-133` in `plans/DECISIONS.tsv`. The issues it answers are `issues/fixed/2026-12-23-an-allocator-or-io-stored-through-a-shared-receiver-outlives-its-state.md` (row 2, closed by the deletion) and `issues/fixed/2026-12-23-a-raw-iterator-outlives-or-survives-a-change-of-its-collection.md` (row 7).

The ruling follows as delivered. Branch names and the binary `yo-r3f` are the lane's.

Asked by the coordinator for lane UA-A (`origin/v0292/ua-a-r2`; scratch `origin/v0292/ua-a-flow-a` `bfa6a35804`).
**measured** = I ran it today; **read** = from source; the rest is judgment. Nothing was built.

## Decision

1. **v0.2.93 (UA-A): option A, with `Io` beside `Allocator`.** The rule judges a value that is, or holds in its own
   storage, the prelude's `Allocator` or `Io`. No other type is judged, whatever its layout. These are the two names
   VERDICTS-112 already keeps on rule P's list "for this one release", and they leave together.
2. **A type with a private pointer is its author's.** Whoever wrote `unsafe(...)` to build it answers for its safe API,
   as VERDICTS-112 already says ("what stays the author's duty"). The lane's `View` (`_p : *i32`, no origin) stored
   past its cell is an unsound library, not a compiler hole.
3. **No marker trait and no attribute.** The property "a handle to storage it does not own" already has a spelling:
   a reference field. It gives the handle its owner's origin, and the borrow checker judges every route. A marker
   that switched the flow rule on would hand authors a weaker checker than the one they can already use (rows 3–6).
4. **End state: the rule is deleted, and `Allocator` gets no origin.** Not B, not C. Neither name stays as a
   permanent rule: the list exists only until `from_raw` is the one door (UA-B).

## Why

| # | Fact | Label |
| --- | --- | --- |
| 1 | The rule over-rejects: `io.await(s.read_to_end(out, io))` with `s : &TlsStream` is refused | measured (`yo-r3f`, swept std of `v92-ua-a-r2-trial`) |
| 2 | The rule under-rejects on its own type: `keep := Cell(Allocator)…; keep.set(c.allocator())` past `c`'s block checks clean and is a stack-use-after-scope under ASan. `Cell.set` takes `&self`, and the gate lists only `&mut` places | measured, v0.2.91 |
| 3 | The same for `Io`: `G = .Some(io)` at module level is refused, `G.set(.Some(io))` on a module-level `Cell(Option(Io))` checks clean | measured, v0.2.91 |
| 4 | A block that outlives the state (`make` returns `Box.new(7, alloc : .Some(c.allocator()))`) checks clean: stack-use-after-return. The rule never covered it (VERDICTS-79 hazard 1) | measured, v0.2.91 |
| 5 | The rule reads layout. A handle that keeps the address as `usize` is pushed past its pool and read: check clean, stack-use-after-scope. The same handle with `_p : *Pool` is refused. `std/heap/bump.yo` keeps addresses as numbers for exactly this reason ("so the arena's type carries no raw pointer") | measured, v0.2.91; read |
| 6 | The same handle with `_pool : &Pool` is E0911 on the push **and** on the `Cell.set` route the flow rule misses | measured, v0.2.91 |
| 7 | Option B does not make views sound. With the rule kept for every private pointer: `it := m.iter_raw(); drop(m); it.next()` in a file with no `unsafe(...)` checks clean and is a heap-use-after-free (`HashMapRawIter.next` reads the control bytes). A rehash during the walk checks clean too. The rule judges stores, never invalidation | measured (`yo-r3f`, ASan) |
| 8 | The rule rejects sound programs: `outer = inner` for two static allocators and `return(.Some(b))` of a parameter are pinned as rejections in `tests/allocator-parameter.test.yo` ("over-restrictive") | read |
| 9 | Every std constructor of an `Allocator` is immortal (`global`), static by origin (`from`, E0923), or a ticket that panics when stale (VERDICTS-79). Only `from_raw(p)` can dangle, and rule P puts it inside `unsafe(...)` | read |
| 10 | `ScopedJoinHandle` is second-class by its own rule (AFA-4c), not by this one. Guards (`__MutexUnlocker` and the like) are locals of `with_lock`, never handed out | read |

So the rule is a second, weaker lifetime system: by layout (VERDICTS-112: "never by layout"), with holes on the one
type it is tested on, and blind to drop and invalidation. Origins beat it on every probe. What it still does in
v0.2.93 is keep twelve pinned rejections and two doc sentences true for one more release, which is why A lands now and
the deletion follows.

**Why not C.** An origin on `Allocator` must appear in the type of everything placed with one (`Box`, `Rc`, `String`,
every collection: the block's prefix stores it). That is Rust's `Box<T, A>`, and it reverses VERDICTS-79 ("escapable
by design") and placement by argument. `Option(Allocator)` occurs 32 times in 8 std files (lexical); the real size is
every owning type, not sized further. What C buys is already bought: `Allocator.from` for static state, tickets for
the rest, `Arena` where the borrow checker should hold the values. Reopen in v0.3.x only if a program needs a
non-static allocator whose misuse must be a compile error and a ticket's panic is ruled not enough.

**Third-party arena and pool handles.** They hold `_owner : &Owner` (row 6), or check a generation, or become an
`Allocator` through `from`/`from_raw` and inherit its treatment. The one variant worth a later look is an origin
without the stored word; only if the census below finds handles where 8 bytes matter.

## The author's obligation (manual text)

`docs/en-US/MEMORY_SAFETY.md` and `docs/zh-CN/MEMORY_SAFETY.md`, in the `unsafe(...)` section beside "A type exposes
`*(T)` by what a caller can name"; one line in `pack/context.md`:

> The compiler does not follow a raw pointer, private or not. A module that writes `unsafe(...)` promises that no
> sequence of calls from code without `unsafe(...)` makes its public API read, write or free through a pointer whose
> target is gone. A value that points into storage it does not own therefore holds a reference to its owner (a
> `_owner : &Owner` field gives it the owner's origin), checks a generation on every use, or is built by a function
> that takes the raw pointer, so that the caller's `unsafe(...)` makes the promise.

The same page's sentence "it is not accepted into any place that outlives that binding" is false (row 2). In v0.2.93
it lists the routes that are checked and says a shared-receiver store (`Cell.set`) is not.

## Rows

v0.2.93, accept:

- `io.await(s.read_to_end(out, io))` with `s : &TlsStream` in an `io.async` body, no wrap.
- `return(.Ok(s))` for `Result(TlsStream, E)` with no wrap; `unsafe(.Ok(s))` there is E1002.
- `Read`'s default methods carry no `unsafe(...)`; `yo fix --unsafe-wraps` adds none; the file checks with the seed.
- `keep.push(h)`, `outer = h`, `return(h)` for `JoinHandle(T)` and for a user `Handle(_p : *T)`.
- The positive controls of `allocator-parameter.test.yo` (placement with a local's `Allocator`, same-scope stores).

v0.2.93, reject:

- The twelve `comptime_expect_error` rows of `tests/allocator-parameter.test.yo`, texts unchanged, and one row each
  for a struct field and an `Option` holding an `Allocator`.
- `G = .Some(io)` for a module-level `Option(Io)`; the lane's `io-outlives-its-context` and
  `io-pushed-outlives-its-context`.
- `RefHandle(_pool : &Pool)` pushed into an outer list, and set into an outer `Cell`: E0911. This pins the spelling
  the manual recommends.
- `it := m.iter_raw(); drop(m); it.next()`: E0911, once the raw iterators borrow (below).

End state, accept: `outer = inner` and `return(.Some(b))` for an `Allocator`; `_KEPT = .Some(a)`.
End state, reject: `Allocator.from_raw(addr_of(c))` outside `unsafe(...)` (E1001), `Allocator.from(&local)` (E0923),
an `Allocator` or `Io` literal outside the prelude.

## Evidence before adoption

1. The lane's scratch run, with every newly accepted program listed. Expected: each one names a type other than
   `Allocator` and `Io` with a private pointer, built by a function that contains `unsafe(...)`. A scratch built with
   `Allocator` only is valid for everything but the `Io` rows.
2. A census of std types with a private pointer that are not owners, counted, static or tickets: each safe method
   that reads through the pointer is listed. My lexical pass finds 46 aggregate types; the ones that fail are the
   seven `iter_raw` iterators (row 7).
3. The count of `unsafe(...)` wraps in the swept tree whose only reason is this rule. None may be in a generic body
   or a trait default.

**What overturns it.** A std type, or a pattern the manual teaches, that must be an origin-free handle with safe
methods and cannot take a reference field, an owner, a count or a generation: more than `Allocator` and `Io`. Then
the property needs a language mechanism and I would design one. A newly accepted use-after-free through a library's
own view does not overturn it; that is point 2. If item 3 finds a flow wrap in shared text, or more than about
twenty wraps, delete the rule in v0.2.93 instead of keeping the two names.

## Migration

| Release | Lands |
| --- | --- |
| v0.2.93 (UA-A) | `flow_rule_judges` covers `Allocator` and `Io`; the five gates use it; the three `Read` wraps go; the manual text and the corrected sentence, both languages; the rows above. **The seven `iter_raw` iterators hold a reference to their collection** (11 std call sites, 19 in tests, none in `src/`): this is an S1 on the UA-A tree whichever option is chosen, and the pragma no longer hides it. Two issue docs: row 2 (closes with the deletion, not by widening the gate) and row 7 |
| With UA-B (next release) | The rule is deleted with the by-name list: five gate sites, `require_raw_ptr_arguments_outlive_written_places` and the 15 `_raw_store_*` definitions (about 440 lines of `assignment.yo`), `flow_rule_judges`. `Counting.allocator` takes `state : *Self`, so its callers wrap. The reject rows become the end-state rows. Docs, `ALLOCATOR_PLACEMENT.md` §11.1, a DECISIONS row. `yo fix --unsafe-wraps` removes the emptied wraps |
| Any later v0.2.9x or v0.3.x | The deletion, if UA-B is full: it only accepts more programs, so it breaks nothing after the freeze |

## Risks

- For one release a by-name rule stays, with the holes of rows 2–4. The manual says so.
- A library's unsound view is now silent in its callers. `yo unsafe-report` and RV-1's count name the module; the
  manual names the fix. A lint on the shape (a result with a private pointer and no reference field, built from
  `addr_of` of a parameter) is a v0.3.x candidate, not ruled here.
- Deleting the rule makes the address-as-`ctx` pattern a caller's `unsafe(...)`. That is the honest spelling: the
  compiler never checked two of its three hazards.

## Not verified

- No build: that the landing commit gives exactly these rows is the lane's to show.
- The census is lexical; nested holders and `src/` were not surveyed. Guards, `Waker`, `Park`, `Metadata`,
  `MemoryPool` and `TlsfAlloc` were read from their doc comments only.
- The cost of the `iter_raw` change, and that the native `Io` cannot dangle.
- Row 1 and row 7 ran on the lane's stage 1 (`yo-r3f`), not on a release.
- C's size.
