# Async generators: a `gen` block with an `io` parameter, a movable value that implements `Stream`

> **Trued 2026-12-22 (backlog cleanup, against `origin/develop` `3a4b8df9ab`):** The status below holds: AG-0b is built, and AG-1 (the lowering, `Stream` in the prelude, `tests/async-generators*`), AG-2 and AG-3 are not. One wording is old: §6 and AG-2 say a `yields` clause is an assert "without a verify pragma". The verification pragmas are deleted (DEFAULT_ON_VERIFICATION S6a), so the clause is a run-time assert in every build. AG-4's verifier tier waits for PROOF_KERNEL K6.

**Status: BACKLOG, designed 2026-12-08 (VERDICTS-101, Fable 5.2) at the maintainer's request; the first item after v0.3.0 (AG-1 in v0.3.1). AG-0b is built (v0.2.89, #2487: the model, the `agen-*` corpus rows, the twins; v0.2.91: the C model of §8's benchmarks and the eval kit, §8.1). Nothing else is built.** One part is due now: §5, the constraints on [`GENERATORS`](../reference/GENERATORS.md) G-1a (v0.2.87). AG-1 has three gates on its own build (§8). Nothing here moves the 0.3 freeze.

The fact base is `origin/develop` `222ebd066`. Every rule is stated as a difference from a `G` rule of GENERATORS.md §2; the abort protocol is [`ALLOCATION_FREE_ASYNC`](../reference/ALLOCATION_FREE_ASYNC.md) §3–§4; the trait is [`ASYNC_ITERATION_STREAM`](../reference/ASYNC_ITERATION_STREAM.md). The reasoning and the probes are `plans/verdicts/VERDICTS-101.md`. *Judgment* marks an assessment.

## 0. Scope

An async generator is a generator whose body may also `io.await`. Its value implements `Stream`, an existing colour, so it adds none (GENERATORS §0). It is not a task and not a channel: it runs only while a `next` future of it is being awaited, in the awaiter's task.

**What it is for.** Sequences an application produces by awaiting: a paged API client, a ticker, a decoder over an async reader. *Judgment:* std is not the case. None of std's 8 hand-written `Stream` impls converts (§7), because of AG16.

## 1. The design

```yo ignore
// An async generator function: an ordinary function whose result is the stream.
pages :: (fn(client : &Client, query : String) -> Impl(Stream(Item := Result(Row, HttpError))))(
  gen({ client, query }(io : Io) => {
    mut(cursor) := Option(String).None;
    while(true, {
      // A borrow of a capture and of a body local across an await: legal.
      { rows, next } := try(io.await(client.fetch_page(&query, &cursor, io)));
      for(rows, row => {
        yield(.Ok(row));
      });
      match(
        next,
        .Some(c) => {
          cursor = .Some(c);
        },
        .None => {
          break;
        }
      );
    });
  })
);

// The consumer: the written-out loop of `std/async/stream`. No new statement form.
total :: (fn(client : &Client, io : Io) -> Impl(Future(Result(usize, HttpError))))(
  io.async({ client }(io : Io) => {
    mut(rows) := pages(client, `kind = 7`);
    mut(n) := usize(0);
    while(true, {
      match(
        io.await(rows.next(io)),
        .Some(r) => {
          try(r);
          n = (n + usize(1));
        },
        .None => {
          break;
        }
      );
    });
    .Ok(n)
  })
);
```

