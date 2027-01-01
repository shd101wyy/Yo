# Composable effects in the Effect-TS sense: a future of a `Result`, a declared enum for the failures, bounds for the requirements

> **Trued 2026-12-22 (backlog cleanup, against `origin/develop` `3a4b8df9ab`):** Nothing here is built except the decided row, CE-V1 (v0.2.95) and CE-2′ (v0.2.97). Three things to re-check before any step starts. CE-4 (`yo fix` writes the bound E0634 names) overlaps `yo fix --generic-bounds` (v0.2.86, `src/fix-generic-bounds.yo`); whether that already covers CE-4's case was not run. CE-E names LH-E's harness, which does not exist ([`LEXICAL_HANDLERS`](LEXICAL_HANDLERS.md) LH-E has not run). Every measure stated as "`ok` under `yo verify`" (§5, CE-0, CE-E) has lapsed: `yo verify` left the product at PROOF_KERNEL K0 (v0.2.92). CE-V1 was closed by v0.2.95 (note of 2026-12-28 in §5.6); CE-V2 is an open issue: `issues/2026-12-18-a-bound-member-that-returns-a-result-is-outside-the-verifier-subset.md`. std already has `join_all`, `race_first` and `timeout` (`std/async/index.yo`); CE-1's `TaskScope`, `try_join_all`, `map_concurrent`, `Backoff` and `retry` are not built.

**Status:** BACKLOG — research/design (Fable, 2026-12-18); nothing adopted until the maintainer decides, except the error channel (next paragraph). Written at the maintainer's request: "I mean completely composable effects like in effect-ts. Is that possible to do? Can we ask Fable to audit that and make a backlog design doc? Also including the code examples and syntaxes." The maintainer added one constraint the same day, and this document treats it as a requirement, not a weight: "Let's make sure it won't break our verification. That's the bottom line."

**Adopted 2027-01-01: CE-1, whose design is §3.10** ([`VERDICTS-142`](../verdicts/VERDICTS-142-native-sources-the-main-thread-and-std-gaps.md)). The rest of this document stays undecided.

**Decided 2026-12-18 (maintainer, on the ruling VERDICTS-UNION-VS-ENUM, Fable 5.2): the error channel is a declared enum. Yo gets no union type former, `A | B`.** The ruling is recorded in §3.2, and its row is `COMPOSABLE_EFFECTS.error-channel-is-a-declared-enum`. It reverses this document's first draft, which proposed closed union types as piece CE-2. Everything else here is undecided.

