# `Io` becomes an interface value; the runtime stays emitted C as its native implementation

**Status: LANDED (reference). Decided 2026-11-07 (VERDICTS-32, maintainer adopted); IO-1a, IO-1b and IO-1c (#2206,
`08c82a858`) have landed (§6): `Io` is an interface value and the emitted C runtime is its native implementation. The
one item left, §5's Yo-port experiment after NO_LIBC P9, is a recorded trigger, not scheduled work; it is recorded in
[`NO_LIBC_BY_DEFAULT`](../backlog/NO_LIBC_BY_DEFAULT.md) §2 as well.**

The maintainer asked, on 2026-11-07:

> As we plan to do NO_LIBC_BY_DEFAULT, should we extract our runtime to be part
> of std, like make our current async Io a std lib? Right now the entry point
> for our async Io is the main function parameter `main :: (fn(io : Io) -> unit)`.
> Should we make it more like how Zig handles `std.Io`?

The question has two halves, and they get different answers:

1. **Should `Io` take Zig's shape?** Yes. `Io` becomes a value made of a
   context and a function table, like `Allocator`. It carries every
   operation the event loop mediates.
2. **Should the runtime move into std, written in Yo?** No, not now. The
   emitted C runtime becomes the *native implementation* of that interface,
   behind an ABI that this plan writes down. One backend is ported to Yo as a
   measured experiment after NO_LIBC P9; nothing else is.

Companion: [`THREAD_POOL_OWNED_WORKERS_AND_SHARED_QUEUE.md`](THREAD_POOL_OWNED_WORKERS_AND_SHARED_QUEUE.md),
the parallelism half of the same consult.

## 0. What is true today (develop, 2026-11-07)

- **`Io` is four `fn` fields** (`std/prelude.yo`, the `Io :: struct(async,
  await, state, spawn)` definition): `Copy`, `!Send`, `!Sync`. Its one
  instance, `__yo_builtin_io`, binds them to the `__yo_io_*` compiler
  builtins.
- **The value is never read.** The main wrapper passes every `main` parameter
  as `(T){0}` (`src/codegen/functions/generation.yo`, `_main_call_args`).
  `io.async`, `io.await`, `io.spawn` and `io.state` are recognised by a marker
  the evaluator records when the callee resolves to `__yo_io_async` and its
  siblings (`src/evaluator/async/await_analysis.yo`, `is_io_async_call`). At
  run time, "the event loop" is a `_Thread_local` (`runtime_core.yo`,
  `static _Thread_local __yo_loop_t __yo_this_loop`).
- **`io` is already in every async signature.** `io : Io` appears 298 times in
  27 std files and 256 times in `src/`, and 66 test files declare
  `main :: (fn(io : Io …`. `File.open(path, mode, io)`,
  `write_string(self, data, io)` and `sleep(duration, io)` all take it,
  because their bodies are `io.async` literals.
- **The layer under them takes no `io`.** The 90 `__yo_async_*_start` externs
  (`std/sys/externs.yo`) and their `std/sys` wrappers (`openat(dirfd, path,
  flags, mode) -> IoFuture`) submit to the hidden per-thread reactor.
- **The runtime is 18,371 lines of C emitted from Yo string templates:**

  | File | Lines |
  | --- | ---: |
  | `runtime_core.yo` | 1,495 |
  | `runtime_io_common.yo` | 2,759 |
  | `runtime_io_linux.yo` | 4,207 |
  | `runtime_io_macos.yo` | 2,459 |
  | `runtime_io_windows.yo` | 5,972 |
  | `runtime_io_wasm.yo` | 936 |
  | `parallelism/runtime.yo` | 543 |

  The executor already calls its backend through a small seam:
  `__yo_io_init`, `__yo_io_loop_start`, `__yo_io_cleanup`,
  `__yo_has_pending_io`, `__yo_io_poll`, `__yo_io_wait` and
  `__yo_io_notify(loop)`.

So today `io` is a type-level capability token. The reactor it stands for is
found through the thread, not through the value. That is dynamic scoping, the
property that `plans/reference/ALLOCATOR_PLACEMENT.md` §0 deleted from
allocators when it removed `with_allocator`.

## 1. The four rules

1. **Every operation that suspends a task or submits work to the reactor is
   an entry in the `Io` vtable, and takes `io`.**
2. **A blocking syscall is not an `Io` operation.** `println`/`print`,
   `std/env`, `std/process.exit`, `Instant.now`, `sleep_blocking` and
   `std/libc/*` take no `io`. In short: **`io` gates what the event loop
   mediates.** No `Io` implementation could intercept a blocking call without
   owning the thread.
3. **An `Io` value is valid only on the thread whose loop it names.** It is
   `!Send` and `!Sync`. A task body's `io` is its awaiter's receiver
   (`io.await(f)`, `io.spawn(f)`).
4. **A Yo-written `Io` is a decorator or a complete table.** It completes an
   operation it knows the answer to where the operation starts
   (`complete(op, r)`, since AFA-9 Generation B; `IoFuture.completed(r)`
   before), and finishes the others through `park` plus a `Waker`. It never
   builds them from the state-machine ABI (§3).

