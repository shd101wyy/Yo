# VERDICTS-101 — async generators, async coroutines, yield as a capability, and a complete `yo effects` (Fable 5.2, 2026-12-08)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's; the one item it decides provisionally (AG16) is marked "For the maintainer". The plan edits of "Text to paste" are applied in `plans/backlog/ASYNC_GENERATORS.md` (new), `plans/backlog/GENERATORS.md`, `plans/backlog/COROUTINES.md`, `plans/backlog/LEXICAL_HANDLERS.md`, `plans/backlog/POST_VBD_PLAN.md` and `plans/ROADMAP.md`; the three findings are filed under `issues/`. The probes are `v101-probes/` beside this file (the coordinator's directory: `e1.yo`, `e4.yo` and `e5.yo` for `yo effects`).

Fact base: `origin/develop` `222ebd066`; GENERATORS, COROUTINES, ALLOCATION_FREE_ASYNC, ASYNC_ITERATION_STREAM, LEXICAL_HANDLERS, POST_VBD_PLAN §4, ROADMAP, `docs/en-US/CAPABILITIES.md`, VERDICTS-97/98/100; `std/async/stream.yo`, `std/async/index.yo`, `std/net/tcp.yo`; `src/main.yo` (`run_effects`), `src/evaluator/shared/suspension-analysis*.yo`, `src/codegen/async/state-machine.yo`. **measured** = run today on the branch build `v86-defaults-d1` (`7c40b692f`, which has E-5b); **read** = from source or a plan; *Judgment* marks an assessment.

## Verdict

| Question | Answer | Confidence |
| --- | --- | --- |
| Is there a design for async generators? | Until today only a sketch. There is one now: `ASYNC_GENERATORS.md`. `gen({ caps }(io : Io) => body)` is a movable value that implements today's `Stream`; a borrow may cross an `await` but not a `yield`; **an aborted `next` ends the generator** | the shape 75%; the surface 70% |
| What must G-1a do now? | Put the suspension kind on the **point**, not on the body, and keep the body's facts as independent fields (K1–K8 below). This is the only part due before v0.3.0 | 75% that K1–K8 are enough |
| Do we need async coroutines? | **No, not now.** A sans-IO `coro` with an async driver, an async generator, and a handler value passed to an `io.async` body cover the cases found. C13 stays. The trigger is counted (below) | 85% |
| Should `yield` and `resume` be capabilities like `Io`? | **No new capability type.** The visibility half is adopted through `yo effects`; the async half is already gated by `Io` | 85% |
| `yo effects` | Move it out of LH-5 into a small PR, **LH-5a in v0.2.87**. It is a bug fix as much as a feature: today it prints a false `(none)` in four shapes and lists no method | 80% |
| When | AG-0b (model and corpus, no compiler change) as filler in v0.2.89–90; **AG-1 in v0.3.1**, AG-2 and AG-3 in v0.3.2. Nothing moves into 0.3 and the freeze does not move | AG-1 lands in v0.3.1: 60% |

**For the maintainer, decided provisionally.**

1. **AG16 changes what a documented idiom does.** `timeout(s.next(io), d, io)` (`std/async/index.yo`) leaves a hand-written stream usable; it ends an async generator, and the next `next` traps. I chose the trap over a silent `.None` (65%).
2. **std gains nothing from async generators.** None of the 8 hand-written `Stream` impls and none of the 7 colour twins converts, because std's streams must survive an aborted `next`. The case is user code, and AG-1 carries an authorship gate (AE) that can stop it. If "first after 0.3" was meant to shrink std, it will not.
3. **"Soon after 0.3" is read as v0.3.1–v0.3.2**, ahead of G-5, G-6, C-5 and LH-6.

## Async generators (design)

Build-ready depth is in `ASYNC_GENERATORS.md` (§1 the design, §2 the rules AG1–AG16, §4 the lowering, §8 the gates). The decisions:

| Topic | Decision | Why |
| --- | --- | --- |
| Surface | `gen` with one closure parameter `io : Io`; no parameter stays the sync form | The parameter `io.async((io : Io) => …)` has. The kind is fixed at the head, not by the body's contents. No new word |
| How the body takes `io` | It is the `Io` of the `next` call in progress; the frame's `Io` slot is written when each `next` future starts | `Stream.next(self, io)` brings one per call; a captured `Io` would ignore a decorated one, and creation would need an `Io` no stream needs today |
| The value | Anonymous, move-only, `S <: Stream(Item := T)`. **`Stream` is not reshaped** | **Read:** `next` is already `fn(self : &mut Self, io : Io) -> Impl(Future(Option(Self.Item)))` with a borrowing, second-class future. VERDICTS-97 §2.5's first prerequisite landed with VBD. AG-1 only moves the declaration to the prelude |
| G6 | Unchanged at a `yield`. Across an `await` a borrow of a body local is legal | The generator is `&mut`-borrowed by the `next` future for the whole step, so the frame cannot move (AFA §1, step 4). Also barred across a `yield`: a cold future that borrows a local, and a `ScopedJoinHandle` (its block is a field of the frame) |
| G13 | Flips for the one-parameter form; stands for the no-parameter form and for `coro` | One predicate on the body (K8) |
| The dropped `next` | A cold one: nothing. A started one aborted at an `await`: AFA's walk runs through the body, the generator becomes **aborted**, and a later `next` traps | Continuing would need the in-flight child to outlive the borrow that pins the frame, and an operation's continuation re-armed per poll. AFA's continuation is the task. Python, Swift and Kotlin end the producer too |
| Cancellation, drops | A `yield` state: G9's straight drop. An `await` state: AFA's resumable walk, entered from the `next` future through `&mut S`, lingering as AFA §4 says | **Read** (`std/async/index.yo`): `timeout`'s operand "is aborted and joined before `timeout` resolves", so the borrow ends only after the walk |
| Frames and sizes | The value is its frame: state, walk counter, `Io` slot (24 bytes), captures, the locals crossing either kind, one union for the awaited child. The `next` future is 24 bytes. 0 cells per item and per generator | G-1's general body with two point kinds; the await emission is AFA's, unchanged |
| Consumer | The written-out loop. `for_await` is not back; `for` stays `Iterator`-only | The verdict of 2026-10-24: a suspension point is an `io.await` written in the body that suspends. 80% |
| `try` | G14 unchanged | |
| `yields` | Same clause, same producer obligation; run-time asserts in AG-2 | |
| Verification | `outside-subset`, never `ok` | **Read:** no `io.async` body is in the verifier's subset |
| Erased form | None | **Measured:** `Box(Dyn(Stream(Item := i32)))` is E0632 |
| std | 0 of 8 impls, 0 of 7 twins. New: `Box(S) <: Stream`, and a task-and-channel bridge (`spawned`) for a stream that must survive aborts | AG16 |

Two std findings, **read, not run**; the coordinator files them with reproducers:

- `StreamTake.next` decrements `_remaining` before its await (`std/async/stream.yo`), so an aborted `next` costs `take(n)` one item. S3.
- `Incoming.next` (`std/net/tcp.yo`) `malloc`s `addr_buf` and `addr_len` before `io.await(IO_tcp.accept(…))` and frees them after it. A raw pointer has no drop, so each aborted accept leaks 132 bytes: each losing round of `select(incoming.next(io), shutdown)`. S3.

## Constraints on G-1a

G-1a merges in v0.2.87 with an empty emit-diff. If its kind is a property of the body ("this analysis is for awaits" or "for yields"), AG-1 reopens the walk, the liveness and the step. An async generator has both kinds in one body, under one state tag.

**G-1a builds:**

- **K1.** The kind is a field of `SuspensionPoint`. One walk returns points of both kinds in source order with one index sequence. A detector may recognise more than one call head. Typed side lists are keyed by `base.index`.
- **K2.** Body facts are independent fields, never one exclusive enum: (a) the point kinds present; (b) the value is the frame or the captures; (c) the wrapper around the step; (d) the completion shape. No path derives (b), (c) or (d) from (a).
- **K3.** `compute_cross_boundary_variables` reports which kinds each crossing variable crosses. Layout and slot sharing use the union; G6 and G7 ask "crosses a `yield`".
- **K8.** The checker keeps one stack of suspendable bodies; `io.await` and `yield` legality are queries on the innermost entry. G13 and C13 are one predicate, and it does not depend on any type parameter being `unit`.

**G-1a must not foreclose** (AG-1 builds them):

- **K4.** The step emits each suspension by the point's kind; the await emission is reachable from a body whose value is its frame, taking the frame pointer, task pointer, await-slot member and `Io` slot from the lowering context, not from `FutureValueInfo`.
- **K5.** `__yo_walk` and the await-slot union exist iff the body has an await point; the `Io` slot iff the closure has an `Io` parameter.
- **K6.** Teardown is chosen per state by its point's kind: the resumable walk or the straight drop. A body may have both.
- **K7.** `await_graph_note_await` accepts an awaiter whose value is its frame.