**The target.** [Effect](https://effect.website) (Effect-TS): `Effect<A, E, R>`, a lazy description of a program with a typed success `A`, a typed error channel `E` that unions when two effects compose, and a typed requirements channel `R`; services and layers; fibers with interruption; scopes; schedules; streams; a test clock. It is a different target from the one the coordinator's audit of the same day covered (deep handlers in the Koka and OCaml 5 sense): Effect has no handler that receives a continuation. It is a typed, lazy, fiber-based runtime.

**Fact base.** Yo: `origin/develop` `f40e838006` and the released v0.2.90 (`yo 0.2.90`, its bundled std, Z3 5.1.0). Effect: the v3 pages of effect.website read on 2026-12-18 (services, layers, expected errors, retrying, timing out, basic concurrency, scope) and the reading recorded in [`EFFECT_TS_ADOPTION_CANDIDATES`](EFFECT_TS_ADOPTION_CANDIDATES.md), which this document builds on and does not repeat. Silk: [`SILK_ADOPTION_CANDIDATES`](SILK_ADOPTION_CANDIDATES.md), whose measured objections are used in §7.

**Evidence labels.** **measured**: a probe run today with the released v0.2.90 (35 files in the author's scratch directory `fable-effects-probes/`, with a `RESULTS.txt`; the sources are not in the tree; the table is at the end). **read**: from a plan, the source or a documentation page. **recalled**: from memory, not re-checked today. *Judgment* marks an assessment. No stage-1 compiler was built: every "today" claim is about the released v0.2.90.

**Rulings this design keeps.** `ERRORS_AS_VALUES.no-handlers`, `.try`, `.future-no-row`, `.ensures-every-return` and `.panic-ends-the-process`; [`VERDICTS-96`](../verdicts/VERDICTS-96.md) (one kind of exit); [`LEXICAL_HANDLERS`](LEXICAL_HANDLERS.md) M1–M8 and D1–D13; [`GENERATORS`](../reference/GENERATORS.md) §0; [`USER_DEFINED_IO_EXECUTORS`](USER_DEFINED_IO_EXECUTORS.md) D9; the generic contract model ([`GENERIC_CONTRACT_MODEL`](../reference/GENERIC_CONTRACT_MODEL.md)); `DEFAULT_ON_VERIFICATION` D10, D17 and the frame rule D18 (ruled 2026-12-18 for S6a: "the frame of a call is its `&mut` arguments"; it lands with S6a and is not a row on develop yet); `ERRORS_AS_VALUES.error-types` and [VERDICTS-103](../verdicts/VERDICTS-103.md) (a declared error enum with written `From` impls). It amends no row.

Related: [`EFFECT_TS_ADOPTION_CANDIDATES`](EFFECT_TS_ADOPTION_CANDIDATES.md) (the library catalogue: FX1–FX12), [`KOTLIN_ADOPTION_CANDIDATES`](KOTLIN_ADOPTION_CANDIDATES.md) (K1 `TaskScope`, K6), [`ALLOCATION_FREE_ASYNC`](../reference/ALLOCATION_FREE_ASYNC.md), [`COROUTINES`](../reference/COROUTINES.md) §6 (the per-step contract this design reuses), [`PROVED_BY_DEFAULT`](PROVED_BY_DEFAULT.md) (PD1), [`docs/en-US/CAPABILITIES.md`](../../docs/en-US/CAPABILITIES.md).

## 0. The verdict

**The constraint first.** No piece below is proposed unless it keeps modular verification intact: a contract proved per function, one kind of exit, the frame rule, the generic contract model, and the verified subset. A piece that cannot meet that is in §5.5, "Rejected: breaks verification", with the program that shows it. The first gate of the plan (§8, CE-0) is a verification eval, run before any surface lands.

**Is Effect-style composability possible in Yo? Yes for what a program gets from it, no for how Effect gets it.**

- **What a program gets** from `Effect<A, E, R>`, and all of it is reachable in Yo with every decision made at compile time:
  - failures are typed, and two fallible calls compose under `try` through one declared enum and the one `impl` that lists its sources;
  - requirements are typed, a function states what it needs once, and a missing service is a compile error at the edge;
  - an effect is a lazy value;
  - fibers are structured and interruptible, a resource is released on every path, and a test swaps the services.
- **How Effect gets it**, and none of this is reachable without reversing an adopted ruling or breaking a proof:
  - `E` and `R` are *inferred into signatures*;
  - a service is *found* by its tag instead of being passed;
  - a cleanup may *wait* while its fiber is being interrupted, and a region may refuse interruption;
  - a defect is *caught* by a supervisor;
  - one type covers sync and async code.
- **So "completely composable" holds in this form:** any two effects compose, and the `E` and `R` of the composition are *computed and checked by the compiler and written once per function*, not inferred. The `E` of a composition is a declared enum, and the `R` is a bound list. The compiler already prints what is missing (E0935 for a failure, E0634 for a requirement, both **measured**), and the plan makes both messages complete (CE-2′, CE-4). Nobody writes one argument per service, and nobody writes an error conversion the compiler has not printed.

**The classes.**

| Class | What | Evidence |
| --- | --- | --- |
| **Library over today's Yo** (no compiler change) | The effect value (a cold `Impl(Future(Result(T, E)))`); generator-style bodies (`io.async`, `try`, `io.await`); the `R` channel as trait bounds on one context parameter, resolved by monomorphisation; scopes as `Drop`; a schedule as an iterator of delays and a `retry` written over it; `timeout`, `race_first`, `select`; streams, channels, mutexes; testing by passing another context | **measured**: the three programs of §4 check, compile and run on v0.2.90 in this form |
| **std pieces that are designed and not built** | `TaskScope` (K1) and `map_concurrent` (FX4) for a run-time number of owned children; `Backoff` and `retry` (FX2); the virtual clock (EX-3, FX3) | **measured**: without `TaskScope`, the fan-out of §4.3 detaches the child it is joining when it is interrupted |
| **Diagnostics** (no new concept) | E0935 prints the composite enum and its `impl` when the destination is a leaf enum; `A \| B` on two types is E0642 with the same repair (CE-2′, landed in v0.2.97) | **measured**: `tests/cli-cases/try-into-a-leaf-error-enum`, `tests/cli-cases/union-of-types`. In v0.2.90 E0935 advised giving the leaf enum a variant (`u01`), and `A \| B` was the generic E0610 (`p03`) |
| **Verifier work the design needs** | The gaps of the released verifier that §5.6 lists, and the "suspended bodies" family of PROVED_BY_DEFAULT PD1, specified here as a future's `completes` clause (§5.4) | **measured**: a function with an `Io` parameter is outside the subset today, with or without this design |
| **Rejected** | Inference of `E` and `R` across function boundaries; services found by tag, `Layer` resolution, fiber-local state; effectful finalizers and uninterruptible regions; caught defects; an `Effect` type with an `R` parameter; rows with variables; `Effect.gen`'s unmarked propagation; one colour | §5.5, §7 |
| **Declined** (decided 2026-12-18) | A union type former `A \| B` for the `E` channel. It does not break verification; it is a second sum type for the whole language | §3.2, §7 |

**What it costs.** *Judgment:* 7 to 9 lane-weeks for the recommended path (§8's sizes sum to 7 to 9.5): 2 to 3 for the verification eval and the two verifier gaps, 2 to 3 for the std pieces, 2 for the authorship eval and the docs, 1 to 1.5 for the diagnostics piece and the E0634 repair. Proving async bodies (CE-V3) is 3 to 4 more, and PROVED_BY_DEFAULT owes that work whatever is decided here. Nothing in the path adds syntax.

**Confidence (*Judgment*).**

- 90% that the library class covers every program Effect's core (`Effect`, `Layer`, `Fiber`, `Scope`, `Schedule`) is used for, at the price of written signatures.
- 85% that the declared enum is the right error channel (the ruling's own figure, which reverses the 75% this document first gave to union types).
- 70% that the `completes` rule of §5.4 is sound as stated. That is why it is a study with probes before it is a PR.
- 85% that nothing in the adopted set changes the outcome of a function the verifier proves today. CE-0 measures it.

## 1. What Effect's composability consists of

Eight properties. "Yo today" was probed; "proposed" is this document.

| # | Property in Effect | Yo today | Proposed |
| --- | --- | --- | --- |
| P1 | An effect is a lazy value; nothing runs until it is run | A future is cold and movable; `io.await` or `io.spawn` starts it (**read**, AFA §1) | unchanged |
| P2 | Sequencing: `yield*` in `Effect.gen`, or `flatMap` | `try(io.await(f))` in an `io.async` body; `try(f(x))` in a plain function | unchanged |
| P3 | `E` unions on composition, with nothing declared | A third enum, its `Display`, and one `impl` listing the `From` conversions (FX1); E0935 prints the line (**measured**) | unchanged: a declared enum. E0935 prints the enum and its `impl` when the destination is a leaf enum (CE-2′, §3.2) |
| P4 | Handling one failure removes it from `E` (`catchTag`) | A `match` that returns a different, declared error type (**measured**, §4.1) | unchanged: a `match` into a smaller declared enum (§3.2) |
| P5 | `R` unions on composition; `yield* Tag` uses a service | One parameter per capability, or a record lent as `&App` | one context parameter whose bounds are the requirement set; **works today** (§3.3) |
| P6 | Providing is separate from using; a missing service is a type error | A missing argument is a type error at that call | a missing service is E0602 at the edge, a requirement added in a leaf is E0634 on the path (**measured**) |
| P7 | Fibers: fork, join, interrupt, race, bounded `all`; children die with the parent | `io.spawn`, `io.spawn_scoped`, `abort`, `timeout`, `race_first`, `select`, `join_all`; no owner for a run-time number of children | `TaskScope`, `map_concurrent` (K1, FX4); the rest unchanged |
| P8 | A resource is released on success, failure and interruption | `Drop`, run on every path and by the abort walk (**measured**, §4.3) | unchanged |

Effect needs a runtime for all eight because TypeScript has no typed `throw`, no lazy `Promise`, no destructors and no cancellation. Yo has each as a language or std feature already. The delta is the diagnostics of P3, the ergonomics of P5 and the std pieces of P7.

## 2. The mapping: every Effect concept to its Yo design

Status: **exists** (in v0.2.90), **library** (writable today, no compiler change), **std** (a designed std piece), **planned** (in another plan), **rejected**.

| Effect | Yo | Status | Reason |
| --- | --- | --- | --- |
| `Effect<A, E, R>` | `Impl(Future(Result(A, E)))` for a closed effect; a function of a context for an open one (§3.1) | exists | The future is the lazy value. `R` is not a parameter of the type: `ERRORS_AS_VALUES.future-no-row` |
| `Effect.succeed`, `Effect.sync` | a value; a plain function | exists | A sync computation is not wrapped |
| `Effect.fail(e)` | `.Err(e)`; `return(.Err(e))` | exists | |
| `Effect.gen` and `yield*` | `io.async(...)` with `try(io.await(f))` | exists | Three marks where Effect has one: failure, suspension, the `Io` (§3.4) |
| `pipe`, `flatMap`, `map`, `tap` | statements in a body; `Result`'s `map`, `and_then`, `inspect` | exists | One spelling; no data-last twins |
| `E` as a union | a declared enum with one variant per source and written `From` impls | exists | §3.2. A union type former is declined |
| `catchTag`, `catchTags` | `match` on the enum's variants; a failure that is passed on goes into a smaller declared enum | exists | §3.2 |
| `catchAll`, `orElse`, `mapError`, `either` | `match`; `or_else`; `map_err`; the `Result` is a value already | exists | |
| `Cause`, `Exit` | `Option(Result(T, E))` from a join; a defect is a panic | exists | `ERRORS_AS_VALUES.panic-ends-the-process` |
| `catchAllDefect`, `sandbox`, `Cause.Die` | none | rejected | §5.5 row 3 |
| `Context.Tag`, a service | a `trait` | exists | LEXICAL_HANDLERS D1 |
| `yield* Tag` | a method call on the context parameter | library | §3.3; a lookup by tag is rejected (§5.5 row 1) |
| `R` | the `where(C <: (S1, S2))` of a function | library | §3.3 |
| `Effect.provide`, `provideService` | passing a context value | library | |
| `Layer.succeed`, `Layer.effect`, `Layer.scoped` | a constructor function; a value bound in `main`; `Drop` | exists | §3.3, R7 |
| `Layer.merge`, `Layer.provide`, memoization | a struct of services; argument order; a binding | exists | Nothing to resolve, so no memoization rule |
| `ManagedRuntime`, `Runtime<R>` | `main :: (fn(io : Io) -> unit)` | exists | Effect 4 deleted `Runtime<R>` (**read**, the catalogue §1.2) |
| Default services (`Clock`, `Console`, `Random`, `ConfigProvider`, `Tracer`) | the closed ambient table of `CAPABILITIES.md` | exists | FX6 |
| `Effect.fork`, `Fiber.join`, `Fiber.await` | `io.spawn`, `io.await(h.join(io))` | exists | |
| `forkScoped`, `forkIn`, `FiberSet` | `io.spawn_scoped`; `TaskScope` | exists; std | K1 |
| `forkDaemon` | `io.spawn` and a dropped handle | exists | |
| `Fiber.interrupt` | `h.abort()` then `io.await(h.join(io))` | exists | D9 |
| `Effect.race`, `raceAll`, `timeout` | `select`, `race_first`, `timeout` | exists | Each aborts and joins its losers |
| `Effect.all`, `forEach` with `{ concurrency: n }` | `join_all`; `map_concurrent(items, n, f, io)` | exists; std | FX4 |
| `onInterrupt`, effectful finalizers, `uninterruptible`, `disconnect` | none | rejected | §5.5 row 4 |
| Supervision (`Supervisor`, a child's failure seen by the parent) | the parent reads each child's `Option(Result(T, E))`; `try_join_all` returns the first `.Err` | std | K1 |
| `Scope`, `acquireRelease`, `addFinalizer` | a type with `Drop`; a block | exists | §3.6 |
| A finalizer told the `Exit` | none | rejected | `Drop` is not told how its scope ended; a commit-or-rollback guard carries a flag (§3.6) |
| `Schedule` | an `Iterator(Item := Duration)`; `Backoff` | std | FX2 |
| `Effect.retry`, `repeat` | `retry(delays, op, io)`; a `for` over the delays | std | FX2; **measured** as a 32-line function (§4.2) |
| `Stream`, `Sink`, `Channel` | `Stream` and its adapters; an async `gen` (AG-1); a `coro` | exists; planned | FX12 |
| `Queue`, `PubSub` | `Channel(T)`; `PubSub` on demand | exists | GENERATORS §12 counts the twins |
| `Ref` | a `mut` local; a field of a `&mut` service; `Rc(RefCell(T))` when shared | exists | One loop thread: no atomics |
| `SynchronizedRef`, `Semaphore` | `std/async/mutex`; `with_permit` | exists | |
| `Deferred`, `Latch` | `Park`/`Waker`; a `JoinHandle` | exists | |
| `FiberRef`, `Effect.annotateLogs`, `withSpan` by fiber | a field of the context; a derived context passed down | library | Fiber-local state is rejected (§5.5 row 1) |
| `Config`, `ConfigProvider`, `Redacted` | FX9, FX8 | std | |
| `Logger`, `Tracer`, `Metric` | `std/log` (ambient, observation only); a tracer or a meter is a service in the context | exists; library | SK2 gives the membership rule for the ambient set |
| `TestClock`, `TestContext` | `std/io/sim` (EX-3); another context value | planned; library | §3.9 |
| `STM`, `TxRef` | a section without an `io.await` is atomic already | rejected | the catalogue §5 |
| `Schema`, `Data`, `Match`, `Brand`, `Option`, `Either` | derives, `enum`, `match`, `newtype`, `Refine` | exists | the catalogue §2 |
| `Request`, `RequestResolver`, `Pool` | FX10, FX11 | std, on demand | |

## 3. The designs

### 3.1 The effect value

**An effect with its requirements met is a cold future of a `Result`. An effect that still needs something is a function of what it needs.** There is no `Effect` type former.

```yo
E :: enum(Bad);

// Effect<number, E, never>: a lazy value. Building it runs nothing and allocates nothing.
twice :: (fn(n : i32, io : Io) -> Impl(Future(Result(i32, E))))(
  io.async({ n }(io : Io) => cond((n > i32(0)) => .Ok(n * i32(2)), true => .Err(.Bad)))
);
```

| Question | Answer |
| --- | --- |
| Is it lazy? | Yes. A future value is cold; `io.await(f)` runs it in the awaiter's frame and `io.spawn(f)` makes it a task (AFA §1, **read**) |
| Can it run twice? | No. A future is move-only and an await consumes it. A reusable effect is a closure that makes a fresh future, which is what `retry` takes (§3.7). Effect's `Effect` value is reusable; Silk split the same thing into `Effect`, `mut Effect` and `once Effect` (**read**) |
| Where does `R` go? | Into the function that builds the future: `fn(args, ctx : &C, io : Io) -> Impl(Future(…))`. Provision is the call. A future's type has no row (`ERRORS_AS_VALUES.future-no-row`) |
| Is a sync effect wrapped? | No. A function that does not wait is a function. Its failure is a `Result`, its requirements are parameters |
| Is there a name for the type? | It can be written, and std should not ship it (§9, Q6). **Measured** (`p04`): `Effect :: (fn(comptime(T) : Type, comptime(E) : Type) -> comptime(Trait))(Future(Result(T, E)));` checks, and `Impl(Effect(i32, E))` is accepted as a result type |

### 3.2 The error channel: a declared enum

**Decided 2026-12-18.** A function that combines failures returns a declared error enum with written `From` impls ([VERDICTS-103](../verdicts/VERDICTS-103.md)). Yo has no union type former: `A | B` on two types stays an error. This section records the ruling VERDICTS-UNION-VS-ENUM (Fable 5.2, 2026-12-18; fact base `origin/develop` `c891324403`, probes `u01`–`u03` on the released v0.2.90), which the maintainer approved the same day. It is recorded here and not under `plans/verdicts/`, whose files are numbered. It reverses this document's first draft, which proposed closed union types (`A | B`, piece CE-2) and gave them 75%.

**The form.** Valid today (**measured**, `u02`: it checks, runs and prints `ok 8`, `ok 404`, `db`).

```yo
{ println } :: import("std/fmt");
DbError :: enum(ConnectionLost);
RenderError :: enum(BadTemplate);
// Combining: one variant per source, and one `impl` that lists the conversions.
GetUserError :: enum(Db(e : DbError), NotFound(id : i32));
impl(GetUserError, From(DbError)(from : (e -> .Db(e))));
// Widening: a `From` whose body matches variant to variant.
PageError :: enum(Db(e : DbError), NotFound(id : i32), Render(e : RenderError));
impl(
  PageError,
  From(GetUserError)(from : (e -> match(e, .Db(d) => .Db(d), .NotFound(id) => .NotFound(id)))),
  From(RenderError)(from : (e -> .Render(e)))
);
find :: (fn(id : i32) -> Result(i32, DbError))(cond((id < i32(0)) => .Err(.ConnectionLost), true => .Ok(id)));
get_user :: (fn(id : i32) -> Result(i32, GetUserError))({
  v := try(find(id));
  cond((v == i32(7)) => .Ok(v), true => .Err(.NotFound(id)))
});
render :: (fn(u : i32) -> Result(i32, RenderError))(cond((u > i32(100)) => .Err(.BadTemplate), true => .Ok(u + i32(1))));
page :: (fn(id : i32) -> Result(i32, PageError))({
  u := try(get_user(id));
  r := try(render(u));
  .Ok(r)
});
// Narrowing: handle one failure, pass the rest on in a smaller declared enum.
RestError :: enum(Db(e : DbError), Render(e : RenderError));
handle :: (fn(id : i32) -> Result(i32, RestError))(
  match(
    page(id),
    .Ok(v) => .Ok(v),
    .Err(.NotFound(_)) => .Ok(i32(404)),
    .Err(.Db(e)) => .Err(.Db(e)),
    .Err(.Render(e)) => .Err(.Render(e))
  )
);
main :: (fn() -> unit)({
  match(handle(i32(7)), .Ok(v) => println(`ok ${v}`), .Err(_) => println(`err`));
  match(handle(i32(8)), .Ok(v) => println(`ok ${v}`), .Err(_) => println(`err`));
  match(handle(i32(-1)), .Ok(v) => println(`ok ${v}`), .Err(.Db(_)) => println(`db`), .Err(.Render(_)) => println(`render`));
});
export(main);
```

| Effect | The declared-enum form |
| --- | --- |
| `E` unions when two effects compose | **Combining.** An enum with a variant per source and one `impl` that lists the `From` conversions. `try` converts (`ERRORS_AS_VALUES.try`) |
| A caller's wider `E` accepts a callee's narrower one | **Widening.** A `From` whose body matches variant to variant (`PageError` from `GetUserError` above) |
| `catchTag` removes a member from `E` | **Narrowing.** A `match` that handles one failure and returns the rest in a smaller declared enum (`RestError` above) |
| A failure added in a leaf changes every type on the path, and handlers stop compiling | **A gained member is caught.** With a variant added to `GetUserError`, the widening `From` is E0607, "Missing case: .Banned" (**measured**, `u02b`) |

**The gap was a diagnostic, and CE-2′ closed it in v0.2.97.** **Measured** on v0.2.90 (`u01`): a second failure `try`d in a body whose error type is a leaf enum got E0935 with the advice "give `ParseError` a variant that holds a `NetError`", which is the wrong repair for a type the author does not own. And `A | B` on two types was the generic E0610 (`p03`). CE-2′ (§8):

- E0935 prints the composite, the enum and its one `impl`, when the destination is a leaf enum. The code can be pasted as it is: a missing
  import is a line of it, and its names are free in the module.
- `A | B` on two types is E0642, with the same repair for all the types of the chain.
- `docs/*/ERROR_HANDLING.md` and the pack have the widening and narrowing patterns above.

**What a leaf is** (`is_leaf_error_enum`, `src/evaluator/error-enum.yo`). An enum is a leaf when it takes in no other failure, and it takes one in
when one of these holds:

1. A `From` of an enum or a struct is written for it. A `From(i32)` does not count: a number is a code and no failure.
2. A variant has one field, and that field's type implements `Error`.

An enum in a payload is not enough (`Unexpected(token : Token)` says what was read), and neither is the enum's name. If the rule is wrong, the repair is still
a correct program: a composite taken for a leaf is nested in the new enum. When a variant already holds the operand's error, E0935 prints the missing `impl`
line, whatever the enum is. A composite keeps the advice it had: write the `From`, or add a variant.

**Why not a union type.** The ruling's reasons, in its order.

1. **It is a second sum type for the whole language, not an error feature.** The draft allowed it wherever a type is written. With it come a structural type former with normalisation (Yo's first unordered type), a compiler-provided `From` (what VERDICTS-103 refused nine days earlier), a type-test pattern, a binder whose type is "what earlier arms left" (Yo's first flow-dependent type), implicit trait impls with a ban on written ones, a canonical tag order with re-tagging, and a restriction on type variables. "One way to do a thing" is broken everywhere a model can write a union of an `i32` and a `String`.
2. **It does not replace the enum, so every author chooses, forever.** The enum is still required for a conversion that is not a wrapper (`_e -> .TimedOut`, in §4.2's own program), for two failures of one type in different roles, for a `Display` that adds context, for any trait impl on the error, for a generic combinator, and for a documented public API.
3. **The verifier gets no new trusted code with the enum.** A union adds a datatype former, by-cases re-tag functions in both directions and a structural sort identity, and its ban on type variables exists only to fence off an unsoundness the feature itself creates (§5.5 row 2).
4. **Counted demand is one site** (below).
5. **A model's prior in a Rust-shaped surface is an enum and `From`** (**read**, VERDICTS-103 §2). A union imports the TypeScript reflexes Yo refuses: subsumption, narrowing in an `if`, a nullable member. Each is a new first-attempt error class. AGENT_ONLY_POSITION recommendation 7 says what to do with a reflex: meet it with a coded diagnostic that has a unique repair.
6. **The pattern spelling the draft chose is taken** (**measured**, `u03`). `.Err((nf : NotFound))` is E0406 today, "Label "nf" not found in variant "Err"": `(label : pattern)` is the labeled sub-pattern, and a parenthesised `|` in pattern position is the or-pattern. A union would need a new pattern syntax as well.
7. **Signature churn.** A union's member list is in every signature on the path, so a leaf that gains a failure edits N signatures. With an enum it edits one enum and one `From` clause. The draft's projection `ErrorOf(f)` repaired that by making a signature depend on another function's, which is the non-local reading §7 rejects inference for.
8. **Names, layout, docs.** "Union" already means C's untagged `union(...)`, and `|` would gain a third meaning beside bit-or and the or-pattern. An anonymous type has a mangled C name, tag values that move when a member is added, and no `yo doc` page or per-variant doc comment.
9. **Cost and freeze.** 3 to 5 lane-weeks, 0.3.2 at the earliest, plus a draft build only to run the eval that would decide on it.

**Counted evidence** (**measured** by the ruling on `c891324403`, unless said).

- **Wrapper-shaped error `From` impls:** std 1 (private), `src/` 0, `markdown-yo` 0 in 56 files, `tests/` 4, the docs 2 per language.
- **Fallible std signatures:** 344 return a typed error enum and 26 return `AnyError`. Of those, 2 `try` two typed enums and 4 box a second error by hand (**read**, VERDICTS-103 §3). So about 7 of 370 (2%) combine two sources, and typing all of them needs 2 composite enums and about 6 `From` clauses.
- **`src/`:** 0 composite enums; it takes `AnyError` by rule. `map_err(`: 1 in std, 3 in `src/`. `Result(Result(`: 11.
- **What the enum costs:** 7 lines in §4.1's program (of 124) and 7 in §4.2's (of 108), 3 to 5 of them the `Display`. In the three-level chain above, 9 lines of enums and conversions.

**Middle paths, each refused.**

- **`yo fix` writes the enum and its `impl`:** no. It would invent a type name, variant names and `Display` text, and change a signature its callers see. That is VERDICTS-103's "derive that guesses", moved into a tool.
- **A sugar that desugars to a named enum, or a `From` derive:** no. Both generate declarations; REMOVE_MACROS D7 and VERDICTS-103's tests refuse them at a count of 1.

**What would reopen it.** VERDICTS-103 §6's count (30 wrapper-shaped `From` impls, or 10 enums with three or more sources), or more than 15% of CE-E's combining functions still falling to `AnyError` or failing after one repair round (the maintainer sets the number). Then a pattern syntax, and a name that is not "union", are designed first.

**CE-E's declared-enum arm was run on 2026-12-28:** 0 of 60 combining functions bad (the limit is 9), all 80 samples right at the first attempt, no `AnyError`; two strong models with the pack, so a ceiling and not a comparison ([record](../archive/ERROR_ENUM_EVAL.md)).

**For the verifier** the declared enum needed one thing, CE-V1, and has it since v0.2.95: `yo check --report` proves an `ensures` through a `try` that converts by a written `From`, a wrapper or a variant-to-variant `match`, and leaves the false twins unproved (`tests/prove-yir/errors.yo`). In v0.2.90 it was a `subset-error` (`v01`), and only the conversion written in place proved (`v02`). So the enum proves what a union would have, and nothing new is trusted.

### 3.3 The requirements channel: bounds on a context, and provision by value

No new type feature. **The requirement set of a function is the list of service traits that bound its context parameter. Providing is passing a value. Everything resolves by monomorphisation: there is no map, no tag and no lookup.**

This block is valid today (**measured**, `p08`: it checks, runs and prints `115`, and `deadline` proves).

```yo
{ println } :: import("std/fmt");

// A service is a trait; its contract is the service's specification.
Clock :: trait(
  now : (fn(self : &Self, ensures(t >= i64(0))) -> (t : i64))
);
// The service's author also writes its accessor and one blanket impl:
// every context that can lend a Clock is a Clock.
HasClock :: trait(
  K : Type,
  clock : (fn(self : &Self) -> &Self.K),
  where(Self.K <: Clock)
);
impl(
  generic(C : Type),
  where(C <: HasClock),
  C,
  Clock(
    now : (fn(self : &Self, ensures(t >= i64(0))) -> (t : i64))(self.clock().now())
  )
);

Quota :: trait(
  left : (fn(self : &Self, ensures((q >= i32(0)) && (q <= i32(1000)))) -> (q : i32))
);
HasQuota :: trait(
  Q : Type,
  quota : (fn(self : &Self) -> &Self.Q),
  where(Self.Q <: Quota)
);
impl(
  generic(C : Type),
  where(C <: HasQuota),
  C,
  Quota(
    left : (fn(self : &Self, ensures((q >= i32(0)) && (q <= i32(1000)))) -> (q : i32))(self.quota().left())
  )
);

// R = Clock | Quota. One parameter, whatever the number of services.
deadline :: (
  fn(
    generic(C : Type),
    ctx : &C,
    extra : i64,
    where(C <: (Clock, Quota)),
    requires((extra >= i64(0)) && (extra < i64(1000))),
    ensures(d >= i64(0))
  ) -> (d : i64)
)({
  t := ctx.now();
  q := ctx.left();
  cond((t < i64(1000000)) => (t + extra + i64(q)), true => t)
});

// Live services, and the edge: one struct, one accessor impl per service.
Wall :: struct(t : i64);
impl(
  Wall,
  Clock(
    now : (fn(self : &Self, ensures(t >= i64(0))) -> (t : i64))(cond((self.t >= i64(0)) => self.t, true => i64(0)))
  )
);
Fixed5 :: struct(n : i32);
impl(
  Fixed5,
  Quota(
    left : (fn(self : &Self, ensures((q >= i32(0)) && (q <= i32(1000)))) -> (q : i32))(i32(5))
  )
);
App :: struct(clock : Wall, quota : Fixed5);
impl(App, HasClock(K : Wall, clock : (fn(self : &Self) -> &Wall)(&self.clock)));
impl(App, HasQuota(Q : Fixed5, quota : (fn(self : &Self) -> &Fixed5)(&self.quota)));

main :: (fn() -> unit)({
  app := App(clock : Wall(t : i64(100)), quota : Fixed5(n : i32(0)));
  println(`${deadline(&app, i64(10))}`);
});
export(main);
```

| Rule | Statement |
| --- | --- |
| **R1, a service** | A trait. Its operations are its methods and its contract is their `requires` and `ensures` (LEXICAL_HANDLERS D1, D9) |
| **R2, the requirement set** | The bounds of one context type variable: `ctx : &C` with `where(C <: (Db, Log))`. Two functions compose when the caller's bounds entail the callee's, which is the generic contract model's rule for passing a bounded type ("the caller's bounds must entail the callee's"). The union of two requirement sets is the conjunction of two bound lists |
| **R3, a requirement added in a leaf** | E0634 at each function on the path, naming the bound and the `where` to add it to (**measured** `p07`: "this call needs `C <: HasB` … add `C <: HasB` to the `where(...)` of the signature that declares `C`"). Effect infers this step; Yo reports it. A `yo fix` repair for the entailment case is piece CE-4 |
| **R4, provision** | A struct built at the edge and lent. A service the struct lacks is E0602 at the edge call, with the instantiation chain (**measured** `p07`) |
| **R5, no lookup** | A performer is instantiated per context type; a service call is a direct C call. The erased form, for cold paths and for code size, is a `&Dyn(Service)` parameter per service (LEXICAL_HANDLERS §3.1); an operation of an erased service returns a `BoxFuture`, not an `Impl(Future)` (E0632) |
| **R6, a local override** | Another context value. `Effect.provideService(effect, Tag, impl)` over part of a program is a second struct that holds the replacement and lends the rest |
| **R7, a layer** | A function from the services it needs to the service it builds, called in `main`. The order of the calls is the dependency order, a binding is the memoization, and `Drop` in reverse order is the layer's release |
| **R8, concurrency** | Children that share a context hold `&C`, so the operations they call take `self : &Self`. Scoped children may borrow the context (**measured** `e1b`: two `io.spawn_scoped` children over one `&C`). A detached task owns its context (`Rc(App)`) |
| **R9, a stateful service in a contract** | A service whose state a contract speaks about is lent `&mut` and observed through observers (LEXICAL_HANDLERS §7.4). It is then used by one task at a time. A service shared by concurrent children keeps its state behind a door, where no contract reads it. This is today's rule for any shared state, not a new one |

**Three forms, in order of weight.** All three are today's Yo. The design does not ask std for a framework; it asks the docs to show the ladder.

| Form | When | Cost |
| --- | --- | --- |
| One parameter per service: `db : &D, log : &L` | A function with one or two requirements; std | An argument per service at each call |
| A concrete record lent whole: `app : &App` | An application's own code | A field in the record per service; no generics. The catalogue §1.2 |
| A bounded context: `ctx : &C`, `where(C <: (Db, Log))` | Code that must run under two contexts: a library, or a handler that a test runs against doubles | Per service: a trait, an accessor trait and one blanket impl, written once by the service's author. Per context: one accessor impl per service |

**Two smaller facts, measured.**

- A requirement alias is a supertrait with a blanket impl: `Reqs :: trait(where(Self <: (HasA, HasB)));` and `impl(generic(T : Type), where(T <: (HasA, HasB)), T, Reqs());` (`p05b`). A tuple of traits bound to a name is not a value (`p05`: "Cannot store a type value in tuple").
- The accessor form `ctx.clock().now()` is outside the verifier's subset today, and the service-bound form above is inside it (§5.2). That is why the performer's bounds name the services and the accessor sits behind the blanket impl.

### 3.4 Composition: `io.async` with `try` and `io.await`, against `Effect.gen` and `pipe`

```ts
const program = Effect.gen(function* () {
  const user = yield* getUser(id)
  const posts = yield* getPosts(user)
  return posts.length
})
```

```yo ignore
program :: (fn(generic(C : Type), id : UserId, ctx : &C, io : Io, where(C <: Db)) -> Impl(Future(Result(usize, DbError))))(
  io.async({ id, ctx }(io : Io) => {
    user := try(io.await(get_user(id, ctx, io)));
    posts := try(io.await(get_posts(&user, ctx, io)));
    .Ok(posts.len())
  })
);
```

One `yield*` stands for three things, and Yo writes each: `try` (this call may end the body with a failure), `io.await` (another task may run here), and the arguments `ctx` and `io` (what the callee may use).

- **No combined mark is proposed.** `try` is `ERRORS_AS_VALUES.try`. `io.await` is the one place the body's view of shared state can change, which the async model and §5.4 both rest on.
- **No `pipe`.** Methods chain, and a body is a sequence of statements.
- **No "everything is yieldable".** Effect 4 withdrew it (**read**, the catalogue §1.4). An `Option` becomes a `Result` by `ok_or(e)`.

### 3.5 Fibers and interruption

| | Effect | Yo |
| --- | --- | --- |
| Start a child | `Effect.fork` | `io.spawn(f)` (detached), `io.spawn_scoped(f)` (this frame), `scope.spawn(f, io)` (this value; K1) |
| Interrupt | `Fiber.interrupt`: request, then wait for the finalizers | `h.abort()` returns at once; `io.await(h.join(io))` waits and reads `.None` |
| What the interrupted fiber runs | its finalizers, which may suspend | nothing of its body. The abort walk drops its live locals, newest first |
| What its parent receives | `Exit.Interrupt` | `.None` from the join; `TimeoutError.Elapsed` from `timeout` |
| The loser of a race | interrupted | aborted and joined before `select`, `race_first` or `timeout` resolves |

**Interruption and "one kind of exit".** An aborted task does not return. Nobody receives a value from it, so no `ensures` is owed and none is skipped: the rule is about every value a caller receives, and the joiner receives `.None`, which the join's own type describes. An abort is therefore not a second exit. It is the absence of one, like a panic, with two differences that make it safe where a caught panic is not (§5.5 row 3): what was lent to the task is known from its type (§5.3), and its `Drop`s run.

**Interruption and `Drop`.** A `Drop` body is synchronous, so an abort completes without running a scheduler. SK1 (the Silk study's rider on K6) makes that a compile-time fact: a `Drop` body may not reach a blocking await. *Judgment:* SK1 is a prerequisite of telling users "finalizers run on interruption", and it adds no syntax.

**What Yo gives up, stated once.** A cleanup that needs I/O does not run on abort: a closing frame, a rollback sent over the wire. The pattern is the catalogue's: "a resource whose release needs I/O is owned by a task that is not aborted with its user" (a pool), with `close(io)` on the path that can wait and `Drop` as the synchronous fallback.

**The one gap, measured.** Nothing in std owns a number of children known only at run time. In §4.3's program for today's Yo, the parent keeps its children in a value whose `Drop` aborts them, and joins them one at a time. When the parent is interrupted, the child whose handle had been moved into the `join` is detached, not aborted: it ran to its own end and released its connection after the parent had reported the interruption (`e3`: `release 3` prints after `interrupted`). K1 found the same trap on v0.2.82 (**read**). `TaskScope` waits on its children without giving them up, and `map_concurrent` is a loop over it: §3.10.

### 3.6 Scope and `acquireRelease`

`Effect.acquireRelease(acquire, release)` with `Effect.scoped` is a type with `Drop` and a block. It is today's Yo, and §4.3 runs it.

| Effect | Yo |
| --- | --- |
| `acquireRelease(acquire, release)` | a constructor, and `impl(T, Drop(drop : …))` |
| `Effect.scoped(e)` | the block that holds the binding |
| finalizers in reverse order | `Drop` in reverse declaration order (decision 45) |
| acquisition is uninterruptible | a constructor that does not await cannot be interrupted. One that awaits is interrupted before it returns the value, and what it built so far is dropped |
| `addFinalizer(exit => …)` | a guard value: a struct whose `Drop` does the cleanup. A commit-or-rollback guard carries a `committed : bool` its owner sets, because `Drop` is not told how the scope ended |
| `Scope` as a value: `Scope.make`, `Scope.extend`, `Scope.close` | not proposed. A value that owns a run-time number of resources is a collection of them, and dropping it drops each; a scope for tasks is `TaskScope` |

### 3.7 Schedule and retry, Stream, Ref, Queue

- **Schedule and retry.** An iterator of delays, `Backoff` and `retry`: §3.10. **Measured** (`e2`): a 19-line `Backoff` and a 32-line `retry` run.
- **Timeout.** `timeout(f, d, io)` returns `Result(T, TimeoutError)`, so a fallible operand gives `Result(Result(T, E), TimeoutError)` and `try(try(…))` flattens it at the caller, into the caller's declared enum. The nesting keeps the operand's failures apart from the deadline's, which a flattened type would lose (§5.5 row 2).
- **Stream.** The `Stream` trait and its adapters exist. An async `gen` (AG-1, v0.3.1) is the generator form. A `Sink` is a `coro` (FX12).
- **Ref.** A `mut` local, a field of a service lent `&mut`, or `Rc(RefCell(T))` when several holders share it. On one loop thread a section with no `io.await` is atomic, so `Ref.update` needs no protocol.
- **SynchronizedRef.** `std/async/mutex`: an update that awaits holds the lock across the await.
- **Queue.** `Channel(T).new(capacity)`: `send` suspends when full. `PubSub`, dropping and sliding queues: when a program in the tree needs one (the catalogue §5).

### 3.8 Config, Logger, Tracer, Metric

- **Logger.** `std/log` is in the ambient table. Silk's rule for what may be ambient is the one to write down (SK2): an ambient operation observes, returns `unit`, cannot fail and cannot wait.
- **A logger that a test must read** is a service in the context, as in §4.1.
- **Tracer and Metric.** Services in the context. A span is a value derived from the context and passed down, which is rule R6. Fiber-local propagation is rejected (§5.5 row 1).
- **Config.** FX9: a typed read of the environment, with FX8's `Redacted(T)`.

### 3.9 Testing by swapping layers

A test builds another context. No test API is involved.

```yo ignore
// The test's context: in-memory doubles for the same two services.
TestApp :: struct(db : MemDb, log : Capture);
impl(TestApp, HasDb(D : MemDb, db : (fn(self : &Self) -> &MemDb)(&self.db)));
impl(TestApp, HasLog(L : Capture, log : (fn(self : &Self) -> &Capture)(&self.log)));

test("a missing user is a 404", {
  app := TestApp(db : MemDb(only : i32(7)), log : Capture.new());
  r := io.await(handle(i32(8), &app, io));
  assert(r.is_ok_and(resp => (resp.status == i32(404))), "404");
  assert(app.log.lines() == usize(1), "one line logged");
});
```

- **A double is a named type today.** The handler literal `impl(closure)` (LEXICAL_HANDLERS LH-3, v0.3.1 if its eval shows a gain) makes a one-off double an expression.
- **`TestClock`.** The virtual clock is `std/io/sim` (EX-3), and FX3 routes every clock read beside a timer through `io` so that it is complete. The clock is in the `Io`, not in the context: one thing owns time.
- **What the verifier adds that Effect cannot.** A double is proved against the service's contract like any implementation. A double that breaks the interface is refuted at its `impl`, before any test runs (**measured** for a receiver inside today's subset, §5.2; a struct receiver is asserted at run time until gap G3 closes).

### 3.10 CE-1, the std pieces: `TaskScope`, `map_concurrent`, `retry`

**Adopted 2027-01-01 ([`VERDICTS-142`](../verdicts/VERDICTS-142-native-sources-the-main-thread-and-std-gaps.md) §B4). This section owns the design.**
It was spread over K1 ([`KOTLIN_ADOPTION_CANDIDATES`](KOTLIN_ADOPTION_CANDIDATES.md)), FX2 and FX4
([`EFFECT_TS_ADOPTION_CANDIDATES`](EFFECT_TS_ADOPTION_CANDIDATES.md)), which keep the evidence and point here. It adds
no syntax and no compiler change.

**`TaskScope(T)`** owns a number of children known only at run time. It is Kotlin's `coroutineScope` and `supervisorScope`, Effect's
`forkIn(scope)` and `FiberSet`, and tokio's `JoinSet`.

```yo ignore
// std/async, designed, not built.
fetch_all :: (fn(urls : ArrayList(String), io : Io) -> Impl(Future(Result(ArrayList(Page), HttpError))))(
  io.async({ urls }(io : Io) => {
    mut(scope) := TaskScope(Result(Page, HttpError)).new();
    for(urls, url => scope.spawn(fetch(url, io), io));
    // The first `.Err` aborts and joins the rest before this resolves.
    io.await(scope.try_join_all(io))
  })
);
```

| Member | Meaning |
| --- | --- |
| `TaskScope(T).new()` | a move-only, `!Send` value that owns its children |
| `scope.spawn(f, io)` | starts a child with `io.spawn`; the scope keeps the handle |
| `scope.join_next(io)` | waits until any child has ended, lets go of it, and gives its `Option(T)`, `.None` for an aborted one; the outer `.None` when the scope is empty |
| `scope.join_all(io)` | consumes the scope: `ArrayList(Option(T))` in the order of the spawns |
| `scope.try_join_all(io)`, for `T = Result(U, E)` | `Result(ArrayList(U), E)`: the first `.Err` aborts the others and joins them |
| `scope.abort_all()` | aborts every child now; a join after it returns when each has dropped its locals |
| `Drop` | aborts every child still owned |

- **The invariant.** When the scope value is gone, each child has ended or is aborted. An early `return`, a failed `try` and the abort of
  the parent all drop the scope, so an abort goes down the tree with no `Job` tree in the run time.
- **"After each has cleaned up" is the join, not the drop.** An aborted task runs nothing of its body; its live locals are dropped, newest first
  (VERDICTS-83). `join_all`, `try_join_all`, and `abort_all` followed by `join_next` return after that. `Drop` cannot wait: a child whose
  operation is in the kernel lives until the operation retires, which is safe because it owns what it captured (E0909).
- **There is no cancellation token.** D9 of [`USER_DEFINED_IO_EXECUTORS`](USER_DEFINED_IO_EXECUTORS.md) stands: a cancellation that a task can read and
  ignore is a second protocol beside `Drop`. What a token is passed for is done by who holds the scope: a view, a request or a connection keeps a
  `TaskScope(unit)` as a field, and dropping it aborts its work.
- **`join_next` is what K1 lacked.** A scope that lives long would keep the result of every child until the end; and `map_concurrent` needs "wait for any" in
  any case.
- **Two policies are two method names**, with no mode flag (K1's Q3). A dropped `JoinHandle` still detaches (K1's Q2). Children run on this thread; a
  child that borrows is `io.spawn_scoped`'s business, and stays a number known at compile time.

**`map_concurrent(items, limit, f, io)`** keeps at most `limit` children running and returns `ArrayList(Option(T))` in input order;
**`try_map_concurrent`** returns `Result(ArrayList(U), E)`, and the first `.Err` starts no more, aborts and joins. Each is a loop over `spawn` and `join_next`.
The limit belongs to the function and not to the scope: a scope with a limit would queue cold futures of different types and say who starts
them (FX4's Q6; Blood's BL36 asks for the other, and the answer stays). There is no async semaphore, and no "inherit" that reads a limit from the surroundings.

```yo ignore
pages := try(io.await(try_map_concurrent(urls, usize(8), { io }(url : String) => fetch(url, io), io)));
```

**`retry(delays, op, io)`** (`std/async/retry`) awaits `op()`; on an `.Err` it takes the next delay, sleeps and tries again, and when the delays end
it resolves to the last `.Err`. `retry_if(delays, op, keep_going, io)` stops at an error for which `keep_going(&e)` is false. **A policy is an
`Iterator(Item := Duration)`**: `take` is Effect's `recurs`, `chain` is `andThen`, `zip` with `max` is `intersect`. There is no `Schedule` type, no blocking twin and
no cron. The one new type is `Backoff`:

```yo ignore
// 100 ms, 200 ms, 400 ms, ... at most 5 s, each drawn below its nominal value, at most 6 delays (7 attempts).
base := Backoff.exponential(Duration.from_millis(i64(100))).capped(Duration.from_secs(i64(5)));
policy := base.jittered(Rng.new(seed)).take(usize(6));
page := try(io.await(retry(policy, { url, io }() => fetch(url.as_str(), io), io)));

retry :: (
  fn(
    generic(T : Type, E : Type, I : Type),
    delays : I,
    op : Impl(Fn() -> Impl(Future(Result(T, E)))),
    io : Io,
    where(I <: Iterator(Item := Duration))
  ) -> Impl(Future(Result(T, E)))
);
```

A policy of the user's own is a `gen` block. One that reads each failure (the server's own delay of a 429) is a `coro` from the error to the delay, and
its driver, `retry_with`, is built when a caller needs it. An `op` owns what it needs: a borrowed local is E0909.

**Who uses it in the tree:** the fan-out of `src/build-runner.yo`, which spawns all and joins; the fetches of `yo install`; the eight attempts of `_remove_batch_artifact`
in `src/cli.yo`; the retry on a stale connection in `std/http/client.yo`.

**Where and when.** `std/async/index.yo` and `std/async/retry.yo`, about 500 lines with tests; target v0.3.2, and any release before it that has room. Its tests: aborting the
parent stops the children; an early `return`; a failed `try`; the first `.Err`; the order of the results; nesting; an empty scope; a scope of 10,000 children that end
one by one with flat memory; all under ASan. SK1's check (a `Drop` body reaches no blocking await) and CE-D, the manual page, come with it.

## 4. Three programs, three ways

Each program is shown in Effect, in the proposed Yo, and in today's Yo. In all three the failures are declared enums (§3.2); what "proposed" adds is std (§4.2, §4.3). The today's-Yo versions are complete programs that check, compile and run on v0.2.90 (**measured**; the output is quoted). The Effect versions follow the documentation's examples; `Schedule.exponential`, `Schedule.intersect`, `Option.isNone` and `Effect.forEach`'s options are **recalled**, the rest **read** today.

### 4.1 An HTTP handler that needs a database and a logger and fails with typed errors

```ts
import { Context, Data, Effect, Layer, Option } from "effect"

class DbError extends Data.TaggedError("DbError")<{}> {}
class NotFound extends Data.TaggedError("NotFound")<{ readonly id: number }> {}

class Db extends Context.Tag("Db")<
  Db,
  { readonly findUser: (id: number) => Effect.Effect<Option.Option<User>, DbError> }
>() {}
class Log extends Context.Tag("Log")<
  Log,
  { readonly info: (msg: string) => Effect.Effect<void> }
>() {}

//      ┌─── (id: number) => Effect<User, DbError | NotFound, Db | Log>
const getUser = (id: number) =>
  Effect.gen(function* () {
    const db = yield* Db
    const log = yield* Log
    yield* log.info("get_user")
    const found = yield* db.findUser(id)
    if (Option.isNone(found)) return yield* Effect.fail(new NotFound({ id }))
    return found.value
  })

//      ┌─── (id: number) => Effect<Response, DbError, Db | Log>
const handle = (id: number) =>
  getUser(id).pipe(
    Effect.map((user) => ({ status: 200, body: user.name })),
    Effect.catchTag("NotFound", (e) => Effect.succeed({ status: 404, body: `no user ${e.id}` })),
  )

const DbLive = Layer.succeed(Db, { findUser: (id) => lookup(id) })
const LogLive = Layer.succeed(Log, { info: (msg) => Effect.sync(() => console.log(msg)) })

//      ┌─── Effect<Response, DbError, never>
const runnable = Effect.provide(handle(7), Layer.merge(DbLive, LogLive))
```

**Proposed Yo.** The today's-Yo program below, unchanged: both channels are there already. The error channel is this part of it, a declared enum, its conversion and its `Display`, with the narrowing written as a `match`:

```yo ignore
// A fragment of the program below: the E channel is a declared enum (§3.2).
GetUserError :: enum(Db(e : DbError), NotFound(id : i32));
impl(GetUserError, From(DbError)(from : (e -> .Db(e))));

get_user :: (
  fn(generic(C : Type), id : i32, ctx : &C, io : Io, where(C <: (Db, Log))) -> Impl(Future(Result(User, GetUserError)))
)(
  io.async({ id, ctx }(io : Io) => {
    ctx.info("get_user");
    found := try(io.await(ctx.find_user(id, io))); // DbError enters through From
    match(found, .Some(u) => .Ok(u), .None => .Err(.NotFound(id)))
  })
);

// catchTag("NotFound", …): one failure is handled, the other is passed on as a DbError.
handle :: (
  fn(generic(C : Type), id : i32, ctx : &C, io : Io, where(C <: (Db, Log))) -> Impl(Future(Result(Response, DbError)))
)(
  io.async({ id, ctx }(io : Io) => {
    match(
      io.await(get_user(id, ctx, io)),
      .Ok(u) => {
        { name } := u;
        .Ok(Response(status : i32(200), body : name))
      },
      .Err(.NotFound(missing)) => .Ok(Response(status : i32(404), body : `no user ${missing}`)),
      .Err(.Db(e)) => .Err(e)
    )
  })
);
```

What the plan changes for this program is not in its text. CE-2′ made E0935 print such an enum and its `impl` when `get_user` is first written with `DbError` as its error and then gains the second failure. The `try` that converts is provable since v0.2.95 (CE-V1).

**Today's Yo** (`e1_r1`; output `200 ada`, `404 no user 8`, `500 db: connection lost`, each after a `[1] get_user` line):

```yo
{ println, Display, Formatter } :: import("std/fmt");
{ String } :: import("std/string");
{ Error } :: import("std/error");

User :: struct(id : i32, name : String);
Response :: struct(status : i32, body : String);

DbError :: enum(ConnectionLost);
impl(DbError, Display(fmt : ((self, f) -> f.write(&match(self, .ConnectionLost => `db: connection lost`)))), Error());

// A service is a trait. Its accessor and one blanket impl make every context
// that can lend the service a provider of it.
Db :: trait(
  find_user : (fn(self : &Self, id : i32, io : Io) -> Impl(Future(Result(Option(User), DbError))))
);
HasDb :: trait(
  D : Type,
  db : (fn(self : &Self) -> &Self.D),
  where(Self.D <: Db)
);
impl(
  generic(C : Type),
  where(C <: HasDb),
  C,
  Db(
    find_user : (fn(self : &Self, id : i32, io : Io) -> Impl(Future(Result(Option(User), DbError))))(
      self.db().find_user(id, io)
    )
  )
);

Log :: trait(
  info : (fn(self : &Self, msg : &str) -> unit)
);
HasLog :: trait(
  L : Type,
  log : (fn(self : &Self) -> &Self.L),
  where(Self.L <: Log)
);
impl(generic(C : Type), where(C <: HasLog), C, Log(info : (fn(self : &Self, msg : &str) -> unit)(self.log().info(msg))));

// The error set of `get_user`: an enum, its conversion and its Display.
GetUserError :: enum(Db(e : DbError), NotFound(id : i32));
impl(GetUserError, From(DbError)(from : (e -> .Db(e))));
impl(
  GetUserError,
  Display(fmt : ((self, f) -> f.write(&match(self, .Db(e) => `${e}`, .NotFound(id) => `user ${id} not found`)))),
  Error()
);

// Requirements: the bound list. Failures: the Result. Suspension: the future.
get_user :: (
  fn(generic(C : Type), id : i32, ctx : &C, io : Io, where(C <: (Db, Log))) -> Impl(Future(Result(User, GetUserError)))
)(
  io.async({ id, ctx }(io : Io) => {
    ctx.info("get_user");
    found := try(io.await(ctx.find_user(id, io)));
    match(found, .Some(u) => .Ok(u), .None => .Err(.NotFound(id)))
  })
);

// Handling one failure narrows the error type by hand.
handle :: (
  fn(generic(C : Type), id : i32, ctx : &C, io : Io, where(C <: (Db, Log))) -> Impl(Future(Result(Response, DbError)))
)(
  io.async({ id, ctx }(io : Io) => {
    match(
      io.await(get_user(id, ctx, io)),
      .Ok(u) => {
        { name } := u;
        .Ok(Response(status : i32(200), body : name))
      },
      .Err(.NotFound(missing)) => .Ok(Response(status : i32(404), body : `no user ${missing}`)),
      .Err(.Db(e)) => .Err(e)
    )
  })
);

// Live services.
MemDb :: struct(only : i32);
impl(
  MemDb,
  Db(
    find_user : (fn(self : &Self, id : i32, io : Io) -> Impl(Future(Result(Option(User), DbError))))({
      hit := (id == self.only);
      io.async({ id, hit }(io : Io) => {
        cond(
          (id < i32(0)) => .Err(.ConnectionLost),
          hit => .Ok(.Some(User(id : id, name : `ada`))),
          true => .Ok(.None)
        )
      })
    })
  )
);
Stdout :: struct(tag : i32);
impl(
  Stdout,
  Log(
    info : (fn(self : &Self, msg : &str) -> unit)({
      println(`[${self.tag}] ${msg}`);
    })
  )
);

// The edge: one struct, and one accessor impl per service.
App :: struct(db : MemDb, log : Stdout);
impl(App, HasDb(D : MemDb, db : (fn(self : &Self) -> &MemDb)(&self.db)));
impl(App, HasLog(L : Stdout, log : (fn(self : &Self) -> &Stdout)(&self.log)));

main :: (fn(io : Io) -> unit)({
  app := App(db : MemDb(only : i32(7)), log : Stdout(tag : i32(1)));
  ids := [i32(7), i32(8), i32(-1)];
  mut(i) := usize(0);
  while(i < usize(3), {
    match(
      io.await(handle(ids(i), &app, io)),
      .Ok(r) => println(`${r.status} ${r.body}`),
      .Err(e) => println(`500 ${e}`)
    );
    i = (i + usize(1));
  });
});
export(main);
```

**The delta.** The `R` channel is already there: `where(C <: (Db, Log))` is `Db | Log`, and `&app` is `Effect.provide`. What Yo writes and Effect does not: the two accessor traits and blanket impls (21 lines for the two services, written once by their authors), `ctx` and `io` at each call, and the error enum with its two `impl`s (7 lines). The enum stays (§3.2); CE-2′ has the compiler print it.

### 4.2 A retry with a schedule and a timeout

```ts
import { Data, Effect, Schedule } from "effect"

class FetchError extends Data.TaggedError("FetchError")<{ readonly reason: "busy" | "gone" }> {}

declare const fetchValue: Effect.Effect<number, FetchError>

const policy = Schedule.exponential("10 millis").pipe(Schedule.intersect(Schedule.recurs(5)))

//      ┌─── Effect<number, FetchError | TimeoutException, never>
const call = fetchValue.pipe(Effect.retry(policy), Effect.timeout("2 seconds"))
```

**Proposed Yo** (FX2's `Backoff` and `retry` in std). `FetchError`, `fetch` and `main` are as in the today's-Yo program, and so is the declared enum for the two failures.

```yo ignore
// proposed: std's Backoff and retry (FX2). The E channel is a declared enum (§3.2).
CallError :: enum(Fetch(e : FetchError), TimedOut);
impl(CallError, From(FetchError)(from : (e -> .Fetch(e))), From(TimeoutError)(from : (_e -> .TimedOut)));

call :: (fn(calls : Rc(Cell(i32)), budget : Duration, io : Io) -> Impl(Future(Result(i32, CallError))))(
  io.async({ calls, budget }(io : Io) => {
    policy := Backoff.exponential(Duration.from_millis(i64(10))).capped(Duration.from_millis(i64(80))).take(usize(5));
    attempt := retry(policy, { calls, io }() => fetch(Rc.clone(calls), io), io);
    // timeout gives Result(Result(i32, FetchError), TimeoutError): each `try` converts one failure.
    v := try(try(io.await(timeout(attempt, budget, io))));
    .Ok(v)
  })
);
```

**Today's Yo** (`e2`; output `ok 42 after 3 calls`, then `err timed out after 1 calls` under a 5 ms budget):

```yo
{ println, Display, Formatter } :: import("std/fmt");
{ String } :: import("std/string");
{ Error } :: import("std/error");
{ Duration } :: import("std/time/duration");
{ sleep } :: import("std/time/sleep");
{ timeout, TimeoutError } :: import("std/async");
{ Cell } :: import("std/sync/cell");

FetchError :: enum(Busy, Gone);
derive(FetchError, Copy, Clone);
impl(FetchError, Display(fmt : ((self, f) -> f.write(&match(self, .Busy => `busy`, .Gone => `gone`)))), Error());

// One error set over the operation's failure and the deadline.
CallError :: enum(Fetch(e : FetchError), TimedOut);
impl(CallError, From(FetchError)(from : (e -> .Fetch(e))), From(TimeoutError)(from : (_e -> .TimedOut)));
impl(
  CallError,
  Display(fmt : ((self, f) -> f.write(&match(self, .Fetch(e) => `fetch: ${e}`, .TimedOut => `timed out`)))),
  Error()
);

// A schedule is an iterator of delays: doubling, capped, a bounded count.
Backoff :: struct(next_ms : i64, cap_ms : i64, left : usize);
impl(
  Backoff,
  Iterator(
    Item : Duration,
    next : (fn(self : &mut Self) -> Option(Duration))(
      cond(
        (self.left == usize(0)) => .None,
        true => {
          d := self.next_ms;
          self.left = (self.left - usize(1));
          self.next_ms = cond(((d * i64(2)) > self.cap_ms) => self.cap_ms, true => (d * i64(2)));
          .Some(Duration.from_millis(d))
        }
      )
    )
  )
);

// A reusable effect is a closure that makes a fresh future per attempt.
retry :: (
  fn(
    generic(T : Type, E : Type, I : Type, Fut : Type),
    delays : I,
    op : Impl(Fn() -> Fut),
    io : Io,
    where(I <: Iterator(Item := Duration), Fut <: Future(Result(T, E)))
  ) -> Impl(Future(Result(T, E)))
)(
  io.async({ delays, op }(io : Io) => {
    mut(ds) := delays;
    while(true, {
      match(
        io.await(op()),
        .Ok(v) => {
          return(.Ok(v));
        },
        .Err(e) => match(
          ds.next(),
          .Some(d) => {
            io.await(sleep(d, io));
          },
          .None => {
            return(.Err(e));
          }
        )
      );
    });
    __yo_panic("unreachable")
  })
);

// The flaky operation: fails twice, then answers.
fetch :: (fn(calls : Rc(Cell(i32)), io : Io) -> Impl(Future(Result(i32, FetchError))))(
  io.async({ calls }(io : Io) => {
    n := (calls.*.get() + i32(1));
    calls.*.set(n);
    io.await(sleep(Duration.from_millis(i64(1)), io));
    cond((n < i32(3)) => .Err(.Busy), true => .Ok(n * i32(14)))
  })
);

call :: (fn(calls : Rc(Cell(i32)), budget : Duration, io : Io) -> Impl(Future(Result(i32, CallError))))(
  io.async({ calls, budget }(io : Io) => {
    policy := Backoff(next_ms : i64(10), cap_ms : i64(80), left : usize(5));
    attempt := retry(policy, { calls, io }() => fetch(Rc.clone(calls), io), io);
    v := try(try(io.await(timeout(attempt, budget, io))));
    .Ok(v)
  })
);

main :: (fn(io : Io) -> unit)({
  a := Rc.new(Cell(i32).new(i32(0)));
  match(
    io.await(call(Rc.clone(a), Duration.from_millis(i64(2000)), io)),
    .Ok(v) => println(`ok ${v} after ${a.*.get()} calls`),
    .Err(e) => println(`err ${e}`)
  );
  b := Rc.new(Cell(i32).new(i32(0)));
  match(
    io.await(call(Rc.clone(b), Duration.from_millis(i64(5)), io)),
    .Ok(v) => println(`ok ${v}`),
    .Err(e) => println(`err ${e} after ${b.*.get()} calls`)
  );
});
export(main);
```

**The delta.** `Effect.retry(policy)` takes the effect itself, because an `Effect` value can run again. Yo's `retry` takes a closure that makes the attempt, and the closure owns what it needs (`Rc.clone(calls)`): an attempt that borrowed a local could not be captured by the retry's future (E0909, **read** from FX2's probe). The schedule and `retry` are 51 lines that FX2 moves into std. The enum and its two `impl` statements (7 lines) stay: `From(TimeoutError)` here is `_e -> .TimedOut`, a conversion that is not a wrapper, which is one of the cases a union could not have covered (§3.2).

### 4.3 A resource-safe concurrent fan-out with interruption

```ts
import { Effect } from "effect"

const conn = (id: number) =>
  Effect.acquireRelease(
    Effect.sync(() => {
      console.log(`acquire ${id}`)
      return { id }
    }),
    (c) => Effect.sync(() => console.log(`release ${c.id}`)),
  )

const work = (id: number) =>
  Effect.scoped(
    Effect.gen(function* () {
      const c = yield* conn(id)
      yield* Effect.sleep(`${id * 20} millis`)
      return c.id * 10
    }),
  )

//      ┌─── Effect<number, TimeoutException, never>
const fanOut = Effect.forEach([1, 2, 3, 4], work, { concurrency: 2 }).pipe(
  Effect.map((xs) => xs.reduce((a, b) => a + b, 0)),
  Effect.timeout("50 millis"),
)
```

**Proposed Yo** (K1's `TaskScope` under FX4's `map_concurrent`). `Conn`, `open` and `work` are as in the today's-Yo program: the resource is a type with `Drop`.

```yo ignore
// proposed: std's map_concurrent (FX4, over K1's TaskScope).
fan_out :: (fn(ids : ArrayList(i32), io : Io) -> Impl(Future(i32)))(
  io.async({ ids }(io : Io) => {
    // At most 2 children in flight. The scope is a local of this frame, so an
    // abort of this task aborts every child, and each child's Conn is dropped.
    values := io.await(map_concurrent(ids, usize(2), { io }(id : i32) => work(id, io), io));
    mut(sum) := i32(0);
    for(values, v => {
      sum = (sum + v.unwrap_or(i32(0)));
    });
    sum
  })
);

main :: (fn(io : Io) -> unit)({
  match(
    io.await(timeout(fan_out(ids(), io), Duration.from_millis(i64(50)), io)),
    .Ok(v) => println(`sum ${v}`),
    .Err(_) => println(`interrupted`)
  );
});
```

**Today's Yo** (`e3`). It has no bound on the children, because std has none.

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ Duration } :: import("std/time/duration");
{ sleep } :: import("std/time/sleep");
{ timeout } :: import("std/async");

// A resource: acquire is a constructor, release is Drop. Drop runs on every
// path out, the abort of the owning task included.
Conn :: struct(id : i32);
impl(
  Conn,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      println(`release ${self.id}`);
    })
  )
);
open :: (fn(id : i32) -> Conn)({
  println(`acquire ${id}`);
  Conn(id : id)
});

work :: (fn(id : i32, io : Io) -> Impl(Future(i32)))(
  io.async({ id }(io : Io) => {
    c := open(id);
    io.await(sleep(Duration.from_millis(i64(id) * i64(20)), io));
    c.id * i32(10)
  })
);

// Children owned by a value: dropping it aborts the ones still running.
Children :: struct(handles : ArrayList(JoinHandle(i32)));
impl(
  Children,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      mut(i) := usize(0);
      while(i < self.handles.len(), {
        self.handles(i).abort();
        i = (i + usize(1));
      });
    })
  )
);

