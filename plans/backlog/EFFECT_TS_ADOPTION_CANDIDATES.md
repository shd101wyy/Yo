# What to take from Effect: adoption candidates checked against the tree

> **Trued 2026-12-22 (backlog cleanup, against `origin/develop` `3a4b8df9ab`):** FX1 and FX6 step 1 landed. FX6 step 2 is [`AGENT_ONLY_POSITION`](AGENT_ONLY_POSITION.md) SG-1 and is not built. FX2 to FX5 and FX7 to FX12 are not built: FX2's v0.2.85 slot passed, and FX7's precondition (COROUTINES C-4) has shipped. The S2 found while probing is still open: `issues/fixed/2026-12-03-a-binder-under-the-future-result-of-a-closure-parameter-stays-abstract.md` (it blocks `retry` and `map_concurrent`). §4's rows that name `derive_rule` are void (RM-3).

**Status:** BACKLOG — research (Fable, 2026-12-03). **FX1 and FX6 adopted by the maintainer 2026-12-09** (Q1 and Q7 as recommended). FX1's form was re-decided by [VERDICTS-103](../verdicts/VERDICTS-103.md): the written one-statement `impl` and a complete E0935 line, no `derive` (FX1-a in v0.2.87; FX1-b in two halves: the blanket `AnyError` impl landed in v0.2.89 beside the six per-enum ones, which were deleted in v0.2.90 on the v0.2.89 seed that carries the witness-member fix; FX1 is done). FX6 step 1 lands in v0.2.87; FX6 step 2 (the `yo effects` ambient report) is scheduled after v0.3.0. Every other item is undecided. Related: [`COMPOSABLE_EFFECTS`](COMPOSABLE_EFFECTS.md) (research, 2026-12-18) asks the wider question, whether Effect's composition of `E` and `R` can be had in Yo. Its error channel was decided on 2026-12-18 as §5 here has it, a declared enum and no union type; it revises §5's `R`-channel row if the rest is adopted.

Written at the maintainer's request for an audit of [Effect](https://effect.website)
(Effect-TS), the TypeScript library for typed effects. It is the Effect member
of the candidate catalogues
([`RUST_ADOPTION_CANDIDATES.md`](../archive/RUST_ADOPTION_CANDIDATES.md),
[`ZIG_ADOPTION_CANDIDATES.md`](../archive/ZIG_ADOPTION_CANDIDATES.md),
[`JAI_ADOPTION_CANDIDATES.md`](../archive/JAI_ADOPTION_CANDIDATES.md),
[`KOTLIN_ADOPTION_CANDIDATES.md`](KOTLIN_ADOPTION_CANDIDATES.md)), with the
same filter (§0 of the Rust document) and the same discipline: each candidate
ends with a verdict and with what would decide it, and the catalogue is
pull-only (`plans/README.md`). *Judgment* marks an assessment.

**Sources and their limits.** The Effect claims were read on 2026-12-03 from
effect.website and from the `Effect-TS/effect` repository; the list is at the
end and each candidate names its page. Three limits. The pages cited are the
website's default set, which documents v3, while the repository's `main` is
4.x ("a long-term support (LTS) release"), so every v4 claim comes from
`MIGRATION.md`, the `migration/` directory and module doc comments on `main`,
and every quotation of a page is v3 text. The site also serves a v4 set under
`/docs/v4/`. Six of its pages were compared afterwards (two error types, basic
concurrency, fibers, scope, default services, `TestClock`): they make the
claims cited here, with the forks renamed and the first two reworded, except
that the v4 page on basic concurrency no longer has the sentence on
`raceFirst` waiting for its loser. The other v4 pages were not read. No
website page on the interruption model or on STM was found; interruption is
read from the fibers, scope and forking pages, STM from `STM.ts` on the
`v3` branch and `TxRef.ts` on `main`. What could not be read is marked *(from
memory)*. Every "Yo today" claim was checked on develop `55ae1f102` by grep,
and the ones marked *probe* by a program run through a develop-built binary
(`49b26f1f4`) with the tree's std (`p1`–`p6`, `m1`–`m6`, `app` in the
coordinator's `effect-ts-research-scratch/` directory, not in the repo). Two branches in
flight are cited by name and commit, because they change the facts this
document compares against. A claim marked *(verify)* was not run to ground and
the adopting PR must.

Examples are written in the spelling of v0.2.86: one-argument `io.await(f)`
and `Future(T)` (E-6), failures as `Result` (E-3). A `gen` or `coro` example
uses the syntax of [`GENERATORS`](../reference/GENERATORS.md) and
[`COROUTINES`](../reference/COROUTINES.md) exactly, is tagged with the PR that makes it
compile (G-1 in v0.2.87, C-1 in v0.2.89), and says what ships without it.

## 0. The verdict

Effect is three things under one name:

1. **A type**, `Effect<Success, Error, Requirements>`, which puts the result,
   the expected failures and the needed services of a computation in its
   signature.
2. **A runtime** that interprets values of that type: fibers, interruption,
   scopes and finalizers, fiber-local context.
3. **A standard library** written on those two: `Schedule`, `Stream`,
   `Schema`, `Config`, `Pool`, `Request`, the test clock.

Yo has already decided (1) and (2), and §1 goes through each decision against
Effect's experience. In short: on errors Yo and Effect made the same choice;
on requirements they made opposite choices, and Effect's own exceptions to its
rule are the best argument for Yo's; on cancellation Yo chose the cheaper
protocol and gives up one thing Effect has. Effect 4 removed or cut down six
of its own mechanisms, and each change moves toward what Yo does (§6).

So **there is no language candidate here.** Every candidate comes from (3), and
each is a std module, a derive rule or a tool report.

| # | Candidate | Effect's version | Verdict | Size | Touches | Earliest sensible release |
| --- | --- | --- | --- | --- | --- | --- |
| FX1 | An error enum over several: one `impl` lists the conversions, and E0935 prints the line | the `E` channel's automatic union, `catchTag` | **Adopt** (form: VERDICTS-103) | S, diagnostics and docs | `ERRORS_AS_VALUES` E-3 and E-4, E0935 | v0.2.87 |
| FX2 | A retry policy is an iterator of delays: `Backoff`, `retry` | `Schedule`, `Effect.retry` | **Adopt** | S, std (prototyped) | `PACKAGE_SOURCES_AND_MIRRORS` stage 1; G-1 for user-written policies | v0.2.85; needs no generator |
| FX3 | A clock read beside a timer goes through `io` | the `Clock` service, `TestClock` | **Adopt** | S | `IO_INTERFACE_AND_STD_RUNTIME` rule 2, `USER_DEFINED_IO_EXECUTORS` EX-3 | any release before EX-3; a filler from v0.2.85 |
| FX4 | Bounded fan-out: `map_concurrent(items, limit, f)` | `Effect.forEach(…, { concurrency: n })` | **Adopt**, on K1 | S–M, std | Kotlin K1 `TaskScope`, AFA-6 | with K1 (v0.3.1 unless pulled) |
| FX5 | A decode error says where; one representation for a serialized enum; refinements at the boundary | `Schema` | **Adapt** | M, std | `DERIVE_TRAITS`, `std/encoding/json`, `std/spec/refine` | after 0.3; the enum question (Q5) is cheap to answer now |
| FX6 | Name the ambient set, then let `yo effects` report it | the five default services that are not in `R` | **Adopt** the list (S); the report later (M) | S, then M | E-5's `CAPABILITIES.md`, `yo effects` | the list with E-5 (v0.2.86) |
| FX7 | Two drivers for a request/response `coro` | a program as a description, run by an interpreter; `TestServices` | **Adopt** with C-4 | S, std | `COROUTINES` C-1, C-4, Q6 | v0.2.90 (C-4); nothing ships before C-1 |
| FX8 | `Redacted(T)` | `Redacted`, `Config.redacted` | **Adopt** | S, std | `std/log`, `Debug` | any release |
| FX9 | A typed configuration read from the environment | `Config`, `ConfigProvider` | **Adopt later** | M, std | FX5's error list, FX8 | after 0.3, on a user |
| FX10 | `Batcher(K, V)`: lookups made in one loop turn become one call | `Request`, `RequestResolver` | **Adopt later**, on demand | M, std | `std/async/waker`, AFA-8 | on demand |
| FX11 | `Pool(T)` | `Pool` | **Adopt later**, at the second user | M, std | `std/http/client`'s pool | on demand |
| FX12 | `Stream.merge` and time-based operators; a `Sink` is a `coro` | `Stream`, `Sink` | **Adopt later** | M, std | `ASYNC_ITERATION_STREAM`, G-6, C-1 | G-6; the `coro` half with C-4 |

Riders on candidates other documents own are in §4. Everything else is in §2
(already here) or §5 (rejected).

## 1. Effect against the decided directions

### 1.1 `E`, `Cause` and `Exit` against `Result` and `try`

**Effect.** The error parameter is "the expected errors that can occur when
executing an effect" ([the Effect type][e-type]). Expected errors "serve a
similar purpose to checked exceptions" and are "tracked at the type level";
unexpected ones (defects) "resemble unchecked exceptions" and "Effect does not
track them at the type level" ([two error types][e-two]). A failed step skips
the rest: "the remaining computations will be skipped, and the error will be
propagated to the final result" ([expected errors][e-expected]). On defects:
"There is no sensible way to recover from defects"; the functions that catch
them "should be used only at the boundary between Effect and an external
system" ([unexpected errors][e-unexpected]).

**This is [`ERRORS_AS_VALUES`](../reference/ERRORS_AS_VALUES.md)'s model, arrived at from
the other side.** `E` is `Result(T, E)`; a defect is `panic`; the short-circuit
is `try`; `Effect.either` is unnecessary because a `Result` is a value from
the start. Effect needs a runtime to carry `E` because TypeScript's `throw` is
untyped. Yo has no `throw` after E-5.

Two differences remain.

1. **The union is inferred, and handling a member narrows it.** When "a program
   can fail with multiple types of errors, they are automatically tracked as a
   union of those error types", and after `Effect.catchTag("HttpError", …)`
   the type "has changed to only show `ValidationError`"
   ([expected errors][e-expected]). Yo's error types are nominal enums: a
   function that calls two fallible functions declares a third enum and the
   conversions, or falls to `AnyError`. FX1 teaches the one statement that holds the conversions. The
   narrowing is rejected (§5): it needs anonymous sum types.