## 2. The surface

```yo ignore
/// The event loop and its reactor, as a value: an opaque context plus an
/// immortal vtable (two words, `Copy`). Valid only on the thread whose loop
/// `ctx` names, which is what `!Send`/`!Sync` enforce.
IoVTable :: struct(
  // executor
  spawn : (fn(ctx : ?*void, fut : *void) -> unit),        // start a cold future as a task on this loop
  run_until : (fn(ctx : ?*void, fut : *void) -> unit),    // drive this loop until `fut` is terminal (sync contexts)
  now : (fn(ctx : ?*void) -> u64),                        // the loop's monotonic clock, ns
  // the executor's operations start in the caller's `op`, a field of the awaiting frame (AFA-8)
  sleep : (fn(ctx : ?*void, op : *IoOp, ms : u64) -> unit),
  park : (fn(ctx : ?*void, op : *IoOp, token : *u8) -> unit), // a wait only a `Waker` of `token` completes
  yield_now : (fn(ctx : ?*void, op : *IoOp) -> unit),     // one turn of the loop
  // fs: today's __yo_async_*_start set, verbatim, each with a leading ctx
  openat : (fn(ctx : ?*void, dirfd : i32, path : *u8, flags : i32, mode : i32) -> IoFuture),
  read : (fn(ctx : ?*void, fd : i32, buffer : *u8, size : u32, offset : u64) -> IoFuture),
  // … statx, getdents, mkdirat, unlinkat, renameat, fsync, ftruncate, …
  // net: socket, bind, listen, accept, connect, send, recv, sendto, recvfrom, shutdown, setsockopt, getsockopt, …
  // process: spawn_cwd, wait, …; watch: poll_add, fs_event, …; dns: lookup
);
Io :: struct(ctx : ?*void, vtable : *IoVTable);
derive(Io, Copy, Clone);
impl(Io, !Send());
impl(Io, !Sync());
impl(
  Io,
  /// Compiler operations: the bodies are the `__yo_io_*` builtins, recognised
  /// by the extern marker as today (await_analysis.yo), not by a field.
  async : __yo_io_async,
  await : __yo_io_await,
  state : __yo_io_state,
  spawn : __yo_io_spawn,
  /// The calling thread's native loop and reactor: the value `main` received,
  /// and the one a `Thread` or pool worker is handed. Pragma-gated: ordinary
  /// code takes `io` as an argument and never constructs one.
  native : (fn() -> Io)(…)      // under Pragma.AllowUnsafe; extern __yo_io_native()
);
```

- **`main` receives `io : Io`, as today.** The wrapper emits
  `__yo_user_main(__yo_io_native())` instead of `(Io){0}`. That is one line in
  `_main_call_args`, keyed on the parameter's type being `Io`. A sync
  `main :: (fn() -> unit)` stays legal and links no reactor.
- **A thread builds its own `Io`.** `Thread(T).spawn`'s entry, a pool
  worker's entry and `spawn_blocking`'s thread each call
  `__yo_async_scheduler_init()`, then hand `__yo_io_native()` to the task.
  `Thread(T).spawn`'s signature is unchanged (`FnOnce(io : Io) -> T, Send`).
- **`__yo_builtin_io` is deleted.** Its users write `Io.native()` under the
  pragma: the test runner's batch main (`src/main.yo`,
  `io :: __yo_builtin_io`), and any program that wants async from a sync
  `main`. The call is explicit, rare and visible.
- **`IoFuture` and `IoVTable` move into the prelude, beside `Io`.**
  `std/sys/future.yo` keeps re-exporting `IoFuture`. The native table is
  `extern("Yo", __yo_io_native_vtable : IoVTable)`, emitted by the backend
  selected at emit time, with the executor entries from `runtime_core.yo`.
- **Every `std/sys` operation gains the argument.**
  `openat(dirfd, path, flags, mode, io) -> IoFuture` becomes
  `io.vtable.openat(io.ctx, …)`. `std/fs`, `std/net`, `std/time/sleep`,
  `std/process` and `std/async` forward the `io` they already hold, so **no
  signature above `std/sys` gains a parameter**.
- **Two runtime additions make a Yo-written `Io` possible:**
  - `IoFuture.completed(result : i32) -> IoFuture`, a future born
    completed (`state = -1`, `result = r`). A fake `read` returns
    `IoFuture.completed(n)`. Since AFA-9 Generation B every operation starts
    in the caller's `op : *IoOp`, and a fake `read` calls
    `complete(op, n)` instead; `completed` is deleted.
  - `park` as a vtable entry (a park the entry starts in the caller's
    operation since AFA-8, plus `Waker`, `std/async/waker.yo`). A fake
    `accept` parks, and a scripted peer task wakes it.

  Nothing else is needed: completion through a `Waker` is already the
  cross-task protocol.
- **Sync console output.** `println` is the sync console, like Zig's
  `std.debug.print`. `std/io/stdio`'s async handles are reactor operations and
  take `io`. This answers the "two writers" question in `stdio.yo`'s stability
  note.