**One gate added:** a `tests/internal` case drives the walk with a detector that tags two kinds in one body and checks the numbering and the per-kind crossing sets. *Judgment:* K1–K3 and K8 add under 100 lines to G-1a.

The same four also keep the async coroutine free: the general body's `(R, Y, T)` and its point kinds stay independent.

## Async coroutines

**Not now.** What a body that awaits *and* exchanges values with its holder would be for, and what covers it:

| Use | Covered by | Left over |
| --- | --- | --- |
| A protocol parser or handshake fed by a socket | A sans-IO `coro` and a driver that awaits between resumes (COROUTINES §9; LH-4's corpus row). Testable without I/O, and CV-1 states its contract | Nothing; this is the recommended form |
| An awaited sequence | An async generator | A completion value or a per-item answer |
| A body that awaits and must ask its environment something | An `io.async` body calling a handler value (LEXICAL_HANDLERS tier 1); a handler method may return a future | Inversion of control only |
| A session object stored and stepped by a dispatcher | A task and channels | The block per session |
| A driver that steps two awaiting sessions in turn and inspects each step | Nothing | **The one real gap** |

- **Evidence of demand: none.** std and the tests hold no such machine. Rust has no async coroutine; C#, Kotlin and Swift have none; Python's `asend` and JavaScript's `next(v)` on async generators exist and are rarely used.
- **Cost.** A fourth step protocol with no adapters; C16's per-resume origin across an `await`; contracts for it; docs and an eval. The lowering would be nearly free after AG-1 (K2).
- **C13 stays** (E0934). Its help becomes: "keep the body free of I/O and let the driver await between resumes; a sequence that awaits is `gen({ … }(io : Io) => …)`". AG1 reserves the spelling `coro({ … }(first : R, io : Io) => …)`.
- **The trigger** (a new count **D** in `scripts/census-colour-twins.py`, reported with §12's): reopen when, in std plus the example repositories, any of these holds. (1) **D ≥ 3**: a `Coroutine` whose `Yield` is an enum of requests, each answered by its driver with exactly one `io.await` of a library call and nothing else. (2) Two std APIs return an `Impl(Stream)` whose last item exists only to carry a summary. (3) A filed program needs the gap in the table's last row.

## Should generators and coroutines be capabilities like Io?

Re-examined from the start, with `ctl`/`unwind` gone, LEXICAL_HANDLERS adopted and async generators designed. I would decide as VERDICTS-97 did, with more reason now.

**What `Io` is.** `io : Io` authorizes reaching the world outside the program. It does **not** make its holder suspendable: an `io.await` in a function the task calls blocks (the verdict of 2026-10-24). Suspension belongs to a block, `io.async`, and its points are written in that block. "Like `Io`" therefore cannot mean "a callee handed the value may suspend its caller"; `Io` itself does not do that.

| Reading | Buys | Costs | Verdict |
| --- | --- | --- | --- |
| **R1.** `y : Yield(T)` / `co : Resume(R)`: a callee handed it may yield | Helpers that yield (G5, C5 lifted); deep producers without the delegation loop | Without stack switching, every function with such a parameter is a state machine: a function suspendable because of a parameter, which LEXICAL_HANDLERS M7 excludes. Its call is an implicit embedded frame, so recursion is the unboxed cycle with no value to box. Rules for the type in every position. Generators would be stronger than async, where a callee cannot suspend | **No.** If helpers that yield are wanted, the answer is delegation sugar (GENERATORS §11, COROUTINES Q6) |
| **R2.** A token the body must hold, with no power to pass on (`gen((y : Yield(i32)) => …)`, `y.yield(v)`) | Nothing: there is one legal holder | A value with one legal use. No resource stands behind it: a generator calls no runtime symbol, and `HashMap.keys()` would need a capability to return an iterator | **No** |
| **R3.** Suspension visible in signatures, in `yo effects`, and in a check that a callee cannot suspend | An agent or sandbox can read "this result has not run", "this needs an `Io` to step" | Small: LH-5a | **Yes, and it mostly exists.** G5 and C5 already say no callee can suspend its caller, with or without a value in hand. The result type says the rest; LH-5a reports it as `lazy` and `suspends` |
| **R4.** The generator or coroutine *value* as a capability | — | — | **It already is one**: an unforgeable value passed by argument whose trait is its interface. `src : &mut Impl(Iterator(…))` and a resuming handler held as a `coro` are that; LH-5a lists both as `handler` |

- **The capability form of "produce values" exists, and it is the push form:** `out : &mut H`, `where(H <: Emit)`. A helper handed `out` can emit, the signature shows it, and LH-1 proves the performer against `Emit`'s contract. What it cannot do is hand control back between items. So: **push with a handler when helpers must produce; pull with `gen` when the consumer must step, zip or stop.** Pull to push is one loop; push to pull is what needs stack switching.
- **Async generators** take the one capability that has something behind it: the body's parameter is `io : Io`, and without it `io.await` is an error (AG13).
- **LLM authorship.** Every prior a model has spells `yield` as a keyword (Python, JavaScript, C#, Rust). E-a's `gen` arm passed 119 of 120 at 0.63 of the lines.
- **What would change this:** the scope run on v0.2.88 or COROUTINES §9's row 3 showing a `yield` in a helper or closure in more than 15% of first-attempt failures. Then price delegation sugar first.

## `yo effects`

**Measured today**, each line a false or missing answer:

| Signature | Reported |
| --- | --- |
| `out : &mut H` with `where(H <: Emit)`; `&mut Impl(Emit)`; `&mut Dyn(Emit)`; `f : Impl(Fn(…))`; `Box(Dyn(Fn(…)))` | `(none)` |
| `c : &mut Ctx`, `Ctx :: struct(io : Io, sink : Box(Dyn(Emit)))` | `c : Ctx [io]`, the handler missed |
| `-> Impl(Future(i32))`, `-> BoxFuture(i32)`, `-> Impl(Iterator(Item := i32))` | nothing for the result |
| An `Io` three structs deep; `Box(C)`, `Rc(C)`, `Option(Box(C))` with `C` holding an `Io`; `ArrayList(Io)` | `(none)`: **false** (`_effect_kinds_of_type` stops at depth 2 and walks only struct and enum fields) |
| A method `Conn.ping(self, io : Io) -> Result(…)`; a trait member with an `io` parameter | not listed: "(no exported functions)" |
| A generic function with `alloc : Allocator` or `-> Result(T, i32)` | correct, once, as written |

**The additions.**

1. **The walk is complete:** no depth cap, a visited set, through fields, `Box`/`Rc`/`Arc`/`Weak`/`Option`, reference and pointer targets, array, slice and tuple elements, and type arguments.
2. **`handler`, a parameter kind.** The leaf is an abstract value: a type variable with at least one bound that declares a method, `Impl(Tr)`, or `Dyn(Tr)`, `Fn`/`FnMut`/`FnOnce` included. It is found by the same walk, so `&mut H`, `Box(Dyn(Tr))` and a struct field all report. The entry names the traits, and a parameter's type is printed as written, its reference included (today `c : &mut Ctx` prints as `c : Ctx`). A marker bound (`Send`, `Copy`) and an unbounded variable report nothing: the body can only move or drop the value. A `duck(T)` binder in a parameter's type reports kind `duck`.
3. **Result kinds.** `suspends`: stepping needs an `Io` (`Impl(Future)`, `BoxFuture`, `Impl(Stream)`). `lazy`: stepped by a plain call (`Impl(Iterator)`, `Impl(Coroutine)`, a returned `Impl(Fn)`, and their `Box(Dyn(…))` forms). `fallible` also when the `Result` is a future's output, an iterator's or stream's `Item`, or a coroutine's `Return`.
4. **Methods and trait members** of exported types and traits are listed as `Type.method` and `Trait.member`.
5. **A generic function** is reported once, as written, with its type variables named. `(none)` on it holds for every instantiation.
6. `via: "future"` goes when E-6c-2 deletes the future's row.

```text
lib.yo
  evens: out : &mut H [handler: Emit]
  each: f : Impl(FnMut(x : i32) -> unit) [handler: FnMut]
  with_ctx: c : &mut Ctx [io, handler: Emit]
  sort: xs : &mut ArrayList(T) [handler: Ord]
  later: io : Io [io]; -> Impl(Future(Result(i32, String))) [suspends, fallible]
  numbers: -> Impl(Iterator(Item := Result(i64, ParseError))) [lazy, fallible]
  pages: -> Impl(Stream(Item := Result(Row, HttpError))) [suspends, fallible]
  Conn.ping: io : Io [io]; -> Result(i32, i32) [fallible]
```

**JSON.** A function gains `"owner"` (the type or trait of a method) and `"generics": [{"name", "bounds", "duck"}]`. An entry keeps `param`, `type`, `via`, `kinds` and gains: `"path"` (the field path to the leaf, `"c.sink"`), `"traits"` and `"dispatch": "static" | "dyn"` for `handler`; `"protocol": "future" | "stream" | "iterator" | "coroutine" | "fn"`, `"erased"` and `"fallible_in": "value" | "output" | "item" | "return"` for a result.

**The claim it can then make:** `(none)` means no parameter holds an `Io`, an `Allocator` or code the caller supplies, and the result is an eager value that is not a `Result`.

**Where and when.** LH-5 splits. **LH-5a** is the tool: `src/main.yo`, three cli-cases, `CAPABILITIES.md` in both languages; no prelude, no seed constraint; 350–500 lines, S–M. It lands in **v0.2.87, after E-6c-2**, which changes the same golden. It slides to v0.2.88 freely. **LH-5b** is the docs, where LH-5 was. `Impl(Coroutine)` is recognised by the same code once C-1 puts the trait in the prelude.

## Schedule

| PR | Release | Seed | Content | Size | Gate beyond Tier 1 |
| --- | --- | --- | --- | --- | --- |
| **AG-0a** | now | no | The plan; "Text to paste"; three findings filed | S | refs check; fmt |
| **G-1a** | v0.2.87 | A | K1–K3, K8 built; K4–K7 not foreclosed | inside its M | the two-kind internal test |
| **LH-5a** | v0.2.87, after E-6c-2 | no | `yo effects` complete | S–M | cli-diff; the docs gate |
| **AG-0b** | v0.2.89–90, filler | no | Model, corpus, twins, C model, eval tasks; `tests/` and `scripts/` only | M | corpus in `today` mode; three ablations |
| **AG-1** | v0.3.1 | A | The form, the rules, the lowering, the aborted state | L | abort reproducers on io_uring and epoll; the benchmark table; the eval; `target` mode; ASan; empty emit-diff |
| **AG-2** | v0.3.2 | A | `yields` asserts; `Box(S) <: Stream`; the `yo fix` repair; the abort warning | M | fixtures |
| **AG-3** | v0.3.2 | B | Docs, the pack, `spawned` | M | develop's battery |

**Before v0.3.0 without moving the freeze:** AG-0a, the G-1a constraints, LH-5a and AG-0b. AG-1 is not nearly free: it is an L in the files E-6c-2, AFA-8 and G-1 share, and v0.2.88–90 are full.

## Risks

- **AG16 bites the commonest stream idiom.** Mitigations: the trap is loud, the warning (AG-2) fires where the type is static, `spawned` is the repair, and the eval records a fifth task for it.
- **G-1a grows.** v0.2.87 already has three lanes in `state-machine.yo`. K1–K3 and K8 are data shape and one test; K4–K7 are explicitly not G-1a's.
- **No erased stream.** Two async generators at one slot have no box repair; the diagnostic must not name one.
- **AG7 over-rejects** if AG-1 judges `Send` over every crossing local; and the frame's `Io` slot must not count, or no async generator is `Send` (`Io` is not).
- **`handler` is noisy** on std (`[handler: Hash, Eq]` on most of `collections`). It is what completeness means; consumers filter by kind.
- **Value.** If AE shows no gain over a hand-written `Stream`, AG-1 stops as a draft and the plan returns to on demand.

## Text to paste

**(i)** `plans/backlog/ASYNC_GENERATORS.md`: the file beside this one, whole. Add its line to `plans/README.md`'s backlog index.

**(ii) GENERATORS.md.**

- §2, G13:

  > | **G13, no await** | `io.await` lexically inside a no-parameter `gen` body is an error. A body that awaits is the one-parameter form of [`ASYNC_GENERATORS`](ASYNC_GENERATORS.md), which G-1b rejects under G1 until AG-1 |

- §11, Q9:

  > | **Q9** | Async generators (`Stream`) | Designed 2026-12-08 (VERDICTS-101): [`ASYNC_GENERATORS`](ASYNC_GENERATORS.md). `gen({ caps }(io : Io) => body)` is a `Stream`; `Stream.next` already has the shape; an aborted `next` ends the generator. AG-1 in v0.3.1 |

- §11, Q13:

  > | **Q13** | The async half | Answered: an async generator is a `Stream`, an existing colour, so §0's sentence holds for both halves. Until AG-1, an I/O-bound lazy sequence is a hand-written `Stream`, or a blocking reader in a sync `gen` body |

- §10, G-6:

  > | **G-6** | on demand | A, B | Leaf-direct recursion; overlapped frame fields. Async generators left this row on 2026-12-08: ASYNC_GENERATORS AG-0b…AG-3 | L each | — |

- §11, the first two rejected rows gain:

  > Re-examined 2026-12-08 (VERDICTS-101) with `ctl`/`unwind` gone and LEXICAL_HANDLERS adopted: stands. `Io` itself does not let a callee suspend its caller; the capability form of producing values is the push form, a handler parameter (`out : &mut H`, `where(H <: Emit)`).

- G-4's documentation list gains: "the generators page says when to push with a handler and when to pull with `gen`".

**(iii) GENERATORS §10, the G-1a row.** Content:

> The suspension-kind parameter of the shared lowering, no language change. The kind is a field of each suspension point, one walk returns both kinds under one numbering, liveness answers per kind, body facts are independent fields, and the checker keeps one stack of suspendable bodies (ASYNC_GENERATORS §5, K1–K3 and K8; K4–K7 not foreclosed)

Gate:

> the empty emit-diff of `src/main.yo`; an internal test with a two-kind detector

**(iv) COROUTINES.md.**

- §10, C-5:

  > | **C-5** | on demand | A, B | CV-2; delegation; lending yields; the fixed-origin argument | L each | — |

- §11, Q7:

  > | **Q7** | `io.await` in a `coro` body | **Not planned** (VERDICTS-101). A sans-IO `coro` with an async driver, an async generator ([`ASYNC_GENERATORS`](ASYNC_GENERATORS.md)) and a handler value in an `io.async` body cover the cases found. C13 stays; the spelling `coro({ … }(first : R, io : Io) => …)` is reserved. Reopened when, in std plus the example repositories, the census counts three coroutines whose `Yield` is an enum of requests each answered by one `io.await` and nothing else; or two `Impl(Stream)` results whose last item only carries a summary; or a filed program must step two awaiting sessions in turn |

- §2, C13's help text: as in "Async coroutines" above.

**(v) LEXICAL_HANDLERS.md.**

- §8, LH-5 becomes two rows: LH-5a below, and LH-5b with LH-5's text less its last clause (`yo effects` lists trait-typed handler parameters).

  > | **LH-5a** | `yo effects` complete (VERDICTS-101): a full type walk; the kind `handler` for an abstract trait-typed parameter or field, naming its traits; `lazy` and `suspends` for a result; methods and trait members listed; a generic function reported once | S–M, D | E-6c-2 | no | three cli-cases; `CAPABILITIES.md` in both languages |` and `| **LH-5b** |

- §6, the `yo effects` row: `(LH-5)` → `(LH-5a, v0.2.87)`. §10: the v0.2.87 row gains `LH-5a`; the v0.2.90 row reads `LH-4; LH-5b, with C-4's docs`.

**(vi) ROADMAP.md.**

- v0.2.87 row, after the G-1 clause:

  > ; G-1a meets ASYNC_GENERATORS §5 (the kind is per suspension point); LH-5a (`yo effects` complete: handler parameters, lazy and suspending results, methods)

- v0.2.89 row: `; ASYNC_GENERATORS AG-0b as filler (the model and corpus)`
- v0.2.90 row: `LH-5 (docs)` → `LH-5b (docs)`
- After "v0.4.0's theme is no libc and erase by default.":

  > **First after v0.3.0:** async generators ([`ASYNC_GENERATORS`](backlog/ASYNC_GENERATORS.md)): `gen({ … }(io : Io) => …)` is a `Stream`; AG-1 in v0.3.1 behind its abort, benchmark and eval gates, AG-2 and AG-3 in v0.3.2. Async coroutines are not planned (COROUTINES Q7).

- Lane A, after the coroutines sentence:

  > Async generators ([`ASYNC_GENERATORS`](backlog/ASYNC_GENERATORS.md)): designed 2026-12-08, first after v0.3.0; G-1a carries their constraints.

- POST_VBD_PLAN §4, the map's v0.2.87 row gains `LH-5a`.

**(vii) Issues to file** (the coordinator's; each with a reproducer): `yo effects` prints a false `(none)` for a capability three structs deep, behind `Box`/`Rc`/`ArrayList`, and lists no method (S2, fixed by LH-5a; `v101-probes/e1.yo`, `e4.yo`, `e5.yo`); `StreamTake` and `Incoming` under an aborted `next` (S3 each, above).