fan_out :: (fn(n : i32, io : Io) -> Impl(Future(i32)))(
  io.async({ n }(io : Io) => {
    mut(kids) := Children(handles : ArrayList(JoinHandle(i32)).new());
    mut(i) := i32(1);
    while(i <= n, {
      kids.handles.push(io.spawn(work(i, io)));
      i = (i + i32(1));
    });
    // Join in order. An abort of this task while it waits drops `kids`.
    mut(sum) := i32(0);
    while(kids.handles.len() > usize(0), {
      h := kids.handles.remove(usize(0));
      match(
        io.await(h.join(io)),
        .Some(v) => {
          sum = (sum + v);
        },
        .None => ()
      );
    });
    sum
  })
);

main :: (fn(io : Io) -> unit)({
  match(
    io.await(timeout(fan_out(i32(3), io), Duration.from_millis(i64(500)), io)),
    .Ok(v) => println(`sum ${v}`),
    .Err(_) => println(`interrupted`)
  );
  match(
    io.await(timeout(fan_out(i32(4), io), Duration.from_millis(i64(50)), io)),
    .Ok(v) => println(`sum ${v}`),
    .Err(_) => println(`interrupted`)
  );
  io.await(sleep(Duration.from_millis(i64(150)), io));
  println(`end`);
});
export(main);
```

**Measured output of the second call** (four children of 20, 40, 60 and 80 ms under a 50 ms deadline):

```text
acquire 1
acquire 2
acquire 3
acquire 4
release 1
release 2
release 4
interrupted
release 3
end
```

**The delta.** Resource safety is the same: every `Conn` is released, on completion and on abort, by `Drop`. Structured interruption is not: child 4 is aborted with its parent, and child 3, whose handle the parent had moved into its `join`, is detached and runs to its end (§3.5). The program carries a hand-written owner for its children and is still wrong in that one case. `TaskScope` is the missing piece, and it is a std type, not a language feature.

## 5. Verification preserved

### 5.1 The floor

Three statements, and each adopted piece is held to all three.

1. **No new exit, no new havoc.** A function still leaves only through its own `return`. A call still changes only its `&mut` arguments. Nothing proposed adds a way for a value to reach a caller, or for a place to change, that a signature does not show.
2. **A sound encoding for every construct.** Each new construct has an encoding in the verifier's terms, stated below. Where the released verifier cannot yet walk a construct, the outcome is the existing one (`subset-error` with the run-time assert kept, `outside-subset` for an uncontracted body), never an unsound `ok`. PROVED_BY_DEFAULT PD1 asks the same of every construct: "a sound weak encoding (its result unconstrained), never a refusal".
3. **No proved function changes outcome.** A PR of this plan leaves `scripts/verify-fixtures.py`, the `tests/spec` fixtures and the spec baseline as they were, and CE-0's fixtures are added to them.

Statement 3 holds by construction for the library class: a program in that style is a program today, and its outcome is whatever the verifier gives it today, which §5.2 measures. It has to be checked for the verifier pieces, which change outcomes on purpose (from `subset-error` to `ok` or `refuted`). No piece adds a type or a construct.

### 5.2 What the verifier does today with each piece (measured)

All on v0.2.90 with Z3 5.1.0, in the default `verify+` mode. `ok n` is "n obligations proved".

| Piece | Probe | Result |
| --- | --- | --- |
| **E as a closed sum, the widening written as a constructor.** `run` calls two contracted functions with different error types and returns `.Err(.Parse(e))` or `.Err(.Net(e))` from the failing arm; its `ensures` has one case per member | `v02` | `ok 4`: each exit owes the clause. This is the declared enum with the conversion written in place; through a written `From` it waits for CE-V1 (two rows down) |
| **Narrowing.** A function matches the composite error, recovers from one member and returns the other in a smaller type, with an `ensures` | `v02` | `ok 1` |
| **A wrong recovery** over the composite error (`.Err(_) => i32(999)` against `ensures(r <= i32(101))`) | `v01` | REFUTED, counter-example `Err(Parse(Empty))`; the right recovery `ok 1` |
| **`try` with no conversion** (the callee's error type is the caller's) | `v02` | `ok 3` |
| **`try` through a user `From` impl** | `v01` | `subset-error`: "call to a callee without contracts … `__yo_try_from(__yo_try_e_0)`". A gap of v0.2.90's verifier (§5.6, G1), closed in v0.2.95 |
| **R as a bounded context.** A generic performer bounded by two services calls a contracted member of each | `v05`, `p08` | `ok 1`, proved once, abstractly, from the two interface contracts |
| **A wrong performer** (`ensures(d > i64(0))` over a `now` that promises `t >= i64(0)`) | `v04` | REFUTED, counter-example `0` |
| **A provider** proved against the interface; **a wrong provider** | `v05` | `ok`, with its `impl-variance` task `ok`; the wrong one REFUTED (`self = 0x80000000`) |
| **The edge.** A caller closes the requirement with a concrete context and proves its own `ensures` through the performer's contract; with an argument outside the performer's `requires` | `v05` | `ok 2`; the bad edge REFUTED at `requires#0` |
| **A service reached through an accessor**, `ctx.clock().now()` | `v08` | `subset-error`: "call to an uncontracted, untyped callee". The service as its own parameter proves (`ok 1`). Hence §3.3's shape |
| **A bound's member that returns a `Result`**, called in a generic body | `v06b` | `subset-error`: "field/method access (outside the V3 core subset)". A member that returns an `i32` proves. A gap (§5.6, G2) |
| **A provider whose receiver is a struct** | `v04`, `p08` | `subset-error`: "parameter outside the integer/bool/array subset". The manual lists structs as in progress. The inherited contract is asserted at run time (LH-0b) |
| **The frame of a stateful service.** A caller lends a counter `&mut` to one call, makes another call that is not handed it, and proves the counter's value | `v09` | `ok 3`. When the second call is handed the counter and promises less, REFUTED |
| **The retry loop** over a concrete contracted operation, with an early `return` on success | `v07` | `ok 6`: the invariant, the variant and every exit. A wrong recovery over it REFUTED |
| **A function with an `Io` parameter** | `v03` | Outside the subset: "parameter outside the integer/bool/array subset". `n/a` without a contract, `subset-error` with one |

