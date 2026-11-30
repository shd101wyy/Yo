# VERDICTS-32 — `Io` becomes an interface value that carries the operation set; the runtime stays emitted C as that interface's native implementation; `ThreadPool` owns its workers and takes work from one shared queue, with per-worker event loops kept and pinning made explicit

**Binding, 2026-11-07.** Design-only consult on BRIEF-32. Read against `origin/develop` at `f89a24b0d` (fetched today): `std/prelude.yo` L358–376 (`AllocatorVTable`, `Allocator :: struct(ctx : ?*void, vtable : *AllocatorVTable)`), L13386–13481 (`FutureState`, `JoinHandle`, `Io :: struct(async, await, state, spawn)`, `derive(Io, Copy, Clone)`, `impl(Io, !Send())`, the `extern("Yo", __yo_io_*)` block, `__yo_builtin_io`), L13483–13560 (`JoinHandle.await/state/abort` over the `__yo_future_header_t` prefix); `src/codegen/types/generation.yo` L1130–1222 (`__yo_future_vtable_t {resume, set_effect, cancel_pending, bundle_offset, bundle_size}`, `__YO_FUTURE_PREFIX`, `__yo_future_header_t`, `__yo_future_set_bundle`, `__yo_io_future_t {…, result, cancel_fn, backend_link}` with the four `_Static_assert`s); `src/codegen/async/runtime_core.yo` L1–70 (`__thread __yo_thread_async_queue`, `__yo_io_initialized`, the `__yo_io_init/poll/wait/cleanup` backend seam), L104–200 (`__yo_waker_token_t`, `__yo_loop_t`, `static _Thread_local __yo_loop_t __yo_this_loop`, `__yo_loop_self`), L470–530 (`__yo_async_poll_step`), L556–660 (`__yo_async_run_until_complete`, `__yo_async_wait_all`), L765–970 (park futures, wakers); `src/codegen/functions/generation.yo` L1237–1258 (`_main_call_args`: every `main` parameter is passed as `(T){0}`), L1574–1600, L1700–1720 (the main wrapper); `src/evaluator/async/await_analysis.yo` L146–180 (`is_io_async_call`: the marker `__yo_io_async` recorded at evaluation, spelling `io.async` as the fallback); `src/evaluator/calls/function.yo` L10185, L10658–10710 (the `Io(await : __yo_io_await, …)` instance marks the builtins); `src/codegen/parallelism/runtime.yo` L92–140 (`async_wait_worker` = `__yo_async_wait_all()` after EVERY pool task), L252–330 (per-worker queue, cond-wait, run to completion), L338–420 (`__yo_worker_pool_init`: detached workers, `atexit` shutdown that only signals), L470–543 (`__yo_worker_spawn`: `__yo_worker_next_thread % num`, inline fallback); `std/thread.yo` L1–33, L45–73, L114–160, L168–352, L385–420; `std/sys/future.yo`, `std/sys/externs.yo` L25–92 (90 `-> IoFuture` externs taking NO `io`), `std/sys/file.yo` L1–80, `std/fs/file.yo` L125–300 (every op takes `io : Io`), `std/io/index.yo`, `std/io/stdio.yo`, `std/async/waker.yo`, `std/async/index.yo`, `std/time/sleep.yo` L58–67, `std/process/index.yo` L24–36 (`platform :: __yo_process_platform()`, a comptime string; `std/crypto/random.yo` L99 selects per OS with `cond(platform == Platform.Macos …)`); `docs/en-US/PARALLELISM.md` (437 lines), `docs/en-US/ASYNC_AWAIT.md` L1–90; `plans/backlog/NO_LIBC_BY_DEFAULT.md` §1.1, §2, §3 D1–D10, §4 (P0–P10), §7; `plans/backlog/ALLOCATOR_PLACEMENT.md` §0–§1; `plans/reference/PARALLELISM_RULES.md` D1, D10; `plans/reference/THREAD_LOCAL_STORAGE.md`; `plans/ASYNC_STATE_MACHINE_GENERATION.md` §1–§2; `plans/ASYNC_IO_API_AUDIT.md` §1; `plans/reference/LINUX_ASYNC_IO_PERFORMANCE.md` §1–§2; `plans/backlog/ZIG_ADOPTION_CANDIDATES.md` §0 L35; `plans/handover/VBD_RELEASE_SCHEDULE.md` rows v0.2.76–v0.2.79; VERDICTS-31 §2 P6/P7 and §5f. Zig facts were read from `ziglang/zig` master (`lib/std/Io.zig`, `lib/std/Io/Threaded.zig`, `lib/std/Io/IoUring.zig`, `lib/std/process.zig`) on 2026-11-07. No repository edit; no probe program was needed (`probe-32/` is empty): every claim below is a line-anchored reading or a design position.

**Standing preferences applied:** the exact model over a coercion or a patch; migration cost and compatibility are not arguments; explicit beats cheap; placement by argument (`alloc : Option(Allocator) ?= .None`); async is single-threaded per thread, no mutexes or atomics on async runtime state; RSS and wall time are not gates during VBD, the end state still has to be fast.

---

## 0. Summary of the positions