- **`gen({ caps }(io : Io) => body)`.** One parameter, typed `Io`, makes the block an async generator; no parameter makes it GENERATORS' sync one. It is the parameter `io.async((io : Io) => …)` has, and it is the body's only way to await.
- **The body's `io` is the `Io` of the `next` call in progress.** `Stream.next(self, io)` takes an `Io` at every call, and a caller may pass a decorated one. The frame's `Io` slot is written when each `next` future starts, as an embedded child's is (AFA §1, "The frame's `Io`"). `io` is `Copy` and holds no borrow, so a copy kept in a local across a `yield` stays valid (and, `Io` not being `Send`, makes `S` not `Send`).
- **The value** is an anonymous, move-only type `S` with `S <: Stream(Item := T)`. A function returns it as `Impl(Stream(Item := T))`. `map`, `filter`, `take`, `for_each`, `collect` and a `where(S <: Stream(Item := T))` bound accept it as they accept a hand-written stream. Creating it runs none of the body and allocates nothing.
- **`Stream` keeps its shape**: `next : (fn(self : &mut Self, io : Io) -> Impl(Future(Option(Self.Item))))`. The reshaping VERDICTS-97 §2.5 asked for landed with VALUES_BY_DEFAULT §3.13 A2/A5. AG-1 moves the trait's declaration to the prelude, beside `Iterator` and `Coroutine`; `std/async/stream` keeps the combinators and re-exports the name.
- **The consumer** is unchanged. `for_await` stays deleted and `for` stays `Iterator`-only (the verdict of 2026-10-24: a suspension point is an `io.await` written in the body that suspends). Delegation inside a body is the same loop with `yield(v)` in its `.Some` arm.

**The invariant** is GENERATORS §1's with one clause added:

> An async generator suspended at a `yield` points only outward and moves by memcpy. While a `next` future of it exists, it is borrowed `&mut` and cannot move; the body is at an `await` only inside a started `next` future. That future ends by resolving or by an abort, and an abort ends the generator.

## 2. The rules

AG1–AG15 mirror G1–G15; a row says only what differs. AG16 has no generator counterpart. Codes are assigned in AG-1.

| Rule | Statement |
| --- | --- |
| **AG1, form** | `gen(c)`: `c` is a closure literal with exactly one parameter, of type `Io`. Any other parameter is an error whose help names `coro`. Two parameters are reserved (COROUTINES Q7) |
| **AG2, type** | `S <: Stream(Item := T)`; G2 for `T` and its origins |
| **AG3, body** | G3 |
| **AG4, placement** | G4, for `yield` and for `io.await`: each belongs to the innermost `gen`, `coro` or `io.async` body. An `io.async` block inside the body is another body; a `yield` in it is an error |
| **AG5, only the body suspends** | G5. A callee returns a future and the body awaits it; a callee returns a generator or a stream and the body walks it |
| **AG6, no self-reference across a `yield`** | G6 at each `yield`, unchanged. Across an `io.await` with no `yield` in the borrow's live range, a borrow of a body local or of a by-value capture is legal, as in an `io.async` body: the frame cannot move during a `next` (§1). Also not live across a `yield`: a cold future value that borrows such a place, and a `ScopedJoinHandle` (its child's block is a field of the frame, AFA-6) |
| **AG7, origins, `Send`, `Sync`** | G7. `S` moves only at a `yield`, so `Send` and `Sync` are judged over the captures and the locals live across a `yield`, plus D1's walk of the whole body. The frame's `Io` slot does not enter (`Io` is not `Send`): it is dead at a `yield` and rewritten by the next `next`. AG-1 may judge over every crossing local, which is sound and rejects more (§10, AQ5) |
| **AG8, value** | G8. A `next` future, cold or started, borrows `S` exclusively (E0911 for a second use while it lives) |
| **AG9, drop** | G9 at a `yield` state, before the first `next`, and after the end. `S` is never dropped at an `await` state: it is borrowed there. That state is left only by AG16 |
| **AG10, fused** | G10: after the body ends, every `next` resolves to `.None` |
| **AG11, one type per slot** | G11 for `Impl(Stream(Item := T))`. There is no erased form: `Dyn(Stream(…))` is E0632 (its `next` returns `Impl(Future)`; measured). The diagnostic for two generators at one slot says so and names an enum of the two, or §7's bridge (AQ2) |
| **AG12, no cycle** | G12 and E0936 on one graph: a frame embeds the generators and streams it holds in crossing locals and the frames of the futures it awaits. A `next` future holds a pointer, so `Box(S)` cuts a cycle; std gains `Box(S) <: Stream` (AG-2) |
| **AG13, await** | `io.await` is legal in this body and stays an error in a no-parameter `gen` body and in a `coro` body (C13). The help of that error names this form |
| **AG14, `try`** | G14 unchanged: legal iff `T` is `Result(U, E)`; yields the `.Err` and ends the generator |
| **AG15, contract** | `yields(s, v => P)` in the `ensures` of the function that returns `s` (§6) |
| **AG16, an aborted `next`** | A cold `next` future that is dropped changes nothing. A started one that is aborted while the body is at an `await` runs AFA's abort walk through the body: the awaited child is cancelled (lingering until its operation retires, AFA §4), every initialised slot is dropped newest first, and `S` enters the state **aborted**. The `&mut` borrow ends only after the walk has finished. A later `next` on an aborted generator traps (a panic, exit 134), like a resume of a completed coroutine (C10). Dropping an aborted generator drops nothing |

