# What to take from Silk: adoption candidates checked against the tree

> **Trued 2026-12-22 (backlog cleanup, against `origin/develop` `3a4b8df9ab`):** Of the candidates, SK10 (`yo test --timeout`) has landed (v0.2.93); nothing else here has. SK4's census ("count in v0.2.92") is on no roadmap row, and v0.2.92 was published with no result in the tree. SK13 and UNISON UN18 are one item (`issues/2026-12-17-an-unused-import-is-not-reported.md`).

> **Read 2026-12-22 ([`VERDICTS-128`](../verdicts/VERDICTS-128-the-0-3-x-series.md)):** there is no v0.4.x. A slot below written "0.4", "0.4 or later" or "0.5+" is not a release: the item is unscheduled until [`ROADMAP`](../ROADMAP.md) names it, and a slot written "0.3.1" or "0.3.x" is the study's suggestion. The language is never frozen (`AGENTS.never-freeze`): a change that had to land "before the freeze or in 0.4" lands in any release, under the roadmap's rule for a breaking change.

**Status:** BACKLOG — research (Fable, 2026-12-17); nothing here is adopted until the maintainer decides each item. Written at the maintainer's request (an audit of Silk, "especially its effect system"). Path: `plans/backlog/SILK_ADOPTION_CANDIDATES.md`.

**Fact base.** Silk: the documentation at <https://silklang.org> as served on 2026-12-17 (it describes the dev build `0.1.0-dev.123+2a50c925bba0` of 2026-12-09, the newest on the releases page) and `silk-lang/silk` at `2a50c925bba0`. Yo: develop `2849db18a4` with the seed v0.2.89 (the study was checked on that tree; nothing is rewritten for later ones).

The Silk member of the candidate catalogues
([`RUST_ADOPTION_CANDIDATES.md`](../archive/RUST_ADOPTION_CANDIDATES.md),
[`ZIG_ADOPTION_CANDIDATES.md`](../archive/ZIG_ADOPTION_CANDIDATES.md),
[`KOTLIN_ADOPTION_CANDIDATES.md`](KOTLIN_ADOPTION_CANDIDATES.md),
[`EFFECT_TS_ADOPTION_CANDIDATES.md`](EFFECT_TS_ADOPTION_CANDIDATES.md)), with
the same filter (§0 of the Rust document) and the same discipline: every idea
ends with a verdict and a slot, and the catalogue is pull-only
(`plans/README.md`). Silk names its three sources as Effect, Rust and
Zig, so most of it has been weighed already. This study repeats none of that:
where a Silk idea is another catalogue's, the row says "rider on" and adds
only what Silk's version changes. The riders are K6 (a task that reaches a
blocking await), K5 (a discarded value), K1 (`TaskScope`), FX2 (`Backoff`), FX3
(the clock through `io`), FX6 (the ambient list), RO13 (`pure` as a computed
verdict), RO14 (literals checked at compile time), RO16 (the latency budget),
UN8 (tests selected and cached), Z2 (error return traces), AU11 (a kept
capability) and EX-3 (`std/io/sim`). *Judgment* marks an assessment.

**Rulings respected.** Errors are values (`ERRORS_AS_VALUES.no-handlers`,
`ERRORS_AS_VALUES.try`). A function leaves only through its own `return`. A
future's type has no effect row (`ERRORS_AS_VALUES.future-no-row`). A handler
is a trait value passed by argument, and a computation that must be resumed
is a `coro` (`LEXICAL_HANDLERS` M1 to M8). A panic ends the process. No macros
(`REMOVE_MACROS.D1`). A creation without an allocator argument uses the
global allocator (`ALLOCATOR_PLACEMENT.global-default`). Async is one event
loop per thread and a started task never migrates. Explicit over implicit.
Verification overhead does not gate a feature. No backward-compatibility
scaffolding. The language is never frozen (`AGENTS.never-freeze`), so a slot
below is an order of work. Yo does not call its design
"algebraic effects", and neither does this study.

**Sources and their limits.** The list is at the end. Four limits:

- **No Silk program was run.** The toolchain was not installed. Every claim
  about Silk's behaviour, and every number about its speed, is its
  documentation's.
- **The documentation describes two generations of one feature.** The tour
  and the language reference put the logger in the requirement row
  (`? &mut Logger`). The README, the std reference and the repository's
  rule pages make it an ambient service (`pub ambient service Logger default
  WarningsToStderr`), and `RUNTIME-004` still lists "logger" among the things
  the language never supplies. This study follows the newer text (§3.2, E6).
- **Two pages disagree on test caching.** The website's testing page says
  "Test results are never reused" and "Cached is always 0 in this release".
  The repository's `reference/testing.md` marks TEST-008 (a passed test is
  not repeated while its code and inputs are unchanged) "Confirmed", and the
  README shows a cached rerun. SK9 is written from TEST-008 and says so.
- **Silk is alpha and changes daily** (thirty dev builds between 2026-11-20
  and 2026-12-09). Each reference page ends with an "Open questions" list of
  places where the compiler departs from the page; where a claim below rests
  on such a place, it is quoted.

Every "Yo today" claim was checked on `origin/develop` `2849db18a4` by
reading the tree. A claim marked **measured** comes from a probe run with the
released `yo 0.2.89` (14 probe files in
`~/Workspace/Yo-wt/v0273/fable/silk-probes/yo/`, with a `RESULTS.txt`) or
from one of two censuses over an export of that commit (`silk-probes/census/`).
The compiler was not built and `yo verify` was not run.

## 0. The verdict

- **Silk's effect system is not an effect-handler system, and nothing in it
  resumes.** It is three separable things: (1) a lazy `Effect` value that
  `run` executes; (2) two declared rows on that value, the failures it may
  raise (`! A | B`) and the services it needs (`? &S | &mut T`), with row
  variables for generic code; (3) suspension without a colour, where "can
  park" is a property the compiler computes over the whole program. It is
  Effect's `Effect<A, E, R>` compiled statically, with Rust's borrows on the
  providers.
