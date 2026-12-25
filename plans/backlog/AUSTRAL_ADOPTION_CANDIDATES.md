# What to take from Austral: adoption candidates checked against the tree

> **Trued 2026-12-22 (backlog cleanup, against `origin/develop` `3a4b8df9ab`):** AU22 landed: a panic ends the process (row `ERRORS_AS_VALUES.panic-ends-the-process`, VERDICTS-121), so Q1 is answered. F4's two help texts went with `sink` (#2531). The other twenty open candidates are not built; AU1 to AU6, AU8 and AU33 live with the must-consume question (`issues/questions/2026-12-16-should-yo-have-must-consume-linear-types.md`).

> **Read 2026-12-22 ([`VERDICTS-128`](../verdicts/VERDICTS-128-the-0-3-x-series.md)):** there is no v0.4.x. A slot below written "0.4", "0.4 or later" or "0.5+" is not a release: the item is unscheduled until [`ROADMAP`](../ROADMAP.md) names it, and a slot written "0.3.1" or "0.3.x" is the study's suggestion. The language is never frozen (`AGENTS.never-freeze`): a change that had to land "before the freeze or in 0.4" lands in any release, under the roadmap's rule for a breaking change.

**Status:** BACKLOG — research (Fable, 2026-12-16); nothing here is adopted until the maintainer decides each item. Written at the maintainer's request (a language-lessons study of Austral). Intended path: `plans/backlog/AUSTRAL_ADOPTION_CANDIDATES.md`.

The Austral member of the candidate catalogues
([`RUST_ADOPTION_CANDIDATES.md`](../archive/RUST_ADOPTION_CANDIDATES.md),
[`ZIG_ADOPTION_CANDIDATES.md`](../archive/ZIG_ADOPTION_CANDIDATES.md),
[`KOTLIN_ADOPTION_CANDIDATES.md`](KOTLIN_ADOPTION_CANDIDATES.md)), with the same
filter (§0 of the Rust document) and the same discipline: every idea ends with
a verdict and a slot, and the catalogue is pull-only (`plans/README.md`).
It builds on three documents written the same day and repeats none of them:
the gap audit ([`LANGUAGE_FEATURE_CANDIDATES.md`](LANGUAGE_FEATURE_CANDIDATES.md) §8: N3 must-consume types, N7 a restricted `Io`, N2 a package
boundary), the Roc study ([`ROC_ADOPTION_CANDIDATES.md`](ROC_ADOPTION_CANDIDATES.md): RO1 sealed dependencies, RO2 a restricted `Io` as
`global_io`) and the Hylo study ([`HYLO_ADOPTION_CANDIDATES.md`](HYLO_ADOPTION_CANDIDATES.md): H9, its rider on N3; Q2, what a panic in a
scoped thread does). Where an Austral idea is one of those, the row says
"rider on". *Judgment* marks an assessment.

**Rulings respected.** Errors are values (`ERRORS_AS_VALUES.no-handlers`). A
panic ends the process (`docs/en-US/ERROR_HANDLING.md:273`). No macros. `sink`
is being deleted. `for` stays (VERDICTS-120). Verification overhead does not
gate a feature (`DEFAULT_ON_VERIFICATION.D16`). The language is
never frozen (`AGENTS.never-freeze`), so a slot below is an order of work.

**Sources and their limits.** Read on 2026-12-16: the Austral specification,
three of Fernando Borretti's posts and seven files of the compiler's
repository (the list is at the end). Three limits:

- **Austral's capability design was never exercised by a standard library
  with files or sockets.** The repository's `standard/src` holds ten modules:
  `Bounded`, `Box`, `Buffer`, `Equality`, `IO`, `IO.Terminal`, `Order`,
  `String`, `StringBuilder`, `Tuples`. The filesystem and network APIs in the
  rationale and in the capability post are sketches ("Error handling etc.
  omitted for clarity"). Its evidence on capabilities is the argument, and its
  evidence on linear types is one buffer, one box and a terminal.
- **The language has no async, no threads in its library, no task
  cancellation and no generators.** Everything below about `io.await`, abort,
  `gen` and `coro` is this study's reasoning from Austral's rules, not
  Austral's experience.
- The repository's last push is 2025-07-28 (a fix to `Buffer`). No Austral
  program was compiled.

Every "Yo today" claim was checked on `integ-v0290-final` at `92858b5c8` (the
v0.2.90 release candidate) by reading the tree. A claim marked **measured**
comes from a `yo check` or `yo effects` probe (16 files in
`/tmp/fable-austral/probes/`, in no repository; the ones a claim rests on are
inlined) run with `~/Workspace/Yo-wt/coord-logs/v90/bin/yo-final` (reports
`yo 0.2.89`) and that tree's `std`. A claim marked *(verify)* was not run to
ground. Nothing was built, verified or run.

## 0. The verdict

- **Yo already holds most of Austral's positions**, several by the same
  argument: no exceptions and no unwinding, a contract violation ends the
  process, a failure is a value, no macros, no operator precedence, no
  overloading, no runtime reflection, capabilities as parameters with the
  root handed to `main` (§2).
- **Austral's linear types confirm N3's direction and contradict four details
  of the audit's first version** (§5.1):
  - The abort rule ("not live across an `io.await` in a body that can be
    aborted") refuses the type N3 generalizes. **Measured**: a
    `ScopedJoinHandle` live across an `io.await` checks clean today (`l5b`),
    because the abort walk drops it. The rule has to be E0938's own: `Drop` on
    a must-consume type is the abandon path, and only the abort walk calls it.
  - "The type may not implement `Drop`" contradicts the same precedent. With
    `Drop` present, a consumer cannot take the value apart: **measured**,
    destructuring a `Drop` type is E0901 (`l2`). Austral consumes by
    destructuring inside the declaring module; N3 needs that rule.
  - `?Drop` is the wrong spelling. `Drop` is the trait of types that *have* a
    destructor, so every type variable is already "maybe not `Drop`". The
    bound that is relaxed is an auto trait in the shape of `Send`:
    `impl(Txn, !Discard())` and `generic(T : ?Discard)`.
  - `try` is the cost the audit did not name. **Measured** (`l1`): a
    must-consume value live at a `try` is an error at the `try`. Austral's
    rationale predicts it, and Austral has no `try`.
- **Austral's capability model finds a fifth door around `Io` that the Roc
  study did not list.** **Measured** (`c2`, `c3`): a function handed an `Io`
  once keeps it in a module-level `Cell` or `RefCell`, and a later function
  with no `Io` in its signature awaits on the event loop with it. `yo effects`
  reports that function as `(none)`. Austral closes this door by having no
  global state.
- **Yo should not make `Io` linear and should not derive the ambient table
  from a root capability.** What linearity buys Austral is that a capability
  cannot be kept past the call, and that comes from the region on the borrow,
  not from the universe. Yo ruled that `Io` carries no origin (EX §15.3). The
  same effect is reached by a report (AU11), a sealed default (RO1) and
  revocation by ticket (AU12). Austral itself keeps `printLn`, `abort` and
  the argument list free of any capability (**read**:
  `lib/builtin/Pervasive.aui`).
- **Two Austral ideas are new to the backlog and cheap**: a dependency's
  trust surface pinned by hash in the lock file (AU13, Borretti's "auditing"
  future work), and a per-call restricted `Io` that is revocable, built on the
  generation tickets `std/heap` already uses (AU12, his remedy for
  "irrevocability").
- **35 ideas, one row each** (§4): 8 adopt, 2 investigate, 9 riders on N3, N2,
  N10, RO2, L4 and Z16, 9 already matched or planned, 7 rejected.

The ranked top five (§8 has the order and the first steps):

| # | Candidate | Why it ranks here | Slot |
| --- | --- | --- | --- |
| 1 | **AU1 to AU6.** N3's first version, corrected | Four details of the audit's design are wrong against the tree or against Austral's experience, and one of them makes the feature refuse its own precedent. The correction is a rewrite of a question doc, not a build | amend the question now; build in 0.4 |
| 2 | **AU11.** A kept capability is reported, and denied to a sealed dependency | A measured hole in the sentence `CAPABILITIES.md` opens with. One more kind in SG-1's walk, one more word in RO1's list | 0.3.x (A2, A3) |
| 3 | **AU13.** The trust surface of a dependency is pinned by hash | "Auditable by people" needs a list of what a person must read and a signal when it changes. RO1 says whether a dependency may use `unsafe`; this says whether the unsafe code changed | 0.3.x (A3), before the registry |
| 4 | **AU12.** A per-call restricted `Io` is ticketed and revocable | N7's sketch (`io.restrict(policy)`) keeps its policy in a local, which EX §15.3 makes E0923. The registry ticket of VERDICTS-79 gives the same call without an origin, and a stale copy panics | with EX-3, 0.3.3 to 0.4 |
| 5 | **AU21 and AU22.** The error taxonomy as a page, and the panic ruling as a decision row | The tree says two things about a panic in a thread. One row settles it, and H5, N3 and N8 all rest on it. The taxonomy decides DM-5's sweep of 164 "panics" lines | row now; page at v0.3.0's docs pass |

## 1. Austral in brief

All **read** on 2026-12-16.

- **Goal.** "The language must be simple enough to fit in a single person's
  head", with simplicity "defined in terms of Kolmogorov complexity: … a
  system is simple when it can be described briefly". Two tests: "language
  lawyering should be impossible" and "a programmer should be able to learn
  the language in its entirety by reading this specification". The
  specification's normative part is about 7,800 words; its rationale is about
  15,000 (word counts of the HTML page).
- **Two universes.** Every type is declared `Free` or `Linear`. A type that
  contains a linear type is linear. A value of a linear type "must be used
  once and exactly once". There are no destructors: a value is consumed by
  passing it to a function or by destructuring it.
- **Generics.** A type parameter has a kind: `Free`, `Linear` or `Type`. A
  `Type` parameter accepts both, and its values "are treated as though they
  were `Linear` … since this is the lowest common denomination of behaviour".
- **Borrowing.** `&x` and `&!x` make a reference in a nameless region that
  cannot leave the expression. `borrow x as r in R do … end` names the region
  for a block. References are `Free`. The region is a type argument
  (`&[T, R]`), so a reference's type cannot be written outside its region.
- **The checker.** The rules are 295 words of the specification.
  `lib/LinearityCheck.ml` is 778 lines.
- **Capabilities.** A capability is a linear value of an opaque type. The
  entry point receives a `RootCapability`; every other capability is made by
  a function that takes a reference to a broader one. The FFI is the hole:
  "all guarantees are lost at the FFI boundary", and a module that uses it
  carries `pragma Unsafe_Module`.
- **Errors.** Five categories. A contract violation terminates the program;
  a failure is an `Option` or `Either` value. There is no propagation form.
- **Modules.** An interface file and a body file per module. The compiler is
  whole-program ("Separate compilation is not supported").

The linear file API from the rationale, shortened:

```text
module Files is
    type Path: Linear;
    type Filesystem: Linear;
    generic [R: Region]
    function getRoot(fs: &[Filesystem, R]): Path;
    function append(path: Path, name: String): Path;
    generic [R: Region]
    function readFile(path: &[Path, R]): String;
end module.

function main(root: RootCapability): ExitCode is
    let fs: Filesystem := getFilesystem(&root);
    let r: Path := getRoot(&fs);
    let p: Path := append(r, "var");
    doSomething(p);
    releaseFilesystem(fs);
    surrenderRoot(root);
    return ExitSuccess();
end;
```

## 2. Where Yo and Austral already agree

Listed so nobody proposes it again.

| Austral | Yo today | Where |
| --- | --- | --- |
| "There are no exceptions and no stack unwinding" | A function leaves only through its own `return`; `ctl` and `unwind` are deleted | `ERRORS_AS_VALUES.no-handlers` |
| A contract violation (overflow, division by zero, an index out of bounds, a failed precondition) terminates the program, and no cleanup runs | The same list traps at every `-O`, rc 134 | `SAFE_MODE.traps`; `docs/en-US/ERROR_HANDLING.md:273` |
| A failure condition is a value, and "a linear type system can force the programmer to check result codes" | `Result(T, E)`; a dropped `Result` or future is E0617 | `src/diagnostics.yo:258`; ATS A2 |
| Allocation failure is a value, with a twin that aborts (`allocateEmpty` beside `safeAllocateEmpty`) | An explicit allocator call returns a `Result`; the global allocator panics | `docs/en-US/EXPLICIT_ALLOCATORS.md:434`; `NO_LIBC_BY_DEFAULT.md:81` |
| A function that takes a linear value and can fail hands it back (`makeBox(val: T): Either[Box[T], T]`) | "a failure never drops the payload it was given" | `YO_DESIGN.error-style` |
| The entry point receives the root capability | `main :: (fn(io : Io) -> unit)` | `docs/en-US/CAPABILITIES.md` |
| A capability cannot be made from nothing: its type is opaque outside its module | In safe code an `Io` is "passed and copied, never constructed"; `Io.native()` is refused in safe code (**measured**, `c4`); its fields go private at UA-B (v0.2.93) | `std/prelude.yo:14243`; VERDICTS-112 |
| Arithmetic traps; `ModularArithmetic` is the explicit wrapping form | `+` traps; `wrapping_*` | `SAFE_MODE.traps` |
| "No arithmetic precedence, no syntactic precedence rules of any kind" | E0003 | `OPERATOR_SET_AND_PRECEDENCE.no-precedence` |
| No macros, no syntax extension, no new infix operators | The same three | `REMOVE_MACROS.D1` to `D15`; `OPERATOR_SET_AND_PRECEDENCE.closed-set` |
| No overloading beyond type classes | No overloading; trait dispatch is not overloading | `FUNCTION_OVERLOADING_POLICY.no-overloading` |
| No implicit type conversions | Integer types never mix; no deref coercion; an erasure into `Dyn` is spelled | `pack/context.md:87`; decision 44 |
| No runtime reflection; no pervasive `NULL` | Comptime reflection only; `Option(T)`, `?*T` | `docs/en-US/TYPE_REFLECTION.md` |
| A linear variable declared outside a loop cannot be consumed inside it | E0901 "moved inside the loop, and the next iteration uses it again" (**measured**, `l4`) | `VALUES_AND_OWNERSHIP.2` |
| No partial move out of a record: a path "must end in the `Free` universe"; take the record apart instead | "No partial moves"; destructuring, `take`, `replace` | `VALUES_AND_OWNERSHIP.19` |
| Borrowing with regions that are declared, never inferred across a function | Origins: declared at contracts, checked defaults elsewhere | `REFERENCES_AND_ORIGINS.md` §6, the Austral row |
| An instance is unique in the program | One impl per type and trait (E0612) | `plans/reference/TRAIT_COHERENCE.md` |
| The compiler emits C | The same | `AGENTS.md`, "Architecture" |

## 3. Where Yo deliberately differs

Each row is a recorded decision. "Reopen?" says whether Austral's experience
is a reason to look again.

| Austral | Yo | Decision | Reopen? |
| --- | --- | --- | --- |
| No destructors: "there are implicit function calls" otherwise, and "destruction order can change without the code changing" | `Drop` runs once, automatically | `VALUES_AND_OWNERSHIP.45` | No. N3 adds the opt-out for the types that need it (§5.1) |
| Every type is `Free` or `Linear`, and every generic states which it takes | Affine by default; `Copy` and `Clone` are opt-in | `VALUES_AND_OWNERSHIP.2`, `.36` | No. Take the linear universe as an opt-in marker, not as a second default |
| Contract violations cannot be ruled out statically: "Z3 is 300,000 lines of C++ … we sacrifice absolute safety for implementational simplicity" | A Z3-backed verifier; a proved check may be erased | `DEFAULT_ON_VERIFICATION.D14` | No. It is the choice that defines Yo. Austral's rationale names the cost Yo accepted |
| No propagation form: every failure is matched by hand | `try(expr)`, with `From` on the error | `ERRORS_AS_VALUES.try` | No. But `try` is where linearity costs (AU2) |
| Capabilities are linear: destroyed, surrendered, never copied | `Io` is `Copy`, `!Send`, `!Sync`, and carries no origin | decision 36; `USER_DEFINED_IO_EXECUTORS.md` §15.3 | No (AU10) |
| Every effect needs a capability from the root (in the design; `printLn` and `abort` are free in the library) | A closed ambient table of twelve operations | `AGENT_ONLY_POSITION.md` §3.3, Q3 | No (AU9) |
| No global state | Module-level bindings, `mut(...)` and `thread_local(...)` | `docs/en-US/MODULES.md:78`; `docs/en-US/THREAD_SAFETY.md:281` | In part: AU11 reports one use of it |
| An interface file and a body file | One file; `export(...)`; `_` members are private | `MEMBER_VISIBILITY.underscore-private` | No (AU26) |
| No type inference: every local is annotated | Signatures are written; a local's type is inferred | `REFERENCES_AND_ORIGINS.md` §6, "LLM authorship wants contracts explicit" | No (AU31) |
| No first-class async | `io.async`, `io.await`, `gen`, `coro` | ROADMAP, "the final 0.3 surface" | No |
| The basic arithmetic operators cannot be overloaded | Operator traits (`Add`, `Rem`, `Shl`, …) | `STD_RUST_ALIGNMENT.md` §9 | No |
| A compiler small enough to read (12,000 lines in the design post; 134 files and 568 KB of OCaml today) | 355,754 lines of Yo in `src/` (**measured**) | — | No (AU19) |

## 4. The ideas, one row each

Columns: what it is; Yo today (checked); fit for agent-written, verified code;
cost and risk; recommendation; slot.

### 4.1 Linear types

| Id | What it is | Yo today | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| AU1 | **Two universes, and linearity by containment.** A type is linear when it is declared so or when a field or a case holds a linear type; declaring such a type `Free` is an error | The marker for one type is a registry of struct ids filled where `io.spawn_scoped` makes a handle (`g_scoped_handle_types`, `src/types/utils.yo:558`), and `_holds_scoped_inner` walks fields, tuples, arrays, enum payloads and a future's captures. That is containment, written for one type. `Send` and `Sync` are auto traits with `impl(T, !Send())` (`std/prelude.yo:14255`) | High | S inside N3: the walk exists | **Rider on N3**: the marker is an auto trait, `impl(Txn, !Discard())`, derived by containment as `Send` is (§5.1) | with N3, 0.4 |
| AU2 | **The use-once rules.** Used once in every branch or in none; not consumed in a loop it was declared outside of; no `return` with an unconsumed value; a linear expression cannot be a discarded statement. "A small set of simple rules", with no exception for a loop that provably runs once | The affine half exists: a move on one branch is accepted and the other branch drops (**measured**, `l3`); a move in a loop is E0901 (`l4`). The exit half exists for one type: E0938 at the end of a block, a `return`, a `break`, a `continue` and a `try` (`src/evaluator/utils.yo:3759`, `3781`), and at an assignment over a live place (`src/evaluator/exprs/assignment.yo:3387`) | High: a protocol error is a type error with no solver | The cost is `try`. **Measured** (`l1`): `h` live at `v := try(step(n));` is E0938 "still live at this `try`, which may return here". Every `try` between acquiring and consuming is an error | **Rider on N3**: adopt the rule list as written; say in the design that `try` is refused and why (§5.1) | with N3 |
| AU3 | **A destructor is an ordinary function.** It has a name, takes arguments, returns a value and may fail. Inside the declaring module it consumes the value by destructuring it | `Drop` takes `&mut self`, returns `unit`, cannot await. Destructuring a value whose type implements `Drop` is E0901, "moving its fields out would skip its destructor" (**measured**, `l2`) | High: `close(self, io) -> Impl(Future(Result(unit, IoError)))` is the consumer std already has for `File` | S: one rule in the destructuring check | **Rider on N3**: destructuring a `!Discard` value in its declaring module consumes it and does not run `Drop` | with N3 |
| AU4 | **No implicit cleanup on any exit.** Austral can say this because it has no cancellation: a function's exits are all in its text | An aborted task is released with its locals (`docs/en-US/ASYNC_AWAIT.md:598`), and a dropped suspended `gen` or `coro` drops the locals of that state. E0938 already answers this: the handle is "consumed on every path out of the block that binds it, other than an abort … Only the abort walk drops a handle" (`src/evaluator/utils.yo:3752`). **Measured** (`l5b`): a handle live across an `io.await` checks clean | High | The audit's rule would refuse this. Getting it wrong makes N3 unusable in async code, where its examples live | **Rider on N3**: `Drop` on a `!Discard` type is the abandon path; the compiler calls it only from the abort walk. A type with no `Drop` is not live across `io.await`. Not live across `yield` in either case (§5.1) | with N3 |
| AU5 | **Generics choose a universe, and a container of linear values has a different API.** `Buffer[T: Type]` has `destroyEmpty`; `destroyFree`, `nth`, `storeNth` and `fill` need `T: Free`; a linear element is reached by `swapNth` and `swapTransform` | Every generic may drop a `T`. `?Sized` relaxes a default bound (`docs/en-US/DATA_TYPES.md:94`) | High: confirms the audit's polarity and its list | **Read**: 6 of `Buffer`'s 24 functions and 2 of `Box`'s are `Free`-only. In Yo each method of `Option`, `Result`, `Box` and tuples that can discard a payload keeps `where(T <: Discard)` *(verify: the count)* | **Rider on N3**: opt in per generic with `?Discard`; `ArrayList` stays refused in the first version; audit the four types method by method | with N3 |
| AU6 | **Nothing leaks a linear value.** No shared ownership, no global, no `forget` | No `forget` in `std/` (**measured**, grep). A cycle of `Rc` leaks (`docs/about/en-US/PHILOSOPHY.md`); a module-level binding never ends; a detached task may be pending at exit; `exit` and a panic end the process | Medium | None if stated: `Rc`, `Arc`, cells, collections, channels and module-level bindings refuse a `!Discard` type by not opting in | **Rider on N3**: the guarantee is "no path in the function's text discards it", not "a consumer runs". Write that sentence in the manual | with N3 |
| AU7 | **Borrowing a linear value**: `&`, `&!`, a named region for a block, references that are `Free` | `&T` and `&mut T` with origins, which name places and are more general than a lexical region. A write through `&mut` over a must-consume value is already caught (the assignment hook of AU2) | — | — | **Have** (decision 43). The Austral row of `REFERENCES_AND_ORIGINS.md` §6 keeps its first half | — |
| AU8 | **Rules, not heuristics.** "There is an infinite number of cases like this … Each of these special cases requires a new heuristic … The former you can understand, the other you can only get used to" | The origin checker follows Rust where Rust accepts (two-phase borrows, temporary lifetime extension, last-use liveness), each a row of `BORROW_CHECKER_COMPLETENESS.md` with a corpus entry diffed against rustc (`scripts/origins-diff-rustc.sh`) | Medium | — | **Reject as a rule for the borrow checker** (a model's prior is Rust, §5.3). **Adopt for N3**: its checker accepts nothing by inference | with N3 |

### 4.2 Capabilities

| Id | What it is | Yo today | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| AU9 | **A root capability for everything**: terminal, clock, files, network all derive from `RootCapability` | `Io` covers the event loop. Twelve operations take nothing (`docs/en-US/CAPABILITIES.md`, "What every function may do"). Ruled 2026-12-09: a report and an allow list, not types (Q3) | Low as types | A parameter on every function that prints or reads the clock. **Read**: Austral's own `Pervasive` exports `printLn`, `abort` and `argumentCount` with no capability, beside a capability-gated `Standard.IO.Terminal` | **Reject** the root for the ambient table. Austral's reason to gate the clock (timing side channels) is met per dependency by RO1's `clock` kind | — |
| AU10 | **Capabilities are linear**: "cannot be duplicated", "surrendered by passing them", "destroyed" | `Io` is `Copy` (`std/prelude.yo:14254`) and origin-free by ruling: "Had `Io` carried an origin, `io.spawn`'s receiver would have had to be `Io(static)`" (`USER_DEFINED_IO_EXECUTORS.md` §15.3) | Low | A linear `Io` cannot be captured by two tasks; every async signature would return it or borrow it | **Reject.** In Austral's own examples the capability is borrowed (`&![NetworkCapability, R]`) and references are `Free`: non-retention comes from the region. Take the effect by AU11 and AU12 | — |
| AU11 | **No global state, so a capability cannot be put aside.** "Capabilities cannot surreptitiously be stored in a global variable for another piece of code to acquire them" | **Measured** (`c2`, `c3`): `G := Cell(Option(Io)).new(.None);`, an `init(io)` that calls `G.set(.Some(io))`, and a `later()` that awaits with `G.get()` check clean, and `yo effects` prints `later: (none)`. A direct `G = .Some(io)` is refused, by the raw-pointer flow rule and not by a capability rule (`c1`). `CAPABILITIES.md:17` says "A function with no `Io` parameter starts no operation on its caller's event loop"; line 47 concedes module variables | High: it is the hole in "the signature is the capability list" that no planned item covers | S on SG-1: the walk already reads bodies. The kind is "reads a module-level binding whose type holds an `Io`, an `Allocator` or a handler" | **Adopt**: a `kept-capability` kind in SG-1; denied to a sealed dependency (RO1); `CAPABILITIES.md:17` corrected (§5.2) | 0.3.x (A2, A3) |
| AU12 | **Attenuation, and its limit.** A narrower capability is made from a broader one (`Filesystem` to a `Path` to a file; "you can't go up"). "Capabilities are, by default, irrevocable"; the remedy offered is an opaque id checked against a table in the parent | N7 sketches `plugin.run(io.restrict(policy))`. EX §15.3 makes a decorator whose state is a local E0923 at `Io.from`, because "a task spawned through the decorator keeps its `ctx` after the frame is gone". `std/heap` solved the same problem for `Allocator`: the state is a registry slot and `ctx` is a ticket with a generation, "so a stale one panics" (`ZIG_STYLE_ALLOCATORS.T6`; `ZIG_STYLE_ALLOCATORS.md` §3.2). `std/fs` passes `AT_FDCWD` at all 21 of its call sites, though the table has the `*at` entries (`std/prelude.yo:14177`) | High: "this call may read one directory" | M on EX-3, std only. A slot check per operation, beside a system call. Risk: a task started under the ticketed `Io` and still running when the call ends | **Investigate** as N7's shape: a closure door that hands its body a ticketed `Io` and ends the ticket on return (§5.2). A `Dir` value with relative-only opens is the same resolution code, later | with EX-3, 0.3.3 to 0.4 |
| AU13 | **Unsafe modules are listed by the build, and audited once.** "A list of unsafe modules in all dependencies (including transitive ones) can be collected by the build system." Future work: the lock file marks each as audited or not, and "the build system makes you go through the unsafe modules of each dependency" | `unsafe(...)` per operation and `yo unsafe-report` by function arrive with UA-A (v0.2.92). RV-1 counts unsafe functions per module in the package's own baseline. A consumer cannot refuse, and nothing records that a person read the code. `yo.lock` v2 holds an integrity hash per package | High: it is what "Auditable by people" audits | S to M on UA-A and SG-1: a hash over a report that already exists, one lock field, one command. Risk: churn if the hash covers more than the trust surface | **Adopt** as a rider on RO1: the lock records a hash of each dependency's trust surface; `yo build` fails when it changes unaccepted (§5.2) | 0.3.x (A3), before the registry |
| AU14 | **`Unsafe` as a capability value** threaded to every foreign call (Borretti's "stricter model") | Blocks and counts (VERDICTS-112) | Low | His own list: a pure foreign function needs it, and every allocating structure holds it | **Reject** | — |
| AU15 | **Surrender the root after setup**: acquire what the program needs, then `surrenderRoot(root)` | `main` can stop passing `io`, but a thread is handed a fresh one. Under RO2 the root's `global_io` decides | Medium: a server that drops file access after reading its configuration | S on RO2: a restricted root `Io` that can only narrow | **Rider on RO2**, after it lands | 0.4 or later |

### 4.3 The discipline

| Id | What it is | Yo today | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| AU16 | **A size the language must stay under**, and "saying no to proposed language features" as a design goal | One budget exists: `pack/context.md` is capped at 24,576 bytes (`scripts/check-docs.py:393`) and is at 24,576 today (**measured**). Nothing counts the language itself. **Measured**: 60 `BK_` builtin names in `src/expr.yo`, 119 error codes in `src/diagnostics.yo`, 187 decision rows, a manual of 39 pages and 150,283 words | High: the freeze makes a baseline for free | S: a script and a baseline file. Risk: a count is gamed by moving surface into std | **Adopt**: a surface ratchet from the freeze, and a three-part admission rule (§5.3) | baseline at v0.2.94; rule from 0.3.1 |
| AU17 | **One way to write each thing** | DM-4 plans a census of synonyms, settled by `yo fmt` or a lint, in stage A3 (`AGENT_ONLY_POSITION.md:266`). TD-1 found no surface form that costs a model (97% to 100% first-attempt pass with the pack) | Medium: it is diff noise for a reviewing model, not an authoring cost | The census is S. A synonym removed after the freeze changes the 0.3 surface | **Have, planned**. One change: run DM-4's census before v0.2.94 and decide then which pairs 0.3 keeps | census before the freeze |
| AU18 | **"If it's not in the source code, it's not happening"**: no implicit function calls | Yo keeps a short list: `Drop` at the end of a block, `From.from` inside `try`, `IntoIterator` in `for`, an operator's trait method, `Display` in a template string, the lend of a method's receiver. The list is in no one place | High: it is the reviewing model's question "what runs here that I cannot see" | S: a table in the manual and the pack, pinned as DC-2 pins the ambient table | **Adopt** as a closed, registered list. A new implicit call is then a decision row | v0.3.0's docs pass |
| AU19 | **A compiler a person can read** (the checker is 778 lines) | 355,754 lines; the evaluator alone is 169,223. Trust comes from other places: a differential oracle against rustc, `PROVEN_CORE.md`, `SELF_VERIFICATION.md` | Low as a target | — | **Reject** the size target. What a person audits in Yo is the spec page and the trust surface (RV-5, AU13), not the compiler | — |
| AU20 | **Strictness**: "minor changes are prone to breaking the build. We posit that this is a good thing" | The same stance by other words: E0617, exhaustive `match`, no shadowing, D11a's mandatory specs | High | — | **Have** | — |

### 4.4 Errors

| Id | What it is | Yo today | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| AU21 | **The taxonomy** (after Sutter and Midori): physical failure, abstract machine corruption, contract violation, allocation failure, failure condition. The first three end the program; the last two are values | The same split, stated in two sentences (`docs/en-US/ERROR_HANDLING.md:3`) and a ladder (`docs/en-US/SYNTAX.md`, "Arithmetic and Failure Semantics"). No rule says which side a new std function's failure is on: 164 `///` lines in std say "panics" and 7 are a `requires` (`AGENT_ONLY_POSITION.md` §2) | High: with D11a every function owes a spec, and the taxonomy is the rule for writing it | S, docs only. Yo has a sixth row Austral lacks: a task that was aborted (`FutureState.Aborted`) | **Adopt** as the first section of `ERROR_HANDLING.md` and three lines of the pack (§5.4) | v0.3.0's docs pass |
| AU22 | **Terminate the program, not the thread.** Terminating a thread "creates the potential for misuse: a programmer could spawn threads, have them crash, and continue running the program, accumulating leaked memory and hanging file handles". Chosen "by a hair", with a test-only flag as the exception | The manual: a panic "ends the process". `BORROW_CHECKER_COMPLETENESS.md:138` (P6, approved, not built): "Panics in a scoped thread propagate at the join (Rust's rule)". The Hylo study's Q2 asks which holds | High: H5 and N3 are sound only if no panic is survived | None: one decision row and one edited sentence | **Adopt** the manual's side: a panic in any thread ends the process, P6's sentence is corrected, and `DECISIONS.tsv` gains the row (§5.4) | now (no surface) |
| AU23 | **Testing a function that must abort** needs a child process, "expensive"; a compiler flag may crash only the thread under test | N8 (tests that expect a trap) proposes the child; `YO_TEST_FORK` exists | — | — | **Have, as N8.** Austral names the same cost and reaches the same answer | — |
| AU24 | **What terminating costs**: a resource the operating system does not reclaim (a lock file, a build directory), and "exporting code through the FFI, terminating the program … is less than polite" | `TempDir`'s cleanup is a `Drop` (`std/fs/temp.yo:73`) and does not run on a panic. Z16 (a replaceable panic handler) is adopted and not built (`ZIG_ADOPTION_CANDIDATES.md:343`) | Medium: no-libc targets and a Yo library inside a C host (RO3) | S | **Rider on Z16**: its use case is this list. Build it with NO_LIBC's P2, which rewrites the panic sink | 0.4 |
| AU25 | **Abstract machine corruption** (a stack overflow) "should terminate" as its own category | A stack overflow is SIGSEGV, rc 139, with no message (`AGENTS.md`, "Common pitfalls"). No alternate-stack handler in `src/` or `std/` (**measured**, grep) | Medium: an agent reads rc 139 as heap corruption | S: a handler on an alternate stack that prints "stack exhausted" and aborts, on POSIX targets | **Rider on N10** (a static stack bound): do the diagnosis first | 0.3.x |

### 4.5 Modules

| Id | What it is | Yo today | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| AU26 | **An interface file and a body file**, "with strict separation between the two" | One file. The interface is computed: `yo effects`, `yo doc`, and as planned `yo context --spec` (RV-5) and the API layer of `yo diff` (FL-3) | Low: two copies of each signature to keep equal | Every signature written twice. Austral did not collect the benefit: its compiler is whole-program | **Reject** the two files. RV-5's page is the interface file, generated | — |
| AU27 | **Check against an interface before the body exists**: "modules can be typechecked against each other before being implemented. This allows system interfaces to be designed up-front, and implemented in parallel" | A module of signatures and contracts with no bodies does not check. `todo()` is adopted and not built (RUST L4); N4 adds the typed hole | High: several agents building against one agreed spec, and D11a's contract written before the body | S (L4 is "one PR") | **Rider on L4 and N4**: this is the reason to build `todo()` now. A stub module is the interface file | 0.3.x |
| AU28 | **Instances only where the class or the type is local**: "you are not allowed to define an instance for a foreign typeclass and a foreign type" | "There is no orphan rule" (`plans/reference/TRAIT_COHERENCE.md:25`); N2 proposes one by package | — | — | **Rider on N2**: a second language that needed the rule. Austral's is per module; N2's per-package rule with the root exempt is the looser and better fit | with N2 |
| AU29 | **A type is opaque unless its definition is in the interface** | Transparent unless a field starts with `_` (E0405) | Low | — | **Have**, with the default the other way round. `Io` and `Allocator` become opaque at UA-B | — |
| AU30 | **Module names are declared, not taken from the file system** | The path is the name | Low | A second naming scheme | **Reject** | — |

### 4.6 Explicitness

| Id | What it is | Yo today | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| AU31 | **No type inference**: "function parameters, local variables, etc. have to have their types annotated" | Signatures, struct fields and module-level typed bindings are written. A local is `x := e`; `(x : T) = e` is the annotated form | Mixed (§5.6) | A closure, a future and a generator have types with no name (`Impl(...)`), so a mandatory annotation needs a new spelling for them | **Reject** as a rule. The evidence is TD-1: 97% to 100% first-attempt pass with inferred locals | — |
| AU32 | **Types flow one way**; a return-polymorphic call needs a cast to say its type | A literal, a `.Variant` and a closure take their type from the slot; nothing is inferred backwards across statements *(verify)* | — | — | **Have** | — |
| AU33 | **The universe of a type is written at its declaration**, "so that the programmer is aware" | `derive(T, Copy, Clone)` and `impl(T, !Send())` are written; move-only is the silent default | Medium | — | **Rider on N3**: `!Discard` is written on the type, never inferred for a declared type from its use | with N3 |
| AU34 | **Readability over writability**: `end if`, keywords over symbols | Calls with parentheses; no keywords | Low: TD-1 measured no syntax cost | A syntax change | **Reject** (TD-3's thresholds are the gate) | — |
| AU35 | **An unsafe module says so at its top** | `pragma(Pragma.AllowUnsafe)` did this and is being deleted for `unsafe(...)` per operation (VERDICTS-112) | — | — | **Have, and moved past**: per operation is finer than per module, and AU13 restores the module-level list as a report | — |

## 5. Notes on the candidates

### 5.1 N3's first version, after Austral

**What Austral confirms.**

- The check is small and local. Austral's is seven use-once rules and 778
  lines. Yo's affine checker has the branch and loop halves (**measured**,
  `l3`, `l4`), and E0938 has the exit half for one type.
- Panic needs no rule. Austral reaches "terminate the program" for the same
  reason N3 needs it: any exit that skips the function's text breaks
  linearity. Its rationale spends eight pages showing that every alternative
  (unwinding, capturing the linear environment at a `catch`) costs more than
  it gives.
- The polarity. Austral makes every generic choose a kind. Its `Buffer` shows
  the bill: one container, two destructors (`destroyFree`, `destroyEmpty`) and
  two ways to read an element (`nth` for `Free`, `swapNth` for the rest). The
  Hylo study reached the same conclusion from `Deinitializable` (H9). Opting
  in at the rare generic is right for Yo.
- A failing consumer hands the value back (`makeBox`). Yo has the rule
  already (`YO_DESIGN.error-style`).

**What Austral contradicts or sharpens.** The audit's first version, row by row:

| The audit's v1 (§5, N3) | Finding | The corrected rule |
| --- | --- | --- |
| The marker is `impl(Txn, MustConsume())`; a generic opts in with `generic(T : ?Drop)` | `Drop` is the trait of types with a destructor. Most types do not implement it, so `?Drop` already describes every type variable, and a model trained on Rust reads `T : Drop` as "has a destructor" | An auto trait `Discard`, derived by containment like `Send`. A type opts out with `impl(Txn, !Discard())`; a generic relaxes the default with `generic(T : ?Discard)`, as `?Sized` does. The name is open; the shape is not |
| "The type may not implement `Drop`" | The precedent implements it: "Only the abort walk drops a handle: its drop aborts the child" (`src/evaluator/utils.yo:3752`). `File` has the same pair in std today: `close(io)` is the consumer and `Drop` calls `close_sync` (`std/fs/file.yo:104`) | A `!Discard` type may implement `Drop`. It then means "abandoned", and the compiler calls it from one place only: the walk that releases an aborted task's frame |
| "A must-consume local may not be live across an `io.await` in a body that can be aborted … A scoped child is fine" | Every `io.async` body can be aborted, a scoped child included ("An aborted parent drops the handle in its abort walk, which aborts the child"). The rule refuses a second scoped child (**measured**, `l5b` checks clean today) and a transaction whose statements await | Live across `io.await` only if the type implements `Drop`. A type with no `Drop` keeps the audit's rule |
| "Not live across a `yield`" | Stands, and for a stronger reason than the audit gives: a consumer's `break` out of a `for` over a generator is an ordinary exit that the generator's text cannot see | Not live across `yield` in `gen` or `coro`, with or without `Drop` |
| "Consuming is passing it by value or destructuring it" | Destructuring a `Drop` type is E0901 today (**measured**, `l2`) | Destructuring a `!Discard` value in its declaring module consumes it and does not run `Drop`. Outside the module `_` privacy already refuses it (E0405) |
| (not stated) | `try` is a `return`. **Measured** (`l1`): E0938 at the `try` | `try` with a live `!Discard` value is an error, by design. The repair is to consume before the `try`, to match on the `Err` and consume there, or to put the protocol behind a closure door |
| (not stated) | `drop(x)` ends a value early (`VALUES_AND_OWNERSHIP.45`); an assignment over a place drops the old value; a temporary is dropped at the end of its statement | All three are the same error. E0938 has the hooks for the last two (`assignment.yo:3387`; "the end of this statement", `begin.yo:1491`) |
| "E0938 becomes a declaration on `ScopedJoinHandle`" | E0938's type is also second-class (E0909: never returned, stored or passed by value), which a general must-consume value is not | The exit rule becomes the declaration. E0909 stays a separate rule of the handle |

The probe behind the third row, which checks clean on the release candidate:

```yo ignore
outer :: (fn(io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    h1 := io.spawn_scoped(work(io));
    h2 := io.spawn_scoped(work(io));
    io.await(yield_now(io)); // h1 and h2 are live here
    a := io.await(h1.join(io)); // h2 is live here
    b := io.await(h2.join(io));
    match(a, .Some(x) => match(b, .Some(y) => (x + y), .None => i32(0)), .None => i32(0))
  })
);
```

**The cost of `try`, stated plainly.** Austral's rationale rejects "Solution
A" (exceptions as sugar over result values) for linear code because it
"requires all functions to deallocate live linear values before throwing".
`try` is Solution A. So a must-consume `File` would turn every `try` between
`open` and `close` into an error, and the code would look like Austral's,
which its author calls "much more verbose … around error handling". Three
consequences:

- **`File`, `TcpStream` and the other eleven resource types of std stay
  affine.** **Read**: 51 `Drop` impls in std's non-test files, 12 of them on a
  resource with a close that can fail or block. The audit's census would count
  them as candidates. Most are not: their users write `try` between open and
  close, and the abandon path (`close_sync`) is acceptable there.
- **N3 is for the author of a door and for protocols a door cannot express.**
  Yo chose closure doors over guards (`with_lock`, `with_mut`). Inside
  `db.with_txn(io, body)` the body holds `&mut Txn`, so `try` works, and the
  door's own code is where "commit or roll back on every path" is checked.
  The values that remain must-consume in user code are the ones that cross
  function boundaries: a handle to join, a two-phase commit ticket, a
  reservation to confirm or release.
- **Decide N3 together with the `errdefer` question**
  (`issues/questions/2026-12-11-should-yo-have-defer-and-errdefer.md`). An
  `errdefer` that consumes the value on the `try` exits is the one form that
  would make a must-consume resource pleasant. Its recommendation today is
  "neither until a measured need". N3 would be that need, and the two should
  not be ruled separately.

*Judgment:* this narrows N3. It stays worth building, since the checker exists
and the special case it replaces is real, but the audit's rank (third of ten)
assumed the resource types of std as users. Expect a handful of types.

**The rule list for the question doc.**

1. `Discard` is an auto trait. A type lacks it when it says `impl(T,
   !Discard())` or when a field, payload or element lacks it.
2. A type variable is `Discard` unless declared `?Discard`. The first version
   opts in `Option`, `Result`, `Box` and tuples; a method of theirs that can
   discard a payload keeps `where(T <: Discard)`.
3. A `!Discard` value is moved on every path out of the block that binds it:
   its end, a `return`, a `try`, a `break`, a `continue`. A discarded
   temporary, `drop(x)` and an assignment over a live place are the same
   error. The help lists the functions that take the type by value.
4. It is consumed by a by-value parameter, by being returned, or by
   destructuring in its declaring module.
5. `Drop` on a `!Discard` type is the abandon path, called only by the abort
   walk. Without one, the value is not live across `io.await`.
6. It is not live across `yield`.
7. A module-level binding, an `Rc`, an `Arc`, a cell, a collection and a
   channel do not accept it.
8. A panic and `exit` need no rule. The manual says what is guaranteed: no
   path in the text discards the value.

### 5.2 Capabilities: five doors and two new pieces

**The fifth door (AU11).** The Roc study lists four ways around an `Io`: the
ambient table, `unsafe` and FFI, a thread, `Io.native()`. Austral's list of
what makes its model hold adds one: "because there is no global mutable state,
capabilities cannot surreptitiously be stored in a global variable". Yo has
module-level bindings. **Measured** (`c2`):

```yo ignore
{ yield_now } :: import("std/async/waker");
{ Cell } :: import("std/sync/cell");

G := Cell(Option(Io)).new(.None);

init :: (fn(io : Io) -> unit)({
  G.set(.Some(io));
});

later :: (fn() -> unit)({
  match(
    G.get(),
    .Some(io) => {
      io.await(yield_now(io));
    },
    .None => ()
  );
});
```

```text
./c2_stash_cell.yo
  main: io : Io [io]
  init: io : Io [io]
  later: (none)
```

- The same program through `RefCell.replace` checks clean (`c3`). A value
  that keeps its `Io` in a field is visible (`c5`: `Client.ping: self :
  &Client [io]`), so the door is the module-level binding only.
- The decision registry says "no `Io` is reachable by name"
  (`USER_DEFINED_IO_EXECUTORS.X7`, X8). That holds for std. A dependency can
  make one reachable by name for itself after one call.
- It is by design for the root package: "a capability the program stores in
  one is ambient because the program chose so" (`CAPABILITIES.md:47`). For a
  dependency, the program did not choose.
- **The fix is a report and a default.** SG-1 gains a kind, `kept-capability`:
  a function reads a module-level binding whose type holds an `Io`, an
  `Allocator` or a handler. RO1's sealed default denies it. The sentence at
  `CAPABILITIES.md:17` gains its condition.

**A revocable `Io` for one call (AU12).** Austral's stated limit is that a
capability, once handed over, cannot be taken back; its remedy is "an
internal, opaque ID" checked against "an access control table". Yo built that
mechanism for allocators (VERDICTS-79): the state lives in a registry slot,
`ctx` is the slot's index and generation, and a call through a stale value
panics. Applied to `Io`:

```yo ignore
// names are not final
r := io.await(restricted(io, .{ fs : FsPolicy.ReadOnly(&root), net : NetPolicy.Denied }, (rio : Io) => plugin.run(rio)));
// after the door returns, a copy of `rio` kept anywhere is stale: its next operation panics
```

- It needs no origin on `Io` and no static state, which is what EX §15.3
  could not give N7's sketch.
- It closes the fifth door for that `Io`: a kept copy is useless after the
  call.
- The door awaits its body. A task the body started under `rio` and did not
  join is live when the ticket ends. The allocator's rule is the model
  ("dropping … with a non-zero count panics"); the alternative is that the
  door aborts and joins them. That choice is the design question.
- A `Dir` value (open relative to a held directory, never upwards) is
  Austral's `Path` and uses the same resolution code as
  `FsPolicy.ReadOnly`. **Read**: 17 of the table's 43 operation and watch
  entries name a path, an address or a program; the other 26 act on a handle
  the caller already holds.

**The trust surface, pinned (AU13).** Austral's claim is modest: "You can
still have supply-chain attacks in Austral, the only thing that is reduced is
the scope of auditing". The scope is the unsafe modules. Yo will have a
sharper list than Austral's (per function, UA-A), and after AU11 and SG-1 a
wider one. What is missing is the second half of Borretti's sketch, the
record that someone looked:

```toml
# yo.lock, per package (the field name is not final)
trust = "sha256:…"   # over: unsafe functions and their bodies, extern declarations,
                     # ambient kinds, kept capabilities, assumed() lemmas
```

- `yo audit <dep>` prints what the hash covers. That is the reading list.
- `yo build` fails when a dependency's computed hash differs from the lock's,
  naming what changed. `yo audit --accept <dep>` rewrites the field.
- An update that touches no unsafe function, no extern and no ambient kind
  keeps the hash, so a version bump of safe code costs no review.
- RO1's `allow = ["unsafe"]` says a dependency may contain unsafe code. This
  says which unsafe code was read.

### 5.3 The discipline: what a size budget means for Yo

Austral's measure is the length of the description. Yo cannot adopt it as
written, and the reason is worth recording.

- **Yo's reader has a prior.** Borretti prefers linearity by kinds to Rust's
  checker because Rust's is "a collection of rules, which evolve" that one
  "can only get used to". A model has already got used to them. Yo's borrow
  checker follows Rust where Rust accepts and is diffed against rustc. For a
  model the measure is not the length of Yo's description but the length of
  what must be said beyond what it knows: the pack. TD-1 measured it (97% to
  100% first-attempt pass with a 24 KB pack).
- **So the pack cap is Yo's "fits in head" budget**, and it is full: 24,576
  of 24,576 bytes (**measured**). The rule in
  `documentation.instructions.md` lets an overflow move depth out of the pack.
  That keeps the file small while the language grows.

**The proposal (AU16).** Two parts, neither of which adds surface.

1. *A surface ratchet.* `scripts/check-surface.sh` counts what a program can
   be written with: builtin forms, reserved operators, pragmas, signature
   markers, derivable traits, ambient rows, implicit calls (AU18) and error
   codes. The baseline is taken at the v0.2.94 freeze. A PR that raises a
   count edits the baseline and names a decision row in the same change, as
   RV-1's baselines work.
2. *An admission rule*, three questions a proposal answers in its question
   doc:
   - **Second way.** What can it express that today's surface cannot, and if
     nothing, which spelling does it replace? "Shorter" is not an answer.
   - **Pack.** What does the pack lose to make room for it?
   - **Eval.** Which task in the evals corpus exercises it, and what is the
     first-attempt pass rate with and without it?

*Judgment:* the third question is the one Austral could not ask and Yo can. It
turns "simple" into a number.

### 5.4 Errors

Austral and Yo reach one position by different routes. What Austral adds is
the table, and a sentence the tree needs.

| Category | Austral | Yo |
| --- | --- | --- |
| Physical failure | Nothing can be done | The same |
| Abstract machine corruption (stack overflow) | Terminate | SIGSEGV with no message (AU25) |
| Contract violation | Terminate the program; no cleanup | Trap, rc 134; or proved, and then possibly erased |
| Allocation failure | A value; an aborting twin | A `Result` from an explicit allocator; a panic from the global one |
| Failure condition | `Option`, `Either`; matched by hand | `Result`; `try` |
| A task was aborted | (no tasks) | `FutureState.Aborted`; the frame's locals are dropped |

- **The rule the table gives std.** A failure the caller could have ruled out
  by checking its arguments is a contract violation: a `requires`, and a trap
  when it is not proved. A failure that depends on the world is a `Result`.
  DM-5 has 164 "panics" lines to sort, and this is the sorting rule.
- **The panic ruling (AU22).** Austral weighed "terminate the thread" and
  refused it for a reason that applies to Yo unchanged: a thread that dies
  runs no cleanup, so a program that survives it leaks. For Yo there are two
  more reasons. H5 (empty a borrowed place and refill it) and N3 are unsound
  if a panic between two statements can be observed by a survivor. And
  `ensures` "covers every value a caller receives" only if nothing is received
  after a panic. *Recommendation:* P6's sentence becomes "a panic in a scoped
  thread ends the process", and the row is `ERRORS_AS_VALUES.panic-ends-the-process`
  with `tests/cli-cases` as its check *(verify: which case covers a panic in a
  spawned thread)*.

### 5.5 Modules

Austral's interface file does three jobs. Yo has or plans each without the
second file:

| The job | Austral | Yo |
| --- | --- | --- |
| Say what is public | The declarations in the `.aui` | `export(...)`, `_` members; N2's `public` list for a package |
| Let a reader learn the API without bodies | Read the `.aui` | `yo context --spec` (RV-5), `yo effects`, `yo doc` |
| Let a client be checked before the body exists | Check against the `.aui` | A stub module: signatures, contracts, `todo()` bodies (AU27) |

- The third job is the one with nothing built, and it is the one an agent
  team uses: agree on a module's contracts, then implement its two sides in
  parallel.
- One caution from Yo's side that Austral does not face. A Yo body can still
  change what a caller may do in three places *(verify each)*: a `duck(T)`
  parameter, a comptime function whose result is a type, and whether an
  `Impl(Future(T))` result is `Send`. A stub's `todo()` body answers none of
  them. FL-3's API layer should print the computed `Send` of an `Impl`
  result, so that a body edit that changes it shows in `yo diff`.

### 5.6 Does "explicit everything" help a model?

It helps where the written thing is checked against something else, and costs
where it only repeats.

- **Helps: signatures, contracts, capabilities, universes.** Each is a claim
  the compiler checks against the body, and each localizes an error to the
  function that made it. Yo requires all of them, and D11a adds the spec.
  Austral and Yo agree, and the Yo record already says why: "the failure mode
  of explicit systems is a local declaration mismatch, of implicit ones a
  distant inference surprise" (`REFERENCES_AND_ORIGINS.md` §6).
- **Costs: a type on every local.** It repeats what the initializer says. The
  measured failure classes of TD-1 are not type confusions about locals, and
  three kinds of Yo value have no writable type. A reviewing model that wants
  a local's type asks the toolchain (inlay hints, T3).
- **Costs more for a model than for a person: no propagation form.** Austral's
  hand-written match on every failure is tokens a model writes correctly and
  a reviewer must read. `try` stays.
- **One Austral habit worth copying in std's doc comments**: "Aborts on
  allocation failure" is on every function it applies to. DM-5 turns that
  kind of sentence into a `requires` where it can.

## 6. Keep rejected

| Austral has | Why Yo keeps refusing | Where it is recorded |
| --- | --- | --- |
| Linearity as a universe every type declares, and a kind on every generic | Affine moves with `Drop` are the default; N3 adds the opt-out for the rare type. A positive bound on nearly every generic is the cost Hylo measured | `REFERENCES_AND_ORIGINS.md` §6; the Hylo study, H9 |
| No destructors at all | Guard structs, `Box`, collections and `Rc` are `Drop` | `VALUES_AND_OWNERSHIP.45` |
| Linear capabilities | `Io` is copied into every task and frame | decision 36; EX §15.3 |
| A root capability for printing, the clock, the environment | The SG ruling: a report and an allow list | `AGENT_ONLY_POSITION.md` Q3 |
| `Unsafe` as a value passed to each foreign call | `unsafe(...)` per operation, counted | VERDICTS-112 |
| Interface and body files; declared module names | One file; the interface is computed | `MEMBER_VISIBILITY.underscore-private` |
| A type on every local | Signatures are the contract; locals are inferred | `REFERENCES_AND_ORIGINS.md` §6 |
| No propagation form | `try` | `ERRORS_AS_VALUES.try` |
| No integrated prover ("Solution B") | The verifier is the product | `DEFAULT_ON_VERIFICATION` |
| Arithmetic operators that cannot be overloaded | Operator traits | `STD_RUST_ALIGNMENT.md` §9 |
| A compiler sized to be read | Trust comes from oracles and proofs | `PROVEN_CORE.md` |
| Keyword-heavy statement syntax | TD-1 found no syntax cost | `AGENT_ONLY_POSITION.md` §3.5 |
| The borrow checker frozen as a short rule list | Rust parity is the model's prior | `BORROW_CHECKER_COMPLETENESS.md` |

## 7. The combined capability design

Austral, Roc and Yo's EX-3 each supply one grain, and the four grains do not
overlap. **By function**, Yo's existing rule stays: an `Io`, an `Allocator`
and a handler are parameters, `Io` stays `Copy` and origin-free, and the
twelve ambient rows stay untyped. Austral's linear capabilities and its root
for everything are not taken. **By dependency**, RO1 seals: a dependency may
allocate and panic, and anything else is a word in its consumer's `yo.toml`.
The list covers five doors, not four: the ambient kinds, `unsafe` and FFI, a
thread, `Io.native()`, and a capability kept in a module-level binding (AU11).
Beside the list the lock file pins a hash of what the dependency's trust
surface contains, so that a person audits a short report once and is told when
it changes (AU13). **By program**, RO2 stands as written: the root declares a
restricted `global_io`, its state is static, and every thread, pool task and
test body is handed what it answers, which closes the thread door. **By call**,
N7 changes shape: not a decorator whose policy is a local (E0923 under EX
§15.3), but a closure door that hands its body a ticketed `Io` and ends the
ticket on return, so the restriction is revocable and a kept copy is dead
(AU12); a `Dir` value is the same idea for one directory. The order is SG-1
with the new kind, then RO1 with the pin, then EX-3 and GI with RO2, then the
ticketed door. What the result still does not claim: the ambient table inside
the root package, and anything inside an accepted `unsafe` block.

## 8. Ranked top five, and the order

| # | Item | Cost | Depends on | First step |
| --- | --- | --- | --- | --- |
| 1 | AU1 to AU6: N3's first version corrected | S (a document) | the audit's branch being open | Amend `issues/questions/2026-12-16-should-yo-have-must-consume-linear-types.md` with §5.1's table and rule list; link the `errdefer` question |
| 2 | AU11: `kept-capability` | S | SG-1 | Add the kind to SG-1's row and the word to RO1's sketch; correct `CAPABILITIES.md:17`; `c2` becomes a CLI case for `yo effects` |
| 3 | AU13: the trust-surface pin | S to M | UA-A's report, SG-1, RO1 | One paragraph in the N2 and RO1 question doc; decide what the hash covers on `vendor/` and the published packages |
| 4 | AU12: a ticketed `Io` behind a door | M | EX-3 | A paragraph in EX §15.4: the registry kind, and the answer for a task that outlives the door |
| 5 | AU21, AU22: the taxonomy and the panic row | S | nothing | The decision row and P6's sentence now; the page at v0.3.0's docs pass |

Next after these: AU16 (take the surface baseline), AU27 (build
`todo()`, which L4 already calls one PR), AU18 (the implicit-call list in the
docs pass), AU25 (a message for a stack overflow), and AU17's one change (run
DM-4's census before v0.2.94).

Open questions for the maintainer, each with a recommendation:

- **Q1.** Does a panic in any thread end the process? *Recommendation:* yes;
  correct P6 (AU22; the Hylo study's Q2). **Answered 2026-12-17: yes** (VERDICTS-121).
- **Q2.** Is N3's abandon path `Drop`, called only by the abort walk?
  *Recommendation:* yes; it is what E0938 does today.
- **Q3.** Is a kept capability denied to a sealed dependency by default?
  *Recommendation:* yes, with RO1.
- **Q4.** When a ticketed `Io`'s door returns with a task still running under
  it, does the door abort and join the task, or panic? *Recommendation:* abort
  and join, as a scoped child's parent does.

## 9. Findings to file

Found while probing; nothing was filed (this study is read-only). The probe
files are in `/tmp/fable-austral/probes/`, which a reboot clears.

| | Finding | Probe | Kind |
| --- | --- | --- | --- |
| F1 | A type mismatch on the awaited result of `h.join(io)` prints the method's unsubstituted type: `Cannot unify incompatible types: "Option(T)" and "i32"` (E0601) and `operator "+" with receiver type "Option(T)"` (E0610), for a `ScopedJoinHandle(i32)` and for a `JoinHandle(i32)`. The checker knows the payload: `(a : Option(bool)) = io.await(h1.join(io))` is refused with `"i32" and "bool"`, and `Option(i32)` is accepted. Root cause not run to ground *(verify)*: the printed type appears to come from the impl method's declared `Impl(Future(Option(T)))` | `l5c_type_name.yo`, `l5f_spawn_type_name.yo`, `l5_two_children.yo`; controls `l5d_opt_i32.yo`, `l5e_opt_bool.yo` | bug, S3 (a diagnostic names a type that is not the value's) |
| F2 | `docs/en-US/CAPABILITIES.md:17`, "A function with no `Io` parameter starts no operation on its caller's event loop", is false in safe code: a module-level `Cell(Option(Io))` or `RefCell(Option(Io))` carries the `Io` from one function to another, and `yo effects` reports the second as `(none)` | `c2_stash_cell.yo`, `c3_stash_refcell.yo` | doc bug, S3; the design side is AU11 (a question, with RO1) |
| F3 | Two refusals carry no E-code: `Assigning to 'G' (type 'Option(Io)') a value that carries a raw pointer in its representation …` and `Calling the runtime extern '__yo_io_native' is not available in safe code …`. The second advises `pragma(Pragma.AllowUnsafe)`, which UA-B deletes. An uncoded raw-pointer error is a known class (`issues/2026-11-25-for-over-a-collections-iter-reports-an-uncoded-raw-pointer-error-at-a-desugar-temporary.md`) | `c1_stash.yo`, `c4_native.yo` | bug, S3; the second text is for the UA-B sweep |
| F4 | Two help texts still teach `sink`: E0901 "move it (`sink(t)`)" and E0909 "cannot be moved into a by-value (`sink`) parameter" | `l4_loop_move.yo`, `l7_drop_handle.yo` | not a bug today; a list for the lane that deletes `sink` |
| F5 | `plans/backlog/BORROW_CHECKER_COMPLETENESS.md:138` (P6) says a panic in a scoped thread propagates at the join; `docs/en-US/ERROR_HANDLING.md:273` says a panic ends the process | read, no probe | question (AU22); the Hylo study's Q2 |

## Sources

Read on 2026-12-16:

- The Austral specification, <https://austral-lang.org/spec/spec.html>: Design
  Goals; Rationale (Linear Types, Error Handling, Capability-Based Security);
  Module System; Type System; Type Classes; Statements (Borrow, Discarding,
  Return); Expressions (Path, Borrow, Cast); Linearity Checking;
  `Austral.Pervasive`.
- Fernando Borretti, "Introducing Austral: A Systems Language with Linear
  Types and Capabilities", <https://borretti.me/article/introducing-austral>;
  "How Capabilities Work in Austral",
  <https://borretti.me/article/how-capabilities-work-austral>; "How Austral's
  Linear Type Checker Works",
  <https://borretti.me/article/how-australs-linear-type-checker-works>;
  "Design of the Austral Compiler" (Requirements and Limitations only),
  <https://borretti.me/article/design-austral-compiler>.
- <https://github.com/austral/austral> at `0962d2a8a` (2025-07-28): the file
  tree, `standard/src/Buffer.aui`, `Box.aui`, `IO/IO.aui`, `IO/Terminal.aui`,
  `lib/builtin/Pervasive.aui`, `lib/LinearityCheck.ml` (line count only).

Not read: the tutorial, "Type Systems for Memory Safety", "Lessons from
Writing a Compiler" beyond one section, the issue tracker, the rest of the
compiler's source.

## Method

- Read `AGENTS.md`, `plans/ROADMAP.md`, `plans/DECISIONS.tsv` (187 rows),
  `docs/en-US/CAPABILITIES.md`, `ERROR_HANDLING.md` (opening and "One kind of
  exit"), `MODULES.md` and `THREAD_SAFETY.md` (module-level bindings),
  `ASYNC_AWAIT.md` (scoped children, cancelling a task),
  `USER_DEFINED_IO_EXECUTORS.md` (§3, §4, §15.3, §15.4, §16.3),
  `ZIG_STYLE_ALLOCATORS.md` §3.2, `REFERENCES_AND_ORIGINS.md` §6,
  `ATS_LESSONS_BEYOND_INDEXED_TYPES.md` (§0, §2), `PHILOSOPHY.md`,
  `AGENT_ONLY_POSITION.md` (§1 to §3), the `defer` question, today's audit,
  its question doc for N3, and the Roc and Hylo studies.
- Read the E0938 implementation: `reject_unjoined_scoped_handle` and
  `scoped_handle_exit_phrase` (`src/evaluator/utils.yo`), `_holds_scoped_inner`
  and `note_scoped_handle_type` (`src/types/utils.yo`), and its call sites by
  grep.
- 16 `yo check` probes and 2 `yo effects` runs, 5 to 18 s of CPU each.
- Counts by `wc` and `grep` on the tree; the word counts of the Austral
  specification are of the HTML page converted to text.
- Not done: no build, no `yo verify`, no run of a compiled program, no
  Austral program compiled. The count of `Option`, `Result`, `Box` and tuple
  methods that can discard a payload (AU5) was not taken.

## Maintenance

Pull-only. When an item is adopted, it moves to the plan that owns it (the N3
question for AU1 to AU6 and AU33, SG-1 and RO1 for AU11 and AU13, EX-3 for
AU12 and AU15, `ERRORS_AS_VALUES` for AU21 and AU22, DC-2 for AU16 and AU18)
and its row here gains the link. A row whose premise changes is marked
"premise stale, re-decide" in place; rows are not rewritten.