**What this says.** The sync part of an effect program (the contracts of services, the performers, the recoveries, the schedule arithmetic, the loop) is inside the subset today, in the proposed style. The async shell is outside it today, in any style: no design choice here moves a function out. Std is 95.3% outside the subset by PROVED_BY_DEFAULT's census (**read**), so the bottom line protects two things: what proves today, and the path by which the rest becomes provable.

### 5.3 How E, R and interruption are encoded

The encodings are the design (*Judgment*), except where a probe is named.

| Piece | What the verifier sees | Obligations |
| --- | --- | --- |
| **The error enum** | An SMT datatype with one constructor per variant, as today. A written `From` is a function the walk enters (CE-V1, in v0.2.95): its body is a constructor application (combining) or a `match` whose arms are constructor applications (widening). Narrowing is a `match`, which the walk models today (`v02`). Nothing new is trusted | `try` is `match(e, .Ok(v) => v, .Err(x) => return(.Err(E.from(x))))`: the early `return` owes the `ensures` (`ERRORS_AS_VALUES.ensures-every-return`). Until CE-V1 `E.from(x)` is an opaque call and the function is a `subset-error` (`v01`) |
| **The context** | An opaque value of an uninterpreted sort, passed through. A call of a bound's contracted member is that member's contract (GCM-4). The blanket impl of §3.3 is one more implementation, proved once against the interface | The performer: the member's `requires` at each call. Each provider and each blanket impl: the interface's contract, plus its variance task. The edge: the performer's `requires` |
| **A service's state** | Lent `&mut`, read through observers; the call rebinds the receiver (LH-2). Under D18 a call that is not handed the service does not change it (`v09`) | The observer's body at each `impl` (E0637 for an impure one) |
| **A lazy effect** | See §5.4 | |
| **Interruption** | A join's result is `Option(T)`. On `.Some(r)` the task's completion clause holds of `r`. On `.None` nothing is known of a result, because there is none. A place lent `&mut` to the task is in the frame of the join in both cases: on `.Some` the clause may relate it to its old value, on `.None` it is unconstrained (the task wrote some prefix of its writes). A place lent `&` is unchanged | None on the aborted task. The parent's proof after an abort uses only its own state and the unconstrained `&mut` places |
| **`Drop` on abort** | The drops the abort walk runs are the ones the body's scopes would run, in the same order. A `Drop` body is a function with its own task. It can write only what its value owns or borrowed, and a borrowed place is frozen while the value lives (E0910, E0911) | SK1: a `Drop` body reaches no blocking await |