- **All three stay rejected as language features.** Yo decided each one:
  errors are `Result` values and `try` marks every propagation; a capability
  is a parameter and a handler is a trait value; a future's type has no row;
  `io.await` marks every point where another task may run. Silk removes the
  objection that Effect needs an interpreter. The objections that remain do
  not depend on a runtime: a second kind of function (683 of the 2,172
  function declarations in Silk's own documentation are `effect fn`), a
  second generics system for rows, propagation that is not marked at the
  call, a provider chosen away from the call, and interleaving points that no
  longer show in the body (§3).
- **Silk moved toward Yo on four points where Effect differs from Yo.** A
  function's rows are written, never inferred. A cleanup that runs on
  cancellation may not wait. The logger, the tracer and the meter are
  ambient. A trap ends the process and nothing catches it (§3.5).
- **Silk solves three problems Yo still has, and the study measured each.**
  A helper function may suspend (Yo: its `io.await` blocks, and `yo check`
  accepts it, `p5`). One combinator serves sync and suspending callbacks (Yo:
  7 twinned combinators, 201 lines, and 2 twinned modules, 2,092 lines). No
  capability is written at a call (Yo: `io` is an argument 168 times in `std/`
  and 482 times in `src/`). The colour counts are where they were at the
  v0.2.82 candidate, so the condition left for reopening the question
  ("unless colouring duplication grows", measured by GENERATORS §12) has not
  fired (§3.3).
- **What transfers from the effect system is its checks, not its types.**
  Silk proves `NonParking` for finalizers, for callbacks that hold a borrow
  and for the program entry; K6 plans the same proof for task bodies only
  (SK1). Silk's ambient operations may only observe: they return `()`, cannot
  fail and cannot wait. That is the line RO13's `pure` verdict needs through
  Yo's ambient table (SK2). Silk warns when a function asks for `&mut` and
  only reads (SK3).
- **Outside effects, the gaps are small and concrete.** `main` cannot return
  a `Result`, so `try` stops one frame short of the entry (SK5, **measured**).
  A test that never returns hangs `yo test` (SK10, **measured**). An await
  nothing can complete hangs the program (SK6, **measured**). An unused import
  is silent (SK13, **measured**).
- **22 candidates, one row each** (§4): 6 adopt, 8 riders, 2 investigate,
  6 rejected. The effect system's thirteen mechanisms are judged one by one
  in §3.2: four rejected whole, three split (the type rejected, a check
  taken), five already in Yo or planned, one taken. §2 lists 13 more things
  as already matched.

The ranked top five (§7 has the order and the first steps):

| # | Candidate | Why it ranks here | Slot |
| --- | --- | --- | --- |
| 1 | **SK1.** A task body, a `Drop` body and a closure-door callback may not reach a blocking await (rider on K6) | The one bug class Silk's effect analysis rejects and Yo accepts in silence (`p5`). It needs no syntax, and K6 already owns the walk; Silk adds the two roots K6 leaves out | 0.3.1, with K6 |
| 2 | **SK5.** `main` may return `Result(unit, E)` | Errors are values everywhere except the entry: every program writes a wrapper and a `match` to use `try` at all. It relaxes a rejection, so it breaks nothing | 0.3.1 |
| 3 | **SK10.** `yo test` bounds each test's run | A test that never returns stops the run with no verdict. An agent's loop then waits on its own timeout and learns nothing | v0.2.93 (a CLI flag; no surface) |
| 4 | **SK12.** `yo check --replay`, with a differential mode | FL-1 makes the resident checker the default loop, and an open issue already shows it disagreeing with the cold check. Silk ships the oracle as a command | 0.3.x, with FL-1 |
| 5 | **SK3, SK13.** Two warnings: `&mut` asked for and only read; an unused import | "The signature is the capability list" is as exact as the weakest access a signature could have asked for. The first also gives the verifier a smaller frame | 0.3.1 |

## 1. Silk in brief

All **read** on 2026-12-17.

- **The pitch.** "Working with agents is all about clear contracts. … Every
  effect function states what it returns, how it can fail and what it
  touches, down to the allocator." A systems language with no collector,
  whose compiler is written in Silk and builds itself twice with identical
  output on every change. Its sources: Effect ("typed errors, services and
  effects"), Rust ("every value has an owner and every borrow has a
  lifetime") and Zig ("explicit about system resources", "a fast, incremental
  compiler").
- **Effects.** `effect fn charge(amount: i32) -> i32 ! Declined ? &mut
  Logger` declares the success type, the failure row and the requirement
  row. Calling it builds an `Effect` value and runs nothing; `run` executes
  it. `fail` raises a typed failure. A `service` is an interface that may
  appear in a requirement row, and `Effect.provideMut(&mut p)` supplies a
  provider and removes the entry. §3 has the detail.
- **Ownership.** One owner per value; `&` and `&mut` borrows; named lifetimes
  (`'a`, and `'env` on an Effect). A move of a non-`Copy` local is written:
  `move tea` (OWN0003 without it).
- **Memory.** "Silk has no implicit global heap." Every std operation that
  acquires storage is an `effect fn` with `? &mut Allocator` that can fail
  with `OutOfMemoryError`. `Box`, `List`, `Shared` (single-threaded shared
  ownership, reached only through `with` and `withMut` callbacks), `Arc`,
  `Arena`.
- **Types.** `struct`, scalar `enum(R)`, nominal `union` with named-field
  variants, and anonymous structural unions `A | B` with implicit widening.
  Interfaces with static dispatch, `&any I` for dynamic dispatch, generics
  specialized per use.
- **Concurrency.** Cooperative fibers on one thread, as std code over a
  compiler-provided `Execution` package; structured (a finished task's
  children are cancelled); native threads and a work-stealing pool beside
  them.
- **Compile time.** `static if`, `static for`, reflection over fields and
  variants, package parameters, a build graph written in Silk
  (`src/tasks.silk`).
- **Tools.** `silk check` (the tour shows a 93-line program with 143 loaded
  modules failing in 0.23 s), `build`, `run`, `dev`, `test`, `format`, `doc`,
  `doctest`, `pack`, `change`, `lsp`. Stable diagnostic codes in five families
  (LEX, PAR, MOD, SEM, OWN). LLVM by default; a second backend writes
  WebAssembly directly and runs the playground in a browser. Every host
  builds for every target.
- **Documentation.** <https://silklang.org/llms.txt> lists one Markdown file
  per page and `llms-full.txt` holds all of them (7.9 MB, 547 std modules).
  The repository's `reference/` states each rule with an id, a status, a
  boundary, its diagnostics and its evidence (`EFF-001`, `SERV-009`,
  `TEST-008`).
- **Status.** Alpha: "APIs will change rapidly before 1.0".

## 2. Where Yo and Silk already agree

Listed so nobody proposes it again.

| Silk | Yo today | Where |
| --- | --- | --- |
| A failure is a typed value in the signature; the caller declares it or handles it | `Result(T, E)`; `try`; E0617 on a dropped `Result` (**measured**, `p1b`) | `ERRORS_AS_VALUES.try`; `docs/en-US/ERROR_HANDLING.md` |
| A trap (overflow, a bad index, division by zero) is fatal, "bypass[es] `catch` … finalizers and Drop hooks", and ends the process | `panic` ends the process in every thread; traps at every `-O` | `SAFE_MODE.traps`; VERDICTS-121 Q1 |
| A dependency is a value the caller supplies, and a test supplies a stand-in | A capability is a parameter: `io : Io`, an `Allocator`, a trait value | `docs/en-US/CAPABILITIES.md` |
| `&S` against `&mut S` in a requirement decides what a provider's operation may do | "The receiver kind is part of the interface": `self : &Self` or `self : &mut Self` | `docs/en-US/CAPABILITIES.md`, "Handlers" |
| A service's implementation is chosen at specialization; `&any I` is the dynamic form | `where(H <: Tr)` and `Impl(Tr)` are specialized; `Dyn(Tr)` is the erased form | `docs/en-US/TRAIT_OBJECTS.md` |
| An optional service, `? &Option<&S>` | An optional handler is a parameter of type `Option(&mut Dyn(Tr))` (**measured**, `p4`) | `tests/` (no feature) |
| Two providers of one service are told apart by a `role` | Two parameters | — |
| A cancelled fiber stops where it is parked; its live locals are dropped; a finalizer that may wait does not run | An aborted task never resumes; the abort walk drops its live locals newest first; `Drop` is synchronous | `USER_DEFINED_IO_EXECUTORS` D9; VERDICTS-83 |
| `Shared<T>` is reached only through `with` and `withMut` callbacks; no guard value | Closure doors, not guards: `with`, `with_mut`, `with_lock`, `with_read`, `with_write`, `with_permit` | `std/sync/refcell.yo`, `std/sync/mutex.yo`, `std/sync/rwlock.yo`, `std/async/mutex.yo` |
| `Transferable` and `Concurrent` are checked properties of a type | `Send` and `Sync`, with a standing TSan proof | `plans/reference/PARALLELISM_RULES.md` |
| Every error code is documented and stable | `yo explain E0xxx` (104 codes in `yo explain --list`); a text census on `2849db18a4` finds every code of `src/diagnostics.yo` named under `tests/` | `src/diagnostics.yo`, `tests/cli-cases/` |
| A test that traps does not stop the others; a selection that matches no test fails | **Measured**: `p6` (the third test runs after the second traps) and `--test-name-pattern zzzzz` (rc 1, "matched no test") | `src/cli.yo` |
| The documentation is served as plain text for a model | `yo context` and `pack/context.md` | `docs/en-US/CONTEXT.md` |

Also the same: a canonical formatter with no options; a toolchain version
pinned per project (`silk-version`, `.yo-version`); no compatibility shims
before 1.0 (Silk's "green-field policy" is Yo's rule in other words); a
compiler that must rebuild itself to a fixpoint.

## 3. The effect system

### 3.1 What it is

**Declared.** An `effect fn` writes three things after its parameters: `->
A`, `! E` and `? R`. A plain `fn` may declare neither row (SEM0062) and may
not `fail` (SEM0063).

```silk
effect fn roll(sides: u32) -> u32
  ! NoSides
  ? &mut Random {
  if sides == 0 {
    fail NoSides {}
  }
  let face = (run Random.next()) % sides + 1
  run Effect.log("rolled {face}\n", &.{ face })
  return face
}
```

**Checked, not inferred, at a function.** "Each failure of `e` must be
declared by the enclosing `effect fn` or handled first. Otherwise it is
SEM0066", and SEM0071 says the same for a requirement. A declared row is an
upper bound (EFF-009). Only an `effect { … }` block and an effect lambda
infer their rows ("The failure row is the union of the block's `fail`
payloads and the failures of its `run`s").

**Run.** "Calling an `effect fn` does not run it." The arguments are
evaluated at the call and the body at `run`, and `run` "executes exactly one
Effect layer" (EFF-003). An Effect is a value: bound, passed, returned,
stored through a type parameter. A plain `fn` may `run` only a closed Effect,
one whose two rows are empty (EFF-006). An unrun Effect, or a non-unit `run`
result, cannot stand as a statement (SEM0087).

**Handled.** A failure is handled by a combinator over the Effect value,
never by a block that receives a continuation: `Effect.catchAll(e, h)`,
`Effect.catch<S>(e, h)` (which removes `S` from the row: `! Without<E, S> |
F`), `Effect.mapError`, `Effect.result(e)` (which turns the outcome into a
`Result<A, E>` value), `Effect.retry`, `Effect.ensuring`. A requirement is
discharged the same way: `Effect.provide(e, &p)`, `provideMut`,
`bindRequirementOwned`, `provideEffect`, each returning an Effect whose row
is `? Without<R, S>`. Provision "is lazy, lexical, and applies to one Effect
layer" (SERV-009).

**Composed.** Sequencing joins rows: `! E | F` and `? R | S`. Generic code
abstracts over them. A failure row is an ordinary type parameter, a
requirement row is a row parameter, and three constraint forms relate rows:

```silk
effect fn withCounter<'env, A, E, ? R>(
  body: once Effect<'env; A ! E ? R>,
  counter: &'env mut Counting,
) -> A
  ! E
  ? Without<R, Counter> where &'env mut Counting provides Counter from R {
  return run Effect.provideMut<Counter>(move body, move counter)
}
```

**Classified.**

| Question | Silk's answer |
| --- | --- |
| Algebraic (a handler resumes the computation)? | No. `fail` "never completes normally", a handler runs after the failed Effect has ended, and a service operation returns to its call. There is no continuation value |
| Capability passing? | Yes, by type and through the row, not through the argument list. A requirement entry is a borrowed service; the provider is found by its service type (and `role`) in the enclosing rows and provisions |
| Row-typed? | Yes, twice. Failure rows are structural unions of types with subtraction (`Without`). Requirement rows are sets of `(service, role, access)` with row variables, subtraction, and `in` and `provides … from` constraints |
| Async | No colour. Suspension is "a `run` whose Effect can suspend", and "an ordinary `fn` may `run` an Effect with empty failure and requirement rows. If that Effect parks, the whole call chain parks with it." The compiler computes which executables can park (`Intrinsic.NonParking` is its negation) |
| Errors | The failure row. Traps are outside it |
| Purity | No purity notion. Because the clock, randomness, files, the environment and the allocator are services, an empty requirement row says a function reaches none of them; the ambient services (E6), `unsafe` and traps are outside that statement |
| Generics | Row parameters, plus three invocation modes on the Effect type (`Effect`, `mut Effect`, `once Effect`) that mirror `fn`, `mut fn` and `once fn` |

### 3.2 Mechanism by mechanism

Thirteen mechanisms, each against Yo's current answer. "SK" names the
candidate a mechanism leaves behind (§4 has its row).

| # | Silk mechanism | Yo today | Verdict |
| --- | --- | --- | --- |
| E1 | **`effect fn`, the lazy `Effect` value, `run`.** A call builds a description; `run` executes one layer | A call runs. Laziness exists where it is needed and is spelled each time: `io.async` (a future), `gen`, `coro`, a closure. `io.await(f)` is `run` for a future | **Keep rejected.** It is a colour for failure and for dependencies: a function that may fail must be an `effect fn`, and its callers must `run` it. See note 1 |
| E2 | **Failure rows.** `! A \| B`; `fail e`; `run` propagates every failure of its operand unchanged | `Result(T, E)` with a nominal error enum; `try(r)` is the propagation and is written; `From` converts (E0935 prints the `impl` line, **measured** `p3`) | **Keep rejected.** `run` marks execution, not propagation: a `run` that can fail and one that cannot look the same. The union needs anonymous sum types and an implicit widening conversion (EFFECT_TS §5). `try` and `From` are the explicit form |
| E3 | **Recovery combinators.** `catchAll`, `catch<S>` with `Without<E, S>`, `mapError`, `result`, `retry`, `ensuring` | `match` on the `Result`; `r.map_err(f)`; `Drop` for cleanup; no retry helper in std (`Backoff`, FX2, is adopted and not built) | **Already here**, except `retry`: rider on FX2 (SK17). `Effect.result` is unnecessary where the outcome is a value from the start |
| E4 | **Requirement rows, services, providers.** `? &S \| &mut T`; `service`; `impl S for P`; `Effect.provide*`; `role`; `&Option<&S>` | A parameter per capability; a handler is a trait value (`out : &mut H`, `where(H <: Emit)`); two parameters for two roles; `Option(&mut Dyn(Tr))` for an optional one (`p4`) | **Keep rejected.** The row is the parameter list written a second way, and the call no longer shows which value it uses. See note 2 and the counts in §3.3 |
| E5 | **Row polymorphism.** `E`, `?R`, `Without<R, S>`, `where P provides S from R`, `where S in R`, selectors (`Effect.provideMut<Counter>`) | Ordinary generics: `generic(H : Type)`, `where(H <: Tr)`. A function generic over "whatever else the callback needs" takes the callback as `Impl(Fn(...))`, and the closure captures the rest | **Keep rejected.** A second generics system with its own inference failures (SEM0099, SEM0123, SEM0125, SEM0126, SEM0234). Silk's own page lists four places where the compiler departs from the rule, one of them "unsupported: this construct is not supported by the native compiler yet" |
| E6 | **Ambient services.** `ambient service Logger default WarningsToStderr`, std only; an operation returns `()`, cannot fail, cannot park, takes shared access; `Effect.provideAmbient<S>(&arc)` overrides it for one Effect and every task it starts | A closed table of twelve operations any function may perform (`docs/en-US/CAPABILITIES.md`), the logger among them, set process-wide (`log.set_sink`) | **Adapt the rule, reject the override.** Silk's ambient set is observation only; Yo's also holds inputs (the clock, `rand_*`, the environment). The split is what RO13's verdict needs (SK2). A per-task override needs a table saved and restored at every suspension; keep the process-wide sink. See note 3 |
| E7 | **Suspension without a colour.** Any function may `run` an Effect that parks; `Intrinsic.NonParking` and `Intrinsic.Detached` are computed "from the specialized code"; `@nonParking` demands it of a service operation | Taking `io` and returning `Impl(Future(T))` is the colour; `io.await` suspends only in the `io.async` body that writes it, and blocks elsewhere (**measured**, `p5`: accepted by `check` and by codegen) | **Keep the colour; adopt the check** (SK1, a rider on K6). See note 4 |
| E8 | **Fibers and cancellation.** `Fiber.forkChild`, `join`, `await`, `interrupt`, `race`; children cancelled when their parent ends; a task is cancelled only where it parks; `Effect.ensuring` does not run on cancellation and `ensuringNonParking` does | `io.spawn` (detached), `io.spawn_scoped` (must be awaited, E0938), `h.abort()`, `timeout`, `race_first`, `select`, `join_all` in `std/async/index.yo`; `Drop` on abort | **Already here.** Silk reached Yo's cancellation protocol from Effect's (§3.5). The structured default is a third datum for K1 (SK16). `StalledError` is SK6 |
| E9 | **Effect modes and environments.** `Effect` / `mut Effect` / `once Effect` by what is captured; `'env` bounds every borrow the value holds | A future is run once (`io.await` consumes it); a closure is `Fn`, `FnMut` or `FnOnce`; a borrowing future carries an origin, with no annotation | **Already here**, without the lifetime (SK19) |
| E10 | **Traps are outside the rows** | `panic`; `never` | **Already here** |
| E11 | **`main` is an effect boundary.** `pub effect fn main() -> () ! E ? &mut HostInput`: startup supplies the arguments and the environment as one service, and a failure that escapes exits with status 1 and a report | `main :: (fn(io : Io) -> unit)`; a `Result` result is rejected, so `try` cannot be written in `main` (**measured**, `p8`, `p8b`); arguments and the environment are in the ambient table | **Adopt** the failing `main` (SK5). **Keep rejected** the environment as a capability: the ambient table is a ruling (FX6), and AU11 and RO1 own its holes |
| E12 | **Two hygiene checks.** SEM0087: an unrun Effect or an unused non-unit result is an error. SEM0254: a function that requires `&mut S` and only reads is a warning | E0617 for a dropped `Result` or future only; a dropped `i32` is silent (**measured**, `p1a`). No warning for a `&mut` parameter that is only read (**measured**, `p2`) | **Investigate** the first as K5's census (SK4). **Adopt** the second (SK3) |
| E13 | **Tests swap providers.** A fixed random source, an in-memory logger and file system, a clock whose `waitUntil` only records the deadline, an allocator that always refuses | A value of another type: `FailingAllocator` (`std/heap/failing.yo`), a seeded `Rng`, a log sink, an `Io` decorator and `std/io/sim` (EX-3, planned) | **Already planned**; rider on EX-3 (SK8) |

**Note 1 (E1): what laziness costs a verified language.** A contract speaks
about a call. In Silk the arguments are evaluated when the Effect is built
and the body when it runs, and a reusable Effect may run twice. A `requires`
would have to hold at the build, an `ensures` would describe each later
`run`, and every `run` of a stored `mut Effect` would need a frame condition
for what it captured. Yo confines that problem to three forms that say what
they are (`io.async`, `gen`, `coro`), and COROUTINES CV-1 gives the two
resumable ones per-step clauses. A language in which a third of all functions
return a description would need CV-1 everywhere.

**Note 2 (E4): the row does not remove the declaration, only the argument.**
Effect infers `R`, so a dependency added deep in a call tree costs one line
at the use and one at the edge. Silk does not: every `effect fn` between the
use and the provision must write the entry (SEM0071). So Silk's cost for a
new deep dependency is one signature edit per function on the path, which is
Yo's cost. What Silk saves is the argument at each call, and it pays for that
at the edge, where each `run` that leaves the rows is followed by its
provisions:

```silk
run List<Item>.append(&mut basket, move tea) |> Effect.provideMut<Allocator>(&mut allocator)
```

The tour's 93-line program has five such provisions. Silk's non-std
documentation has 469 `Effect.provide*` calls, 167 of them
`provideMut<Allocator>`.

**Note 3 (E6): the rule behind the ambient set.** Silk's first position was
RUNTIME-004, "Silk has no ambient runtime facilities", with the logger in the
row. Its newer position makes three services ambient, and AMB-001 states
what qualifies: "Each operation is an `effect fn` that returns `()`, has
failure `never`, and requires only shared access to the declaring service",
so that "the caller can report an observation without taking a value from
the provider", and AMB-002
adds that a provider "must finish without parking or suspending". An ambient
operation therefore cannot change what its caller computes. Effect made the
same exception for five services and Yo for twelve operations (FX6). Silk is
the only one of the three that wrote down a test for membership.

**Note 4 (E7): why the colour stays.**

- **The property is whole-program.** `NonParking` "is checked when building,
  not by `silk check`", and Silk's page lists it as an open question that the
  fast checker "accepts a program that violates `Intrinsic.NonParking`". A
  function's frame layout depends on everything it can reach, through
  generics and through the providers bound at each `run` ("a suspendable
  specialization's frame identity includes … the normalized provider contract
  row"). Yo's filter is "locally checkable over whole-program"
  (`LANGUAGE_FEATURE_CANDIDATES.md` §0).
- **An interleaving point stops being visible.** Yo's async needs no mutex
  because one thread runs the tasks and a task yields only at an `io.await`
  written in its own body. A verifier can use that: between two awaits a
  task's view of shared state is its own. In Silk any `run`, and any call to
  a plain function that contains one, may be the point where another fiber
  runs. Silk had to forbid every `run` inside a `Shared.with` callback for
  this reason, "includ[ing] an Effect that never suspends" (OWN0016).
- **Recursion needs a second mechanism.** A recursive Effect uses machine
  stack for every level unless each cycle crosses an explicit
  `Effect.suspend` boundary; "running out of it is the fatal trap 'stack
  overflow'", and growth of the private execution stack is a fatal trap too.
- **Yo weighed it.** VERDICTS-96 §2.1, quoting VERDICTS-95, lists
  "suspendable closures through generic higher-order functions" as the place
  "where Rust's effect generics and Zig's colourless async stalled"; `IO_INTERFACE_AND_STD_RUNTIME.md:272`
  answers "No function colouring" with "**no.** … taking `io` is the colour.
  That is the price of a per-thread, non-atomic, stackless model, and it is
  the right price"; LEXICAL_HANDLERS M1 accepts that "a handler cannot
  suspend a function written in direct style".

### 3.3 What Silk solves that Yo still has, measured

**Colouring.** GENERATORS §12 defines the count and
`scripts/census-colour-twins.py` takes it. Run with the seed v0.2.89
(**measured**):

| Count | v0.2.82 candidate | v0.2.89 |
| --- | --- | --- |
| T_sa: combinators defined over both `Iterator` and `Stream` | 7 of 36 (201 lines) | 7 of 36 (201 lines): `collect`, `filter`, `filter_map`, `for_each`, `map`, `skip`, `take` |
| T_f: a combinator twinned for a callback that returns a `Result` | 0 | 0 |
| T_m: a module under both `std/sync` and `std/async` | 2 (2,114 lines) | 2 (2,092 lines): `channel`, `mutex` |
| B: written-out stream loops outside std | `src/` 0, `tests/` 10 | `src/` 0, `tests/` 17 (7 of them in the async-generator corpus) |

Beside them, three std functions are blocking twins of an operation that
takes `io`: `open_sync` and `write_sync` (`std/sys/file.yo`) and
`sleep_blocking` (`std/time/sleep.yo`). The four `close_sync` functions
(`std/net/tcp.yo`, `std/http/client.yo`, `std/crypto/tls.yo`,
`std/sys/file.yo`) are not colour twins: they exist because `Drop` cannot
wait, and Silk has the same split (its sockets close through
`useReleaseNonParking`). In Silk the seven combinators and the three
functions would each be written once. Its `silk/concurrency` still has
separate locks for threads and for fibers, so the two modules would not
merge whole.

The reopening condition is GENERATORS §12's trigger: T_sa + T_f more than
doubling, or the twin lines outside the two module pairs passing 1,500, or B
growing in the example repositories for three releases. From the v0.2.82
candidate to v0.2.89, T_sa + T_f stayed at 7 and the lines at 201. **It has
not fired.** AG-1 (v0.3.1)
makes a twin cheaper to write and removes none.

**A helper that suspends.** **Measured** (`p5`): a plain function that calls
`io.await`, called from an `io.async` body, passes `yo check`, compiles and
runs. It blocks the thread and nests the event loop; `YO_ASYNC_STRICT=1`
turns it into a panic, with one known hole. In Silk the same program parks
correctly, because the helper is transformed with its caller. K6 turns Yo's
case into a compile error, which is the half of Silk's answer that needs no
colourless model (SK1).

**Capabilities written at every call.** A census over the non-test files of
`2849db18a4` (`silk-probes/census/threading.py`; signatures and bodies are
read by parenthesis matching, **measured**):

| | `std/` (80,283 lines) | `src/` (355,831 lines) |
| --- | --- | --- |
| Function signatures | 4,505 | 7,658 |
| … that take an `Io` | 290 (6.4%) | 102 (1.3%) |
| … and never call a method on it (they pass it on or store it) | 59 | 24 |
| `io` written as an argument | 168 | 482 |
| … that take an `Allocator` | 11 | 0 |
| … whose result is a future | 263 | 33 |
| … whose result is, or resolves to, a `Result` | 374 | 472 |

Silk's rows would remove the 168 and 482 argument tokens. They would not
remove the 290 and 102 declarations, which become row entries, and they
would add a provision wherever a row is closed. 83 functions exist only to
pass an `Io` down. *Judgment:* that is the boilerplate, it is small, and the
pattern EFFECT_TS §1.2 names (one record of capabilities, lent as `&App`)
already answers it without a feature.

**Errors of several kinds.** `std/` declares 27 error enums; `try(` is
written 261 times in `std/` and 2,709 times in `src/`; a nested
`Result(Result(` appears 11 times. Silk writes no conversion: the row is a
union and a caller's wider row accepts a narrower one. Yo writes one `impl`
statement per enclosing enum, and E0935 prints it (FX1, landed). Silk still
edits every signature on the path when a failure is added, because rows are
declared.

**A capability scoped to a subtree of tasks.** `Effect.provideAmbient` gives
one request its own tracer, and every fiber and thread started under it
inherits it. Yo has no per-task slot (`thread_local` is per thread, and a
thread runs many tasks), so a span or a request id travels as a parameter or
in the record. That is Go's `context.Context` cost, and it is accepted here
for the same reason an ambient `Io` is refused.

### 3.4 Runtime cost and compilation

All **read** from `reference/effect-suspension.md`,
`reference/effect-contracts.md` and the intrinsics pages.

- **An Effect value has an exact static representation.** No interpreter and
  no boxing: "the Effect keeps its target's exact representation". A function
  that returns different Effects on different paths gets "a closed tagged
  representation" whose layout is the maximum of the alternatives, and "the
  join must not add an implicit heap allocation". `some<F: Effect<…>> F` is
  the opaque form.
- **A provider is bound by specialization.** A service operation is a static
  call once the row is closed; the cost is code size, one instance per
  provider row.
- **A call graph that cannot suspend pays nothing** (SUSP-018). One that can
  is transformed: "a concrete suspendable invocation that remains after
  inlining owns one reusable coroutine frame", held in "non-moving segmented
  private storage". An independent execution (a fiber) is one allocation
  through the caller's `Allocator`.
- **An ambient operation is a direct call while only the default is
  reachable**, and otherwise an indexed call through a table whose slot "the
  runtime saves and restores … when an execution suspends or resumes".
- **Failure context is paid for only under an observer.** A failure's origin
  and its "while handling" chain are kept in context nodes that
  `Intrinsic.observeDiagnostics` installs; without one, nothing is recorded.
- **The price is at compile time.** Silk ships `silk build --costs` to
  attribute it. Its own example, a hello-world: the one line `Effect.log(…)
  |> Effect.provideMut(&mut logger)` is charged 19 generated functions,
  41.7 KB of LLVM text and 2,986 static evaluation steps, in a build of 362
  functions and 845.1 KB. A specialization also has a growth budget (SEM0182).

Yo's forms cost the same or less at run time: a generic handler is
specialized and its calls inline, a `Dyn` handler is one indirect call, a
`Result` is returned in place, an `io.async` body is one state machine, and
AFA-9 Generation B takes std I/O to 0 allocations per call. Nothing in this
section is a reason to adopt or to refuse; the reasons are in §3.2.

### 3.5 Where Silk's choices support Yo's

Silk is the first language built on Effect's design, by people who chose it
knowing Effect. Where it left Effect, it moved toward what Yo decided.

| Effect | Silk | Yo |
| --- | --- | --- |
| `E` and `R` are inferred across function boundaries | Written on every `effect fn`; a missing entry is SEM0066 or SEM0071 | The parameter list and the `Result` are written |
| A finalizer is an effect and may suspend, so interruption waits for it and a region may refuse interruption | "The finalizer of `Effect.ensuring` does not run on cancellation"; only a `NonParking` finalizer does | `Drop` is synchronous; an aborted task runs nothing (D9) |
| Five default services outside `R` | Three ambient services, with a rule for membership | Twelve ambient operations, as a closed list |
| A defect ends a fiber and its supervisor sees it | A trap ends the process | A panic ends the process |
| `Layer` builds a service graph, memoized by reference | `main` builds the providers and provides them | `main` builds the values and passes them |

Silk also has the type Yo deleted. `Effect<'env; A ! E ? R>` is `Future(T,
IoExn)` generalized, and E-6 removed that row: "the `Io` is the receiver of
`io.await`/`io.spawn`" (`ERRORS_AS_VALUES.future-no-row`).

### 3.6 The same program in Yo

Silk's README example, as Yo writes it today (**measured**: `p10` checks and
is `yo fmt` clean). The comments give the Silk line each declaration stands
for.

```yo
{ println } :: import("std/fmt");
{ assert } :: import("std/assert");

// Silk: `pub service Random { effect fn next(self: &mut Self) -> u32 }`
Random :: trait(
  next : (fn(self : &mut Self) -> u32)
);

// Silk: `struct NoSides {}` named in the failure row `! NoSides`
RollError :: enum(NoSides);

// Silk: `effect fn roll(sides: u32) -> u32 ! NoSides ? &mut Random`
roll :: (fn(generic(R : Type), sides : u32, rng : &mut R, where(R <: Random)) -> Result(u32, RollError))({
  cond(
    (sides == u32(0)) => .Err(.NoSides),
    true => {
      face := ((rng.next() % sides) + u32(1));
      println(`rolled ${face}`);
      .Ok(face)
    }
  )
});

// Silk: `impl Random for Fixed`, the test's stand-in
Fixed :: struct(value : u32);
impl(
  Fixed,
  Random(
    next : (fn(self : &mut Self) -> u32)(self.value)
  )
);

// Silk: `run roll(sides) |> Effect.provideMut(&mut random)` inside a function
// that declares `! NoSides ? &mut Random` again
twice :: (fn(generic(R : Type), sides : u32, rng : &mut R, where(R <: Random)) -> Result(u32, RollError))({
  a := try(roll(sides, rng));
  b := try(roll(sides, rng));
  .Ok(a + b)
});

main :: (fn() -> unit)({
  mut(r) := Fixed(value : u32(41));
  match(
    twice(u32(6), &mut r),
    .Ok(sum) => assert(sum == u32(12), "(41 % 6 + 1) twice"),
    .Err(_) => assert(false, "six sides")
  );
});
export(main);
```

Three differences show, and each is a decision. The failure is in the result
type and each propagation is a `try`. The random source is the argument
`rng`, so the call says which one. The log line is `println`, an ambient
operation in both languages.

## 4. The ideas, one row each

Columns: what Silk does; what Yo does today; the verdict; the cost; the
slot. **Adopt** and **Adapt** rows add something Yo lacks. A **rider** adds a
datum or a clause to a candidate another catalogue owns. Sizes are S (days),
M (one to two lane-weeks), L (more).

### 4.1 From the effect system

| Id | Silk | Yo today | Verdict | Cost | Slot |
| --- | --- | --- | --- | --- | --- |
| SK1 | **`NonParking` is required of three things besides a task**: the finalizer of `ensuringNonParking`, the callback of `Shared.with` (OWN0016), and the program entry. A violation names the path | K6 plans the rule: "an `io.async` body may not reach a blocking await … through direct calls" (`KOTLIN_ADOPTION_CANDIDATES.md:504`). **Measured** (`p5`): the hazard is accepted today. A `Drop` body (51 impls in `std/`) and a closure passed to a door (25 call sites in `std/`, 1,095 in `src/`) are not roots of K6's walk | **Adopt**, as a rider on K6: add the two roots (§5.1) | S on K6 (M) | 0.3.1 |
| SK2 | **An ambient operation may only observe** (AMB-001, AMB-002): it returns `()`, cannot fail, cannot wait | The ambient table mixes observations (`println`, `std/log`) with inputs (`Instant.now`, `rand_*`, `env.var`, `args`) and with actions (`exit`, `Thread.spawn`, `env.set_var`). RO13's `pure` verdict treats the table as one kind | **Adapt**, as a rider on RO13 and FX6 step 2: the report names three kinds (§5.2) | S on SG-1 | 0.3.x (A2) |
| SK3 | **SEM0254**: "This function only needs shared access to `Random`; require `&Random` instead of `&mut Random`" | No such warning (**measured**, `p2`, `p11`). `: &mut ` is written 817 times in `std/` signatures and 1,901 times in `src/`. The mutation summaries exist (`src/evaluator/effects/mutation-summary.yo`) | **Adopt** (§5.3) | S to M | 0.3.1 |
| SK4 | **SEM0087**: any non-unit value left as a statement is an error; `drop run e` discards on purpose | E0617 covers a `Result` and a future. A dropped `i32` is silent (**measured**, `p1a`). K5 adapts Kotlin's checker "narrowly", after 0.3 | **Investigate**, as K5's first step: a census of the statements the blanket rule would reject in `std/` and `src/` (§5.4) | S (the count) | count in v0.2.92; the rule, if adopted, before the v0.2.94 freeze or in 0.4 |
| SK5 | **`pub effect fn main() -> () ! E`**: an escaping failure prints a report and exits with status 1 | "`main` must return `unit`, and the compiler rejects any other result type" (`docs/en-US/SYNTAX.md:21`). **Measured**: `p8` (rejected, with no E-code) and `p8b` (E0934 for a `try` in `main`) | **Adopt** (§5.5) | S to M | 0.3.1 |
| SK6 | **`StalledError`**: "raised when the root is unfinished, no task is ready, and no timer is pending" | **Measured** (`p9`): `io.await(ch.recv(io))` with no sender never returns. Go reports the same state as "all goroutines are asleep" | **Investigate**: a panic that names the waiting tasks, first under `YO_ASYNC_STRICT=1`. The loop must know that no other thread and no descriptor can wake it | M | 0.3.3, with EX-3's strict checks |
| SK7 | **A failure's report says where it was raised and what was being handled**, recorded only under an installed observer | An error value carries no site. Z2 (error return traces) is "premise stale, re-decide", with an open question (`issues/questions/2026-12-11-should-an-error-carry-a-return-trace.md`) | **Rider** on that question: Silk's design is out-of-band (the error type is unchanged) and costs nothing when no observer is installed. Both properties answer the question's two objections | — | with the question |
| SK8 | **Every service ships a stand-in**: "Files, processes, clocks, randomness and sockets are services, so every one of them has a stand-in for tests" | `FailingAllocator`, a seeded `Rng`, `log.set_sink` exist. `std/io/sim` and virtual time are EX-3 (planned); FX3 routes the clock through `io` | **Rider** on EX-3: its acceptance list names an in-memory file system and virtual time as std modules, not test helpers | — | taken: USER_DEFINED_IO_EXECUTORS §11.1 (2027-01-01) |

### 4.2 Tools

| Id | Silk | Yo today | Verdict | Cost | Slot |
| --- | --- | --- | --- | --- | --- |
| SK9 | **TEST-008: a passed test is not repeated while its code and inputs are unchanged.** The runner keeps a digest per function and a flag its entry sets, watches what a test reads through the native providers, and re-runs a test that "used the clock, randomness, the network, a child process" | Every run executes every test. UN8 plans selection by import closure, reuse of the test binary, and "verdicts cached only where pure", which waits for a purity fact | **Rider** on UN8 step (c): decide "may be cached" by observing the run. Yo's ambient table and the `Io` operations are closed lists in std, so a test build can set one flag in each (§5.6). Unverified in a Silk release (see the limits) | M to L | 0.4 |
| SK10 | **A test "that never finishes is stopped after 60 seconds, and the rest still run"**; `--timeout <seconds>` | **Measured** (`p7`): a test that loops was still running at 100 s. `--compile-timeout-ms` bounds the compile only (`--compile-timeout-ms`, `src/cli.yo:7443`; the run side waits in `_test_fork_wait_any_posix`, `src/cli.yo:7247`, with no deadline) | **Adopted and landed**: `yo test --timeout <s>`, default 60, the test reported as failed and the file's remaining tests run | S | v0.2.93 (done) |
| SK11 | **`silk build --costs`** charges generated functions, generated code and static-evaluation steps to the call that asked for them; `--timings` lists the five slowest items of each phase | `yo build --profile` and `yo test --profile` print per-phase time. `yo check` has no such flag. Nothing attributes specializations to the instantiating call | **Adopt**, as a tool for the two memory plans: `yo check --costs` prints, per call site in the package, the specializations it forced and the evaluator allocations they made | M | 0.3.x |
| SK12 | **`silk check --replay <script>`** applies edits in memory and prints what the incremental checker redid; `--differential` "also check[s] each step from scratch and compare[s]" and exits 1 on a difference | `yo check --watch` is the resident checker and FL-1 builds on it. `issues/2026-11-19-check-watch-reports-e0920-on-unchanged-lines-the-cold-check-accepts.md` is open: the two disagree today | **Adopt** with FL-1: a replay script of edits and a differential mode, run in CI over a recorded session (§5.7) | M | 0.3.x |
| SK13 | **An unused import is a warning (MOD0007), and a warning fails the command** unless `--ignore-warnings` | An unused local warns; an unused import does not (**measured**, `p2`). `std/` has 818 import statements and `src/` 4,434. A warning leaves the exit status 0 | **Adopt** the warning. Warnings stay non-fatal: a failing warning is a second kind of error | S | 0.3.1 |
| SK14 | **A std function's compile-time check is reported at the caller's line** (SEM0177 at the `Effect.log` call: "template field {versoin} not found; available visible fields: version") | A failed `comptime_assert` inside a comptime function reports the assert's line with no note naming the call (ROC study F1) | **Rider** on RO14: the diagnostic's primary location is the outermost call in user code, the assert a note | S | 0.3.x |

### 4.3 Other language areas

| Id | Silk | Yo today | Verdict | Cost | Slot |
| --- | --- | --- | --- | --- | --- |
| SK15 | **A move is written**: `move tea`, `match move outcome`, `fail move x` (OWN0003 without it) | A by-value use of a non-`Copy` value moves it; a later use is E0901, whose help names the move | **Keep rejected.** The callee's signature already says "consumes", and Rust's spelling is the prior of every model. Reopen only if an authorship eval puts E0901 among the three most frequent first-attempt errors | — | — |
| SK16 | **Children are cancelled when their parent finishes**; a dropped `Fiber` stops observation, not the task | `io.spawn` detaches; `io.spawn_scoped` must be awaited; K1 (`TaskScope`) is a candidate | **Rider** on K1: a third datum (Kotlin, Effect, Silk) that the scope-bound form is the default one | — | taken: COMPOSABLE_EFFECTS §3.10 (2027-01-01) |
| SK17 | **`Effect.retry(work, &schedule)`** with `Schedule.exponential`, `jittered`, `recurs` | No retry helper in std (grep). FX2 (`Backoff` as an iterator of delays) is adopted and not built | **Rider** on FX2: no new shape. Silk's jitter draws from a service; Yo's takes a seeded `Rng` argument for a reproducible test | — | taken: COMPOSABLE_EFFECTS §3.10 (2027-01-01) |
| SK18 | **Structural unions**: `A \| B`, implicit widening, type patterns (`i32 v =>`) | Nominal `enum`; a value becomes a variant by writing the variant | **Keep rejected**: an implicit conversion at every return and argument, and a second sum type beside `enum`. Silk restricts it too (no reference member, SEM0039) | — | — |
| SK19 | **Named lifetimes**: `'a`, `'env` on an Effect, `for<'scope>` on a callback | Origins name what is borrowed and are never written | **Keep rejected** (`plans/ROADMAP.md` non-goals; decision 30) | — | — |
| SK20 | **No global heap**: every allocating function requires `&mut Allocator` and may fail with `OutOfMemoryError` | Global by default, placement by argument (`clone_in(a)`, `alloc : .Some(a)`); `try_push`, `try_insert` where refusal is a result | **Keep rejected** (`ALLOCATOR_PLACEMENT.global-default`). Silk's documentation shows the price: 412 lines mention `OutOfMemoryError` and 167 calls provide the allocator | — | — |
| SK21 | **Pool fibers migrate**: "a pool fiber can park on one worker and continue on another" | A started task never migrates; `ThreadPool` runs `Send` closures | **Keep rejected** (VERDICTS-32 §1.3) | — | — |
| SK22 | **`Omittable`**: a struct literal may leave out an `Option` field | Every field is written; a default is `?=` in the declaration | **Keep rejected**: implicit | — | — |

## 5. Notes on the candidates

### 5.1 SK1: three roots for K6's walk

K6's rule is a reach walk from an `io.async` body to a blocking await
(`io.await` in a plain function, `handle.await`). Silk demands the same
property in three more places, and two of them exist in Yo.

- **A `Drop` body.** It runs on abort, while the abort walk is dropping a
  task's locals. A blocking await there nests the event loop inside the
  runtime's own cleanup. Silk: a finalizer that runs on cancellation must be
  `NonParking` (SEM0139 "with the path that parks").
- **A closure passed to a door** (`with`, `with_mut`, `with_lock`,
  `with_read`, `with_write`, `with_permit`). The door holds a borrow or a lock for the call. A blocking
  await inside runs other tasks while it is held; the next task to open the
  same door panics on the `RefCell` or waits on the lock forever. Silk:
  OWN0016, reported at the `run`.
- **The program entry** is the third, and Yo needs no rule there: `main` is
  where a blocking await belongs.

The hazard K6 already names, which `yo check` accepts today (`p5`):

```yo
{ println } :: import("std/fmt");
{ yield_now } :: import("std/async/waker");

// A plain helper that awaits: per the pack, this await blocks the thread.
helper :: (fn(io : Io) -> i32)({
  io.await(yield_now(io));
  i32(1)
});

task :: (fn(io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    helper(io) + i32(1)
  })
);

main :: (fn(io : Io) -> unit)({
  v := io.await(task(io));
  println(`${v}`);
});
export(main);
```

The diagnostic for the two new roots follows K6's:

```text
error: this `Drop` body reaches a blocking await: Conn.drop -> flush -> io.await (conn.yo:41:5)
  help: a `Drop` body runs while a task is aborted and cannot wait; send the closing frame from `close(io)`

error: this closure runs while `cell.with_mut` holds its borrow, and reaches a blocking await: <closure> -> refresh -> io.await (cache.yo:17:9)
  help: take what you need out of the value inside the closure, return it, and await after `with_mut` returns
```

The second help is Silk's own repair, quoted from its page. Like K6, the walk
follows direct calls and specialized generic calls, not a `Dyn` or a function
value; the run-time check stays for those.

### 5.2 SK2: three kinds of ambient operation

`CAPABILITIES.md`'s table lists what "every function may do". Silk's rule
divides it:

| Kind | Operations in Yo's table | What a function that uses only this kind keeps |
| --- | --- | --- |
| **observes** | `println`, `eprintln`, `std/log`'s `trace` to `error` | Its result depends only on its arguments. A test of it may be cached; CTFE may run it with the output dropped (Silk: "during static evaluation, running an ambient operation evaluates its arguments and produces `()`") |
| **reads** | `Instant.now`, `SystemTime.now`, `rand_*`, `env.var`, `args`, `current_dir`, `is_terminal`, `process.id`, `thread_id` | Nothing: the result depends on the world |
| **acts** | `env.set_var`, `set_current_dir`, `log.set_sink`, `on_signal`, `exit`, `Thread.spawn`, `sleep_blocking` | Nothing, and other code can observe it |

Allocation on the global allocator is the table's twelfth row and its own
kind (`alloc`), outside the three. RO13's verdict becomes four words: `pure`,
`observes`, `reads-ambient`, `acts-ambient`. The walk is SG-1's and the table is FX6's. This is one more
column in the table and one more field in the report:

```text
lib.yo
  parse: (none) [pure]
  parse_logged: (none) [observes: log]
  stamp: (none) [reads-ambient: clock]
```

It also gives FX6 a rule for what may join the table later: a new ambient
operation must be an observation.

### 5.3 SK3: `&mut` asked for and only read

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");

count :: (fn(xs : &mut ArrayList(i32)) -> usize)(xs.len());

main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(1));
  println(`${count(&mut xs)}`);
});
export(main);
```

```text
warning: `count` asks for `xs : &mut ArrayList(i32)` and only reads it
  --> t.yo:4:16
  help: write `xs : &ArrayList(i32)`; callers then pass `&xs`