- **The effect row is dropped (decided 2026-12-02; E-6).** Today `io` rides in
  the row `E : Type.Struct` as `io.await(f, e)` injects it, which is what makes
  the task body's `io` the awaiter's value. The row existed to carry a
  frame-bound handler to a task; E-5 of
  [`ERRORS_AS_VALUES`](ERRORS_AS_VALUES.md) deletes handlers and `Io`
  is a `Copy` value, so the surface becomes `Future(T)`, `io.await(f)` and
  `io.spawn(f)`, with the receiver as the `Io` the task runs under, and a user
  capability is a capture or a parameter. `io.async((io : Io) => ...)` keeps
  its one binder, fixed to `Io`. It lands as E-6a (v0.2.84, both spellings),
  E-6b (v0.2.85, migration) and E-6c (v0.2.86, deletion). The decision:
  `issues/fixed/2026-11-28-does-future-keep-an-effect-row.md`.

### 2.1 What the compiler owns

The stackless transform stays compiler-owned and untouched:
- the `io.async` body becomes a state machine;
- `io.await` reads the future's state, registers a continuation and returns;
- the future prefix and per-type vtable (`resume`, `cancel_pending`,
  `io_offset`);
- `Io` injection, the abort registry and dispose.

These are the language, and none of them needs `io.vtable`. The compiler
touches the vtable in exactly two lowerings:
- `io.spawn(f)` becomes `io.vtable.spawn(io.ctx, f)` after the receiver's `Io`
  is injected into the frame;
- `io.await` **from a sync context** (`main`, a plain function) becomes
  `io.vtable.run_until(io.ctx, f)`. `JoinHandle.await` takes no `io`
  (USER_DEFINED_IO_EXECUTORS §16.4): the wait reads the task's own `Io` from
  its root frame (`__yo_task_io`, at `vt->io_offset`) and calls that `Io`'s
  `run_until` — or the native loop's for an operation cell, which has no
  slot — and calls no entry at all on a terminal task.

Inside a task, `io.await` is the inline protocol and never calls through the
table.

### 2.2 What a test gets

A deterministic `Io` is a value: a struct that holds the native `Io` and
overrides some entries. It can override `now` and `sleep` for virtual time,
or the file and net entries for a scripted peer. It hands
`Io(ctx : &self, vtable : &MY_VTABLE)` to the code under test. No thread
tricks, no global swap and no second compiler mode are involved. A
`std/io/sim` module with such decorators is a later, separate piece.

## 3. The ABI between generated state machines and an executor

This is the stable contract between generated state machines and any
executor, native or Yo-written. "Stable" means that a change to it is a
codegen PR that updates this section and the async suite in the same PR.
std never reads these offsets. IO-1a also emits it as one comment block
above `__YO_FUTURE_PREFIX`.

