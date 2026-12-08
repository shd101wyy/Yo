# User-defined `Io` executors: an `Io` stays one thread's loop, and crossing threads is its own `Send`-checked entry

**Status: BACKLOG, design proposed 2026-12-02 (Fable 5.2) at the maintainer's
request. Not adopted, and nothing is built. EX-0 (this plan and three small
requests to the v0.2.84–85 AFA and E-6 lanes, §10) is the only part with a
date. Everything else starts after v0.3.0, and EX-3 starts after
[`ALLOCATION_FREE_ASYNC`](ALLOCATION_FREE_ASYNC.md) AFA-8.** The fact base is
`origin/develop` `620a59523`. *Judgment* marks an assessment.

**Amended 2026-12-02 (§15, with
[`ZIG_STYLE_ALLOCATORS`](ZIG_STYLE_ALLOCATORS.md) §8):** at EX-3 a Yo-written
`Io` is built from an `IoOps` impl by `Io.from`, which requires a static
state, or by the pragma-gated `Io.from_raw`. The value, its layout and D1 to
D12 are unchanged. D3's last sentence, two rules of §5, one bullet of §8, R2
and R3 are marked where they stand. The maintainer adopted every
recommendation of that amendment on 2026-12-02 (§15.7).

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
[`ALLOCATION_FREE_ASYNC`](ALLOCATION_FREE_ASYNC.md) (frames, `BoxFuture`,
`io.spawn_scoped`, the guard rails of §4),
[`THREAD_POOL_OWNED_WORKERS_AND_SHARED_QUEUE`](../reference/THREAD_POOL_OWNED_WORKERS_AND_SHARED_QUEUE.md)
(the pool), [`ERRORS_AS_VALUES`](ERRORS_AS_VALUES.md) (E-6, the effect row),
[`PARALLELISM_RULES`](../reference/PARALLELISM_RULES.md) (D6, D7),
[`NO_LIBC_BY_DEFAULT`](NO_LIBC_BY_DEFAULT.md) (freestanding targets).

## 0. What is true today

- **`Io` is `{ ctx : ?*void, vtable : *IoVTable }`**, `Copy`, `!Send`, `!Sync`
  (`std/prelude.yo`). The executor entries of `IoVTable` are `spawn`,
  `run_until`, `now`, `sleep`, `park` and `yield`; 43 operation and watch
  entries follow.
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
| `future.await(io)` | `h.await(io)`, `io.await(h.join(io))` | |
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
| **D10** | **`main` keeps its two signatures.** A user executor is built in `main` and entered by a sync-context `await` on its `Io`. A program that never asks for the native `Io` does not link the reactor (§5) |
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
entry point hands out. A user executor is a value like any other:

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
  `Thread`.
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
  `main`'s `io` mean something the file does not say.
- **A generic `main`** over an executor type. The executor is a run-time
  value; D1 keeps it out of types.

## 6. The executor entries

```yo ignore
IoVTable :: struct(
  // Today (std/prelude.yo). Called on the owner thread only.
  spawn : (fn(ctx : ?*void, fut : *void) -> unit),
  run_until : (fn(ctx : ?*void, fut : *void) -> unit),
  now : (fn(ctx : ?*void) -> u64),
  sleep : (fn(ctx : ?*void, milliseconds : u64) -> IoFuture),
  park : (fn(ctx : ?*void) -> IoFuture),
  yield : (fn(ctx : ?*void) -> IoFuture),
  // EX-2. Called on the owner thread; the job may run on any thread.
  submit : (fn(ctx : ?*void, job : Box(Dyn(FnOnce(io : Io) -> unit, Send))) -> unit),
  // EX-3. `schedule` on the owner thread; `post` from ANY thread.
  schedule : (fn(ctx : ?*void, task : *void) -> unit),
  post : (fn(ctx : ?*void, token : *void) -> unit),
  // The operations, unchanged. Their in-place shape, and the shape of an operation's cancel, are AFA-8's.
);
```

| Entry | Contract a user executor must meet |
| --- | --- |
| `spawn` | Start the cold task on this thread, at once or at this loop's next turn, and keep one reference through its header until it is terminal. **Never hand it to another thread** (D3). `fut` may point inside another task's block (a scoped child), so it is never freed, sized or moved (guard rail 4). The compiler has written the receiver's `Io` into the frame before the call |
| `run_until` | Start the task if it is cold, then run this loop until the task is terminal. Re-entrant: a plain function called from a task may await |
| `now`, `sleep`, `yield` | As the native ones. A virtual-time executor overrides `now` and `sleep` together |
| `park` | A pending operation that only a `Waker` completes. Every Yo-written wait is built on it |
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
`JoinHandle`.

**Waits for after 0.3:** a cold future's `Send` (EX-1), `submit` and
`io.spawn_send` (EX-2), the `Task` builtins, `schedule`, `post` and the
reactor split (EX-3), a `Send` erased future, a `turn` entry, an `Executor`
trait, and K5.

## 11. Stages

Sizes are rough and count compiler, runtime C, std and tests together.

| Stage | When | Seed | Content | Size | Acceptance |
| --- | --- | --- | --- | --- | --- |
| **EX-0** | v0.2.84 | no | This plan. §10's three requests, carried by the AFA and E-6 lanes | docs, plus about 30 lines in those lanes | The `spawn` doc comment states D3; `BoxFuture`'s markers are explicit; `io_offset` survives E-6c |
| **EX-1** | after AFA-7 and E-6c (one lowering, no row) | A | A cold future's `Send` and `Sync` derived from its capture struct; `Impl(Future(T), Send)` as a bound; E0602 names the capture | about 300 lines | §0's program type-checks and runs under TSan; a future capturing an `Rc`, an `Io` or a borrow is rejected with the capture named |
| **EX-2** | after EX-1 | A, then B | `submit` in the native table (A), then in the prelude with `io.spawn_send` and `pool.io` (B); the worker loop interleaves; `join_all` counts tasks; both doc languages | about 1,000 lines, two releases | A `spawn_send` fan-out on a pool of 4 uses 4 threads and joins every result; the same program on the native `Io` runs on one. Abort of a proxy aborts the worker's task. `tests/thread-pool*.test.yo` and the TSan leg stay green. `async-chain`'s `spawn` row is no worse |
| **EX-3** | after AFA-8 | A, B, C | `std/async/executor` (`Task`; `IoOps`, `Io.from` and `Io.from_raw`, §15), `schedule` and `post`, operation completion on `IoOp`, wake routing with the native fast path, the reactor linked on demand, guard rail 5 amended. Two in-tree executors as the proof: a deterministic simulation executor in `std/io/sim` (virtual time, a seeded schedule) and a blocking `Io` | 2,000 to 3,000 lines, three releases | The async suites pass unchanged on the simulation executor. A program with a sync `main` and the blocking `Io` links no reactor (checked on the emitted C). `async-chain` rows are within noise of their AFA-8 numbers on the native `Io` |
| **EX-4** | deferred | | K5: the IO plan's §7 prerequisites, in its order | unsized | A measured workload the per-thread model cannot serve |

EX-1 and EX-2 do not wait for AFA-8. EX-3 does: before it, an operation is a
heap cell whose shape AFA-8 replaces.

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
  **an `Init` for `main`** and **a program-wide default executor** (§5).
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