```

- **Why it matters more in Yo than in Silk.** A caller that passes `&mut x`
  gives up every other borrow of `x` for the call, and the verifier forgets
  what it knew about `x` afterwards. An over-strong parameter costs a proof
  at every call site.
- **Where it does not fire.** A trait member and an `impl` member: the
  receiver kind is the interface's contract (Silk exempts "the rows of
  service and interface operations" for the same reason). An exported
  function of a library package, until N2 defines the package boundary:
  weakening it is an API change.
- **A handler parameter is covered.** `out : &mut H` whose body calls only
  `self : &Self` members gets the same warning.
- **Repair.** `yo fix` rewrites the parameter and each call in the package.

### 5.4 SK4: a census before K5

Silk's rule is total: `run` of a non-unit Effect "cannot stand alone as a
statement". K5's rule is narrow. Which one Yo wants depends on a number
nobody has: how many statements in `std/` and `src/` drop a value that is not
`unit`, `never`, a `Result` or a future. `xs.pop();`, `map.insert(k, v);` and
`set.remove(&k);` are the expected bulk.

First step: a counter behind an environment variable in the evaluator's
statement check, run over `std/`, `src/` and `tests/`, reported by the type
of the dropped value. If the count outside five container methods is small,
the blanket rule with `_ := …;` is cheaper to teach than a list of
must-use types, and it must land before the v0.2.94 freeze or wait for 0.4.
If it is large, K5 stands as written.

### 5.5 SK5: `main` may return a `Result`

`SYNTAX.md` gives the reason for the rule: "a program body runs on a worker
thread for its large stack, so a value returned from `main` would have
nowhere to go". A `Result(unit, E)` does have somewhere to go.

```yo ignore
main :: (fn(io : Io) -> Result(unit, ConfigError))({
  cfg := try(load(io));
  serve(&cfg, io);
  .Ok(())
});
export(main);
```

- **Rule.** `main`'s result is `unit` or `Result(unit, E)` with `E <: Debug`.
  On `.Err(e)` the entry wrapper prints `error: ` and `e`'s `Debug` form to
  standard error and the process exits with status 1. Nothing else is
  accepted; the exit status stays `exit(code)`'s job.
- **Why.** Today the first function of every program that can fail is a
  wrapper: `run :: (fn(io : Io) -> Result(unit, E))`, then a `match` in
  `main` that prints and calls `exit`. A model writes that pair from memory
  each time, and `p8b`'s E0934 is what it meets when it forgets.
- **Verification.** `main`'s `ensures` covers the returned value like any
  other function's; nothing is special about it.
- **Cost.** The entry wrapper in codegen, the check in the evaluator that
  rejects `p8`, one page in both manuals, the pack's `main` line.

### 5.6 SK9: caching a test by what it did

UN8 step (c) is blocked on "pure". Silk shows a route that needs no purity
analysis, because a test binary can report what it did:

1. Each test runs in its own process already (`p6`). The test build sets a
   flag in a per-process table at the entry of each ambient **read** and
   **act** operation of §5.2 and of each `Io` operation. These are closed
   lists inside `std/`.
2. A test that ends with no flag set, and passed, records the hash of its
   binary's inputs (UN8 steps (a) and (b) already compute it).
3. The next run skips it while that hash is unchanged, and prints `cached:
   passed`, as the proof cache prints `cached: proved`.

Silk goes further and digests the files a test read, so a test that reads a
fixture is cached too. Start without that: a test that touches `io` runs.
What escapes the watch is `unsafe` code calling C directly, and UA-A's
`yo unsafe-report` lists those functions.

### 5.7 SK12: a differential replay for the resident checker

A replay script is a list of edits (`kind`, `module`, `find`, `replace`).
`yo check --replay script.toml` applies them in memory to a resident
checker, one at a time, and prints for each step what it re-evaluated and
how long it took; `--differential` also runs a cold check of the same text
and exits 1 when the diagnostics differ. Two uses:

- **A gate.** A recorded session of twenty edits over `std/collections` runs
  in CI. The open issue above (the resident check reports E0920 where the
  cold check is clean) becomes a failing step instead of a report from the
  field.
- **RO16's number.** The latency budget's "after a leaf edit" row is a
  replay script, so the ratchet measures the same edits every release.

## 6. Keep rejected

Each with the decision it would reverse.

| Silk | Why not | Decision |
| --- | --- | --- |
| `effect fn` and the lazy `Effect` value (E1) | A colour for failure and dependency; contracts would describe a later `run`; a third of functions become descriptions | `ERRORS_AS_VALUES.try`; LEXICAL_HANDLERS §0 |
| Failure rows and implicit propagation at `run` (E2) | Propagation must be written; a union row needs anonymous sums and implicit widening | `ERRORS_AS_VALUES.try`; EFFECT_TS §5 |
| Requirement rows, `Effect.provide*`, roles (E4) | The row repeats the parameter list and hides the value at the call. Measured saving: 168 argument tokens in `std/` | `docs/en-US/CAPABILITIES.md:12`; `ERRORS_AS_VALUES.future-no-row`; the Kotlin catalogue's refusal of context parameters |
| Row variables, `Without`, `provides … from`, `in` (E5) | A second generics system | `GENERIC_CONTRACT_MODEL.md`: one bound form, `where(T <: Tr)` |
| A per-task override of an ambient service (E6) | A dynamically scoped capability, and a table saved at every suspension | FX6: the ambient table is a closed list of process-wide operations |
| Suspension without a colour (E7) | Whole-program; interleaving points vanish from the body; a second mechanism for recursion | `IO_INTERFACE_AND_STD_RUNTIME.md:272`; LEXICAL_HANDLERS M1; VERDICTS-96 |
| The arguments and the environment as a service handed to `main` (E11) | The ambient table is a ruling; its holes are AU11's and RO1's | FX6; `AGENT_ONLY_POSITION.md` §3.3 |
| A written `move` (SK15) | Rust's prior; the signature says "consumes" | `VALUES_AND_OWNERSHIP.30` |
| Structural unions (SK18) | Implicit widening; two sum types | EFFECT_TS §5 |
| Named lifetimes (SK19) | Origins are inferred and name what is borrowed | `plans/ROADMAP.md` non-goals |
| An allocator in every allocating signature (SK20) | Global by default, placement by argument | `ALLOCATOR_PLACEMENT.global-default` |
| Migrating pool fibers (SK21) | A started task never migrates | VERDICTS-32 §1.3 |
| `Omittable` fields (SK22) | Implicit | `LANGUAGE_FEATURE_CANDIDATES.md` §0 |
| A warning that fails the command (SK13's second half) | A second kind of error with a flag to turn it off | — (new; rejected here) |

**What would reopen the effect rows.** The same three things VERDICTS-96
names, restated with this study's numbers:

1. GENERATORS §12's trigger fires: T_sa + T_f passes 14, or the twin lines
   outside `channel` and `mutex` pass 1,500. Today: 7 and 201.
2. The forwarder count grows faster than the code: 83 functions in `std/`
   and `src/` take an `Io` only to pass it on. Re-run `threading.py` at each
   minor release; doubling relative to the function count is the signal.
3. A program the maintainer wants needs a capability scoped to a subtree of
   tasks (a tracer per request) and the record does not carry it well.

## 7. Ranked top five, and the order

| # | Item | Size | Depends on | First step |
| --- | --- | --- | --- | --- |
| 1 | SK1, the two extra roots of the blocking-await rule | S | K6 | Two paragraphs in K6: the `Drop` root and the door root, with `p5` and two new probes as its corpus |
| 2 | SK5, `main` may return `Result(unit, E)` | S to M | nothing | A question doc with the rule of §5.5; `p8` and `p8b` become CLI cases |
| 3 | SK10, `yo test --timeout` | S | nothing | `p7` as a CLI case that must end in 60 s with one failed test and one passed |
| 4 | SK12, `check --replay --differential` | M | FL-1 | A paragraph in FL-1; the replay script for the open E0920 issue as its first test |
| 5 | SK3 and SK13, the two warnings | S to M | the mutation summaries; N2 for exported functions | A count: how many `&mut` parameters in `std/` and `src/` the warning would fire on |

After these: SK2 when SG-1 is designed, SK9 when UN8 reaches step (c), SK11
when a memory lane next needs attribution, SK4's census as filler, SK6 with
EX-3.

Not on the list, and the reason: nothing from §3.2's types. The effect
system's contribution to Yo is four checks (SK1, SK2, SK3, SK4) and the
evidence of §3.5.

## 8. To file

Not Silk ideas. The study was read-only; these were filed afterwards (2026-12-17) as `issues/` docs, each with its probe as the reproducer.

| | Finding | Probe | Kind | Filed as |
| --- | --- | --- | --- | --- |
| F1 | `"main" must return unit, but this one returns Result(unit, ConfigError)…` carries no E-code | `p8` | bug, S3 | `issues/2026-12-17-the-main-must-return-unit-diagnostic-carries-no-e-code.md` |
| F2 | `yo test` has no limit on a test's run: a test that loops was still running at 100 s. `--compile-timeout-ms` covers the compile only | `p7` | gap, S3 (SK10), fixed in v0.2.93 | `issues/fixed/2026-12-17-yo-test-has-no-limit-on-a-tests-run-time.md` |
| F3 | An `io.await` nothing can complete hangs the program with no diagnostic (re-measured: it spins at 100 % of a core) | `p9` | question (SK6) | `issues/questions/2026-12-17-should-a-blocking-await-that-nothing-can-complete-stop-with-a-panic.md` |
| F4 | An unused import is not reported, while an unused local is | `p2` | gap, S3 (SK13) | `issues/2026-12-17-an-unused-import-is-not-reported.md` |
| F5 | A plain function's `io.await`, called from a task, passes `check` and codegen | `p5` | known: K6. Not a new finding | a corpus note in `issues/fixed/2026-10-24-yo-async-strict-misses-a-blocking-await-during-a-spawns-cold-start.md` |

One number to check on an idle box before it is quoted elsewhere: each
`yo check` of a 10-to-50-line probe cost 10.7 to 15.2 s of user CPU here
(the Roc study's F5 found 4 to 13 s). Silk's tour shows 0.23 s for a file of
the same size with 143 modules loaded. That is its documentation's number
and RO16's subject, not a new candidate.

## Sources

Read on 2026-12-17:

- <https://silklang.org/>, `/releases`, `/llms.txt` and `/llms-full.txt`
  (every documentation page in one file). Read in full from it: the tour;
  the language reference pages "Effects and run", "Typed failures",
  "Services and providers", "Fibers and scheduling", "Suspension and
  cancellation"; the intrinsics page "Effects and execution"; the tools pages
  "Testing" and "Diagnostics and silk check"; the guide "Tracing requests".
  Read in part: "Enums and unions", "Allocation and shared ownership", the
  command-line reference (`build`, `check`), the std pages `silk.io.logger`
  and `silk.core.effect`.
- `https://github.com/silk-lang/silk` at `2a50c925bba0`: `README.md`,
  `AGENTS.md`, and under `reference/`: `effects-and-execution.md`,
  `effect-contracts.md`, `effect-suspension.md`,
  `requirements-and-services.md`, `typed-failures.md`,
  `independent-execution.md`, `single-threaded-fibers.md`, `testing.md`,
  `tracing.md`, `runtime-and-standard-library.md` (RUNTIME-002, RUNTIME-004).
