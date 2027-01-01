# User-defined `Io` executors: an `Io` stays one thread's loop, and crossing threads is its own `Send`-checked entry

> **Trued 2026-12-22 (backlog cleanup, against `origin/develop` `3a4b8df9ab`):** EX-0, JH-A (#2432) and JH-B (#2484) are built, and the status sentence below is corrected for that. Not built: EX-1 (`Send`/`Sync` of a future from its captures), EX-2 (`io.spawn_send`, `pool.io`), EX-3 (`std/async/executor`, `IoOps`, `Io.from`, `std/io/sim`), the root `global_io` declaration (E0966 to E0970), the strict check (E0971) and EX-4. EX-3's precondition, ALLOCATION_FREE_ASYNC AFA-8, is met. §0 and its line references describe the tree at `620a59523`, before AFA: read "a heap cell per future" and "the `Io` row" as history.

**Status: BACKLOG, design proposed 2026-12-02 (Fable 5.2) at the maintainer's
request. The recommendations of §15 and §16 are adopted (maintainer, 2026-12-02
and 2026-12-10); EX-0 (this plan and three small requests to the v0.2.84–85
AFA and E-6 lanes, §10), JH-A (v0.2.88) and JH-B (v0.2.89) are built.
Everything else starts after v0.3.0, and EX-3 starts after
[`ALLOCATION_FREE_ASYNC`](../reference/ALLOCATION_FREE_ASYNC.md) AFA-8.** The fact base is
`origin/develop` `620a59523`. *Judgment* marks an assessment.

**Amended 2026-12-22 ([`VERDICTS-128`](../verdicts/VERDICTS-128-the-0-3-x-series.md)):** EX-3's target, v0.3.2 to v0.3.4, is withdrawn, and with it "target v0.3.3" for GI and XE (§16.9, R19 and item 8 of §16). EX-1 to EX-3, then GI and XE, are one of the ordered themes of the 0.3.x series in [`ROADMAP`](../ROADMAP.md), with no release number; the order inside the plan is unchanged.

**Amended 2026-12-11 ([`VERDICTS-112`](../verdicts/VERDICTS-112-delete-allow-unsafe.md)):**
`Pragma.AllowUnsafe` is deleted before the 0.3 freeze (UA-A, UA-B). From UA-B (v0.2.94) a user executor
builds its `Io` with `Io.from_raw(ctx, vtable)` inside `unsafe(...)`, not with a struct literal:
`Io`'s two words are private to std, and `io.raw_ctx()` and `io.raw_vtable()` read them (read
`i.vtable.*.spawn(i.ctx, …)` below as `i.raw_vtable().*.spawn(i.raw_ctx(), …)`). EX-3's `from_raw(state)` over
`IoOps` replaces the `(ctx, vtable)` form. Every "needs `pragma(Pragma.AllowUnsafe)`" below
reads, from UA-B, as "needs `unsafe(...)` around the raw operation".

**Amended 2026-12-02 (§15, with
[`ZIG_STYLE_ALLOCATORS`](ZIG_STYLE_ALLOCATORS.md) §8):** at EX-3 a Yo-written
`Io` is built from an `IoOps` impl by `Io.from`, which requires a static
state, or by the pragma-gated `Io.from_raw`. The value, its layout and D1 to
D12 are unchanged. D3's last sentence, two rules of §5, one bullet of §8, R2
and R3 are marked where they stand. The maintainer adopted every
recommendation of that amendment on 2026-12-02 (§15.7).

