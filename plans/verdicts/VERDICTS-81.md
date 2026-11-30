# VERDICTS-81 — allocation-free async: a future value is cold and movable, a started future is a place that never moves; no `Pin`, no immovable types; implementation starts at v0.2.83 (Fable 5.2, 2026-11-25)

Status: the verdict as delivered. Fact base: `origin/develop` `1ce232268`, read through `git show`. Probes ran on the binary of `Yo-wt/dyn-future-reject` (develop plus the E0614 rider) with its own std. Sources, logs and the numbers: `v81-probes/` (`MEASURED.txt`). Nothing in a repository was edited.

## Decision

1. **The no-move mechanism is (d), stated as a typestate the language already has.** A value of future type is always *cold*: it holds its captures and nothing else, and it moves by memcpy like any value. Starting it (`io.await`, `io.spawn`) consumes it into a place that never moves. A started future is not a value, so nothing can move it. No `Pin`, no immovable types, no `?Move`, no ban on borrows across an await. Confidence 0.85.
2. **A future becomes a sized value, and its frame embeds its children.** One `io.async` block gets two C types: the *value* (its captures; the evaluator knows the size) and the *frame* (state, locals, one union of its children's frames; only the C compiler knows the size). The future prefix moves from every future to every *task*. Confidence 0.8.
3. **`Impl(Future(T, E))` means static dispatch at every slot, like every other `Impl(Trait)`.** The erased future gets its own explicit type, `BoxFuture(T, E)`. The open question file is answered **B, retract**; no work on its option A should start. VERDICTS-80's E0614 stands. Confidence 0.8 on the retraction, 0.65 on the name.
4. **IO-1b ships its interface unchanged.** A prefix pointer stays right for `spawn` and `run_until`. Five things to avoid are listed in §3. Confidence 0.8.
5. **Decide now, build after VBD.** v0.2.81–82 take only the plan, the benchmark and the guard rails (AFA-0). Code starts at v0.2.83 and ends around v0.2.87. Confidence 0.75.

## Measured

| Fact | Result |
| --- | --- |
| `p1`: a body-local `&mut buf` lent to a child future, and a body-local reference live across an await | `check` OK, runs under ASan. Legal today because the frame is a stable heap cell |
| `p2`: 100,000 × (one two-await `mid`, two two-await `leaf`, four no-await blocks), awaited in sequence | **5 mallocs more than N=0** (the per-type pools already remove malloc); **1,412 instructions and ~92 ns per iteration**, about 200 instructions per cold future |
| `m1`: the same shape hand-written in C as the proposed lowering. A model: no abort checks, no drops | **160 instructions, ~8.5 ns per iteration**; the whole task is one 136-byte block |
| `p7`: `twice(f : Impl(Future(i32, Io)), io)` called with two different futures | one state machine for `twice`: a by-value future parameter is **erased today, not monomorphized** (`src/types/guards.yo:921`) |
| `p8`: who computes a size | the evaluator (`size_of(S)` works as an array length); an unknown size already lowers to C `sizeof` |
| `p4`: recursive async `fib(15)` | runs; one cell per level |
| `p9`: `impl(My, Future(i32, Io)())` on a user struct, then `io.await(My(...), io)` | E0602 at the await: a future cannot be implemented by hand. The impl itself is accepted silently (a side finding, S3, to file) |
| census | struct fields typed `Impl(Future(...))` in `std/` and `src/`: **0**. `IoFuture` outside `std/sys`: two files. `unsafe(io.spawn(` in std: 3 |

So "allocation-free" is not about `malloc` on the await path: the pools already took that. What remains per cold future is a pool take and give, a reference count, a vtable call, a continuation registration and a dispose dispatch. The prize is roughly 9× on chains that complete without parking (`m1`, a model), one block per task whose size the C compiler knows, and no cell at all for a task driven from a sync `main`. Syscall-bound I/O will not move: fusion already put std at 1.00–1.01 of the raw operation.

## 1. The no-move mechanism

| | Sound | Fit with origins and values by default | Cost in the generic system | C lowering | Diagnostics |
| --- | --- | --- | --- | --- | --- |
| (a) immovable types | yes, if every generic move point is checked | reopens decision 40 ("an inline value is relocated by a move") with a third kind of value | every `T` gains an implicit `Move`; `Option.take`, `replace`, `swap` and every growing container need the opt-out | a result place for every expression form: out-pointer returns, in-place `cond`/`match` arms, nested field init | a new error family at every move of a `T` |
| (b) `Pin` | only with `unsafe` projection | contradicts decision 40 and O5; needs a user-callable `poll` that Yo does not have | `Unpin` auto-trait, projection rules | none special | Rust's worst |
| (c) no borrow into the frame across an await | yes | reverses O5's 2026-10-20 correction; `p1` becomes an error | none | frames may move | one clear error, on the pattern users write most |
| **(d) cold value, started place** | yes, by an induction whose premises are landed | restates A1, O5 and decision 40 with "heap cell" replaced by "started place" | none new: `Impl(Future)` stops being an exception and monomorphizes | below | four new errors, each with a one-line fix |

- **(a) rejected.** It buys a started future as a first-class value, which only a user-written `poll` or an intrusive list written in Yo would need. Yo has neither: `Future` has no methods and cannot be implemented by hand (`p9`), and the runtime is C. Revisit only if the IO plan's §5 experiment ports a backend to Yo, and even there raw pointers under `Pragma.AllowUnsafe` are enough.
- **(b) rejected.** `Pin` polices moving a value that points into itself. Rust needs it because a future is polled through a reference the user holds. In Yo the only operations on a future are consume (`await`, `spawn`), borrow for `state`, and drop.
- **(c) rejected.** It forces `buf` out of the frame and into a `Box`, which adds an allocation. It is true for free where it matters: a cold future has run no code, so nothing points into it.
- **(d), the induction.**
  1. *A future value is cold.* `io.await` and `io.spawn` consume (A1, landed 2026-10-12; a second use is E0901). `io.state(&f)` of a bound future is `Cold` (`p7`).
  2. *A cold future points only outward.* Its type `Future(T, E, p)` names only its captures (O5, O8).
  3. *Starting consumes into one of four places:* a task block; the await slot of a frame that is itself started; the stack slot of a blocking await, which returns only when the future is terminal; a `BoxFuture` block. None moves once started.
  4. *A borrow of a body local across an await* has its origin inside the body and never reaches the future's type, so it cannot outlive the frame. This is O5's argument unchanged.
  - Decision 40's sentence becomes: "a started state machine keeps its address from its start to its release; a cold future is an inline value and is relocated by a move".
  - The one hot, movable future today is `IoFuture` (the operation is submitted at the call). It stays a heap cell until AFA-8 makes `std/sys` operations cold like every other future.

**How (d) handles each case.**
- **`buf` + `io.await(stream.read(&mut buf, io), io)`.** `buf` is a slot of the awaiter's frame. The read's cold future captures `&mut buf`, is moved into the await slot of the same frame and started there. No cell. Accepted exactly as today.
- **Recursion.** A frame that would contain itself is a new error at the await, found on the evaluator's await graph (so `yo check` reports it): "the future of `fib` awaits itself by value (fib → fib)". The fix is explicit and `yo fix` can write it: `io.await(BoxFuture.new(fib(n - i32(1), io)), io)`.
- **`spawn`.** One block: the task header plus the root frame. The compiler allocates it at the `io.spawn` site and then calls `io.vtable.spawn(io.ctx, block)`.
- **`JoinHandle(T)`.** One pointer to the task header. Move-only, detaches on drop. Unchanged.
- **`select`, `timeout`, `both`.** Each operand runs as a *scoped child*: a task header plus frame embedded in the combinator's own frame. This needs one builtin (`io.spawn_scoped`, §5 Q3) whose handle cannot leave the frame, which the second-class rules of §3.13 A2 already express. It replaces std's three `unsafe(io.spawn(...))` and `_Scoped`, so a borrowing operand becomes safe by construction instead of by convention.
- **`join_all`, `race`.** A run-time number of tasks: `ArrayList(JoinHandle(T))`, one block per task. This is the "where possible" limit.
- **Effect bundles.** `io.await(f, e)` stores `e` into the frame's bundle slot with a typed assignment. `vt.bundle_offset` and `set_effect` remain only for a `BoxFuture`, whose `E` is in its type.
- **Abort and `unwind`.** A child's resume returns pending, ready or aborted, and the parent propagates statically. `JoinHandle.abort()` marks the header and runs the root's generated abort walk: a switch on the state that drops the live locals in place and descends into the live child, down to the operation's cancel.
- **Drop.** Dropping a cold future drops its captures; there is no cell. A started child is dropped only through its task.

## 2. The representation

```c
struct leaf_frame { int state; captures c; Io bundle; /* locals live across an await */ };
struct mid_frame  { int state; captures c; Io bundle; int32_t a;
                    union { struct leaf_frame leaf; __yo_io_future_t* io; void* boxed; } slot; };
struct mid_task   { __YO_FUTURE_PREFIX struct mid_frame root; int32_t result; };   // what spawn allocates
static int leaf_resume(struct leaf_frame* f, __yo_future_header_t* task);          // direct call from mid_resume
```

- **Sizes.** The *value* of `Impl(Future(T, E))` is the capture struct, sized by the evaluator like a closure, so `size_of`, moves and generic containers need nothing new. The *frame* is sized by the C compiler through struct nesting; the evaluator never needs it. Codegen needs children emitted before parents, and the await graph to be acyclic.
- **Why captures only, not Rust's whole machine.** Rust's future value is the full state machine, so moving a large cold future copies all of it. Yo's start is already lazy, so the frame can be built in its final place from the captures. This is `std::execution`'s sender and operation state.
- **Wake-up.** An operation's continuation is the task (root resume, header). The root re-enters through its state switch with direct calls, which the C compiler can inline. Embedded children carry no prefix and no continuation.
- **Bloat.** A frame is its own slots plus the largest child, not the sum, because the await slot is a union. `--max-frame-size N` emits `_Static_assert(sizeof(frame) <= N)` under the block's `#line`, so the C compiler reports the offender. `BoxFuture.new` cuts a chain by hand.
- **ASan.** The test runner builds with ASan, and an embedded child is inside a live block. Codegen poisons a finished child's slot under `__SANITIZE_ADDRESS__`.
- **`Impl(Future(T, E))` afterwards.** One concrete type per slot. A parameter is generic over it. A result is the function's one future. Two different futures at one slot (two `cond` arms, a reassigned local) are an error that names `BoxFuture`. A struct field typed `Impl(Future(...))` is rejected like any other `Impl` field (zero uses in `std/` and `src/`). A `Dyn` trait method or a function-pointer type whose result is `Impl(Future(...))` is rejected and returns `BoxFuture`. That closes four open issues by one rule: the `cond`-arms S2, the list of async function values, and VERDICTS-80's `j2` and `j3`.
- **`BoxFuture(T, E)`** (`BoxFuture(T, E, p)` when it borrows). One owning pointer to a block laid out like a task: header, then frame. It is the erased cold future, and VERDICTS-80's reasoning still holds: the table is in the prefix, so no `Dyn` pair. `io.await(b, e)` starts it in its block. `io.spawn(b, e)` makes that block the task, with no second allocation.

```yo ignore
mut(jobs) := ArrayList(BoxFuture(i32, Io)).new();          // Rust's Vec<Pin<Box<dyn Future<Output = i32>>>>: cold, erased
jobs.push(BoxFuture.new(one(io)));
jobs.push(BoxFuture.new(two(i32(41), io), alloc : .Some(a)));
mut(hs) := ArrayList(JoinHandle(i32)).new();               // the same, already running
hs.push(io.spawn(one(io), io));
```

- **Task storage.** The global allocator by default; the per-type pools keep working on task blocks. `io.spawn(f, e, alloc : .Some(a))` places it, as `Box.new` does (ALLOCATOR_PLACEMENT's rule). A sync-context await uses the caller's stack. Static slots in Embassy's style come first through that argument with a `FixedBufferAllocator` or `MemoryPool`; a typed `TaskPool(F, N)` needs a way to name an async function's future type and waits for an embedded target to ask for it.
- **A side effect worth having.** A cold future is a plain value, so it is `Send` when its captures are. Moving an unstarted task to a pool thread stops needing an atomic task kind (IO plan §7's deferred item, prerequisite 2).

## 3. The executor/IO ABI, and IO-1b

**IO-1b's interface does not change.** `spawn(ctx, fut : *void)` and `run_until(ctx, fut : *void)` take a prefix pointer, and under this design that pointer is a *task header*: the start of a heap block, of a `BoxFuture` block, of a stack slot, or of a scoped child inside another task's block. The executor never allocated the task and still does not. `now` is unaffected.

The operation entries (`read`, `sleep`, `park`, … `-> IoFuture`) return a heap cell. That stays correct through AFA-7. Their final shape starts the operation in a slot the caller owns, `read : (fn(ctx : ?*void, op : *IoOp, fd : i32, …) -> unit)`, and a fake `Io` then completes `op` inline instead of allocating `IoFuture.completed(n)`. IO-1b cannot ship that shape: the v0.2.80 seed fills the native table from `__yo_async_<op>_start`, which return a cell, and no lowering awaits an in-place operation yet. The later flip is a Generation A/B/C triple over a file set that IO-1b keeps small.

What IO-1b and IO-1c must avoid:
1. **No `io.vtable.<op>` call and no `IoFuture` in a signature outside `std/sys`** (today: `std/async/index.yo` and `waker.yo` only). Add a grep gate. Then the in-place flip rewrites `std/sys` and two files.
2. **Std above `std/sys` awaits an operation only as the direct operand of `io.await`.** A bound `IoFuture` relies on the operation being submitted at the call, which the cold form ends.
3. **§3 says "every task and every separately allocated future starts with the prefix", not "every future".** No new runtime code may assume an awaited child has a header (an abort registry walking children, a waker holding a child).
4. **The executor releases a task only through its header** (the count and the dispose dispatch), never `free(fut)`, and never asks for its size. A prefix pointer may point inside another block.
5. **`spawn` and `run_until` in a Yo-written `Io` forward `fut` to another `Io`'s entry.** They never read, start, retain or free it (rule 4 of the IO plan, said about these two entries). **Do not ship `std/io/sim`'s operation decorators before AFA-8 decides the operation shape.**

One rule the in-place operation adds, to write into §3 when AFA-8 lands: **an aborted task's block is released when its last in-flight operation retires.** Today an operation the backend refuses to cancel lives on as its own cell (`__yo_async_io_cancel`); in a frame, the block must linger instead. The header's count already expresses it.

## 4. Timing and staging

**Why not now.** IO-1a/b/c change the `spawn` and sync-context `await` lowerings through v0.2.82, the removal of implicit dup/drop (VERDICTS-70) moves through codegen in the same releases, and the reference checker still lands several S1 fixes a day in the rules this design leans on. A second rewrite of the same files in the same releases is the risk; nothing is lost by waiting, because §3 shows IO-1b closes no door. **Why not later than v0.2.83.** Decision 3 changes what `Impl(Future)` means, and every release adds code written against the erased meaning; the question file's option A would be built and then reverted.

| PR | Release | Seed | Content | Acceptance |
| --- | --- | --- | --- | --- |
| **AFA-0** | v0.2.81–82 | no | The plan doc. `scripts/bench/async-chain.yo` (`p2`), a `select`/`timeout`/spawn bench, a channel ping-pong. `YO_ASYNC_STATS=1`: frames started as cell / embedded / fused, cells per task. The question file answered B. §3's guard rails in IO-1b | The baseline table in the plan: 1,412 instructions per iteration; 1 cell per cold await, 1 per I/O call, per `select` and per `timeout` (counted) |
| **AFA-1** | v0.2.83 | no | Evaluator: each `io.async` instance is its own concrete type; a by-value `Impl(Future)` parameter is generic; the await graph and its cycles are recorded. No frame change | The async emit-diff changes only in instances of future-taking generics. Printed: share of await sites with a static child in `std/` and `src/`, the cycles, the instance count, `yo.c` size and C-compile RSS |
| **AFA-2** | v0.2.83 | no | Codegen: the future value is the capture struct; the frame cell is allocated at the start | A future made and dropped costs 0 cells. The async suites. `async-chain` no slower |
| **AFA-3** | v0.2.83–84 | no | Embedding: the child frame in the await-slot union for a static, acyclic operand; `resume(frame, task)`; the static abort walk; stack frames for sync-context awaits; ASan poisoning; `--max-frame-size`. A cycle still falls back to a cell. `YO_ASYNC_EMBED=0` for one release | `async-chain` ≤ 400 instructions per iteration (model 160). 0 cells per await at static sites. Pools off under valgrind: allocations = tasks + a constant. `std-vs-raw` stays 1.00–1.01; `bench-vs-libuv.sh` rows and `io-floors.env` no worse. Then measure fusion off: if within noise, delete fusion |
| **AFA-4** | with AFA-3 | A | `BoxFuture` in the compiler: the builtins, await in the box, `io.spawn` of a box reuses its block; `io.spawn_scoped` and the `alloc` argument of `io.spawn` | Tests call the `__yo_*` builtins directly; a cli-case |
| **AFA-5** | next release | B | The prelude declares `BoxFuture`; `std/`, `src/` and tests box their recursion (`yo fix`). The compiler rejects: an unboxed cycle, two futures at one slot, an `Impl(Future)` field, a `Dyn` method or function-pointer type returning `Impl(Future)` | The four issues move to `issues/fixed/`. cli goldens for the four diagnostics |
| **AFA-6** | with AFA-5 | B | std: `select`, `timeout` and `both` on scoped children; `_Scoped` and the three `unsafe` go; the prelude's `spawn` takes `alloc` | `select` and `timeout`: 0 cells (today, read from `std/async/index.yo`: a task cell per operand, a join-wait cell per wait, two join futures, and for `timeout` a deadline task, its timer and an `Rc`; AFA-0 counts them). The timeout bench |
| **AFA-7** | next | C | Delete the cell fallback, the erased-parameter lowering, `_future_field_upcast`, `YO_ASYNC_EMBED` | `check ./src`; the same files |
| **AFA-8** | after AFA-7 | A, B, C | In-place operations for the executor entries: `IoOp`, `yield`, `park`, `sleep`, the join wait. The lingering rule | Channel ping-pong, `Mutex.lock` and a `yield` loop: 1 cell per operation → 0 |
| **AFA-9** | gated on AFA-8's numbers | A, B, C | The ~90 backend entries on four backends, ordered against NO_LIBC P4 | Mallocs per std I/O call 1 → 0; `bench-vs-libuv.sh`; `LINUX_ASYNC_IO_PERFORMANCE.md` §4 |

Seed gating in one line: AFA-1 to AFA-3 change no prelude or std text. Everything that adds a name std must spell (`BoxFuture`, `io.spawn_scoped`, `alloc` on `spawn`, `IoOp`) lands as a compiler builtin one release before std uses it.

## 5. Open sub-questions for the maintainer

- **Q1. The erased future's name.** `BoxFuture(T, E)` (my recommendation: one pointer, Rust's name for the same thing) or another spelling.
- **Q2. Unboxed recursion:** an error with a `yo fix` repair (recommended: explicit), or silent boxing.
- **Q3. The scoped child.** `io.spawn_scoped(f, e)` returning a handle bound to the frame (recommended: `select` and `timeout` stay std functions), or fixed builtins `io.select` and `io.join`.
- **Q4. `io.state(&f)` on a future** always answers `Cold` under this design. Delete it and keep `JoinHandle.state()` (recommended; 1 use in `std/` and `src/`, 8 in tests)?
- **Q5. AFA-9.** Is 0 mallocs per syscall-bound operation worth 90 entries on four backends, or does AFA-8 end the plan until a no-heap target asks?
- **Q6. Lingering.** Confirm the rule in §3. Separately, check today's behaviour for an io_uring read into a buffer that lives in the frame of a task aborted mid-read: I did not verify whether the kernel can still write after the frame is released.
- **Q7. Static task slots** wait for an embedded target (§2). Agree?

## 6. The plan doc

`plans/backlog/ALLOCATION_FREE_ASYNC.md`. Outline:

0. Status, and what is true today: the cell per future, the pools, fusion, `p2`'s baseline, the erased parameter.
1. The invariant: a future value is cold; the four started places; the induction; the amended sentence of decision 40 and O5.
2. The surface: `Impl(Future(T, E))` as static dispatch, `BoxFuture`, `io.spawn(..., alloc)`, `io.spawn_scoped`, the four diagnostics with their texts.
3. The lowering: value and frame, the await-slot union, the resume protocol, the abort walk, the task header, ASan, `--max-frame-size`.
4. The ABI: §3 of the IO plan restated for task headers; `IoOp` and the in-place entries; the lingering rule; wakers.
5. Stages AFA-0 to AFA-9 with gates and the benchmark table (filled in per stage).
6. Rejected: immovable types, `Pin`, the cross-await borrow ban, Rust's whole-machine value, erasing every `Impl(Future)` slot, `Dyn(Future)`.
7. Open questions (Q1–Q7) and the documentation that changes: `ASYNC_AWAIT.md` ("Memory Management", "`Impl(Future(T))` Dispatch and Allocation Model"), `OWNERSHIP_AND_BORROWING.md`'s pinning row, the pack.

## Adoption (2026-11-25 10:35, coordinator, on the maintainer's request for the best allocation-free design with no backward compatibility)
ADOPTED in full: (d) a cold future value moves by memcpy and a started future is a place that never moves; no Pin and no immovable types. Value and frame are split, and the frame embeds its children. Impl(Future) is static dispatch, and the erased form is BoxFuture(T, E). IO-1b's interface is unchanged plus the five guard rails. AFA-0 lands in v0.2.81-82, and code starts at v0.2.83.
Q1 BoxFuture. Q2 an error plus a yo fix repair. Q3 io.spawn_scoped. Q4 delete io.state(&f) and keep JoinHandle.state(). Q5 is decided on AFA-8's numbers; the maintainer leans towards allocation-free, so AFA-9 is the default unless the numbers show no gain. Q6 the lingering rule is confirmed, and today's io_uring behaviour on abort is investigated NOW (a potential S1, lane q6-abort-uring). Q7 agreed.
The question file 2026-11-25-finish-or-retract-the-impl-future-slot is answered B (retract). Side finding p9 (S3) is filed by the afa0-plan lane.
