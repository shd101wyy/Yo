# What to take from Kotlin: adoption candidates checked against the tree

> **Trued 2026-12-22 (backlog cleanup, against `origin/develop` `3a4b8df9ab`):** Nothing here is adopted. K1 is built in part (`io.spawn_scoped` exists; there is no `TaskScope` and no `try_join_all`), K4 in part (the site and `assert_eq`'s operands; not the condition's source text). K2, K3, K5 and K6 are not built. One row of §3 is false today: `Range.contains`, `RangeInclusive.contains` and `str.is_empty` exist (#2541). §5's `--strict` is deleted, and the "after AFA-6/AFA-7" slots of K1 and K6 are past.

**Status:** BACKLOG — research (Fable, 2026-12-02); nothing here is adopted until the maintainer decides each item. Swept 2026-12-11 (VERDICTS-108 §7, GitHub #2406): the rows that name `derive_rule` and `derive(T, ToJson, FromJson)` (deleted by RM-3: `derive` is a closed builtin over seven traits, E0635; user derivation returns as `EXTENSIBLE_DERIVE` shape forms RF-1, with user `derive` parked, VERDICTS-99) are marked "premise stale, re-decide"; K1's `_Scoped` is replaced by `io.spawn_scoped` (AFA-6); K4's peg to C6 is settled (C6 Generation A in v0.2.88, VERDICTS-108 §4).

Written at the maintainer's request ("do a research on what we could adopt
from Kotlin for Yo"). The Kotlin member of the candidate catalogues
([`RUST_ADOPTION_CANDIDATES.md`](../archive/RUST_ADOPTION_CANDIDATES.md),
[`ZIG_ADOPTION_CANDIDATES.md`](../archive/ZIG_ADOPTION_CANDIDATES.md),
[`JAI_ADOPTION_CANDIDATES.md`](../archive/JAI_ADOPTION_CANDIDATES.md)), with the same
filter (§0 of the Rust document) and the same discipline: each candidate ends
with a verdict and with what would decide it, and the catalogue is pull-only
(`POST_VBD_PLAN.md` rule 4). *Judgment* marks an assessment.

**Sources and their limits.** The Kotlin claims were read on 2026-12-02 from
kotlinlang.org and the KEEP repository; the list is at the end, and each
candidate names its page. Two limits: the cancellation page is rendered in
the browser and could not be read, so what is said about cooperative
cancellation is *(from memory)*; and the status of rich errors comes from
secondary sources. Every "Yo today" claim was checked on develop `6df940933`
by grep, and the ones marked *probe* by a program run through the released
v0.2.82 binary (`ext`, `t2`–`t8`, `sc`, `sc2` in the coordinator's
`kotlin-research-scratch/` directory, not in the repo). A claim marked
*(verify)* was not run to ground and the adopting PR must.

## 0. The verdict

Kotlin and Yo meet in more places than their backends suggest: both took
null out of the type of every reference, both make `when`/`match` exhaustive,
both prefer a data declaration plus derived members to hand-written
boilerplate. Most of what Kotlin is known for, Yo has, usually in a stricter
form (§1). Kotlin's implicit half, receivers, `it`, context parameters,
smart casts, trailing lambdas, is rejected by the house filter: explicit over
inferred, one canonical spelling (§4).

What remains is six candidates. Three are about **async structure**, where
Kotlin has ten years of production evidence and Yo is redesigning the layer
right now. Three are **small and local**.

| # | Candidate | Kotlin's version | Verdict | Size | Touches | Earliest sensible release |
| --- | --- | --- | --- | --- | --- | --- |
| K1 | `TaskScope`: children that cannot outlive their parent | structured concurrency, `coroutineScope`, `supervisorScope` | **Adapt** | M, std only | `ALLOCATION_FREE_ASYNC` AFA-6, `USER_DEFINED_IO_EXECUTORS` §9 | after AFA-6 (v0.2.85); not on the 0.3 table, so v0.3.1 unless pulled |
| K2 | A labelled argument may skip defaulted parameters | named arguments with defaults | **Adapt** (skips only, never reordering) | S | the 2026-09-19 ruling on order-free named arguments (not reopened), `FUNCTION_OVERLOADING_POLICY` | v0.3.1; one seed later in `src/` |
| K3 | `yo check --target`, `--all-targets` | `expect`/`actual` is checked for every target | **Adopt** | S | `TARGET_TRIPLES`, `testing.instructions.md` | any release; a filler from v0.2.85 |
| K4 | A failed `assert` shows its own source text and site, then its operands | the Power-assert plugin, KEEP-0458 | **Adapt** | S (text and site), M (operand values) | `COMPTIME_METAPROGRAMMING_AUDIT` C6, Jai J3, Zig Z17 | the S half with C6 (Generation A v0.2.88, std's `loc` in v0.2.89); the M half after 0.3 |
| K5 | A discarded lazy adapter, then a discarded pure call | the unused return value checker, KEEP-0412 | **Adapt**, narrowly | S | ATS A2 (E0617) | after 0.3 |
| K6 | A task that reaches a blocking await is a compile error | `suspend` colouring, `runBlocking` | **Adapt** | M | `ALLOCATION_FREE_ASYNC` AFA-2's await graph, `ERRORS_AS_VALUES` E-6 | after AFA-7 (v0.2.86), so v0.3.1; the naming question (Q4) is cheaper before E-6c |

Riders on candidates other documents own, not restated here (§3): `copy`
is Rust L5; `x in a..b` is a std parity item; `Flow` is a design input to
GENERATORS Q9; interface delegation is a derive rule to verify.

Everything else is in §1 (already here) or §4 (rejected).

## 1. Where Yo and Kotlin already agree

Listed so nobody proposes it again. The Kotlin page is linked; the Yo
evidence is a file, a diagnostic code or a probe.

| Kotlin | Yo today | Where |
| --- | --- | --- |
| [nullable types][k-null]: `T?`, `?.`, `?:` | `Option(T)`; `opt.map(…)`, `opt.unwrap_or(…)`, `try(opt)` returns `.None` early | `pack/context.md` "Strings, Option, Result, errors" |
| `!!` | banned in safe files: `unwrap`/`expect` are E0611 | `SAFE_MODE.md`, class 1 |
| [sealed hierarchies][k-sealed] and an exhaustive `when`, guards in `when` | `enum` and `match`: E0607 names the missing case, E0608 the dead arm; guards are `(p && (g))`; a subject-less `when` is `cond` | `plans/reference/MATCH_PATTERN_MATCHING.md` |
| context-sensitive resolution of enum entries (experimental in 2.3) | `.Variant` everywhere, since the start | `pack/context.md` |
| [data classes][k-data]: `equals`, `hashCode`, `toString`, `copy` | `struct` with `derive(T, Clone, Eq(T), Hash, Debug, Ord(T), Default)`; `copy(x = …)` is Rust L5 (§3) | `plans/reference/DERIVE_TRAITS.md` |
| destructuring, moving from positions to names (KEEP-0438) | `{ a, b } := x` binds by field name; tuples bind by position. Kotlin is migrating to where Yo is | `plans/reference/BRACE_BLOCKS.md` |
| [value classes][k-value] | `newtype(...)`: a distinct type over one field | `yo-design` "Type naming conventions" |
| [extension functions][k-ext] | `impl(T, name : (fn(self : &Self) -> R)(…))` on any type, with no orphan rule; visible through the caller's imports. *Probe* `ext`: on `i32`, `String` and `ArrayList(T)` from a user file | `plans/reference/TRAIT_COHERENCE.md` rule 2 |
| default arguments | `(p : T) ?= value`, a compile-time value (E1105) | `docs/en-US/FUNCTIONS.md` "Default parameter values" |
| named arguments | labels, checked against the parameter at that position (E0615). K2 is the gap | `src/evaluator/calls/helper.yo:659` |
| [`inline` functions][k-inline], for the cost of a lambda | a function taking `Impl(Fn(...))` is specialized per closure; no closure object, no virtual call | `docs/en-US/TRAIT_OBJECTS.md:457` |
| `reified` type parameters | a type is a value: `s.parse(i32)`, `it.collect(ArrayList(i32))`; generics are monomorphized | `pack/context.md` "Names that are not Rust's" |
| [`kotlin.contracts`][k-contracts]: `returns() implies`, `callsInPlace(EXACTLY_ONCE)` | `requires`/`ensures` proved by Z3; exactly-once is `FnOnce`; in-place is a borrowing capture list. Kotlin's contracts are trusted, not checked; Yo's trusted form, `assumed()`, is reported per function | `docs/en-US/FORMAL_VERIFICATION.md` |
| `suspend fun`, `launch`, `async`/`Deferred` | `-> Impl(Future(T))`, `io.async`, `io.spawn`, `JoinHandle(T)` | `yo-design` "Futures, `io.async` and `io.await`" |
| `withTimeout`, `select` | `timeout`, `select` | `std/async/index.yo` |
| `withContext(Dispatchers.IO)`, `Dispatchers.Default` | `spawn_blocking`, `ThreadPool`; `io.spawn_send` is designed | `std/thread.yo:492`, `USER_DEFINED_IO_EXECUTORS.md` §7 |
| [`Flow`][k-flow] | the `Stream` trait; an async generator is deferred (G-6) | `plans/reference/ASYNC_ITERATION_STREAM.md` |
| `sequence { yield(x) }` | `gen`, designed with Kotlin's form on the table | `GENERATORS.md`, VERDICTS-97 |
| `Result`, `runCatching`; rich errors (KEEP-0441, KEEP-0462) | `Result(T, E)` with a real error enum, `try`, `From`. Kotlin is moving toward errors as values too | `ERRORS_AS_VALUES.md` |
| [string templates][k-strings] | backtick templates, `${x:spec}` checked at compile time (E0931) | `docs/en-US/STRINGS.md` |
| [ranges][k-ranges]: `..`, `..<`, `step`, `downTo` | `..`, `..=`, `step_by`, `rev` | `std/prelude.yo` |
| read-only and mutable collection interfaces | `&T` and `&mut T`, immutable bindings unless `mut(x)`. A guarantee, where Kotlin's `List` is a read-only view of something that may still change | `docs/en-US/OWNERSHIP_AND_BORROWING.md` |
| [sequences][k-seq] (lazy) | iterators are lazy; `collect(T)` ends the chain | `std/prelude.yo` |
| `expect`/`actual` | comptime `cond` over `platform` and `arch`. K3 is the gap | `yo-design` "Platform-specific code" |
| compiler plugins, [KSP][k-ksp], kotlinx.serialization | `TypeInfo`, comptime, the `derive` builtin; *(premise stale, re-decide: `derive_rule` and `derive(T, ToJson, FromJson)` are deleted, see the status line)* | `docs/en-US/DERIVE_TRAITS.md` |
| `Nothing`, `Unit`, `typealias`, `object` | `never`, `unit`, a `::` binding, a namespace struct | `yo-syntax` |
| `use { }` | `Drop` | `plans/reference/VALUES_AND_OWNERSHIP.md` decision 45 |
| the unused return value checker (experimental in 2.3) | E0617 on a dropped `Result` or future. K5 is the residue | `plans/archive/ATS_LESSONS_BEYOND_INDEXED_TYPES.md` §A2 |
| explicit API mode | every function writes its full signature | `yo-syntax` "Functions" |
| the Gradle Kotlin DSL beside a TOML version catalog | `build.yo` beside `yo.toml`, with dependencies only in the manifest | `plans/reference/BUILD_SYSTEM.md` |
| K2: one frontend for the compiler and the IDE | one evaluator behind `yo check`, `yo lsp` and `yo doc` | `src/lsp/`, `src/doc/` |
| KDoc and Dokka; runnable samples; Koans | `yo doc`; every complete ` ```yo ` block in `docs/` is compiled by CI; the evals corpus | `documentation.instructions.md`, `BEND_LAWS_AND_AGENT_LOOP_LESSONS.md` |

Three of these rows are Kotlin moving toward a choice Yo already made
(name-based destructuring, context-sensitive resolution, errors as values).
That is evidence for the choices, and nothing to do.

## 2. Candidates

Examples that await are written in E-6's one-argument form (`io.await(f)`),
the spelling at v0.2.86.

### K1. `TaskScope`: children that cannot outlive their parent

**Kotlin.** "Coroutines form a tree hierarchy of parent and child tasks with
linked lifecycles." "A parent coroutine waits for its children to complete
before it finishes." "If the parent coroutine fails or gets canceled, all its
child coroutines are recursively canceled too" ([coroutines basics][k-basics]).
A child's failure cancels the parent and so the siblings, which "cannot be
overridden"; `supervisorScope` is the other policy, where a failure "does not
propagate to the supervisor job or its other children"
([exception handling][k-exc]). The unstructured form, `GlobalScope`, needs an
opt-in *(from memory)*.

```kotlin
suspend fun loadBoth(): Pair<A, B> = coroutineScope {
    val a = async { loadA() }
    val b = async { loadB() }   // if loadA() fails, this is cancelled
    a.await() to b.await()      // returns only when both are done
}
```

**Yo today.** The opposite default, on purpose: dropping a `JoinHandle`
detaches the task, and "abort-on-drop is deliberately NOT the semantics"
(`yo-design.instructions.md:284`, `std/async/index.yo:238`). The consequence
was measured. *Probe* `sc`: a parent spawns two children and joins them; the
caller aborts the parent. (Shown in the one-argument spelling; the probe ran
v0.2.82's `io.await(f, io)` and a `match` in place of `unwrap_or`.)

```yo
parent :: (fn(io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    a := io.spawn(child(i32(1), io));
    b := io.spawn(child(i32(2), io));
    ra := io.await(a.join(io)).unwrap_or(i32(0));
    rb := io.await(b.join(io)).unwrap_or(i32(0));
    ra + rb
  })
);
```

```text
parent aborted: true
child 1 finished          <- both children ran to completion after their parent was aborted
child 2 finished
```

The same holds for `join_all`: its handle list is detached when the awaiting
task is aborted (`plans/archive/ASYNC_IO_API_AUDIT.md`: "aborting a joiner
leaves the joined task running"). The repair exists only inside std:
`_Scoped` (`std/async/index.yo:267` on 2026-12-02; deleted since, AFA-6 part A replaced it with `io.spawn_scoped`, whose task block is a field of the frame that starts it) aborted its task on drop, and `timeout`
and `select` were written on it; `race_first` and `any_first` abort and join
their losers by hand (`_settle`).
`ALLOCATION_FREE_ASYNC` replaces it with `io.spawn_scoped` for a number of
children known at compile time, and leaves `join_all` and `race` over
`ArrayList(JoinHandle(T))` as they are ("the 'where possible' limit", §1
there). So after AFA-6 a user still has no way to say "these N tasks are
mine", for an N known only at run time.

**What makes this cheap in Yo.** Kotlin needs a `Job` tree in the runtime
and cooperative cancellation. Yo needs neither:

1. Abort is not cooperative. An aborted task never resumes, and since
   VERDICTS-83 (v0.2.81) the abort walk drops its live locals, newest first.
   So a value that aborts its children in `Drop`, held in a local of the
   parent's body, gives recursive cancellation with no new mechanism. *Probe*
   `sc2`, the program above with both children held through `_scope`: the
   child the parent still owned was aborted with it.
2. There is no async-drop problem: a `Drop` that aborts is synchronous.
   *(From memory:* the lack of an async drop is why tokio has no scoped
   spawn.)
3. `sc2` also showed the one trap: the child whose handle had been moved
   into a `join` kept running, because a join consumes the handle. A scope
   must wait on its children without giving them up, which is what
   `timeout` already does with a join wait.

**Proposed surface** (`std/async`, no compiler change):

```yo
{ TaskScope } :: import("std/async");

fetch_all :: (fn(urls : ArrayList(String), io : Io) -> Impl(Future(Result(ArrayList(Page), HttpError))))(
  io.async({ urls }(io : Io) => {
    mut(scope) := TaskScope(Result(Page, HttpError)).new();
    for(urls, url => {
      scope.spawn(fetch(url, io), io);
    });
    // The first .Err aborts and joins the rest before this resolves.
    io.await(scope.try_join_all(io))
  })
);
```

| Member | Meaning | Kotlin |
| --- | --- | --- |
| `TaskScope(T).new()` | a move-only value that owns its children; `!Send` | `coroutineScope { }` |
| `scope.spawn(f, io)` | start a child; the scope keeps the handle | `launch`, `async` |
| `scope.join_all(io)` | consumes the scope; `ArrayList(Option(T))` in spawn order, `.None` for an aborted child | `supervisorScope` |
| `scope.try_join_all(io)`, for `T = Result(U, E)` | `Result(ArrayList(U), E)`; the first `.Err` aborts and joins the siblings | `coroutineScope` |
| `scope.abort_all()` | abort every child now | `cancelChildren()` |
| `Drop` | aborts every child still owned | a cancelled parent |

- **The invariant.** A task spawned through a scope is terminal or aborted
  by the time the scope value is gone. An early `return`, a failed `try`
  and the parent's own abort all drop the scope.
- **Ownership.** Children own what they capture, as with `io.spawn` today
  (a borrowing future cannot be spawned, E0909). A borrowing child is
  `io.spawn_scoped`'s business and stays a compile-time count. The scope is
  a value: returning it hands the children to the caller, which is Kotlin's
  "pass the `CoroutineScope`" with the transfer visible.
- **Errors.** After E-5 a child's failure is the `Result` its handle
  yields, so nothing propagates on its own. The two policies are two method
  names. There is no mode flag and no default policy to remember.
- **Cancellation stays D9's abort.** No `CancellationException`, so
  Kotlin's best-known pitfalls (a `catch` that swallows the cancellation,
  cleanup that must opt out through `NonCancellable`) *(from memory)* have
  no Yo counterpart. This candidate is evidence for D9, not against it.
- **Executors.** Children are same-thread `io.spawn` tasks. A `spawn_send`
  proxy is a handle too and can be owned by the same scope.
- **Verifier.** None; the type has no contract beyond its invariant.

**Sketch.** About 200 lines in `std/async/index.yo` over what AFA-6 leaves:
`io.spawn`, `abort`, a join wait across the children (`_wait_any`'s shape),
and state reads. Tests: the `sc` probe turned around (aborting the parent
stops the children), an early `return`, a failed `try`, the first `.Err`
aborting siblings, result order, nesting, an empty scope. Docs: a section
in `ASYNC_AWAIT.md` (both languages) and one pack line.

**Risks.** (1) A scope that reaches the end of its block unjoined aborts
live children silently. `join_all` consuming the scope makes the correct
path the short one; a debug-build message, like the one for an unobserved
abort, is the fallback. (2) A child aborted in `Drop` whose operation is in
flight lingers in state `-4` until the operation retires. That is safe
because it owns its captures, but "aborted and joined" holds only on the
awaited paths. (3) AFA-6 rewrites the combinators this sits beside, so it
must not land before it.

**What would decide it.** Whether the maintainer wants an owning scope in
`std/async` at all, given that detach-on-drop was chosen twice (Q2); and
AFA-6 having landed.

### K2. A labelled argument may skip defaulted parameters

**Kotlin.** "You can also skip some arguments with default values, rather
than omitting them all. However, after the first skipped argument, you must
name all subsequent arguments." Separately: "When you use named arguments in
a function call, you can list them in any order" ([functions][k-fun]). Kotlin
has both; this candidate takes the first and leaves the second rejected.

**Yo today.** A label documents the argument at its position and nothing
else (E0615, `strip_argument_label`, `src/evaluator/calls/helper.yo:659`). So
only a suffix of the defaults can be omitted. *Probe* `t2`:

```text
error[E0615]: Argument label "tall" does not match the parameter "age" at this position.
Labels document a call and never reorder it: pass the arguments in declaration order.
```

What that costs, in the tree:

- `bind_join_roots_for(…, (kill : bool) ?= true, (holder_may_drop : bool) ?= true)`
  is called twice as `…, kill : true, holder_may_drop : false`
  (`src/evaluator/exprs/initialization-assignment.yo:1766`, `:1893`): the
  default is restated to reach the parameter after it.
- `std/assert.yo:95`, `assert_approx(left, right, epsilon ?= …, msg ?= "")`:
  a message cannot be given without spelling the epsilon.
  `std/time/datetime.yo:495` has the same shape (`nanosecond`, then
  `utc_offset_secs`).
- The order of defaulted parameters becomes API. The first default is cheap
  to override and the last is not, and a new default can only be appended.
- Constructors already do more. *Probe* `t7`:
  `Cfg(name : "a", verbose : true)` skips a defaulted field, and
  `Cfg(verbose : true, name : "b")` reorders. A function call and a
  constructor call look the same and follow different rules.

Yo has no overloading (`FUNCTION_OVERLOADING_POLICY.md`), so defaults are
the one way to give a function a short form. Half a default mechanism pushes
authors to an options struct for two booleans.

**Proposed rule.** A labelled argument binds to the next parameter, at or
after the current position, that has its label, provided every parameter it
passes over has a default. After the first skip every argument is labelled
(Kotlin's rule). Nothing else changes.

```yo
connect :: (fn(host : &str, (port : u16) ?= u16(443), (retries : i32) ?= i32(3), (tls : bool) ?= true) -> Conn)(
  Conn(host : String.from(host), port : port, retries : retries, tls : tls)
);

a := connect("example.org", port : u16(443), retries : i32(3), tls : false); // today
b := connect("example.org", tls : false); // proposed: `port` and `retries` take their defaults
c := connect("example.org", retries : i32(5), tls : false); // proposed: forward only
d := connect("example.org", tls : false, retries : i32(5)); // still E0615: a label never moves an argument back
```

- **The 2026-09-19 ruling stands.** It rejected order-free named arguments
  because "runtime + comptime parameters and partial application give
  argument order meaning" (`plans/archive/LLM_AUTHORING_AUDIT_2026-09-19.md`
  §1). A forward skip keeps declaration order for every argument that is
  written. Q1 asks the maintainer to confirm the reading.
- **No evaluation-order question.** A Kotlin default is an expression run
  at the call. A Yo default is a compile-time value (E1105), so a skipped
  parameter evaluates nothing. The rule is simpler here than in Kotlin.
- **Borrowing.** The two-phase argument rules (E0910) walk arguments in
  declaration order, which is unchanged.
- **Function values.** A function type carries no defaults, so a call
  through one is positional, as today.
- **Diagnostics.** E0615 gains one case: "parameter `port` has no default
  and cannot be skipped".

**Sketch.** One alignment step before binding, shared by every site that
binds a parameter (AGENTS.md lists three; `helper.yo:644` is the shared
rule's home): where the label names a later parameter and everything between
has a default, insert the defaults. The operator pairs' multi-candidate
tuples align per candidate. LSP signature help marks skippable parameters.
`docs/*/FUNCTIONS.md`, `yo explain E0615`, one pack sentence. `src/` may use
it one seed later.

**Risks.** A call that is E0615 today becomes legal, so no program changes
meaning. The alignment must be in the shared rule and nowhere else, or the
binding sites drift again (`TYPE_SYSTEM_SOUNDNESS.md` Phase 2.5).

**What would decide it.** Q1. A census helps: calls whose labelled argument
equals the callee's default and is followed by another labelled argument
(four found by hand in `src/`).

### K3. `yo check --target`, and `--all-targets`

**Kotlin.** "Every expected declaration in the common source set has a
matching actual declaration in every platform-specific source set"
([expect/actual][k-expect]): platform-specific code cannot be wrong for a
platform you are not on. The same page advises "standard language constructs
wherever possible", which is what Yo does: a comptime `cond` over `platform`.

**Yo today.** A platform arm that is not the host's is folded away before it
is evaluated. `testing.instructions.md:202` records it as a pitfall ("a
platform-gated arm is never type-checked on other platforms") with a `perl`
one-liner as the workaround. *Probe* `t5`:

```yo
{ platform, Platform } :: import("std/process");

page_size :: cond(
  (platform == Platform.Windows) => no_such_name(i32(1)),
  true => i32(4096)
);
```

```text
$ yo check t5.yo                                                     -> evaluator OK
$ yo check t5.yo --target x86_64-pc-windows-msvc                     -> unknown option '--target'
$ yo compile t5.yo --target x86_64-pc-windows-msvc --skip-c-compiler -> error[E0401]: Variable "no_such_name" not found.
```

So the evaluator can already do it, and only `compile` exposes it. The cost
shows up in this project's own loop: a Windows- or wasm-only type error is
found by develop's battery after the merge, and AGENTS.md accepts that "one
local box covers no Windows, arm64, TSan, wasm or seed-with-tree-std build".

**Proposed.**

```bash
yo check ./std --target wasm32-wasip1          # evaluate as that target; no codegen, no C toolchain
yo check ./std ./src --all-targets             # every release triple, one report per target
```

**Sketch.** `check` accepts `--target` and sets what `compile` sets
(`src/target.yo`) before evaluation; `--all-targets` loops over
`plans/reference/TARGET_TRIPLES.md`'s list and prefixes each diagnostic with
its triple; `--test-bodies` composes with both. *(verify)*: that evaluating
`c_include` modules for a foreign target needs no target headers (the probe
passed for Windows and WASI on a file that imports `std/process` and
`std/fmt`), and that the incremental cache keys on the target.

**Risks.** Time: `--all-targets` multiplies `check ./std`. Measure before
putting it in Tier 1; a per-file mode limited to files that mention
`platform` or `arch` is the fallback.

**What would decide it.** Nothing but priority. It is the smallest item
here and it removes a documented workaround.

### K4. A failed `assert` shows its source text and site, then its operands

**Kotlin.** The Power-assert plugin rewrites `assert` call sites so that a
failure prints the expression with the value of each subexpression
([power-assert][k-power]). It is experimental; KEEP-0458 turns it into a
`@PowerAssert` annotation any function can carry, with the call-site
information passed as an argument.

For `assert(hello.length == world.substring(1, 4).length) { "Incorrect length" }`
the page's failure output is the message, the assertion's source line, and
under it a diagram giving each subexpression its value: `Hello`, `5`,
`world!`, `orl`, `3`, and `false` for the comparison.

**Yo today.** *Probe* `t4`, `assert((a + i32(2)) == b, "sum")` with `a = 3`,
`b = 4`:

```text
sum (at file:///…/std/assert.yo:39:17)
```

The message, and a location inside `std/assert.yo`. Neither the caller's
line nor the expression nor a value. `assert_eq` prints both sides
(`std/assert.yo:66`) but is not what gets written: `tests/` has 15,793
`assert(… == …)` lines and 45 `assert_eq` calls, and every example in
`pack/context.md` uses the first form. Three documents already own parts of
this: Zig Z4 and `COMPTIME_METAPROGRAMMING_AUDIT` C6 (`source_location()`),
Jai J3 (`caller_location()`, legal only as a `?=` default and filled at each
direct call), Zig Z17 (assertion output).

**Proposed, in two steps.**

*Step 1 (S, with C6).* One sibling of J3's builtin: `caller_source(p)`, also
legal only as a `?=` default, is the source text of the argument passed for
parameter `p`, a compile-time string. It is what Power-assert passes today
("a compile-time generated String passed as an argument") and what C# calls
`CallerArgumentExpression`. (The sketch simplifies `assert`'s generic
`msg`.)

```yo
assert :: (
  fn(flag : bool, (msg : &str) ?= "", (text : &(str, static)) ?= caller_source(flag), (loc : SourceLocation) ?= caller_location()) -> unit
)(
  cond(
    flag => (),
    true => panic(`assertion failed: ${text} — ${msg}, at ${loc}`)
  )
);
```

```text
assertion failed: (a + i32(2)) == b — sum, at t4.yo:5:3
```

It works for every caller, `&&` chains included, costs nothing at run time,
and any user helper can declare the same two defaults.

*Step 2 (M, after 0.3, only if step 1 proves insufficient).* Operand values
for a top-level comparison: at a call whose argument is `l op r`, the
compiler binds both operands to temporaries (the comparison traits take
`&Self`, so nothing moves) and passes a third call-site default, a closure
that formats them through `Debug` when the assertion fails.

- **Macros.** Neither step is a macro: the callee is an ordinary function
  and the call site passes extra arguments, as J3 already proposes.
- **Verifier.** `assert` keeps its meaning; the added parameters are
  ordinary values.
- **No precedence.** The text is the source as written, parentheses
  included.

**Risks.** Step 2 changes how an argument is evaluated at some call sites,
which is the kind of special case the evaluator rules warn against; it needs
its own design. Step 1 does not.

**What would decide it.** C6 and J3 landing (step 1 is a rider on them).
For step 2: an eval-corpus count of failed test runs where the model had to
add a print and rerun to see the operands. Teaching `assert_eq` in the pack
is the alternative that costs nothing and should be tried first.

### K5. A discarded lazy adapter, then a discarded pure call

**Kotlin.** The unused return value checker reports a non-`Unit` value that
is computed and not used, with an annotation as the opt-out
(`@IgnorableReturnValue`, *from memory*). It is experimental in 2.3, in two
modes: marked APIs only, or the whole project (KEEP-0412,
[what's new in 2.3][k-23]).

**Yo today.** E0617 covers a dropped `Result` or future and nothing else.
*Probe* `t6`, all accepted silently:

```yo
twice(a); // a pure call, result unused
xs.len();
String.from("unused");
xs.iter().map(x => (x.* + i32(1))); // a lazy adapter: this statement does nothing at all
```

The KEEP's motivating bug, a forgotten `return` in front of a block's value,
is already a type error in Yo (*probe* `t8`: an `if` without an `else` whose
arm is a `String` is E0601). So the residue is small.

**Proposed, narrowly.**

1. **First (S):** an expression statement whose type implements `Iterator`
   is E0617. A dropped adapter chain is never intended, and Rust marks
   every adapter `#[must_use]` for this reason.
2. **Later:** a discarded call to a function that cannot have an effect
   (no `&mut` argument, no `Io`, no written global, by the mutation
   summary). It waits for
   `issues/fixed/2026-11-11-how-the-checker-knows-a-type-is-interior-mutable.md`:
   until the checker knows which `&T` can write, `cell.replace(v);` would
   be a false positive.
3. **Not proposed:** Kotlin's full mode. `xs.pop();` and `xs.remove(i);`
   are idiomatic, and ATS A2 decided that `Option` is deliberately not
   must-use.

**Sketch.** Step 1 is one more type test where E0617 is raised (the
statement walk in `src/evaluator/exprs/begin.yo`), plus a sweep of `std/`,
`src/` and `tests/` for what it rejects.

**What would decide it.** The sweep's count. If step 1 finds nothing in the
tree, it is still worth having for model-written code, but as a warning.

### K6. A task that reaches a blocking await is a compile error

**Kotlin.** `suspend` colours a function, so the compiler knows which calls
may suspend, and the bridge from blocking code has its own name.
`runBlocking` "is designed to bridge regular blocking code to libraries that
are written in suspending style, to be used in `main` functions, in tests";
"calling `runBlocking` from a suspend function is redundant" and blocks the
thread; and "nested `runBlocking` calls may execute other coroutines' tasks
from the same event loop", which "can lead to surprising and undesired
behavior" ([`runBlocking`][k-rb]). The docs list these as pitfalls because
the compiler does not reject them; IntelliJ ships an inspection instead
*(from memory)*.

**Yo today.** One spelling, two behaviours, chosen by where it is written:
"`io.await` suspends only when written in the `io.async` body itself; in a
function the task calls, it blocks" (`pack/context.md:479`), and
`handle.await(io)` is a blocking poll loop in every context. Inside a task a
blocking await nests the event loop and can deadlock. The check is dynamic:
`YO_ASYNC_STRICT=1` panics at the first one, `yo test` sets it, and it has a
known hole
(`issues/2026-10-24-yo-async-strict-misses-a-blocking-await-during-a-spawns-cold-start.md`).

```yo
settle :: (fn(io : Io) -> unit)({
  io.await(sleep(Duration.from_millis(i64(10)), io)); // a plain fn: this await drives the loop and blocks
});

task :: (fn(io : Io) -> Impl(Future(unit)))(
  io.async((io : Io) => settle(io)) // today: a panic under YO_ASYNC_STRICT, else a nested loop
);
```

**Proposed.** A static rule in the style of D1's reach walk: an `io.async`
body may not reach a blocking await (`io.await` in a plain function,
`handle.await`) through direct calls. The diagnostic names the chain and the
repair.

```text
error: this task reaches a blocking await: task -> settle -> io.await (t.yo:2:6)
  help: make `settle` return its future (`-> Impl(Future(unit))`, an `io.async` body) and await it here
```

- A future-returning function is already Yo's `suspend fun`; the rule adds
  the half Kotlin gets from colouring, without a keyword.
- Calls through a function value or a `Dyn` are not followed; the run-time
  check stays as the backstop there.
- `main`, a `Thread` body and a `test(...)` body are not tasks, so their
  blocking awaits are legal, as `runBlocking` is in `main` and in tests.

**Sketch.** The evaluator already records the await graph (AFA-2, landed)
and summarizes what a function reaches (`mutation-summary.yo`, D1). A third
summary bit, "contains or reaches a sync-context await", is checked at each
`io.async` body. *(verify)*: how many std and `src/` functions the rule
rejects that `YO_ASYNC_STRICT` has never exercised.

**Risks.** A function used from both contexts (blocking from `main`,
reached from a task) must be split into a future-returning core and a
blocking wrapper. That is the right shape, but it is churn in `std/` if such
functions exist in number.

**What would decide it.** The census above, AFA-7 having landed (the cell
fallback gone, so "sync-context await" has one definition), and Q4.

## 3. Riders on candidates other documents own

| Kotlin | Owner | What Kotlin adds |
| --- | --- | --- |
| `p.copy(age = 31)` ([data classes][k-data]) | Rust L5, functional record update | L5 is rejected (VERDICTS-108 §2): the Yo shape is `mut(q) := p; q.age = 31;`, and a `...` in a record value or a constructor call is E0012 |
| `x in 1..10` | Rust S2, container parity | `Range.contains` and `RangeInclusive.contains` are missing (*probe* `t2`: E0610); `str` has no `is_empty` either (*probe* `t8`). Methods, not an `in` operator |
| `Flow`: a cold stream collected inside the collector's coroutine | `GENERATORS.md` Q9, async generators | *Judgment:* Q9's open rule, "a `next` future dropped while the body is at an `await`", does not arise in `Flow`, because the producer runs inside the collector's own task and `emit` calls back into it. Internal iteration is worth one paragraph when G-6 is designed |
| `class A(b : B) : I by b` ([delegation][k-deleg]) | `DERIVE_TRAITS.md`, `derive_rule` | *(premise stale, re-decide: there is no `derive_rule`; a user derivation is an `EXTENSIBLE_DERIVE` shape form, RF-1/RF-2.)* The 2026-12-02 reading: a std rule `derive(W, Forward(Tr, field))` would cover it with no language change; *(verify)* that a derive rule can enumerate a trait's methods |
| `groupBy`, `associateBy`, `chunked`, `windowed` | Rust S1, iterator adapters | names stay Rust's (`STD_RUST_ALIGNMENT.md`); `ArrayList` has `chunks` and `windows`; a grouping collector is the one shape with no Rust-std name |

## 4. Rejected

| Kotlin feature | Why not |
| --- | --- |
| [Smart casts][k-casts] and flow-sensitive nullability | A place whose type changes between two lines is an inferred fact a reader must replay. Kotlin itself limits it to stable `val`s *(from memory)*. In Yo the check would also have to follow moves and borrows: an `Option(T)` narrowed to `T` and then moved leaves a place with no type to go back to. `match`, `try(opt)` and `x := match(opt, .Some(v) => v, .None => return(…))` bind a new name instead, which is the borrow checker's unit of reasoning |
| Lambdas with receivers, implicit `this` and `it`, [type-safe builders][k-builders], `@DslMarker` | Names that appear with no declaration at the use site: the reason Jai's `using` and Zig's `usingnamespace` were rejected. `@DslMarker` exists to repair the ambiguity implicit receivers create. `build.yo` shows the alternative: records and ordinary calls |
| [Scope functions][k-scope] (`let`, `run`, `with`, `apply`, `also`) | Five spellings of "bind a name, then use it", told apart by receiver against argument and by what is returned. A block is already an expression, `mut(x) := …` configures a value, and `Option` has `map` and `inspect`. One canonical spelling |
| Trailing-lambda syntax, `f(x) { … }` | "Calls: always immediate parentheses" and the brace rule (`plans/reference/BRACE_BLOCKS.md`): a `{ … }` after a call would be a third meaning for braces. A closure is the last argument |
| [Context parameters][k-ctx] (KEEP-0367) | Resolved at the call site "by searching for matching context values in the current scope", by type. It is lexical, so it is not the dynamic scoping `ALLOCATOR_PLACEMENT.md` §8 rejects, but it removes the argument from the call, and `io` at the call is how a reader and `yo effects` see what a function can do. Kotlin's own page lists the ambiguity error and an experimental explicit-argument escape. Reopen only with a measured boilerplate count after E-6, which already removes the bundle argument from `io.await` and `io.spawn` |
| Non-local `return`, `break` and `continue` from a lambda ([inline functions][k-inline]) | In Kotlin a bare `return` in a lambda always means the enclosing function and is legal only when the callee is `inline`, so legality depends on the callee's declaration. Yo follows Rust: `return` in a closure leaves the closure, and `break` in one is rejected (*probe* `t3`). After E-5, `try(m.with_lock(v => …))` carries a failure out of a closure as a value. E-5 deletes the last non-local exit because no contract can see one; this would add another |
| Order-free named arguments; defaults that are call-time expressions | The first is the 2026-09-19 ruling (K2 keeps it). The second: E1105 is by design, and the workaround is rare: 29 occurrences of `?= .None` in `std/` and `src/`, 16 of them the allocator. J3's `caller_location()` is the one call-time default worth having |
| Properties, getters and setters, backing fields, [`by lazy`, observable delegates][k-delprop] | A field read that runs code hides a cost. `OnceCell` and `LazyCell` (Rust S3) are the explicit forms |
| Cooperative cancellation: `CancellationException`, `isActive`, `NonCancellable` | `USER_DEFINED_IO_EXECUTORS.md` D9: "a cancellation the task can catch and ignore is a second cancellation protocol beside `Drop`". Kotlin's experience supports D9 |
| An ambient coroutine context: `Dispatchers` and the `Job` found through `coroutineContext` | An `Io` is a value passed as an argument, and one `Io` is one thread's loop. `spawn_blocking` and `io.spawn_send` name the thread crossing at the call |
| `infix` functions, the `in`, `?.`, `?:`, `!!` operators, `invoke` and `componentN` conventions | The operator set is closed and has no precedence (`plans/reference/OPERATOR_SET_AND_PRECEDENCE.md`); each has a method |
| `tailrec` | Useful in principle: `recur` promises nothing (`docs/en-US/FUNCTIONS.md`: "guarantees no tail-call elimination") and `-O0` stack exhaustion is a known pitfall. Measured 2026-12-11 (VERDICTS-108 #2402): a drop-free tail `recur` to 60,000,000 runs at `--optimize 2` under gcc 14.3 and clang 21.1 (the C compiler makes the sibling call a jump) and exits 139 at `--optimize 0`; with a drop pending after the call it exits 139 at `-O2` too, since the drop runs after the call. No issue records a tail-recursive loop overflowing, and C has no portable guarantee. **Ruled 2026-12-11: not as a position-based jump, and not in 0.3**; reopen on the first such report or the SICP port, as Rust's explicit `become` (an error where it cannot jump) |
| Exceptions, `try`/`catch`/`finally`, a catch-all `runCatching` | `ERRORS_AS_VALUES.md`. Kotlin's rich-errors proposal (KEEP-0441, KEEP-0462) argues the same direction |
| Classes, inheritance, `open`, companion objects | `struct`, `enum`, traits, `Dyn(Trait)`, namespace structs |
| `@Deprecated(replaceWith = …)`, [`@RequiresOptIn`][k-optin], [binary compatibility validation][k-abi] | Good designs for a language with users: a deprecation that carries its own rewrite, an unstable API that needs an opt-in at the use site, an API dump checked in CI. Yo has one user, no deprecation windows, and `yo fix` owns migrations. Rust T6 parks the API-diff gate with "reopen with a second user"; these three wait on the same trigger |
| A compiler-plugin API | Comptime and, since RM-3, the `EXTENSIBLE_DERIVE` shape forms (RF-1, v0.2.88–89) are the extension point (`derive_rule` is deleted). *(From memory:* Kotlin's plugin API changes between releases, and KSP exists to shield annotation processors from it.) |

## 5. Lessons that are not features

- **Structured concurrency won by default, not by availability.** Kotlin
  made the unstructured form the marked one. K1 only makes the structured
  form available; Q2 asks whether the default should follow.
- **The build as a program has a known cost.** *Judgment:* Gradle's Kotlin
  DSL made builds programmable, and tools can no longer edit them. Yo's split,
  `yo.toml` as data that `yo add` edits and `build.yo` as the program,
  avoids that. Keep dependencies out of `build.yo`.
- **K2's lesson is one frontend.** JetBrains rewrote the frontend so the
  compiler and the IDE share it *(from memory)*. Yo has that; a second analysis path in
  `src/lsp/` would be the regression to refuse.
- **Trusted contracts rot.** `kotlin.contracts` are unchecked and still
  experimental after years *(from memory)*. Yo's contracts are proved or reported as
  `assumed`; `--strict` is the gate that keeps it so.

## 6. Suggested order, and the open questions

| Order | Candidate | Why first |
| --- | --- | --- |
| 1 | K3 `yo check --target` | smallest; removes a documented workaround; pays in this repo's own Tier 1 |
| 2 | K1 `TaskScope` | the measured hole (orphaned children); std only; best decided while AFA-6 rewrites `std/async` |
| 3 | K2 label skips | small; the constructor/function inconsistency is already in the language |
| 4 | K6 static blocking-await rule | replaces a run-time check with a known hole; Q4 is time-sensitive |
| 5 | K4 step 1 | a rider on C6 and J3 |

K5 and K4's step 2 wait for their triggers.

| | Question | Recommendation |
| --- | --- | --- |
| **Q1** | Is a forward skip over defaulted parameters (K2) inside the 2026-09-19 rejection of order-free named arguments? | No. Every written argument stays in declaration order. Adopt the skip, keep reordering rejected, and leave constructors as they are |
| **Q2** | Once `TaskScope` exists, does a dropped `JoinHandle` still detach? | Yes. It is Tokio's rule, std is aligned to Rust, and a fire-and-forget `io.spawn(f);` stays correct. *Judgment:* `USER_DEFINED_IO_EXECUTORS.md` §9 reads as abort-on-drop for a `spawn_send` proxy ("aborting or dropping the proxy fires a `Waker`"); if that is intended the two handles differ, and that plan should say which |
| **Q3** | One scope type with a policy flag, or two method names (K1)? | Two names, `join_all` and `try_join_all`. A policy a reader must look up at the constructor is the hidden state the house filter rejects |
| **Q4** | Should the blocking bridge have its own name, `io.block_on(f)`, leaving `io.await` legal only in an `io.async` body (K6)? | *Judgment:* yes in principle. It is Rust's split and Kotlin's, and it turns the pack's sentence into a rule. Do not fold it into E-6b, which is in flight; run it as its own `yo fix` migration after E-6c, and adopt K6's static rule either way |
| **Q5** | Operand values in `assert` (K4 step 2): a compiler feature, or teach `assert_eq`? | Step 1 and the pack idiom first; step 2 only on eval evidence |
| **Q6** | `yo check --all-targets` in Tier 1 (K3)? | Yes, for a PR that touches a file naming `platform` or `arch`, once its time is measured |

## Sources

Read 2026-12-02. Kotlin documentation: [coroutines basics][k-basics],
[exception handling][k-exc],
[cancellation and timeouts](https://kotlinlang.org/docs/cancellation-and-timeouts.html)
(not readable, see the top), [`runBlocking`][k-rb], [functions][k-fun],
[inline functions][k-inline], [power-assert][k-power],
[expected and actual declarations][k-expect], [context parameters][k-ctx],
[what's new in 2.3][k-23], [binary compatibility validation][k-abi], and the
pages linked from §1 and §4. KEEP proposals, in
<https://github.com/Kotlin/KEEP/tree/main/proposals>:
`KEEP-0367-context-parameters.md`,
`KEEP-0412-unused-return-value-checker.md` ("Experimental in 2.3"),
`KEEP-0438-name-based-destructuring.md` (a design proposal with no target
version), `KEEP-0441-rich-errors-motivation.md` and `KEEP-0462-rich-errors.md`
(existence checked; status not), `KEEP-0458-power-assert-explanation.md`
("Prototype available in 2.4.0-Beta2").

## Maintenance

As for the Rust, Zig and Jai documents: an adopted candidate moves into the
plan that lands it, with a dated pointer here; a rejected one moves to §4
with the reason; the *(verify)* and *(from memory)* marks are re-checked
before any PR acts on them.

[k-null]: https://kotlinlang.org/docs/null-safety.html
[k-casts]: https://kotlinlang.org/docs/typecasts.html
[k-sealed]: https://kotlinlang.org/docs/sealed-classes.html
[k-data]: https://kotlinlang.org/docs/data-classes.html
[k-value]: https://kotlinlang.org/docs/inline-classes.html
[k-ext]: https://kotlinlang.org/docs/extensions.html
[k-scope]: https://kotlinlang.org/docs/scope-functions.html
[k-builders]: https://kotlinlang.org/docs/type-safe-builders.html
[k-deleg]: https://kotlinlang.org/docs/delegation.html
[k-delprop]: https://kotlinlang.org/docs/delegated-properties.html
[k-fun]: https://kotlinlang.org/docs/functions.html
[k-inline]: https://kotlinlang.org/docs/inline-functions.html
[k-contracts]: https://kotlinlang.org/api/core/kotlin-stdlib/kotlin.contracts/
[k-basics]: https://kotlinlang.org/docs/coroutines-basics.html
[k-exc]: https://kotlinlang.org/docs/exception-handling.html
[k-rb]: https://kotlinlang.org/api/kotlinx.coroutines/kotlinx-coroutines-core/kotlinx.coroutines/run-blocking.html
[k-flow]: https://kotlinlang.org/docs/flow.html
[k-strings]: https://kotlinlang.org/docs/strings.html
[k-ranges]: https://kotlinlang.org/docs/ranges.html
[k-seq]: https://kotlinlang.org/docs/sequences.html
[k-ksp]: https://kotlinlang.org/docs/ksp-overview.html
[k-expect]: https://kotlinlang.org/docs/multiplatform/multiplatform-expect-actual.html
[k-ctx]: https://kotlinlang.org/docs/context-parameters.html
[k-power]: https://kotlinlang.org/docs/power-assert.html
[k-23]: https://kotlinlang.org/docs/whatsnew23.html
[k-optin]: https://kotlinlang.org/docs/opt-in-requirements.html
[k-abi]: https://kotlinlang.org/docs/gradle-binary-compatibility-validation.html