**Amended 2026-12-10 (§16, designed by Fable 5.2 and adopted by the
maintainer that day):** `io.async`, `io.await(f)` and `io.spawn(f)` stay as
they are, and three things change around them. (1) `JoinHandle(T).await`
takes no `io`: the wait runs on the `Io` its task was started under, which
the task block already records, so the handle stays one pointer (JH-A in
v0.2.88, JH-B in v0.2.89, before the 0.3 freeze; beside EX-0 these are the
plan's only dated parts, and the rest carries targets). (2) A root declaration,
`global_io :: <value>`, chooses the `Io` that `main`, a `Thread`, a pool
worker and a test body are handed; it is a per-thread factory, and no `Io`
becomes reachable by name (with EX-3, target v0.3.3). (3) Under
`YO_ASYNC_STRICT=1` a task that registers a wait with an executor other than
its own panics (with EX-3). D10, three statements of §5, one of §10 and one
of §13 are marked where they stand. JH-A is built (v0.2.88): `h.await()`
compiles against the prelude's two-parameter declaration, and `yo fix
--handle-await` drops the argument. JH-B is built (v0.2.89): the two builtins
take no `io`, the tree, docs and pack are swept, and the pass-`io` lowering
and the fix rule are deleted. The rest of §16 is not built.

The maintainer asked, on 2026-12-02:

> What if we want to support users defining their own Io in the future, like
> Zig does with io.Evented and io.Threaded? Will that affect our Future and
> io.await/spawn API design?

**The answer.** No. `Future(T)`, `io.await(f)` and `io.spawn(f)`, as E-6 ruled
them on 2026-12-02, are the right surface for user-defined executors and do
not change. What changes is around them, and later:

1. **One method is added, after 0.3: `io.spawn_send(f)`.** It is the only
   entry that may run a task on another thread, and its type requires a
   `Send` future and a `Send` result. `io.spawn` keeps its meaning on every
   implementation: same thread, never migrates, no `Send` bound.
2. **An `Io` value stays one thread's loop** (rule 3 of
   [`IO_INTERFACE_AND_STD_RUNTIME`](../reference/IO_INTERFACE_AND_STD_RUNTIME.md)).
   A threaded executor is a set of loops with one `Io` value per worker, not
   one `Io` shared by its threads.
3. **Only a cold future crosses a thread.** A started frame, a task block, a
   `JoinHandle` and a scoped child never do, so AFA-3 and AFA-4 need no
   thread rule of their own.
4. **A complete executor written in Yo gets the state-machine ABI as
   builtins on an opaque `Task` handle**, not as offsets and not as a trait.
   That waits for AFA-8.

Related: [`IO_INTERFACE_AND_STD_RUNTIME`](../reference/IO_INTERFACE_AND_STD_RUNTIME.md)
(the interface, its four rules, the ABI of §3, and the deferred migrating
executor of §7),
[`ALLOCATION_FREE_ASYNC`](../reference/ALLOCATION_FREE_ASYNC.md) (frames, `BoxFuture`,
`io.spawn_scoped`, the guard rails of §4),
[`THREAD_POOL_OWNED_WORKERS_AND_SHARED_QUEUE`](../reference/THREAD_POOL_OWNED_WORKERS_AND_SHARED_QUEUE.md)
(the pool), [`ERRORS_AS_VALUES`](../reference/ERRORS_AS_VALUES.md) (E-6, the effect row),
[`PARALLELISM_RULES`](../reference/PARALLELISM_RULES.md) (D6, D7),
[`NO_LIBC_BY_DEFAULT`](NO_LIBC_BY_DEFAULT.md) and [`FREESTANDING`](FREESTANDING.md) (targets with no
operating system, where `global_io` is the only source of an `Io`).

## 0. What is true today

- **`Io` is `{ ctx : ?*void, vtable : *IoVTable }`**, `Copy`, `!Send`, `!Sync`
  (`std/prelude.yo`). The executor entries of `IoVTable` are `spawn`,
  `run_until`, `now`, `sleep`, `park` and `yield_now`; `sleep`, `park` and
  `yield_now` start in the caller's `op : *IoOp` and return nothing (AFA-8;
  the cell entries are deleted, Generation C). 31 backend operations, in the
  same in-place shape and with no cell entry since AFA-9 Generation C
  (VERDICTS-119), and 8 watch registrations follow.
- **The compiler calls the table in two lowerings**: `io.spawn` calls `spawn`,
  and a sync-context `io.await` or `JoinHandle.await` calls `run_until`
  (`io_vtable_lowering_code`, `src/codegen/exprs/await.yo`). An `io.await`
  inside a task is the inline protocol and calls no entry.
- **A Yo-written `Io` is a decorator.** Rule 4 lets it build futures from
  `IoFuture.completed(r)` and from `park` plus a `Waker`. Guard rail 5 of
  ALLOCATION_FREE_ASYNC §4 says its `spawn` and `run_until` forward `fut` and
  never read, start, retain or free it. So every task, under any `Io` a
  program can write today, runs on the native loop's ready queue.
  `tests/async/io-interface.test.yo` is the worked example: a copy of the
  native table with five entries swapped.
- **A wake does not consult an `Io`.** A completing future or operation
  reaches its waiter through `__yo_async_spawn_task(fn, sm)` or the same-step
  hand-off `__yo_async_wake(fn, sm)` (`src/codegen/async/runtime-core.yo`;
  called from the four reactor backends and from generated state machines,
  `src/codegen/async/state-machine.yo`). Both write the calling thread's
  `_Thread_local` queue.
- **`Waker` is already `Send` and `Sync`** (`std/async/waker.yo`). A foreign
  `wake()` pushes the token on the owner loop's locked inbox and nudges its
  backend (`__yo_waker_post`, `__yo_io_notify`); the owner does the state
  change on its own thread. The token's `owner` is a `__yo_loop_t*`, the
  native loop.
- **Crossing a thread is typed at three entries**: `Thread(T).spawn` takes
  `sink(cb) : Impl(FnOnce(io : Io) -> T, Send)`, and `spawn(&pool, cb)` and
  `spawn_on(&pool, i, cb)` take the same with a `unit` result
  (`std/thread.yo`). The entry hands the closure the new thread's native `Io`
  (`entry_param_c_value`, `src/codegen/utils/index.yo`).
- **A pool worker runs one task at a time**, to completion, including the
  async work it spawned: `__yo_async_wait_all()` follows every task
  (`src/codegen/parallelism/runtime.yo`).
- **`spawn_blocking` is the cross-thread join, already written in Yo**: a
  `Park` on the caller's loop, its `Waker` moved to the worker, a `Channel`
  for the result, and a local future that waits on the park (`std/thread.yo`).
- **`JoinHandle(T)` is `!Send` and `!Sync`**: its task's count, state and
  continuation slots are non-atomic.
- **A cold future is not `Send` today.** Measured 2026-12-02 with the v0.2.81
  seed against its own std, and with a compiler built that day from a
  develop-based branch against this tree's `std/`:

  ```yo
  { Thread } :: import("std/thread");
  work :: (fn(n : i32, io : Io) -> Impl(Future(i32, Io)))(
    io.async({ n }(io : Io) => (n + i32(1)))
  );
  main :: (fn(io : Io) -> unit)({
    f := work(i32(41), io);
    t := Thread(i32).spawn({ f }(tio : Io) => tio.await(f, tio));
    println(t.join());
  });
  export(main);
  ```

  ```text
  error[E0602]: Captured variable 'f' (type Impl(Future(i32, Io))) does not implement Send.
  ```

  ALLOCATION_FREE_ASYNC §1 ("Threads") and the E-6 ruling both say a cold
  future is `Send` when its captures are. That is the end state, not the
  tree. EX-1 builds it.
- **A program whose types include `Io` links the native reactor**
  (`io_native_needs_reactor`, `src/codegen/functions/generation.yo`), whether
  or not anything calls `__yo_io_native()`.

## 1. Zig's design, as far as it is known here

Written from memory of Zig's master branch through early 2026, plus the IO
plan's reading of 2026-11-07. Nothing below was re-read for this plan. The
interface arrived during the 0.16 cycle; 0.15 carried the `std.Io.Reader` and
`std.Io.Writer` rewrite, not the executor interface.

- `std.Io` is `{ userdata, vtable }`. The vtable holds `async`, `concurrent`,
  `await`, `cancel` and `select`, the group, mutex and condition entries, the
  file, net and directory operations, `now` and `sleep`.
- `io.async(f, args)` returns a `Future(T)`. The implementation may run `f`
  to completion inline before `async` returns. It expresses "these may
  overlap", not "these must overlap".
- `io.concurrent(f, args)` requires a separate unit of concurrency and can
  fail with `error.ConcurrencyUnavailable`. A single-threaded blocking `Io`
  fails it; `async` on the same `Io` runs inline.
- `future.await(io)` returns the result. `future.cancel(io)` requests
  cancellation and then waits like `await`; both are idempotent. The task
  sees `error.Canceled` at its next cancellation point and may clean up
  first. Every future is expected to be awaited or cancelled.
- `Io.Threaded` runs tasks on a thread pool and its operations are blocking
  syscalls. **Unsure:** how it interrupts a blocked syscall on `cancel`
  (a signal to the thread is what is remembered).
- `Io.Evented` selects an io_uring or kqueue implementation built on
  **stackful** fibers; idle threads take ready fibers. **Unsure:** how
  complete it was at 0.16.
- **Unsure:** 0.16's `main` can take a `std.process.Init` whose `io` field is
  a `Threaded` instance built by the start code. A program that wants another
  implementation builds it in `main`: `var t : Io.Threaded = .init(gpa);`
  then `t.io()`.

Two names mislead when carried over:

| Zig | Yo | Note |
| --- | --- | --- |
| `Future(T)` | `JoinHandle(T)` | Zig's future is a handle to work that has already been handed to the `Io`. Yo's `Future(T)` is cold: a value that has run nothing |
| `io.async(f, args)` | `io.spawn(f)` | `io.async` in Yo builds the cold value and starts nothing |
| `future.await(io)` | `h.await(io)`, `io.await(h.join(io))` | From JH-B the first is `h.await()` (§16.4) |
| `future.cancel(io)` | `h.abort()`, then an await | §9 |
| `io.concurrent` | none, and none is needed | `io.spawn` on an event loop always interleaves. Zig's axis is "inline or concurrent"; Yo's is "this thread or any thread" (§7) |

Zig has no `Send`. Its `Threaded` can move any task to any thread because
nothing checks what the task captured. That is the whole difference this plan
has to design for.

## 2. Four claims checked

The coordinator's first answer to the maintainer, each point verified or
corrected.

| | Claim | Verdict |
| --- | --- | --- |
| (a) | Dropping the effect row (E-6) is what makes a user-defined `Io` possible; a row parameterized on the implementation would fork every future type | **Half right.** IO-1b is what makes it possible: `Io` became one interface type, so the row `Io` in `Future(T, Io)` never named an implementation, and no future type would have forked. E-6 removes about 2,100 lines and changes nothing for executors. The comparison with Zig holds for the `{ ctx, vtable }` value and fails for `Future(T)` (§1's table) |
| (b) | The cost is dynamic dispatch, but `io.await` inside a task is inline and calls no entry | **Right today.** A complete user executor adds one indirect call per *wake* (not per await), because a wake must reach the executor that owns the woken task (§8). The native loop keeps its direct path |
| (c) | A `Threaded`-style `Io` conflicts with rule 3 and with "a started task never migrates"; a separate `Send`-requiring entry is needed | **Right, and the conflict dissolves** once the threaded executor has one `Io` value per worker. Rule 3 and never-migrate both stay. The separate entry is `io.spawn_send` (§7) |
| (d) | A complete executor in Yo needs §3's ABI exposed, and rule 4 allows only decorators and `park` plus `Waker` | **Right.** Guard rail 5 is the sharper statement. §8 lifts it for a module that imports the `Task` builtins |

## 3. What a user might want to write

| | Kind | Example | Possible today | Needs |
| --- | --- | --- | --- | --- |
| K1 | **Decorator** over another `Io` | virtual time, a scripted peer, fault injection, tracing | Yes (`tests/async/io-interface.test.yo`). `std/io/sim`'s operation decorators wait for AFA-8 (guard rail 5) | nothing from this plan |
| K2 | **Blocking `Io`** | every operation is `completed(syscall())`; a script, a build tool | no: `spawn` must start `fut` | EX-3 |
| K3 | **Complete single-threaded executor** | bare-metal with interrupt wake-ups; a deterministic simulation that picks the schedule from a seed; a GUI or game frame loop that owns the thread | no | EX-3 |
| K4 | **Threaded, unstarted tasks** (Zig's `Threaded`, tokio's multi-thread `spawn` without stealing) | a pool that runs each `Send` task on whichever worker is free, and keeps it there | only as `spawn(&pool, cb)` with a closure | EX-1, EX-2 |
| K5 | **Migrating, work-stealing executor** | tokio's stealing, Zig's `Evented` fibers | no | the IO plan's §7 list, unchanged: deferred, on a measured workload |

Zig's `Evented` maps to K3 (a user-defined event loop) minus its stackful
fibers and stealing, which stay rejected (IO plan §4). Zig's `Threaded` maps
to K4, plus K2's blocking operations.

## 4. Decisions

| | Decision |
| --- | --- |
| **D1** | `Future(T)`, `Future(T, p)`, `BoxFuture(T)`, `io.async`, `io.await(f)` and `io.spawn(f)` keep the E-6 ruling's shape. No type gains an executor parameter |
| **D2** | **Rule 3 stays.** An `Io` value is valid on one thread. A multi-threaded executor gives each worker its own `Io` value, whose `ctx` names that worker |
| **D3** | **`io.spawn` and `io.spawn_scoped` never leave the calling thread, on every `Io`.** This is a contract on the `spawn` entry, written into its doc comment. The compiler cannot check a user's table, and building a table already needs `pragma(Pragma.AllowUnsafe)` *(from EX-3 the contract sits on `IoOps`'s `spawn` member, and it is implementing the trait that needs the pragma: §15.1)* |
| **D4** | **The cross-thread entry is `io.spawn_send(f) -> JoinHandle(T)`**, with `f : Impl(Future(T), Send)` and `T <: Send`. The bound is in the entry's type, so it holds for every implementation, the native single-threaded one included |
| **D5** | **Only cold values cross.** `spawn_send` moves the cold future to the worker inside a `Send` job. The worker starts it with `wio.spawn`, so the task block is allocated, run and released on the worker |
| **D6** | **A task on a worker receives the worker's `Io`.** The E-6 sentence "the receiver is the `Io` the task runs under" holds unchanged: on the worker, the receiver is the worker's `Io`. A future that captures an `Io` is `!Send`, so `spawn_send` rejects it at the call |
| **D7** | **The handle `spawn_send` returns is a local proxy**: a `JoinHandle(T)` on the caller's loop, completed through a `Waker`. `JoinHandle` stays `!Send` |
| **D8** | **The ABI of §3 reaches Yo as builtins on an opaque `Task`**, plus two entries, `schedule` and `post`. No offset is public and no `Executor` trait is added (§8) |
| **D9** | **Abort stays Yo's cancellation.** No `error.Canceled`, no `cancel(io)` (§9) |
| **D10** | **`main` keeps its two signatures.** A user executor is built in `main` and entered by a sync-context `await` on its `Io`. A program that never asks for the native `Io` does not link the reactor (§5) *(amended, §16.5: an entry point's `io : Io` is the native one unless the root declares `global_io`)* |
| **D11** | **`BoxFuture(T)` is `!Send` and `!Sync`.** A sendable erased future is a later, separate std type, not a third parameter |
| **D12** | **A task's `Io` stays reachable from its header**: a per-type `io_offset` in `__yo_future_vtable_t`, on every task-header type |

*Judgment:* D4 at about 0.8. The alternative is the IO plan's
`ThreadPool.spawn_async(&pool, f)` with no entry on `Io` (§13). D8's shape at
about 0.7 until AFA-8 fixes the operation slot.

## 5. How `main` gets its `Io`

**Today.** `main :: (fn(io : Io) -> unit)` receives the calling thread's
native `Io`: the main wrapper passes `__yo_io_native()` for an `Io` parameter
(`_main_call_args`, `src/codegen/functions/generation.yo`).
`main :: (fn() -> unit)` is legal. `Thread(T).spawn` and pool entries hand
their closure the new thread's native `Io` the same way.

**Decided (D10): nothing is added to `main`.** The native `Io` is the only
one the runtime can build without running user code, so it is the only one an
entry point hands out. *(Amended, §16.5: the root's `global_io` declaration
names code the runtime runs to get a thread's `Io`, so an entry point hands
out that one. `main`'s two signatures, and the two examples below, stand.)*
A user executor is a value like any other:

```yo ignore
// K4: a pool. `main` runs on the native loop; `pio` is this thread's Io with the pool behind `spawn_send`.
main :: (fn(io : Io) -> unit)({
  pool := ThreadPool.new(usize(8));
  pio := pool.io(io);
  pio.await(serve(addr, pio));        // sync context: pio.vtable.run_until
});

// K3: a user executor that owns the thread. No native loop is asked for.
main :: (fn() -> unit)({
  ex := MyExecutor.new();
  io := ex.io();                      // built inside my-executor (§15: Io.from over a static state)
  io.await(app(io));                  // MyExecutor's run_until
});
```

A sync-context `io.await` is already the entry into an executor: it lowers to
the receiver's `run_until`. So "which executor runs my program" is "which
`Io` does `main` await on", and the choice is visible in `main`'s body.

**What changes (EX-3): the reactor is linked on demand.** Today the type `Io`
in a program links the native runtime. The second `main` above must not: a
bare-metal target has no native reactor to link. The rule becomes: **a
program links the native loop and reactor when it references
`__yo_io_native`**, which is exactly an entry point with an `Io` parameter
(`main`, a `Thread` or pool closure) or a call to `Io.native()`. The task
support that generated state machines call (the header operations, the abort
walk's helpers) is split from the loop and always present. This split is
most of EX-3's runtime work.

**Rules that follow.**

- `ex.io()` is the one place the user executor's module builds an `Io`. The
  module carries `pragma(Pragma.AllowUnsafe)`; the program's `main` does not.
  *(Amended, §15: `ex.io()` is `Io.from(&STATE)` over a static state, and the
  pragma is for the module's `IoOps` impl.)*
- `Thread(T).spawn` and the pool keep handing out a native `Io` (the pool's
  variant of it after EX-2, §7). A target without the native runtime has no
  `Thread`. *(Amended, §16.5: they hand out what `global_io` makes for the
  new thread, so `Thread` needs OS threads and not the native loop.)*
- The main wrapper cleans up the native loop only. A user executor's teardown
  is its `Drop`.
- An `Io` is two `Copy` words with no origin, so nothing stops a copy from
  outliving the executor its `ctx` points to. An `Allocator` has the same
  exposure, and `Io` takes the same answer: a documented contract (risk R3).
  *(Amended, §15: `Io.from` takes a static state, so a value it made cannot
  outlive its executor. The contract remains for `Io.from_raw` only.)*

**Rejected for `main`.**

- **An `Init` parameter** (`main :: fn(init : Init)`), Zig's newer form. The
  IO plan's §7 already rejected it: it re-bundles what placement by argument
  unbundled.
- **A program-wide default executor** chosen in `yo.toml`, in `build.yo` or by
  a root declaration (Rust's `#[tokio::main]`, a Zig root option). It is a
  hidden global and a second way to do a two-line job, and it would make
  `main`'s `io` mean something the file does not say. *(Amended, §16.5: the
  root-declaration form is adopted as `global_io`, for the entry points a
  two-line `main` cannot reach. `yo.toml` and `build.yo` stay rejected, and
  so does an `Io` reachable by name.)*
- **A generic `main`** over an executor type. The executor is a run-time
  value; D1 keeps it out of types.

## 6. The executor entries

```yo ignore
IoVTable :: struct(
  // Today (std/prelude.yo). Called on the owner thread only. The executor's
  // operations start in the caller's `op` (AFA-8); the cell entries are
  // deleted (Generation C), so a user-written `Io` implements only these.
  spawn : (fn(ctx : ?*void, fut : *void) -> unit),
  run_until : (fn(ctx : ?*void, fut : *void) -> unit),
  now : (fn(ctx : ?*void) -> u64),
  sleep : (fn(ctx : ?*void, op : *IoOp, milliseconds : u64) -> unit),
  park : (fn(ctx : ?*void, op : *IoOp, token : *u8) -> unit),
  yield_now : (fn(ctx : ?*void, op : *IoOp) -> unit),
  // EX-2. Called on the owner thread; the job may run on any thread.
  submit : (fn(ctx : ?*void, job : Box(Dyn(FnOnce(io : Io) -> unit, Send))) -> unit),
  // EX-3. `schedule` on the owner thread; `post` from ANY thread.
  schedule : (fn(ctx : ?*void, task : *void) -> unit),
  post : (fn(ctx : ?*void, token : *void) -> unit),
  // The operations, unchanged. Their in-place shape, and the shape of an operation's cancel, are AFA-9's.
);
```

