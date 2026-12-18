# Composable effects in the Effect-TS sense: a future of a `Result`, a union for the failures, bounds for the requirements

**Status:** BACKLOG — research/design (Fable, 2026-12-18); nothing adopted until the maintainer decides. Written at the maintainer's request: "I mean completely composable effects like in effect-ts. Is that possible to do? Can we ask Fable to audit that and make a backlog design doc? Also including the code examples and syntaxes." The maintainer added one constraint the same day, and this document treats it as a requirement, not a weight: "Let's make sure it won't break our verification. That's the bottom line."

Touches: ERRORS_AS_VALUES.error-types, VERDICTS-103

**The target.** [Effect](https://effect.website) (Effect-TS): `Effect<A, E, R>`, a lazy description of a program with a typed success `A`, a typed error channel `E` that unions when two effects compose, and a typed requirements channel `R`; services and layers; fibers with interruption; scopes; schedules; streams; a test clock. It is a different target from the one the coordinator's audit of the same day covered (deep handlers in the Koka and OCaml 5 sense): Effect has no handler that receives a continuation. It is a typed, lazy, fiber-based runtime.

**Fact base.** Yo: `origin/develop` `f40e838006` and the released v0.2.90 (`yo 0.2.90`, its bundled std, Z3 5.1.0). Effect: the v3 pages of effect.website read on 2026-12-18 (services, layers, expected errors, retrying, timing out, basic concurrency, scope) and the reading recorded in [`EFFECT_TS_ADOPTION_CANDIDATES`](EFFECT_TS_ADOPTION_CANDIDATES.md), which this document builds on and does not repeat. Silk: [`SILK_ADOPTION_CANDIDATES`](SILK_ADOPTION_CANDIDATES.md), whose measured objections are used in §7.

**Evidence labels.** **measured**: a probe run today with the released v0.2.90 (31 files in the author's scratch directory `fable-effects-probes/`, with a `RESULTS.txt`; the sources are not in the tree; the table is at the end). **read**: from a plan, the source or a documentation page. **recalled**: from memory, not re-checked today. *Judgment* marks an assessment. No stage-1 compiler was built: every "today" claim is about the released v0.2.90.

**Rulings this design keeps.** `ERRORS_AS_VALUES.no-handlers`, `.try`, `.future-no-row`, `.ensures-every-return` and `.panic-ends-the-process`; [`VERDICTS-96`](../verdicts/VERDICTS-96.md) (one kind of exit); [`LEXICAL_HANDLERS`](LEXICAL_HANDLERS.md) M1–M8 and D1–D13; [`GENERATORS`](GENERATORS.md) §0; [`USER_DEFINED_IO_EXECUTORS`](USER_DEFINED_IO_EXECUTORS.md) D9; the generic contract model ([`GENERIC_CONTRACT_MODEL`](GENERIC_CONTRACT_MODEL.md)); `DEFAULT_ON_VERIFICATION` D10, D17 and the frame rule D18 (ruled 2026-12-18 for S6a: "the frame of a call is its `&mut` arguments"; it lands with S6a and is not a row on develop yet). It proposes to amend two rows, named in the `Touches:` line and in §7.

Related: [`EFFECT_TS_ADOPTION_CANDIDATES`](EFFECT_TS_ADOPTION_CANDIDATES.md) (the library catalogue: FX1–FX12), [`KOTLIN_ADOPTION_CANDIDATES`](KOTLIN_ADOPTION_CANDIDATES.md) (K1 `TaskScope`, K6), [`ALLOCATION_FREE_ASYNC`](ALLOCATION_FREE_ASYNC.md), [`COROUTINES`](COROUTINES.md) §6 (the per-step contract this design reuses), [`PROVED_BY_DEFAULT`](PROVED_BY_DEFAULT.md) (PD1), [`docs/en-US/CAPABILITIES.md`](../../docs/en-US/CAPABILITIES.md).

## 0. The verdict

**The constraint first.** No piece below is proposed unless it keeps modular verification intact: a contract proved per function, one kind of exit, the frame rule, the generic contract model, and the verified subset. A piece that cannot meet that is in §5.5, "Rejected: breaks verification", with the program that shows it. The first gate of the plan (§8, CE-0) is a verification eval, run before any surface lands.

**Is Effect-style composability possible in Yo? Yes for what a program gets from it, no for how Effect gets it.**

- **What a program gets** from `Effect<A, E, R>`, and all of it is reachable in Yo with every decision made at compile time:
  - failures are typed and two fallible calls compose without a declared wrapper type;
  - requirements are typed, a function states what it needs once, and a missing service is a compile error at the edge;
  - an effect is a lazy value;
  - fibers are structured and interruptible, a resource is released on every path, and a test swaps the services.
- **How Effect gets it**, and none of this is reachable without reversing an adopted ruling or breaking a proof:
  - `E` and `R` are *inferred into signatures*;
  - a service is *found* by its tag instead of being passed;
  - a cleanup may *wait* while its fiber is being interrupted, and a region may refuse interruption;
  - a defect is *caught* by a supervisor;
  - one type covers sync and async code.
- **So "completely composable" holds in this form:** any two effects compose, and the `E` and `R` of the composition are *computed and checked by the compiler and written once per function*, not inferred. The compiler already prints what a signature lacks (E0935 for a failure, E0634 for a requirement, both **measured**), and a `yo fix` repair for each is in the plan (CE-2, CE-4). Nobody writes a wrapper enum, a conversion, or one argument per service.

**The classes.**

| Class | What | Evidence |
| --- | --- | --- |
| **Library over today's Yo** (no compiler change) | The effect value (a cold `Impl(Future(Result(T, E)))`); generator-style bodies (`io.async`, `try`, `io.await`); the `R` channel as trait bounds on one context parameter, resolved by monomorphisation; scopes as `Drop`; a schedule as an iterator of delays and a `retry` written over it; `timeout`, `race_first`, `select`; streams, channels, mutexes; testing by passing another context | **measured**: the three programs of §4 check, compile and run on v0.2.90 in this form |
| **std pieces that are designed and not built** | `TaskScope` (K1) and `map_concurrent` (FX4) for a run-time number of owned children; `Backoff` and `retry` (FX2); the virtual clock (EX-3, FX3) | **measured**: without `TaskScope`, the fan-out of §4.3 detaches the child it is joining when it is interrupted |
| **One type-system feature** | Closed union types, `A \| B`, for the `E` channel: members enter at `try` through a compiler-provided `From`, and leave by a typed pattern that narrows the rest | **measured**: `A \| B` on two types is E0610 today; the union's lowering, written out by hand as constructors, proves (§5.2) |
| **Verifier work the design needs** | The gaps of the released verifier that §5.6 lists, and the "suspended bodies" family of PROVED_BY_DEFAULT PD1, specified here as a future's `completes` clause (§5.4) | **measured**: a function with an `Io` parameter is outside the subset today, with or without this design |
| **Rejected** | Inference of `E` and `R` across function boundaries; services found by tag, `Layer` resolution, fiber-local state; effectful finalizers and uninterruptible regions; caught defects; an `Effect` type with an `R` parameter; rows with variables; `Effect.gen`'s unmarked propagation; one colour | §5.5, §7 |

**What it costs.** *Judgment:* 10 to 14 lane-weeks for the recommended path (§8): 2 to 2.5 for the verification eval and the two verifier gaps, 2 to 3 for the std pieces, 3 to 5 for union types, 2 for the authorship eval and the docs, 1 to 1.5 for the two small tools. Proving async bodies (CE-V3) is 3 to 4 more, and PROVED_BY_DEFAULT owes that work whatever is decided here. Unions are new language surface, so they are 0.3.x; the std pieces and the verifier work add no syntax.

**Confidence (*Judgment*).**

- 90% that the library class covers every program Effect's core (`Effect`, `Layer`, `Fiber`, `Scope`, `Schedule`) is used for, at the price of written signatures.
- 75% that closed union types are worth their surface. The alternative is today's one `impl` statement per composite error (FX1), which works.
- 70% that the `completes` rule of §5.4 is sound as stated. That is why it is a study with probes before it is a PR.
- 85% that nothing in the adopted set changes the outcome of a function the verifier proves today. CE-0 measures it.

## 1. What Effect's composability consists of

Eight properties. "Yo today" was probed; "proposed" is this document.

| # | Property in Effect | Yo today | Proposed |
| --- | --- | --- | --- |
| P1 | An effect is a lazy value; nothing runs until it is run | A future is cold and movable; `io.await` or `io.spawn` starts it (**read**, AFA §1) | unchanged |
| P2 | Sequencing: `yield*` in `Effect.gen`, or `flatMap` | `try(io.await(f))` in an `io.async` body; `try(f(x))` in a plain function | unchanged |
| P3 | `E` unions on composition, with nothing declared | A third enum, its `Display`, and one `impl` listing the `From` conversions (FX1); E0935 prints the line (**measured**) | a union type written in the signature; no enum, no conversion (§3.2) |
| P4 | Handling one failure removes it from `E` (`catchTag`) | A `match` that returns a different, declared error type (**measured**, §4.1) | a typed pattern; the remaining members are the type of the last binder (§3.2) |
| P5 | `R` unions on composition; `yield* Tag` uses a service | One parameter per capability, or a record lent as `&App` | one context parameter whose bounds are the requirement set; **works today** (§3.3) |
| P6 | Providing is separate from using; a missing service is a type error | A missing argument is a type error at that call | a missing service is E0602 at the edge, a requirement added in a leaf is E0634 on the path (**measured**) |
| P7 | Fibers: fork, join, interrupt, race, bounded `all`; children die with the parent | `io.spawn`, `io.spawn_scoped`, `abort`, `timeout`, `race_first`, `select`, `join_all`; no owner for a run-time number of children | `TaskScope`, `map_concurrent` (K1, FX4); the rest unchanged |
| P8 | A resource is released on success, failure and interruption | `Drop`, run on every path and by the abort walk (**measured**, §4.3) | unchanged |

Effect needs a runtime for all eight because TypeScript has no typed `throw`, no lazy `Promise`, no destructors and no cancellation. Yo has each as a language or std feature already. The delta is P3, P4 and the ergonomics of P5.

## 2. The mapping: every Effect concept to its Yo design

Status: **exists** (in v0.2.90), **library** (writable today, no compiler change), **std** (a designed std piece), **type** (a new type-system feature), **verifier** (verifier work), **rejected**.

| Effect | Yo | Status | Reason |
| --- | --- | --- | --- |
| `Effect<A, E, R>` | `Impl(Future(Result(A, E)))` for a closed effect; a function of a context for an open one (§3.1) | exists | The future is the lazy value. `R` is not a parameter of the type: `ERRORS_AS_VALUES.future-no-row` |
| `Effect.succeed`, `Effect.sync` | a value; a plain function | exists | A sync computation is not wrapped |
| `Effect.fail(e)` | `.Err(e)`; `return(.Err(e))` | exists | |
| `Effect.gen` and `yield*` | `io.async(...)` with `try(io.await(f))` | exists | Three marks where Effect has one: failure, suspension, the `Io` (§3.4) |
| `pipe`, `flatMap`, `map`, `tap` | statements in a body; `Result`'s `map`, `and_then`, `inspect` | exists | One spelling; no data-last twins |
| `E` as a union | `A \| B` | type | §3.2 |
| `catchTag`, `catchTags` | `match` with typed patterns | type | §3.2, rule U4 |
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

### 3.2 The error channel: closed union types

**Today** (FX1, [VERDICTS-103](../verdicts/VERDICTS-103.md)): a function that fails in two ways declares an enum with a variant per source, its `Display`, and one `impl` statement that lists the `From` conversions. E0935 prints that statement when it is missing. It works (§4.1, §4.2), and it is the baseline this proposal must beat.

**Proposed (CE-2):** a union type. Everything in this block is new syntax or new typing.

```yo ignore
// proposed (CE-2). `A | B` on two types is the union of their members.
GetUserError :: (DbError | NotFound);

get_user :: (fn(id : i32, db : &PgDb, io : Io) -> Impl(Future(Result(User, DbError | NotFound))))(
  io.async({ id, db }(io : Io) => {
    row := try(io.await(db.find_user(id, io))); // Result(Option(User), DbError): DbError is a member
    user := try(row.ok_or(NotFound(id : id))); // Result(User, NotFound): NotFound is a member
    .Ok(user)
  })
);

// Handling one member narrows the rest: `rest : DbError`, the union minus NotFound.
handle :: (fn(id : i32, db : &PgDb, io : Io) -> Impl(Future(Result(Response, DbError))))(
  io.async({ id, db }(io : Io) => {
    match(
      io.await(get_user(id, db, io)),
      .Ok(u) => .Ok(render(&u)),
      .Err((nf : NotFound)) => .Ok(not_found(nf.id)),
      .Err(rest) => .Err(rest)
    )
  })
);
```

| Rule | Statement |
| --- | --- |
| **U1, form** | `A \| B`, both operands types, is the union type of their members. It is flattened, has no duplicates and no order: `A \| (B \| A)` is `B \| A`. A union of one member is that member. An alias names one: `GetUserError :: (DbError \| NotFound);`. Today the operator is unbound on types (E0610, **measured** `p03`), and `yo fmt` already prints `Result(i32, A \| B)` |
| **U2, members** | Each member is a concrete, sized, owned, nominal type: an enum, a struct, a newtype, an instance such as `Box(Dyn(Error))`. Not a member in v1: a type variable (U8), a reference, `never` |
| **U3, in** | A member value enters a union only through `From`. The compiler provides `From(M)` for each member `M`, and `From(V)` for each union `V` whose members are all members. So `try` works unchanged (its `From` step is `ERRORS_AS_VALUES.try`), and the written form is `U.from(m)`. There is no subsumption: an `M` where a `U` is expected is E0601, as a `T` where an `Option(T)` is expected is today |
| **U4, out** | `match` takes a union apart with typed patterns: `(e : M) => …` matches the member `M`, and `(e : (M \| N)) => …` a sub-union. A final bare binder has the union of the members no earlier arm took. Exhaustiveness is by member, and E0607 names the missing member type |
| **U5, traits** | A union implements `Display`, `Debug`, `Error`, `Clone`, `Copy`, `Eq(Self)` and `Hash` when every member does, by dispatch on the member. No `impl` may be written for a union type: it is not nominal, and two modules could write it twice |
| **U6, written** | A union is written wherever a type is written. It is never inferred into a `fn` signature. E0935 at a `try` whose operand's error is not a member prints the edited result type, and `yo fix` applies it |
| **U7, layout** | A tag and the largest member, with no allocation. The tag is the member's index in the union's canonical order. Widening to a larger union is a re-tag |
| **U8, no variables** | A union with a type-variable member is an error in v1. A generic combinator keeps its `E`, or nests (`Result(Result(T, E), TimeoutError)`), and the caller flattens at its own concrete boundary with `try(try(…))` (**measured** today with `From` impls, §4.2). The reason is a proof, not taste: §5.5 row 2 |
| **U9, contracts** | In a clause a union is matched like an enum: `ensures(match(&r, .Ok(v) => P, .Err((t : TimeoutError)) => Q, .Err(_) => true))` |

**What it removes, counted on §4's programs.** Program 1: an enum, a `From` impl and a `Display` impl (7 lines of 124). Program 2: an enum, one `impl` with two `From`s and a `Display` impl (7 lines of 108, and the name `CallError`). What it does not remove: the member list in each signature on the path.

**The projection (CE-3, optional, after CE-2).** `ErrorOf(f)` names the error type of the function `f`. A caller that writes `Result(Response, ErrorOf(get_user) | RenderError)` follows `get_user`'s failures without restating them, and the dependence is still written. When `get_user` gains a member, every handler that matched its members stops being exhaustive (E0607). This is the property Effect's inference gives, with the edge named. *Judgment:* decide it on the eval's evidence, not before.

**Why not a library.** **Measured** (`p02`, `i2_min`): a generic `Either(X, Y)` with `impl(…, Either(X, Y), From(X)(…))` and `impl(…, Either(X, Y), From(Y)(…))` is accepted, and the second impl is never found. The two overlap when `X` is `Y`, so a library union needs either specialization or a compiler-known type. Yo has no specialization ([`TRAIT_COHERENCE`](../reference/TRAIT_COHERENCE.md) rule 3).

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
- **No "everything is yieldable".** Effect 4 withdrew it (**read**, the catalogue §1.4). An `Option` becomes a `Result` by `ok_or(e)`, as in §3.2's example.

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

**The one gap, measured.** Nothing in std owns a number of children known only at run time. In §4.3's program for today's Yo, the parent keeps its children in a value whose `Drop` aborts them, and joins them one at a time. When the parent is interrupted, the child whose handle had been moved into the `join` is detached, not aborted: it ran to its own end and released its connection after the parent had reported the interruption (`e3`: `release 3` prints after `interrupted`). K1 found the same trap on v0.2.82 (**read**). `TaskScope` waits on its children without giving them up, and `map_concurrent` is a loop over it:

```yo ignore
// std, designed (K1, FX4), not built.
fan_out :: (fn(ids : ArrayList(i32), io : Io) -> Impl(Future(Result(i32, WorkError))))(
  io.async({ ids }(io : Io) => {
    // At most 2 in flight. The first `.Err` aborts and joins the rest. Aborting
    // this task aborts every child: the scope is a local of this frame.
    values := try(io.await(try_map_concurrent(ids, usize(2), { io }(id : i32) => work(id, io), io)));
    mut(sum) := i32(0);
    for(values, v => {
      sum = (sum + v);
    });
    .Ok(sum)
  })
);
```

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

- **Schedule.** An `Iterator(Item := Duration)`; the adapters are the algebra (FX2: `take` is `recurs`, `chain` is `andThen`, `zip` with `max` is `intersect`). `Backoff` is the one new type. **Measured** (`e2`): a 19-line `Backoff` iterator and a 32-line `retry` run today.
- **Retry.** `retry(delays, op, io)`, where `op` is a closure that makes a fresh future per attempt. The signature writes the future as its own binder, `op : Impl(Fn() -> Fut)` with `where(Fut <: Future(Result(T, E)))` (**measured**; the direct form is the open `issues/2026-12-03-a-binder-under-the-future-result-of-a-closure-parameter-stays-abstract.md`, **read**). A policy that reads each failure is a `coro` (FX2).
- **Timeout.** `timeout(f, d, io)` returns `Result(T, TimeoutError)`, so a fallible operand gives `Result(Result(T, E), TimeoutError)` and `try(try(…))` flattens it at the caller. It is not `Result(T, E | TimeoutError)`: rule U8.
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

## 4. Three programs, three ways

Each program is shown in Effect, in the proposed Yo, and in today's Yo. The today's-Yo versions are complete programs that check, compile and run on v0.2.90 (**measured**; the output is quoted). The Effect versions follow the documentation's examples; `Schedule.exponential`, `Schedule.intersect`, `Option.isNone` and `Effect.forEach`'s options are **recalled**, the rest **read** today.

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

**Proposed Yo.** The services, their accessors, the live implementations and `main` are the today's-Yo program below, unchanged. The union (CE-2) replaces the declared error enum and its two `impl` statements, and the typed pattern replaces the hand-written narrowing.

```yo ignore
// proposed (CE-2): the E channel is a union; the R channel is the bound list.
NotFound :: struct(id : i32);

get_user :: (
  fn(generic(C : Type), id : i32, ctx : &C, io : Io, where(C <: (Db, Log))) -> Impl(Future(Result(User, DbError | NotFound)))
)(
  io.async({ id, ctx }(io : Io) => {
    ctx.info("get_user");
    found := try(io.await(ctx.find_user(id, io)));
    user := try(found.ok_or(NotFound(id : id)));
    .Ok(user)
  })
);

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
      .Err((nf : NotFound)) => .Ok(Response(status : i32(404), body : `no user ${nf.id}`)),
      .Err(rest) => .Err(rest)
    )
  })
);
```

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

**The delta.** The `R` channel is already there: `where(C <: (Db, Log))` is `Db | Log`, and `&app` is `Effect.provide`. What Yo writes and Effect does not: the two accessor traits and blanket impls (21 lines for the two services, written once by their authors), `ctx` and `io` at each call, and the error enum with its two `impl`s (7 lines), which CE-2 removes.

### 4.2 A retry with a schedule and a timeout

```ts
import { Data, Effect, Schedule } from "effect"

class FetchError extends Data.TaggedError("FetchError")<{ readonly reason: "busy" | "gone" }> {}

declare const fetchValue: Effect.Effect<number, FetchError>

const policy = Schedule.exponential("10 millis").pipe(Schedule.intersect(Schedule.recurs(5)))

//      ┌─── Effect<number, FetchError | TimeoutException, never>
const call = fetchValue.pipe(Effect.retry(policy), Effect.timeout("2 seconds"))
```

**Proposed Yo** (FX2's `Backoff` and `retry` in std; CE-2's union). `fetch` and `main` are as in the today's-Yo program.

```yo ignore
// proposed: std's Backoff and retry (FX2), and a union for the two failures (CE-2).
call :: (fn(calls : Rc(Cell(i32)), budget : Duration, io : Io) -> Impl(Future(Result(i32, FetchError | TimeoutError))))(
  io.async({ calls, budget }(io : Io) => {
    policy := Backoff.exponential(Duration.from_millis(i64(10))).capped(Duration.from_millis(i64(80))).take(usize(5));
    attempt := retry(policy, { calls, io }() => fetch(Rc.clone(calls), io), io);
    // timeout gives Result(Result(i32, FetchError), TimeoutError): each `try` enters one member.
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

**The delta.** `Effect.retry(policy)` takes the effect itself, because an `Effect` value can run again. Yo's `retry` takes a closure that makes the attempt, and the closure owns what it needs (`Rc.clone(calls)`): an attempt that borrowed a local could not be captured by the retry's future (E0909, **read** from FX2's probe). The schedule and `retry` are 51 lines that FX2 moves into std. The enum and its two `impl` statements are 7 lines that CE-2 removes.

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

Statement 3 holds by construction for the library class: a program in that style is a program today, and its outcome is whatever the verifier gives it today, which §5.2 measures. It has to be checked for CE-2, which adds a type, and for the verifier pieces, which change outcomes on purpose (from `subset-error` to `ok` or `refuted`).

### 5.2 What the verifier does today with each piece (measured)

All on v0.2.90 with Z3 5.1.0, in the default `verify+` mode. `ok n` is "n obligations proved".

| Piece | Probe | Result |
| --- | --- | --- |
| **E as a closed sum, the widening written as a constructor.** `run` calls two contracted functions with different error types and returns `.Err(.Parse(e))` or `.Err(.Net(e))` from the failing arm; its `ensures` has one case per member | `v02` | `ok 4`: each exit owes the clause. This is what a union's injection lowers to |
| **Narrowing.** A function matches the composite error, recovers from one member and returns the other in a smaller type, with an `ensures` | `v02` | `ok 1` |
| **A wrong recovery** over the composite error (`.Err(_) => i32(999)` against `ensures(r <= i32(101))`) | `v01` | REFUTED, counter-example `Err(Parse(Empty))`; the right recovery `ok 1` |
| **`try` with no conversion** (the callee's error type is the caller's) | `v02` | `ok 3` |
| **`try` through a user `From` impl** | `v01` | `subset-error`: "call to a callee without contracts … `__yo_try_from(__yo_try_e_0)`". A gap of the released verifier (§5.6, G1) |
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
| **A union type** (CE-2) | An SMT datatype with one constructor per member, as an enum is today. `U.from(m)` is the constructor for `M`. A widening `From(V)` is a total function defined by cases, constructor to constructor. A typed pattern is a tester and a projection. The final binder's narrowed value is the same by-cases function in the other direction, defined on the remaining constructors | None of its own. `try` into a union is `match(e, .Ok(v) => v, .Err(x) => return(.Err(U.from(x))))`: the early `return` owes the `ensures` (`ERRORS_AS_VALUES.ensures-every-return`), with `U.from(x)` a constructor the verifier knows, where a user's `From` is an opaque call today |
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
| 2 | **A union over a type variable** (`Effect<A, E \| TimeoutException, R>` in a generic combinator) | The generic contract model: a generic body is proved once | The proof treats `E` as a sort disjoint from `TimeoutError`. An instance with `E := TimeoutError` collapses the union, and a clause that tests the member is false there |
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
// rejected: a union with a type-variable member.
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

A sound version needs a "lacks" constraint on `E` (OCaml's row presence, Silk's `Without`), which is a second generics system. Rule U8 forbids the variable instead, and the nested `Result(Result(T, E), TimeoutError)` that `timeout` returns today keeps the two deadlines apart.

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

**Not in this table.** Inference of `E` and `R` across function boundaries is not unsound: types are computed before any proof. It is rejected in §7 for what it does to signatures, and it has one verification cost worth naming: a clause that lists members (U9) would be checked against a member set that a callee's body decides.

### 5.6 Gaps in the released verifier that the design needs closed

Existing gaps, found by these probes. None is introduced by the design; each makes a correct program in the proposed style a `subset-error` (sound: the run-time assert stays).

| | Gap | Probe | Filed |
| --- | --- | --- | --- |
| **G1** | A `try` that converts the error through a `From` impl is outside the subset | `v01` | `issues/2026-12-18-a-try-that-converts-through-from-is-outside-the-verifier-subset.md` |
| **G2** | In a generic body, a bound's contracted member that returns a `Result` is outside the subset; with a loop around it the report blames "a compiler defect" | `v06`, `v06b` | `issues/2026-12-18-a-bound-member-that-returns-a-result-is-outside-the-verifier-subset.md` |
| **G3** | A struct receiver and a struct construction are outside the subset | `v04`, `p08` | Not filed: the manual lists structs as in progress, and PD1 owns the family |
| **G4** | A contract-free `&Self` member that returns a projection (`-> &Self.K`) is an uncontracted callee | `v08`, `p08` | Not filed: it is a design question for LH-6 (is a projection accessor an observer), named in §9, Q5 |

## 6. Compilation to C11

**Where an effect value lives.** Nowhere of its own. A cold future is a value in the frame that builds it; awaited from an `io.async` body, its frame is a field of the parent's frame (AFA-3a, AFA-7, **read**). A spawned one is a task block. A context is a struct in `main`'s frame and a pointer in every callee. A union is a tagged value in place.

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
- **Code size.** A performer is instantiated once per context type, so an application with a live and a test context has two copies of each generic handler. The erased form (`&Dyn(Service)`) is one copy and one indirect call per operation. A union adds a tag and, per widening, a switch.

**The colour question** (GENERATORS §12). Effect has one colour because everything is an `Effect`, sync code included. This design keeps Yo's two (a function, and a function that returns a future) and adds none: there is no `effect fn`, where Silk made 683 of its 2,172 documented functions a second kind (**read**). §12's counts are where the Silk study measured them on v0.2.89 (**read**): T_sa 7 of 36, T_f 0, T_m 2, and the trigger has not fired. Two things to watch, both in CE-E's report: a service trait written async "to be safe" forces every performer to be a future, and a `retry` for blocking code would be a twin (FX2 declines it).

## 7. Conflicts with adopted rulings

"Keeps" means the design is built so that the ruling stands. The last column is the recommendation.

| Ruling | What Effect does | This design | Cost of reversing the ruling | Recommendation |
| --- | --- | --- | --- | --- |
| `ERRORS_AS_VALUES.no-handlers`, VERDICTS-96: one kind of exit | Nothing that needs a second exit: a failure short-circuits, an interruption ends a fiber | **Keeps.** `try` is a `return`; an abort hands no value to anyone (§3.5) | The exception half: about 2,600 lines and the F8 class of false proofs (**read**, VERDICTS-96 §2) | Do not reverse |
| `ERRORS_AS_VALUES.try`: every propagation is marked | `yield*` propagates without a mark | **Keeps.** A union enters at `try`, through `From` | A failing call and one that cannot fail read the same (the Silk study, E2) | Do not reverse |
| `ERRORS_AS_VALUES.future-no-row` | `R` is the third parameter of every effect type | **Keeps.** `R` is a bound on the function that builds the future | Bucket B: about 2,100 lines, and three designs lost to the bundle seam (**read**, VERDICTS-94 §5) | Do not reverse |
| `ERRORS_AS_VALUES.panic-ends-the-process` | A defect ends one fiber; a supervisor sees `Die` | **Keeps.** | Unwinding, and §5.5 row 3 | Do not reverse. A server is supervised from outside (the catalogue's Q8) |
| `ERRORS_AS_VALUES.error-types`: a real error enum, `AnyError` where no one enum covers | `E` is a union | **Amends**, if CE-2 is adopted: "…and a union of the sources' error types where no one enum covers a function" | None to reverse: the row gains a case. At VERDICTS-103's count 27 std signatures return `AnyError`, 2 of them over two typed enums (**read**) | Amend with CE-2, not before |
| VERDICTS-103: no `From` derive; the conversions are one written `impl` | The union is automatic | **Amends**, if CE-2 is adopted: a union's `From` is the type's own, as an enum's constructor is. The written `impl` stays the form for a declared enum, and E0935 prints whichever edit is shorter | The admission test of VERDICTS-103 was about a derive that guesses from shape. A union lists its members in the type, so nothing is guessed | Amend with CE-2 |
| LEXICAL_HANDLERS D4, D13: a handler is passed; no rows, no implicit capability parameters, no lookup | A service is found by tag; `R` is a row with inference | **Keeps.** The context is an explicit argument and the requirement set is "an ordinary bound, `where(H <: Tr)`", the form §9 of that plan keeps | §5.5 row 1 | Do not reverse |
| LEXICAL_HANDLERS M1, GENERATORS §0: only a suspendable body suspends | Everything is in `Effect.gen` | **Keeps.** | §5.5 row 5; the coordinator's audit of 2026-12-18 sizes it at 20 to 30 lane-weeks | Do not reverse; §12's trigger stands |
| LEXICAL_HANDLERS M6: never "algebraic effects" | Effect calls its values "effects" | **Keeps.** The docs page is about composing capabilities; the word "effect" stays for `yo effects` | None | §9, Q10 |
| USER_DEFINED_IO_EXECUTORS D9: abort is the cancellation | Interruption waits for finalizers that may suspend | **Keeps.** | §5.5 row 4, and a second cancellation protocol | Do not reverse |
| "Every function writes its full signature" (`yo-syntax`); DEFAULT_ON_VERIFICATION D11a: a written spec for every function | `E` and `R` are inferred | **Keeps.** Written, with the compiler printing the edit | A signature that changes when a callee's body does; `yo effects` and a model's reading of a file need the whole program; a recursive function needs a fixpoint (Zig's inferred error sets have this, **recalled**) | Do not reverse. Measure the cost of writing in CE-E |
| The generic contract model | Row polymorphism over `E` and `R` | **Keeps.** No type variable in a union (U8); requirement polymorphism is ordinary bounds | A second generics system: Silk's row parameters, `Without`, `provides … from`, and five inference diagnostics of their own (**read**) | Do not add rows. Reopen U8 only on evidence (§9, Q8) |
| EFFECT_TS_ADOPTION_CANDIDATES §5 (a research doc, not a decision): rejects "an inferred error union, and narrowing by `catchTag`" and "the `R` channel" | — | **Revises two rows** of that table, if adopted: the union is written, not inferred, and narrowing is a `match`; the `R` channel is bounds on a context, with no `Context`, `Tag` or `Layer` | — | The catalogue's reasons stand for what it rejected (inference, the runtime map) |

## 8. Phased plan

Sizes are *Judgment*, in lane-weeks. Lanes are POST_VBD_PLAN's. The 0.3 surface freezes at v0.2.94, so a piece with language surface is 0.3.x. Nothing here is on the roadmap.

| Piece | Content | Size, lane | Slot | Depends on | Gate |
| --- | --- | --- | --- | --- | --- |
| **CE-0** | **The verification eval, first.** §4's three programs in the proposed style, as fixtures: the sync cores with contracts (the service interfaces, the performers, the recoveries, the schedule, the retry core), each with seeded wrong variants. The union is written as its lowering (`v02`'s constructors) until CE-2 exists. Records, per function, `ok`, `refuted` or the named subset class | 1, E | any time; no surface | — | Every right function is `ok` or in a named sound class; every wrong variant is refuted or fails its run-time assert; no existing fixture changes outcome. **No later piece starts before this report exists** |
| **CE-V1** | G1: a `try` through a `From` impl whose body is a constructor application is walked | 0.5, E | with CE-0 | — | `v01`'s `run` is `ok` |
| **CE-V2** | G2: a bound's member with an enum result in a generic body; the misleading "compiler defect" report | 0.5–1, E | with CE-0 | GCM-4 | `v06`'s `retry_sync` is `ok`; its wrong twin is refuted |
| **CE-V3a** | The study for §5.4: EV-1 to EV-6 written as rules with a probe corpus on a verifier branch; the three open points answered | 1, E (a Fable study) | after S6c | CV-1b as built | A written ruling; a row for each rule |
| **CE-V3b** | `Io` as an opaque value; `completes` on a future; the await frame | 2–3, E | 0.3.x, inside PD1's "suspended bodies" | CE-V3a | CE-0's programs with their async shells `ok` |
| **CE-1** | std: `TaskScope` and `try_join_all` (K1); `map_concurrent` and `try_map_concurrent` (FX4); `Backoff`, `retry`, `retry_if` (FX2, adopted). SK1's check that a `Drop` body reaches no blocking await | 2–3, F and A | 0.3.1 | AFA-9 done | §4.3's proposed program runs under ASan and prints no line after `interrupted`; the abort corpus |
| **CE-D** | One manual page in both languages, "Composing capabilities": the three forms of §3.3, the fiber table, the scope table, and §4's programs as examples CI compiles | 1, D | with CE-1 | — | `scripts/check-docs.py` |
| **CE-E** | The authorship eval, on LH-E's harness. Five tasks (§4's three, a two-service library function reused under a test context, a handler that narrows two failures). Arms: today's Yo (declared enum, one parameter per service), bounded context, bounded context with unions on a draft build of CE-2. Three model sizes, ten samples per cell. Reported: first-attempt pass, repair rounds, lines, **the share of functions `ok` under `yo verify`**, and the count of functions that are futures only because a callee is | 1, D | before CE-2 merges | a draft of CE-2 | The maintainer sets the thresholds before the run (§9, Q2) |
| **CE-2** | Union types: U1–U9 in the evaluator (the former, normalisation, the provided `From`s, typed patterns, narrowing, exhaustiveness); the tagged layout and re-tagging in codegen; the datatype encoding in the verifier; E0935's union edit and its `yo fix` repair; `yo fmt`, the LSP, `yo doc`, `yo effects` | 3–5, A and E | 0.3.2 or later | CE-0, CE-E | CE-0's fixtures with real unions give the outcomes of their hand-lowered twins; an emit-diff of `src/main.yo` with no change; ASan |
| **CE-3** | `ErrorOf(f)` | 0.5–1, A | after CE-2, on CE-E's evidence | CE-2 | — |
| **CE-4** | `yo fix` writes the bound E0634 names when a callee's bound is not entailed | 0.5, D | any time | — | `p07` repaired in one pass per function |
| **CE-5** | Unions with type-variable members and a lacks constraint | 4–6, A and E | not scheduled | a verification design first | Only on §9, Q8's trigger |

**Order.** CE-0 with CE-V1 and CE-V2, then CE-1 and CE-D (no surface, usable at once), then CE-E on a draft of CE-2, then CE-2. CE-V3 runs beside them on lane E's own schedule; it is PD1's work with or without this plan.

**Decision rows to adopt, if the maintainer adopts the design** (ids proposed; none is written to `DECISIONS.tsv` by this document):

| Id | Rule | Check |
| --- | --- | --- |
| `COMPOSABLE_EFFECTS.verification-floor` | No piece lands unless §5.1 holds for it: no new exit or havoc, a sound encoding, no proved function changes outcome | CE-0's fixtures in `tests/spec` |
| `COMPOSABLE_EFFECTS.effect-is-a-future` | An effect is a cold future of a `Result`; there is no `Effect` type former and no requirements parameter on a type | none: a std convention, with `ERRORS_AS_VALUES.future-no-row` enforcing the second half |
| `COMPOSABLE_EFFECTS.requirements-are-bounds` | A requirement set is the trait bounds of one explicit context parameter; a service is passed, never found | a cli-case: a lookup spelling is an unbound name |
| `COMPOSABLE_EFFECTS.union-closed` | `A \| B` is a closed union of concrete nominal types, written in every signature, entered through `From` and left by typed patterns; no type-variable member | the E-codes of CE-2 |
| `COMPOSABLE_EFFECTS.interruption-is-abort` | An interrupted task runs no code of its body; cleanup is `Drop`, which cannot wait | SK1's check; the abort corpus |

## 9. Open questions for the maintainer

| | Question | Recommendation |
| --- | --- | --- |
| **Q1** | Is "computed, checked and written once per function" an acceptable meaning of "inferred and unioned with no manual plumbing"? | Yes. It is the only meaning that keeps §5.1 and the signature rule, and Silk, built by people who knew Effect, made the same choice (rows are declared). For a language whose code is written by models, a missing member is one repair round with the edit printed; CE-E measures that |
| **Q2** | Adopt union types (CE-2), or stay with FX1's declared enum and one `impl`? | Adopt behind two gates: CE-0, then CE-E. *Judgment* for the threshold: adopt if the union arm's first-attempt pass rate is at least 10 points above the declared-enum arm's, or equal with at most 0.8 of the lines, and its proved share is not lower |
| **Q3** | The spelling: `A \| B`, or a named former `OneOf(A, B)`? | `A \| B`. It parses and formats today, patterns already use `\|` for alternatives, and it is what TypeScript, Silk and a model's prior write |
| **Q4** | A member enters a union only at `try` and `U.from(m)`, or also by subsumption (an `M` where a `U` is expected)? | Only the two explicit forms. Yo has no subtyping and no implicit `T` to `Option(T)`; one exception would be the first |
| **Q5** | The shape of the `R` channel: service bounds with an accessor behind a blanket impl (§3.3), accessors called directly, or only the concrete record? | Teach the ladder and ship no framework. If CE-0 shows the accessor form proving after G4, prefer it: it is one statement less per service |
| **Q6** | Should std export `Effect(T, E)` as a name for `Future(Result(T, E))`? | No. One spelling, and std is aligned to Rust's names. The alias works for a project that wants it (`p04`) |
| **Q7** | Pull K1 (`TaskScope`) and FX4 (`map_concurrent`) into 0.3.1 as this plan's fiber piece? | Yes. It is the one place where today's Yo cannot write the Effect program correctly (§4.3), and it adds no syntax |
| **Q8** | Unions over type variables (CE-5)? | No. Trigger to reopen: `Result(Result(` in std and the example repositories passes a number the maintainer sets (11 in the non-test files of the tree at the Silk study's count, **read**), and a verification design for the lacks constraint exists first |
| **Q9** | Proving effect bodies (CE-V3): schedule the study now? | Yes, right after S6c. It is what turns "the sync core is proved" into "the handler is proved", and PD1 needs it whatever is decided here |
| **Q10** | The words | Keep M6. The manual page is "Composing capabilities". "Effect" stays the name of the report (`yo effects`), not of a type or a feature |
| **Q11** | An effectful cleanup on interruption, ever? | No (D9, §5.5 row 4). Write the owner-task pattern into the manual page |

## Found while probing

Released v0.2.90; not re-run on develop.

| Finding | Probe | Severity | Filed |
| --- | --- | --- | --- |
| A `try` that converts through a `From` impl makes its function a `subset-error` | `v01` | S3 (a lost proof, sound) | `issues/2026-12-18-a-try-that-converts-through-from-is-outside-the-verifier-subset.md` |
| A bound's member that returns a `Result` is outside the subset in a generic body; with a loop the report says "a compiler defect" | `v06`, `v06b` | S3 | `issues/2026-12-18-a-bound-member-that-returns-a-result-is-outside-the-verifier-subset.md` |
| Two generic impls of `From` over different binders of one type constructor are accepted, and the second is never found | `p02`, `i2_min` | S3 | `issues/2026-12-18-two-generic-from-impls-over-different-binders-are-accepted-and-the-second-is-never-found.md` |

## Probes

`fable-effects-probes/` in the author's scratch area; `RESULTS.txt` there has one line per file. `p*` are language probes, `e*` the programs of §4, `c_*` the cost probes of §6, `v*` the `yo verify` probes of §5.

| Probe | What it settles |
| --- | --- |
| `p01`, `p08`, `e1`, `e1_r1`, `e1b` | The `R` channel as bounds on a context checks and runs; scoped children share a context |
| `p02`, `i2_min`, `p03`, `p06` | A union cannot be a library; `A \| B` is unbound on types; `U.from(m)` and `try` are the two ways in |
| `p04`, `p05`, `p05b`, `p07`, `p09` | The trait alias; the requirement alias; E0634 on a requirement added in a leaf; E0935 printing the `impl` line |
| `e2`, `e3` | Retry with a schedule and a timeout; the fan-out and its detached child |
| `c_direct`, `c_result`, `c_effect`, `c_ctx` | §6's table |
| `v01`–`v09` | §5.2's table |

## Sources

Effect, read 2026-12-18: [services](https://effect.website/docs/requirements-management/services/), [layers](https://effect.website/docs/requirements-management/layers/), [expected errors](https://effect.website/docs/error-management/expected-errors/), [retrying](https://effect.website/docs/error-management/retrying/), [timing out](https://effect.website/docs/error-management/timing-out/), [basic concurrency](https://effect.website/docs/concurrency/basic-concurrency/), [scope](https://effect.website/docs/resource-management/scope/). Everything else about Effect is the reading recorded in [`EFFECT_TS_ADOPTION_CANDIDATES`](EFFECT_TS_ADOPTION_CANDIDATES.md), or is marked **recalled**.

## Maintenance

- If the design is adopted: add §8's rows to `plans/DECISIONS.tsv`, apply the two amendments of §7, give CE-0 a roadmap line, and revise the two rows of the catalogue's §5 that §7 names.
- If it is declined: add a closing banner and move this file to `plans/archive/`. The three issues filed stand on their own.
- §5.2 and §6 are measurements of v0.2.90. A later reader re-runs the probe before citing a number.