**What AG16 means for a program.** `timeout(s.next(io), d, io)` is a documented idiom (`std/async/index.yo`), and it and `select(s.next(io), other)` abort their losing operand. Over a hand-written stream the stream survives when its `next` is written to. Over an async generator it does not: the body was in the middle of an operation that no longer exists. Python, Swift and Kotlin, whose cancellation is also structured, end the producer too. The repairs: put the deadline inside the body; give up on the stream after the abort; or put a task and a channel between (§7), since `Channel.next` survives an abort. *Judgment:* the trap rather than a silent `.None`, 65%: a loop that reads `.None` as the end of the data loses the rest of it without a sign.

**Diagnostics (drafts).**

```text
error: `io.await` in a `gen` body with no `io` parameter
  help: a body that awaits is `gen({ … }(io : Io) => …)`, and its value is a `Stream`

error: `parts` is borrowed across this `yield`
  help: a suspended generator is a value that can move. A borrow of its own local may cross an
        `await`, not a `yield`

error: this scoped task is live across a `yield`
  help: join it before the `yield`, or run it in an `io.async` helper the body awaits

warning: aborting this `next` ends the generator `rows`
  help: an async generator cannot continue after its `next` is aborted; put the deadline inside
        the body, or read it through `spawned(rows, …)`

panic: `next` on an async generator whose earlier `next` was aborted at an await
```

## 3. Why this shape

- **A value, not a task.** A task and a channel cost a block per stream and 580 ns per item (VERDICTS-95 `g01b`), and the producer then runs ahead of its consumer. The value form costs no cell per item and none per generator.
- **A value, not a place.** `StreamMap(S, B, F)` holds its source by value and `next` is called by the user, as for `Iterator` (GENERATORS §3). The place form would need a twin of every `Stream` adapter.
- **`gen` with an `Io` parameter, not a new word.** The rules are G1–G15 with two edits (G6 names `yield`, G13 flips) and one addition (AG16); a second keyword would say more differs. COROUTINES rejected "`gen` with a parameter" because a data parameter changed the trait and the completion behaviour; here the completion behaviour is G10's and the parameter is a capability, not data.
- **`io` per `next`, not captured.** A captured `Io` would ignore the one each `next` is given, so a decorated or simulated `Io` would not reach the body; and creation would need an `Io` that no hand-written stream needs (`chan`, `listener.incoming()`).

## 4. Lowering

One struct, one step function and one `next` future type per expression: G-1's general body with two point kinds.

```c
struct pages_gen {                       /* the value S: its own frame */
  uint32_t __yo_fs; int __yo_walk; Io io;                     /* state; abort-walk progress; this step's Io */
  Client* client; String query;                               /* captures */
  OptString cursor; OptString next; RowsIter it; uint8_t __yo_mv_next;   /* locals live across a yield or an await */
  union { struct fetch_page_frame c0; } slot;                 /* the awaited child, embedded (AFA-3) */
};
struct pages_gen_next { struct pages_gen* self; Io io; };     /* the value of rows.next(io): cold, 24 bytes */

static int pages_gen_step(struct pages_gen* sm, Option_Result_Row* res, __yo_future_header_t* task);
static int pages_gen_next_resume(struct pages_gen_next* f, Option_Result_Row* res, __yo_future_header_t* task) {
  f->self->io = f->io;                        /* AG: the body's `io` is this step's */
  return pages_gen_step(f->self, res, task);  /* a direct call; the C compiler may inline it */
}
```