- The release notes of the thirty newest dev builds (`0.1.0-dev.94` to
  `.123`), through the GitHub API. They are cumulative, so they do not date
  the ambient services more closely than "by 2026-11-20".

Not read: the book's thirteen chapters (the reference pages cover the same
rules), the 547 std module pages beyond the two named, the compiler's
source, the playground. `/sitemap.xml` and `/releases.md` returned 404.

## Method

- Read `AGENTS.md`, `plans/ROADMAP.md`, `plans/DECISIONS.tsv` (the effect,
  capability and allocator rows), VERDICTS-96, `ERRORS_AS_VALUES.md`,
  `LEXICAL_HANDLERS.md` §0, `docs/en-US/CAPABILITIES.md`, GENERATORS §12, the
  Effect, Kotlin and Zig catalogues (FX1 to FX12, K5, K6, Z2), the gap audit
  (`LANGUAGE_FEATURE_CANDIDATES.md` §8 on `origin/v0291/studies`), and the
  Unison, Roc and Austral studies of 2026-12-16.
- 14 probe files: 11 `yo check` runs, 2 compiled and run, 3 `yo test` runs,
  all with the released v0.2.89 (`silk-probes/RESULTS.txt`). Every ` ```yo `
  block above is one of them, checked and `yo fmt --check` clean with that
  binary; the tree's formatter was not built.
- Two censuses over `git archive origin/develop` at `2849db18a4`:
  `scripts/census-colour-twins.py` as it is in the tree, and
  `silk-probes/census/threading.py`, written for this study. The second reads
  signatures and bodies by parenthesis matching, so a parameter whose type is
  an alias of `Io` is missed and "never calls a method on it" is a text test.
- Counts over Silk's documentation are `grep` counts on the non-std part of
  `llms-full.txt` (its first 50,720 lines).
- Not done: no build, no `yo verify`, no Silk program compiled or run.

## Maintenance

Pull-only. When an item is adopted, it moves to the plan that owns it (K6
for SK1, SG-1 and FX6 for SK2, UN8 for SK9, FL-1 for SK12, EX-3 for SK6 and
SK8) and its row here gains the link. A row whose premise changes is marked
"premise stale, re-decide" in place; rows are not rewritten. §3.3's two
censuses are re-run when the colouring question is next raised, and their
numbers replace nothing: they are appended with their commit.