2. **`Cause` is richer than an error value.** In v3 it was a tree of `Empty`,
   `Fail`, `Die`, `Interrupt`, `Sequential` and `Parallel`, kept so that "no
   data is lost" ([Cause][e-cause]). Yo's counterparts are three separate
   things, and that is right:

   | `Cause` | Yo after E-5 |
   | --- | --- |
   | `Fail(e)` | `.Err(e)` |
   | `Die(defect)` | `panic`: the process ends. No task-level value |
   | `Interrupt(fiberId)` | the awaiter of the handle reads `.None` (`h.join(io)`), or `TimeoutError.Aborted`; the task itself observes nothing |
   | `Sequential`, `Parallel` | `join_all` returns every child's `Result`; K1's `try_join_all` returns the first `.Err` |
   | `Exit<A, E>` ("can be thought of as `Either<A, Cause<E>>`", [Exit][e-exit]) | `Option(Result(T, E))` from a join |

   Effect 4 flattened its own tree: "`Cause<E>` has been flattened to a simple
   wrapper around an array of" reasons, `Sequential` and `Parallel` are gone,
   and the "distinction between sequential and parallel composition is no
   longer represented in the data structure" ([migration: Cause][e-m-cause]).
   The tree did not earn its keep in the library that invented it.

**What Yo gives up, stated once.** In Effect a defect ends one fiber and its
supervisor sees `Die`. In Yo a `panic` ends the process, so one request
handler's out-of-bounds index takes the server down. Catching it per task
needs unwinding, which is what E-5 deletes. The answer for a server is a
supervising process, and the docs should say so (Q8).

**Where Effect's experience bears on E-3.** The nested result. A timeout over a
fallible future is `Result(Result(T, E), TimeoutError)` in Yo, where Effect has
one union. With `From` impls for both errors, `try(try(io.await(timeout(f, d,
io))))` flattens it, and FX1 teaches the one statement that holds them. The pack should teach that
line when E-3 rewrites its error section.

### 1.2 `R`, `Context` and `Layer` against `io : Io`

**Effect.** The third parameter is "the contextual data required by the
effect to be executed" ([the Effect type][e-type]). A service is found by
a tag in a `Context`, "a Map where the keys are tags and the values are
services"; using two services makes "a Requirements type parameter of `Random |
Logger`"; providing them makes it `never`; and running an effect with one
missing is "a type-checking error" ([services][e-services]). A `Layer` is "a
blueprint for constructing" a service, there so that a service's interface
does not leak what it is built from ([layers][e-layers]).

**Yo.** A capability is a value passed as an argument: `io : Io`, an
allocator, "a closure or a record of functions" for a user capability
(`ERRORS_AS_VALUES` §1). E-6 removes the one place where Yo had a type-level
record as well, the row in `Future(T, Io)`.

| | Effect's `R` | Yo's parameter |
| --- | --- | --- |
| What names a dependency | a tag type in a union, inferred from the body | a parameter, written in the signature |
| Who supplies it | `Effect.provide` at any enclosing point, usually the edge | the caller, at every call |
| A dependency added deep in the call tree | no source edit between the use and the edge; every type on the path changes by inference | a parameter on every function on the path, or one field in a record they already pass |
| Missing dependency | a type error where the effect is run | a type error at the call that lacks the argument |
| Substituting for a test | provide a different layer | pass a different value: an `Io` decorator ([`USER_DEFINED_IO_EXECUTORS`](USER_DEFINED_IO_EXECUTORS.md) §15.4), a `&Dyn(Trait)` |
| Building a graph of services once | `Layer` composition, memoized by reference | `main` builds values in order and passes them down |
| Reading what a function can do | the `R` of its type, which a tool or a hover must print because it is inferred | the parameter list; `yo effects` |

**They overlap more than the table suggests.** An `Io` is what Effect calls a
service: an interface (`IoVTable`), found through a value, replaceable for a
test. `Io.from(&state)` over an `IoOps` impl (EX-3, planned) is
`Layer.succeed`. The difference is only who carries it: Effect's runtime, or
the argument list.

**Where Effect's experience supports Yo's side.** Three things.

1. **Effect does not put everything in `R`.** Five default services, `Clock`,
   `ConfigProvider`, `Console`, `Random` and `Tracer`, are usable everywhere,
   and a program that uses them has a `Requirements` that "remains set to
   `never`" ([default services][e-default]). The library whose central idea is
   the requirements channel judged that channel too costly for the clock and
   the console, even with inference paying for it. Yo's rule 2 ("a blocking
   syscall is not an `Io` operation") is the same judgment. What Effect has and
   Yo lacks is the list written down, which is FX6.
2. **The graph needs rules a parameter list does not.** "Layers are memoized
   using reference equality", so a layer made by calling a function twice is
   built twice ([layer memoization][e-memo]); in v3 "two `Effect.provide`
   calls with overlapping layers would silently build those layers twice", and
   v4 changed the rule and added two ways to opt out
   ([migration: layer memoization][e-m-memo]). A value built once in `main` and
   passed down has no memoization rule, because there is nothing to resolve.