1. **`Io` becomes an interface value, `Io :: struct(ctx : ?*void, vtable : *IoVTable)`, that carries the whole operation set** — the executor entries (`spawn`, `run_until`, `now`, `sleep`) and the ~90 I/O operations `std/sys` exposes today — exactly as `Allocator` is `{ctx, vtable}`. `io.async`, `io.await`, `io.spawn` and `io.state` stay **compiler operations** (methods of `Io` whose bodies are the `__yo_io_*` builtins; the stackless transform is untouched). `main` keeps receiving `io : Io`; a thread's entry builds its own; `__yo_builtin_io` is deleted and replaced by one pragma-gated constructor `Io.native()`. Sync I/O that is a plain syscall (`println`, `std/env`, `Instant.now`, `sleep_blocking`) stays io-less. (§1; confidence 0.8.)
2. **The runtime stays emitted, target-selected C; NO_LIBC §2 stands, amended once:** the C is now *the native `Io` implementation* — one static `IoVTable` per backend plus the executor — behind an ABI that is written down (the future prefix, the continuation protocol, the waker token, `IoFuture.completed`/park). A Yo-written runtime in std is rejected for now, with a named revisit trigger after NO_LIBC P9. (§2; confidence 0.85.)
3. **`ThreadPool` changes in three ways and keeps two things.** Changes: a pool **owns** its workers (`new(n)` creates exactly `n`, `drop` shuts down and joins; the process-global pool and the "request" semantics go); unstarted tasks go into **one shared intake queue** that any idle worker takes (work-sharing, no stealing: a started task never migrates); explicit pinning survives as `spawn_on(pool, worker, cb)`. Kept: one event loop per worker (the `!Send` model requires it), one worker per hardware thread by default. "Thread-per-core" as a *name* is dropped: the runtime never pinned a thread to a core. (§3; confidence 0.8.)
4. **Schedule:** nothing here fixes VBD soundness or avoids a double rewrite, so the code lands **after v0.2.79**, before NO_LIBC P0b, in three PRs (IO-1a compiler Generation A, IO-1b std Generation B, TP-1 the pool); the stale-doc corrections and the two plan documents land **now**. (§4.)
5. **Rule text** for NO_LIBC §2, the new `plans/backlog/IO_INTERFACE_AND_STD_RUNTIME.md`, and the `ThreadPool` position in `docs/en-US/PARALLELISM.md` / `std/thread.yo`, with the rejected options, is in §5.

---

## Measured facts (separate from the reasoning)

Corrections to the brief's "facts" are marked **(corrects the brief)**.

