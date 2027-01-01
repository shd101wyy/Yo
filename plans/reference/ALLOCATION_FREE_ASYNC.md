# Allocation-free async: a future value is cold and movable, a started future is a place that never moves

> **Landed; moved from `backlog/` on 2026-12-22 (backlog cleanup, checked against `origin/develop` `3a4b8df9ab`).** AFA-0 to AFA-9 Generation C are built (the last one, #2608, in v0.2.92). §0, "What is true today", describes the tree before AFA. Adopted and not built: Q4, the deletion of `io.state(&f)` (`JoinHandle.state()` stays). Open: Q-D (b) (`issues/questions/2026-12-03-should-a-scope-end-wait-for-an-unjoined-scoped-task.md`) and Q7 (static task slots, which wait for an embedded target).

**Status: LANDED (every stage is built; the banner above says what is left) — decided 2026-11-25 by VERDICTS-81 (Fable 5.2), adopted in
full by the coordinator on the maintainer's request for the best
allocation-free design with no backward compatibility.
AFA-0 (this plan, a benchmark, the guard rails) lands in v0.2.81–82; code
starts at v0.2.83 and ends around v0.2.87. AFA-1 and AFA-2 landed in v0.2.83 (§5,
"AFA-1, measured" and "AFA-2, measured"). AFA-3 lands in v0.2.84 in two
parts: AFA-3a embeds a static child's frame in its parent's await slot and
walks the frames on abort (`async-chain` 1,436 → 346 instructions per
iteration); AFA-3b keeps a sync-context await's cell on the C stack. AFA-4a carries
E-6a: `Future(T)` means the row `Io`, `io.await(f)` and `io.spawn(f)` take
the receiver as the bundle, and `yo fix --future-io-row` drops the spelled
row. AFA-4b adds the box builtin, `__yo_box_future_new(f)` (one type
parameter; one task block per box, which an await starts in place and a spawn
makes the task), and a per-type `io_offset` in every task header's table.
AFA-4c starts with the `alloc` argument: `io.spawn(f, alloc : .Some(a))`
and `__yo_box_future_new(f, alloc : .Some(a))` place the task block in `a`,
which takes it back on release; an operand that is already a block is a
check-time error (the AFA-4c ruling of 2026-12-03, Q-A). AFA-4d adds the
scoped child: `io.spawn_scoped(f)` returns a `ScopedJoinHandle(T)`, one
pointer to the child's task block (one heap block per child until AFA-6
embeds it, Q-C), bound to the calling frame whatever `f` borrows (Q-B) and
joined on every path out of its block (Q-D (a)); the abort walk drops a
handle the frame holds in a local or a capture, which aborts the child and
lingers until it retires. AFA-5 lands in v0.2.85 in two parts: AFA-5a
rejects two futures at one slot (E0630), an `Impl(Future)` field (E0631)
and a `Dyn` method or function-pointer type returning `Impl(Future)`
(E0632), deletes the `Dyn(Fn)` future-result upcast, and codes the AFA-4c
ruling's D1, D3, D4 and D5 (E0937–E0940); AFA-5b declares `BoxFuture(T)` in
the prelude (`BoxFuture.new(f)`) and rejects an unboxed cycle of the await
graph (E0936, which `yo fix` repairs by boxing the closing await). AFA-6
lands in v0.2.85 in two parts: part A makes the child's task block a field
of the frame that starts it, and part B puts std's `select` and `timeout`
on scoped children and makes `std/http`'s request deadline a call to
`timeout`: a `select` of two no-await operands costs 0 cells, and a
`timeout` costs only the two executor operations AFA-8 owns (§5, "AFA-6,
measured"). The prelude's `spawn` declares `alloc` in v0.2.87, after the
compiler honors a default on an `extern` declaration in v0.2.86 (decided by
the maintainer 2026-12-07). AFA-7 lands in v0.2.86, after E-5: every
`io.async` instance starts in place whatever its row, a bundle row included,
so the cell fallback, `YO_ASYNC_EMBED`, the erased-parameter lowering,
`_future_field_upcast` and E0940 are gone, and a scoped child that starts its
own instance is E0936 like a recursive await (§5, "AFA-7, measured").
AFA-8 is a Generation A/B/C triple. Generation A lands in v0.2.87: the
compiler places an executor operation in a field of the frame that starts it
(`__yo_io_op_new()` in an `io.async` body), the runtime carries the in-place
`sleep`, `park`, `yield` and join wait on every backend beside the cell
entries, and the native table fills either shape by the field's signature.
Generation B lands in v0.2.88 on the v0.2.87 seed: std starts `sleep`,
`park`, `yield_now` and the join wait in place, so a channel round trip, a
`Mutex.lock` iteration, a `yield_now` and a `timeout` cost 0 cells, and the
table's entry `yield` is `yield_now` (GENERATORS G-1's Generation B).
Generation C landed in v0.2.89 (`v0289/afa8c`): the cell entries are gone,
`sleep`/`park`/`yield_now` exist only in the in-place shape, and the waker
token is park-only (§5, "AFA-8, measured", the Generation C column).
AFA-9 was decided on 2026-12-13 by [`VERDICTS-119`](../verdicts/VERDICTS-119-afa9.md): kept, for the count
and not the clock (one 64-byte malloc per std I/O call measured on io_uring and epoll; 178 instructions,
about 1% of a call's time). AFA-9a (the timer node and the park token stop allocating) lands in v0.2.89;
Generation A in v0.2.90, B in v0.2.91, C in v0.2.92 (§5, "AFA-9, measured"). Generation B was built on
2026-12-16 (lane `v0291/afa9-gen-b`, parked for v0.2.91): every std I/O call starts its operation in place, and
the mallocs per call read 0 on io_uring and on epoll, from a task, from `main` and from a plain function (§5,
"AFA-9 Generation B, built"). Generation C was built on 2026-12-18 (lane `v0292/afa9c`, stacked on Generation B, for
v0.2.92): the backend operations' cell entries, the four caller-less entries and the completed-future constructors are
deleted, so an I/O operation exists only in place and no backend makes an operation cell. AFA-9 ends (§5, "AFA-9
Generation C, built").** The fact base is `origin/develop`
`1ce232268`. The probes ran on a develop binary carrying the E0614 rider
(VERDICTS-80), with its own std; their sources and logs are the
`v81-probes/` directory of the verdict (`MEASURED.txt`).

This plan answers one question: how does a Yo future stop being a separately
allocated, reference-counted cell, without `Pin`, without immovable types and
without a rule against borrowing a body local across an `await`? It also
answers the design question
[`issues/retired/2026-11-25-finish-or-retract-the-impl-future-slot-as-the-erased-future.md`](../../issues/retired/2026-11-25-finish-or-retract-the-impl-future-slot-as-the-erased-future.md):
**retract** (B). `Impl(Future(T))` becomes static dispatch at every slot,
and the erased future gets its own type, `BoxFuture(T)`.

Related: [`IO_INTERFACE_AND_STD_RUNTIME`](IO_INTERFACE_AND_STD_RUNTIME.md) (the
executor ABI, §3, and the schedule IO-1a/b/c this plan must not disturb),
[`ASYNC_AWAIT_SITE_FUSION`](ASYNC_AWAIT_SITE_FUSION.md) (landed
fusion), [`REFERENCES_AND_ORIGINS`](../backlog/REFERENCES_AND_ORIGINS.md) (O5, no
self-reference), [`ALLOCATOR_PLACEMENT`](ALLOCATOR_PLACEMENT.md)
(the `alloc` argument's rule), [`NO_LIBC_BY_DEFAULT`](../backlog/NO_LIBC_BY_DEFAULT.md)
(P4, AFA-9's ordering), [`VALUES_BY_DEFAULT`](VALUES_AND_OWNERSHIP.md)
(decision 40).

## 0. What is true today

Every `io.async(...)` block is one C state-machine struct, allocated as a heap
cell when the future is created, with a `__yo_ref_header_t` first. The future
value is a pointer to that cell; creating a future allocates, dropping one
frees or releases it, and `await`, `spawn` and the executor's continuation
slot each hold a reference. Four mechanisms already cut the cost:

- **Per-type pools** recycle the cells, so the steady-state `malloc` count of
  an await chain is zero.
- **Await-site fusion** ([`ASYNC_AWAIT_SITE_FUSION`](ASYNC_AWAIT_SITE_FUSION.md))
  puts std's I/O at 1.00–1.01 of the raw operation.
- **`sync_fut_t`** replaces the state machine of a block with no `await`.
- **The future prefix** (`__YO_FUTURE_PREFIX`: header, state, vtable,
  continuation pair) is on every future, so the executor treats every future
  alike.

A by-value `Impl(Future(T))` parameter is **erased, not monomorphized**:
one state machine serves every argument (`src/types/guards.yo:921`). A struct
field typed `Impl(Future(...))` is the one slot that already erases, through
`_future_field_upcast` (`src/codegen/exprs/other-fn-call.yo`).

### Measured (VERDICTS-81 probes, x86_64 WSL2, 2026-11-25)

| Fact | Result |
| --- | --- |
| `p1`: a body-local `&mut buf` lent to a child future, and a body-local reference live across an await | `check` OK, runs under ASan. Legal today because the frame is a stable heap cell |
| `p2`: 100,000 × (one two-await `mid`, two two-await `leaf`, four no-await blocks), awaited in sequence | **5 mallocs more than N=0** (the per-type pools already remove malloc); **1,412 instructions and ~92 ns per iteration**, about 200 instructions per cold future |
| `m1`: the same shape hand-written in C as the proposed lowering. A model: no abort checks, no drops | **160 instructions, ~8.5 ns per iteration**; the whole task is one 136-byte block (header 40 + `mid` 96, which contains `leaf` 64, which contains `inner` 32) |
| `p7`: `twice(f : Impl(Future(i32, Io)), io)` called with two different futures | one state machine for `twice`: a by-value future parameter is **erased today, not monomorphized** (`src/types/guards.yo:921`) |
| `p8`: who computes a size | the evaluator (`size_of(S)` works as an array length); an unknown size already lowers to C `sizeof` (`src/evaluator/builtins/sizeof.yo`) |
| `p4`: recursive async `fib(15)` | runs; one cell per level |
| `p9`: `impl(My, Future(i32, Io)())` on a user struct, then `io.await(My(...), io)` | E0602 at the await: a future cannot be implemented by hand. The impl itself is accepted silently (filed S3: `issues/fixed/2026-11-25-an-impl-of-future-on-a-user-type-is-accepted-and-does-nothing.md`) |
| census (`git grep`, develop `1ce232268`) | struct fields typed `Impl(Future(...))` in `std/` and `src/`: **0** (`tests/async-await.test.yo` only). `IoFuture` outside `std/sys`: `std/async/index.yo` and `waker.yo`. `unsafe(io.spawn(` in std: 3 (`timeout`, `select` ×2). `io.state(` in std and src: 1, in tests: 8. `io.async(` in std: 191 |

"Allocation-free" is therefore **not** about `malloc` on the await path; the
pools already took that. What remains per cold future is a pool take and
give, a reference count, a vtable call, a continuation registration and a
dispose dispatch. The prize is roughly 9× on chains that complete without
parking (`m1`, a model, not compiler output), one block per task whose size
the C compiler knows, and no cell at all for a task driven from a sync
`main`. Syscall-bound I/O will not move: fusion already put std at 1.00–1.01
of the raw operation.

## 1. The invariant

**A value of future type is always cold: it holds its captures and nothing
else, and it moves by memcpy like any value. Starting it (`io.await`,
`io.spawn`) consumes it into a place that never moves. A started future is
not a value, so nothing can move it.** No `Pin`, no immovable types, no
`?Move` bound, no ban on borrows across an `await`. The mechanism is a
typestate the language already has (consume on use, A1); the verdict's
confidence is 0.85.

**The induction.**

1. *A future value is cold.* `io.await` and `io.spawn` consume it (A1, landed
   2026-10-12; a second use is E0901). `io.state(&f)` of a bound future is
   `Cold` (`p7`).
2. *A cold future points only outward.* Its type `Future(T, p)` names only
   its captures (O5, O8).
3. *Starting consumes into one of four places*, and none moves once started:
   - a **task block** (what `io.spawn` allocates);
   - the **await slot** of a frame that is itself started;
   - the **stack slot of a blocking await** in a sync context, which returns
     only when the future is terminal;
   - a **`BoxFuture` block**.
4. *A borrow of a body local across an `await`* has its origin inside the
   body and never reaches the future's type, so it cannot outlive the frame.
   This is O5's argument unchanged.

**Amended sentences.** Decision 40's HEAP-STORAGE list, which names "a started
state machine" as a heap cell, becomes: *a started state machine keeps its
address from its start to its release; a cold future is an inline value and
is relocated by a move.* O5's "an async state machine is a heap cell that
never relocates" is restated the same way, "heap cell" replaced by "started
place". The one hot, movable future today is `IoFuture` (the operation is
submitted at the call); it stays a heap cell until AFA-8 makes `std/sys`
operations cold like every other future.

**How the invariant handles each case.**

- **`buf` + `io.await(stream.read(&mut buf, io), io)`.** `buf` is a slot of
  the awaiter's frame. The read's cold future captures `&mut buf`, is moved
  into the await slot of the same frame and started there. No cell. Accepted
  exactly as today (`p1`).
- **Recursion.** A frame that would contain itself is an error at the await,
  found on the evaluator's await graph, so `yo check` reports it (§2).
- **`spawn`.** One block: the task header plus the root frame. The compiler
  allocates it at the `io.spawn` site and then calls
  `io.vtable.spawn(io.ctx, block)`.
- **`JoinHandle(T)`.** One pointer to the task header. Move-only, detaches on
  drop. Unchanged.
- **`select` and `timeout`.** Each operand runs as a *scoped child*: a
  task header plus frame embedded in the combinator's own frame, started
  through one builtin, `io.spawn_scoped` (§2). Its handle cannot leave the
  frame, which the second-class rules of VALUES_BY_DEFAULT §3.13 A2 already
  express, and it is joined on every path out of its block. It replaces std's three `unsafe(io.spawn(...))` and `_Scoped`, so
  a borrowing operand becomes safe by construction instead of by convention.
- **`join_all`, `race`.** A run-time number of tasks: `ArrayList(JoinHandle(T))`,
  one block per task. This is the "where possible" limit of the design.
- **The frame's `Io`.** The future's effect row is dropped (E-6 of
  [`ERRORS_AS_VALUES`](ERRORS_AS_VALUES.md), decided 2026-12-02 in
  `issues/fixed/2026-11-28-does-future-keep-an-effect-row.md`), so
  `io.await(f)` has no bundle argument. An embedded frame still stores the
  `Io` it runs under, because the awaiter's receiver can be a decorated `Io`
  that differs from the parent's: one typed assignment from the receiver
  writes the slot when the child starts, and resume passes nothing. AFA-3
  embeds only bodies whose row is exactly `Io`; any other row took the cell
  path until AFA-7, which wrote a bundle into the same slot. `vt.bundle_offset` and `set_effect` went with E-6c (v0.2.86);
  every task header's table keeps a per-type `io_offset` (AFA-4b).
- **Abort and `unwind`.** A child's resume returns pending, ready or aborted,
  and the parent propagates statically. `JoinHandle.abort()` marks the header
  and runs the root's generated abort walk: a switch on the state that drops
  the live locals in place and descends into the live child, down to the
  operation's cancel. No `unwind` is carried into embedded frames: `ctl` and
  `unwind` are deleted at E-5 of [`ERRORS_AS_VALUES`](ERRORS_AS_VALUES.md) (VERDICTS-96 §6, amendment 4). An
  `io.async` body that names a handler type, in its row or in a handler
  literal, keeps today's cell lowering, the fallback AFA-3 already keeps for
  cycles, and AFA-7 deletes that fallback after E-5 (done in v0.2.86).
- **Drop.** Dropping a cold future drops its captures; there is no cell. A
  started child is dropped only through its task.
- **Threads.** A cold future is a plain value, so it is `Send` when its
  captures are. Moving an unstarted task to a pool thread stops needing an
  atomic task kind (IO plan §7's deferred item, prerequisite 2).

## 2. The surface

### `Impl(Future(T))` is static dispatch

`Impl(Future(T))` means one concrete type per slot, like every other
`Impl(Trait)`. A parameter is generic over it (so a by-value future parameter
is monomorphized, which `p7` shows it is not today). A result is the
function's one future. These are rejected, each with a one-line fix:

1. an **unboxed cycle** in the await graph (recursion);
2. **two different futures at one slot** (two `cond` arms, a reassigned local);
3. an **`Impl(Future(...))` struct field**, like any other `Impl` field (zero
   uses in `std/` and `src/`);
4. a **`Dyn` trait method or a function-pointer type whose result is
   `Impl(Future(...))`**.

That closes four open issues by one rule: the `cond`-arms S2 and the list of
async function values (`issues/fixed/2026-10-25-a-list-of-async-function-values-does-not-compile.md`),
plus VERDICTS-80's `j2` and `j3` (the `Box(Dyn(Fn(...)))` future-result pair
filed 2026-11-25).

The codes, assigned in AFA-5: E0936 (an unboxed cycle), E0630 (two futures
at one slot), E0631 (an `Impl(Future)` field), E0632 (a `Dyn` method or
function-pointer type returning `Impl(Future)`); the AFA-4c ruling's D1, D3,
D4 and D5 are E0937–E0940. The texts below are the drafts; the cli goldens
(`tests/cli-cases/check-*` of AFA-5) record the final wording.

```text
error: the future of `fib` awaits itself by value (fib -> fib)
  help: box the recursive call: io.await(BoxFuture.new(fib(n - i32(1), io)))

error: two different futures flow into one `Impl(Future(i32, Io))` slot
  help: a slot holds one future; use BoxFuture(i32) to hold either

error: a struct field cannot be typed `Impl(Future(i32, Io))`
  help: store a BoxFuture(i32), or a JoinHandle(i32) for a running task

error: a `Dyn` method or function-pointer type cannot return `Impl(Future(i32, Io))`
  help: return BoxFuture(i32)
```

The recursion repair is explicit and `yo fix` can write it (Q2).
VERDICTS-80's E0614 (`Dyn(Future(...))` is rejected) stands.

### `BoxFuture(T)`

`BoxFuture(T)` (`BoxFuture(T, p)` when it borrows) is one owning pointer
to a block laid out like a task: header, then frame. It is the erased cold
future. VERDICTS-80's reasoning still holds: the table is in the prefix, so
there is no `Dyn` pair. `io.await(b)` starts it in its block;
`io.spawn(b)` makes that block the task, with no second allocation.

```yo ignore
mut(jobs) := ArrayList(BoxFuture(i32)).new();          // Rust's Vec<Pin<Box<dyn Future<Output = i32>>>>: cold, erased
jobs.push(BoxFuture.new(one(io)));
jobs.push(BoxFuture.new(two(i32(41), io), alloc : .Some(a)));
mut(hs) := ArrayList(JoinHandle(i32)).new();               // the same, already running
hs.push(io.spawn(one(io)));
```

### `io.spawn(..., alloc)` and `io.spawn_scoped`

- `io.spawn(f, alloc : .Some(a))` places the task block, as `Box.new`
  does (ALLOCATOR_PLACEMENT's rule 2). The prelude declares
  `(alloc : Option(Allocator)) ?= .None` on `spawn` and `BoxFuture.new`, and
  the call binds it as any defaulted parameter (v0.2.87, step D-2 of
  [`issues/fixed/2026-12-06-should-a-declaration-give-a-parameter-a-default-value.md`](../../issues/fixed/2026-12-06-should-a-declaration-give-a-parameter-a-default-value.md)).
  The default is the global allocator; the
  per-type pools keep working on task blocks. A sync-context await uses the
  caller's stack. Static slots in Embassy's style come first through the
  `alloc` argument with a `FixedBufferAllocator` or `MemoryPool`; a typed
  `TaskPool(F, N)` needs a way to name an async function's future type and
  waits for an embedded target to ask for it (Q7).
- `io.spawn_scoped(f)` (or `io.spawn_scoped(f, e)`) starts a scoped child in
  the calling frame and returns a `ScopedJoinHandle(T)`. `select` and
  `timeout` stay std functions built on it (Q3). The rules (the AFA-4c
  ruling of 2026-12-03; "holds a handle" means the handle itself, or a value
  reaching one through a field, a capture or a future's captures):
  1. **Where.** It is written directly in an `io.async` body (D4). Until
     AFA-7 the body's row also had to be exactly `Io`, and it could catch no
     unwind (D5, E0940); E-5 deleted `unwind`, and AFA-7 made every body a
     frame and deleted D5.
  2. **Confined.** A value that holds a handle is second-class whatever `f`
     borrows: it is bound with `:=`, lent, moved into `join`'s receiver,
     `io.await`, `io.spawn_scoped`, an `io.async` capture list or a
     combinator's future slot, and never returned, stored, boxed or otherwise
     erased, made a type argument, passed to `io.spawn` or passed by value
     elsewhere (E0909). The places `f` borrows stay frozen while such a
     value is live, as for a bound borrowing future.
  3. **Bound once.** It is never assigned to an existing place, so one child
     per site is live at a time.
  4. **Joined.** On every path out of the block that binds it, other than an
     abort, it has been consumed: `io.await(h.join(io))`, after `h.abort()`
     when the work is unwanted. A path where it would be dropped is an error
     at that exit. Only the abort walk drops a handle; its drop aborts the
     child, and the walk lingers until the child retires.
- `io.state(&f)` on a future always answers `Cold` under this design, so it is
  deleted; `JoinHandle.state()` stays (Q4).

## 3. The lowering

One `io.async` block gets **two C types**: the *value* (its captures; the
evaluator knows the size) and the *frame* (state, locals, one union of its
children's frames; only the C compiler knows the size). The future prefix
moves from every future to every **task**.

```c
struct leaf_frame { int state; captures c; Io io; /* the await's receiver, written at child start */ /* locals live across an await */ };
struct mid_frame  { int state; captures c; Io io; int32_t a;
                    union { struct leaf_frame leaf; __yo_io_future_t* io; void* boxed; } slot; };
struct mid_task   { __YO_FUTURE_PREFIX struct mid_frame root; int32_t result; };   // what spawn allocates
static int leaf_resume(struct leaf_frame* f, __yo_future_header_t* task);          // direct call from mid_resume
```

- **Sizes.** The value of `Impl(Future(T))` is the capture struct, sized
  by the evaluator like a closure, so `size_of`, moves and generic containers
  need nothing new (`p8`). The frame is sized by the C compiler through
  struct nesting; the evaluator never needs it. Codegen needs children
  emitted before parents, and the await graph to be acyclic.
- **Why captures only, not Rust's whole machine.** Rust's future value is the
  full state machine, so moving a large cold future copies all of it. Yo's
  start is already lazy, so the frame can be built in its final place from the
  captures. This is `std::execution`'s sender and operation state.
- **The await-slot union.** A parent frame is its own slots plus the largest
  child, not the sum, because the await slot is a union.
- **Resume protocol.** `resume(frame, task)` returns pending, ready or
  aborted. A parent calls its static child's `resume` directly, which the C
  compiler can inline. Embedded children carry no prefix and no continuation.
- **Wake-up.** An operation's continuation is the task (root resume, header).
  The root re-enters through its state switch with direct calls.
- **Abort walk.** Per frame, a generated switch on the state drops the live
  locals in place and descends into the live child, down to the operation's
  cancel (§1, "Abort and `unwind`").
- **Task header.** The prefix of §4 on the task block only: the executor's
  view of a running task. A `BoxFuture` block is laid out like a task.
- **`--max-frame-size N`** emits `_Static_assert(sizeof(frame) <= N)` under the
  block's `#line`, so the C compiler reports the offender. `BoxFuture.new`
  cuts a chain by hand.
- **ASan.** The test runner builds with ASan, and an embedded child is inside
  a live block. Codegen poisons a finished child's slot under
  `__SANITIZE_ADDRESS__`.
- **Stack frames.** A sync-context await places the frame on the caller's
  stack and drives it to a terminal state.

## 4. The ABI

**IO-1b's interface does not change.** `spawn(ctx, fut : *void)` and
`run_until(ctx, fut : *void)` take a prefix pointer, and under this design
that pointer is a *task header*: the start of a heap block, of a `BoxFuture`
block, of a stack slot, or of a scoped child inside another task's block. The
executor never allocated the task and still does not. `now` is unaffected.
[`IO_INTERFACE_AND_STD_RUNTIME`](IO_INTERFACE_AND_STD_RUNTIME.md) §3 is
restated for task headers when AFA-3 lands.

**The operation entries** (`read`, `sleep`, `park`, … `-> IoFuture`) return a
heap cell. That stays correct through AFA-7. Their final shape starts the
operation in a slot the caller owns,

```yo ignore
read : (fn(ctx : ?*void, op : *IoOp, fd : i32, ...) -> unit)
```

and a fake `Io` then completes `op` inline instead of allocating
`IoFuture.completed(n)`. IO-1b cannot ship that shape: the v0.2.80 seed fills
the native table from `__yo_async_<op>_start`, which return a cell, and no
lowering awaits an in-place operation yet. The later flip (AFA-8) is a
Generation A/B/C triple over a file set that IO-1b keeps small.

**The five guard rails IO-1b and IO-1c must respect:**

1. **No `io.vtable.<op>` call and no `IoFuture` in a signature outside
   `std/sys`** (today: `std/async/index.yo` and `waker.yo` only). The grep
   gate is `scripts/check-io-guard-rails.sh`, run by CI's `tree-hygiene` job.
   Then the in-place flip rewrites `std/sys` and two files.
2. **Std above `std/sys` awaits an operation only as the direct operand of
   `io.await`.** A bound `IoFuture` relies on the operation being submitted
   at the call, which the cold form ends.
3. **The IO plan's §3 says "every task and every separately allocated future
   starts with the prefix", not "every future".** No new runtime code may
   assume an awaited child has a header (an abort registry walking children,
   a waker holding a child).
4. **The executor releases a task only through its header** (the count and
   the dispose dispatch), never `free(fut)`, and never asks for its size. A
   prefix pointer may point inside another block.
5. **`spawn` and `run_until` in a Yo-written `Io` forward `fut` to another
   `Io`'s entry.** They never read, start, retain or free it (rule 4 of the
   IO plan, said about these two entries). **`std/io/sim`'s operation
   decorators do not ship before AFA-8 decides the operation shape.**

**The lingering rule (written into the IO plan's §3 by AFA-8 Generation A).** *An
aborted task's block is released when its last in-flight operation retires.*
Today an operation the backend refuses to cancel lives on as its own cell
(`__yo_async_io_cancel`); in a frame, the block must linger instead. The
header's count already expresses it. Q6 (adopted): the rule is confirmed, and
today's io_uring behaviour for a read into a buffer that lives in the frame of
a task aborted mid-read is investigated now, in its own lane, because it is a
potential S1 independent of this plan. Result (2026-11-25): it was an S1, and
today's runtime now follows the rule for the await chain: a task whose
operation the abort cannot take back synchronously (io_uring, IOCP) reads
`-4` (Aborting) and is released by the operation's completion
(`issues/fixed/2026-11-25-an-aborted-tasks-frame-is-released-while-io-uring-can-still-write-into-it.md`).
Scoped combinator operands outside the await chain were still open
(`issues/fixed/2026-11-25-aborting-a-task-that-awaits-timeout-or-select-returns-its-join-while-the-operands-read-is-in-flight.md`),
and so was a pending `IoFuture` held by a local
(`issues/fixed/2026-11-25-a-pending-io-future-dropped-with-its-task-keeps-writing-into-the-released-buffer.md`).
Both have one cause: an abort does not drop the task's frame, whose locals
are dropped only at its last release
(`issues/fixed/2026-11-25-an-aborted-tasks-locals-are-dropped-when-its-last-handle-is-released.md`).
VERDICTS-83 (2026-11-25) decided the fix, which landed as the first v0.2.81
PR: **the abort walk on today's cells**, compiler-only. (1) Once an aborted task's await slot
has retired, it drops its live locals, newest first, before it wakes its
waiters. (2) A drop that aborts a future which does not retire stops the
walk; the task stays `-4` and continues when that future retires. (3)
Aborting an Aborting future answers "not retired". (4) A join wait added to
an Aborting task cannot be cancelled. (5) A pending `IoFuture` held by a local
is aborted by the walk, like the one in the await slot. Parts 1–3 are this
plan's abort walk (§3) and survive AFA. Part 4 dies with AFA-8's in-place
join wait. Part 5 holds until AFA-8 makes operations cold; the finish and
scope-end path of a named operation stays the caller's obligation until then
(`std/sys/future.yo`).

**Wakers.** A waker holds a task header, never a child frame (guard rail 3).

## 5. Stages and gates

**Why not now.** IO-1a/b/c change the `spawn` and sync-context `await`
lowerings through v0.2.82, the removal of implicit dup/drop (VERDICTS-70)
moves through codegen in the same releases, and the reference checker still
lands several S1 fixes a day in the rules this design leans on. A second
rewrite of the same files in the same releases is the risk; nothing is lost by
waiting, because §4 shows IO-1b closes no door. **Why not later than v0.2.83.**
Decision 3 changes what `Impl(Future)` means, and every release adds code
written against the erased meaning; the question file's option A would be
built and then reverted.

The seed column says which generation the PR needs: A (compiler), B (std on
the new seed), C (deletion once the seed carries it). Seed gating in one
line: AFA-1 to AFA-3 change no prelude or std text. Everything that adds a
name std must spell (`BoxFuture`, `io.spawn_scoped`, `spawn`'s named `alloc`
argument, `IoOp`) lands as a compiler builtin one release before std uses it.

| PR | Release | Seed | Content | Acceptance |
| --- | --- | --- | --- | --- |
| **AFA-0** | v0.2.81–82 | no | This plan. `scripts/bench/async-chain.yo` (`p2`), a `select`/`timeout`/spawn bench, a channel ping-pong. `YO_ASYNC_STATS=1`: frames started as cell / embedded / fused, cells per task. The question file answered B. §4's guard rails in IO-1b | The baseline table below: 1,412 instructions per iteration; 1 cell per cold await, 1 per I/O call, per `select` and per `timeout` (counted) |
| **AFA-1** | v0.2.83 | no | Evaluator: each `io.async` instance is its own concrete type; a by-value `Impl(Future)` parameter is generic; the await graph and its cycles are recorded. No frame change | The async emit-diff changes only in instances of future-taking generics. Printed: share of await sites with a static child in `std/` and `src/`, the cycles, the instance count, `yo.c` size and C-compile RSS |
| **AFA-2** | v0.2.83 | no | Codegen: the future value is the capture struct; the frame cell is allocated at the start | A future made and dropped costs 0 cells. The async suites. `async-chain` no slower |
| **AFA-3** | v0.2.83–84 | no | Embedding: the child frame in the await-slot union for a static, acyclic operand; `resume(frame, task)`; the static abort walk; stack frames for sync-context awaits; ASan poisoning; `--max-frame-size`. A cycle still falls back to a cell, and so does a body whose row is not exactly `Io`, or that names a handler type in a literal: no unwind is ported into embedded frames, and any other row stays a cell until AFA-7 ([`ERRORS_AS_VALUES`](ERRORS_AS_VALUES.md) amendment 4, widened by E-6). The embedded frame's `Io` slot is written from the await's receiver at child start. `YO_ASYNC_EMBED=0` for one release | `async-chain` ≤ 400 instructions per iteration (model 160). 0 cells per await at static sites. Pools off under valgrind: allocations = tasks + a constant. `std-vs-raw` stays 1.00–1.01; `bench-vs-libuv.sh` rows and `io-floors.env` no worse. Then measure fusion off: if within noise, delete fusion |
| **AFA-4** | with AFA-3 | A | `BoxFuture` in the compiler (one type parameter, `BoxFuture(T)`): the builtins, await in the box, `io.spawn` of a box reuses its block; `io.spawn_scoped` and the `alloc` argument of `io.spawn`. It carries E-6a ([`ERRORS_AS_VALUES`](ERRORS_AS_VALUES.md)): `io.await(f)` and `io.spawn(f)` inject the receiver, both spellings accepted. The abort walk aborts each live `io.spawn_scoped` child of the frame, and the block lingers until every one it could not take back retires (VERDICTS-83) | Tests call the `__yo_*` builtins directly; a cli-case. VERDICTS-83's abort reproducers on `io.spawn_scoped` children, io_uring and epoll: `p1` (safe `select(timeout(read_line), ready)`, then the buffer is freed), `p4` (the holder is aborted while `select` joins its aborted loser), `p5` (`timeout(read)`), `q6h` (`select(read)`), each 0 bytes written after the abort is observed |
| **AFA-5** | v0.2.85 (AFA-5a, AFA-5b; E-6b lands above it) | B | The prelude declares `BoxFuture(T)` (E-6 is decided, arity one); `std/` and `src/` hold no cycle to box, the tests' cycles are boxed, and `yo fix` writes the repair for E0936. The compiler rejects: an unboxed cycle, two futures at one slot, an `Impl(Future)` field, a `Dyn` method or function-pointer type returning `Impl(Future)`. That rejection deletes the interim `fix/dyn-fn-future-result` lowering: the `Dyn(Fn)` call wrappers' future-result upcast (`src/codegen/functions/dyn.yo`) and its `Box(Dyn(Fn(...) -> Impl(Future(...))))` test in `tests/async-await.test.yo`. Codes, registry entries (both languages) and `yo explain` text for the AFA-4c ruling's D1, D3, D4 and D5, raised uncoded in AFA-4c/4d; the public spelling of `io.spawn_scoped` and `ScopedJoinHandle` in both doc languages and the pack (with AFA-6) | The four issues move to `issues/fixed/`. cli goldens for the four diagnostics |
| **AFA-6** | with AFA-5 | A, B | Compiler (A): `io.spawn_scoped` places the child's whole task block (header, result, root frame) in a field of the calling frame, one field per site. Rules 2–4 of the AFA-4c ruling make one live child per site structural. The field is not in the await slot's union, because the child runs while the parent awaits other futures. The block's last release hands its bytes back to the frame. An embedded child aborted with a resume still owed reads Aborting until that resume releases it. std (B): `select` and `timeout` on scoped children; `_Scoped` and the three `unsafe(io.spawn(...))` go; `std/http/client`'s deadline is a call to `timeout`; a completed child is joined without a wait. `both` is not a std function, so the combinators are `select` and `timeout` (decided 2026-12-06). Placement stays the call site's named argument (§2), which is the mechanism. Both parts landed in v0.2.85. Not in AFA-6: the prelude's `spawn` declaring `alloc`, step D-2 (v0.2.87) of the decided `issues/fixed/2026-12-06-should-a-declaration-give-a-parameter-a-default-value.md` | Restated at the start (2026-12-05): no cell of the combinator's own. The operand and deadline tasks, the join futures, the combinator's future and the `Rc` go. What remains are executor operations that AFA-8 makes in place: a join wait while an operand is still running, and `timeout`'s timer. Measured: 0 cells per `select` of two no-await operands; 2 per `timeout` (the timer and the aborted deadline's join wait). Instructions per iteration, before → after on the v0.2.85 integration base: `select` 1,545 → 910, `timeout` 3,440 → 1,871 |
| **AFA-7** | v0.2.86, after E-5 of [`ERRORS_AS_VALUES`](ERRORS_AS_VALUES.md) (E-5 deleted `unwind`, so no body catches one; what is left of D5 is E0940, `io.spawn_scoped` in a body whose row is not `Io`) | C | Delete the cell fallback (cycles and handler-naming bodies), the erased-parameter lowering, `_future_field_upcast`, `YO_ASYNC_EMBED`, and the AFA-4c ruling's D5 (E0940: `io.spawn_scoped` in a body whose row is not `Io`) | `check ./src`; the same files |
| **AFA-8** | A v0.2.87, B v0.2.88, C v0.2.89 | A, B, C | In-place operations for the executor entries: `IoOp`, `yield`, `park`, `sleep`, the join wait. The lingering rule. Compiler and runtime (A, v0.2.87): the frame's operation field and `__yo_io_op_place`, the in-place entries on every backend, the native fill by signature, the lingering rule in the IO plan's §3. std (B, v0.2.88, landed with G-1's Generation B): the table's `sleep`, `park` and `yield_now` take `op : *IoOp`; `park`, `yield_now`, `join_wait` and `sleep` start in place; `Park` holds a park token. C (v0.2.89): the cell entries go | Channel ping-pong, `Mutex.lock` and a `yield` loop: 1 cell per operation → 0. Measured on the v0.2.87 compiler: **0** (§5, "AFA-8, measured") |
| **AFA-9a** | v0.2.89 | no | Two per-thread free lists: the timer node (`__yo_timer_arm`) and the park token (`__yo_waker_park_new`) | The malloc column of the benchmark table reads 0 in every mode (a counting `malloc` shim; [`VERDICTS-119`](../verdicts/VERDICTS-119-afa9.md) F7). Before: `timeout` 1, `pingpong` 2, `mutex` 2; built in v0.2.89: 0, 0, 0 (`tests/cli-cases/afa9a-sleep-and-park-recycle-their-nodes` pins a sleep's expiry and a park woken before its wait) |
| **AFA-9 A** | v0.2.90 | no | The in-place body of every backend operation on every runtime, the cell shape kept as its wrapper; the fill's in-place arm; the ring's datagram record; IOCP's pipe-read record, wide path and socket registry | `tests/internal/io-native-runtime.test.yo`: every backend defines `__yo_async_<label>_op`. The async suites on every leg. Built 2026-12-14 (lane `v0290/afa9-gen-a`, parked for v0.2.90): 31 live entries in place on all five runtimes, plus the 19 Linux twins, and a pool for IOCP's pipe-write FIFO ([`issues/fixed/2026-12-14-a-write-to-an-idle-pipe-allocates-its-fifo-on-iocp.md`](../../issues/fixed/2026-12-14-a-write-to-an-idle-pipe-allocates-its-fifo-on-iocp.md)). Measured on the lane's stage 1 (malloc shim, N = 10,000), on io_uring and on epoll: a datagram `send` + `recvfrom` per iteration on a socketpair, both completing inline, 2.00 mallocs per iteration through std's cell entries (unchanged by design) and 0.00 started in place; two tasks ping-ponging over two datagram socketpairs, so that every `recvfrom` parks (io_uring: `RECVMSG` with its datagram record), 4.00 through the cells and 0.00 in place (3 blocks for the whole run on io_uring, the records and the fd bucket, recycled after). macOS, Windows and wasm compile-checked only (cross-emitted C). Notes for B below the measurements ("AFA-9 Generation A, built") |
| **AFA-9 B** | v0.2.91 | A (the seed carries A) | The prelude's 31 operation fields take `op : *IoOp` and its four caller-less fields (`scandir`, `opendir`, `readdir`, `closedir`) are deleted; the 50 `std/sys` sites start their operation in place; `completed` deleted; the seven tests | **Mallocs per std I/O call 1 → 0**, both Linux backends, a task and `main`. `bench-vs-libuv.sh` within noise. `std-vs-raw` no worse. Built 2026-12-16 (lane `v0291/afa9-gen-b`, parked for v0.2.91): 1.00 → 0.00 mallocs per call in all 48 measured rows (8 operations, 3 contexts, 2 backends) and for a parked datagram `recvfrom`; `tests/cli-cases/afa9b-std-io-calls-allocate-nothing` pins it on a TLSF heap. Instructions per one-byte send: 457.6 → 335.5 awaiting `std/sys/tcp` directly, 560.3 → 450.2 through `TcpStream.write` (the ratio std/raw 1.224 → 1.342, because the direct await saved more). Needs a seed that carries Generation A: the v0.2.89 seed stops at the table fill. Measurements below ("AFA-9 Generation B, built") |
| **AFA-9 C** | v0.2.92 | none (stage 1 does not depend on it) | The cell twins, the four caller-less entries and the cell constructors deleted | The emitted C has none of them. Built 2026-12-18 (lane `v0292/afa9c`, stacked on B; stage 1 built by the v0.2.90 seed): the emitted C of the `afa9b` probe has no `__yo_async_<label>_start`, no completed-future constructor and two `__yo_io_cell_new()` calls (`__yo_io_op_new()` and the join wait) on all four targets, down from 33 to 47; `tests/internal/io-native-runtime.test.yo` pins it. Below ("AFA-9 Generation C, built") |

### Benchmark table (filled in per stage)

Each stage appends its measured column; the baseline is AFA-0's. The target
column is the stage's acceptance number.

| Measure | Baseline (VERDICTS-81 probes; AFA-0 re-measures on `async-chain`) | Target | Stage |
| --- | --- | --- | --- |
| instructions per `p2` iteration (`async-chain`, mode `chain`) | **1,416** (AFA-0, `perf stat`; the probe's callgrind figure was 1,412, ~92 ns) | ≤ 400 (model `m1`: 160, ~8.5 ns) | AFA-3 |
| instructions per `select` of two no-await operands (mode `select`) | **1,795** | recorded; AFA-6's acceptance is cells, this is its cost. AFA-6: 1,545 → 910 on the v0.2.85 integration base | AFA-6 |
| instructions per `timeout` of a no-await operand, one-second deadline (mode `timeout`) | **3,677** | recorded; AFA-6's acceptance names this bench. AFA-6: 3,440 → 1,871 on the v0.2.85 integration base (3,468 → 1,869 on develop `d4141d336`) | AFA-6 |
| instructions per `io.spawn` of a no-await task plus its `join` (mode `spawn`) | **147** | recorded; AFA-4 keeps the block count at one | AFA-4 |
| instructions per channel round trip, two tasks and two capacity-1 channels (mode `pingpong`) | **3,935** | recorded; AFA-8's acceptance is cells | AFA-8 |
| cells per cold await at a static site | 1 | 0 | AFA-3 |
| cells per `select` / `timeout` | **7 per `select`** of two no-await operands: 1 `select` future, 2 operand tasks, 2 join futures, 2 join waits. **9 per `timeout`** of a no-await operand: 1 `timeout` future, 1 operand task, 1 deadline task, 2 join futures, its timer future, 2 join waits and the wait on both (an `Rc` besides, which is not a future cell). Counted by a `-D YO_ASYNC_STATS` build of `scripts/bench/async-chain.yo` run with `YO_ASYNC_STATS=1` (AFA-0): 3 state machines + 2 sync futures + 2 I/O-class cells per `select`; 4 + 1 + 4 per `timeout` | 0, restated by AFA-6: none of the combinator's own; the join waits and the timer are AFA-8's. AFA-6: **0 per `select`**, **2 per `timeout`** (its timer, the deadline's join wait) | AFA-6 |
| an unboxed cycle of the await graph (`fib`, `ping`/`pong`) | kept its cell (AFA-3's fallback); printed under `YO_DEBUG_AWAIT_GRAPH=1` | rejected, E0936, with a `yo fix` repair that boxes the closing await | AFA-5 |
| cells per executor operation (`yield`, `park`, `sleep`, join wait, channel ping-pong, `Mutex.lock`) | 1 | 0. AFA-8 Generation B (v0.2.88, on the v0.2.87 compiler): **0** per `yield_now` (was 1), per channel round trip (was 2), per `Mutex.lock` iteration (was 4) and per `timeout` (was 2). In mallocs the same rows read 2 per channel round trip, 2 per `Mutex.lock` iteration and 1 per `timeout` ([`VERDICTS-119`](../verdicts/VERDICTS-119-afa9.md) F7); AFA-9a takes them to 0 | AFA-8 |
| mallocs per std I/O call | **1** (measured 2026-12-13, [`VERDICTS-119`](../verdicts/VERDICTS-119-afa9.md) F1: one 64-byte block per call, on io_uring and on epoll, awaited from a task, from `main` and from a plain function) | 0. AFA-9 B (2026-12-16): **0** in every row, on both backends and in all three contexts | AFA-9 B |
| mallocs per executor operation (`sleep`, a blocked channel send or receive, `Mutex.lock`, `timeout`) | **1** (the same measurement, F7 and F8: a 32-byte timer node per `sleep`; a 64-byte park token per blocked channel operation and per contended lock. The cells row above reads 0 because its counter counts `__yo_io_cell_alloc` only) | 0 | AFA-9a |
| std I/O versus the raw operation (`std-vs-raw`) | 1.00–1.01 | no worse | every stage |

How the instruction rows are measured (AFA-0, 2026-11-27, x86_64 WSL2, `-O2`,
the tree-built compiler of develop `9b350465d` with its `std/`, 100,000 iterations):

```bash
YO=$(which yo) YO_STD=$PWD/std bash scripts/bench-async-chain.sh
```

Each mode runs at N = 0 and at N = 100,000; the figure is the difference
over N. The counter is `perf stat -e instructions:u` (user-space
instructions, a count and not a clock); where perf cannot count the script
uses `valgrind --tool=callgrind` and says so on its first line (callgrind
gives 1,425 for `chain`). One mode alone: `BENCH_MODE=select BENCH_COUNT=100000
./bench`, with the binary from
`yo compile scripts/bench/async-chain.yo --optimize 2 -o bench`.

### AFA-1, measured

AFA-1 (2026-12-01, x86_64 WSL2; base: the v0.2.82 release binary, develop
`a4083b16a`; AFA-1: the tree-built compiler of `v0283/afa-1` with develop
merged). A function that takes `Impl(Future(T))` by value is now
specialized per future type, as one taking `Impl(Fn(...))` is per closure
(`is_function_type_generic`, `src/types/guards.yo`; the soft specialization
trigger in `src/evaluator/calls/function.yo`); a resolved future (`IoFuture`)
stays concrete. The evaluator records the await graph
(`src/evaluator/async/await-analysis.yo`): each `io.async` call is an instance,
keyed by its position, its capture struct and its output, and each `io.await`
in its body an edge to the instance its operand resolves to, or, for a call
made while the callee's body is still being evaluated (a recursion), to the
callee's instance. `YO_DEBUG_AWAIT_GRAPH=1` prints the counts and the cycles
when the command ends (`tests/cli-cases/await-graph-line-under-the-env-var`).

| Measure | Base | AFA-1 |
| --- | --- | --- |
| `yo.c` (`compile src/main.yo --emit-c` of develop `a4083b16a`) | 145,735,387 bytes | byte-identical: `src/` and `std/` have no by-value future parameter outside a generic function |
| C-compile max RSS of that `yo.c` (`clang -O2 -c`) | 1,916,004 KB | 1,929,260 KB (the same file; run-to-run noise) |
| async emit-diff (9 async test files, 11 batches) | | 9 batches byte-identical; the 2 that differ change only in specializations of future-taking functions (`_take`, `_twice`, `test_unwind`) |
| `async-chain` instructions per iteration, `chain` / `select` / `timeout` / `spawn` / `pingpong` | 1,447 / 1,923 / 3,836 / 214 / 3,402 | the same; totals over 100,000 iterations differ by under 100 instructions, and the cells per iteration are unchanged |
| `io.async` instances, `check ./src` / `check ./std` | | 265 / 207 |
| await sites in task bodies with a static child, `check ./src` | | 315 of 453 (69.5 %); 93 I/O operations, 45 other |
| the same, `check ./std` | | 107 of 254 (42.1 %); 125 I/O operations, 22 other |
| await sites outside a task with a static child, `src` / `std` | | 134 of 177 (75.7 %) / 0 of 5 |
| cycles in the await graph, `src` and `std` | | 0 (the fixture's `fib` and `ping`/`pong` are found) |

The rule that a borrowing future may be moved only into a combinator's slot
(`_param_accepts_second_class`, `src/evaluator/calls/helper.yo`) still asks
for a `generic(...)` binder: a function whose only generic parameter is a
future does not accept a borrowing future (`_a4_plus` in
`tests/async/combinators.test.yo`), although its body is now checked per
specialization. Widening it changes which programs type-check, so AFA-1
leaves it as it was.

### AFA-2, measured

AFA-2 (2026-12-02, x86_64 WSL2; base: the v0.2.82 release binary; AFA-2: the
tree-built compiler of `v0283/afa-2` with develop `982aac490` merged; both
compile the same tree with its `std/`). An `io.async` instance's future value
is now `struct <block>_fut_t_struct { <capture> __capture; <T> __yo_lent_<x>…; }`
(`FutureValueInfo`, `src/codegen/utils/index.yo`), and its cell
(`<block>_state_t` or `<block>_sync_fut_t`) is made by
`__yo_new_<block>(<block>_fut_t)` where the future starts: an `io.await` in or
out of a task, `io.spawn`, and every slot that erases its future (a struct
field, an assignment or a `return` into an `Impl(Future)` place, an erased
parameter, a `fn` value's thunk, a `Dyn(Fn)` or `Dyn` method wrapper, a
closure call whose caller sees an erased result). A future dropped cold drops
its captures. Function-pointer types keep the erased result until AFA-5
rejects them.

| Measure | Base | AFA-2 |
| --- | --- | --- |
| cells for two futures made and dropped plus two awaited (`tests/cli-cases/a-future-dropped-cold-costs-no-cell`) | 2 state machines + 2 sync futures, 2.50 cells per task | **1 + 1**, 1.50 cells per task: the two dropped cold cost none |
| a mixed program (spawn, `select`, a stored future; `tmp/` probe) | 8 state machines | 7, the same output |
| `yo.c` (`compile src/main.yo --emit-c`) | 147,035,669 bytes | 147,109,470 (+0.05 %; 161 future values) |
| C-compile max RSS of that `yo.c` (`clang -O2 -c`) | 1,943,960 KB | 1,945,004 KB |
| `async-chain` instructions per iteration, `chain` / `select` / `timeout` / `spawn` / `pingpong`, clang 21 (the C compiler of AFA-0's figures) | 1,447 / 1,923 / 3,835 / 214 / 3,402 | **1,436** / 1,939 / 3,821 / 211 / 3,402 |
| the same, gcc 15.2 | 1,180 / 1,439 / 2,964 / 179 / 2,552 | 1,210 / 1,446 / 2,972 / 188 / 2,539 |
| cells per iteration, every mode | 7 / 5 / 5 / 1 / 4 starts | unchanged: every bench future is awaited, and its first await makes the same cell |

The bench's futures all start, so AFA-2 cannot remove their cells; it moves
the allocation from `io.async` into the constructor the start calls. Under
clang the moved copy costs nothing measurable (`chain` is 0.8 % lower);
under gcc 15.2 `chain` is 2.5 % higher and `spawn` 5 % (not profiled
further).
AFA-3 replaces both paths at static sites (the child's frame is built in the
parent's await slot), so the gcc figure is not chased here. The compiler built
by AFA-2's compiler (stage 2, its own async code on the new lowering) checks
`./src` and passes `tests/async/combinators.test.yo`.

### AFA-5, built

AFA-5 (2026-12-06, x86_64 WSL2; base: the batch-1 union `integ/v0285-b1`
`ea751b0da`; the tree-built compiler of `v0285/afa5-b`, seed v0.2.84, both
parts on one stack). AFA-5a makes `Impl(Future(T))` one future per slot:
two futures at one slot (E0630), an `Impl(Future)` field (E0631) and a `Dyn`
method or a function-pointer type returning `Impl(Future)` (E0632) are
check-time errors, the `Dyn(Fn)` future-result upcast is deleted, and the
AFA-4c ruling's D1, D3, D4 and D5 are E0937–E0940. AFA-5b declares
`BoxFuture(T)` in the prelude, rejects an unboxed cycle of the await graph
(E0936, with a `yo fix` repair that boxes the closing await), and documents
`io.spawn_scoped` in both languages and the pack. `std/` and `src` needed no
box: neither holds a cycle (`cycles=0` for both). The cli-case
`dyn-vtables-registering-futures-are-each-defined-once` is retired here: its
program is E0632's shape. In the shape E0632 allows the walk it pinned still
grows the type table, but its resize windows are the old shape's; a follow-up
measures them and brings the case back.

| Measure | Result |
| --- | --- |
| `io.async` instances, `check ./src` / `check ./std` | 270 / 204 |
| await sites in task bodies with a static child, `check ./src` | 342 of 479 |
| the same, `check ./std` | 107 of 252 |
| await sites outside a task with a static child, `check ./src` / `check ./std` | 147 of 198 / 0 of 5 |
| cycles in the await graph, `src` and `std` | 0 (an unboxed one is E0936 since AFA-5b) |
| the tests' cycles | boxed where the fixture is about the cycle's shape (`tests/async/fusion.test.yo`, the fusion and await-graph cli-cases); the cycle cli-cases record E0936 and its repair |

### AFA-6, measured

AFA-6 (2026-12-05, x86_64 WSL2, clang 21, `callgrind`, because `perf` cannot
count on this box). Base: the tree-built compiler of develop `d4141d336`
with its `std/`. AFA-6: the tree-built compiler of `v85/afa-6a` with the
`std/` of `v85/afa-6b`. Each column builds the bench with its own compiler
and `std/`.

| Measure | Base | std only (base compiler) | AFA-6 |
| --- | --- | --- | --- |
| `select` instructions per iteration | 1,575 | 962 | **908** |
| `select` cells per iteration | 4: 2 sync (the operand tasks) + 2 I/O (the join waits) | 2 sync | **0** |
| `timeout` instructions per iteration | 3,468 | 1,915 | **1,869** |
| `timeout` cells per iteration | 6: 1 state machine (the deadline task) + 1 sync (the operand task) + 4 I/O (the timer, the wait on both, two join waits) | 1 + 1 + 2 I/O | **2 I/O**: the timer, and the join wait of the aborted deadline |
| `chain` / `spawn` / `pingpong` | 284 / 212 / 3,112 | | 284 / 211 / 3,112 |

Re-measured on the v0.2.85 integration base (`integ/v0285-b3`, 2026-12-07),
which carries part A's compiler, E-6b's one-argument future spellings and the
cold-future-cell fix. One compiler for both columns, the stage 1 of that base's
`src/`; the base column compiles the bench with that base's `std/`, the AFA-6
column with part B's `std/`. Same script, same box. (On the batch-1 union,
2026-12-06: `select` 1,575 → 908, `timeout` 3,458 → 1,869, the same cells.)

| Measure | Base: its `std/` | AFA-6: part B's `std/` |
| --- | --- | --- |
| `select` instructions per iteration | 1,545 | **910** |
| `select` cells per iteration | 4: 2 sync (the operand tasks) + 2 I/O (the join waits) | **0** |
| `timeout` instructions per iteration | 3,440 | **1,871** |
| `timeout` cells per iteration | 6: 1 state machine (the deadline task) + 1 sync (the operand task) + 4 I/O (the timer, the wait on both, two join waits) | **2 I/O**: the timer, and the join wait of the aborted deadline |
| `chain` / `spawn` / `pingpong` | 284 / 211 / 3,052 | 284 / 212 / 3,052 |

On this base the compiler already embeds a scoped child's block. What part B
removes is what `unsafe(io.spawn(...))` still took for each operand, a pooled
block, and the join waits of operands that have completed. The cell counts
are those of 2026-12-05's last column.

The numbers break down as follows:

- **Base.** AFA-3 already embeds the join futures in the combinator's await slot. AFA-3b keeps the combinator's own cell on `main`'s C stack. Neither shows in the base column.
- **std only.** The operands are scoped children, still one pooled block each. `std/async`'s `ScopedJoinHandle.join` skips the park when the child has completed: an aborted child may still read Aborting, so it waits. `timeout` skips the wait on both operands when its operand completed as it started. The `Rc` goes, because the deadline captures the millisecond count by value.
- **AFA-6.** It adds the embedding. A site's field is
  `_Alignas(cell) unsigned char __yo_scoped_<id>[__YO_SCOPED_SLOT_SPAN(_Alignof(cell)) + sizeof(cell)]`.
  `__yo_scoped_slot_place` writes the extent and the owner prefix in front of the cell, as `__yo_rc_alloc_in` does. `<cell>_init` builds the cell there, and `__YO_RC_TAG` sends the last release to `__yo_scoped_slot_vtable`. Its free empties the slot (count 0, poisoned under ASan) and gives nothing back. The join's end, `__yo_scoped_join_release`, checks that the handle's reference is the last, then runs the dispose directly. Each parent `_frame_release` checks its slots are empty.
- **The remaining cells.** Both are executor operations, so AFA-8's in-place operations and join wait take them to 0. `state()` reads an Aborting child as Aborted, so the join cannot tell an abort that has retired from one that lingers, and the aborted deadline's join waits.

One rule is new for an embedded child. Its abort hook answers "not retired" (state -4) when a resume is still owed: the child was queued, or it waits for a cell future that will wake it. Before this rule, its join resumed, and a walk that dropped its handle continued, while that resume could still touch the child's bytes in the frame. Two runs show the rule is load-bearing. With the rule removed from the emitted C, `tests/async/scoped-child.test.yo`'s "owed a resume" cases trip the runtime checks: "still referenced after its join", and "still referenced when the frame it is embedded in is released".

Two operands start as their own block:

- **A recursive instance.** Its frame would contain itself (`_frame_reaches` follows await children and scoped slots alike). Since AFA-7 this is E0936: the await graph records an `io.spawn_scoped` as an edge, and the recursion is boxed.
- **An operand that is already a block.** An erased future or an `IoFuture`.

`YO_ASYNC_EMBED=0` turned the embedding off along with AFA-3's until AFA-7 deleted the switch.

### AFA-7, measured

AFA-7 was measured on 2026-12-08 (x86_64 WSL2, clang, `perf stat -e instructions:u`). The base column is the stage 1 of `v0286/e5b` (`36eedeca1`) on its own tree; the AFA-7 column is the stage 1 of `v0286/afa7` on its own tree.

The probe is a body whose parameter is the bundle `TellCtx :: struct(io : Io, k : i32)`. It is awaited twice in an `Io` body and once from `main`, and each await yields twice. The probe runs with `YO_ASYNC_STATS`.

| Measure | Base | AFA-7 |
| --- | --- | --- |
| state-machine cells | 3 (each bundle-rowed await) | **0** |
| embedded starts | 0 | **2** (both awaits in the `Io` body start the child in the parent's frame) |
| cell starts | 4 | **2** (the two awaits of `main`, on its C stack) |
| cells per task | 4.50 | **3.00** (the 6 I/O cells are the yields) |
| `check ./src` instructions:u | 6,472,242,594,932 | **6,446,958,242,473** (−0.39%) |
| `check ./src` max RSS | 2,693,828 KB | **2,678,752 KB** |
| `async-chain` instructions per iteration (chain / select / timeout / spawn / pingpong) | 220 / 816 / 1,818 / 197 / 2,931 | 220 / 816 / 1,818 / 197 / 2,931 |

The bench's bodies all take `Io`, which AFA-3 already embedded, so its numbers do not move. The cost AFA-7 removes is that of every other row. Since E-5, a bundle is plain copyable data (A6). The frame's parameter slot takes it in one store: a typed assignment when the await's bundle has the slot's C type, and a `memcpy` of the slot's size when the bundle is an anonymous record literal of the same layout. With every instance embedded, `FrameInfo.embeddable`, `frame_row_is_io`, `YO_ASYNC_EMBED`, the erased parameter's start-at-the-call lowering and `_future_field_upcast` have no case left, and they are deleted.

A recursion that the codegen's `_frame_reaches` used to catch is now caught at check time: E0936 rejects it. The await graph records an `io.spawn_scoped` as an edge, so a scoped child that starts itself is boxed (`io.spawn_scoped(BoxFuture.new(...))`), and E0940 is retired. It also follows a local bound from a call (`f := fib(n - i32(1), io); io.await(f)`), which used to pass `check` and fail in the C compiler (`issues/fixed/2026-12-08-a-recursive-await-through-a-local-passes-check-and-emits-c-that-does-not-compile.md`).

The codegen keeps `_frame_reaches` and turns a hit into a `codegen_fatal`. One case stays open: a local bound to a call of a function whose body is still being evaluated has the erased C type (`issues/fixed/2026-12-08-a-local-bound-to-a-recursive-call-has-the-erased-c-type.md`, S2, open). It fails on v0.2.85 the same way.

### AFA-8, measured

AFA-8 was measured on 2026-12-09 (x86_64 WSL2, clang, `perf stat -e instructions:u`, `scripts/bench-async-chain.sh` at 100,000 iterations, which gains the modes `yield` and `mutex`). The base column is the stage 1 of develop `e76065f5b` with its std. Generation A is the stage 1 of `v0287/afa8` with its own std, whose table still has the cell shape. Generation B is the same compiler with the std of `v0287/afa8-genb`.

| Mode | Instructions per iteration: base / A / B | I/O cells per iteration: base → B | Operations in place (B) |
| --- | --- | --- | --- |
| `yield` | 883 / 697 / **610** | 1 → **0** | 1 |
| `pingpong` (a channel round trip) | 2,882 / 2,882 / 2,956 | 2 → **0** | 2 |
| `mutex` (two tasks lock, yield, unlock) | 4,078 / 3,776 / **3,670** | 4 → **0** | 4 |
| `timeout` | 1,820 / 1,823 / **1,686** | 2 → **0** | 2 (its timer, the deadline's join wait) |
| `select` | 817 / 817 / 900 | 0 → 0 | 0 |
| `chain`, `spawn` | 220, 198 unchanged | 0 → 0 | 0 |

Generation A alone moves `yield` and `mutex` because the yield list is intrusive: a pending yield is linked through its own `backend_link` instead of a list node of its own. In Generation B an operation started in place costs about what the pooled cell did (a channel round trip is 2.6% dearer, a `yield` 13% cheaper than in A). `select` is 10% dearer although its path does not change: its step function is inlined differently by clang, and Generation B looks at it before it merges. `check ./src` costs 6,191,431,383,983 → 6,201,081,949,627 instructions (+0.16%) with Generation A, max RSS 2,631,108 → 2,613,824 KB. The ASan and LeakSanitizer builds of the seven modes are clean with both stds. The Generation A compiler builds the Generation B tree's stage 1, which is what the v0.2.88 seed must do.

Generation B was measured again on 2026-12-12 as it landed, on the v0.2.87 compiler (the release, which carries Generation A), with callgrind (`perf` could not count on the box), at 100,000 iterations. The base is develop `bf7cca380`'s std, the after column Generation B's std; the stage 1 of the branch gives the same after column.

| Mode | Instructions per iteration: base → B | I/O cells per iteration: base → B | Operations in place (B) |
| --- | --- | --- | --- |
| `yield` | 713 → **610** (−14.4%) | 1 → **0** | 1 |
| `pingpong` | 2,916 → 3,032 (+4.0%) | 2 → **0** | 2 |
| `mutex` | 3,774 → **3,696** (−2.1%) | 4 → **0** | 4 |
| `timeout` | 1,793 → **1,655** (−7.7%) | 2 → **0** | 2 |
| `select` | 837 → 918 (+9.7%) | 0 → 0 | 0 |
| `chain`, `spawn` | 220, 198 unchanged | 0 → 0 | 0 |

The `select` cost is now explained: the join's frame gains an operation slot, and with the slot's release check clang no longer inlines that frame's `_frame_release` into `select`'s step function. Inlining it by hand in the emitted C gives 865 instructions (`issues/2026-12-12-a-frame-with-an-operation-slot-gets-an-out-of-line-release-and-select-costs-10-percent-more.md`, S3). The `-D YO_ASYNC_STATS` goldens of five cli-cases record the same move: `io_cells` → 0, with `ops_in_place` counting the operations.

How the operation lives in the frame: an `io.async` body that starts an operation has one field for it, `__yo_op` (the extent and owner prefix of an allocator-placed cell, then the `__yo_io_future_t`). `__yo_io_op_place(slot, task)` writes the header with the tag bit and one reference, the awaiter's, and takes one reference to the task, which the operation's last release drops (`__yo_io_op_slot_free`). That is the lingering rule: an aborted task whose operation the backend still holds lingers until the operation retires. A frame's next operation reuses the field, so a field still referenced when it is placed again, or when the frame is released, is a panic. Outside an `io.async` body (a C-stack await of `main`) `__yo_io_op_new()` is a cell of its own. The park token is the park's state: a `Park` holds it, a `Waker` is a handle to it, and the operation waiting on it is linked to it, so a wake that comes before the wait is kept and an aborted wait unlinks. A join wait on one task is linked into the task's waiter list and unlinked when its joiner is aborted, except while the task is Aborting (-4): then the joiner lingers until the task has retired (VERDICTS-83 §3 part 4). A wait on several tasks stays a cell of its own (`__yo_join_wait_new`), because a run-time number of registrations cannot be unlinked from a frame.

Generation C (v0.2.89, `v0289/afa8c`) deleted the cell entries on 2026-12-13: `__yo_async_sleep_start` on every backend, `__yo_async_park_start`, `__yo_async_yield_start`, the dead pre-AFA-8 `__yo_async_yield` value, and the cell park's waker `__yo_waker_new` (named for deletion by `SEED_VERSION_AUTOMATION`'s Generation C note), which leaves the waker token park-only (no `future` field, no `park` flag). `__yo_join_wait_new` builds its own cell (`__yo_io_cell_new` plus `__yo_park_cancel`), so the several-tasks wait keeps its cell under a private name (VERDICTS-119 finding 7); `__yo_io_op_new()` outside an `io.async` body stays a cell, the C-stack path. The native table's fill lost its cell branches: an `IoVTable` field of the cell shape maps to no entry and is an internal compiler error. Measured like the 2026-12-12 re-measure (callgrind, 100,000 iterations; the base column is the stage 1 of develop `cf636d473` with its std, the C column the stage 1 of the branch with its std): deleting dead code moves nothing that runs — the hot paths have been in place since Generation B.

| Mode | Instructions per iteration: base → C | I/O cells per iteration | Mallocs per iteration (VERDICTS-119's counter) |
| --- | --- | --- | --- |
| `yield` | 622 → **622** | 0 → 0 | 0 → 0 |
| `pingpong` | 3,078 → **3,070** (−0.3%) | 0 → 0 | 2 → 2 |
| `mutex` | 3,734 → **3,692** (−1.1%) | 0 → 0 | 2 → 2 |
| `timeout` | 1,661 → **1,661** | 0 → 0 | 1 → 1 |
| `select` | 924 → **924** | 0 → 0 | 0 → 0 |
| `chain`, `spawn` | 220, 198 unchanged | 0 → 0 | 0 → 0 |

The mallocs are AFA-9a's rows, not Generation C's (the in-place `sleep`'s timer node, the park token of a blocked channel operation or a contended `Mutex.lock`), and are unchanged by the deletion; the ASan and LeakSanitizer builds of the seven modes are clean. `check ./src` max RSS by the ratchet's method (the stage-2 binary's `check src/main.yo`, `/usr/bin/time -v`) measured 2,814,736 and 2,814,024 kB on the branch merged with develop `48856db8d` (two weight-1 runs under load, MemAvailable 70,446 MB and 75,065 MB). That is not a Generation C number: it sits on the ratchet regression `v0288/lh2rss` fixes (develop's own `check src/main.yo` on that head), and this lane re-measures once it merges the v0.2.88 release head.


### AFA-9, measured

AFA-9 was measured on 2026-12-13, before any of it was built, by its design lane ([`VERDICTS-119`](../verdicts/VERDICTS-119-afa9.md), facts F1–F17). x86_64 WSL2, clang 21 at `-O2`, callgrind because `perf` cannot count on the box, load 13 to 17 from other lanes. The compiler is a stage 1 of develop `cf636d473` with that tree's `std`; the released v0.2.87 compiler re-measured 18 rows and read the same. Every figure is (value at N) − (value at N = 0) over N = 100,000. The malloc column comes from an `LD_PRELOAD` shim that counts libc's `malloc`, `calloc`, `realloc` and `free`: a default build maps `__yo_malloc` to them, so the shim sees every heap call. The probes, scripts and logs are the design lane's, not in the repository; the verdict cites them by file name.

**Cells and mallocs per operation** (F1, F2; `m1.tsv`, 60 rows, 48 of them the cell shape). A cell-shaped std I/O call costs one I/O cell, which is one `malloc` and one `free` of a 64-byte block (F3), on io_uring and on epoll, however it is awaited. An operation started in place costs none.

| Operation | Awaited from | Cells per operation | Mallocs per operation | Operations in place |
| --- | --- | --- | --- | --- |
| `sys.completed(7)`: a cell born completed, no syscall | a task, `main`, a plain function | 1 | 1 | 0 |
| the same answer from an operation placed in the frame (the shape AFA-9 gives every backend entry) | a task, `main` | 0 | 0 | 1 |
| the same, from a plain function (no frame, so a cell) | a plain function | 1 | 1 | 0 |
| `yield_now` | a task, `main`, a plain function | 0 | 0 | 1 |
| `setsockopt` (one syscall) | all three | 1 | 1 | 0 |
| a socket send and a receive that complete inline (2 operations) | all three | 1 | 1 | 0 |
| a receive that parks, woken by a second task (2 operations) | all three | 1 | 1 | 1 |
| a file write, a file read, `statx`, open and close (2 operations) | all three | 1 | 1 | 0 |

"A task" is inside an `io.async` body started by `io.spawn`, "`main`" inside one awaited from `main`, "a plain function" a function that awaits each operation with no body around it. On a fixed-region heap (`--allocator fixed --heap-size 4M --debug-heap`) 50,000 calls make 50,021 allocations and 50,000 socket round trips 100,021; the in-place shape 23. Peak use does not grow (848 B of 4 MiB), so a sequential call's cell is returned at once (F4).

**Instructions per operation** (F5; `instr.tsv`).

| Operation | Backend | Instructions |
| --- | --- | --- |
| a completed cell (from a task or from `main`; 289.0 from a plain function) | either | 300.0 |
| the same operation in place (from a task or from `main`; 290.0 from a plain function, where it is a cell) | either | 122.2 |
| `yield_now` | io_uring | 686.0 |
| `setsockopt` | io_uring | 533.0 |
| one socket send or receive | either | 590.0 |
| `statx` | io_uring | 538.0 |
| a parked receive, per operation | io_uring / epoll | 1,513.0 / 1,639.0 |
| a file write | epoll | 617.0 |
| a file read / a file write on the ring | io_uring | 1,498.1 / 1,502.1 |
| open or close, per operation | io_uring | 1,363.5 |

The cell is **178 instructions** (300.0 − 122.2): 30 to 33% of the user-space instructions of the cheapest calls.

**Nanoseconds per operation** (F6; `nanos.txt`: median of 9 interleaved runs, the minimum in brackets, pinned to one CPU, load 17; a rough clock on a loaded box).

| Operation | io_uring | epoll |
| --- | --- | --- |
| a completed cell | 53 [28] | 57 [41] |
| the same operation in place | 30 [24] | 34 [25] |
| `setsockopt` | 1,477 [1,383] | 1,478 [1,277] |
| one socket send or receive | 3,491 [2,868] | 3,380 [2,892] |
| `statx` | 3,748 [2,993] | 4,116 [3,887] |
| a file write | 21,513 [19,101] | 2,997 [2,765] |

The cell is **23 ns by the medians** (0.6 to 1.6% of a call's time), 4 and 16 ns by the minimums.

**The benchmark's malloc column** (F7, F8; `chain.tsv`, `chain-sizes.txt`). `scripts/bench/async-chain.yo` at N = 100,000 under the shim, run twice with the same result. The `-D YO_ASYNC_STATS` counter `io_cells` counts `__yo_io_cell_alloc` only, so it reads 0 while `__yo_timer_arm` (a 32-byte `__yo_timer_t` per `sleep`, freed at expiry or cancel) and `__yo_waker_park_new` (a 64-byte park token per `Park.new(io)`, which is one per blocked channel send or receive and per contended `Mutex.lock`) still allocate through `__yo_rc_alloc`.

| Mode | Mallocs per iteration | Operations in place | I/O cells |
| --- | --- | --- | --- |
| `chain` | 0 | 0 | 0 |
| `select` | 0 | 0 | 0 |
| `timeout` | **1** (50,000 blocks of 32 bytes) | 2 | 0 |
| `spawn` | 0 | 0 | 0 |
| `pingpong` | **2** (100,000 blocks of 64 bytes) | 2 | 0 |
| `yield` | 0 | 1 | 0 |
| `mutex` | **2** (99,999 blocks of 64 bytes) | 4 | 0 |

300 in-place sleeps in a task: 0 I/O cells, 300 operations in place, mallocs 7 → 308, on both backends (`sl.txt`).

**The `bench-vs-libuv.sh` baseline** (F9; `bench-vs-libuv.txt`), before AFA-9: 7 rounds, pinned to one CPU, libuv 1.51.0, load 17.21. Ops per second, Yo ring / Yo epoll / libuv: `uecho_1` 210,746 / 205,431 / 171,908; `echo_1` 4,123 / 4,072 / 4,304; `echo_conc` 76,016 / 73,012 / 69,819; `timer` 3,074,085 / 1,111,605 / 1,573,936; `file` 10,795 / 24,547 / 4,736. One op of the echo rows is one send or one receive. No row is expected to move after AFA-9. libuv is in no `pkg-config` on the box, so the script takes it through two variables: the store paths below are that run's `libuv.dev` and `libuv`.

```bash
export LIBUV_CFLAGS="-I<nix-store>/libuv-1.51.0-dev/include"
export LIBUV_LIBS="-L<nix-store>/libuv-1.51.0/lib -Wl,-rpath,<nix-store>/libuv-1.51.0/lib -luv"
nix develop . --command bash -c 'YO=<stage-1> YO_STD=$PWD/std REPS=7 CPU=30 CC=clang bash scripts/bench-vs-libuv.sh'
```

**What Windows adds besides the cell** (F13, read from the source and the emitted C, not measured: no Windows box). On IOCP a parked **pipe** read takes a `__yo_win_pipe_read_t` from `__yo_malloc` for each park (`runtime-io-windows.yo:3319`). Three more allocations sit on the per-call path: `__yo_win_utf8_to_wide` (`:260`) takes a block per path, in `openat`, `statx`, `mkdirat`, `unlinkat`, `renameat`, `symlinkat`, `linkat` and `spawn_cwd`; `__yo_win_fd_mark_socket` (`:1136`) takes a registry node per socket created and per accepted socket, freed at close; `spawn_cwd` builds a command line and an environment block. So on Windows a path-taking call costs 2 mallocs today, and Generation A takes all three (Q9-4 (a)).

### AFA-9 Generation A, built

Built 2026-12-14 on `v0290/afa9-gen-a` (parked for v0.2.90). What it settled, and what it leaves Generation B:

- **A ring datagram operation that cannot get its record fails with `-ENOMEM`.** On io_uring a parked `sendto`/`recvfrom` keeps its `msghdr` in a datagram record that is also its fd tracking node. If the fd's bucket or a record cannot be allocated, the operation fails with `-ENOMEM` and never reaches the ring. A stream operation in the same spot goes on the ring untracked (`__yo_ring_track_fd`). A datagram operation cannot do that: without the record it has nowhere to keep the `msghdr` the kernel reads at completion, and without the link the completion could not return the record. Before the record, the `msghdr` lived in the operation's cell and only the tracking was dropped. Only an allocation failure takes this path; both allocations are made once and recycled (3 blocks for a whole ping-pong run, above).
- **Open for Generation B: a parked IOCP pipe read has no cancel function.** A task aborted while parked on a pipe read keeps its frame alive until data arrives or the write end closes. The parked read holds a reference to the operation, and nothing takes it off `__yo_win_pipe_reads` except the tick's successful retry. With a cell, the cell keeps the frame. In place, the operation is a field of the frame. Under the lingering rule the frame cannot be reused until the read retires, and reusing the slot sooner is the frame-reuse panic. Generation B, which starts the pipe read in place, gives the parked read a `cancel_fn`: unlink it, retire its record, release its reference and complete it `-ECANCELED`. Nothing is in flight in the kernel, since the tick retries with `PeekNamedPipe`, so the cancel is synchronous. Teardown already releases parked reads (`__yo_io_cleanup`, [`issues/fixed/2026-12-14-iocp-overlapped-pool-and-parked-pipe-reads-are-not-released-at-loop-cleanup.md`](../../issues/fixed/2026-12-14-iocp-overlapped-pool-and-parked-pipe-reads-are-not-released-at-loop-cleanup.md)); the abort of a running loop does not.
- **Windows thread-locals are `_Thread_local`.** The per-thread pools this generation added (the path buffers, the pipe-read and pipe-writer free lists) replace a per-call `malloc`. They are only safe if they really are per thread. `__declspec(thread)`, the earlier Windows spelling, is ignored by the MinGW front ends ([`issues/fixed/2026-12-14-windows-gnu-ignores-the-runtimes-declspec-thread-so-its-thread-locals-are-process-globals.md`](../../issues/fixed/2026-12-14-windows-gnu-ignores-the-runtimes-declspec-thread-so-its-thread-locals-are-process-globals.md)).
- **Still allocating on IOCP after B, by design or out of scope:** `spawn_cwd`'s wide strings, command line, environment block and process entry (the verdict's census exempts them), a sleep's IOCP timer entry, and the first `getdents` call on a directory (`VERDICTS-119.iocp-no-call-block`).

### AFA-9 Generation B, built

Built 2026-12-16 on `v0291/afa9-gen-b` (parked for v0.2.91), on the v0.2.90 integration base `ad2f6e172`, which carries Generation A. What changed:

- **The prelude.** The 31 operation fields of `IoVTable` take `op : *IoOp` after `ctx` and return `unit`, the shape `sleep`, `park` and `yield_now` have had since AFA-8. `scandir`, `opendir`, `readdir` and `closedir` are no longer fields (Q9-2 (a)); their runtime functions and the fill's labels go in Generation C. `IoFuture`'s doc comment says what it still is: the view of an operation an await consumes, and the wait on several tasks.
- **`std/sys`.** Each of the 50 operations places an `IoOp` in its frame, calls the entry with it and awaits it: `op := __yo_io_op_new(); e.vtable.*.read(e.ctx, op, …); e.await(__yo_io_op_future(op))`. `completed` is deleted; `complete(op, r)` is what an `Io` that knows its answer at once calls. The guard-rail gate's third rail is now "no `std/sys` function returns an `IoFuture`" (`scripts/check-io-guard-rails.sh`).
- **The seven tests** (VERDICTS-119 F14). An operation is no longer a value, so a test that held a raw table call in a local holds a task instead: `io.spawn(tcp.recv(…))` runs the recv to its first suspension, where it is parked in the task's frame, like the raw call was at the call (`tests/sys/socketpair.test.yo`, `tcp.test.yo`). A JoinHandle of a raw operation still exists outside an `io.async` body, where `__yo_io_op_new()` is a cell (`tests/async/sm-protocol.test.yo`); `completed` became `complete` in `sm-protocol`, and `future-io`'s raw-`IoFuture` test moved there, because making an `IoFuture` now takes the runtime's externs and `future-io` is a safe file; the counting decorator's `openat` completes in place (`io-interface`).
- **IOCP's parked pipe read has a cancel function** (the open item of Generation A, [`issues/fixed/2026-12-16-an-aborted-task-parked-on-an-iocp-pipe-read-keeps-its-frame-until-data-arrives.md`](../../issues/fixed/2026-12-16-an-aborted-task-parked-on-an-iocp-pipe-read-keeps-its-frame-until-data-arrives.md)). Read and compile-checked, not run.
- **The seed.** Stage 1 needs a compiler that carries Generation A: the v0.2.89 seed stops at the table fill with E1301 ("the prelude's IoVTable field `openat` names no operation of the native Io in the in-place shape"). The lane built its stage 1 with a stage 1 of the v0.2.90 integration chain (`75fb98bd8`); CI needs `SEED_VERSION` at v0.2.90 or later.

**Mallocs per operation** (lane `v0291/afa9-gen-b`, 2026-12-16; x86_64 WSL2, clang 21 at `-O2`). VERDICTS-119's probe `m1.yo` and its `LD_PRELOAD` shim, unchanged except that `JoinHandle.await` takes no `io` since JH-B, plus Generation A's datagram ping-pong through std (`m2`). N = 100,000, each figure (value at N − value at N = 0) / N / operations per iteration. Before: the Generation A builder (a stage 1 of `75fb98bd8`) with the base's std; after: the same builder with this std, then this branch's own stage 1, which reads the same.

| Operation | Before: io_uring, epoll (task, `main`, a plain function) | After |
| --- | --- | --- |
| `setsockopt` | 1.00 | **0.00** |
| a socket send and a receive that complete inline | 1.00 | **0.00** |
| a receive that parks, woken by a second task, and that send | 1.00 | **0.00** |
| a file write; a file read | 1.00 | **0.00** |
| `openat` and `close` | 1.00 | **0.00** |
| `statx` | 1.00 | **0.00** |
| a datagram send and a parked `recvfrom` (two tasks ping-ponging, in a task) | 1.00 | **0.00** |
| `yield_now` (in place since AFA-8) | 0.00 | 0.00 |
| an operation placed in a plain function's frame: there is none, so `__yo_io_op_new()` is a cell | 1.00 | 1.00 (by design: no std path does this) |

48 rows before, all 1.00; the same 48 after, all 0.00, and the `ops_in_place` counter moves from 0 to 1 per operation. A std operation awaited from a plain function costs nothing either: the std wrapper is an `io.async` body, whose frame a sync-context await keeps on the C stack (AFA-3), so its `IoOp` lives there. On a TLSF heap the cli-case `tests/cli-cases/afa9b-std-io-calls-allocate-nothing` counts the allocations of 1,200 more iterations of five loops: 2400, 2400, 2400, 6000 and 2400 before (one per operation), 0 after, on io_uring and on epoll.

**Instructions per one-byte send** (`scripts/bench/async-vs-libuv/std-vs-raw.yo`, modes `wr_raw` and `wr_std`, 100,000 sends, callgrind; the same builder, before and after std).

| Mode | io_uring before → after | epoll before → after |
| --- | --- | --- |
| `wr_raw` (`std/sys/tcp.stream_write` awaited directly) | 457.6 → **335.5** | 454.5 → **332.4** |
| `wr_std` (`TcpStream.write`) | 560.3 → **450.2** | 557.3 → **447.2** |
| std / raw | 1.224 → 1.342 | 1.226 → 1.345 |

Both paths lose the cell's malloc and free (about 110 to 122 instructions). `TcpStream.write` is not fused into its caller (its closure's parameter is not a plain name), so its frame is embedded and its `IoOp` is a field of that embedded frame; the direct await places the `IoOp` in the caller's own frame and saves 12 instructions more. The std path is cheaper in absolute terms; the ratio rises because the raw path gained more. The fused site still writes its wrapper's captures and bundle into frame fields ([`issues/2026-12-09-a-fused-await-site-stores-its-wrappers-captures-and-bundle-in-frame-fields-it-reads-before-any-suspension.md`](../../issues/2026-12-09-a-fused-await-site-stores-its-wrappers-captures-and-bundle-in-frame-fields-it-reads-before-any-suspension.md)); Generation B neither applies nor retires that S3, which is a codegen change of its own.

**`bench-vs-libuv.sh`** (7 rounds pinned to CPU 30, libuv 1.51.0, clang; the Generation A builder; before = the base's std, after = this std; two before and three after runs, interleaved, on a shared box at load 16 to 18). Absolute rates moved up to 2.4× between runs as the box's load changed (`uecho_1` on io_uring: 187,590, 199,080, 454,809, 208,774 ops/s), so only the ratio to libuv, measured in the same round, compares. Yo/libuv, io_uring then epoll:

| Workload | before 1 | before 2 | after 1 | after 2 | after 3 |
| --- | --- | --- | --- | --- | --- |
| `uecho_1` | 1.29, 1.18 | 1.19, 1.23 | 1.28, 1.42 | 1.25, 1.35 | 1.17, 1.26 |
| `echo_1` | 0.96, 0.97 | 1.03, 1.05 | 1.01, 1.01 | 1.05, 1.03 | 1.05, 1.03 |
| `echo_conc` | 1.14, 1.09 | 1.11, 1.04 | 1.03, 1.00 | 1.09, 0.90 | 1.13, 1.12 |
| `timer` | 1.91, 0.68 | 1.93, 0.74 | 1.83, 0.62 | 2.06, 0.98 | 1.92, 0.79 |
| `file` | 2.03, 4.82 | 2.07, 4.23 | 2.36, 4.29 | 2.12, 5.30 | 2.12, 4.86 |

Every after ratio lies within the spread of the before runs or above it, except `echo_conc` in two of the three after runs (io_uring 1.03 and 1.09 against 1.11 and 1.14; epoll 1.00 and 0.90 against 1.04 and 1.09); the third after run reads 1.13 and 1.12. Within noise, as VERDICTS-119 expected (no row was predicted to move). The before arm needed `scripts/bench/io-bench.yo` fixed first ([`issues/fixed/2026-12-16-the-io-benchmark-fails-e0917-with-a-std-outside-its-checkout.md`](../../issues/fixed/2026-12-16-the-io-benchmark-fails-e0917-with-a-std-outside-its-checkout.md)).

### AFA-9 Generation C, built

Built 2026-12-18 on `v0292/afa9c` (for v0.2.92), stacked on Generation B (`0fe41d2c5`). What it deleted, on all five runtimes:

- **The 31 cell twins** `__yo_async_<label>_start` (`__yo_async_spawn_start_cwd`): each was the three-line wrapper Generation A left, a `__yo_io_cell_new()` cell with the in-place body run on it. Windows' forward declaration of the `send` twin went with them.
- **The four caller-less entries** (`scandir`, `opendir`, `readdir`, `closedir`; Q9-2 (a), F12): 16 functions (Linux and macOS share one copy, wasm has two arms, Windows its own) and IOCP's `__yo_win_opendir_state_t`. The `int32_t` narrowing of a `DIR*` is gone with them ([`issues/fixed/2026-12-13-four-io-vtable-entries-have-no-caller-and-opendir-narrows-a-dir-pointer-to-int32.md`](../../issues/fixed/2026-12-13-four-io-vtable-entries-have-no-caller-and-opendir-narrows-a-dir-pointer-to-int32.md)).
- **The completed-future constructors** `__yo_io_future_completed` (the native entries) and `__yo_wasm_io_completed` (wasm's caller-less entries).
- **The fill's cell arm**: `native_io_entry_c_name` maps an operation only in the in-place shape, so an `IoVTable` field of the cell shape names no entry and the fill reports it as an internal compiler error. `__yo_io_future_completed` leaves the async-runtime extern list (`is_async_runtime_extern_name`).

What stays a cell: `__yo_io_op_new()` outside an `io.async` body (the C-stack path) and the wait on several tasks (`__yo_join_wait_new`), both `__yo_io_cell_new()` in the core runtime. No backend calls `__yo_io_cell_new` or `__yo_io_cell_alloc`.

`src/` loses 1,044 lines and gains 45 (comments). The seed: stage 1 was built by the v0.2.90 seed, which carries Generation A, against the tree's std, which is Generation B's; stage 1 does not depend on C, as the verdict predicted, because a compiler emits its own runtime.

**The emitted C of one probe** (`tests/cli-cases/afa9b-std-io-calls-allocate-nothing/fixture/main.yo`, `--emit-c`, the tree's std). Before is Generation B's stage 1 (`e5e9cff71`); after is this branch's (`492b31822`). Between the two the C differs only by deleted lines and 12 to 15 changed comment lines.

| Target | Lines before → after | `__yo_async_<label>_start` | completed-future constructor | `__yo_io_cell_new()` calls |
| --- | --- | --- | --- | --- |
| `x86_64-unknown-linux-gnu` | 18,322 → **18,077** | 35 → **0** | 1 → **0** | 33 → **2** |
| `x86_64-apple-darwin` | 16,902 → **16,660** | 35 → **0** | 1 → **0** | 33 → **2** |
| `x86_64-pc-windows-gnu` | 19,123 → **18,788** | 36 → **0** (one is a declaration) | 1 → **0** | 33 → **2** |
| `wasm32-wasip1` | 14,600 → **14,307** | 53 → **0** (both arms) | 10 → **0** | 47 → **2** |

Cross-compiled with `zig cc -c` (zig 0.16), before and after: darwin 0 errors and the same 41 warnings, windows-gnu 0 errors and the same 43 warnings, wasm32-wasip1 the same 12 errors (the pre-existing wasi-libc `signal.h` mismatch). macOS, Windows and wasm are compile-checked only. Nothing that runs changed, so the mallocs stay at Generation B's 0 (the cli-case `afa9b-std-io-calls-allocate-nothing` passes unchanged).

## 6. Rejected

| Option | Verdict |
| --- | --- |
| **(a) Immovable types.** Sound only if every generic move point is checked; it reopens decision 40 with a third kind of value | Every `T` gains an implicit `Move`, and `Option.take`, `replace`, `swap` and every growing container need the opt-out. It needs a result place for every expression form (out-pointer returns, in-place `cond`/`match` arms, nested field init) and a new error family at every move of a `T`. It buys a started future as a first-class value, which only a user-written `poll` or an intrusive list written in Yo would need: `Future` has no methods and cannot be implemented by hand (`p9`), and the runtime is C. Revisit only if the IO plan's §5 experiment ports a backend to Yo, and even there raw pointers under `Pragma.AllowUnsafe` are enough |
| **(b) `Pin`.** Sound only with `unsafe` projection | Contradicts decision 40 and O5; needs a user-callable `poll` that Yo does not have, an `Unpin` auto-trait and projection rules. `Pin` polices moving a value that points into itself; Rust needs it because a future is polled through a reference the user holds. In Yo the only operations on a future are consume (`await`, `spawn`), borrow for `state`, and drop |
| **(c) No borrow into the frame across an `await`.** Sound | Reverses O5's 2026-10-20 correction and makes `p1` an error. It forces `buf` out of the frame and into a `Box`, which adds an allocation. The restriction is true for free where it matters: a cold future has run no code, so nothing points into it |
| **Rust's whole-machine future value** | Moving a large cold future copies all of it. Yo's start is already lazy, so the frame can be built in its final place from the captures (§3) |
| **Erasing every `Impl(Future)` slot** (the question file's option A) | `Impl(Trait)` stays static dispatch everywhere, with no future-only exception to teach. The erased form has its own spelling, `BoxFuture`, so the cost is visible at the use site (explicit over implicit). It would be built and then reverted if AFA changed the meaning later |
| **`Dyn(Future)`** | Rejected by VERDICTS-80 (E0614) and unchanged: the table is in the prefix, so a `Dyn` fat pointer would only duplicate it. `BoxFuture` is the erased form |
| **Leaving the question file's option C** (fields erase, nothing else does) | Leaves four failures open as separate bugs, each fixed or rejected on its own, and keeps the one future-only exception |

## 7. Open questions, and the documentation that changes

Answers are the maintainer's adoption of 2026-11-25.

| | Question | Adopted |
| --- | --- | --- |
| **Q1** | The erased future's name | `BoxFuture(T)` (one type parameter, E-6 decided 2026-12-02; first adopted as `BoxFuture(T, E)`) |
| **Q2** | Unboxed recursion | An error plus a `yo fix` repair; not silent boxing |
| **Q3** | The scoped child | `io.spawn_scoped(f, e)` returning a handle bound to the frame; `select` and `timeout` stay std functions |
| **Q4** | `io.state(&f)` always answers `Cold` | Delete it and keep `JoinHandle.state()` (1 use in `std/` and `src/`, 8 in tests) |
| **Q5** | Is 0 mallocs per syscall-bound operation worth ~90 entries on four backends? | Decided 2026-12-13 by [`VERDICTS-119`](../verdicts/VERDICTS-119-afa9.md). The census is 35 entries (21 that never park, 5 that park on io_uring only, 9 on every backend; 4 with no caller, deleted), 159 functions on five runtimes. Measured: one 64-byte malloc per call today; 178 instructions, 0.6 to 1.6% of a call's time on the box; no `bench-vs-libuv.sh` row expected to move. Adopted for the claim and for EX-3: AFA-9a in v0.2.89, Generation A in v0.2.90, B in v0.2.91, C in v0.2.92 |
| **Q6** | Lingering | The rule of §4 is confirmed, and today's io_uring behaviour on abort is investigated now (a potential S1, its own lane) |
| **Q7** | Static task slots wait for an embedded target (§2) | Agreed |
| **Q-A** | `io.spawn(box, alloc : …)` (the AFA-4c ruling, 2026-12-03) | A check-time error for every operand that is already a block (a box, any other erased future, an `IoFuture`); `__yo_box_future_new` takes the same `alloc` |
| **Q-B** | Is the handle of a non-borrowing future confined? | Always: a `ScopedJoinHandle` is second-class whatever `f` borrows; a task that outlives the frame is `io.spawn` with a `JoinHandle` |
| **Q-C** | One heap block per scoped child until AFA-6 | Agreed; reassigning a handle is an error (rule 3), so AFA-6 embeds as a lowering-only change (done: one field of the frame per site, §5 "AFA-6, measured") |
| **Q-D** | The normal scope end | (a), a static rule: the handle is joined on every path out of its block. (b), a scope end that waits, stays possible as a strict relaxation and is filed as `issues/questions/2026-12-03-should-a-scope-end-wait-for-an-unjoined-scoped-task.md`; (c) is rejected |
| **Q-E** | `io.spawn_scoped` outside an `io.async` body (a sync frame with a blocking join) | Rejected for now (the ruling's D4, conservative); revisited when a user asks |

**Documentation that changes when AFA lands** (not edited by AFA-0; the user
docs describe only the current language): `docs/en-US/ASYNC_AWAIT.md` and its
`zh-CN` twin ("Memory Management" and "`Impl(Future(T))` Dispatch and
Allocation Model"), `docs/*/OWNERSHIP_AND_BORROWING.md`'s `pinning` row,
`pack/context.md`, and `yo explain` text for the four new diagnostics.
Decision 40 and O5 in `VALUES_BY_DEFAULT.md` and `REFERENCES_AND_ORIGINS.md`
take the amended sentence of §1 in AFA-3.