3. **Effect 4 reduced the machinery.** `Runtime<R>` is gone ("you can use
   `Context<R>` instead", [migration: Runtime][e-m-runtime]). So are the
   accessor proxies that let a call skip the lookup: "In v4, accessors are
   removed", because through the proxy "generic methods lost their type
   parameters" ([migration: services][e-m-services]).

**Where it cuts against Yo.** Row three of the table. In an Effect program a
new dependency deep in the tree costs one `yield*` and one `provide`. In Yo it
costs a parameter on every signature between the use and `main`. The
mitigation is the pattern `ERRORS_AS_VALUES` §1 already names, a record:

```yo
{ String } :: import("std/string");

Db :: struct(pool_size : usize);
Mailer :: struct(sender : String);

/// What this program's request handlers are handed. Adding a service is one
/// field here and one line where `main` builds the record.
App :: struct(io : Io, db : &Db, mail : &Mailer);
```

The record is `Context` with the lookup done by the type checker. It is a
convention and needs no feature (*probe* `app`: the record, built in `main`
and lent to a handler as `&App`, checks and runs). The Kotlin document rejects
context parameters and says "Reopen only with a measured boilerplate count
after E-6"; Effect adds nothing that would reopen it sooner.

**On E-6 itself.** Effect keeps `R` on every effect type because `R` is its
only way to pass a capability. Yo passes capabilities as values, so the row
recorded the same fact a second time. Dropping it loses nothing Effect's `R`
provides. It does make the parameter list the only record, which is why FX6
asks that the record be complete.

### 1.3 Fibers, `Scope` and interruption against abort, `Drop` and scoped children

**Effect.** A fiber is "the running execution of an `Effect`". By default
"the lifetime child fibers are tied to the lifetime of their parent fiber";
the detached form is marked ("a daemon fiber continues running even if its
parent fiber is terminated"); `forkScoped` and `forkIn` tie a fiber to a
`Scope` instead ([fibers][e-fibers]). Interrupting "immediately stops the
fiber and safely runs all finalizers", and by default "the effect returned by
`Fiber.interrupt` waits until the fiber has fully terminated before resuming"
([fibers][e-fibers]). A finalizer is "guaranteed to run when the associated
scope is closed", receives the `Exit` "which represents how the scope was
closed", and finalizers are "executed in reverse order"; in
`Effect.acquireRelease` the "acquisition process is uninterruptible"
([Scope][e-scope]). A finalizer is itself an effect, so it may do I/O.

| | Effect | Yo |
| --- | --- | --- |
| Default spawn | a child of the calling fiber (`forkChild` in v4) | `io.spawn`: detached; a dropped `JoinHandle` detaches (`std/async/index.yo:235`) |
| Marked form | `forkDetach` (v4's name for `forkDaemon`) | none: the default |
| Scope-bound child | `forkScoped`, `forkIn(scope)`, `FiberSet` | `io.spawn_scoped` (AFA-4, in flight); `TaskScope` (Kotlin K1, a candidate) |
| The child cannot outlive its owner | the runtime interrupts it when the owner ends | `spawn_scoped`: a static rule, the handle is consumed on every path out of its block (the AFA-4c ruling of 2026-12-03, D3, on `v0284/afa-4c`, not on develop). K1: `Drop` aborts |
| Cancel | `Fiber.interrupt`: request, then wait for the finalizers | `h.abort()` returns at once; `io.await(h.join(io))` waits |
| What the cancelled task runs | its finalizers, which may suspend | nothing. It never resumes; the abort walk drops its live locals newest first (VERDICTS-83) |
| Cleanup | `acquireRelease`, `addFinalizer`: effects, told the `Exit` | `Drop`: synchronous, not told how the scope ended |
| Shielding | `Effect.uninterruptible`; v4's `uninterruptible` fork option | none needed: there is no point at which a task observes its own cancellation |
| A loser of a race | `raceFirst` "will not resume until the loser is cleanly terminated" ([basic concurrency][e-conc]) | `race_first`, `timeout` and `select` abort and join their losers |

**Yo's protocol is the cheaper one, and Effect shows what the dearer one
costs.** Because an Effect finalizer may suspend, interruption must wait for
it, a region must be able to refuse interruption, and v4 adds a fork option to
start a fiber uninterruptible ([migration: forking][e-m-fork]).
`USER_DEFINED_IO_EXECUTORS` D9 refuses all of it: "a cancellation the task can
catch and ignore is a second cancellation protocol beside `Drop`". Nothing in
Effect argues for reopening D9.

**What Yo gives up.** A cleanup that needs I/O does not run on abort: a
protocol's closing frame, a rollback sent over the wire, a flush. std's
pattern is the two-method resource: `close(io)` for the path that can await
and a `close_sync` that `Drop` calls (`std/net/tcp.yo:461`, `:578`;
`std/fs/file.yo:341`, `:106`). The rule that follows, worth writing into
`yo-design.instructions.md` once: **a resource whose release needs I/O is
owned by a task that is not aborted with its user.** A pool is that owner,
which is the shape of FX11.

**On supervision.** Effect and Kotlin both made the structured form the
default and the detached form the marked one. Effect 4 then renamed the forks
"for clarity" so that each name states its ownership: `forkChild`,
`forkDetach`, `forkScoped`, `forkIn` ([migration: forking][e-m-fork]). Yo's
three names already state three ownerships: `io.spawn` (nobody),
`io.spawn_scoped` (this frame), `scope.spawn` (this value). K1's Q2 asks
whether a dropped `JoinHandle` should keep detaching and recommends yes;
Effect's rename is evidence that the name matters more than the default, and
it does not change that recommendation.

**On the must-join rule.** AFA-4c's static rule and Effect's dynamic one
guarantee the same thing. The static rule is stricter where Effect is
permissive: an Effect child that is never joined is interrupted silently when
its parent ends, and a result nobody read is lost without a diagnostic. D3
reports that program at compile time. Keep it.

### 1.4 `Effect.gen` against `io.async`, `gen` and `coro`

**Effect.** "Effect offers a convenient syntax, similar to async/await, to
write effectful code using generators"; a failed step means "the generator
will stop and exit with that failure"; and generators are "an optional feature
in Effect", the other style being `pipe` ([using generators][e-gen]).

`Effect.gen` exists because JavaScript has no direct style for a user-defined
effect: `function*` and `yield*` are borrowed to get one. Yo has the direct
style natively. An `io.async` body with `io.await` and `try` is `Effect.gen`
with `yield*`, minus the wrapper:

```ts
const program = Effect.gen(function* () {
  const user = yield* getUser(id)
  const posts = yield* getPosts(user)
  return posts.length
})
```

```yo ignore
program :: (fn(id : UserId, io : Io) -> Impl(Future(Result(usize, ApiError))))(
  io.async({ id }(io : Io) => {
    user := try(io.await(get_user(id, io)));
    posts := try(io.await(get_posts(&user, io)));
    .Ok(posts.len())
  })
);
```

So `gen` and `coro` are not Yo's `Effect.gen`, and should not become it. Three
positions follow.

1. **No "everything is yieldable".** In v3, `Option`, `Either`, `Ref`,
   `Deferred` and `Fiber` were all effects and could be yielded. v4 removed
   that: "passing a `Ref` to an Effect combinator would read its value instead
   of treating the ref itself as a value", and the explicit functions "prevent
   those values from being passed accidentally"
   ([migration: yieldable][e-m-yield]). Yo's `try` already refuses to mix
   kinds (E0934), and `opt.ok_or(e)` is the explicit conversion. Keep it so.
2. **A `coro` is the one place a program can be a description.** A body that
   yields a request and receives the answer can be run by more than one
   driver: a socket, a blocking reader, a test script. That is the part of
   Effect's idea, a program as a description that something else runs, worth
   having, and it is FX7. It stays one frame deep, as `COROUTINES` §0 says.
3. **A retry policy and a sink are suspendable bodies.** Effect's `Schedule`
   "is stepped with an input value" and each step "either stops or produces an
   output together with the delay before the next step"
   ([`Schedule.ts`][e-src-schedule]): a `gen` when the input is ignored (FX2),
   a `coro` when it is read. A `Sink` consumes elements and returns a result
   and the leftovers ([Sink][e-sink]): a `coro` (FX12).

> **Feedback to COROUTINES (Q6, delegation).** In an Effect program nearly
> every line is a `yield*`: delegation is the common statement, not an
> occasional one. Q6 leaves `yield_from` to "eval evidence". If FX7 is adopted,
> protocols will be written in layers (a chunked-body reader inside a response
> reader), and each layer boundary is the six-line loop that routes arguments
> in and items out. The evidence Q6 waits for should therefore include one
> two-layer protocol task in the coroutine eval before C-4 writes the docs.
> This is a request for a measurement, not for the sugar.

## 2. Where Yo and Effect already agree

Listed so nobody proposes it again.

| Effect | Yo today | Where |
| --- | --- | --- |
| An `Effect` is lazy: "when you create an `Effect`, it doesn't run immediately" ([the Effect type][e-type]) | A future value is always cold; `io.await` or `io.spawn` starts it | `ALLOCATION_FREE_ASYNC.md` §1 |
| Run "at a single entry point" | `main :: (fn(io : Io) -> unit)` | `pack/context.md` |
| `Effect.fail`, `yield*` short-circuit, `Effect.either` | `.Err(e)`, `try`, a `Result` is a value | `ERRORS_AS_VALUES.md` §1 |
| `catchAll`, `catchTag`, `catchTags` | `match` on the error enum; `map_err`, `or_else` | `pack/context.md` |
| `Effect.die`, `orDie`; defects are not typed | `panic`; `unwrap` and `expect` are E0611 in safe files | `SAFE_MODE.md` class 1 |
| `Either` renamed `Result` in v4 ([migration: yieldable][e-m-yield]) | `Result(T, E)` | `std/prelude.yo` |
| `Data.TaggedError`, `Data.TaggedEnum`, `Data.struct` for structural equality ([Data][e-data]) | `enum`, `derive(E, Error(…))`, `derive(T, Eq(T), Hash, Clone)` | `plans/reference/DERIVE_TRAITS.md` |
| `Match.exhaustive`: a missing case means "TypeScript will produce a type error" ([pattern matching][e-match]) | `match`: E0607 names the missing case | `plans/reference/MATCH_PATTERN_MATCHING.md` |
| `Brand`, `Schema.filter` *(names from memory)* | `newtype(...)`; `Refine(T, p)`, `NonZero(T)`, proved by the verifier | `std/spec/refine.yo` |
| `Effect.fork`, `Fiber.join`, `Fiber.await`, `Fiber.interrupt` | `io.spawn`, `h.join(io)`, `h.await(io)`, `h.abort()` | `std/async/index.yo` |
| `Effect.all`, `race`, `raceFirst`, `timeout` | `join_all`, `any`, `race_first`, `timeout`, `select` | `std/async/index.yo` |
| `Effect.acquireRelease`; finalizers in reverse order; run on interruption | `Drop`, in reverse declaration order; the abort walk drops live locals | `plans/reference/VALUES_AND_OWNERSHIP.md` decision 45; VERDICTS-83 |
| `Semaphore.withPermits`: "released … even if the task fails or is interrupted" ([Semaphore][e-sem]) | `with_permit(f)`, `with_lock(f)`: a closure, no guard to forget | `std/sync/semaphore.yo`, `std/async/mutex.yo` |
| `Queue.bounded`: "`Queue.offer` suspends if the queue is full" ([Queue][e-queue]) | `Channel(T).new(capacity)`: `send` suspends, `try_send` does not | `std/async/channel.yo` |
| `Deferred`, `Latch` | `Park` and `Waker`; a `JoinHandle` for a value | `std/async/waker.yo` |
| `Stream`; `Pull` separates "done" from failure ([`Pull.ts`][e-src-pull]) | `Stream.next` yields `Option(Item)`; a failure is an item, `.None` is the end | `plans/reference/ASYNC_ITERATION_STREAM.md` |
| `Effect.sleep`; `Schedule.fixed` | `sleep`; `Interval`, anchored so it does not drift | `std/time/sleep.yo` |
| A seedable `Random` for tests | `Rng.new(seed)`, a value; its sequence is part of the contract | `std/rand.yo` |
| `Clock`, `TestClock` | `IoVTable.now` and `sleep`; a decorator today, `std/io/sim` at EX-3. FX3 is the gap | `USER_DEFINED_IO_EXECUTORS.md` §11 |
| A layer swapped for a test | A different value passed: an `Io` decorator, a `&Dyn(Trait)` | `tests/async/io-interface.test.yo` |
| `Schema.decode`, `encode` | `derive(T, ToJson, FromJson)`, `decode(T, &s)`, `s.parse(T)`. FX5 is the gap | `std/encoding/json.yo` |
| `Logger`: levels, a replaceable logger, a minimum level | `std/log`: `set_level`, `Sink`, targets, `*_lazy`, `YO_LOG` | `std/log.yo` |
| `Duration`: "non-negative spans of time" ([Duration][e-duration]) | `Duration`, signed today; the open question is `issues/fixed/stddoc-io-negative-duration-sleeps-forever.md` | `std/time/duration.yo` |
| `Effect.cached`, `once` *(names from memory)* | `Once`, `OnceLock` | `std/sync/once.yo` |
| JavaScript is single-threaded, so fibers interleave only at suspension points | One event loop per thread; "async state needs no mutexes or atomics" | `pack/context.md` |
| One version number for every package in v4 ([`MIGRATION.md`][e-migration]) | std is bundled with the compiler binary | `AGENTS.md`, "Build & test" |
| Every documented example is type-checked (`@effect/docgen`, *from memory*) | Every complete ` ```yo ` block in `docs/` is compiled by CI | `documentation.instructions.md` |

Effect's `Duration` row is one more data point for the unsigned side of the
open signedness question. It decides nothing by itself.

## 3. Candidates

### FX1. An error enum over several: one `impl` lists the conversions, and E0935 prints the line

**Effect.** The union in §1.1: a function that can fail two ways has the type
`HttpError | ValidationError` with nothing declared, and "each key is an error
type's `_tag`" in `catchTags` ([expected errors][e-expected]).

**Yo today.** A function that calls two fallible functions with different
error enums needs a third enum and one `From` impl per source. *Probe* `p4`:

```text
error[E0935]: `try` returns this `.Err` from a body whose error type is `AppError`, but the operand's
error is a `ParseError` and `AppError` does not implement `From(ParseError)`. Implement it,
`impl(AppError, From(ParseError)(from : (e -> …)))`, or convert at the call: `try(x.map_err(e => …))`.
```

The diagnostic is good and the repair is mechanical. What it costs, measured
on develop `13eb199ee` (VERDICTS-103 §3; this replaces the counts first taken
from the E-3 branch):

- std has **27** signatures returning `Result(_, AnyError)`, in 5 files
  (`http/client.yo` 12, `http/server.yo` 6, `crypto/tls.yo` 5, `fs/file.yo` 2,
  `http/wire.yo` 2). Of those, **2** bodies `try` two or more typed enums
  (`_connect` and `TlsStream.connect`, both `NetError` and `IoError`); 4 more
  cross a second enum by boxing their own error by hand.
- std has **8** hand-written error-to-error `From` impls: six into `AnyError`
  by boxing, one three-arm `AnyError` from `_TlsIoError`, and one wrapper
  (`_TlsIoError` from `IoError`). A wrapper-shaped variant, the shape a
  derive would need, occurs once in std, privately.
- `ERRORS_AS_VALUES` amendment 5 wants "typed errors at E-3 where one existing
  error enum covers a function". The functions no single enum covers are the
  ones this candidate is for, and what sent them to `AnyError` was declaring
  the composite enum and its `Display`, not the `From` lines.

**Decided (VERDICTS-103).** No `derive`. The enum lists its conversions in one
written `impl` statement, which compiles today (VERDICTS-103 *probe* `q2`):

```yo ignore
AppError :: enum(Parse(e : ParseError), Net(e : NetError), Timeout);
impl(AppError, From(ParseError)(from : (e -> .Parse(e))), From(NetError)(from : (e -> .Net(e))));
```

A wrong variant is E0601 at the constructor, a variant that gains a field is
E0603 at the written `.Parse(e)`, and a missing conversion is E0935 at the
`try`, which prints the complete line when exactly one variant holds the
operand's error. The statement is the list Q1 asked for. A `From` derive fails
the admission test of the closed derive list (VERDICTS-103 §2): the written
impl is in the caught class, not the silent one.

**Superseded proposal, kept as the record.** A derive rule for `From` on an
enum. Each listed type must be the payload of exactly one single-field variant.

```yo
{ Display } :: import("std/fmt");
{ Error } :: import("std/error");

ParseError :: enum(Empty);
derive(ParseError, Error(.Empty => `empty input`));
NetError :: enum(Down);
derive(NetError, Error(.Down => `network down`));

AppError :: enum(Parse(e : ParseError), Net(e : NetError), Timeout);
derive(AppError, Error(.Parse => `parse: ${e}`, .Net => `net: ${e}`, .Timeout => `timed out`));
derive(AppError, From(ParseError, NetError));

parse :: (fn(s : &str) -> Result(i32, ParseError))(
  cond((s.len() == usize(0)) => .Err(.Empty), true => .Ok(i32(1)))
);
fetch :: (fn(n : i32) -> Result(i32, NetError))(
  cond((n > i32(0)) => .Err(.Down), true => .Ok(n))
);

run :: (fn(s : &str) -> Result(i32, AppError))({
  n := try(parse(s));
  m := try(fetch(n));
  .Ok(m)
});
```

*Probe* `p5`: this file, with a 30-line `__derive_from` rule written in the
probe itself, checks, compiles and prints `error: net: network down` and
`error: parse: empty input`. A listed type that no variant holds is E1101
with the rule's message. The rule needed no pragma and no compiler change: it
reads `Type.get_enum_variants(T)` and returns one `impl` with one `From(S)`
body per listed type.

- **The list is written, not inferred.** `From(ParseError, NetError)` names
  what converts. A variant that happens to hold one value does not become a
  conversion because of its shape (Q1).
- **Handling stays a `match`.** There is no narrowing. A caller that handles
  `.Net` and passes on the rest returns a different enum, or the same one.
- **Verifier.** The generated `from` is a constructor call, inside the subset
  E-1v already walks for `try`.
- **`AnyError`.** One blanket impl, `impl(generic(E : Type), where(E <: (Error,
  Clone)), AnyError, From(E)(…))`, would replace E-3's per-enum impls. *Probe*
  `p6b`: the declaration is accepted and `try` does not find it. That is the
  shape of the open
  `issues/fixed/2026-12-01-a-generic-impl-never-matches-when-the-receiver-does-not-bind-a-trait-argument.md`
  (the matcher fix planned beside G-2, v0.2.88). Until then E-3's per-enum
  impls are right. E0935 also prints `AnyError` as `Box(Dyn(Display, ,
  Clone))`, the printer defect of
  `issues/2026-11-23-e0623-at-a-template-part-names-append-to-and-prints-dyn-with-an-empty-slot.md`
  at one more site.

**Where it lands (FX1-a, v0.2.87).** `src/evaluator/builtins/try.yo`'s
`_require_from`: E0935 prints the whole `impl` line for a wrapper variant,
suggests adding a variant to an enum with none, and prints the boxing line
for `AnyError`. `yo explain E0935` leads with the wrapper and the one
statement. `docs/*/ERROR_HANDLING.md` gains "One error enum over several",
the pack one line, `tests/try.test.yo` a two-source case. FX1-b (v0.2.89, on
the v0.2.88 seed that carries the generic-impl matcher fix): the blanket
`AnyError` impl lands beside the six per-enum ones, with the `<:` witness
member call fix it needs, and E0935's boxing line goes; the six were deleted
in v0.2.90, on the v0.2.89 seed that carries the witness-member fix, and
`tests/try.test.yo` converts each of the six through the blanket alone.

**Cost.** S: about 40 lines of diagnostics, docs and a test (VERDICTS-103 §5).

**Recommendation (superseded by VERDICTS-103): adopt, in v0.2.85 beside E-4c/d.** It is the smallest thing
that keeps E-3's "typed where possible" from sliding to `AnyError` at every
boundary. **What would decide it:** Q1, and a count on the merged E-3 of
`Result(_, AnyError)` signatures in std whose body calls functions of two or
more typed enums.

### FX2. A retry policy is an iterator of delays: `Backoff` and `retry`

**Effect.** A `Schedule` is "an immutable value that describes a scheduled
pattern for executing effects" ([scheduling][e-sched]). `Effect.retry` "takes
an effect and a `Schedule` policy, and will automatically retry the effect if
it fails", and when "the maximum retries are exhausted and the effect still
fails, the failure is propagated" ([retrying][e-retry]). Policies compose: `union`
"recurs if either schedule wants to continue, using the shorter delay",
`intersect` "only if both … using the longer delay", `andThen` runs "the first
one fully, then switching to the second", and `jittered` applies "a random
delay within a specified range" ([schedule combinators][e-sched-comb]). The
module exported 101 constants in v3 and exports 30 in v4, where the three
combinators are `min`, `max` and `concat` (`grep -c '^export const'` on each
branch's `Schedule.ts`; the correspondence of the names is inferred).

**Yo today.** No retry helper and no backoff type: `grep -rniE 'retry|backoff'
std` finds comments only. The loops are written by hand:

- `src/main.yo:3466`, `_remove_batch_artifact`: eight attempts, a pause that
  doubles from 25 ms, `sleep_blocking`.
- `std/http/client.yo:683`: one retry on a stale pooled connection.
- [`PACKAGE_SOURCES_AND_MIRRORS`](PACKAGE_SOURCES_AND_MIRRORS.md) stage 1
  (v0.2.85) specifies "one retry with backoff on a failed fetch".

`Interval` (`std/time/sleep.yo`) covers the fixed-period repeat.

**The observation.** Effect needs `Schedule` as a type with its own algebra
because JavaScript has no lazy iterator with adapters that an `await` can sit
between. Yo has one. **A policy that ignores its input is an
`Iterator(Item := Duration)`**, and the combinators are the adapters std
already has:

| `Schedule` | Yo |
| --- | --- |
| `recurs(n)` | `.take(n)` |
| `andThen` | `.chain(other)` |
| `intersect` (longer delay), `union` (shorter) | `.zip(other)` then `max`, `min` |
| `modifyDelay` | `.map(f)` |
| `whileOutput` | `.take_while(f)` |
| `spaced(d)` | `Interval`; as a policy, a three-line iterator that yields `d` |
| `exponential(base)`, `jittered` | `Backoff`, below: the only new type |
| `Effect.repeat(policy)` | `for(policy, d => { work(); io.await(sleep(d, io)); })` |

**Proposed** (`std/async/retry`, no compiler change):

```yo ignore
{ Backoff, retry, retry_if } :: import("std/async/retry");

// 100 ms, 200 ms, 400 ms, … capped at 5 s, each jittered, at most 6 delays (7 attempts).
base := Backoff.exponential(Duration.from_millis(i64(100))).capped(Duration.from_secs(i64(5)));
policy := base.jittered(Rng.new(seed)).take(usize(6));

page := try(io.await(retry(policy, { url, io }() => fetch(url.as_str(), io), io)));
```

| Member | Meaning |
| --- | --- |
| `Backoff.exponential(base)` | an endless `Iterator(Item := Duration)`: `base`, `2·base`, `4·base`, … |
| `.capped(max)` | no delay above `max` |
| `.jittered(rng)` | each delay drawn uniformly below its nominal value; the `Rng` is a value the policy owns, so a test seeds it |
| `retry(delays, op, io)` | await `op()`; on `.Err`, take the next delay, sleep, try again; when the delays end, resolve to the last `.Err` |
| `retry_if(delays, op, keep_going, io)` | the same, and stop at once on an error for which `keep_going(&e)` is false |

```yo ignore
retry :: (
  fn(
    generic(T : Type, E : Type, I : Type, Fut : Type),
    delays : I,
    op : Impl(Fn() -> Fut),
    io : Io,
    where(I <: Iterator(Item := Duration), Fut <: Future(Result(T, E)))
  ) -> Impl(Future(Result(T, E)))
);
```

*Probe* `p2d`: `Backoff` as a 12-line struct with an `Iterator` impl, and
`retry` with this signature in today's two-argument spelling, check, compile
and run (`ok 42 after retries`, three failures then a success, through
`.take(usize(5))`). Two things the probe found:

- The natural signature, `op : Impl(Fn() -> Impl(Future(Result(T, E))))`, is
  rejected: the binder under the future stays abstract. Filed as
  `issues/fixed/2026-12-03-a-binder-under-the-future-result-of-a-closure-parameter-stays-abstract.md`
  (S2). The form above, with the future as a binder bounded in `where`, is
  the workaround and the probe uses it. Fixed in v0.2.96: the natural
  signature works.
- An `op` that borrows a local (`{ &mut left }() => …`) cannot be captured by
  the retry's future: E0909, correctly. An attempt owns what it needs or
  shares it through an `Rc`.

**With generators (G-1, v0.2.87; std may write `gen` from G-4, v0.2.89).** A
policy of the user's own is a `gen` block, and `retry` does not change:

```yo ignore
// Wait 1, 1, 2, 3, 5, … units, at most `limit` times.
fibonacci :: (fn(step : Duration, limit : usize) -> Impl(Iterator(Item := Duration)))(
  gen({ step, limit }() => {
    mut(a) := i64(1);
    mut(b) := i64(1);
    mut(n) := usize(0);
    while(n < limit, {
      yield(Duration.from_nanos(step.as_nanos() * a));
      next := (a + b);
      a = b;
      b = next;
      n = (n + usize(1));
    });
  })
);
```

*Without G-1:* everything above the `gen` block ships; a user-written policy is
a struct with an `Iterator` impl, as `Backoff` is.

**With coroutines (C-1, v0.2.89), only on demand.** Effect's `In` parameter
lets a policy read each failure. The Yo form is a `coro` whose resume argument
is the error and whose yield is the delay; completing means "stop":

```yo ignore
// A 429 carries the server's own delay; anything not transient ends the retry.
http_policy :: (fn() -> Impl(Coroutine(&HttpError)(Yield := Duration, Return := unit)))(
  coro((first : &HttpError) => {
    mut(wait) := Duration.from_millis(i64(100));
    mut(e) := first;
    while(e.is_transient(), {
      d := match(e.retry_after(), .Some(server) => server, .None => wait);
      wait = Duration.from_nanos(wait.as_nanos() * i64(2));
      e = yield(d);
    });
  })
);
```

C16 accepts it: each error is read before the next `yield`, the shape of
`COROUTINES` §2's `controller`. It needs a third driver, `retry_with(policy,
op, io)`. *Without C-1:* `retry_if`'s predicate covers "stop on this error",
which is most of the use; a delay that depends on the error is the hand-written
loop. Build the `coro` driver when a caller needs it.

**Not proposed.** A `Schedule` type; a blocking twin of `retry` (a `for` over
the policy with `sleep_blocking` is four lines and would be a colour twin,
`GENERATORS` §12); cron expressions.

**Where it lands.** `std/async/retry.yo`; `docs/*/ASYNC_AWAIT.md`; one pack
line. `src/` may use it at once: it is plain std with no new builtin.

**Cost.** S. *Judgment:* 150 lines with tests. The jitter range and whether
`Backoff` is `Copy` are the PR's to settle.

**Recommendation: adopt, in v0.2.85**, in time for the fetch retry that is
already specified. **What would decide it:** Q2 (is "an iterator of delays"
the model, with no `Schedule` type).

### FX3. A clock read beside a timer goes through `io`

**Effect.** Under `TestClock` the clock "does not progress on its own" and
"only moves forward when we adjust it manually"; when it moves, "any effects
scheduled to run at or before that time will execute"
([TestClock][e-testclock]). It works because every sleep, timeout and schedule
in the library reads the one `Clock` service. A single read of the system
clock would break the test that depends on it.

**Yo today.** The design is already better placed than Effect's: the clock is
an entry of the interface (`IoVTable.now`, `std/prelude.yo:14159`, "the loop's
monotonic clock"), and EX-3 plans "a deterministic simulation executor in
`std/io/sim` (virtual time, a seeded schedule)". But **nothing calls the
entry.** `grep -rn 'vtable\.\*\.now' std src` is empty. std code that holds an
`io` and needs the time reads the system clock:

- `std/time/sleep.yo:117`, `:136`: `Interval` computes each wait as `due`
  minus `Instant.now()`, then sleeps through `io`.
- `std/http/client.yo:347`: an idle connection is stamped with
  `Instant.now()`, and the stamp is later compared against an idle limit.

Under a virtual-time `Io` those two clocks disagree. An `Interval` would tick
on virtual sleeps measured against real time, and a pooled connection would
never go stale however far the test advanced the clock. Nothing fails today,
because no simulation executor exists yet. EX-3's acceptance is "the async
suites pass unchanged on the simulation executor", and these sites would
either fail it or, worse, pass by accident.

**Proposed.**

```yo ignore
// std/time/instant.yo: the time `io`'s timers are measured against.
impl(
  Instant,
  now_on : (fn(io : Io) -> Self)(…) // `std/sys/clock`'s wrapper of `io.vtable.*.now(io.ctx)`
);
```

- **The rule**, one sentence in `yo-design.instructions.md`: *a time that is
  compared with, or subtracted from, what an `io` timer waits on is read from
  that `io`.* `Instant.now()` stays what rule 2 made it, a blocking syscall
  for code with no loop, and stays right for a benchmark.
- **The sites.** The three above change to `Instant.now_on(io)`.
- **The gate.** One more rule in `scripts/check-io-guard-rails.sh`, beside
  the `io.vtable` one: `Instant.now()` inside a std function that has an `io`
  parameter is listed for review.

**Where it lands.** `std/sys/clock.yo`, `std/time/instant.yo`, three call
sites, one script. No compiler change: the entry and the native
implementation exist. *(verify)* that the native `now` and `Instant`'s
representation share an epoch, or `now_on` converts.

**Interaction.** It amends nothing. Rule 2 says which operations take `io`;
this says which clock std reads when it already has one. It is a
precondition of EX-3 that EX-3 does not list.

**Cost.** S.

**Recommendation: adopt, in any release before EX-3**; it is a filler. **What
would decide it:** the name (Q3). Q4 is the related choice EX-3 must make:
whether virtual time moves only when the test says so, as in Effect, or also
by itself when every task is parked on a timer.

### FX4. Bounded fan-out: `map_concurrent(items, limit, f)`

**Effect.** Every collection combinator takes `concurrency: number |
"unbounded" | "inherit"`; a number is how one "can control how many effects run
concurrently", and the default is sequential ([basic concurrency][e-conc]).
`Effect.forEach(urls, fetch, { concurrency: 8 })` is, *judgment*, the most
used concurrency feature of the library, because "fetch these 500 things, 8 at
a time" is the common real task.

**Yo today.** `join_all` takes handles that are already spawned, so every task
runs at once (`std/async/index.yo:110`). There is no bound, and no async
semaphore to build one from (`std/sync/semaphore.yo` blocks the thread; the
`std/async` twin does not exist). The one fan-out in the compiler,
`src/build-runner.yo:2864`, spawns everything and joins. K1's `TaskScope` adds
ownership and still no bound.

**Proposed**, as two functions over K1's scope:

```yo ignore
{ map_concurrent, try_map_concurrent } :: import("std/async");

// At most 8 fetches in flight. Results in input order. The first `.Err` aborts
// and joins the ones running, starts no more, and is the result.
pages := try(io.await(try_map_concurrent(urls, usize(8), { io }(url : String) => fetch(url, io), io)));
```

| Function | Result |
| --- | --- |
| `map_concurrent(items, limit, f, io)` | `ArrayList(Option(T))` in input order, `.None` for an aborted child: `join_all`'s contract |
| `try_map_concurrent(items, limit, f, io)`, for a child that yields `Result(U, E)` | `Result(ArrayList(U), E)`: `try_join_all`'s contract |

- **Implementation.** A `TaskScope`, a cursor into `items` and a wait on any
  child (`_wait_any`'s shape): spawn until `limit` are running, wait, collect,
  spawn the next. No semaphore is needed, and none is proposed.
- **Abort.** The scope is a local of the combinator's own future, so aborting
  the caller aborts every child in flight. That is K1's invariant, inherited.
- **Why functions and not a `limit` on the scope.** A scope with a limit would
  have to queue cold futures of different types (a `BoxFuture` each) and say
  who starts them. The function has one closure type and starts each child
  itself (Q6).
- **Not `"inherit"`.** Effect's third option reads the limit from the
  surrounding fiber's context. That is ambient state (§5).
- **`f`'s type** is written with the future as its own binder, for the reason
  given under FX2.

**Where it lands.** `std/async/index.yo`, after K1. `Stream.map_concurrent`
is the same loop over a stream's `next` and belongs to FX12.

**Cost.** S–M. *Judgment:* 150 lines over K1.

**Recommendation: adopt, in the release that lands K1.** If K1 is declined,
the functions can be written on `_Scoped` and `_wait_any` inside
`std/async/index.yo`, but then they are the only owning combinator over a
run-time count, which is the argument for K1 itself. **What would decide it:**
K1, and Q6.

### FX5. A decode error says where; one representation for a serialized enum; refinements at the boundary

**Effect.** "A schema is an immutable value that describes the structure of
your data"; decoding is "parsing data from external sources where you have no
control over the data format"; and "schemas should be defined such that encode
+ decode return the original value" ([Schema][e-schema]). A failed decode
reports a path: the default formatter prints `└─ ["name"]` then `└─ is
missing`, the array formatter gives `{ _tag: 'Missing', path: [ 'name' ],
message: 'is missing' }`, and the `{ errors: "all" }` option exists "to list
all errors" ([error formatters][e-schema-err]). A union is discriminated by a
`_tag` field, the same field `Data.TaggedEnum`, `catchTag` and `Match.tag`
read ([Data][e-data], [pattern matching][e-match]).

**Yo today.** `derive(T, ToJson, FromJson)` and `decode(T, &s)` exist
(`std/encoding/json.yo:1932`, `:1975`). Three gaps:

1. **No path.** *Probe* `p3`: decoding
   `{"name":"a","servers":[{"port":80},{"port":"eighty"}]}` into a struct that
   holds an `ArrayList` of structs prints

   ```text
   error: JSON error: expected a number
   ```

   The error is `JsonError.Other(msg)` (`json.yo:1627`). Which number, in a
   200-line document, is for the reader to find.
2. **No enums.** Both rules stop at `derive(ToJson) supports structs only
   (enum representation is not decided yet)` (`json.yo:1913`, `:1937`).
3. **Refinements stop at the edge.** `std/spec/refine.yo` has `NonZero(T)`
   and `check_non_zero(x) -> Option(NonZero(T))`, and no refinement type
   implements `FromJson`. A decoded struct holds a plain `i32`, and the fact
   the verifier wants is re-established by hand after the decode.

**Proposed**, in three independent steps.

*Step 1 (S): the path.* One variant, and the derive wraps each field's and each
element's failure in it:

```yo ignore
JsonError :: enum(
  // …the six variants of today…
  /// A failure below this value. `path` is a JSON Pointer (RFC 6901) to it,
  /// the form `JsonValue.pointer` already reads.
  At(path : String, cause : Box(Self))
);
```

```text
error: at /servers/1/port: expected a number
```

*Step 2 (S–M): enums.* Internally tagged, the tag's field name given at the
derive, unit-only enums as strings:

```yo ignore
Shape :: enum(Circle(r : f64), Rect(w : f64, h : f64));
derive(Shape, ToJson(tag : "kind"), FromJson(tag : "kind"));
// {"kind":"Circle","r":1.5}        {"kind":"Rect","w":2,"h":3}

Level :: enum(Low, High);
derive(Level, ToJson, FromJson);
// "Low"
```

This is the decision the two `comptime_assert`s are waiting for, and Effect is
the evidence for it: one field, the same in errors, data, schemas and matching,
is what lets a value go to the wire and back without a per-type convention.
serde's default (externally tagged, `{"Circle":{"r":1.5}}`) is the other
candidate; it needs no field name and nests one level deeper for every enum
(Q5).

*Step 3 (S): refinements decode.* `impl(generic(T : Type), where(T <:
FromJson), NonZero(T), FromJson(…))` through `check_non_zero`, and the same
for the other families. A field typed `port : NonZero(u16)` then fails the
decode with a located error, and code after the decode has the fact with no
`assumed()`. Effect's `Schema.filter` validates and forgets. Here the checked
predicate is one the verifier already knows, which Effect cannot offer.

**Not proposed.**

- **A schema value.** In Effect the schema is a run-time value because a
  TypeScript type is erased. In Yo the type is available at compile time
  (`TypeInfo`), so the description is the type, and each product is a derive
  rule: `ToJson`, `FromJson`, later a `JsonSchema` for an API description (§4).
- **Listing every error**, yet. It changes `FromJson`'s one-error result into
  an accumulator. Do it when FX9 needs it, where "three variables are missing"
  is the message a user wants.
- **Transformations** as a combinator. A type whose wire form differs from its
  value implements the two traits by hand.

**Where it lands.** `std/encoding/json.yo`; `docs/*/DERIVE_TRAITS.md`. The
module is `unstable`, so the new variant is allowed. `std/encoding/toml.yo`
has no typed decode today and gains one only if FX9 reads files.

**Cost.** M in all; S for step 1 alone.

**Recommendation: adapt; step 1 first.** It is the one a user meets on their
first malformed input. **What would decide it:** Q5 for step 2.

### FX6. Name the ambient set, then let `yo effects` report it

**Effect.** The five default services of §1.2: usable anywhere, absent from
`R`, each replaceable (`Effect.withClock`, `withConsole`, `withRandom`, …),
and listed on one page ([default services][e-default]).

**Yo today.** `ERRORS_AS_VALUES` describes "explicit interface values (`io :
Io`, allocators by argument, no ambient authority, `yo effects`)", and plans a
`CAPABILITIES.md` at E-5 saying "a callee cannot use what it was not handed".
Two things in the tree are outside those sentences, both by decided design:

- **Rule 2's set.** `println`, `std/env`, `Instant.now`, `sleep_blocking`,
  the thread's `rand_*` generator, `std/log`'s level and sink, `exit`: any
  function may call them.
- **`Thread(T).spawn` hands its body an `Io`** and takes none, so a function
  that holds no `Io` can get one. *Probe* `p1`: a `peek :: (fn() -> usize)`
  that reads a file through a spawned thread compiles and runs, and

  ```text
  $ yo effects p1.yo
    main: (none)
    peek: (none)
  ```

Neither is a bug. The gap is that the set is not written down, and that
`yo effects` reads signatures only. E-6 makes that matter more: with the row
gone from `Future`, the parameter list and this tool are the whole record.

**Proposed**, in two steps; the options and the reasoning are in
`issues/fixed/2026-12-03-what-may-a-function-with-no-io-parameter-still-do.md`.

1. **The list (S, at E-5).** `CAPABILITIES.md` carries the ambient set as a
   closed table, with `Thread(T).spawn` in it, and its sentence becomes "a
   callee cannot use the event loop, an allocator or a user capability it was
   not handed".
2. **The report (M, after 0.3).** `yo effects` gains ambient kinds per
   function (`stdout`, `env`, `clock`, `rand`, `log`, `exit`, `thread`),
   computed over bodies by the reach walk D1 already has
   (`src/evaluator/effects/mutation-summary.yo`) from a tag on the std
   functions that are the leaves.

```text
$ yo effects p1.yo
  main: ambient(stdout, thread)
  peek: ambient(thread)
```

- **It is a report, not a type-system feature.** No signature changes and no
  program is rejected. A model or a reviewer can ask "is this function pure"
  and get an answer that was checked.
- **Not proposed:** threading a `Clock`, `Env` or `Console` value through the
  tree (Effect, with inference to carry it, chose not to), or making
  `Thread(T).spawn` take an `io` as a permit (it breaks sync programs that use
  threads for CPU work, the pack's own example, and closes one row of an open
  table).

**Cost.** S for the list; M for the report.

**Recommendation: adopt the list at E-5; the report after 0.3.** **What would
decide it:** Q7, before E-5 writes the page.

### FX7. Two drivers for a request/response `coro`

*Needs C-1 (v0.2.89); proposed for C-4 (v0.2.90). Nothing ships before C-1.*

*Coordinator ruling, 2026-12-09:* `run`, `drive` and `script` go in `std/coroutine` with C-4. A general Effect-style runtime (a `Program`/`Layer` library with inferred requirements) is not std and not planned: it would bring back the second error and async mechanism E-5 removed.

**Effect.** An effect is a description, and a runtime runs it. A test swaps the
runtime's services and runs the same description: no socket, no clock
([default services][e-default], [TestClock][e-testclock]).

**Yo today.** A protocol is written inside an `io.async` body and can be
tested only against an `Io`: a real socket pair, or a decorator that scripts
the peer (the decorator row of `USER_DEFINED_IO_EXECUTORS` §3). `COROUTINES` §1 already has the
other shape, `handshake`: a `coro` that yields the line to send and receives
the peer's reply, with no `io` in it. C-4 plans to rewrite `std/http/wire.yo`
that way. What is missing is the pair of functions that run such a body.

**Proposed** (`std/coroutine`, about 40 lines):

```yo ignore
// Production: each request is sent and its reply awaited.
session := io.await(drive(handshake(user), greeting, { io }(line : String) => exchange(line, io), io));

// A test: the replies are a list. No socket, no decorator, no event loop.
session := run(handshake(`ada`), `220 ready`, script([`250 ok`, `235 ok`]));
```

| Function | Meaning |
| --- | --- |
| `run(co, first, answer)` | resume `co` with `first`; for each `.Yielded(req)`, resume with `answer(req)`; return the `.Complete` value. `answer : Impl(FnMut(req : Req) -> Resp)` |
| `drive(co, first, answer, io)` | the same loop with `answer(req)` awaited: `answer : Impl(Fn(req : Req) -> Fut)`, `Fut <: Future(Resp)` |
| `script(replies)` | an `answer` that returns the next element and panics when asked for one more |

- **This is the colour-twin problem solved once per protocol.** The protocol
  is written one time, with no colour. `run` and `drive` are the twin, forty
  lines for all protocols, where today each protocol is the twin
  (`GENERATORS` §12).
- **It stays one frame.** A protocol made of sub-protocols writes the
  delegation loop by hand until Q6 is decided (the note in §1.4).
- **`drive` holds the coroutine across awaits.** A `coro` value is an
  ordinary movable value (C8), so it is a local of the `io.async` frame.
  `COROUTINES` Q7 (`io.await` inside a `coro` body) is not needed and not
  touched.
- **Not an effect system.** The request type is the protocol's own. There is
  no universal operation enum in std and none is proposed: that would be the
  handler mechanism `COROUTINES` §0 excludes, rebuilt in user space.

**Cost.** S, after C-1.

**Recommendation: adopt with C-4**, so that the first coroutine std writes
(`wire.yo`) is driven by named functions and tested without a socket. **What
would decide it:** C-1 landing, and whether `wire.yo`'s rewrite needs
delegation.

### FX8. `Redacted(T)`

**Effect.** `Config.redacted` reads a sensitive value, "ensuring it is
protected when logged" ([configuration][e-config]). `Redacted` is a wrapper
whose printed form hides its content.

**Yo today.** Nothing: `grep -rniE 'redact|secret\(' std` is empty. A token is
a `String`, `derive(T, Debug)` prints it, and `${cfg:?}` in a log line leaks
it. The compiler handles `GITHUB_TOKEN` itself from v0.2.85
(`PACKAGE_SOURCES_AND_MIRRORS` stage 1).

**Proposed.**

```yo ignore
{ Redacted } :: import("std/redacted");

Settings :: struct(host : String, token : Redacted(String));
derive(Settings, Debug);

// `${settings:?}` prints the host and `<redacted>`.
header := `Bearer ${settings.token.expose()}`; // the one spelled-out read
```

- `Redacted(T).new(v)`, `expose(self : &Self) -> &T`. `Display` and `Debug`
  print `<redacted>`. `Clone` and `Eq` when `T` has them.
- **No `ToJson` impl**, so `derive(Settings, ToJson)` is a compile error at
  the field: a secret is serialized by a line that says so.
- `FromJson` and `FromString` forward to `T`: a secret is read like any value.

**Cost.** S, about 50 lines.

**Recommendation: adopt, in any release.** **What would decide it:** nothing
but priority.

### FX9. A typed configuration read from the environment

**Effect.** "We describe the configuration data using an instance of
`Config<A>`"; the default provider "retrieves configuration data from
environment variables"; `withDefault`, `nested` and `all` combine; a missing
value is reported by name ("Expected HOST to exist in the process context");
and a test replaces the source with `ConfigProvider.fromMap`
([configuration][e-config]).

**Yo today.** `env.var(name)` returns `Result(String, VarError)`, one variable
at a time (`std/env.yo`). The compiler has 59 `env.var(` calls in `src/`, each
parsed where it is read. `std/encoding/toml.yo` and `std/cli/arg-parser.yo`
cover files and flags.

**Proposed** (after FX5 and FX8):

```yo ignore
Settings :: struct(host : String, port : u16, timeout_ms : Option(u64), token : Redacted(String));
derive(Settings, FromEnv(prefix : "APP")); // APP_HOST, APP_PORT, APP_TIMEOUT_MS, APP_TOKEN

settings := try(Settings.from_env()); // Result(Settings, ConfigError)
fixture := try(Settings.from_vars(&vars)); // a test: `&HashMap(String, String)`, no process state
```

- Each field is parsed with `FromString`. An `Option` field may be absent.
- **`ConfigError` lists every missing and every unparsable variable**, not the
  first. This is where FX5's deferred "all errors" belongs.
- The source is an argument (`from_vars`), so a test never calls `set_var`.
  `from_env` is `from_vars` over `env.vars()`, and is in FX6's ambient table
  under `env`.

**Cost.** M: the derive rule, the error type, docs.

**Recommendation: adopt later, on a user.** The compiler's own 59 reads are
flags, not a configuration struct, and would not use it. **What would decide
it:** a server or a tool in the example repositories that reads more than
five variables.

### FX10. `Batcher(K, V)`: lookups made in one loop turn become one call

**Effect.** A request "describes one logical piece of work without performing
it" ([`Request.ts`][e-src-request]), and a `RequestResolver` describes "how to
collect request entries, group them into batches, run backend work, and
complete each waiting entry" ([`RequestResolver.ts`][e-src-resolver]). The
website's example turns one call per item into a fixed number of calls
([batching][e-batching]).

**Yo today.** Nothing. A single-threaded loop makes it a small library: every
`load` made before the loop next turns can be seen together, with no lock.

**Proposed** (`std/async/batch`):

```yo ignore
users := Batcher(UserId, User).new({ io }(ids : ArrayList(UserId)) => fetch_users(ids, io));

// Called from 200 tasks in one turn: one `fetch_users` call with 200 ids, deduplicated.
user := io.await(users.load(id, io));
```

`load` parks the caller and records the key; the first `load` of a turn
schedules one flush (`yield_now`); the flush calls the resolver once and wakes
each waiter with its value. Deduplication is by key (`K <: (Eq(K), Hash)`). A
cache with a time to live is a second type over the same waiter list, and
single-flight ("one fetch per key in flight, every caller awaits it") is that
type with a zero lifetime.

**The coroutine twin (C-1, v0.2.89).** A computation written as a `coro` that
yields each key and receives its value can be batched with no async at all: a
runner resumes N coroutines to their first yield, resolves the N keys in one
call, and resumes each. It is Haxl's shape *(from memory)* and is noted for
completeness. *Without C-1,* and for async callers in any case, the `Batcher`
above is the form.

**Cost.** M. It parks tasks, so it is written once on AFA-8's park.

**Recommendation: adopt later, on demand.** No program in the tree makes
N+1 lookups. **What would decide it:** a database client or an RPC client in
the example repositories.

### FX11. `Pool(T)`

**Effect.** "A `Pool<A, E>` acquires resource-backed values with a scoped
effect, lets fibers borrow them with `get`, can invalidate broken values, and
releases all acquired values when the pool scope closes"
([`Pool.ts`][e-src-pool]).

**Yo today.** One pool, private to its user: `HttpClient` keeps idle
keep-alive transports with a `max_idle` and a staleness rule
(`std/http/client.yo:294`, `:345`).

**Proposed.** The same mechanism under a name, borrowed through a closure as
`with_lock` is:

```yo ignore
pool := Pool(Conn).new(usize(8), { io }() => connect(addr, io));

rows := try(io.await(pool.with({ io }(c : &mut Conn) => c.query(sql, io), io)));
pool.invalidate_idle(); // drop what is parked
```

- **The pool is the owner §1.3 asks for.** A borrower that is aborted drops
  its borrow; the connection is not released with I/O on the abort path. The
  pool marks it broken and closes it later, from a task that is not being
  aborted.
- An item that failed is invalidated by the closure's `Result`, which the pool
  sees because the failure is a value (E-5).

**Cost.** M.

**Recommendation: adopt later, when a second user appears** (a database
driver). Extracting it from `HttpClient` alone would be an abstraction with
one caller. **What would decide it:** that second user.

### FX12. `Stream.merge` and time-based operators; a `Sink` is a `coro`

**Effect.** A `Stream` "can emit zero or more values" ([Stream][e-stream]). A
`Sink<A, In, L, E, R>` consumes elements, and `L` is for "leftover elements,
if any, that are not consumed" ([Sink][e-sink]). The operator count is in the
hundreds *(from memory)*.

**Yo today.** The `Stream` trait with `map`, `filter`, `filter_map`, `take`,
`skip`, `for_each`, `collect` (`std/async/stream.yo`). No way to combine two
streams, no operator that involves time, no sink. Async generators are
deferred (`GENERATORS` Q9, G-6).

**Proposed**, in the order a user would miss them:

1. **`merge(a, b)`** (S): items from either, in arrival order. It is `select`
   in a loop, and the one operator a user cannot write without scoped
   children.
2. **`map_concurrent(limit, f)`** (S, with FX4): the bounded fan-out over a
   stream.
3. **`timeout_each(d)`, `debounce(d)`, `chunks_within(n, d)`** (M): the ones
   with a clock in them. They read it through `io` (FX3).
4. **A sink is a `coro`** (C-1, v0.2.89). `Coroutine(Option(In))(Yield :=
   unit, Return := Tuple(A, Option(In)))`: resumed with `.Some(x)` for each
   element and `.None` at the end, it yields to ask for the next and completes
   with its result and the leftover. One driver feeds a stream into it:

   ```yo ignore
   (header, rest) := io.await(s.feed(parse_header(), io));
   ```

   *Without C-1:* `for_each` and `collect`, as today. No `Sink` type is
   proposed with or without it.

**Not proposed.** Chasing Effect's operator list. A stream operator in Yo is a
struct and an impl until async generators exist, so each one is paid for.
After G-6 an operator is a body of a few lines and the question can be asked
again.

**Cost.** S for `merge`; M for the rest.

**Recommendation: adopt later**; `merge` when the HTTP server's keep-alive
work ([`ASYNC_DEADLINE_COMBINATOR`](ASYNC_DEADLINE_COMBINATOR.md)) or a
watcher needs two sources. **What would decide it:** a caller.

## 4. Riders on candidates other documents own

| Effect | Owner | What Effect adds |
| --- | --- | --- |
| `Effect.addFinalizer`: a cleanup that is told the `Exit` and may do I/O ([Scope][e-scope]) | Zig Z1, `defer` and `errdefer` | Two data points. `errdefer` is the finalizer that reads the `Exit`. And a `defer` body inside an `io.async` body should be allowed to `io.await`: it then covers the graceful close on every exit that is not an abort, which `Drop` cannot. On abort it does not run and `Drop` does. Z1's test list already names "`await` inside the scope" |
| `FiberSet`, `FiberMap`, `FiberHandle` ([`FiberSet.ts`][e-src-fiberset]) | Kotlin K1, `TaskScope` | `FiberSet` is K1 with the `supervisorScope` policy fixed: one fiber's "success or failure does not interrupt the other fibers". `FiberHandle` (at most one task, a new one replaces and aborts the old; *from memory*) is the shape of a debounced or restartable job: a 30-line type over K1, on demand |
| `Effect.forkChild` as the default | Kotlin K1's Q2 | §1.3: evidence for naming ownership, not for changing the default |
| `Schedule`'s `Out` used for logging each attempt (`tapOutput`) | FX2 | `retry`'s closure can log; no hook is proposed |
| Log annotations and spans ([logging][e-logging]) | `std/log` | `annotateLogs` "propagate[s] to all logs generated within nested or downstream effects" through fiber-local context, which §5 rejects. The part that needs no context: key and value fields on a line (`Sink.write_line` takes a rendered `&String` today, `std/log.yo:122`), and a span as a value whose `Drop` logs its duration. S each, on demand |
| A `JsonSchema` derived from a `Schema` | `DERIVE_TRAITS.md` | A third derive rule over the same `TypeInfo` as `ToJson`: an API or tool description that cannot drift from the type. On demand; FX5 step 2 first, because it fixes what an enum looks like on the wire |
| `Arbitrary` from a `Schema` | Rust T4, the fuzzing harness | `derive(T, Arbitrary)` over a seeded `Rng` is the generator half of a property test. Yo has the other half in a stronger form (the verifier); rank it below T4 |
| `Effect.partition`, `validate` *(names from memory)*: collect every failure | Rust S1, iterator adapters | `Iterator.partition` exists. `collect` into `Result(ArrayList(T), E)` (stop at the first `.Err`) is the missing adapter, and is Rust's |
| Tracing ([tracing][e-tracing]) | `USER_DEFINED_IO_EXECUTORS` §3, the decorator row | A decorator `Io` already sees every operation and can time it with no change to the program: Yo's tracer for I/O. An application span is the value in the logging row |

## 5. Rejected

| Effect feature | Why not |
| --- | --- |
| `Effect<A, E, R>` as the type of every computation | A sync function is a function and an async one returns a cold future. Wrapping both in one description type is what a language without typed errors or lazy futures needs. Yo can express the type ([`HIGHER_KINDED_TYPES`](../reference/HIGHER_KINDED_TYPES.md) landed) and std chose not to build on it ([`FUNCTOR_APPLICATIVE_MONAD`](../reference/FUNCTOR_APPLICATIVE_MONAD.md): "No HKT traits") |
| The `R` channel, `Context`, `Tag`, `Layer`, `ManagedRuntime` | §1.2. A dependency is an argument; a graph of them is built in `main`. Effect's own default services, memoization rules and v4 removals are the evidence |
| An inferred error union, and narrowing by `catchTag` | Needs anonymous sum types and a signature that is computed, where "every function writes its full signature" (`yo-syntax`). FX1 takes the boilerplate; the declared enum stays |
| `Cause` as a tree; `sandbox`; `catchAllDefect` | §1.1. A defect is `panic`; an interruption is not a value the task sees; v4 flattened the tree and removed `catchSomeDefect` ([migration: error handling][e-m-err]) |
| Fiber-local context: `FiberRef`, v4's `Context.Reference`; `concurrency: "inherit"`; `annotateLogs` | Dynamic scoping: a value read from whichever fiber happens to be running. `ALLOCATOR_PLACEMENT.md` §0 deleted the same property from allocators and the IO plan from the event loop. v4 kept the mechanism and renamed it ([migration: FiberRef][e-m-fiberref]) |
| Interruption that runs effectful finalizers; `uninterruptible` regions; `disconnect` *(from memory)*; `Fiber.interrupt` that waits | `USER_DEFINED_IO_EXECUTORS` D9, and §1.3 for the price. `abort()` then `join` is the composition, as D9 says |
| `Scope` as a first-class value with a run-time list of finalizers | A stored cleanup closure with `mut` captures is second-class (decision 38 A, the reason Z1 is a statement and not a std type). `Drop` order is static and the abort walk is generated from it |
| Supervision by default: every fork is a child of the forking fiber | Ownership is in the name (§1.3). `io.spawn` detaches, as Tokio's does, and std is aligned to Rust |
| `STM`; v4's `TxRef` and `Effect.tx` | On one loop a section with no `await` in it is already atomic, which is the pack's "async state needs no mutexes or atomics". STM's remaining feature, a transaction that retries when what it read changes, is a wait on a cell: a `Watch(T)` over `Park`, on demand. Across threads the answer is `Mutex`. v4 itself dropped the `STM` type for transactional references read inside one combinator ([`TxRef.ts`][e-src-txref]) |
| `pipe`, and every function in data-first and data-last form | Two spellings of each call. Methods chain; "one canonical spelling" |
| `Effect.gen` as do-notation; "everything is yieldable" | §1.4. The direct style is native, and v4 withdrew the second half |
| `Schema` as a run-time value with its own AST | FX5: the type is the description and derive rules are the products |
| `Schedule` as a type with four parameters and its own combinators; `Cron` | FX2: an iterator of delays. v4 cut the module from 101 exports to 30. A cron parser is a package |
| A `Sink` type | FX12: a `coro` |
| `Match`, `Data`, `Brand`, `Either`, `Option`, `Chunk`, `HashMap`, `Equal`, `Hash` | §2: the language has each. They exist in Effect because TypeScript has none of them |
| Metrics: `Counter`, `Gauge`, `Histogram` ([metrics][e-metrics]); an OpenTelemetry exporter | A package. A counter is an integer. What std owes is the hook, and the decorator `Io` (§4) is it |
| `Micro`, the small second runtime | Gone from `main`, where a minimal program "bundles to 7.1 kB" ([`MIGRATION.md`][e-migration]). Do not ship two runtimes |
| `ExecutionPlan`: fall back through a list of providers, each a layer | Built on `Layer`. The Yo form is a `for` over the candidates with FX2's `retry` inside |
| Async `Semaphore`, `PubSub`, `SubscriptionRef`, dropping and sliding queues, `KeyedPool`, `RcRef` | Not rejected for cause. Each is a `std/async` twin of something, and `GENERATORS` §12 counts those (T_m is 2). std gains one when a program in the tree needs it, never as a set |
| RPC, cluster, workflow, SQL and AI packages; the platform packages | An ecosystem, not a std |

## 6. Lessons that are not features

- **Effect 4 is Effect removing its own cleverness, and each removal points
  where Yo already is.** Six removals: the cause tree became a list;
  `Runtime<R>` was deleted; values stopped being implicitly effects; `STM`
  gave way to plain transactional references; the second runtime (`Micro`) was
  dropped; `Schedule` went from 101 exports to 30. Two renames: the forks now
  say what owns the fiber, and `Either` became `Result`. A design that its
  authors simplify after years in production is evidence for the simpler
  design.
- **The ambient set is a decision to write down.** The library organized
  around tracking requirements exempts five services and lists them. Yo
  exempts a set of its own and has not listed it (FX6).
- **A test clock is all or nothing.** It is only as good as the least careful
  clock read in the library. The time to route every read is before the
  simulation executor exists (FX3).
- **One convention for a tagged value pays everywhere.** `_tag` is the same
  field in an error, a data type, a schema and a match. Yo's `enum` is that
  convention inside the language; its serialized form should be one
  convention too (FX5, Q5).
- **A library's surface follows its host language's gaps.** About half of
  Effect's modules (`Option`, `Match`, `Data`, `Equal`, `Brand`, `Either`,
  `Duration`) supply what TypeScript lacks. An audit that counted modules
  would overstate what Yo is missing, which is why §2 is long and §3 short.
- **Structured concurrency, again.** Kotlin's document drew the lesson; Effect
  confirms it and adds that the names should say who owns the task.

## 7. Suggested order, and the open questions

| Order | Candidate | Why first |
| --- | --- | --- |
| 1 | FX1, one `impl` over several error enums and a complete E0935 (VERDICTS-103) | time-sensitive: E-3 and E-4 are choosing between typed errors and `AnyError` now |
| 2 | FX2 `Backoff` and `retry` | prototyped; a consumer is specified for v0.2.85 |
| 3 | FX6 step 1, the ambient list | one table; E-5 writes the page it belongs in |
| 4 | FX3 clock through `io` | three call sites; must precede EX-3 |
| 5 | FX8 `Redacted(T)` | 50 lines; the compiler starts handling a token in v0.2.85 |
| 6 | FX5 step 1, the path | the first thing a user of `decode` hits |
| 7 | FX4 `map_concurrent` | with K1 |
| 8 | FX7 `run` and `drive` | with C-4 |

FX5's steps 2 and 3, FX6's report and FX9 to FX12 wait for their triggers.

| | Question | Recommendation |
| --- | --- | --- |
| **Q1** | FX1: does `derive(E, From(A, B))` list its sources, or convert from every single-field variant? | **Answered:** the sources are listed, in a written `impl`; no derive (VERDICTS-103). The blanket `AnyError` impl stands, in v0.2.89 |
| **Q2** | FX2: is a retry policy an `Iterator(Item := Duration)`, with no `Schedule` type and no blocking `retry`? | Yes to both. The adapters are the algebra; the input-reading form is a `coro`, built on demand |
| **Q3** | FX3: the name, and is it an amendment to rule 2? | `Instant.now_on(io)`. Not an amendment: rule 2 says which operations take `io`, this says which clock std reads when it holds one. Write the sentence into `yo-design.instructions.md` |
| **Q4** | EX-3's virtual time: moved only by the test (Effect's `TestClock.adjust`), or also by itself when every task is parked on a timer (Tokio's paused clock, *from memory*)? | Both, auto-advance by default. Effect's manual model forces fork, adjust, join into every timed test. Auto-advance makes `io.await(sleep(d, io))` in a test take no time and need no ceremony; `sim.advance(d)` remains for a test that must observe an intermediate state |
| **Q5** | FX5: a serialized enum is internally tagged with a named field (`FromJson(tag : "kind")`), or externally tagged as serde's default? | Internally tagged; the field name is required at the derive and has no default; a unit-only enum is a string. One convention, visible at the type |
| **Q6** | FX4: two functions over K1's scope, or a `limit` on the scope? | Functions. A limited scope must queue erased cold futures and say who starts them |
| **Q7** | FX6: does `CAPABILITIES.md` state the ambient set, with `Thread(T).spawn` in it? | Yes, as a closed table, at E-5. Do not close the thread door alone; the report comes after 0.3 |
| **Q8** | §1.1: per-task isolation of a `panic` stays out? | Yes. It needs unwinding. Say in `ERROR_HANDLING.md` that a panic ends the process and that a server is supervised from outside. Reopen with a server user who cannot accept that |
| **Q9** | §1.4: should the coroutine eval include a two-layer protocol before Q6 (delegation) is decided? | Yes, one task. It is the only evidence that bears on Q6, and it costs one row |

## Found while probing

| Finding | Probe | Severity | Issue |
| --- | --- | --- | --- |
| A binder under the future result of a closure parameter stays abstract: `f : Impl(Fn() -> Impl(Future(Option(T), Io)))` awaits to `Option(T)` even when the instance has `T = i32`. Blocks the natural signature of `retry` (FX2) and `map_concurrent` (FX4); a `where`-bounded binder for the future works. **Fixed in v0.2.96.** | `m2`–`m6` | S2 | `issues/fixed/2026-12-03-a-binder-under-the-future-result-of-a-closure-parameter-stays-abstract.md` |
| The ambient set is unnamed, and `Thread(T).spawn` grants an `Io` to a function that holds none | `p1` | a design question | `issues/fixed/2026-12-03-what-may-a-function-with-no-io-parameter-still-do.md` |

## Sources

Read 2026-12-03. Effect documentation (v3; each page notes that v4 exists):
[the Effect type][e-type], [two error types][e-two],
[expected errors][e-expected], [unexpected errors][e-unexpected],
[Cause][e-cause], [Exit][e-exit], [services][e-services], [layers][e-layers],
[layer memoization][e-memo], [default services][e-default], [fibers][e-fibers],
[basic concurrency][e-conc], [Scope][e-scope], [scheduling][e-sched],
[schedule combinators][e-sched-comb], [retrying][e-retry], [Stream][e-stream],
[Sink][e-sink], [Schema][e-schema], [error formatters][e-schema-err],
[configuration][e-config], [batching][e-batching], [TestClock][e-testclock],
[using generators][e-gen], [Data][e-data], [pattern matching][e-match],
[Duration][e-duration], [Queue][e-queue],
[PubSub](https://effect.website/docs/concurrency/pubsub/),
[Deferred](https://effect.website/docs/concurrency/deferred/),
[Semaphore][e-sem], [logging][e-logging], [tracing][e-tracing],
[metrics][e-metrics]. Not found: a page on the interruption model
(`/docs/concurrency/interruption-model/` is a 404) and a page on STM.

The repository, <https://github.com/Effect-TS/effect>, branch `main` (4.x) and
branch `v3`: [`MIGRATION.md`][e-migration]; `migration/cause.md`,
`forking.md`, `layer-memoization.md`, `yieldable.md`, `error-handling.md`,
`runtime.md`, `fiberref.md`, `services.md`; the module doc comments of `Schedule.ts`,
`RequestResolver.ts`, `Request.ts`, `Pool.ts`, `FiberSet.ts`, `Latch.ts`,
`Pull.ts`, `Scope.ts`, `TxRef.ts`, `ExecutionPlan.ts` on `main` and of `STM.ts`
on `v3`; and the two directory listings of `packages/effect/src`, which show
that `STM.ts`, `Micro.ts`, `FiberRef.ts`, `Either.ts` and `RuntimeFlags.ts`
exist on `v3` and not on `main`.

## Maintenance

As for the Rust, Zig, Jai and Kotlin documents: an adopted candidate moves
into the plan that lands it, with a dated pointer here; a rejected one moves to
§5 with the reason; the *(verify)* and *(from memory)* marks are re-checked
before any PR acts on them. The two in-flight branches cited (`v0284/afa-4c`,
`v0284/e3c-net`) are re-read against develop once they merge.

[e-type]: https://effect.website/docs/getting-started/the-effect-type/
[e-two]: https://effect.website/docs/error-management/two-error-types/
[e-expected]: https://effect.website/docs/error-management/expected-errors/
[e-unexpected]: https://effect.website/docs/error-management/unexpected-errors/
[e-cause]: https://effect.website/docs/data-types/cause/
[e-exit]: https://effect.website/docs/data-types/exit/
[e-services]: https://effect.website/docs/requirements-management/services/
[e-layers]: https://effect.website/docs/requirements-management/layers/
[e-memo]: https://effect.website/docs/requirements-management/layer-memoization/
[e-default]: https://effect.website/docs/requirements-management/default-services/
[e-fibers]: https://effect.website/docs/concurrency/fibers/
[e-conc]: https://effect.website/docs/concurrency/basic-concurrency/
[e-scope]: https://effect.website/docs/resource-management/scope/
[e-sched]: https://effect.website/docs/scheduling/introduction/
[e-sched-comb]: https://effect.website/docs/scheduling/schedule-combinators/
[e-retry]: https://effect.website/docs/error-management/retrying/
[e-stream]: https://effect.website/docs/stream/introduction/
[e-sink]: https://effect.website/docs/sink/introduction/
[e-schema]: https://effect.website/docs/schema/introduction/
[e-schema-err]: https://effect.website/docs/schema/error-formatters/
[e-config]: https://effect.website/docs/configuration/
[e-batching]: https://effect.website/docs/batching/
[e-testclock]: https://effect.website/docs/testing/testclock/
[e-gen]: https://effect.website/docs/getting-started/using-generators/
[e-data]: https://effect.website/docs/data-types/data/
[e-match]: https://effect.website/docs/code-style/pattern-matching/
[e-duration]: https://effect.website/docs/data-types/duration/
[e-queue]: https://effect.website/docs/concurrency/queue/
[e-sem]: https://effect.website/docs/concurrency/semaphore/
[e-logging]: https://effect.website/docs/observability/logging/
[e-tracing]: https://effect.website/docs/observability/tracing/
[e-metrics]: https://effect.website/docs/observability/metrics/
[e-migration]: https://github.com/Effect-TS/effect/blob/main/MIGRATION.md
[e-m-cause]: https://github.com/Effect-TS/effect/blob/main/migration/cause.md
[e-m-fork]: https://github.com/Effect-TS/effect/blob/main/migration/forking.md
[e-m-memo]: https://github.com/Effect-TS/effect/blob/main/migration/layer-memoization.md
[e-m-yield]: https://github.com/Effect-TS/effect/blob/main/migration/yieldable.md
[e-m-err]: https://github.com/Effect-TS/effect/blob/main/migration/error-handling.md
[e-m-runtime]: https://github.com/Effect-TS/effect/blob/main/migration/runtime.md
[e-m-services]: https://github.com/Effect-TS/effect/blob/main/migration/services.md
[e-m-fiberref]: https://github.com/Effect-TS/effect/blob/main/migration/fiberref.md
[e-src-schedule]: https://github.com/Effect-TS/effect/blob/main/packages/effect/src/Schedule.ts
[e-src-request]: https://github.com/Effect-TS/effect/blob/main/packages/effect/src/Request.ts
[e-src-resolver]: https://github.com/Effect-TS/effect/blob/main/packages/effect/src/RequestResolver.ts
[e-src-pool]: https://github.com/Effect-TS/effect/blob/main/packages/effect/src/Pool.ts
[e-src-fiberset]: https://github.com/Effect-TS/effect/blob/main/packages/effect/src/FiberSet.ts
[e-src-pull]: https://github.com/Effect-TS/effect/blob/main/packages/effect/src/Pull.ts
[e-src-txref]: https://github.com/Effect-TS/effect/blob/main/packages/effect/src/TxRef.ts