### 5.4 Proving an effect body: a future's `completes` clause

This is the verifier work the design depends on to be *proved* and not only *checked*. It is not new debt: PROVED_BY_DEFAULT PD1 already lists "suspended bodies" among the families the subset must grow to cover, and COROUTINES CV-1b built the same thing for `coro`. *Judgment* throughout: nothing here was run, because the released verifier stops at the `Io` parameter.

```yo ignore
// proposed (CE-V3): a future's contract is CV-1's `completes`, with no resume argument.
quota :: (
  fn(
    id : i32,
    io : Io,
    requires(id >= i32(0)),
    ensures(completes(f, r => match(&r, .Ok(q) => (q.* <= i32(1000)), .Err(_) => true)))
  ) -> (f : Impl(Future(Result(i32, DbError))))
)(
  io.async({ id }(io : Io) => {
    row := try(io.await(read_row(id, io)));
    .Ok(clamp(row.left))
  })
);
```

| Rule | Statement | Why it is sound |
| --- | --- | --- |
| **EV-1, `Io`** | An `Io` is an opaque `Copy` value: passed on, never read | The body can only hand it to `io.await`, `io.spawn` and callees |
| **EV-2, the clause** | `completes(f, r => P)` in the `ensures` of the function that returns the future. The `requires` is checked at the call that builds the future | Arguments are evaluated at the call and moved into the frame. A by-value capture is the frame's own. A borrowed capture is frozen until the future's last use (origins, E0910), so a fact about it at the call holds when the body starts |
| **EV-3, the body** | The body owes `P` at each `return`, at a failed `try`, and at its end. It assumes the `requires` at its start | These are the body's only ways to hand a value to its awaiter, as for a `coro` (COROUTINES §0) |
| **EV-4, the consumer** | `r := io.await(f)` gives `P(r)`. `io.spawn(f)` and a later join give `.Some(r) ⇒ P(r)`. `timeout(f, d, io)` gives `.Ok(r) ⇒ P(r)` by its own contract | One await, one completion: a future is move-only and consumed |
| **EV-5, the frame of an await** | At `io.await(f)`, the awaiting body's locals and the places it borrows are unchanged, except the places lent `&mut` to `f`. State behind a door (`RefCell`, a `mut` global) is outside the subset, as it is at a call | Another task cannot name a local of this frame: a future that borrows a local cannot be spawned detached (E0909), and a scoped child's `&mut` lend freezes the place for its parent until the join (E0910). The loop is one thread. This is D18 with "call" read as "await" |
| **EV-6, a closure-typed effect** | A closure carries no clauses (LEXICAL_HANDLERS Q6), so `retry`'s `op` is opaque: `retry`'s result is unconstrained beyond its type. A contracted attempt is a one-method trait, and a `retry` generic over it relates its result to the member's contract | The `Fn` traits have no contract slot |