**`Io` and its instance.**
- `Io` is four `fn` fields; `__yo_builtin_io` binds them to the `__yo_io_*` externs (`prelude.yo:13443–13481`). It is `Copy`, `!Send`, `!Sync`.
- **The value is never read.** The main wrapper passes every `main` parameter as `(T){0}` (`generation.yo:1237–1258`: `_main_call_args` emits `(Io){0}`), and `io.async`/`io.await`/`io.spawn`/`io.state` are recognized by a marker the evaluator records when the callee resolves to `__yo_io_async` etc. (`await_analysis.yo:146–180`, `function.yo:10185`, `:10689`), with the spelling `io.<name>` as the fallback. So today `io` is a type-level capability token whose runtime meaning is a `_Thread_local` (`runtime_core.yo:190–191`: `static _Thread_local __yo_loop_t __yo_this_loop`).
- **`io` is already threaded through every async signature (corrects the brief's cost premise):** `io : Io` appears 298 times in 27 std files, 256 times in `src/`, and 66 test files declare `main :: (fn(io : Io …`. `std/fs/file.yo:161–282` — `File.open(path, mode, io)`, `write_string(self, data, io)` — and `std/time/sleep.yo:58` (`sleep(duration, io)`) all take it, because their bodies are `io.async` literals. What takes **no** `io` is the layer *under* them: the 90 `__yo_async_*_start` externs (`externs.yo:30–92`) and their `std/sys` wrappers (`sys/file.yo:40–80`: `openat(dirfd, path, flags, mode) -> IoFuture`) submit to the hidden per-thread reactor.
- `IoFuture :: Impl(Concrete(__yo_io_future_t), Future(i32))` (`sys/future.yo`); its own header says it is "an ABI, not an API" pinned to the state-machine layout.

**The runtime ABI that already exists.** `types/generation.yo:1130–1222`: `__YO_FUTURE_PREFIX` = `{__yo_ref_header_t header; int state; const __yo_future_vtable_t* vt; void (*continuation_fn)(void*); void* continuation_sm;}`; `__yo_future_vtable_t` = `{resume, set_effect, cancel_pending, bundle_offset, bundle_size}`; `__yo_io_future_t` = the prefix (atomic `state`/continuation slots) + `int32_t result` + `cancel_fn` + `backend_link`, with `_Static_assert`s pinning the four prefix offsets. Protocol (`ASYNC_STATE_MACHINE_GENERATION.md` §2): an awaiter reads `state`, cold-starts a 0, writes itself into the single continuation slot; completion sets `-1`, enqueues that continuation on the thread's queue (`__yo_thread_async_queue`, `runtime_core.yo:49`), releases one reference. Effect bundles are injected by `__yo_future_set_bundle` at `io.await(f, e)` / `io.spawn(f, e)` — **the `io` a task body sees is the one the awaiter passed in `e`**, already Zig's threading discipline.

**The backend seam inside the C.** The executor calls exactly five backend functions: `__yo_io_init`, `__yo_io_loop_start`, `__yo_io_cleanup`, `__yo_has_pending_io`, `__yo_io_poll`, `__yo_io_wait`, plus `__yo_io_notify(loop)` (`runtime_core.yo:60–70`, `:176`). The loop struct `__yo_loop_t` (`:141–170`) carries the cross-thread inbox (`xwake_*`, `live_wakers`, `blocking_inflight`, `visitors`, `notify_fd`); everything else per-thread is separate `_Thread_local` statics. Sizes: `runtime_core.yo` 1,495 lines, `runtime_io_common.yo` 2,759, `runtime_io_linux.yo` 4,207, `runtime_io_macos.yo` 2,459, `runtime_io_windows.yo` 5,972, `runtime_io_wasm.yo` 936, `parallelism/runtime.yo` 543 — **18,371 lines of C-in-Yo-strings** (the brief's "~55 libc call sites" are NO_LIBC P4's subset of this).

**Per-target selection in std exists today:** `platform :: __yo_process_platform()` is a comptime string and `std/crypto/random.yo:99` selects `arc4random_buf`/`BCryptGenRandom`/`getrandom` with a comptime `cond` — so "comptime `target` in std" is not a missing capability.

**The pool (corrects the brief in three places).**
- **There is no CPU pinning.** No `sched_setaffinity`/`pthread_setaffinity_np`/`SetThreadAffinityMask` exists under `src/codegen` (grep, 0 hits). "Thread-per-core" means only "default worker count = `__yo_get_hardware_threads()`" (`parallelism/runtime.yo:483–486`). The `(CPU 0) (CPU 1)` diagram in `PARALLELISM.md:210–228` describes nothing the runtime does.
- **A worker runs one task at a time, to completion, including its async work:** `task->fn(task->closure)` is followed by `__yo_async_wait_all()` (`parallelism/runtime.yo:125–130`, `:318–330`) before the next dequeue. Tasks on one worker are therefore **never interleaved**: a pool task that awaits (an accept loop, a long `sleep`) blocks every task queued behind it on that worker, while other workers may be idle. Round-robin assignment (`:499–500`) is blind to load. This is head-of-line blocking by design, not "predictable, cache-friendly".
- **`join_all` is a counter, not a barrier** (`std/thread.yo:244–257`, since 2026-09-26) and pools count their own tasks (`:181–183`); `docs/en-US/PARALLELISM.md:143–147` ("two `ThreadPool` values … drain each other's work") and `:201–206` ("`join_all` is a **barrier** … one sentinel task per worker") are stale. `Thread(T).join() -> T` landed; `PARALLELISM.md:392–393` ("Neither `Thread.join` nor `ThreadPool.join_all` carries a value") is stale. "GC heap" at `std/thread.yo:1–2` and `:171` names a collector decision 48 deleted. `PARALLELISM.md:152–165` writes `self : ThreadPool` where the code has `self : &Self`.
- Pool statics are process-global (`__yo_worker_threads`, `__yo_worker_num_threads`, `__yo_worker_next_thread`, `:279–281`); `__yo_worker_set_num_threads` is ignored once initialized (`:452–460`); workers are detached at birth and `atexit` only signals (`:366–371`, `:425–445`); a slot with no thread runs the task inline on the submitter (`:508–512`).

**Zig (read on master, 2026-11-07).** `std.Io` is `{userdata : ?*anyopaque, vtable : *const VTable}`; the `VTable` carries `async`, `concurrent`, `await`, `cancel`, `cancelRequested`, `select`, `groupAsync/…`, `mutexLock/…`, `conditionWait/…`, nine `file*` ops, fourteen `net*` ops, `now`, `sleep`, ten `dir*` ops; `await`/`cancel` are methods of `Future(Result)`, not of `Io`. `std.Io.Threaded` runs `async` on a lazily grown thread pool and inline in single-threaded builds; its ops are plain blocking syscalls on the calling thread, interrupted for cancellation by `SIGIO`. The evented implementation is **not** `Io/Evented.zig`: `Io.Evented` is a comptime switch to `Io/IoUring.zig` (Linux x86_64/aarch64) or `Io/Kqueue.zig` (BSD/Darwin), `void` elsewhere — **(corrects the brief's file name)**. `IoUring.zig` is **stackful**: `Fiber.allocate` with `min_stack_size = 4 * 1024 * 1024`, inline-asm context switches, one ring per thread in a lazily grown pool sized by CPU count, and **idle threads steal ready fibers** (`findReadyFiber`). **Not verified:** `std.process.Init` — `lib/std/process.zig` on master has no such type (its `ArgIterator`/`EnvMap` take an allocator); whatever hands `io` to `main` in 0.16 lives elsewhere or is not yet merged. Nothing below depends on it.

---

## 1. `Io`'s shape

### 1.1 Position

**`Io` is an interface value that carries the operation set.** The exact model argument is the one `ALLOCATOR_PLACEMENT.md` §0 already made against `with_allocator`: today a call such as `File.open(p, m, io)` or `sleep(d, io)` means "submit to *whichever reactor this OS thread owns*" — `io`'s value is `(Io){0}` and the reactor is a `_Thread_local`. That is dynamic scoping through the thread, exactly the property the allocator verdict deleted. A value `Io` whose `ctx` is the reactor makes the capability the argument, and since the argument is already in every signature (298 std sites), the change costs no signature.

Beyond exactness, the three concrete wins:
- **Testability.** A deterministic `Io` is a *value*: a `Dyn`-free decorator struct that holds the native `Io` and overrides `now`/`sleep` (virtual time), or the file/net entries (a scripted peer), and hands `Io(ctx : &self, vtable : &MY_VTABLE)` to the code under test. No thread tricks, no global swap, no second compiler mode.
- **Explicitness for LLM-written code.** `io` is "every effect that goes through the event loop", one capability, not "concurrency only, plus a hidden reactor the docs mention in passing".
- **Symmetry.** `Allocator` and `Io` are the two environment capabilities; both are `{ctx, vtable}`, both passed by argument, both immortal values that are not reference counted.

**What stays compiler-owned, exactly:** the stackless transform (`io.async` body → state machine, `io.await` → read state / register continuation / return), the future prefix and per-type vtable (`resume`, `set_effect`, `cancel_pending`, bundle), the effect-bundle injection, the abort registry, dispose. These are the *language*; none of them needs `io.vtable`. The compiler touches `io.vtable` in exactly two lowerings: `io.spawn(f, e)` → `io.vtable.spawn(io.ctx, f)` after the bundle injection, and an `io.await`/`JoinHandle.await` **from a sync context** (`main`, a plain function) → `io.vtable.run_until(io.ctx, f)`. Inside a task, `io.await` is the inline protocol and never calls through the table.

### 1.2 The exact surface

```yo ignore
/// The event loop and its reactor, as a value: an opaque context plus an
/// immortal vtable (two words, `Copy`). Valid only on the thread whose loop
/// `ctx` names, which is what `!Send`/`!Sync` enforce.
IoVTable :: struct(
  // executor
  spawn : (fn(ctx : ?*void, fut : *void) -> unit),                 // start a cold future as a task on this loop
  run_until : (fn(ctx : ?*void, fut : *void) -> unit),             // drive this loop until `fut` is terminal (sync contexts)
  now : (fn(ctx : ?*void) -> u64),                                 // the loop's monotonic clock, ns
  sleep : (fn(ctx : ?*void, ms : u64) -> IoFuture),
  // fs (today's __yo_async_*_start set, verbatim, each with a leading ctx)
  openat : (fn(ctx : ?*void, dirfd : i32, path : *u8, flags : i32, mode : i32) -> IoFuture),
  read : (fn(ctx : ?*void, fd : i32, buffer : *u8, size : u32, offset : u64) -> IoFuture),
  // … statx, getdents, mkdirat, unlinkat, renameat, fsync, ftruncate, …
  // net: socket, bind, listen, accept, connect, send, recv, sendto, recvfrom, shutdown, setsockopt, getsockopt, …
  // process: spawn_cwd, wait, …; watch: poll_add, fs_event, …; dns: lookup
  // park/waker: park : (fn(ctx : ?*void) -> IoFuture)   (the one every Yo-written op is built from)
);
Io :: struct(ctx : ?*void, vtable : *IoVTable);
derive(Io, Copy, Clone);
impl(Io, !Send());
impl(Io, !Sync());
impl(
  Io,
  /// Compiler operations: the bodies are the `__yo_io_*` builtins, recognized
  /// by the extern marker as today (await_analysis.yo), not by a field.
  async : __yo_io_async,
  await : __yo_io_await,
  state : __yo_io_state,
  spawn : __yo_io_spawn,
  /// The calling thread's native loop and reactor — the value `main`
  /// received, and the one a `Thread`/pool worker is handed. Pragma-gated:
  /// ordinary code takes `io` as an argument and never constructs one.
  native : (fn() -> Io)(…)      // under Pragma.AllowUnsafe; extern __yo_io_native()
);
```

- **`main` receives `io : Io` as today.** Rejected: an init struct (`main :: fn(init : Init)` with `io`, `gpa`, `args`). The allocator is a root declaration plus placement by argument (ALLOCATOR_PLACEMENT §1 rules 1–3), and args/env are reads (`std/env`, `std/process`); bundling them re-creates a context object the campaign just took apart. A sync `main :: (fn() -> unit)` stays legal and links no reactor. The wrapper emits `__yo_user_main(__yo_io_native())` instead of `(Io){0}` (one line in `_main_call_args`, keyed on the parameter's type being `Io`).
- **`Thread.spawn`'s per-thread `Io`** is built by the thread entry (`parallelism/runtime.yo:150–175`): after `__yo_async_scheduler_init()` the entry calls the relay with `__yo_io_native()`; `Thread(T).spawn`'s signature is unchanged (`FnOnce(io : Io) -> T, Send`). The same for pool workers and for `spawn_blocking`'s thread (which gets its own value and uses only `park`/the waker back to the submitter's loop, as today).
- **`__yo_builtin_io` is deleted.** Its two users become `Io.native()`: the test runner's batch main (`src/main.yo:11053`, `io :: __yo_builtin_io` → `io := Io.native()`) and any program that wants async from a sync `main` (it writes `Io.native()` under the pragma — explicit, rare, and visible).
- **`IoFuture` and `IoVTable` move to the prelude beside `Io`** (`std/sys/future.yo` keeps re-exporting `IoFuture`); the native table is `extern("Yo", __yo_io_native_vtable : IoVTable)`, emitted by the backend selected at emit time, with the executor entries from `runtime_core.yo`. Every `std/sys` wrapper gains the argument: `openat(dirfd, path, flags, mode, io) -> IoFuture` is `io.vtable.openat(io.ctx, …)`; `std/fs`/`std/net`/`std/time/sleep` forward the `io` they already hold. Zero new signature positions above `std/sys`.
- **Two runtime additions make a Yo-written implementation possible:** `IoFuture.completed(result : i32) -> IoFuture` (a future born at `-1`; the C is `__yo_async_park_start` with `state = -1, result = r`) and `park` as a vtable entry (today's `__yo_async_park_start` + `Waker`, `std/async/waker.yo`). A fake `read` returns `IoFuture.completed(n)`; a fake `accept` parks and wakes from a scripted peer task. Nothing else is needed: completion through a `Waker` is already the cross-task protocol.
- **Sync I/O stays io-less where it is a plain syscall:** `println`/`print` (`std/fmt`; NO_LIBC P2's owned writer), `std/env`, `std/process.exit`, `Instant.now`, `sleep_blocking`, `std/libc/*`. The rule: **`io` gates what the event loop mediates**; a blocking syscall is not mediated and no `Io` implementation can intercept it without owning the thread. `std/io/stdio`'s async handles keep taking `io` (they are reactor ops); the "two writers" question in `stdio.yo`'s stability note is answered by this rule and closes: `println` is the sync console (Zig's `std.debug.print`), the handles are the async streams.
- **The effect row `E : Type.Struct`** is unchanged: `io` rides in the bundle as it does today, which is what makes the body's `io` the awaiter's value.

### 1.3 Zig's shape, where Yo follows it and where it must not

Follow: `{userdata, vtable}`, the ops on the interface, `io` passed by argument everywhere, user implementations possible, one `Io` per thread handed at the entry.

Do not follow: Zig's *implementations*. `Threaded.async` runs the task on another thread; `IoUring` is stackful fibers (4 MiB stacks) with ready-fiber stealing. Both migrate a started task between threads, which Yo's memory model forbids: an `io.async` body captures non-atomic `Rc` values and is `!Send` by construction (D10), and the state machine's own refcount is non-atomic. **A blocking `Io` is possible with stackless futures** — every op returns `IoFuture.completed(syscall())` and `spawn` runs the machine inline to completion — and is exactly what macOS/Windows already do for most file ops ("handed back finished", `sys/future.yo`). **A Zig-`Threaded` `Io` whose `async` parallelizes is not**, and must not be: Yo's spelling of that is `ThreadPool.spawn` with `FnOnce + Send` checked at the boundary. So Yo keeps function colouring (an `io.async` body is a state machine; an `io`-taking function is the colour); that is the price of a per-thread, non-atomic, stackless model, and it is the right price — the model is why there is no lock in the async runtime.

**Confidence 0.8** on the interface shape; 0.9 on "main keeps `io : Io`" and "the transform stays compiler-owned"; 0.7 on the exact vtable partition (executor entries beside the ops in one table — Zig's choice; a two-table split would be the alternative and I reject it for one reason: a decorator overriding `sleep` must also see `now`, and a test executor must see both, so they belong together).

---

## 2. Where the runtime lives

### 2.1 Position

**The executor, the reactors, the timers and the wakers stay emitted, target-selected C. NO_LIBC §2 is upheld.** The amendment is one of *identity*, not location: that C is the native implementation of §1's `Io` interface, and the boundary between std and runtime is the `IoVTable` plus the written-down future ABI, instead of 90 externs plus an implicit `_Thread_local`.

Reasons, in the order they weigh:
1. **It is not the same rewrite as NO_LIBC P4.** P4 swaps ~55 libc call sites under 18k lines of C for seam calls and keeps everything else. A Yo port is the 18k lines — the io_uring ring layer, the inline-first/`MSG_DONTWAIT`/`RWF_NOWAIT` decisions of `LINUX_ASYNC_IO_PERFORMANCE.md` §2, the kqueue and IOCP models, the waker inbox with its proven ownership counter (`runtime_core.yo:104–139`, found by ASan on CI) — with a perf record to re-earn on three platforms. "Do it once" does not apply: the two jobs do not overlap.
2. **The parts that would gain from Yo are not where the work is.** What Yo buys is the type checker, `Drop`, and the verifier; the runtime is raw pointers, `_Thread_local` statics, atomics on the cross-thread inbox and the `_Static_assert`ed future prefix. Under `Pragma.AllowUnsafe` with `thread_local` that "may not hold a reference-counted value" (`THREAD_LOCAL_STORAGE.md`), a Yo port is C with a worse spelling, and `yo verify` has nothing to say about it.
3. **Bootstrapping and compile time per program.** The compiler is the heaviest user of the runtime; a std-resident runtime is re-evaluated per compile (prelude caching covers the prelude, not a 18k-line std module tree), and a runtime bug is then a seed-gated two-release fix instead of a codegen PR. Not measured, and not needed to be: reason 1 decides.
4. **Per-target selection is already solved on both sides.** The C is selected at emit time; std selects with a comptime `cond` on `platform` (`std/crypto/random.yo:99`). Nothing in §1 needs the second mechanism for the runtime; the vtable *shape* is target-independent and the *table* is the backend's.
5. **What must remain emitted regardless**: the state-machine layout and resume/dispose functions, the future prefix, the main wrapper and (post-NO_LIBC) the crt0, TLS declarations, and the parallelism primitives that the thread entries use before any std code runs.

**The ABI is written down once** — in the new plan's §3 (and emitted as one comment block above `__YO_FUTURE_PREFIX`): the prefix fields and their offsets; the per-type future vtable; the continuation protocol (read state → cold start → single continuation slot → completion sets `-1`, schedules the continuation, releases one reference; `-2` aborted, `cancel_pending(pre_state)`); the bundle injection; the waker token's ownership counter; `IoFuture`'s `result`/`cancel_fn`; `IoVTable`'s executor entries. That is the stable contract between generated state machines and *any* executor, native or Yo-written. The `_Static_assert`s already pin the first half; the plan pins the rest in prose and the tests pin it with the existing async suite.

**Revisit trigger (recorded, not scheduled):** after NO_LIBC P9, port **one** backend (the epoll fallback, the smallest Linux one) to Yo over `__yo_os` as an experiment, gated by the `LINUX_ASYNC_IO_PERFORMANCE.md` numbers; if it is within noise and the port removes more lines than it adds, the io_uring layer follows; otherwise the experiment is archived. Until then, no Yo runtime.

**Confidence 0.85.**

### 2.2 The parallelism runtime and TLS

Same answer, same reasons: `parallelism/runtime.yo` stays C, and NO_LIBC P5/P6 swap pthreads for `clone`/`futex` under it. §3's pool changes are made **in that C** (handles instead of statics), once, before P5 — so P5 ports the final shape.

---

## 3. `ThreadPool` and "thread-per-core"

### 3.1 Position

**Delete the pinned round-robin as the default; keep per-worker event loops; make the pool a value that owns its workers; make pinning explicit.**

| Aspect | Today | Position | Why |
| --- | --- | --- | --- |
| Assignment | round-robin to a per-worker queue; no stealing | **one shared intake queue**; an idle worker takes the next unstarted task; a started task never leaves its worker (the per-task `__yo_async_wait_all` drain stays) | Stealing *unstarted* `FnOnce + Send` tasks is sound by the type (the brief's own observation); migrating *started* ones is not and is not done. This removes the head-of-line blocking and the CPU-bound imbalance in one change, and nothing relied on placement since `join_all` became a counter. Work-sharing, not work-stealing: one mutex-and-condvar queue, no per-worker deques, no atomics on async state |
| Pinning | implicit, by submission order | **`spawn_on(pool, worker : usize, cb)`** submits to that worker's own queue (checked before the shared one) | The one thing thread-per-core is *for* — shard-local state (seastar/glommio/monoio) — needs a stable worker identity chosen by the program, not by a counter. Explicit beats cheap; "affinity by argument" is the same rule as placement by argument. `pool.worker_count()` and the task's `worker_id()` (a `thread_local` read) make a sharded design writable |
| Event loop | one per worker | **kept** | Required by `!Send` `Io`/`JoinHandle` and non-atomic RC; it is the design, not an option |
| Ownership | one process-global pool; `new(n)` is a request; pools share workers; `atexit` signals | **`ThreadPool.new(n)` creates exactly `n` workers; `drop` = `shutdown` (close, drain, join)**; two pools are `2n` threads; `with_hardware_threads()` stays the sizing helper | Rust's `rayon::ThreadPool`, Zig's `std.Thread.Pool`: a pool is a resource with a lifetime. The "request" semantics were an artifact of C statics. A pool in a module global lives to exit, where the process does not wait (as today, and as a detached `Thread`) |
| Count | hardware threads by default | **kept** as the default of `with_hardware_threads()`; `new(n)` is exact | |
| `join_all` | counter | kept; `shutdown` kept; plus `drop` joins | |
| Task value | `FnOnce(io : Io) -> unit` | kept for `spawn`/`spawn_on`; a value comes back over a `Channel` | A `JoinHandle`-like pool handle would be `Send`-able only for `T <: Send` and is the P7-style follow-up, not this consult |
| Fork-join | none | **not now.** `join(a, b)` / `par_for` are a later `std/thread/par` layer over VERDICTS-31 P6's `Thread.scope` (borrowed environments) and a `pool.scope(s => …)` twin | Scoped threads give the borrow story; a pool gives reuse; `par_iter` is sugar over both and waits for both |
| Worker `Io` | the worker's native loop | kept: the entry hands `Io.native()` to every task | A pool never injects a non-native `Io`; a test that wants a simulated `Io` runs single-threaded (§1.2) |
| Inline fallback | a slot with no thread runs inline | kept for `new(n)` that could create no thread (standalone WASI): `worker_count() == 0`, every `spawn` runs inline, `drop` joins nothing | |

"Thread-per-core" is retired as a *name* because the runtime never set affinity (measured fact above); the doc diagram describes a design that was not built. The honest description is "N workers, each with its own event loop, fed from one queue; pin with `spawn_on`".

### 3.2 The liveness bug this fixes gets an issue

File `issues/fixed/2026-11-07-a-pool-task-that-awaits-blocks-every-task-queued-behind-it-on-its-worker.md`, **S2**: with `ThreadPool.new(usize(2))`, two tasks that `io.await(sleep(10 s))` and a third that prints, the third waits ~10 s although both workers are "idle in the loop"; with a task that never completes (an accept loop), the tasks behind it never run. Test: `tests/thread_pool_shared_queue.test.yo` — `new(2)`, two long sleepers, a third task that must finish well under the sleep (a timer assertion with a wide margin), passing after TP-1. The test is written with the fix, not before VBD ends (the "document, do not fix" rule for dropped features does not apply: the pool is not dropped).

### 3.3 Stale-doc corrections (land now, docs-only + a std doc comment)

- `std/thread.yo:1–2`, `:171`: "GC heap" → "each thread with its own async `Io` event loop; reference counting is per-thread and non-atomic".
- `docs/en-US/PARALLELISM.md:143–147`: pools count their own tasks (`std/thread.yo:181–183`); `:152–165` `self : &Self`; `:201–206` `join_all` is a completion counter, not a sentinel barrier (since 2026-09-26); `:208–228` the diagram loses "(CPU n)", "Thread-per-core", "cache-friendly" and gains the §5.3 text; `:392–393` `Thread(T).join() -> T` carries a value, `ThreadPool.join_all` does not; `:364–378` is correct and stays. Mirror in `docs/zh-CN/PARALLELISM.md`.
- `std/thread.yo:7–9`, `:170–171` (the type's doc): the round-robin/affinity sentences become §5.3's text when TP-1 lands; until then they are true and stay.
- `plans/backlog/ZIG_ADOPTION_CANDIDATES.md` §0 L35: "the 0.15 `std.Io` interface passed as a parameter" is *half* shared today (the parameter, not the operation set); the row points at the new plan.

**Confidence 0.8** on the shared queue + owned pool; 0.7 on `spawn_on` being in the same PR (it could trail; I keep it in TP-1 so the pinned pattern is never without a spelling).

---

## 4. Schedule

VBD runs through v0.2.79 (`VBD_RELEASE_SCHEDULE.md` row v0.2.79: "VBD is complete", P6 scoped threads in it). NO_LIBC starts after VBD, P0 then P0b first. Nothing in this consult is a VBD soundness fix, and nothing here is rewritten twice by waiting — so **the code lands after v0.2.79 and before NO_LIBC P0b**; the plans and the doc corrections land now.

| Piece | Release | Seed-gated | Content | Gate (Tier 1) |
| --- | --- | --- | --- | --- |
| **DOC-1** | now (inside VBD, docs + one std doc comment) | no | §3.3's corrections; `plans/backlog/IO_INTERFACE_AND_STD_RUNTIME.md` (new, §5.2); NO_LIBC §2 amendment (§5.1); ZIG_ADOPTION §0 row; the S2 issue of §3.2 (filed open, fixed by TP-1) | fmt (tree binary), `check-issue-refs.sh`, both doc languages |
| **IO-1a** (compiler, Generation A) | v0.2.80 | yes: the prelude on the v0.2.80 seed must still be the four-field `Io` | `is_io_*_call` recognizes the `__yo_io_*` markers on a METHOD of `Io` as well as on a field (one evaluator change at `function.yo:10658–10710`); `__yo_io_native()` and `__yo_io_native_vtable` emitted by every backend; `IoFuture.completed`/`park` runtime primitives; `_main_call_args` passes `__yo_io_native()` for an `Io` parameter; thread/pool entries hand `__yo_io_native()` to the relay; `io.spawn` / sync-context `io.await` lowered through `vt->spawn`/`vt->run_until` **when the prelude's `Io` has a `vtable` field**, else as today; the ABI comment block | `check ./src`, `yo build --std-path ./std`, `compile src/main.yo --skip-c-compiler`; `tests/async_await`, `async_abort`, `spawn_blocking`, `thread`, `thread_pool`, `waker` files; `tests/internal/` files importing `await_analysis`, `calls/function`, `parallelism/runtime`, `types/generation` (≤ 8); the async emit-diff gate |
| **IO-1b** (std, Generation B) | v0.2.81, on the v0.2.80 seed | yes | The prelude flips: `IoVTable`, `Io :: struct(ctx, vtable)`, the `impl(Io, async : …, native : …)`, `IoFuture` moved up; `__yo_builtin_io` deleted; every `std/sys` op takes `io` and dispatches through the table; `std/fs`/`std/net`/`std/time/sleep`/`std/process`/`std/async` forward; `src/main.yo:11053` and the runner batch use `Io.native()`; docs (`ASYNC_AWAIT.md` gains the "an `Io` is a value" section, `std/sys/future.yo`'s header rewritten) | `check ./std`, `yo test` on the files above plus `fs_*`, `net_*`, `process_*`, `watch_*`, `dns`, `std/io`; cli-diff (diagnostic text names `__yo_builtin_io` nowhere — verify); the README example repos rebuilt on the tip; the seed-run `yo test` steps in `.github/workflows/` checked per AGENTS.md's Generation-A rule (a user program that spelled `__yo_builtin_io` breaks — `scripts/check-embedded-yo.sh`) |
| **IO-1c** | v0.2.82 | yes | Delete the four-field recognition path of IO-1a | `check ./src`, the same test files |
| **TP-1** (pool) | v0.2.80 (independent of IO-1; C + std/thread only) | no | `__yo_worker_pool_t` handles (`create(n)`, `submit`, `submit_to(i)`, `shutdown_join`) replacing the statics; one shared queue + per-worker pinned queue; `ThreadPool.new(n)` exact, `Drop` = `shutdown`; `spawn_on`, `worker_count`, `worker_id`; the S2's test; `std/thread.yo` + both `PARALLELISM.md`s rewritten to §5.3 | `check ./src`/`./std`, build; `tests/thread_pool*`, `thread*`, `spawn_blocking`, `channel*`, `parallelism_*` files; TSan leg noted under Deferred; `tests/internal/` files importing `parallelism/runtime` |
| NO_LIBC P0/P0b | after IO-1b and TP-1 | — | P0b's crt0 main path constructs `__yo_io_native()` once, in the final shape; P5 ports the pool handles, not the statics | as NO_LIBC §4 |
| Yo-port experiment | after NO_LIBC P9 | — | §2.1's trigger: the epoll backend in Yo over `__yo_os`, measured | the `LINUX_ASYNC_IO_PERFORMANCE.md` numbers |

Not seed-gated: TP-1 (runtime C and std/thread only; the seed compiles `std/thread.yo`'s new externs as externs). Seed-gated: IO-1a/b/c (the prelude's `Io` shape is read by the compiler that compiles the tree).

Order against NO_LIBC's phases: **IO-1a → TP-1 → IO-1b → NO_LIBC P0 → P0b → …**. P3 and P7 (std-only) are unaffected and may run any time, as NO_LIBC says.

---

## 5. Rule text

### 5.1 `plans/backlog/NO_LIBC_BY_DEFAULT.md` §2 — amendment (append after "What **does** move out …")

> **Amended 2026-11-07 (VERDICTS-32).** The runtime's location is reaffirmed — emitted, target-selected C — and its *identity* is fixed: it is the **native implementation of the `Io` interface** (`plans/backlog/IO_INTERFACE_AND_STD_RUNTIME.md`). `Io` is `struct(ctx : ?*void, vtable : *IoVTable)`, the vtable carries the executor entries (`spawn`, `run_until`, `now`, `sleep`, `park`) and every `std/sys` operation, and each backend emits one static `__yo_io_native_vtable` plus `__yo_io_native()` for the calling thread's loop. P0b's crt0 main path constructs that value; P4 swaps libc calls *inside* the native table's functions and changes no entry; P5/P6 port `parallelism/runtime.yo`'s pool **handles** (TP-1), not its former statics. The question "should the runtime be Yo in std" was asked again on 2026-11-07 and answered no (VERDICTS-32 §2): the work is 18k lines of tuned C, not P4's 55 call sites, and the only recorded revisit is one backend (epoll) ported as a measured experiment after P9.

### 5.2 New plan: `plans/backlog/IO_INTERFACE_AND_STD_RUNTIME.md`

> **Status: BACKLOG — decided 2026-11-07 (VERDICTS-32, maintainer adopted). Code lands after VBD (v0.2.80–v0.2.82) and before NO_LIBC P0b; the doc corrections landed inside VBD.**
>
> **§0 The verdict.** `Io` is a value, `{ctx, vtable}`, like `Allocator`; it carries the whole operation set the event loop mediates; `io.async`/`await`/`spawn`/`state` are compiler operations on it; `main` receives it; a thread's entry builds its own; `__yo_builtin_io` is gone, `Io.native()` (pragma-gated) is the one constructor. The native implementation is the emitted C runtime. Sync syscalls (`println`, `std/env`, `Instant.now`, `sleep_blocking`) take no `io`: **`io` gates what the event loop mediates.**
>
> **§1 The four rules.** (1) Every operation that suspends a task or submits to the reactor is a vtable entry and takes `io`. (2) A blocking syscall is not an `Io` operation. (3) An `Io` value is valid on the thread whose loop it names (`!Send`, `!Sync`); a task body's `io` is the awaiter's. (4) A Yo-written `Io` is a decorator or a full table; it builds its futures from `IoFuture.completed(r)` and `park`+`Waker`, never from the state-machine ABI.
>
> **§2 The surface** — §1.2 above, verbatim.
>
> **§3 The ABI** — §2.1's list: the future prefix, the per-type future vtable, the continuation protocol, bundle injection, the waker token, `IoFuture`'s `result`/`cancel_fn`, the executor entries. "Stable" means: a change is a codegen PR that updates this section and the async suite in the same PR; std never reads these offsets.
>
> **§4 Zig, followed and not** — §1.3 above: interface yes, `Threaded`/stackful/stealing no; function colouring kept; the Yo spelling of `Threaded.async` is `ThreadPool.spawn` with `Send` checked.
>
> **§5 Where the runtime lives** — §2 above, with the epoll-port trigger.
>
> **§6 Schedule and PRs** — §4 above.
>
> **§7 Rejected.**
> - *`Io` stays a concurrency capability with a hidden reactor* (status quo): dynamic scoping through the thread, the objection that deleted `with_allocator`; no deterministic `Io` without a compiler mode.
> - *An `Init` struct for `main`*: re-bundles the allocator the placement decision just unbundled; args/env are reads.
> - *Two vtables (executor vs ops)*: a virtual-time decorator must override `now` and `sleep` together, and a test executor must see both; one table, as Zig.
> - *The runtime in Yo in std, now*: 18k lines, three platforms' perf records, no verifier leverage over raw pointers, per-program re-evaluation, seed-gated runtime fixes. Revisit: one backend after NO_LIBC P9.
> - *A Zig-`Threaded` `Io` that parallelizes `io.async`*: unsound under non-atomic RC and `!Send` task state; `ThreadPool.spawn` is the typed form.
> - *Copying Zig's stackful fibers / fiber stealing*: contradicts the single-threaded-per-thread rule that keeps the async runtime lock-free.

### 5.3 `docs/en-US/PARALLELISM.md` "ThreadPool" and `std/thread.yo`'s type doc — the position text (lands with TP-1; the stale fixes of §3.3 land now)

> A `ThreadPool` owns `n` worker threads, created by `new(n)` and joined when the pool is dropped or `shutdown`. Every worker has its own async event loop, so a task may use `io.async`/`io.await` on the `io` it is handed, and a started task never moves to another thread (`Io` and `JoinHandle` are `!Send`; reference counts are per-thread and non-atomic). Unstarted tasks wait in one queue shared by the workers: `spawn(pool, cb)` is taken by the first idle worker, so a slow task delays nothing queued behind it and CPU-bound work balances itself. A task that must run on a particular worker — shard-local state, a per-worker cache — is placed explicitly with `spawn_on(pool, i, cb)`, which only that worker takes (`pool.worker_count()`, `worker_id()`). Each worker runs one task at a time to completion, including the async work that task spawned; `join_all` is a completion counter over the tasks this pool submitted. There is no work stealing and no CPU affinity: the runtime never pins a thread to a core, and a started task never migrates.
>
> *Rejected:* the former round-robin assignment to per-worker queues with no sharing (head-of-line blocking: a task that awaits blocked every task queued behind it on its worker while other workers idled, `issues/fixed/2026-11-07-a-pool-task-that-awaits-blocks-every-task-queued-behind-it-on-its-worker.md`); a process-global pool whose `new(n)` was a request (a C-statics artifact; a pool is a resource with a lifetime); work stealing of started tasks (unsound under non-atomic RC); fork-join `join`/`par_for` in this change (a later `std/thread/par` over scoped threads and `pool.scope`).

### 5.4 `docs/en-US/ASYNC_AWAIT.md` — new section (lands with IO-1b)

> **An `Io` is a value.** `io : Io` is the event loop and its reactor — an opaque context plus a table of operations — the way `Allocator` is an allocator. `main` receives the calling thread's native one; a `Thread` or pool task is handed its worker's; a task body sees the `io` its awaiter passed in the effect bundle. Every operation that suspends or submits (`File.open`, `TcpListener.accept`, `sleep`, `io.spawn`) goes through it; a plain blocking call (`println`, `Instant.now`, `sleep_blocking`) does not. A test can hand code a different `Io` — one that fakes the clock or scripts a peer — by building one from the native value (`std/io/sim`, later) or its own table. Never construct one yourself outside a test: `Io.native()` is pragma-gated and exists for the runtime's entries.

---

## 6. Issues to file

| # | Title (file in `issues/`, filing date first) | Severity | Fixed by |
| --- | --- | --- | --- |
| 1 | `2026-11-07-a-pool-task-that-awaits-blocks-every-task-queued-behind-it-on-its-worker.md` | S2 | TP-1 |
| 2 | `2026-11-07-thread-pool-docs-describe-cpu-affinity-and-a-sentinel-barrier-the-runtime-does-not-have.md` (docs: "thread-per-core", "(CPU n)", "join_all is a barrier", "drain each other's work", "GC heap", `self : ThreadPool`) | S3 | DOC-1 |
| 3 | `issues/questions/2026-11-07-should-std-sys-ops-take-io-before-the-io-interface-lands.md` — Recommendation: no; the argument arrives with IO-1b in one sweep, not as a pre-migration | — | closed by IO-1b |

---

## 7. Confidence summary

| Position | Confidence |
| --- | --- |
| `Io` is `{ctx, vtable}` carrying the operation set; `main` keeps `io : Io`; `__yo_builtin_io` → `Io.native()` | 0.8 |
| The transform stays compiler-owned; the compiler touches the vtable in two lowerings only | 0.9 |
| Sync syscalls stay io-less ("`io` gates what the loop mediates") | 0.8 |
| A blocking `Io` is possible; a parallelizing `Threaded` `Io` is not and must not be | 0.9 |
| The runtime stays emitted C; NO_LIBC §2 upheld with the identity amendment | 0.85 |
| Shared intake queue, owned pool, `spawn_on`, per-worker loops kept | 0.8 |
| "Thread-per-core" retired as a name (no affinity was ever set) | 0.95 (measured) |
| Schedule: DOC-1 now; IO-1a/TP-1 v0.2.80; IO-1b v0.2.81; IO-1c v0.2.82; before NO_LIBC P0b | 0.75 |