- **At a `yield`:** `sm->__yo_fs = k; *res = Some(e); return READY;` and the label. **At an `await`:** AFA's suspension unchanged: the child starts in `sm->slot`, the step returns pending, and the operation's continuation is the consumer's task. **At the end:** the finished state, `*res = None`, ready. The `default:` arm answers `.None`; the aborted state panics.
- **Two teardowns from one live set.** A `yield` state is torn down by G9's straight drop (the generator's `Drop`). An `await` state is torn down by AFA's resumable frame walk, entered from the `next` future's walk through `f->self`, ending in the aborted state.
- **Sizes.** `size_of(S)` is C's `sizeof`, as for `G`. `S` is the hand-written stream's struct plus what its `next` frame would hold (the crossing locals and the largest child), plus the state, the walk counter and the `Io` slot (24 bytes on a 64-bit target). The consumer's await slot holds 24 bytes where it held that `next` frame. `--max-frame-size` asserts on `S`.
- **Not used:** the task header, the constructor, the cancel-pending function, the captures-only value (`FutureValueInfo`'s split), a move flag on every local.
- **Needs AFA-8** (in-place operations and the lingering rule as written, v0.2.87). Nothing in the executor ABI changes: an executor sees the consumer's task and never the generator.

## 5. Constraints on G-1a (due in v0.2.87)

G-1a gives the shared lowering a suspension kind. An async generator's body has **both kinds in one body**. G-1a builds K1–K3 and K8 and must not foreclose K4–K7, which AG-1 builds.

| | Constraint |
| --- | --- |
| **K1** | **The kind belongs to the suspension point, not to the analysis or the body.** `SuspensionPoint` carries it. One walk of one body returns points of both kinds in source order under one index sequence: one state tag, one switch. A detector may recognise more than one call head. Typed side lists (`AwaitPoint` today) are keyed by `base.index` |
| **K2** | **Body facts are independent fields, never one exclusive enum (`Async` or `Gen`):** (a) the point kinds present; (b) whether the value is the frame or the captures; (c) the wrapper around the step (a task's resume, constructor and cancel-pending; none; a third later); (d) the completion shape (the arm after completion and the completion constructor, GENERATORS §6 item 4). No path derives (b), (c) or (d) from (a) |
| **K3** | **Liveness answers per kind.** `compute_cross_boundary_variables` reports, for each crossing variable, which point kinds it crosses. Field layout and `compute_overlapping_slots` use the union; G6 and G7 ask "crosses a `yield`" |
| **K4** | The step emits each suspension by **the point's kind**. The await emission (`_emit_await_suspension_core`, `emit_inline_await`, the child start and `_emit_child_io_store`) must be reachable from a body whose value is its frame: it takes the frame pointer, the task pointer, the await-slot member and the `Io` slot from the lowering context. The step's signature and result convention are the body's, not the point's |
| **K5** | The frame's fixed fields follow the points and the parameter: `__yo_walk` and the await-slot union iff the body has an await point, the `Io` slot iff the closure has an `Io` parameter. Move flags only on drop-bearing slots |
| **K6** | Teardown is chosen per state by the kind of the point it is suspended at: the resumable walk for an await, the straight drop for a `yield`. A body may have both |
| **K7** | The embedding graph's edge kinds do not depend on the node's kind: `await_graph_note_await` accepts an awaiter whose value is its frame |
| **K8** | **The checker keeps one stack of suspendable bodies**, each entry holding K2's facts and `(resume_type, yield_type, return_type)`. "Is `io.await` legal here", "is `yield` legal here" and "whose point is this" are queries on the innermost entry. G13 and C13 are one predicate that is false for G-1b's and C-1's bodies; nothing ties it to a type parameter being `unit` |

**Gate, added to G-1a's empty emit-diff:** one `tests/internal` case drives the walk with a detector that tags two kinds in one body, and checks the single numbering and the per-kind crossing sets. It needs no language feature.

## 6. Errors, contracts, verification

- **Errors** are `Result` items; `try` is G14. A failure that does not end the stream is `yield(.Err(e))`. An abort is not an error value (AG16).
- **`yields(s, v => P)`** has §7 of GENERATORS' meaning with `next` read as "a `next` future that resolves to `.Some(v)`". The producer owes `P[e/v]` at each `yield(e)`. A run-time `old(e)` is evaluated at creation and captured. There is no `yield requires`: the places `S` borrows are frozen while it lives, and that holds across an `await` too, since other tasks obey the same borrows.
- **Without a verify pragma** the clause is an `assert` at each `yield` (AG-2).
- **In the verifier** no `io.async` body is in the subset today (read: `src/verifier/` has no await case). A function whose body is an async `gen` is `outside-subset`, never `ok`, until a plan puts async bodies in.

## 7. std

| Item | Verdict | Reason |
| --- | --- | --- |
| `Channel(T)`, `Watcher`, `Incoming` | stay | Named sources whose `next` must survive an abort (`select` over `incoming.next` is the server loop) |
| `StreamMap`, `StreamFilter`, `StreamFilterMap`, `StreamTake`, `StreamSkip` | stay | An adapter over a stream that survives an abort must survive it too; as generators they would not (AG16) |
| The 7 colour twins (GENERATORS §12, T_sa) | 7 stay | A generator removes no twin; `for_each` and `collect` are consumers |
| New: `Box(S) <: Stream` | AG-2 | AG12's repair |
| New: `spawned(s, capacity, io)` in `std/async/stream` | AG-3 | Moves a stream into a task that sends each item to a channel and returns the receiving end, whose `next` survives an abort. One task block per stream; the name is AG-3's |

## 8. Gates on AG-1

| Gate | Passes when |
| --- | --- |
| **The model** (AG-0b) | `tests/generators/model.yo` with `await` as a second kind accepts the positive rows and rejects the negative rows for the recorded rule; with AG6, the scoped-handle rule or AG16 ablated, each negative row reads a dangling reference in the interpreter |
| **Abort** | On io_uring and on epoll, 0 bytes written after the abort is observed, under ASan: `timeout(s.next(io), …)` with a read into a buffer that is a body local; `select` whose loser is a `next`; the consumer's task aborted mid-`await`; the generator in a `Box` the aborted frame owns |
| **A, the benchmarks** | Instructions per item, generator ÷ hand-written `Stream`, both built by the AG-1 branch at `--optimize 2`: at most 1.25 under clang and gcc for a countdown, `map` over a channel, a `filter` loop, one await per 64 items, and an owned buffer across an await and a `yield`. 0 cells per item and per generator beyond the hand-written arm. `sizeof(S)` at most the hand-written struct plus its `next` frame plus 32 bytes. One repair round, as GENERATORS §9.2 |
| **AE, the authorship eval** | G-0c's harness, arms H (a hand-written `Stream`) and K, three model tiers, ten samples, four tasks (`ticks`, `pages` with `Result` items, a frame decoder over an async reader, a consumer that steps two streams in turn). K's first-attempt pass rate at least H's − 5 points; passing K solutions at most 0.70 of H's lines. A fifth task, an idle timeout around `next`, is recorded, not gated: it measures AG16 |

If A or AE fails after its repair round, AG-1 stays a draft; nothing is reverted.

### 8.1 AG-0b's C model and eval kit, as built

Built on `v0291/ag0b` (v0.2.91, filler). `scripts/` only; the compiler is not touched.

**The C model of gate A** (`scripts/bench/models/async-generators.c`, run by `scripts/bench-async-generator-models.sh`). Each of §8's five workloads twice, written by hand: as the `Stream` a user writes today (a struct, and a `next` that returns an `io.async` frame `{ state; self; Io; one union of the awaited child's frame }`) and as §4's lowering (one struct `S { state; walk; Io; captures; crossing locals; one union of the awaited child }`, a step that is a switch on the state, a 24-byte `next` future `{ self, io }` whose resume stores the `Io` and calls the step), each with the drop glue of AG9 and, for the buffer workload, AG16's abort walk. The sources both arms read are hand-written streams, as std's stay (§7): a `Channel` (a 64-slot ring a producer refills when the consumer parks) and a countdown. A suspension is an in-place child operation completed by an executor turn that is never inlined; the consumer is a C loop holding the `next` future in a stack slot, the same in both arms. Await-site fusion is not modelled: each await runs the future's resume, which the C compiler may inline. The figure is user-space instructions per item, `(run − run without its consumption) ÷ items`, gcc 14.3 and clang 21.1 at `-O2`, 10⁶ items, out of line with `-DNOINL`. This box has no working `perf`, so the script took its documented fallback, `valgrind --tool=callgrind`, which counts the same user-space instructions; the figures are exact and repeat to the digit (100,000 and 1,000,000 items agree to ±0.01).

| Workload | gcc | gcc, out of line | clang | clang, out of line |
| --- | --- | --- | --- | --- |
| A1 countdown, no await | 5.00 / 7.00 = **1.40** | 28.00 / 35.00 = 1.25 | 2.50 / 2.75 = 1.10 | 33.00 / 36.00 = 1.09 |
| A2 `map` over a channel | 29.52 / 38.56 = **1.31** | 107.19 / 103.30 = 0.96 | 27.61 / 29.62 = 1.07 | 102.30 / 103.42 = 1.01 |
| A3 a `filter` loop | 14.00 / 35.00 = **2.50** | 113.00 / 115.00 = 1.02 | 15.00 / 18.00 = 1.20 | 107.00 / 114.00 = 1.07 |
| A4 one await per 64 items | 18.50 / 19.47 = 1.05 | 46.69 / 43.80 = 0.94 | 40.52 / 43.53 = 1.07 | 42.75 / 43.80 = 1.02 |
| A5 owned buffer across an await and a `yield` | 60.77 / 65.00 = 1.07 | 58.73 / 66.00 = 1.12 | 63.52 / 76.98 = 1.21 | 65.80 / 75.98 = 1.15 |

Instructions per item, hand-written ÷ generator, then gen ÷ hand. Over §8's 1.25 under gcc, natural: A1 (+2 instructions on a 5-instruction loop), A2 (+9) and A3 (+21); under clang every cell is at most 1.21. *Judgment:* the three gcc cells are where AG-1's one repair round will look first. A3 is the same shape as GENERATORS W2 under gcc (gcc does not thread the state switch through the source's inlined step), which §9.2 already records; the model does not say whether the emitter can avoid it. The model is not the gate: the gate is the AG-1 branch's own output at `--optimize 2`.

- **Cells and suspensions:** 0 allocations per item and per generator beyond the hand-written arm in every workload (A5's one buffer is in both: 1 and 1); the suspensions are equal (A2, A4 and A5: 15,625 per 10⁶ items in both arms); the sums are equal in both arms.
- **`sizeof`, hand struct / its `next` frame / `S` / the generator's `next` future, bytes (the bound is hand + frame + 32):** A1 8 / 32 / 40 / 24 (bound 72); A2 8 / 64 / 72 / 24 (104); A3 8 / 64 / 72 / 24 (104); A4 16 / 40 / 48 / 24 (88); A5 32 / 40 / 64 / 24 (104). Every `S` is within the bound, and a `next` future is the 24 bytes §4 says.
- **AG16, the abort check** (`A5-abort`, with ASan and UBSan): the consumer's `next` is aborted at the third await; the walk cancels the child operation, frees the buffer and ends in the aborted state, 0 live allocations; dropping the aborted generator drops nothing; a later `next` panics (exit 134). The hand-written stream survives the same abort: its next `next` resumes at the item the abort cut, and the run's sum equals an uninterrupted run's. The real gate (§8, Abort) is io_uring and epoll under ASan on AG-1's build; this one checks the walk's shape.

**The eval kit** (`scripts/eval/async-generators/`; G-0c's harness: `scripts/eval/generators/run-e-b.sh` with `EB_KIT` set to it, `grade-e-b.py`; `summarize-ae.py` reads its samples). The four gated tasks and the fifth, as §8 names them:

| Task | What the author writes | Arms |
| --- | --- | --- |
| `ticks(n, period)` | `0..n` as `i32`, a `sleep` before each item | struct and `impl` (20 lines) / `gen` (10) |
| `pages(client)` | `Result(i32, HttpError)` items over a paged API; a failed fetch is the last item | 44 / 14 |
| `frames(r)` | a frame decoder over an async reader of byte chunks (a `ChunkReader`, itself a `Stream`): frames split by newline, spanning chunks, an empty frame, a final frame without a newline | 61 / 37 |
| `alternate(a, b)` | a stream that steps two source streams in turn and ends at the first `.None` | 37 / 26 |
| `until_idle(n, period, idle_ms, io)` (recorded, gates nothing) | the consumer of the author's own `ticks` with a `timeout` around every `next`; stops at the first timeout. It measures AG16: arm K aborts a generator | 26 / 26 |

The "consumer that steps two streams in turn" of §8 is read as `alternate`: the stream steps two source streams, and the sources are the head's hand-written `Count`, as std's stay hand-written, so both arms write the same consumer shape. The kit is `task.md`, `head.yo` (the head the author's file starts with, and the grader's), `guide-H.md` and `guide-K.md` (362 and 350 words, 3% apart, one worked example: a stream that doubles a source stream), `repair.md`, `tasks.txt`, `harness/<task>.yo`, `expected/<task>.expected` and the two reference solutions. **Arm H is graded now:** `ref-H.yo` passes all five tasks on the v0.2.89 seed with the tree's std (`GRADE_RECORD=1` recorded the expected output from it; the harness runs through `run-e-b.sh manual` end to end). **Arm K cannot run before AG-1:** `ref-K.yo` is written in the planned syntax (it parses and is formatted today) and is checked when the AG-1 build exists. Reference lines of the four gated tasks, K ÷ H: 87 / 162 = 0.54, under AE's 0.70. The deadlines of `until_idle` are 2,000 ms against a 1 ms period and 30 ms against a 400 ms period, wide margins on a shared box.

*Found on the way:* `{ a, b } := page` after an `io.await` in an async body read zeroed frame slots, so the H reference writes `self.page = page` instead of destructuring ([`issues/fixed/2026-12-16-a-record-destructure-after-an-await-in-an-async-body-binds-a-c-local-the-reads-never-see.md`](../../issues/fixed/2026-12-16-a-record-destructure-after-an-await-in-an-async-body-binds-a-c-local-the-reads-never-see.md)). Fixed in v0.2.91: the scope release lost the binding of a shorthand `{ a }` field, in `io.async`, `gen` and `coro` bodies alike. The reference keeps its workaround, which is valid code either way.

## 9. The PRs

| PR | Release | Seed | Content | Size | Gate beyond Tier 1 |
| --- | --- | --- | --- | --- | --- |
| **AG-0a** | now | no | This plan; the edits to GENERATORS (Q9, Q13, G-6, G-1a's row), COROUTINES (C-5, Q7), ROADMAP; the std findings of VERDICTS-101 filed | S | refs check; fmt |
| **G-1a** | v0.2.87 | A | **Built** (branch `v0287/g1a`, `tests/internal/suspension-kinds.test.yo`). §5: K1–K3 and K8 built, K4–K7 not foreclosed | inside G-1a's M | §5's internal test |
| **AG-0b** | v0.2.89 and v0.2.91, as filler | no | The model takes `await` as a second kind, the `next` borrow and the abort; corpus rows `agen-*` in `today` mode; the hand-written twins; the C model of §8's benchmarks; the eval's tasks and guides. `tests/` and `scripts/` only. **Built:** on `v0289/ag0b` (2026-12-14) the model (§8's first gate) takes `await` as a second suspension kind, AG1's `Io` parameter, AG8's `next` borrow, AG9's drop states, AG11's E0632, AG13's flip and AG16's abort walk, with the three ablations §8 names (AG6, the scoped-handle clause, AG16); 20 `agen-*` corpus rows (manifest rows recorded in `today` mode, model-test encodings) and seven hand-written twins. On `v0291/ag0b` (2026-12-16) the C model of §8's gate A (`scripts/bench/models/async-generators.c`, `scripts/bench-async-generator-models.sh`) and the eval kit (`scripts/eval/async-generators/`), §8.1 | M | the corpus in `today` mode; the three ablations; §8.1's checks |
| **AG-1** | v0.3.1 | A | The one-parameter form; `Stream` declared in the prelude; AG1–AG14 and AG16; the lowering (K4–K7, the `next` future, the walk through `&mut S`, the aborted state); the diagnostics; `tests/async-generators.test.yo`; the benchmarks | L | §8, all four; the corpus in `target` mode; ASan; an emit-diff of `src/main.yo` with no change |
| **AG-2** | v0.3.2 | A | AG15's run-time asserts; `Box(S) <: Stream`; AG12's `yo fix` repair; the warning on an abortable `next`; `yo explain` | M | §6's fixtures |
| **AG-3** | v0.3.2 | B | Docs in both languages (`ASYNC_AWAIT.md`, the generators page); the pack; `yo-syntax.instructions.md`; `spawned`; the `yo effects` golden line | M | develop's battery; the docs gate |
| **AG-4** | on demand | — | An erased stream; a verifier tier; a consumer form | — | — |

- **Order.** After G-1b (the general body), AFA-8 and G-3 (`try`). If `gen` moves to v0.3.x, AG-1 follows G-4 by one release.
- **Seed.** AG-1 adds no builtin name. The prelude's `Stream` is plain Yo the seed accepts. std writes the form one release after the compiler has it.
- *Judgment on size:* AG-1 is 700–1,200 lines without tests (evaluator 300–500, codegen 400–700) if G-1a meets §5; about twice that if the kind is the body's.

## 10. Rejected, and open

| Alternative | Reason |
| --- | --- |
| `io.gen(closure)` | Needs an `Io` at creation that no stream needs; the receiver would differ from the `Io` each `next` brings |
| A new word (`stream`, `gen_async`) | A third reserved word for G1–G15 with two edits |
| The body is async because it contains `io.await` | The body would change the block's kind (GENERATORS §11, row 4) |
| `io = yield(v)`: the next `Io` as the value of `yield` | A coroutine's resume argument for a value that almost never changes; a forgotten rebind is silent |
| A task and a channel as the lowering | §3 |
| The place form | §3 |
| A generator that continues after an aborted `next` (Rust's poll model) | An operation's continuation is the task, not a waker re-armed at each poll (AFA §3); the in-flight child would have to outlive the borrow that pins the frame |
| An aborted `next` reads as `.None` | AG16's *Judgment* |
| `for_await`; `for` over a `Stream` | The verdict of 2026-10-24 stands |

| | Question | Position |
| --- | --- | --- |
| **AQ1** | Trap or `.None` after an aborted `next` | Trap (65%). The strict reading changes one arm of the step |
| **AQ2** | An erased stream | None today: `Dyn(Stream)` is E0632. A `next` returning `BoxFuture` costs a block per item unless the box is reused. On demand |
| **AQ3** | A consumer form | The written loop. Reopen when GENERATORS §12's B grows in three consecutive releases |
| **AQ4** | A static rule against an abortable `next` | A warning where the operand of `timeout`, `select` or `io.spawn_scoped` is `x.next(io)` and `x`'s type is an async generator's (AG-2). Not an error: giving up on the stream after the abort is legal |
| **AQ5** | `Send` over the `yield`-crossing locals only | The precise rule is AG7's; AG-1 may ship the superset and record the rows it rejects |
| **AQ6** | Naming an `Impl` result | GENERATORS Q3; it is why no std source converts even where AG16 would allow it |
| **AQ7** | Async coroutines | Not planned: COROUTINES Q7 has the trigger. AG1 reserves the two-parameter form |