| Piece | Today's definition (`src/codegen/types/generation.yo`, `runtime_core.yo`) |
| --- | --- |
| Future prefix | `__YO_FUTURE_PREFIX` = `{__yo_ref_header_t header; int state; const __yo_future_vtable_t* vt; void (*continuation_fn)(void*); void* continuation_sm;}`; `_Static_assert`s pin the four offsets |
| Per-type future vtable | `__yo_future_vtable_t` = `{resume, cancel_pending, io_offset}` (ERRORS_AS_VALUES E-6c removed `set_effect`, `bundle_offset` and `bundle_size`) |
| Continuation protocol | An awaiter reads `state`, cold-starts a `0`, and writes itself into the single continuation slot. Completion sets `-1`, schedules the continuation on its thread's queue and releases one reference. `-2` is aborted, with `cancel_pending(pre_state)`, which answers whether the future retired; `-4` is aborting: an operation the abort could not take back is in flight, and its completion resumes the future, whose guard marks it `-2`, wakes its waiters and releases it (issues/fixed/2026-11-25-an-aborted-tasks-frame-is-released-while-io-uring-can-still-write-into-it.md) |
| `Io` injection | `__yo_future_set_io(f, &io, sizeof io)` writes the receiver at `io_offset` when `io.await(f)` / `io.spawn(f)` starts a block; an embedded child gets it by one typed assignment |
| Waker token | `__yo_waker_token_t` and its ownership counter (the cross-thread inbox of `__yo_loop_t`) |
| `IoFuture` | `__yo_io_future_t` = the prefix plus `int32_t result`, `cancel_fn` and `backend_link` |
| Executor entries | `IoVTable.spawn`, `run_until`, `now`, `sleep`, `park`, `yield_now` (§2). `spawn` never leaves the calling thread, on every `Io`: the task is started, run and released on the spawner's thread, and `fut` may point inside another block (a scoped child's cell is a field of its parent's frame), which is why a Yo-written `spawn` only forwards it (USER_DEFINED_IO_EXECUTORS D3, stated in the prelude entry's doc comment). `sleep`, `park` and `yield_now` take the caller's `op : *IoOp` after `ctx` and return nothing (`__yo_async_sleep_op`, `_park_op`, `_yield_op`; AFA-8), and that is their only shape: the native table fills a field by its signature, and Generation C deleted the cell entries, so a field of the cell shape (an `IoFuture` result) maps to no entry and is an internal compiler error. A wait on several tasks stays a cell (`__yo_join_wait_new`), and `__yo_io_op_new()` outside an `io.async` body is a cell of its own |
| Operation in place (AFA-8) | `IoOp` is the prelude's name for the opaque C type `__yo_io_op_t`, a typedef of `__yo_io_future_t` (an `extern` type of its own, because a bare `__yo_io_future_t` parameter lowers to a pointer to one). A frame that starts an operation has one field for it, `__yo_op` (`__YO_IO_OP_SLOT_SIZE`: the extent and owner prefix of an allocator-placed cell, then the operation), placed by `__yo_io_op_place(slot, task)` with the header's tag bit and one reference (the awaiter's). Its owner is the task the frame runs in: the operation holds one reference to that task, released by its last release (`__yo_io_op_slot_free`). `__yo_io_op_new()` lowers to the placement in an `io.async` body and is a cell of its own anywhere else; `__yo_io_op_complete(op, r)` completes one at its start |

**Guard rails from the allocation-free async plan** (decided 2026-11-25,
VERDICTS-81; [`ALLOCATION_FREE_ASYNC`](../backlog/ALLOCATION_FREE_ASYNC.md) §4). The plan
makes a future value cold and its frame embedded in its parent, so a prefix
pointer is a *task header*, not "every future". IO-1b and IO-1c ship this
section's interface unchanged and must respect five rules: no
`io.vtable.<op>` call and no `IoFuture` in a signature outside `std/sys` (a
grep gate); std above `std/sys` awaits an operation only as the direct operand
of `io.await`; the prefix belongs to every task and every separately allocated
future, and no new runtime code may assume an awaited child has a header; the
executor releases a task only through its header and never asks for its size;
`spawn` and `run_until` in a Yo-written `Io` forward `fut` and never read,
start, retain or free it, and `std/io/sim`'s operation decorators wait for
that plan's AFA-8.

**The lingering rule** (AFA-8, [`ALLOCATION_FREE_ASYNC`](../backlog/ALLOCATION_FREE_ASYNC.md) §4).
*An aborted task's block is released when its last in-flight operation
retires.* An operation started in place holds a reference to its task's
block, and a backend holds a reference to every operation it has not
completed, so an operation the abort cannot take back (`cancel_fn` answers
false, or there is none) keeps the block alive until its completion releases
it. A cell operation (`__yo_io_op_new()` outside an `io.async` body, and a
wait on several tasks; every backend operation until AFA-9 Generation B)
follows the same rule through the task's await slot and the abort walk
(VERDICTS-83 §3). An in-place join wait is taken back by unlinking it from
the joined task's waiters, except while that task is Aborting (`-4`): then it
cannot be, and the joiner lingers until the task has retired (VERDICTS-83 §3
part 4).

## 4. Zig: what Yo follows and what it must not

Zig facts as read from `ziglang/zig` master on 2026-11-07:
- `std.Io` is `{userdata : ?*anyopaque, vtable : *const VTable}`. The vtable
  carries async/concurrent/await/cancel/select, group, mutex and condition
  entries, the file, net and dir operations, `now` and `sleep`.
- `std.Io.Threaded` runs `async` on a thread pool, and its operations are
  blocking syscalls.
- `Io.Evented` is a comptime switch to `Io/IoUring.zig` or `Io/Kqueue.zig`.
  These are **stackful** fibers with 4 MiB stacks, one ring per thread, and
  idle threads steal ready fibers.
- `std.process.Init` could not be verified on master. Nothing here depends on
  it.

| | Follow? |
| --- | --- |
| `{userdata, vtable}`, the operations on the interface, `io` passed by argument, user implementations possible, one `Io` per thread handed at the entry | **yes** |
| `Threaded`: `io.async` runs on another thread | **No, as an `Io` implementation; yes, as `ThreadPool.spawn`.** `io.async`'s body is `Impl(FnOnce(e : E) -> T)` with no `Send` bound, and an implementation is a runtime value, so the bound cannot depend on it. Zig's `Threaded` moves an *unstarted* task to a pool thread and runs it to completion. Yo spells that `ThreadPool.spawn` with `FnOnce + Send` checked at the boundary, which is TP-1's shared queue |
| Stackful fibers and fiber stealing (`IoUring`'s `findReadyFiber`) | **No.** They migrate a *started* task. Yo's runtime objects are per-thread and non-atomic by design: the state machine's header count, its `state` and continuation slots, the ready queue and the slab pools. A 4 MiB stack per task is also not the stackless model. A migrating executor for `Send` futures is deferred, not forbidden (§7) |
| No function colouring | **no.** An `io.async` body is a state machine, and taking `io` is the colour. That is the price of a per-thread, non-atomic, stackless model, and it is the right price |

**A blocking `Io` is possible with stackless futures.** Every operation
returns `IoFuture.completed(syscall())`, and `spawn` runs the machine inline
to completion. macOS and Windows already do this for most file operations.

**An `Io` whose `io.async` runs the body on another thread is not possible**,
for the typing reason in the table.

**A migrating, work-stealing executor for `Send` futures would be a separate
entry point,** `ThreadPool.spawn_async(fut)` with the future's `Send`
checked. It is deferred (§7). After VBD, the program's reference counts are
not the obstacle: a `Send` value reaches no non-atomic count, and a `String`
or collection live across an await is `Send`. The obstacles are:
- inferring a future's `Send`;
- `Io`'s thread identity (rule 3 makes every future `!Send`);
- an atomic task kind.

It comes no earlier than NO_LIBC P9, and only for a measured workload the
per-thread model cannot serve.

## 5. Where the runtime lives

**The executor, the reactors, the timers and the wakers stay emitted,
target-selected C.** [`NO_LIBC_BY_DEFAULT`](../backlog/NO_LIBC_BY_DEFAULT.md) §2 is
upheld. What changes is the runtime's identity, not its location: it becomes
the native implementation of §2's interface. The boundary between std and the
runtime is `IoVTable` plus the §3 ABI, instead of 90 externs plus an implicit
`_Thread_local`.

Why not port it to Yo now, in order of weight:

1. **It is not the same rewrite as NO_LIBC P4.**
   - P4 swaps about 55 libc call sites for `__yo_os` seam calls and keeps
     everything else.
   - A Yo port is all 18k lines. That includes the io_uring ring layer, the
     inline-first / `MSG_DONTWAIT` / `RWF_NOWAIT` decisions of
     `plans/reference/LINUX_ASYNC_IO_PERFORMANCE.md` §2, the kqueue and IOCP
     models, and the waker inbox with its ownership counter.
   - It would also have to re-earn the performance record on three
     platforms.

   The two jobs do not overlap, so "do it once" does not apply.
2. **What Yo would add is not where the work is.** Yo brings the type
   checker, `Drop` and the verifier. The runtime is raw pointers,
   `_Thread_local` statics, atomics on the cross-thread inbox and a
   `_Static_assert`ed future prefix. Ported to Yo under `Pragma.AllowUnsafe`,
   it would be C with a worse spelling, and `yo verify` would have nothing to
   say about it.
3. **Bootstrapping and compile time.** The compiler is the heaviest user of
   the runtime. A runtime in std is re-evaluated on every compile: prelude
   caching covers the prelude, not an 18k-line std module tree. A runtime bug
   would also become a seed-gated fix spanning two releases, instead of one
   codegen PR.
4. **Per-target selection is solved on both sides already.** The C is
   selected at emit time. std selects with a comptime `cond` on `platform`
   (`std/crypto/random.yo`). The vtable's *shape* is target-independent; the
   *table* belongs to the backend.
5. **Some things stay emitted regardless:**
   - the state-machine layout and its resume/dispose functions;
   - the future prefix;
   - the main wrapper, and after NO_LIBC the crt0;
   - TLS declarations;
   - the parallelism primitives that thread entries use before any std code
     runs.

**Revisit trigger (recorded, not scheduled).** After NO_LIBC P9, port **one**
backend to Yo over `__yo_os` as an experiment: the epoll fallback, the
smallest Linux backend. Gate it on the `LINUX_ASYNC_IO_PERFORMANCE.md`
numbers.
- If it is within noise and removes more lines than it adds, the io_uring
  layer follows.
- Otherwise, the experiment is archived.

Until then, there is no Yo runtime.

The parallelism runtime gets the same answer. `parallelism/runtime.yo` stays
C, and NO_LIBC P5/P6 swap pthreads for `clone`/`futex` under it. The pool
redesign
([`THREAD_POOL_OWNED_WORKERS_AND_SHARED_QUEUE.md`](THREAD_POOL_OWNED_WORKERS_AND_SHARED_QUEUE.md))
is made in that C once, before P5, so P5 ports the final shape.

## 6. Schedule and PRs

None of this fixes VBD soundness, and nothing gets rewritten twice by waiting.
So **the code lands after v0.2.79 (VBD's last release) and before NO_LIBC
P0b**. The order is:

**IO-1a → TP-1 → IO-1b → NO_LIBC P0 → P0b → …**

NO_LIBC's std-only P3 and P7 are unaffected and may run at any time.

| Piece | Release | Seed-gated | Content | Gate (Tier 1) |
| --- | --- | --- | --- | --- |
| **DOC-1** | inside VBD (this plan's PR) | no | This plan; the NO_LIBC §2 amendment; the ZIG_ADOPTION §0 row; the stale `ThreadPool` docs; the pool S2 issue, filed open | fmt with the tree binary, `check-issue-refs.sh`, both doc languages |
| **IO-1a** (compiler, Generation A) | v0.2.80 | yes: the prelude on the v0.2.80 seed is still the four-field `Io` | See the list below this table | `check ./src`, `yo build --std-path ./std`, `compile src/main.yo --skip-c-compiler`; `tests/async_await`, `tests/async/{join_handle,sm_protocol,sm_ownership,effect_bundle,waker}`, `tests/spawn_blocking`, `tests/thread`, `tests/thread_pool`, `tests/cross_thread_wake` (one file per `yo test` call); the `tests/internal/` files importing `await_analysis`, `calls/function`, `parallelism/runtime` or `types/generation` (≤ 8); the async emit-diff gate |
| **TP-1** (pool) | v0.2.80 | no | The pool redesign (companion plan) | That plan's §4 |
| **IO-1b** (std, Generation B) | v0.2.81, on the v0.2.80 seed | yes | See the list below this table | `check ./std`; `yo test` on IO-1a's files plus `tests/fs/*`, `tests/net/*`, `tests/io/*`, `tests/time/sleep`, `tests/process`; cli-diff (verify that no diagnostic text names `__yo_builtin_io`); the README example repos rebuilt on the tip; the seed-run `yo test` steps in `.github/workflows/` and `scripts/check-embedded-yo.sh`, per AGENTS.md's Generation A rule |
| **IO-1c** (landed, v0.2.83) | v0.2.82, held to v0.2.83 | yes | Delete IO-1a's four-field recognition path | `check ./src`, the same test files |
| Yo-port experiment | after NO_LIBC P9 | — | §5's trigger: the epoll backend in Yo over `__yo_os`, measured | the `LINUX_ASYNC_IO_PERFORMANCE.md` numbers |

**IO-1a contents:**
- The evaluator recognises the `__yo_io_*` markers on a *method* of `Io` as
  well as on a field.
- Every backend emits `__yo_io_native()` and `__yo_io_native_vtable`.
- The runtime gains the `IoFuture.completed` and `park` primitives.
- `_main_call_args` passes `__yo_io_native()` for an `Io` parameter.
- Thread and pool entries hand `__yo_io_native()` to the task.
- `io.spawn` and a sync-context `io.await` are lowered through
  `vt->spawn`/`vt->run_until` when the prelude's `Io` has a `vtable` field,
  and as today otherwise.
- The §3 ABI comment block is emitted.

**IO-1a as implemented (the contract IO-1b writes against):**
- **The builtins stay receiver-less.** IO-1b binds them unchanged:
  `impl(Io, async : __yo_io_async, await : __yo_io_await, state :
  __yo_io_state, spawn : __yo_io_spawn)`, with the four `extern("Yo", …)`
  signatures exactly as today. A method of the prelude's `Io` whose value is
  one of these externs reads like the four-field `Io`'s field. It takes no
  receiver, and the receiver only names the `Io` that `io.spawn` and a
  sync-context await lower through
  (`_io_builtin_method_type`, `src/evaluator/exprs/property-access.yo`;
  `_io_builtin_method_marker`, `src/evaluator/calls/function.yo`).
- **The native table is built from IO-1b's `IoVTable` declaration.** It
  is filled field by field, by label, so the prelude alone decides which
  entries exist and in what order.
  - The labels the native Io offers are `native_io_entry_c_name`
    (`src/codegen/async/runtime-core.yo`):
    - `spawn`, `run_until`, `now`, `sleep`, `park` and `yield_now`;
    - every `__yo_async_<op>_start` as `<op>` (`openat`, `read`, …,
      `getnameinfo`), with `__yo_async_spawn_start_cwd` as `spawn_cwd`;
    - for a field of the in-place shape (`op : *IoOp` after `ctx`, no
      result), every live backend operation's in-place body
      `__yo_async_<op>_op` (`__yo_async_spawn_cwd_op`), which the cell entry
      above wraps (AFA-9 Generation A,
      [`VERDICTS-119`](../verdicts/VERDICTS-119-afa9.md)); `scandir`,
      `opendir`, `readdir` and `closedir`, which nothing calls, have none.
      Since AFA-9 Generation B the prelude declares every backend operation
      in the in-place shape, so the table is filled from the `_op` bodies
      alone, and those four are no longer fields; their cell entries and the
      `_start` arm go in Generation C;
    - the watch registrations `poll_init`/`poll_start`/`poll_stop`/
      `poll_close` and `fs_event_init`/`fs_event_start`/`fs_event_stop`/
      `fs_event_close`.
  - Each field's first parameter is `ctx : ?*void`. The rest are the
    entry's parameters, typed as `std/sys/externs.yo` types them today.
  - An unknown label is an internal compiler error.
- **The externs IO-1b declares:**
  - `__yo_io_native : (fn() -> Io)`, behind `Io.native()`;
  - `__yo_io_future_completed : (fn(result : i32) -> IoFuture)`, behind
    `IoFuture.completed`;
  - `__yo_io_native_vtable : IoVTable`, the table.
- **The prelude's `Io` is an opaque handle in safe code**, like `Allocator`
  (`parameter_type_contains_raw_ptr`). A safe file can take and pass an
  `io : Io` whose fields are raw pointers.
- **A program whose types include the interface-shaped `Io` links the
  reactor** (`io_native_needs_reactor`).
- **Decided for v0.2.80 (VERDICTS-68), implemented 2026-11-24
  (`v0280/io-v68`):** a bundled future is never viewed as
  a bundle-less `Impl(Future(T))`. Option A, unconditional and not
  shape-keyed: the `Io` exemption in `src/types/compatibility.yo`
  (`future_view_drops_a_bundle`, the `flat_e_types.len() == 0` arm) is
  deleted in its own v0.2.80 PR, the std signatures that used the view
  (`sleep`, `Interval.tick`, `yield`, `Mutex.lock`, `Mutex.with_lock`,
  `send`/`recv` on both channel types) spell `Impl(Future(T, Io))`, and E0605
  names the fix. Fallback: the identical PR lands first in v0.2.81, stacked
  under the prelude flip. IO-1b audits every site that starts a future
  without `set_bundle`. The decision is recorded in
  `issues/questions/2026-11-19-a-future-viewed-as-bundle-less-runs-with-a-zeroed-io.md`.

**IO-1b contents:**
- The prelude flips: `IoVTable`, `Io :: struct(ctx, vtable)`, the
  `impl(Io, …)` methods, and `IoFuture` moved up.
- `__yo_builtin_io` is deleted.
- Every `std/sys` operation takes `io` and dispatches through the table.
- `std/fs`, `std/net`, `std/time/sleep`, `std/process` and `std/async`
  forward `io`.
- `src/main.yo` uses `Io.native()`.
- Docs: `ASYNC_AWAIT.md` gains §8's section in both languages, and
  `std/sys/future.yo`'s header is rewritten.

**IO-1b as implemented (branch `wip/v0281-io-1b`, Generation B):**
- **The prelude** declares `__yo_io_future_t` and `IoFuture`, `IoVTable`
  (the executor entries `spawn`, `run_until`, `now`, `sleep`, `park`,
  `yield`, then every operation and watch registration under the labels
  `native_io_entry_c_name` offers, typed as `std/sys/externs.yo` typed the
  `_start` externs), `Io :: struct(ctx : ?*void, vtable : *IoVTable)`, and
  `impl(Io, async, await, state, spawn, native)` bound to the externs.
  `__yo_io_native_vtable` is not declared: nothing in Yo names it, and
  `Io.native().vtable` reaches it.
- **`Io.native()` is gated by rule D6**: a static member of a type bound to a
  runtime extern is that extern called by name
  (`_d6_callee_is_by_name`, `src/evaluator/calls/function.yo`), so a safe file
  gets the D6 error (cli-case `io-native-safe-code`).
- **`src/main.yo` needs no `Io.native()`**: the test runner's batch `main` is
  `main :: (fn(io : Io) -> unit)` and receives the native `Io` like any
  `main`. Nothing in `src/` or `std/` calls `Io.native()`.
- **`IoFuture.completed` is `std/sys/future`'s `completed(result)`**: a
  static member on the `Impl(Concrete(__yo_io_future_t), Future(i32))` alias
  does not resolve (E0610), and nothing above the tests needs it before
  AFA-8. `std/sys/future.yo` also holds `park(io)` and `yield(io)`.
- **The operation externs are gone from `std/sys/externs.yo`** (every
  `__yo_async_*_start`, the watch registrations, `__yo_join_wait_new`), and
  the runtime's dead `__yo_join_wait_new` with them. A join wait is a park
  made through the `Io` (`std/sys/future`'s `park`) plus
  `__yo_join_wait_add`.
- **Signatures above `std/sys` that gained `io`**, because what they wrap is a
  table entry: `Park.new(io)` (`std/async/waker`), `watch(path, opts, io,
  exn)` (`std/fs/watch`; the watcher keeps its `Io` for the `Drop` that
  unregisters it, as its two words while a struct reaching `IoVTable`
  breaks `Stream.map`:
  `issues/2026-11-25-a-stream-combinator-on-a-type-reaching-a-future-returning-fn-field-calls-an-unemitted-function.md`), and the private `_park_sender`/`_park_receiver`
  (`std/async/channel`), `_acquire_or_park` (`std/async/mutex`) and
  `_wait_any` (`std/async`).
- **Guard rails** (ALLOCATION_FREE_ASYNC §4): `scripts/check-io-guard-rails.sh`
  (a `tree-hygiene` step) rejects an `IoVTable` call outside `std/sys`,
  `IoFuture` outside `std/sys`, the prelude, `std/async/index.yo` and
  `std/async/waker.yo`, and, above `std/sys`, an operation that is not the
  direct operand of an `.await(` (or is destructured out of its module). Since
  AFA-9 Generation B that third rail is "no `std/sys` function returns an
  `IoFuture`": an operation starts in its awaiter's frame and is never a value.
  `std/http/client`'s deadline race awaits `std/async`'s
  `_scoped_wait_either(a, b, io)` directly instead of binding a join wait.
- **The VERDICTS-68 audit.** A future is started with its bundle at every
  start site: `io.await` in a task (`_emit_await_suspension_core`, the
  bundle argument or the enclosing task's own bundle field), a sync-context
  `io.await` (`emit_effect_injection_for_await` under the cold check, before
  `run_until`), `io.spawn` (`emit_io_spawn_effect_injection`, before the
  table's `spawn`), and a fused await site (the bundle expression bound once
  at the site, ASYNC_AWAIT_SITE_FUSION §3.2). `JoinHandle.await`/`join` and
  the table's `spawn`/`run_until` never start a cold future of their own:
  their task was started by its `io.spawn`. The async suites run every
  `std/sys` operation from a task body through the bundle's `io`, which now
  reads `io.vtable`, so a start without the bundle would fault.

**IO-1c as implemented (branch `v0283/io1c`, on the v0.2.81 seed):**
- **The evaluator** no longer records an io builtin on a struct field: the
  construction-time `(struct id, field label) → marker` side table
  (`record_io_builtin_struct_field` / `lookup_io_builtin_struct_field`,
  `src/expr-info.yo`) is deleted, with the call site's field arm. A call's
  marker is its callee type's own `extern_name`, which the prelude `Io`'s
  methods carry (`_io_builtin_method_type`). The `.io` identity projection on
  a bare `Io` is keyed on `is_prelude_io_struct` alone, in the evaluator and
  in codegen.
- **Codegen** has one lowering per executor entry: `io.spawn`, a
  sync-context `io.await` and `JoinHandle.await` always call the receiver's
  `spawn` / `run_until` (`io_vtable_lowering_code`,
  `src/codegen/exprs/await.yo`). The inline cold start and
  `__yo_async_poll_step` loop are gone from the call sites (they live in the
  native entries `__yo_io_spawn_task` / `__yo_io_run_until`), and so is the
  dead `__spawn_state_*` local. A lowering whose receiver is missing or is not
  the prelude's `{ ctx, vtable }` is an internal compiler error, as is a
  prelude `Io` without that shape (`_std_io_vtable`,
  `src/codegen/functions/generation.yo`); `__yo_io_native()` is never a zeroed
  value, and every program whose types include `Io` links the reactor.

NO_LIBC P0b's crt0 main path then constructs `__yo_io_native()` once, in the
final shape.

`std/sys`'s operations do not take `io` before IO-1b. The argument arrives in
one sweep, not as a pre-migration
(`issues/questions/2026-11-07-should-std-sys-ops-take-io-before-the-io-interface-lands.md`).

## 7. Rejected

- **Keep `Io` a concurrency capability with a hidden reactor** (the status
  quo). That is dynamic scoping through the thread, the objection that
  deleted `with_allocator`. It also gives no deterministic `Io` without a
  compiler mode.
- **An `Init` struct for `main`** (`main :: fn(init : Init)` carrying `io`,
  `gpa` and `args`). It re-bundles the allocator that placement by argument
  just unbundled, and args and env are reads (`std/env`, `std/process`).
- **Two vtables, one for the executor and one for the operations.** A
  virtual-time decorator must override `now` and `sleep` together, and a test
  executor must see both. So there is one table, as in Zig.
- **The runtime in Yo, in std, now.** See §5: 18k lines, three platforms'
  performance records, no verifier leverage over raw pointers, per-program
  re-evaluation and seed-gated runtime fixes. Revisit with one backend after
  NO_LIBC P9.
- **An `Io` implementation whose `io.async` runs the body on another
  thread.** `io.async` carries no `Send` bound, and cannot: the
  implementation is a runtime value. `ThreadPool.spawn` is the typed form. It
  is also what Zig's `Threaded.async` does: an unstarted task runs to
  completion on one pool thread.
- **Zig's stackful fibers or fiber stealing.** They migrate a started task,
  and the runtime's own objects are per-thread and non-atomic by design.
- **Deferred, not rejected: a migrating executor for `Send` futures**
  (`ThreadPool.spawn_async`). Its prerequisites, in order:
  1. **`Io`'s thread identity.** Rule 3 is replaced by an executor-valued
     `Io`, with foreign operations routed through the owner loop's inbox.
  2. **A future's `Send`,** derived from its captures, its await-live locals
     and the futures it awaits, with a diagnostic naming the slot and the
     await.
  3. **An atomic task kind,** selected at `spawn_async`. It is never a
     global flip of the header, so single-threaded programs pay nothing.

  Revisit after NO_LIBC P9, on a measured workload. Until then, the reason a
  started task never migrates is "the runtime is per-thread", not "reference
  counts are not thread-safe" (VERDICTS-33).

## 8. Text for `docs/*/ASYNC_AWAIT.md` (lands with IO-1b)

> **An `Io` is a value.** `io : Io` is the event loop and its reactor: an
> opaque context plus a table of operations, the way `Allocator` is an
> allocator.
>
> `main` receives the calling thread's native `Io`. A `Thread` or pool task is
> handed its worker's. A task body sees the `io` its awaiter passed in the
> effect bundle.
>
> Every operation that suspends or submits goes through `io`: `File.open`,
> `TcpListener.accept`, `sleep`, `io.spawn`. A plain blocking call does not:
> `println`, `Instant.now`, `sleep_blocking`.
>
> A test can hand code a different `Io`, for example one that fakes the clock
> or scripts a peer. It builds one from the native value (`std/io/sim`, later)
> or from its own table. Never construct one yourself outside a test:
> `Io.native()` is pragma-gated and exists for the runtime's entries.