| Entry | Contract a user executor must meet |
| --- | --- |
| `spawn` | Start the cold task on this thread, at once or at this loop's next turn, and keep one reference through its header until it is terminal. **Never hand it to another thread** (D3). `fut` may point inside another task's block (a scoped child), so it is never freed, sized or moved (guard rail 4). The compiler has written the receiver's `Io` into the frame before the call |
| `run_until` | Start the task if it is cold, then run this loop until the task is terminal. Re-entrant: a plain function called from a task may await |
| `now`, `sleep`, `yield_now` | As the native ones. A virtual-time executor overrides `now` and `sleep` together |
| `park` | A pending operation that only a `Waker` of the park `token` completes. Every Yo-written wait is built on it |
| `submit` | Call `job` exactly once, on a thread of the executor's choosing, with an `Io` valid on that thread. An executor that shuts down first drops the job instead. The native table calls `job(io)` inline: a single loop is a legal one-worker executor |
| `schedule` | Make a started task runnable: resume it later, on this thread. This is the executor's ready queue |
| `post` | The **only** entry another thread may call. Deliver `token` to the owner thread, which resumes what it names. The executor owns the locking, the wake-up of a blocked owner (an eventfd, a condition variable, an interrupt), and the proof that `ctx` outlives every token (rule D7 of PARALLELISM_RULES is the native loop's version) |

**Wake-ups across threads.** `Waker` stays `Send` and `Sync`, and its three
operations stay the only thread-safe ones. Today its token names a native
loop. Under EX-3 a token names the `Io` that made the park, and a foreign
`wake()` or a foreign drop calls that `Io`'s `post`. The native table's
`post` is today's `__yo_waker_post`. Nothing that crosses a thread touches a
task's count or state: the rule of `runtime-core.yo`'s token comment becomes
the rule for every executor.

**One table, not two.** The IO plan's §7 rejected a separate executor table,
and that stands: a virtual-time executor must own `now`, `sleep` and the
ready queue together.

**Not decided: a `turn` entry.** A user *scheduler* over the *native reactor*
(a priority queue, a schedule fuzzer on real I/O) would need the native table
to offer "poll the reactor once". No in-tree use exists; it is added when the
first such executor asks.

## 7. Crossing a thread: `io.spawn_send`

### The surface

```yo ignore
io.spawn(f)          // this thread, this loop, never migrates. No bound. JoinHandle(T)
io.spawn_scoped(f)   // the same, in the calling frame (AFA-4). May borrow
io.spawn_send(f)     // any thread the executor chooses, then never migrates. f and T are Send. JoinHandle(T)
```

`io.spawn_send` is a std function, not a compiler builtin. A sketch, with the
abort leg left out:

```yo ignore
spawn_send :: (
  fn(generic(T : Type), f : Impl(Future(T), Send), io : Io, where(T <: Send)) -> JoinHandle(T)
)({
  p := Park.new(io);
  w := p.waker();                              // Send: wakes this loop from the worker
  slot := Arc.new(Mutex.new(Option(T).None));
  out := slot.clone();
  io.submit(dyn(Box.new({ f, out, w }(wio : Io) => {
    // On the worker. `wio` is the worker's Io; the task block is allocated here.
    _ := wio.spawn(wio.async({ f, out, w }(wio : Io) => {
      r := wio.await(f);
      out.lock().put(r);
      w.wake();
    }));
  })));
  io.spawn(io.async({ p, slot }(io : Io) => {  // the local proxy
    io.await(p.wait(io));
    slot.lock().take().unwrap()
  }))
});
```

This is `spawn_blocking`'s structure (`std/thread.yo`) with a future in place
of a closure. Every piece exists today except `submit` and a `Send` cold
future.

### How `Send` and `Sync` are enforced under a dynamic `Io`

**By the entry, never by the implementation.** The compiler cannot know at a
spawn site whether the `Io` behind `io` has threads. It does not need to:

- `io.spawn` and `io.spawn_scoped` have no bound, and D3 makes every
  implementation keep the task on the calling thread.
- `io.spawn_send` has the bound, and every implementation, the native one
  included, is given only futures that are safe to move.
- `submit`'s parameter type carries `Send`, so a user executor that forwards
  a job cannot widen it.

**What makes a cold future `Send` (EX-1).** Its captures, and nothing else:
it is the capture struct (AFA-2). The body may make an `Rc` after it starts,
because a started frame never moves. The body's `io` is the binder's, written
at the start by whoever starts it, so it is not a capture. `Impl(Future(T),
Send)` is the bound's spelling, as `Impl(FnOnce(...) -> T, Send)` is for a
closure. A borrowing future (`Future(T, p)`) is not `Send`: a borrow never is.
`Sync` enters only through captures (an `Arc`'s payload), by today's rules.

**`Io`'s `!Send` does the rest.** A future that captured the spawner's `io`
would run on the worker against the spawner's loop. `Io` is `!Send`, so that
future is `!Send`, and E0602 names the capture at the `spawn_send` call. The
fix is the binder: use the `io` the body is given.

### `ThreadPool` is the std implementation

After EX-2 a pool worker's `Io` is the native table with `submit` pointing at
the pool's shared queue, and `pool.io(io)` gives a non-worker thread the same
view. This amends one row of the pool plan ("a pool never injects a
non-native `Io`"). Two runtime changes come with it:

- **A worker interleaves.** Today it drains one task to completion
  (`__yo_async_wait_all`) before it takes the next. A `spawn_send` job only
  starts a task and returns, so the worker must take new jobs while earlier
  tasks are parked: the pool's queue becomes an event source of the worker's
  loop, through the inbox it already has.
- **`join_all` counts tasks**, not jobs: the wrapper task reports its end.

`spawn(&pool, cb)` and `spawn_on(&pool, i, cb)` stay as explicit placement by
argument. A share-nothing server (one accept loop per worker on a reuse-port
listener) is written with `spawn_on` today and needs none of this.

### Cost

One boxed job, one shared slot, one park, one proxy task and one task block
on the worker. That is the price of a hop between threads, about what
`spawn(&pool, cb)` plus a result `Channel` costs today. On the native
single-threaded `Io` the same call runs everything on one loop, proxy
included. *Judgment:* acceptable; code that knows it wants one thread writes
`io.spawn`.

## 8. Frames, `BoxFuture`, scoped children and the ABI

### AFA-3 and AFA-4 under a threaded executor

D5 makes this section short. **No frame crosses a thread.**

| Piece | Rule | Why it holds |
| --- | --- | --- |
| Embedded frame (AFA-3) | Lives in its task's block, on the thread that started the task | The task never migrates (D3), and `spawn_send` starts its task on the worker |
| Frame's `Io io;` slot (E-6) | Written from the receiver at the child's start; all slots of one task name loops of one thread | The receiver is a value of that thread (rule 3) |
| Task block | Allocated, run and released on one thread | The spawn site allocates, and the spawn site of a `spawn_send` task is on the worker. The per-thread block pools (`__yo_sm_take`, `__yo_sm_give`) stay correct |
| `io.spawn(f, alloc : .Some(a))` | The executor never sees `a` | The compiler places and releases the block (guard rail 4) |
| Scoped child (`io.spawn_scoped`) | Same thread as its parent, always | It is a header inside the parent's block and may borrow the parent's locals. It reaches an executor only through `spawn`, which D3 binds. `spawn_send` takes an escapable `Send` future, and a borrowing one is neither |
| Abort walk | Runs on the task's thread | Only that thread holds the task. An abort from another thread is a message (§9) |
| Lingering block (`-4`) | Waits for its operation on the same loop | The operation belongs to the `Io` in the frame |
| `BoxFuture(T)` | `!Send`, `!Sync` (D11) | It is erased, so its captures cannot be checked. It is also a block from one thread's pool |

**What a later `Send` box would need** (not in 0.3): its `Send` checked
before erasure (`SendBoxFuture.new(f)` with `f <: Send`), and a release path
that does not assume the allocating thread's pool. Both are additive.

**What a migrating executor (K5) would meet.** E-6 puts an `Io` in every
frame, so a started task names its thread once per live frame. That is not a
new obstacle: the IO plan's prerequisite 1 already replaces rule 3 with an
executor-valued `Io`, which would make those slots thread-independent.

### Exposing §3 to Yo (EX-3)

A complete executor must start a task, resume it, learn that it is terminal
and hold a reference. It needs nothing else from the prefix.

```yo ignore
// std/async/executor. Importing it needs pragma(Pragma.AllowUnsafe).
Task :: struct(_p : *void);                    // a task header. Move-only, !Send, !Sync; Drop releases through the header
impl(Task,
  retain : (fn(fut : *void) -> Task),          // from an entry's `fut`; takes one reference
  start : (fn(self : &Task) -> unit),          // cold: run to the first suspension. Otherwise nothing
  resume : (fn(self : &Task) -> unit),         // run a scheduled task. Nothing if it is terminal or aborting
  is_terminal : (fn(self : &Task) -> bool),
  io : (fn(self : &Task) -> Io)                // the Io it was started under
);
```

- **Builtins, not offsets.** Each method is a compiler builtin over the
  header (`__yo_task_*`), as `JoinHandle`'s methods are today
  (`__yo_join_handle_state_raw`). Yo code never reads the prefix, so the
  layout stays codegen's.
- **No `Executor` trait now.** `IoVTable` is the interface, as Zig's vtable
  is, and a struct literal already forces every entry to be filled. A trait
  that generates the table and its `ctx` casts is sugar; it is considered
  after two in-tree executors show what repeats. *(Amended, §15: the trait
  that fills the table, `IoOps`, lands with those two executors. It is still
  not the interface: no signature is generic over it but `Io.from`'s.)*
- **Completing an operation** (`op.complete(result)`, handing back the `Task`
  to schedule) is designed with AFA-8's `IoOp`, not before: guard rail 5
  already holds operation decorators for that.
- **Wake routing.** The two wake functions of §0 become "schedule this task
  on its own executor": they read the task's `Io` through `io_offset` (D12),
  take today's direct path when the table is the native one, and call
  `schedule` otherwise. This is the one indirect call of §2 (b).
- **The stability promise** is the IO plan's, extended to this module: the
  operations of `Task`, the executor entries and their contracts change only
  in a PR that updates the compiler, `std/async/executor`, this plan and the
  async suite together. Layouts, offsets and state numbers are not part of
  it. The module is marked unstable until two in-tree executors use it.
- **Guard rail 5 is amended, not dropped**: outside a module that imports
  `std/async/executor`, `spawn` and `run_until` still only forward.

## 9. Cancellation

| | Zig (`cancel`) | Yo (abort) |
| --- | --- | --- |
| Request | `future.cancel(io)`: request, then wait; returns the result | `h.abort()` returns at once; an await of the handle then gives `.None`, or the value if the task had completed |
| What the task observes | `error.Canceled` at its next cancellation point; it may clean up, and may carry on | Nothing. It is never resumed. The abort walk drops its live locals in place |
| Clean-up | `defer`, `errdefer` | `Drop` |
| A dropped handle | must be awaited or cancelled | detaches the task |
| An operation in flight | the implementation's business | `cancel_pending`; the block lingers in `-4` until the operation retires |

**D9: keep abort.** It is compiler-owned and asks an executor for three
things:

1. Each operation the executor defines has a cancel that answers "retired
   now" or "will complete later" (the shape is AFA-8's).
2. A completion that arrives for an aborting task is still delivered: it is
   what releases the block.
3. `Task.resume` is the only way a task runs, and it checks the header
   itself, so a stale entry in a user's ready queue is harmless.

**No `error.Canceled`.** A cancellation the task can catch and ignore is a
second cancellation protocol beside `Drop`, in the release cycle that deletes
`unwind`. **No `cancel(io)`.** `abort` followed by an await is the same
composition.

**Abort across threads is a message.** The handle of a `spawn_send` task is
the local proxy. Aborting or dropping the proxy fires a `Waker` that the
worker-side wrapper registered on its own loop; the wrapper then aborts the
real task as a scoped child, on the worker. The proxy reads `Aborted` at
once, and the worker's task is aborted when its loop drains the wake. That
is sound without any wait: a `spawn_send` task owns everything it captured.

## 10. What must be settled before AFA-4 and AFA-5, and what waits

Little is frozen by v0.2.84–85. The C layout is not a public ABI and can
change in any release. What is expensive to change later is what the prelude
declares (a Generation A and B pair each time) and what user code is written
against.

**EX-0: three requests to the lanes in flight.**

1. **E-6c and AFA-4 keep `io_offset`** (done: AFA-4b added it, E-6c left it
   the table's only effect entry). The E-6 ruling removes `set_effect`
   and `bundle_size` and leaves a per-type `io_offset` as "AFA-4's choice".
   Choose yes, for every task-header type, not only `BoxFuture`'s. AFA-4
   needs it to start an erased block; D12 needs it to find a task's
   executor.
2. **AFA-5 declares `BoxFuture(T)` with `impl(…, !Send())` and `impl(…,
   !Sync())` written out**, and reserves no parameter for a marker (D11).
   Its arity is E-6's.
3. **The `spawn` entry's doc comment and the IO plan's §3 state D3**: same
   thread, never transferred, `fut` may point inside another block. E-6a's
   `io.spawn(f)` gains no bound. AFA-4's `io.spawn_scoped` reaches an
   executor through `spawn` or not at all; either is fine.

**Nothing else changes in AFA-3 or AFA-4.** In particular: no atomic header,
no thread field in a block, no change to the frame's `Io` slot, no change to
`JoinHandle`. *(§16.4: still true of its layout. `JoinHandle.await` loses its
`io` parameter, and the frame's `Io` slot is what the wait reads.)*

**Waits for after 0.3:** a cold future's `Send` (EX-1), `submit` and
`io.spawn_send` (EX-2), the `Task` builtins, `schedule`, `post` and the
reactor split (EX-3), a `Send` erased future, a `turn` entry, an `Executor`
trait, and K5.

## 11. Stages

Sizes are rough and count compiler, runtime C, std and tests together.

| Stage | When | Seed | Content | Size | Acceptance |
| --- | --- | --- | --- | --- | --- |
| **EX-0** | v0.2.84 | no | This plan. §10's three requests, carried by the AFA and E-6 lanes | docs, plus about 30 lines in those lanes | The `spawn` doc comment states D3; `BoxFuture`'s markers are explicit; `io_offset` survives E-6c |
| **JH-A** (§16.8) | v0.2.88, after E-6c-2 | A | The compiler accepts `h.await()` beside `h.await(io)`: with no `io`, a wait on a task that is not terminal runs on the task's own `Io`. `yo fix --handle-await` | about 250 lines | `h.await()` passes in `tests/async/join-handle.test.yo` against the unchanged prelude; a handle spawned through a counting decorator is waited through that decorator; no emit-diff at a `h.await(io)` site |
| **JH-B** (§16.8) | v0.2.89, built (on the seed that carries JH-A) | B | The prelude's two builtins drop `io`; std, tests, benches, both doc languages, the pack and the instruction files are swept (333 sites, §16.9); the `h.await(io)` lowering and the fix rule are deleted; `yo effects` reports a handle parameter as kind `io`; EX-0's request 3 | about 100 lines of compiler and std, plus the sweep | `git grep -E '\.await\(io\)' -- std src tests docs pack scripts` finds only the user-method test and the note's own cli-case (§16.9); `h.await(io)` is E0603 with a note; develop's battery |
| **EX-1** | after AFA-7 and E-6c (one lowering, no row) | A | A cold future's `Send` and `Sync` derived from its capture struct; `Impl(Future(T), Send)` as a bound; E0602 names the capture | about 300 lines | §0's program type-checks and runs under TSan; a future capturing an `Rc`, an `Io` or a borrow is rejected with the capture named |
| **EX-2** | after EX-1 | A, then B | `submit` in the native table (A), then in the prelude with `io.spawn_send` and `pool.io` (B); the worker loop interleaves; `join_all` counts tasks; both doc languages | about 1,000 lines, two releases | A `spawn_send` fan-out on a pool of 4 uses 4 threads and joins every result; the same program on the native `Io` runs on one. Abort of a proxy aborts the worker's task. `tests/thread-pool*.test.yo` and the TSan leg stay green. `async-chain`'s `spawn` row is no worse |
| **EX-3** | after AFA-8 | A, B, C | `std/async/executor` (`Task`; `IoOps`, `Io.from` and `Io.from_raw`, §15), `schedule` and `post`, operation completion on `IoOp`, wake routing with the native fast path, the reactor linked on demand, guard rail 5 amended. Two in-tree executors as the proof: a deterministic simulation executor in `std/io/sim` (virtual time, a seeded schedule) and a blocking `Io`. From §16: the `executor` entry beside `schedule` and `post`, and in Generation B the root `global_io` declaration (GI) and the strict check (XE) | 2,000 to 3,000 lines, three releases; GI and XE add about 600 | The async suites pass unchanged on the simulation executor. A program with a sync `main` and the blocking `Io` links no reactor (checked on the emitted C). `async-chain` rows are within noise of their AFA-8 numbers on the native `Io` |
| **EX-4** | deferred | | K5: the IO plan's §7 prerequisites, in its order | unsized | A measured workload the per-thread model cannot serve |

EX-1 and EX-2 do not wait for AFA-8. EX-3 does: before it, an operation is a
heap cell whose shape AFA-8 replaces.

### 11.1 What the simulated `Io` takes in, and its first step

**This document owns the simulated `Io`** (2027-01-01, [`VERDICTS-142`](../verdicts/VERDICTS-142-native-sources-the-main-thread-and-std-gaps.md) §B5).
COMPOSABLE_EFFECTS §3.9, EFFECT_TS FX3, SILK SK8, BLOOD BL11, ROC RO23 and GitHub issue #3137 each asked for a part of it; the parts are these.

- **First, apart from EX-3: a clock read beside a timer goes through `io`** (FX3, adopted; S, in any release). `Instant.now_on(io)` reads `IoVTable.now`, which nothing calls
  today. The rule: *a time that is compared with, or subtracted from, what an `io` timer waits on is read from that `io`.* `Instant.now()` stays a blocking
  system call for code with no loop. The sites (read 2027-01-01): `Interval.tick` and `interval` in `std/time/sleep.yo`, and the idle stamp of a connection with its comparison in
  `std/http/client.yo`. `scripts/check-io-guard-rails.sh` lists an `Instant.now()` in a std function that has an `io` parameter. The PR checks that
  the native `now` and `Instant` count from one start, or `now_on` converts. Without this step, a test clock is only as good as the least careful clock read in std.
- **Virtual time moves by itself** when every task waits on a timer, and `sim.advance(d)` moves it for a test that must see a state in between (FX3's Q4).
  Effect's clock moves only when the test says so, and every timed test there is fork, adjust, join.
- **Stand-ins are std modules, not test helpers** (SK8): an in-memory file system, and a scripted peer for the network.
- **A failure is scripted by the index of the operation**: the second read answers `EIO`, the fifth finds no space (BL11). The network's failures have the same form.
- **Acceptance gains one test** that asserts the virtual time of a cancellation and of the cleanup after it (BL11).
- **Recording a run and replaying it** (RO23) is a decorator over the same operations, and is not part of EX-3.
- **The clock is in the `Io`.** There is no separate clock service and no test context type: a test passes another `Io`.

A window or a game loop that owns the process's main thread is kind K3 of §3: it turns Yo's loop from its own, which is this stage's second use beside tests.

## 12. Risks

| | Risk | Answer |
| --- | --- | --- |
| R1 | **Wake routing slows the native path.** One load and one compare per wake | AFA-3 already removes most wakes: an embedded child returns to its parent by a direct call. Measured on `async-chain`'s `pingpong` and `spawn` rows in EX-3; the stage does not land with a regression |
| R2 | **D3 is a contract the compiler cannot check.** A user `spawn` that hands a task to another thread is a data race on a non-atomic header | Building a table needs the pragma (from EX-3, implementing `IoOps` does, §15). The entry's doc comment states it. In-tree executors run the async suite under TSan |
| R3 | **An `Io` can outlive its executor** (§5) | The contract [`ALLOCATOR_PLACEMENT`](../reference/ALLOCATOR_PLACEMENT.md) ("Lifetime") gives an `Allocator`: the state outlives every copy of the value and does not move while one exists. `Io` is escapable by design and gets no origin. *(Amended, §15: the origin is checked where the value is made. `Io.from` takes a static state and a local is E0923; the contract is left to `Io.from_raw`.)* |
| R4 | **A decorator does not follow a `spawn_send` task.** The worker starts it under the worker's own `Io` | Accepted. A simulation is single-threaded (the pool plan already says so). An executor that wants decoration on its workers builds each worker's `Io` itself |
| R5 | **A user executor must redo the native loop's liveness rules**: the live-waker count, the blocking bracket, quiescing foreign posters (D7) | `post`'s contract names them. The simulation executor is the worked example. A hang in a user executor is that executor's bug, and the native loop's wake-deadlock report does not cover it |
| R6 | **Each new table entry is a Generation A and B pair**: the native table is filled by label from the prelude's declaration, and an unknown label is an internal compiler error | EX-2 and EX-3 schedule the pair. `submit`, `schedule` and `post` are three entries in two stages, not one per release |
| R7 | **EX-1 leans on "the body's `io` is not a capture"** and on the capture struct being the whole cold value | It waits for AFA-7 and E-6c for that reason. A hot `IoFuture` captured in a future holds a raw pointer and stays `!Send` |
| R8 | **Two ways to reach a pool**: `spawn(&pool, cb)` and `io.spawn_send(f)` | They differ in kind: explicit placement of a closure, and "the executor decides" for a future. EX-2's docs say which to pick |
| R9 | **The Zig facts are from memory** (§1) | Nothing in §4 depends on an unsure one. Re-read `lib/std/Io.zig` before quoting Zig in user docs |
| R10 | **Scope before 0.3.** Any of EX-1 to EX-3 inside the freeze competes with AFA and E | Only EX-0 is inside it |

## 13. Rejected

- **An executor parameter on `Future` or `Io`** (`Future(T, X)`, `Io(X)`). It
  forks every signature in std on a value known only at run time. D1.
- **A `Send` bound on `io.spawn`.** It would make every task `Send` to serve
  the minority that cross threads, and it would reject the `Rc`-capturing
  tasks the per-thread model exists for. tokio pays this and offers
  `spawn_local` as the escape; Yo's default is the local one.
- **Renaming to tokio's pair** (`io.spawn` for the `Send` one, `io.spawn_local`
  for today's). It matches Rust's names and inverts the default: the cheap,
  always-legal spawn would get the longer name.
- **`io.concurrent` as the name.** In Zig it means "must not run inline",
  which every Yo `io.spawn` already guarantees. The property this entry adds
  is `Send`, so the name says `send`.
- **One `Io` value shared by a pool's threads** (Zig's `Threaded.io()`). It
  needs `Io` to be `Send`, which drops rule 3 and with it the reason a
  captured `io` is rejected at `spawn_send`.
- **No entry on `Io`, only `ThreadPool.spawn_async(&pool, f)`** (the IO
  plan's §4 sketch). It works and needs no table change. It also means a
  library that takes only `io` can never use a pool the program chose, which
  is the property the maintainer's question is about. `submit` is one entry,
  and the native table implements it in one line.
- **Moving the task block to the worker** instead of the cold value. It
  needs a block that is allocated on one thread and released on another, an
  executor-written `Io` at the start, and a rule for the per-thread pools,
  all to save one small allocation per hop.
- **A `Send` `JoinHandle`.** It needs an atomic task kind. The proxy gives
  the same surface with what exists.
- **An `Executor` trait as the interface** (§8; §15's `IoOps` fills a
  table and is not an interface), **`error.Canceled`** (§9),
  **an `Init` for `main`** and **a program-wide default executor** (§5;
  amended by §16.5 for the root declaration).
- **Stackful fibers, fiber stealing, and an `Io` whose `io.async` body runs
  on another thread**: rejected by the IO plan's §7, unchanged.

## 14. What this plan amends when it is adopted

Nothing is edited by this PR. On adoption:

- IO plan §4 and §7: "a separate entry point, `ThreadPool.spawn_async(fut)`"
  becomes `io.spawn_send` for the unstarted case; the migrating executor
  keeps its list and its trigger. §3 gains D3 and, at EX-3, `schedule`,
  `post` and the `Task` operations. Rule 4 and guard rail 5 gain the
  `std/async/executor` exception at EX-3.
- The pool plan's "A worker's `Io`" row, at EX-2.
- The E-6 ruling's "whether an erased `BoxFuture` start keeps a per-type
  `io_offset` is AFA-4's choice" is answered yes.
- ALLOCATION_FREE_ASYNC §1 ("Threads") names EX-1 as where a cold future
  becomes `Send`.
- `plans/ROADMAP.md` and `plans/README.md` gain this plan's line.
- `docs/*/ASYNC_AWAIT.md` and `docs/*/PARALLELISM.md` change with EX-2 and
  EX-3, in both languages, not before.
- From §15, at EX-3: the IO plan's §2.2 ("It hands `Io(ctx : &self, vtable :
  &MY_VTABLE)` to the code under test") becomes `Io.from` over a static
  state, rule 4 names `IoOps` as how a Yo-written `Io` fills its table, and
  guard rail 1 admits `std/async/executor`. The allocator half of the same
  amendment edits `ALLOCATOR_PLACEMENT.md` §11.1 at
  [`ZIG_STYLE_ALLOCATORS`](ZIG_STYLE_ALLOCATORS.md) A1.
- From §16: the IO plan's §2.1 (`JoinHandle.await` calls the task's own
  `Io`'s `run_until`, at JH-B) and its §2 and §3 (`global_io`, the `executor`
  entry, at EX-3); the user-facing statements each stage rewrites are listed
  in §16.10.

## 15. Amendment: a Yo-written `Io` is built from an `IoOps` impl

**Status: amendment, proposed 2026-12-02 (Fable 5.2). The maintainer asked
whether a vtable value, and not a trait, is the right interface for
`Allocator` and `Io`, and approved the answer's direction: keep the value,
declare a trait, build the value from an impl, change no layout. The shared
design is [`ZIG_STYLE_ALLOCATORS`](ZIG_STYLE_ALLOCATORS.md) §8: the reasons
the value stays `{ctx, vtable}`, the decisions T1 to T8, the probe, the
verdict against `Dyn`, the origin rule and the cost. This section holds what
is specific to `Io`. It is built at EX-3, and nothing changes before that.**

**In one paragraph.** `Io` stays the two-word struct of §0, and D1 to D12
stand. At EX-3 a trait, `IoOps` (a working name), has one member per `IoVTable`
entry. `Io.from(&state)` builds the table from an impl and requires the state
to have the empty origin (`static`); `Io.from_raw(state)` does the same under
`pragma(Pragma.AllowUnsafe)` with no lifetime check. Both are std functions.
The native `Io` is untouched.

### 15.1 What this changes in the sections above

| Where | It says | It becomes |
| --- | --- | --- |
| D3 | The compiler cannot check a user's table, and building one needs the pragma | The contract sits on `IoOps`'s `spawn` member, in its doc comment. Implementing `IoOps` needs the pragma, because its receiver is a raw pointer. Building an `Io` from an impl does not |
| §5, first rule | `ex.io()` is the one place the executor's module builds an `Io`, under the pragma | `ex.io()` is `Io.from(&STATE)`. The module still carries the pragma, for its impl |
| §5, last rule; R3 | An `Io` has no origin, so a copy can outlive its executor; the answer is a documented contract | The value still has no origin (D1; the allocators plan's §8.6). A value made by `Io.from` cannot outlive its state, because the state is static. The contract remains for `Io.from_raw` only |
| §8, "No `Executor` trait now" | A trait that generates the table is sugar, considered after two in-tree executors | `IoOps` lands with EX-3's two in-tree executors, which are its first two impls |
| §13, "An `Executor` trait as the interface" | Rejected | Still rejected. `IoVTable` is the interface and `Io` is the only type a signature names. `IoOps` is how a table is filled; no function but `Io.from` and `Io.from_raw` is generic over it |
| R2 | Building a table needs the pragma | Implementing the trait does |

### 15.2 `IoOps`

```yo ignore
// std/async/executor (EX-3). One member per `IoVTable` entry, same labels;
// `state : *Self` where the entry has `ctx : ?*void`.
IoOps :: trait(
  /// The `Io` a provided member forwards to: the one a decorator wraps.
  /// `.None` for a complete executor.
  inner : (fn(state : *Self) -> Option(Io)),
  /// Start a cold task on this thread. Never hand it to another thread (D3).
  (spawn : (fn(state : *Self, fut : *void) -> unit)) ?=
    ((state, fut) -> match(Self.inner(state), .Some(i) => unsafe(i.vtable.*.spawn(i.ctx, fut)), .None => panic("spawn: this Io has no executor"))),
  (sleep : (fn(state : *Self, milliseconds : u64) -> IoFuture)) ?=
    ((state, milliseconds) -> match(Self.inner(state), .Some(i) => unsafe(i.vtable.*.sleep(i.ctx, milliseconds)), .None => IoFuture.completed(-ENOSYS)))
  // … one provided member per entry, in the two shapes above
);
impl(
  Io,
  from : (fn(generic(T : Type), state : &(T, static), where(T <: IoOps)) -> Io)(…),
  from_raw : (fn(generic(T : Type), state : *T, where(T <: IoOps)) -> Io)(…)
);
```

- **The receiver is `state : *Self`**, as `GlobalAlloc`'s and `AllocOps`'s
  are. A `&Self` receiver reaches a method by value, and `&mut Self` would
  claim an exclusive access that a `Copy` handle and a re-entrant
  `run_until` contradict (the allocators plan's §8.5).
- **Every entry has a provided body that forwards to `inner`, with the
  inner `Io`'s own `ctx`.** A decorator writes `inner` and the entries it
  changes. Today's decorator copies the native table and so hands its own
  `ctx` to native entries, which works only because they ignore it; a
  decorator over a decorator needs the forward.
- **A decorator that leaves `spawn` and `run_until` alone obeys guard rail 5
  by construction**: the provided bodies only forward `fut`.
- **A complete executor returns `.None`** and overrides what it serves. An
  operation it does not serve completes with `-ENOSYS`, which is the right
  answer on a target with no file system. An executor entry it forgot is a
  panic that names the entry, where a struct literal gave a compile error.
  EX-3's acceptance (the async suites on the simulation executor) is what
  catches that.
- **No bound on `T` but `IoOps`.** `Io` is `!Send`, so `Io.from` asks for no
  `Sync` (`Allocator.from` does, T7). The thread rule is D2's and stays a
  contract: every member but `post` is called on the owner thread.

*Judgment:* the provided-forward shape at about 0.6 until the two in-tree
executors are written against it.

### 15.3 Where an `Io` goes, and why none of it needs an origin

The value carries no origin (T4), so no rule is added at any use. Each row
says what makes the use sound.

| Where the `Io` goes | What holds |
| --- | --- |
| An embedded frame's `Io io;` slot (AFA-3, E-6) | A two-word copy, written from the await's receiver. It lives as long as its task's block |
| `io.spawn(f)` | The task is detached: its frames keep the receiver after the spawner has returned. Sound because the receiver's state is static (`Io.from`), is the thread's loop (`Io.native()`), or is under `from_raw`'s contract: the state outlives every task started under it |
| `io.spawn_scoped(f)` | The child lives in its parent's block. The same |
| `io.spawn_send(f)` (§7) | The `Io` does not cross. It is `!Send`, a future that captured it is E0602 at the call, and the worker's task runs under the worker's `Io` (D6). `submit`'s job is a `Dyn(FnOnce(io : Io) -> unit, Send)`, a trait object over the empty origin, which an origin-free `Io` parameter satisfies |
| A `Waker` token (EX-3: it names the `Io` that made the park) | A token crosses threads and outlives frames, and `post`'s contract asks for "the proof that `ctx` outlives every token" (§6). A static state is that proof |
| A decorator's `inner : Io` field | A copy by value (§15.4) |

**Nothing here requires a static origin at the use; `Io.from` required it
once.** Had `Io` carried an origin, `io.spawn`'s receiver would have had to
be `Io(static)`, and every function on a path to a spawn would have had to
say so (the allocators plan's §8.6).

| Written | Result |
| --- | --- |
| `Io.from(&STATE)`, `STATE` an unmarked module-level binding | Accepted: the empty origin (decision 47) |
| `Io.from(&local)` | **E0923**, at the argument |
| `Io.from(&MG)`, `mut(MG)` at module level | **E0916** |
| `Io.from_raw(addr_of(local))` | Accepted in a file with the pragma |
| A future that captured an `Io`, at `io.spawn_send` | E0602, as §7 has it |

No error code is new, and O10 (`Escapable`) gains no position: `Io` stays
`Escapable`, which is what `io.spawn`'s task, a module-level binding and a
capture require of it.

**Threads.** A module-level state is reachable by name from every thread.
PARALLELISM_RULES D1 already covers the common case: a `Send` closure may not
reach a module-level binding whose type is not `Send`, and a state that holds
an `Io` is not `Send`. A complete executor's state declares `impl(…,
!Send())` unless its members are thread-safe; `IoOps`'s doc comment says so.

### 15.4 Decorators

A decorator holds its inner `Io` by value: `Counted :: struct(inner : Io,
sleeps : Cell(i32))`.

- **`Io.from` works on it unchanged.** `Io` has no origin, so the state's
  type has none. `from` reads one thing, the place the state lives in, and
  that place must be static.
- **A chain is sound link by link.** The inner `Io` is the native one, or
  came through a door itself. A link made by `from_raw` carries its author's
  contract and nothing weaker follows from wrapping it.
- **A decorator on the stack is E0923 at `Io.from`.** That is today's test
  pattern (`tests/async/io-interface.test.yo`; the IO plan's §2.2,
  `Io(ctx : &self, vtable : &MY_VTABLE)`), and it is exactly the case that
  dangles: a task spawned through the decorator keeps its `ctx` after the
  frame is gone. A test declares the state at module level, or uses
  `Io.from_raw` in a file with the pragma and joins every task it spawned,
  as that test does. `std/io/sim` keeps its state static.

### 15.5 The native `Io`, and cost

- **The native `Io` has no `IoOps` impl.** Its table is emitted C, filled by
  label from the prelude's declaration, and `Io.native()` returns it. It is
  one of the three hand-written tables T6 keeps. R6 is unchanged: a new
  entry is still a Generation A and B pair for the native table. For a
  Yo-written `Io` a new entry is a new provided member, and no impl breaks.
- **Cost.** The table is an ordinary `IoVTable` and the call site is
  unchanged (the allocators plan's §8.7). A provided forward is what a
  hand-written decorator entry does: read the inner `Io`, one indirect call.
  `.None` costs a complete executor one predicted branch per forwarded
  entry, and it forwards none it serves. An `io.await` inside a task still
  calls no entry, and R1 (wake routing) is unchanged: a decorator's table is
  not the native one, so its wakes take the `schedule` path, as §8 says.

### 15.6 Stage, and the lanes in flight

- **EX-3 gains** `IoOps`, `Io.from` and `Io.from_raw` in
  `std/async/executor`. Its two in-tree executors are `IoOps` impls.
  `tests/async/io-interface.test.yo` moves to an impl. The IO plan's guard
  rail 1 (no `io.vtable.<op>` call outside `std/sys`) admits
  `std/async/executor` as a second home. *Judgment:* 150 to 300 lines on top
  of EX-3's size.
- **It waits for AFA-8 with the rest of EX-3.** AFA-8 changes the shape of
  the operation entries, and a trait of 49 members written before it would
  be written twice. Until then a Yo-written `Io` is built as today, under
  the pragma.
- **EX-0 gains no fourth request.** AFA-3, AFA-4, AFA-5 and E-6a to E-6c do
  nothing for this amendment. Two facts they already keep must stay true:
  the fields are named `ctx` and `vtable`, and every `IoVTable` entry takes
  `ctx : ?*void` first (codegen refuses a field that does not).
- **A per-worker state** (K4 written by a user) is made at run time, so it
  needs a safe source of `static` that is not a module-level binding: the
  allocators plan's §8.9, item 4 (`Box.leak`). Whether a lend of a
  `thread_local` binding may count as static is checked at EX-3; it must
  never be `Send`.

### 15.7 Decided 2026-12-02 (the maintainer adopted every recommendation)

1. **The origin is checked at `from`; the value carries none.** The
   allocators plan's §8.9, item 1. *Recommendation:* confirm.
2. **`inner : Option(Io)` with a provided forward on every entry** (§15.2),
   against a trait with no provided member, which keeps the compile error
   for a forgotten entry and makes every decorator write 49 forwards.
   *Recommendation:* the provided forwards. Decorators are the common case.
3. **A decorator-only `IoOps` before AFA-8**, so tests drop the pragma
   sooner. *Recommendation:* no. The operation members would be rewritten at
   AFA-8, and the tests that build an `Io` are few.

## 16. Amendment: a task's wait runs on its own `Io`, the root declares `global_io`, and a task waits only on its own executor

**Status: amendment, designed 2026-12-10 (Fable 5.2) and adopted by the
maintainer that day. JH-A and JH-B are built (v0.2.88, v0.2.89, §16.8); GI
and XE are not. The fact base is `origin/develop`
`3882a2ec3`; "measured" means a program compiled that day with the v0.2.86
seed against this tree's `std/`.**

The maintainer asked three things. Users may define their own executors, so
can `io.spawn(f)` or `io.await(f)` reach the wrong `io`? Should they become
`fut.await()` and `fut.spawn()`? And should `Io` be like `Allocator`: a
global one plus placement by argument, with a similar memory layout? The
coordinator answered with three changes, which the maintainer accepted as a
direction. This section checks each against the tree, decides the open
points and gives each part a stage. §16.13 lists where it departs from the
coordinator's proposal.

**In one paragraph.** The surface of D1 stays: a future is cold, so the `io`
of `io.await(f)` and `io.spawn(f)` is not an executor the future could
disagree with; it is the one the body runs under. The one entry that could
name the wrong executor is `h.await(io)`, where the task is already running
and the argument only chooses whose `run_until` drives. It becomes
`h.await()`: the wait runs on the `Io` the task was started under, which the
task block has recorded since E-6 and D12. The handle stays one pointer, as a
`Box` placed in an allocator does: the block names its owner, the handle does
not. After 0.3, with EX-3, the root module may declare `global_io`, the
sibling of `global_allocator`, which chooses what the runtime's entry points
hand out; and the strict mode `yo test` already arms panics when a task
waits on an executor that is not its own.

### 16.1 What stays, and why

`io.async`, `io.await(f)`, `io.spawn(f)` and `io.spawn_scoped(f)` keep their
spelling and meaning (D1, and the E-6 ruling's "the receiver is the `Io` the
task runs under").

- **There is no wrong `io` for a cold future.** A future value holds its
  captures and has run nothing (ALLOCATION_FREE_ASYNC §1). The body's `io` is
  its binder, written from the receiver when the future starts. Awaiting one
  future under a decorator and another under the bare loop is the feature K1
  exists for.
- **`fut.await()` and `fut.spawn()` need an executor the call does not
  name.** That is a current executor per thread: the thread-local
  [`ALLOCATOR_PLACEMENT`](../reference/ALLOCATOR_PLACEMENT.md) B1 and B2
  deleted for allocators. It cannot be a defaulted parameter either: a
  default is a compile-time value
  (`issues/fixed/2026-12-06-should-a-declaration-give-a-parameter-a-default-value.md`,
  "Nothing new in the language"), and an `Io` is a run-time one. And the
  signature would stop saying that the function runs tasks:
  `docs/en-US/CAPABILITIES.md` makes the `io : Io` parameter the capability.
- **`fut.await(io)` is a respelling.** The same two values meet at the same
  call, and no error becomes impossible.

### 16.2 What is true today

- **A handle is one pointer.** `JoinHandle(T)` and `ScopedJoinHandle(T)` are
  `struct(__future : *T)`, move-only, `!Send` and `!Sync` (`std/prelude.yo`).
- **`h.await(io)` drives whatever `io` it is given.** It is the builtin
  `__yo_join_handle_await(self, io)`. In a sync context and in a task alike
  it lowers to `io.vtable.run_until(io.ctx, fut)` and then reads the result
  (`generate_join_handle_await`, `src/codegen/exprs/await.yo`). Nothing
  relates the argument to the task.
- **No wrong executor is reachable yet.** A thread has one complete executor,
  the native loop; a handle cannot leave its thread; and a Yo-written `Io`
  forwards `run_until` (guard rail 5).
  `tests/async/io-interface.test.yo` ("a sync await through a field receiver
  and JoinHandle.await call the handed Io's run_until") awaits a natively
  spawned handle through a decorator, and passes because the decorator
  forwards.
- **It becomes reachable at EX-3.** A test body holds the native `io`, builds
  a simulation executor and spawns on it. `h.await(io)` with the native `io`
  then drives a loop that never runs the task, and hangs.
- **A task already records its `Io`.** `io.spawn(f)` and a sync-context
  `io.await(f)` copy the receiver into the root frame's `Io` slot before the
  entry is called (`__yo_future_set_io`, `src/codegen/types/generation.yo`),
  and the task type's table says where the slot is (`io_offset`;
  `_slot_io_offset`, `src/codegen/exprs/async.yo`; D12, built by AFA-4b and
  E-6c-1). Measured: a state machine and a no-await `sync_fut_t` both carry
  `io_offset = offsetof(…, __yo_param_0)`; a body with no binder is rejected
  ("expected 1 regular parameters, got 0"), so every `io.async` task has the
  slot once E-6c-2 has deleted bundle rows.
- **One header kind has no slot: an operation cell.**
  `io.spawn(io.vtable.*.sleep(io.ctx, ms))` compiles, the header's `vt` is
  null, and `__yo_future_set_io` writes nothing. Three tests do this
  (`tests/async/join-handle.test.yo`, `tests/async/sm-protocol.test.yo`
  twice); std does not, and guard rail 1 keeps `IoFuture` inside `std/sys`.
- **`h.join(io)` does not use its `io` to reach the task.** The argument is
  the receiver of the `io.async` that builds the cold future. The body parks
  on its binder's `io`, registers the park as a waiter of the task
  (`__yo_join_wait_add`) and ends with `self.await(io)` on a task that is
  terminal by then (`std/async/index.yo`). A scoped child's join ends in
  `__yo_scoped_join_handle_await(self, io)` the same way. `join_all`,
  `race`, `any`, `race_first` and `any_first` are futures built on these.
- **`abort`, `state`, `is_finished`, `as_ptr` and `Thread(T).join` take no
  `io`.** `spawn_blocking` returns a future, not a handle; it makes its park
  on its `io` parameter and brackets the native loop by name
  (`__yo_async_loop_self_ptr`, `__yo_async_blocking_begin`, `std/thread.yo`).
- **One function decides what an entry point is handed.**
  `entry_param_c_value` (`src/codegen/utils/index.yo`) emits
  `__yo_io_native()` for `main`'s `io` (`_main_call_args`) and for a
  `Thread` or pool closure's (`src/codegen/exprs/parallelism.yo`). std never
  calls `Io.native()`: one test, one cli-case and the manual do.
- **`global_allocator` is built** (ZIG_STYLE_ALLOCATORS C0 Generation A,
  v0.2.87): an entry-module `::` declaration, checked by E0960 to E0965.
  E0941 to E0959 and E0966 upward are free on develop and on every
  `v0286` to `v0289` branch of the remote.
- **Yo has no debug build.** `--release` was removed as an alias of
  `--optimize 2`, and std has no assertion that compiles out
  (`std/assert.yo`, "Stability"). The existing opt-in async check is
  `YO_ASYNC_STRICT=1`: a cached read of the environment in
  `__yo_async_poll_step` (`src/codegen/async/runtime-core.yo`), set by
  `yo test` for every test binary (`src/main.yo`).
- **`yo effects` reads an `Io` out of a parameter's type**: the prelude `Io`,
  or a struct or enum that holds one, two levels deep
  (`_effect_kinds_of_type`, `src/main.yo`). LH-5a, in flight for v0.2.87,
  walks the whole type.
- **EX-0's request 3 has not landed.** The `spawn` entry's doc comment says
  "Start a cold future as a task on this loop", and neither it nor the IO
  plan's §3 states D3. Requests 1 and 2 landed.

### 16.3 Decisions

| | Decision |
| --- | --- |
| **X1** | D1 stands. No `fut.await()`, `fut.spawn()` or `fut.await(io)`, and no current executor per thread |
| **X2** | **`JoinHandle(T).await` takes no `io`.** A wait on a task that is not terminal calls `run_until` on the `Io` the task was started under |
| **X3** | **The task block is the record, and the handle stays one pointer.** The wait reads the root frame's `Io` slot through the task type's `io_offset`. No method hands that `Io` out of a handle |
| **X4** | **A wait on a terminal task calls no entry.** `join`'s last step and a scoped child's are such waits, so `__yo_scoped_join_handle_await` loses its `io` too |
| **X5** | **`join`, `join_all`, `race`, `any`, `race_first`, `any_first`, `timeout` and `select` keep `io`.** It is the receiver of the cold future they build, as in every function that returns one |
| **X6** | **An operation cell has no slot, and its wait drives the thread's native loop**, which is the only executor that makes a pending cell today. At EX-3, `io.spawn` and `BoxFuture.new` of an operation value are rejected (E0971), unless AFA-9 has removed the cell by then |
| **X7** | **`global_io :: <value>;` in the entry module chooses what the runtime's entry points hand out**: `main`'s `io`, a `Thread` closure's, a pool task's, a test body's. The value's type implements `GlobalIo`, a per-thread factory. With no declaration it is the native `Io`, as today |
| **X8** | **No `Io` is reachable by name.** There is no `Io.global()`. Reading `global_io` as a value is an error, and `addr_of(global_io)` needs the pragma that `Io.native()` needs |
| **X9** | **A task registers a wait only with its own executor.** Under `YO_ASYNC_STRICT=1` a wait that crosses executors on one thread panics where it is registered. Two `Io` values name one executor when their `executor` entries answer the same pointer; a decorator forwards the entry |
| **X10** | X2 to X5 land before the 0.3 freeze, as JH-A (v0.2.88) and JH-B (v0.2.89). X6's rejection, X7, X8 and X9 land with EX-3's Generation B |

*Judgment:* X3 at about 0.85, against a handle that stores a copy of the
`Io` (§16.12). X7 at about 0.7: it reverses §5, on the evidence of §16.5.

Registry: this amendment adds the rows `USER_DEFINED_IO_EXECUTORS.X2`, `.X7`
and `.X9` to `plans/DECISIONS.tsv`. It changes no row.
`ERRORS_AS_VALUES.future-no-row` ("the `Io` is the receiver of
`io.await`/`io.spawn`") is X1, and `VALUES_AND_OWNERSHIP.A3` (the handle is
move-only, and joining consumes it) is untouched.

### 16.4 Change 1: `h.await()`

**The signatures.** Everything not listed is unchanged.

```yo ignore
// std/prelude.yo, from JH-B
extern(
  "Yo",
  __yo_join_handle_await : (fn(generic(T : Type), self : JoinHandle(T)) -> Option(T)),
  __yo_scoped_join_handle_await : (fn(generic(T : Type), self : ScopedJoinHandle(T)) -> Option(T))
);
impl(generic(T : Type), JoinHandle(T), await : __yo_join_handle_await);

// std/async, unchanged: a function that builds a cold future takes `io`
join : (fn(self : Self, io : Io) -> Impl(Future(Option(T))))      // on both handle types
join_all : (fn(generic(T : Type), handles : ArrayList(JoinHandle(T)), io : Io) -> Impl(Future(ArrayList(Option(T)))))

// What a program writes
h := io.spawn(work(io));
r := h.await();                   // main, or any plain function: drives the task's own loop
r := io.await(h.join(io));        // inside a task: suspends
```

`abort`, `state`, `is_finished`, `as_ptr`, the two `Drop` impls,
`Thread(T).join` and `spawn_blocking` are unchanged: none takes an `io` to
reach a loop.

**The lowering.**

```c
void* fut = h.__future;
if (state(fut) != -1 && state(fut) != -2) {     // not terminal (X4)
  Io io;
  if (__yo_task_io(fut, &io))                   // the root frame's Io slot, at vt->io_offset
    io.vtable->run_until(io.ctx, fut);
  else
    __yo_io_run_until(fut);                     // an operation cell: the native loop (X6)
}
/* read the result and release the handle's reference, as today */
```

`__yo_task_io` is emitted beside `__yo_future_set_io`, which writes the slot
it reads. It is the reader EX-3's `Task.io()` needs (§8), built early.

*As built in JH-A:* `__yo_task_io(fut, &io, sizeof(io))` is emitted only in a
program that has a wait without `io`, at the end of the declarations, so a
program with none emits the C it did before. Its text lives beside the
runtime block that defines `__yo_future_set_io`
(`emit_task_io_reader`, `src/codegen/types/generation.yo`). The evaluator
accepts the omitted argument for `__yo_join_handle_await` only; codegen
lowers either builtin without one (the lowering keys on the argument's
absence), which is what JH-B's std, with the one-parameter declarations,
needs from a JH-A seed.

*As built in JH-B:* the two declarations in `std/prelude.yo` lose the `io`,
`__yo_task_io` is emitted for every program with a handle's wait, the
omitted-argument rule and `yo fix --handle-await` are deleted
(`AGENTS.no-compat-shims`), and `h.await(io)` is E0603 with the note of
"The old spelling" above.

**Representation and size.** `JoinHandle(T)` stays `struct(__future : *T)`:
8 bytes in a local, in a frame that holds a handle across an `await` and in
each element of an `ArrayList(JoinHandle(T))`. A scoped child's block is
already a field of its parent's frame (AFA-6) and its handle one pointer
beside it; neither grows. The task block does not grow either: the `Io` slot
is the body's own parameter. So AFA-8's frames pay nothing, where a handle
holding its own copy would pay 16 bytes per handle.

**Why the slot can be trusted.** The handle holds a reference to the block
until its await or its drop, so the slot outlives the read. The slot is a
`Copy` parameter of the root frame: the abort walk drops nothing in it, and
the ASan poisoning of AFA-3 covers a finished child's await slot, not the
root's parameters. A spawned `BoxFuture` is a block of its body's type, with
that type's `io_offset`. A `spawn_send` proxy (D7) is an ordinary task on the
caller's loop.

**Decorators, and why change 1 compares nothing.** `h.await()` receives no
`Io`, so there is nothing to compare the owner with. The slot holds the spawn
receiver exactly. If that was a decorator, the wait calls the decorator's
`run_until`, which forwards (guard rail 5; §15.2's provided body). A
decorator's state must outlive the tasks spawned through it, which is
already the rule for their bodies (§15.4).

**X4.** A terminal task needs no loop, so the wait calls no entry. `join`'s
last line becomes `self.await()`, and the scoped builtin stops taking the
`io` it never needed. A decorator no longer sees a `run_until` call for a
task that had already finished. Inside a task, `h.await()` of a task that is
still running blocks and nests the loop, as `h.await(io)` does today, and
`YO_ASYNC_STRICT=1` panics there; `io.await(h.join(io))` stays the form for a
task.

**X6.** An operation cell is the one hot value of future type
(ALLOCATION_FREE_ASYNC §1), and `spawn` leaves it as it is: the handle is a
second view of a running operation. Through 0.3 only the native table makes a
pending cell: a Yo-written `Io` answers with `IoFuture.completed`, forwards,
or builds on the native `park` (rule 4). So driving the native loop is exact.
EX-3 lets a Yo-written executor complete an operation later, and then a
cell's loop cannot be read from the cell. EX-3 therefore rejects the two
expressions that put a cell behind a handle, statically, by the operand's
type: `io.spawn(op)` and `BoxFuture.new(op)`. The replacement is
`io.spawn(io.async((io : Io) => io.await(op)))`. With that error the
fallback branch is unreachable and is deleted, so the lowering names no
native symbol, which §5's reactor-on-demand rule needs. AFA-8 Generation C
already deletes the cell `sleep` and `park` that two of the three test sites
use.

**`h.await()` hides no effect.** A handle is made only by `io.spawn`, which
took an `io`; the function waiting on it was handed the handle; and it can
start no operation with it (X3: no accessor). In the words of
`docs/en-US/CAPABILITIES.md`, the wait takes "a value the caller hands
over". `yo effects` reports a parameter that is, or holds, a `JoinHandle` or
a `ScopedJoinHandle` as kind `io`, so a function that may run a loop still
shows in the report.

**The old spelling.** From JH-B, `h.await(io)` is E0603 (argument count),
with a note: "`JoinHandle.await` takes no `io`: the wait runs on the `Io`
the task was started under". Agents trained on earlier Yo will write the old
form, so the note is part of the change.

### 16.5 Change 2: the root `global_io` declaration

**What it decides.** Which `Io` implementation an entry point hands to code
that asks for one: `main :: (fn(io : Io) -> unit)`, the closure of
`Thread(T).spawn`, a pool task, a test body. Nothing else. A function still
reaches an `Io` only through a parameter.

**Why §5's rejection is reversed for this form.**

1. **The runtime owns entry points a `main` cannot reach.** §5's two-line
   `main` chooses the executor for what `main` awaits. A `Thread` closure
   and a pool task are handed `__yo_io_native()` by generated code, whatever
   `main` built, and std code that starts a thread passes that on. A program
   on a target with no native loop then has no `Thread` (§5 says so).
2. **The file does say it.** §5's objection was that `main`'s `io` would
   mean something the file does not say. The declaration is legal only in
   the entry module (E0966), the module that holds `main`.
   `global_allocator` set that precedent and its mechanism.
3. **EX-3's own acceptance needs it.** "The async suites pass unchanged on
   the simulation executor" has no other route: a test body is handed its
   `io` by the runner's generated `main`.
4. **It gives `main(io : Io)` a meaning with no native runtime.** One
   program text runs hosted and freestanding.

`yo.toml`, `build.yo` and a `yo compile` flag stay rejected: C0's Generation B
deletes `--allocator` for the same reason. D10's two signatures stand, and a
`main` that takes no `io` and builds its executor by hand stays legal.

**Grammar and rules.** They are C0's
([`ZIG_STYLE_ALLOCATORS`](ZIG_STYLE_ALLOCATORS.md) §7.1), with `GlobalIo`
for `GlobalAlloc`:

```yo ignore
// The entry module
{ Deterministic } :: import("std/io/sim");
global_io :: Deterministic(seed : u64(42));

main :: (fn(io : Io) -> unit)({
  io.await(app(io));              // the simulation's Io; so is every Thread's and every test body's
});
export(main);
```

- `global_io :: <value>;` at the entry module's top level binds a comptime
  value that is constant-emittable. The compiler emits it once, as the C
  static `__yo_global_io`.
- `addr_of(global_io)` names that static, and any other use of the name is
  an error (E0969), as for `global_allocator`.
- The value's type implements `GlobalIo`:

```yo ignore
// std/async/executor (EX-3)
GlobalIo :: trait(
  /// The calling thread's `Io`. The runtime calls it on a thread each time it
  /// hands that thread's code an `io : Io`. Every call on one thread answers
  /// the same value until `thread_exit`.
  thread_io : (fn(state : *Self) -> Io),
  /// The calling thread is ending: release what `thread_io` made for it.
  thread_exit : (fn(state : *Self) -> unit)
);
// The default, spelled out: `global_io :: Native;`
NativeIo :: struct();
impl(NativeIo, GlobalIo(thread_io : ((state) -> Io.native()), thread_exit : ((state) -> ())));
```

- **A factory, not an `Io`.** An `Io` is one thread's loop (D2), so one
  static cannot be the value. `thread_io` runs on the thread it answers for.
  The receiver is `state : *Self` for C6's reason: every thread calls
  through the one static.
- **Per-thread state** is the executor's: a `thread_local` binding in its
  module, or `Io.from(&STATE)` over one static state for a program that
  starts no thread (§15.3). A per-thread `Io` built at run time uses
  `Io.from_raw` until §15.6's safe source of `static` exists.
- **Codegen.** `entry_param_c_value` emits `thread_io` called on
  `&__yo_global_io` where it emits `__yo_io_native()` today, and
  `thread_exit` is called where the runtime runs its thread-exit hook (the
  main wrapper, and a thread's cleanup). With no declaration both are
  today's code.

**Errors.** Fresh codes beside C0's block; the PR that builds them checks
again that they are free.

| Code | Raised when |
| --- | --- |
| E0966 | `global_io` is declared outside the entry module, or in a library build |
| E0967 | The value is not constant-emittable (C0's rule: it owns a heap value, or holds a pointer that is not null, a function or `addr_of` of a `::` constant) |
| E0968 | The value's type has no `GlobalIo` impl |
| E0969 | `global_io` is read as a value |
| E0970 | On a target with no native runtime: an entry point takes an `io : Io` and the root declares no `global_io`, or `Io.native()` is called |
| E0971 | `io.spawn` or `BoxFuture.new` of an operation value (X6) |

**How it meets what exists.**

| With | Rule |
| --- | --- |
| `global_allocator` | Independent declarations with one rule set. `thread_io` runs after module initializers and may allocate. A `GlobalAlloc` method has no `Io` and cannot ask for one |
| `Io.native()` | Unchanged: the calling thread's native loop, under the pragma. A program links the reactor when it references it (§5), so a root whose `global_io` is not built on the native loop links none. A decorator used as `global_io` calls `Io.native()` in its `thread_io` |
| `main` | `main(io : Io)` receives `thread_io`'s answer. `main()` asks for nothing, and D10's hand-built executor is unchanged |
| `Thread(T).spawn`, `spawn(&pool, cb)`, `spawn_on` | The closure receives `thread_io`'s answer on the new thread; `thread_exit` runs when that thread ends. After EX-2 the pool's `submit` decorates that value (§7) |
| `spawn_blocking` | It brackets the native loop by name, which is wrong under any complete executor, declared or hand-built. GI moves the bracket behind the park's token (R5) |
| `yo test` | A test file is an entry module and may declare `global_io`. `yo test --io sim` is the runner's override, as `yo test --allocator debug` is the heap's: each test root is compiled as if it declared std's simulation executor, unless it declares its own. No `yo compile` or `yo build` flag exists |
| A library build | E0966. Whether a library's thread entries call the program's `thread_io` follows the ruling on `issues/retired/2026-12-09-does-a-yo-library-share-the-heap-of-the-program-that-links-it.md` |
| Freestanding and no-libc targets | Linux without a C library ([`FREESTANDING`](FREESTANDING.md) LN2, which is [`NO_LIBC_BY_DEFAULT`](NO_LIBC_BY_DEFAULT.md) P4) keeps the native runtime, so from LN2 an entry point gets its `Io` there with no declaration; at LN1 it is a floor target like the others. On a target with no loop of its own ([`FREESTANDING`](FREESTANDING.md), since 2027-01-01; the browser's `JsLoop` is its phase FA), `global_io` is how an entry point gets an `Io` at all; without it, E0970 |

**X8.** `Allocator.global()` exists because allocation is ambient
(`docs/en-US/CAPABILITIES.md`, "What every function may do"). An `Io` is a
capability, so the parity stops here: the declaration adds no accessor.
`addr_of(global_io)` is a raw pointer and so needs
`pragma(Pragma.AllowUnsafe)`, the gate `Io.native()` has. It is how an
executor's module reads its own state, a simulation's clock for one.

### 16.6 Change 3: a task waits only on its own executor

**The rule.** Every wait a task registers is registered with the executor
that runs the task. Two complete executors on one thread stay legal, in
sequence and nested: a test body on the native loop that drives a simulation
with a sync-context `sio.await(...)` is EX-3's own test shape. What cannot
work is a wait that crosses them: the task is suspended on a loop that the
thread is not driving, and nothing will wake it.

**Looking through decorators.** One entry is added to `IoVTable`, in the
Generation A and B pair that adds `schedule` and `post` (R6):

```yo ignore
/// The identity of the complete executor this `Io`'s tasks run on.
executor : (fn(ctx : ?*void) -> ?*void)
```

The native table answers its loop pointer. `IoOps`'s provided body forwards
to `inner`, and answers `state` when `inner` is `.None` (§15.2). Two `Io`
values name one executor when the answers are equal. A table copied from the
native one, today's decorator, answers the native loop without knowing.

**Where it is checked.** Three registrations, each with both `Io` values in
hand:

| Registration | Compared |
| --- | --- |
| An in-task `x.await(f)` or `x.spawn_scoped(f)` | `x` and the task's `Io`. Omitted at compile time when `x` is the body's own binder, the usual site. An operation's entry is called through the frame's `Io` (guard rail 1), so this covers operations by induction |
| A join wait (`h.join(io)`, and the list combinators' `_wait_any`) | The waiting task's `Io` and the joined task's |
| A park waited on (`p.wait(io)`) | The `Io` that made the park (its token, §6) and the waiting task's |

Not checked, because they are not waits of a task: `io.spawn(f)` on another
executor (a detached start), a sync-context `io.await` (it is the driver),
`h.await()` (it drives the owner) and `Waker.wake` (it goes through `post`).

**When, and what it costs.** The check is armed by `YO_ASYNC_STRICT=1`,
which `yo test` sets, beside the nested-loop panic that variable already
arms; it becomes the default when that one does. Unarmed, a registration
that was not omitted costs one cached load and a predicted branch. Armed, it
compares the two `Io` values word for word and calls the two `executor`
entries only when they differ. It adds no byte to a handle, a header or a
frame. The panic names the registration: "a task waited on another
executor: nothing will wake it while this thread drives only its own. Wait
from a sync context with `h.await()`, or start both on one `Io`."

*Judgment:* the rule is per wait, not per thread, at about 0.8. A `turn`
entry (§6, not decided) would let one executor drive another; the executor
that does so would then answer for both, and the rule is revisited there.

### 16.7 Parity with `Allocator`

| | `Allocator` | `Io` |
| --- | --- | --- |
| The value | `{ ctx, vtable }`, two words, `Copy` | The same, and `!Send` |
| A typed table | `AllocOps`, `Allocator.from`, `from_raw` | `IoOps`, `Io.from`, `from_raw` (§15) |
| Who records the owner | The placed block: an owner prefix `{ ctx, vtable }` | The task block: the root frame's `Io` slot, found through `io_offset` |
| The handle | `Box(T)`: one pointer | `JoinHandle(T)`: one pointer |
| The wrong owner | Impossible: a free routes by the prefix | Impossible from JH-B: a wait routes by the slot |
| With no record | An untagged block is the global allocator's | An operation cell is the native loop's (X6) |
| The root declaration | `global_allocator`: one static, shared by every thread | `global_io`: one static factory, one `Io` per thread |
| Reachable by name | `Allocator.global()`: allocation is ambient | Nothing: an `Io` is a capability |

### 16.8 Stages

| Stage | Release | Seed | Content | Acceptance |
| --- | --- | --- | --- | --- |
| **JH-A** | v0.2.88, branched after E-6c-2 merges | A | Compiler only. Against the prelude's two-parameter declaration the `io` argument of `h.await` may be left out, and codegen then emits §16.4's lowering; a call that passes `io` lowers as today. `__yo_task_io`. `yo fix --handle-await` drops the argument of a call resolved to the builtin (`AGENTS.no-compat-shims`). About 250 lines | `tests/async/join-handle.test.yo`: `h.await()` in `main`, in a plain function and as a `join` tail; a task spawned through a counting decorator and still suspended is waited through that decorator's `run_until`; a finished one calls no entry; an operation cell's handle still waits. No emit-diff at a `h.await(io)` site. A cli-case for the fix |
| **JH-B** | v0.2.89, built (once `SEED_VERSION` carries JH-A) | B | The prelude's two builtins lose `io`. `std/async`'s two lines. The sweep of §16.9 by the seed's `yo fix`. The compiler's pass-`io` lowering and the fix rule are deleted; E0603 gets §16.4's note. `yo effects`' handle kind. EX-0's request 3 (the `spawn` entry's doc comment and the IO plan's §3 state D3). The documents of §16.10 | The grep of §11's row finds only its two exceptions. `tests/async/io-interface.test.yo`'s second decorator test asserts the opposite of today's: a natively spawned handle's wait does not reach the decorator. `scripts/check-embedded-yo.sh`, `scripts/check-docs.py`, develop's battery |
| **GI** | EX-3's Generation B; target v0.3.3 | A | The `global_io` declaration, `GlobalIo` and `Native` in `std/async/executor`, E0966 to E0970, the entry and thread-exit calls, `yo test --io sim`, `spawn_blocking`'s bracket behind the park's token. One generation: std gains a trait and no use of a new builtin. About 400 lines | A root declaring the simulation executor runs `main`, a `Thread` and a pool task on it. A `main(io : Io)` under a root that declares the blocking `Io` links no reactor (checked on the emitted C). The five errors have cli goldens. The async suites pass under `yo test --io sim` (EX-3's acceptance) |
| **XE** | EX-3's Generation B; target v0.3.3 | A, B | The `executor` entry, in the pair that carries `schedule` and `post`; the three checks of §16.6; E0971. About 200 lines | Each of the three crossings panics with its message under `yo test`, and the same programs on one executor pass. Unarmed, `async-chain` and the channel ping-pong are within noise |

**Why JH fits before the freeze.** JH-A is seed-neutral and changes no
emitted C for existing code. JH-B needs no Generation C: the compiler's
source holds no `h.await(io)` (its 6 hits are comments and diagnostic
examples), so the old lowering goes in the PR that sweeps the tree. That
leaves v0.2.90 free. If JH-A misses v0.2.88, JH-B moves to v0.2.90. If it
misses v0.2.89 the pair moves to v0.3.1 and v0.3.2, and 0.3 ships
`h.await(io)`: the freeze is not held for it.

**Order against the lanes in flight.** JH-A reads the vtable E-6c-2
reshapes (`{resume, cancel_pending, io_offset}`), so it branches after that
merges. AFA-8 Generation B rewrites `join`'s body in v0.2.88; JH-B edits its
last line a release later.

**EX-3's target.** EX-3 had no release. So that GI and XE have one, this
amendment targets its Generation A at v0.3.2, B at v0.3.3 and C at v0.3.4,
after AG-1 (v0.3.1), which builds on the same state-machine lowering that
EX-3's wake routing edits. EX-3's Generation A follows AFA-9's Generation B
([`VERDICTS-119`](../verdicts/VERDICTS-119-afa9.md)): the operation members are
written once, and Generation C deletes C in the runtime only. A target, not a
gate.

### 16.9 The migration count

`git grep` on `3882a2ec3`, outside `plans/`, `issues/` and `code-reviews/`
(records; 109 more occurrences there are not rewritten). `.await(io)` is a
handle's wait at every site but one, because `io.await(io)` means nothing.
The one is `t.await(io)` in `tests/async/join-handle.test.yo`, a user type's
own method, which stays. The fix rule resolves the callee, which is why the
sweep is `yo fix` and not a text replacement.

| Where | Occurrences | Files | Note |
| --- | --- | --- | --- |
| `tests/` | 248 | 47 | 245 `.await(io)`, 13 of them in 12 cli-cases; `h.await(e)` twice and `h.await(fake)` once |
| `docs/en-US/ASYNC_AWAIT.md`, `docs/zh-CN/ASYNC_AWAIT.md` | 56 | 2 | 28 each: 24 in `yo` blocks, 4 in prose |
| `scripts/bench/` | 13 | 5 | |
| `src/` | 6 | 3 | Comments, and three example programs in `src/diagnostics-registry.yo` |
| `.github/` | 5 | 3 | Two instruction files; one program embedded in `install-scripts.yml`, which `scripts/check-embedded-yo.sh` compiles since E-6c-2 (`issues/fixed/2026-12-10-the-windows-build-run-smoke-in-install-scripts-yml-is-outside-the-embedded-yo-gate.md`) |
| `std/` | 4 | 2 | One call (`join`'s tail); three doc-comment mentions |
| `pack/context.md` | 1 | 1 | |
| **Total** | **333** | **63** | Plus the two prelude declarations and one `__yo_scoped_join_handle_await(self, io)` call |

Not migrated, by X5: 99 `.join(io)` and about 90 combinator calls.

### 16.10 Statements that become wrong, by the stage that rewrites them

Nothing below is edited by this amendment: the manual and the pack describe
the language as built.

- **JH-B.**
  - `docs/*/ASYNC_AWAIT.md`: every `handle.await(io)`; "Waiting for spawned
    tasks from inside a task" ("`handle.await(io)` is a blocking wait").
  - `docs/*/CAPABILITIES.md`: the `yo effects` kinds gain the handle.
  - `pack/context.md`: the async example's `a.await(io)`.
  - `.github/instructions/yo-design.instructions.md` (the `JoinHandle`
    block, three mentions) and `c-codegen.instructions.md` (the
    `handle.await(io)` lowering).
  - `std/prelude.yo`: the doc comments of `JoinHandle`, `await` and the
    `spawn` entry. `std/async/index.yo`: the module docs and `join`'s.
  - The IO plan's §2.1: "`JoinHandle.await` from a sync context becomes
    `io.vtable.run_until(io.ctx, f)`" becomes the task's own `Io`.
- **GI.**
  - `docs/*/ASYNC_AWAIT.md`, "An `Io` is a value": "`main` receives the
    calling thread's native `Io`. A `Thread` or pool task is handed its
    worker's", and the paragraph that says `Io.native()` "exists for the
    runtime's entry points".
  - `std/prelude.yo`: `Io`'s doc comment, the same sentence.
  - `docs/*/CAPABILITIES.md`: the "Start a thread" row ("an `Io` for the new
    thread's own event loop").
  - `docs/*/EXPLICIT_ALLOCATORS.md` gains the sibling declaration.
  - §5, D10 and §13 here, already marked.
- **XE.** `docs/*/ASYNC_AWAIT.md`: the `YO_ASYNC_STRICT=1` paragraph gains
  the second panic. The IO plan's §3 gains the `executor` entry.

### 16.11 Risks

| | Risk | Answer |
| --- | --- | --- |
| R11 | **JH is new work in two release rows that are already full**, with one release of slack before the freeze | JH-A is small and seed-neutral, and §16.8 says where the pair goes on each slip. 0.3 is not held for it |
| R12 | **A header with no `Io` slot.** The wait falls back to the native loop | True of an operation cell only, measured (§16.2); exact while only the native table makes a pending cell. EX-3 rejects the two expressions that hand one out (E0971) |
| R13 | **The slot holds a decorator whose state has died** (a decorator on the stack, today's test pattern) | The task's body already runs on that `Io`, so the program was wrong before the wait. `Io.from` requires a static state at EX-3 (§15.4) |
| R14 | **A program counted on choosing the loop**: `h.await(decorated)` on a natively spawned task, to see the wait | One test does. It asserts the new rule after JH-B. To observe a task's waits, spawn it through the decorator |
| R15 | **`global_io` changes every library's `Io` from one line** | That is its purpose, and `global_allocator`'s. An operation the executor does not serve completes with `-ENOSYS` (§15.2), which std returns as an `Err` |
| R16 | **A `thread_io` that is not idempotent** hands one thread two loops | The trait's contract; XE's check then fires on the first wait across them |
| R17 | **The strict check rejects a legal program**: one executor driven by another | None exists in the tree, and none can until a `turn` entry does (§16.6) |
| R18 | **E0966 to E0971 are taken by another lane first** | The building PR takes the next free codes; the numbers here are a reservation by convention only |
| R19 | **EX-3's target (v0.3.2 to v0.3.4) meets AG-2 and AG-3 in v0.3.2** | Both edit async codegen. EX-3's Generation A is runtime C and builtins; if they collide, EX-3 moves one release, and GI and XE with it |

### 16.12 Rejected

- **`fut.await()` and `fut.spawn()`**; **`fut.await(io)`**. §16.1.
- **A globally reachable `Io`** (`Io.global()`, or `global_io` readable as a
  value). `io : Io` in a signature would stop meaning anything, and the
  value would be wrong on every thread but one (X8).
- **A handle that stores its `Io`** (`struct(__future : *T, __io : Io)`),
  the proposal's wording. It works, and it gives an operation cell a
  recorded spawner. It costs 16 bytes in every handle, in every frame that
  holds one across an `await` and in every list element; it keeps a second
  copy of a fact the task block has; it changes a prelude struct the seed's
  codegen builds by field name; and it is not what `Box` does (§16.7).
- **The owner `Io` in every task header.** 16 bytes on every task and every
  operation, for a value the root frame already holds.
- **Deleting `JoinHandle.await`** and leaving `io.await(h.join(io))`. One
  spelling, no lowering to change. But a sync-context wait would then drive
  the awaiter's loop, which is the hazard, and X2 makes that wait correct by
  construction instead of checked in strict mode.
- **`h.join()` without `io`.** The argument does not reach the task's loop,
  so dropping it prevents no error (the argument made against
  `fut.await(io)`). The body would need an `Io` to write `io.async` with,
  which X3 does not give it. And `join` would be the one function returning
  a future that takes no `io`, beside `join_all(handles, io)`.
- **`JoinHandle(T)` as a `Future`, so that `io.await(h)` works.** A value of
  future type is cold (ALLOCATION_FREE_ASYNC §1), and a handle names a
  running task.
- **Keeping `h.await(io)` and checking `io` against the task's `Io`.** A
  redundant argument that can only be right or panic.
- **One executor per thread as the checked rule.** It rejects the nested
  simulation that EX-3's tests are made of. The rule is per wait (X9).
- **The check in every build.** A park is on the channel fast path that
  AFA-8 took to zero cells; the cost belongs to the mode that already arms
  the nested-loop check.
- **A check compiled in by a debug build.** Yo has none (§16.2).
- **`--io` on `yo compile` or `yo build`, a `yo.toml` key, a `build.yo`
  option.** §5, and C0's deletion of `--allocator`.
- **`global_io` as an `Io` value, or as an `IoOps` type.** One static cannot
  be every thread's loop. A factory can make the native `Io`, which has no
  `IoOps` impl (§15.5).
- **Rejecting `io.spawn` of an operation before 0.3.** It is reachable only
  from a file that calls `io.vtable` under the pragma, and the fallback is
  exact until EX-3.

### 16.13 Decided 2026-12-10, and where this departs from the proposal

The maintainer adopted the direction; the points below were decided in this
design.

1. **The surface of D1 stays.** As proposed.
2. **`h.await()`.** As proposed, and before 0.3: JH-A in v0.2.88, JH-B in
   v0.2.89.
3. **Departure: the handle records nothing.** The proposal was "a
   `JoinHandle` records the `Io` that spawned it". The task block already
   does, so the handle reads it and stays one pointer (X3). What a program
   observes is the same.
4. **Narrowed: only `await` loses `io`**, with the scoped join's last step.
   The proposal named "any other handle entry that takes an `io` only to
   reach the owner loop". There is none: `join` and the combinators take
   `io` to build a cold future (X5).
5. **Added: a wait on a terminal task calls no entry** (X4), and an
   operation cell's wait has a rule (X6).
6. **`global_io`.** As proposed: a root declaration, not a reachable value,
   with EX-3. Decided here: it is a per-thread factory (`GlobalIo`), it
   also governs test bodies, its errors are E0966 to E0970, and the test
   runner has one override.
7. **Departure: the check is per wait and armed by `YO_ASYNC_STRICT=1`.**
   The proposal was a debug-build check that one thread does not run two
   complete executors. Yo has no debug build, and two executors on one
   thread are legal when no wait crosses them.
8. **EX-3 gets a target** (v0.3.2 to v0.3.4) so that GI and XE have a
   release.