**What is open** (the study, CE-V3a, answers these before a PR exists): the encoding of a generic combinator's "the `.Ok` value is the operand's completion value" when `==` on a type parameter is outside the subset (D18's amendment); `select` over two `&mut` operands; whether a `completes` clause may read a `&mut` capture's final value. Confidence 70% that EV-1 to EV-5 stand as written.

### 5.5 Rejected: breaks verification

Each row is an Effect feature, the reason it cannot meet §5.1, and the program that shows it. The programs use syntax that does not exist; none is proposed.

| # | Effect feature | What it breaks | Why |
| --- | --- | --- | --- |
| 1 | **A service found by its tag** (`yield* Tag`, `Effect.provide` resolved by type, `FiberRef`, fiber-local context) | The frame rule (D18) | A call changes a service's state and no argument says so. To stay sound the verifier must havoc every service at every call, or every function must carry a row that says which services it may touch, which is a `modifies` clause on every signature (the question D18 closed) |
| 2 | **A union over a type variable** (`Effect<A, E \| TimeoutException, R>` in a generic combinator; moot in Yo, which has no union type) | The generic contract model: a generic body is proved once | The proof treats `E` as a sort disjoint from `TimeoutError`. An instance with `E := TimeoutError` collapses the union, and a clause that tests the member is false there |
| 3 | **A caught defect** (`catchAllDefect`, `sandbox`, `Cause.Die` seen by a supervisor) | "A path that panics owes nothing" | The caller continues after a function that stopped at a point nobody names, with its `&mut` arguments half-written and its `ensures` assumed. Seven false proofs came from this rule applied where nothing stops the program (**read**: SPEC_AND_PROOF §2.1, as cited by VERDICTS-96 §2.2) |
| 4 | **An effectful finalizer on interruption; `uninterruptible`; `onInterrupt`** | The contract of `abort`, and with it `timeout`, `select`, `race_first` and the scoped join | "After the join, the task runs no more code and holds no borrow" becomes a property of the operand's body, not of the combinator's signature. `timeout`'s doc today says "no borrow outlives the call"; with an operand that may refuse or delay interruption that is either false or `timeout` no longer bounds time |
| 5 | **Suspension without a mark** (one colour: any call may suspend) | EV-5, and the reader's model of a task | The body's view of shared state can change at any call. Silk had to forbid every `run` inside its shared-state callback for this reason (OWN0016, **read**) |
| 6 | **A reusable effect value with a contract** (an `Effect` run twice) | What a `requires` and an `ensures` are about | The `requires` would hold when the description is built and the `ensures` would describe each later run, with a frame condition for what the description captured (the Silk study's note 1). Yo's future runs once; a reusable effect is a closure, and a closure has no clauses (EV-6) |

**Row 1, the program.**

```yo ignore
// rejected: `use(Counter)` finds the service by its type.
audit :: (fn(n : i32, ensures(r > n)) -> (r : i32))({
  use(Counter).bump(); // no parameter says this function writes the counter
  n + i32(1)
});

caller :: (fn(c : &mut Counter, requires(c.count() == i64(0)), ensures(c.count() == i64(1))) -> unit)({
  c.bump();
  _k := audit(i32(1)); // under D18 this call changes nothing the caller holds
});
```

With the counter passed as an argument, this `caller` proves and is true (**measured**, `v09`, where the counter is a `&mut i64`: `ok 3`). With the lookup it proves and is false.

**Row 2, the program.**

```yo ignore
// rejected, and not expressible: Yo has no union type (§3.2). Shown for the record.
with_deadline :: (
  fn(
    generic(T : Type, E : Type),
    f : Impl(Future(Result(T, E))),
    d : Duration,
    io : Io,
    ensures(completes(out, r => match(&r, .Err((t : TimeoutError)) => elapsed(d), _ => true)))
  ) -> (out : Impl(Future(Result(T, E | TimeoutError))))
);

// E := TimeoutError: an inner deadline of 1 s under an outer one of 10 s. The
// union is TimeoutError alone, the inner failure matches the pattern, and the
// clause says that 10 s elapsed.
slow := with_deadline(with_deadline(op, one_second, io), ten_seconds, io);
```

A sound version needs a "lacks" constraint on `E` (OCaml's row presence, Silk's `Without`), which is a second generics system. Yo has no union type former (§3.2), and the nested `Result(Result(T, E), TimeoutError)` that `timeout` returns today keeps the two deadlines apart.

**Row 3, the program.**

```yo ignore
// rejected: `catch_defect` returns after its body panicked.
transfer :: (fn(a : &mut i64, b : &mut i64, n : i64, ensures((a.* + b.*) == (old(a.*) + old(b.*)))) -> unit)({
  a.* = (a.* - n);
  audit_log(n); // panics for some n
  b.* = (b.* + n);
});

settle :: (fn(a : &mut i64, b : &mut i64, n : i64, ensures((a.* + b.*) == (old(a.*) + old(b.*)))) -> unit)({
  _r := catch_defect(() => transfer(a, b, n)); // the sum is wrong here, and `settle` proves
});
```

**Row 4, the program.**

```yo ignore
// rejected: `uninterruptible` shields a region from an abort.
drain :: (fn(buf : &mut ArrayList(u8), io : Io) -> Impl(Future(unit)))(
  io.async({ buf }(io : Io) => {
    uninterruptible(io, { buf }(io : Io) => {
      io.await(flush_all(buf, io)); // may take minutes
    });
  })
);

caller :: (fn(io : Io) -> Impl(Future(usize)))(
  io.async((io : Io) => {
    mut(buf) := ArrayList(u8).new();
    _r := io.await(timeout(drain(&mut buf, io), Duration.from_millis(i64(50)), io));
    buf.push(u8(0)); // `timeout` resolved, so `buf` is this body's again
    buf.len()
  })
);
```

`timeout` promises that its operand has stopped when it resolves. With the shield, either `timeout` waits for minutes, or `drain` still holds `&mut buf` while `caller` pushes. Neither can be read off `timeout`'s signature.

**Row 5, the program.**

```yo ignore
// rejected: a call that may suspend without an `io.await`.
withdraw :: (fn(account : &Rc(Cell(i64)), n : i64) -> unit)({
  balance := account.*.get();
  audit(n); // one colour: this call may park, and another task may withdraw meanwhile
  account.*.set(balance - n); // a lost update, with no await in sight
});
```

With marked suspension the statements between two `io.await`s run without interleaving, and EV-5 is stated at the mark.

**Row 6, the program.**

```yo ignore
// rejected: a reusable effect value with a clause.
step :: (
  fn(c : &mut i64, requires(c.* < i64(10)), ensures(completes(e, _r => (c.* == (old(c.*) + i64(1)))))) -> (e : Effect(unit))
);

e := step(&mut n); // the `requires` holds here: n is 9
run(&e); // n is 10
run(&e); // run again: the `requires` is false now, and `old` names a value from two runs ago
```

**Not in this table.** Inference of `E` and `R` across function boundaries is not unsound: types are computed before any proof. It is rejected in §7 for what it does to signatures, and it has one verification cost worth naming: a clause that lists a result's cases would be checked against a set that a callee's body decides. A union type former is not in the table either: closed, it does not break verification. It is declined in §3.2 as a second sum type.

### 5.6 Gaps in the released verifier that the design needs closed

Existing gaps, found by these probes. None is introduced by the design; each makes a correct program in the proposed style a `subset-error` (sound: the run-time assert stays).

| | Gap | Probe | Filed |
| --- | --- | --- | --- |
| **G1** | A `try` that converts the error through a `From` impl was outside the subset. **Closed** in v0.2.95 (CE-V1; the note below) | `v01` | `issues/fixed/2026-12-18-a-try-that-converts-through-from-is-outside-the-verifier-subset.md` |
| **G2** | In a generic body, a bound's contracted member that returns a `Result` is outside the subset; with a loop around it the report blames "a compiler defect" | `v06`, `v06b` | `issues/2026-12-18-a-bound-member-that-returns-a-result-is-outside-the-verifier-subset.md` |
| **G3** | A struct receiver and a struct construction are outside the subset | `v04`, `p08` | Not filed: the manual lists structs as in progress, and PD1 owns the family |
| **G4** | A contract-free `&Self` member that returns a projection (`-> &Self.K`) is an uncontracted callee | `v08`, `p08` | Not filed: it is a design question for LH-6 (is a projection accessor an observer), named in §9, Q5 |

**G1 is closed (2026-12-28).** The prover of the builds reads the compiler's IR since v0.2.95 (PROOF_KERNEL KY, #2784, and KR,
#2797). There the conversion is a call of the `From` the `impl` lists, and a small callee is entered. `tests/prove-yir/errors.yo`
has CE-V1's shapes, right ones that are proved and seven false twins that are not: combining, widening, narrowing, a recovery, and an
error whose payload owns memory. What limits a proof there is not the `From`:

- A callee of more than 150 lowered statements is not entered, and its `ensures` is not used either, until PROOF_KERNEL's Y2.
- An equality through two calls is not found
  (`issues/2026-12-28-check-report-does-not-prove-an-equality-that-goes-through-two-calls.md`).
- A body that suspends is not lowered yet (CE-V3).

## 6. Compilation to C11

**Where an effect value lives.** Nowhere of its own. A cold future is a value in the frame that builds it; awaited from an `io.async` body, its frame is a field of the parent's frame (AFA-3a, AFA-7, **read**). A spawned one is a task block. A context is a struct in `main`'s frame and a pointer in every callee. An error is an enum value in place.

**Measured** (`c_direct`, `c_result`, `c_effect`, `c_ctx`; 1,000,000 iterations of an add inside one `io.async` body; clang, callgrind instruction counts for the whole run, valgrind heap totals):

| Form of the callee | `-O2` instructions | `-O0` instructions | Heap allocations | Emitted C |
| --- | --- | --- | --- | --- |
| a plain function | 2,158,788 | 99,537,069 | 4 in the whole run | 486,534 bytes |
| a function returning `Result`, read with `try` | 2,158,788 | 153,537,089 | 4 | 488,414 |
| a cold future of a `Result` with no await inside, read with `try(io.await(…))` | 2,158,873 | 289,537,286 | 4 | 503,906 |
| the same through a bounded context (`ctx : &C`, one service call) | 2,158,840 | 328,537,300 | 4 | 504,681 |

- **At `-O2` an effect that does not suspend costs nothing**: 85 instructions over the whole run, not per call. The child's state machine is inlined into the parent's and the `Result` is removed.
- **At `-O0`** it costs about 190 instructions per call over a plain call, and the context about 40 more.
- **No form allocates per call.** The four allocations are the program's start-up.
- **Against AFA.** The design adds no cell and no box: it uses futures as AFA built them. What allocates is what allocates today: a `TaskScope` child is one task block in the scope's allocator (K1), and a `BoxFuture` where an await graph is recursive (E0936).
- **Code size.** A performer is instantiated once per context type, so an application with a live and a test context has two copies of each generic handler. The erased form (`&Dyn(Service)`) is one copy and one indirect call per operation. A widening `From` is a `match`, a switch.

**The colour question** (GENERATORS §12). Effect has one colour because everything is an `Effect`, sync code included. This design keeps Yo's two (a function, and a function that returns a future) and adds none: there is no `effect fn`, where Silk made 683 of its 2,172 documented functions a second kind (**read**). §12's counts are where the Silk study measured them on v0.2.89 (**read**): T_sa 7 of 36, T_f 0, T_m 2, and the trigger has not fired. Two things to watch, both in CE-E's report: a service trait written async "to be safe" forces every performer to be a future, and a `retry` for blocking code would be a twin (FX2 declines it).

## 7. Conflicts with adopted rulings

"Keeps" means the design is built so that the ruling stands. The last column is the recommendation. The design amends no row. The last row of the table is the one piece of the first draft that was declined.

| Ruling | What Effect does | This design | Cost of reversing the ruling | Recommendation |
| --- | --- | --- | --- | --- |
| `ERRORS_AS_VALUES.no-handlers`, VERDICTS-96: one kind of exit | Nothing that needs a second exit: a failure short-circuits, an interruption ends a fiber | **Keeps.** `try` is a `return`; an abort hands no value to anyone (§3.5) | The exception half: about 2,600 lines and the F8 class of false proofs (**read**, VERDICTS-96 §2) | Do not reverse |
| `ERRORS_AS_VALUES.try`: every propagation is marked | `yield*` propagates without a mark | **Keeps.** A failure enters the function's error enum at `try`, through a written `From` | A failing call and one that cannot fail read the same (the Silk study, E2) | Do not reverse |
| `ERRORS_AS_VALUES.future-no-row` | `R` is the third parameter of every effect type | **Keeps.** `R` is a bound on the function that builds the future | Bucket B: about 2,100 lines, and three designs lost to the bundle seam (**read**, VERDICTS-94 §5) | Do not reverse |
| `ERRORS_AS_VALUES.panic-ends-the-process` | A defect ends one fiber; a supervisor sees `Die` | **Keeps.** | Unwinding, and §5.5 row 3 | Do not reverse. A server is supervised from outside (the catalogue's Q8) |
| `ERRORS_AS_VALUES.error-types`: a real error enum, `AnyError` where no one enum covers | `E` is a union | **Keeps** (decided 2026-12-18). A combining function declares its enum | A second sum type (§3.2). By the ruling's count 26 std signatures return `AnyError`, about 7 of 370 fallible ones combine two sources | Do not reverse |
| VERDICTS-103: no `From` derive; the conversions are one written `impl` | The union is automatic | **Keeps** (decided 2026-12-18). CE-2′ extends what E0935 prints: the enum as well as its `impl`, when the destination is a leaf enum | A compiler-provided `From`, which VERDICTS-103 refused | Do not reverse. `yo fix` does not write the enum either (§3.2) |
| LEXICAL_HANDLERS D4, D13: a handler is passed; no rows, no implicit capability parameters, no lookup | A service is found by tag; `R` is a row with inference | **Keeps.** The context is an explicit argument and the requirement set is "an ordinary bound, `where(H <: Tr)`", the form §9 of that plan keeps | §5.5 row 1 | Do not reverse |
| LEXICAL_HANDLERS M1, GENERATORS §0: only a suspendable body suspends | Everything is in `Effect.gen` | **Keeps.** | §5.5 row 5; the coordinator's audit of 2026-12-18 sizes it at 20 to 30 lane-weeks | Do not reverse; §12's trigger stands |
| LEXICAL_HANDLERS M6: never "algebraic effects" | Effect calls its values "effects" | **Keeps.** The docs page is about composing capabilities; the word "effect" stays for `yo effects` | None | §9, Q10 |
| USER_DEFINED_IO_EXECUTORS D9: abort is the cancellation | Interruption waits for finalizers that may suspend | **Keeps.** | §5.5 row 4, and a second cancellation protocol | Do not reverse |
| "Every function writes its full signature" (`yo-syntax`); DEFAULT_ON_VERIFICATION D11a: a written spec for every function | `E` and `R` are inferred | **Keeps.** Written, with the compiler printing the edit | A signature that changes when a callee's body does; `yo effects` and a model's reading of a file need the whole program; a recursive function needs a fixpoint (Zig's inferred error sets have this, **recalled**) | Do not reverse. Measure the cost of writing in CE-E |
| The generic contract model | Row polymorphism over `E` and `R` | **Keeps.** No rows and no union; requirement polymorphism is ordinary bounds | A second generics system: Silk's row parameters, `Without`, `provides … from`, and five inference diagnostics of their own (**read**) | Do not add rows |
| EFFECT_TS_ADOPTION_CANDIDATES §5 (a research doc, not a decision): rejects "an inferred error union, and narrowing by `catchTag`" and "the `R` channel" | — | **Confirms the first** (decided 2026-12-18: the declared enum stays) and **revises the second**, if adopted: the `R` channel is bounds on a context, with no `Context`, `Tag` or `Layer` | — | The catalogue's reasons stand for what it rejected (inference, anonymous sum types, the runtime map) |
| **Declined: a union type former** `A \| B` (this document's first draft, CE-2 with CE-3 and CE-5) | `E` is a union | **Not proposed.** Decided by the maintainer on 2026-12-18 (§3.2) | Of adopting it: 3 to 5 lane-weeks, a second sum type, a new pattern syntax, and a datatype former with re-tag functions in the verifier | Stay with the declared enum. Reopen on §3.2's count only |

## 8. Phased plan

Sizes are *Judgment*, in lane-weeks. Lanes are those of `plans/README.md`. No piece here has language surface. Nothing here is on the roadmap.

| Piece | Content | Size, lane | Slot | Depends on | Gate |
| --- | --- | --- | --- | --- | --- |
| **CE-0** | **The verification eval, first.** §4's three programs in the proposed style, as fixtures: the sync cores with contracts (the service interfaces, the performers, the recoveries, the schedule, the retry core), each with seeded wrong variants. The failures are declared enums with written `From` impls (§3.2). Records, per function, `ok`, `refuted` or the named subset class | 1, E | any time; no surface | — | Every right function is `ok` or in a named sound class; every wrong variant is refuted or fails its run-time assert; no existing fixture changes outcome. **No later piece starts before this report exists** |
| **CE-V1** | **Done in v0.2.95** by PROOF_KERNEL's KY and KR, found 2026-12-28 (§5.6). It was a hard prerequisite. G1: a `try` through a written `From` is walked when the `From`'s body is a constructor application or a `match` of them. With it the declared enum proves what a union would have | 0.5–1, E | with CE-0 | — | `v01`'s `run` is `ok`; `u02`'s `page`, with contracts, is `ok` through its widening `From`; a wrong recovery over each is refuted |
| **CE-V2** | G2: a bound's member with an enum result in a generic body; the misleading "compiler defect" report | 0.5–1, E | with CE-0 | GCM-4 | `v06`'s `retry_sync` is `ok`; its wrong twin is refuted |
| **CE-V3a** | The study for §5.4: EV-1 to EV-6 written as rules with a probe corpus on a verifier branch; the three open points answered | 1, E (a Fable study) | after S6c | CV-1b as built | A written ruling; a row for each rule |
| **CE-V3b** | `Io` as an opaque value; `completes` on a future; the await frame | 2–3, E | 0.3.x, inside PD1's "suspended bodies" | CE-V3a | CE-0's programs with their async shells `ok` |
| **CE-1** | std: `TaskScope`, `map_concurrent`, `retry` and `Backoff`, as §3.10 has them (adopted 2027-01-01, VERDICTS-142). SK1's check that a `Drop` body reaches no blocking await | 2–3, F and A | 0.3.2 | AFA-9 done | §4.3's proposed program runs under ASan and prints no line after `interrupted`; §3.10's tests |
| **CE-D** | One manual page in both languages, "Composing capabilities": the three forms of §3.3, the fiber table, the scope table, and §4's programs as examples CI compiles | 1, D | with CE-1 | — | `scripts/check-docs.py` |
| **CE-E** | The authorship eval, on LH-E's harness. Five tasks (§4's three, a two-service library function reused under a test context, a handler that narrows two failures). Two arms: one parameter per service, and a bounded context; both with declared enums. Three model sizes, ten samples per cell. Reported: first-attempt pass, repair rounds, lines, **the share of functions `ok` under `yo verify`**, the count of functions that are futures only because a callee is, how often a combining function falls to `AnyError` or to a `map_err` chain, and the repair rounds after an E0935 | 1, D | after CE-2′ and CE-1 | CE-2′ | The maintainer sets the thresholds before the run. The run also reads §3.2's reopening number |
| **CE-2′** | **Landed in v0.2.97.** The diagnostics piece, with no new concept (§3.2). E0935 prints the composite skeleton, the enum and its one `impl`, when the destination is a leaf enum. `A \| B` on two types gets a coded diagnostic with the same repair. `docs/*/ERROR_HANDLING.md` in both languages and the pack gain the widening and narrowing patterns | 0.5–1, A and D | no surface | — | A cli-case for each message (the `A \| B` case is the future check of the decision row); `u01` prints the skeleton; `scripts/check-docs.py` |
| **CE-4** | The `R`-channel repair: `yo fix` writes the bound E0634 names when a callee's bound is not entailed. It has nothing to do with errors | 0.5, D | any time | — | `p07` repaired in one pass per function |

**Order.** CE-0 with CE-V2 (CE-V1 and CE-2′ are done); then CE-1 and CE-D (no surface, usable at once); then CE-E. CE-V3 runs beside them on lane E's own schedule; it is PD1's work with or without this plan.

**Dropped with the union** (decided 2026-12-18): CE-2 (union types), CE-3 (the projection `ErrorOf(f)`) and CE-5 (unions over type variables).

**Decision rows.** One is decided and is in `plans/DECISIONS.tsv`: `COMPOSABLE_EFFECTS.error-channel-is-a-declared-enum` (§3.2), checked by E0935, E0607, E0642, `tests/try.test.yo` and the two cli-cases of CE-2′. The four below are proposed, for the maintainer to adopt with the rest of the design, and are not in the registry:

| Id | Rule | Check |
| --- | --- | --- |
| `COMPOSABLE_EFFECTS.verification-floor` | No piece lands unless §5.1 holds for it: no new exit or havoc, a sound encoding, no proved function changes outcome | CE-0's fixtures in `tests/spec` |
| `COMPOSABLE_EFFECTS.effect-is-a-future` | An effect is a cold future of a `Result`; there is no `Effect` type former and no requirements parameter on a type | none: a std convention, with `ERRORS_AS_VALUES.future-no-row` enforcing the second half |
| `COMPOSABLE_EFFECTS.requirements-are-bounds` | A requirement set is the trait bounds of one explicit context parameter; a service is passed, never found | a cli-case: a lookup spelling is an unbound name |
| `COMPOSABLE_EFFECTS.interruption-is-abort` | An interrupted task runs no code of its body; cleanup is `Drop`, which cannot wait | SK1's check; the abort corpus |

## 9. Open questions for the maintainer

| | Question | Recommendation |
| --- | --- | --- |
| **Q1** | Is "computed, checked and written once per function" an acceptable meaning of "inferred and unioned with no manual plumbing"? | Yes. It is the only meaning that keeps §5.1 and the signature rule, and Silk, built by people who knew Effect, made the same choice (rows are declared). For a language whose code is written by models, a missing conversion or a missing bound is one repair round with the edit printed; CE-E measures that |
| **Q2** | Adopt union types, or stay with FX1's declared enum and one `impl`? | **Decided by the maintainer, 2026-12-18:** stay with the declared enum. Reopen only on VERDICTS-103 §6's count, or if more than 15% of CE-E's combining functions still fall to `AnyError` or fail after one repair round (the maintainer sets the number), and then with a pattern syntax and a name that is not "union" designed first |
| **Q5** | The shape of the `R` channel: service bounds with an accessor behind a blanket impl (§3.3), accessors called directly, or only the concrete record? | Teach the ladder and ship no framework. If CE-0 shows the accessor form proving after G4, prefer it: it is one statement less per service |
| **Q6** | Should std export `Effect(T, E)` as a name for `Future(Result(T, E))`? | No. One spelling, and std is aligned to Rust's names. The alias works for a project that wants it (`p04`) |
| **Q7** | Pull K1 (`TaskScope`) and FX4 (`map_concurrent`) forward as this plan's fiber piece? | **Answered 2027-01-01 (VERDICTS-142):** yes, target v0.3.2; §3.10 |
| **Q9** | Proving effect bodies (CE-V3): schedule the study now? | Yes, right after S6c. It is what turns "the sync core is proved" into "the handler is proved", and PD1 needs it whatever is decided here |
| **Q10** | The words | Keep M6. The manual page is "Composing capabilities". "Effect" stays the name of the report (`yo effects`), not of a type or a feature |
| **Q11** | An effectful cleanup on interruption, ever? | No (D9, §5.5 row 4). Write the owner-task pattern into the manual page |

Q3, Q4 and Q8 were about the union (its spelling, subsumption, type-variable members) and went with it.

## Found while probing

Released v0.2.90; not re-run on develop.

| Finding | Probe | Severity | Filed |
| --- | --- | --- | --- |
| A `try` that converts through a `From` impl makes its function a `subset-error` | `v01` | S3 (a lost proof, sound); fixed in v0.2.95 | `issues/fixed/2026-12-18-a-try-that-converts-through-from-is-outside-the-verifier-subset.md` |
| A bound's member that returns a `Result` is outside the subset in a generic body; with a loop the report says "a compiler defect" | `v06`, `v06b` | S3 | `issues/2026-12-18-a-bound-member-that-returns-a-result-is-outside-the-verifier-subset.md` |
| Two generic impls of `From` over different binders of one type constructor are accepted, and the second is never found | `p02`, `i2_min` | S3 | `issues/fixed/2026-12-18-two-generic-from-impls-over-different-binders-are-accepted-and-the-second-is-never-found.md` |

## Probes

`fable-effects-probes/` in the author's scratch area; `RESULTS.txt` there has one line per file. `p*` are language probes, `e*` the programs of §4, `c_*` the cost probes of §6, `v*` the `yo verify` probes of §5, `u*` the ruling's probes of §3.2.

| Probe | What it settles |
| --- | --- |
| `p01`, `p08`, `e1`, `e1_r1`, `e1b` | The `R` channel as bounds on a context checks and runs; scoped children share a context |
| `p02`, `i2_min`, `p03`, `p06` | A union cannot be a library; `A \| B` is unbound on types; `E.from(x)` and `try` are the two ways into an error enum |
| `u01`, `u02`, `u02b`, `u03` | The ruling's probes (§3.2): E0935 at a leaf enum; widening and narrowing with declared enums; E0607 on a gained variant; the typed-pattern spelling is taken |
| `p04`, `p05`, `p05b`, `p07`, `p09` | The trait alias; the requirement alias; E0634 on a requirement added in a leaf; E0935 printing the `impl` line |
| `e2`, `e3` | Retry with a schedule and a timeout; the fan-out and its detached child |
| `c_direct`, `c_result`, `c_effect`, `c_ctx` | §6's table |
| `v01`–`v09` | §5.2's table |

## Sources

Effect, read 2026-12-18: [services](https://effect.website/docs/requirements-management/services/), [layers](https://effect.website/docs/requirements-management/layers/), [expected errors](https://effect.website/docs/error-management/expected-errors/), [retrying](https://effect.website/docs/error-management/retrying/), [timing out](https://effect.website/docs/error-management/timing-out/), [basic concurrency](https://effect.website/docs/concurrency/basic-concurrency/), [scope](https://effect.website/docs/resource-management/scope/). Everything else about Effect is the reading recorded in [`EFFECT_TS_ADOPTION_CANDIDATES`](EFFECT_TS_ADOPTION_CANDIDATES.md), or is marked **recalled**.

## Maintenance

- If the rest of the design is adopted: add §8's four proposed rows to `plans/DECISIONS.tsv`, give CE-0 a roadmap line, and revise the `R`-channel row of the catalogue's §5 that §7 names.
- If the rest is declined: add a closing banner and move this file to `plans/archive/`. The decided row keeps its anchor through the move, and the three issues filed stand on their own.
- §5.2 and §6 are measurements of v0.2.90. A later reader re-runs the probe before citing a number.
