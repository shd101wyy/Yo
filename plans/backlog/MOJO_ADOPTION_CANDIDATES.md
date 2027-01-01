# What to take from Mojo: adoption candidates checked against the tree

> **Trued 2026-12-22 (backlog cleanup, against `origin/develop` `3a4b8df9ab`):** MJ8 landed with H3 (#2531). MJ20 landed in v0.2.92 (E1109, #2631; row `MOJO_ADOPTION_CANDIDATES.MJ20`). MJ42 is decided (row `.MJ42`): its census landed with MJ20 (§5.5), and so did the rule, E0638 (v0.2.94). The other open candidates are not built: MJ1, MJ2 (in part), MJ4, MJ5, MJ10, MJ14, MJ15, MJ22, MJ24, MJ27 to MJ30, MJ32, MJ38, MJ43 to MJ45.

> **Read 2026-12-22 ([`VERDICTS-128`](../verdicts/VERDICTS-128-the-0-3-x-series.md)):** there is no v0.4.x. A slot below written "0.4", "0.4 or later" or "0.5+" is not a release: the item is unscheduled until [`ROADMAP`](../ROADMAP.md) names it, and a slot written "0.3.1" or "0.3.x" is the study's suggestion. The language is never frozen (`AGENTS.never-freeze`): a change that had to land "before the freeze or in 0.4" lands in any release, under the roadmap's rule for a breaking change.

**Status:** BACKLOG — research (Fable, 2026-12-16); nothing here is adopted until the maintainer decides each item. Written at the maintainer's request (a language-lessons study of Mojo). Intended path: `plans/backlog/MOJO_ADOPTION_CANDIDATES.md`.

**Fact base for the Yo claims below:** develop `f61993440` with the seed v0.2.89 (the study was checked on that older tree; nothing was rewritten for later ones).

The Mojo member of the candidate catalogues
([`RUST_ADOPTION_CANDIDATES.md`](../archive/RUST_ADOPTION_CANDIDATES.md),
[`ZIG_ADOPTION_CANDIDATES.md`](../archive/ZIG_ADOPTION_CANDIDATES.md),
[`KOTLIN_ADOPTION_CANDIDATES.md`](KOTLIN_ADOPTION_CANDIDATES.md)), with the same
filter (§0 of the Rust document) and the same discipline: every idea ends with
a verdict and a slot, and the catalogue is pull-only (`plans/README.md`).
It builds on five documents written the same day and repeats none of them: the
gap audit ([`LANGUAGE_FEATURE_CANDIDATES.md`](LANGUAGE_FEATURE_CANDIDATES.md) §8, N1 to N16) and the Hylo, Roc, Whiley/Why3 and Austral studies ([`HYLO_ADOPTION_CANDIDATES.md`](HYLO_ADOPTION_CANDIDATES.md), [`ROC_ADOPTION_CANDIDATES.md`](ROC_ADOPTION_CANDIDATES.md), [`WHILEY_WHY3_ADOPTION_CANDIDATES.md`](WHILEY_WHY3_ADOPTION_CANDIDATES.md), [`AUSTRAL_ADOPTION_CANDIDATES.md`](AUSTRAL_ADOPTION_CANDIDATES.md)). Where
a Mojo idea is one of theirs, the row says "rider on". It also builds on the
comparison already in the tree, `REFERENCES_AND_ORIGINS.md` §6 ("Compared with
Mojo, the other origin system", line 1076), and corrects one row of it (MJ2).
*Judgment* marks an assessment.

**Rulings respected.** Errors are values (`ERRORS_AS_VALUES.no-handlers`). A
panic ends the process. No macros. `sink` is being deleted. `for` stays
(VERDICTS-120). Verification overhead does not gate a feature
(`DEFAULT_ON_VERIFICATION.D16`). Explicit over implicit is a core principle.
Decisions 42 and 43 are not reopened. The language is never frozen
(`AGENTS.never-freeze`), so a slot below is an order of work.

**Sources and their limits.** Read on 2026-12-16 and 2026-12-17, as files from
the `main` branch of `github.com/modular/modular` (head dated 2026-12-15).
Fetched: 31 pages of the manual under `Mojo/docs/site/manual`, 34 documents
under `Mojo/proposals`, the release notes of v0.26.2, v1.0.0, v1.1.0 and
v1.2.0, the unreleased v1.3.0 notes and nightly changelog, and two files of the
standard library. What was read, and how far, is listed at the end. Four
limits:

- **The latest release is Mojo v1.2.0 (2026-10-22).** The manual on `main` is
  ahead of it. A sentence quoted from the manual may describe a nightly.
- **The names in the request are the 2024 to 2025 names.** `read` is now `imm`
  and is the default (v1.0.0; `read` is a hard error in v1.1.0), `owned` is
  `var` (removed in v0.26.2), `__copyinit__` and `__moveinit__` are
  `__init__(copy=)` and `__init__(move=)` (v0.26.2), `__del__` is
  `__deinit__` (v1.0.0). This document uses today's names.
- **Three of the most relevant documents are drafts**: the exclusivity
  analysis (Draft, 2026-11-28), the `accesses` clause (Proposal, 2026-11-15)
  and the async design (Draft, 2026-10-01). They show where Mojo's authors
  think the shipped design falls short, and they are not shipped.
- **`parallelize` could not be studied as a shipped feature.** It is not among
  `std.algorithm`'s exports on `main` (`functional.mojo`, read), v1.1.0 made the
  task API private, and v1.2.0 renamed `async` and `await` to `__async` and
  `__await` "to mark async support as unstable". No Mojo program was compiled.

Every "Yo today" claim was checked in `~/Workspace/Yo` at `f61993440` (develop
after v0.2.88) by reading the tree. A claim marked **measured** comes from a
probe run with the seed `yo 0.2.89` and its bundled `std`: 39 files, kept in
`fable/probes-2026-12-16/fable-mojo/probes/` with their outputs; the ones a
claim rests on are inlined. Twenty-three of them were written by an earlier
attempt; the 22 it had run against the v0.2.90 release candidate gave the same
result on the seed. A claim marked *(verify)* was not run to ground.

## 0. The verdict

- **Yo once had Mojo's spelling, and left it on one question.** The pivot of
  2026-10-05 took "Hylo's model, Mojo's spelling"
  (`plans/archive/VALUES_BY_DEFAULT.md:7`): conventions on the binder. Mojo
  still has them, and lets the compiler write origins. Yo made the reference a
  type and has the author write the origin (decisions 42, 43). Nothing in
  Mojo's last year is a reason to go back (§3).
- **Mojo's own draft shows what Yo's stricter rule buys.** The 2026-11-28
  exclusivity analysis reports "a soundness hole involving origins erased
  through type abstraction": a copyable holder of a mutable pointer writes
  through a shared `self`, and generic code passes one holder twice.
  **Measured**: the port is refused three times in Yo (`h1` E0908, `h2` E0910,
  `h3` E0911), by two rules Mojo does not have (MJ5).
- **One Mojo rule is more explicit than Yo's and is worth a lint.** Mojo
  requires an origin on every reference result. Yo fills an elided one with
  every reference parameter, which is sound and differs from the Rust rule a
  model expects. **Measured**: one std signature does it over two parameters,
  and the caller's key stays frozen (`e1`) (MJ1).
- **Mojo's `where` on values points at a gap, and its mechanism is the wrong
  one to copy.** **Measured**: a `requires` over compile-time values that a
  call violates passes `yo check` and traps at run time (`c2c`, `m2`). Mojo
  proves such clauses symbolically and cannot show that 4 is even. Yo has CTFE
  at the call and Z3 at the definition; the clause needs only the first (MJ20).
- **Python interop teaches one thing about C interop: who checks the
  declaration.** Mojo's manual says "That makes you the type checker". Yo
  includes the real header, so the C compiler checks pointers, and nothing
  checks numbers. **Measured**: `abs` declared over `f64` compiles and prints
  `2` for `-2.5` (`m3`) (MJ42).
- **Mojo ships linear types, and its experience amends N3 twice** (MJ15): the
  opt-out carries the message that names the consumers, and the default bound
  of a trait was flipped once, before 1.0.
- **Three focus areas give nothing to adopt.** ASAP destruction (MJ14),
  implicit propagation of `raises` (MJ37) and parametric mutability (MJ3) stay
  rejected, each with a cost Mojo's own documents name.
- **47 ideas, one row each** (§4): 4 adopt, 14 riders (on N2, N3, H3, RF-2,
  COROUTINES Q13, STABLE_C_ABI, AU16, `std/simd` and
  `REFERENCES_AND_ORIGINS.md` §7), 11 already matched or with nothing to
  adopt, 18 rejected or kept rejected.

The ranked top five (§7 has the order and the first steps):

| # | Candidate | Why it ranks here | Slot |
| --- | --- | --- | --- |
| 1 | **MJ20.** A `requires` over compile-time values is decided at the call | A precondition the compiler can evaluate is a run-time trap today. No new spelling; the instantiation note already exists for `comptime_assert` | 0.3.x |
| 2 | **MJ42.** A `c_include` declaration is checked for numbers as it is for pointers | A measured wrong result from a declaration an agent writes from memory. Yo can check it because it emits C; Mojo cannot | landed in v0.2.94; census v0.2.92 (VERDICTS-121 Q4) |
| 3 | **MJ1.** A lint for a result origin elided over two or more reference parameters | The one default in the origin system that disagrees with the Rust prior. The compiler knows the narrowest origin the body satisfies | 0.3.x |
| 4 | **MJ15.** N3 after Mojo: the message in the opt-out, and the polarity decided before the registry | Two amendments to a question document; the second cannot be made after packages exist | amend now; build in 0.4 |
| 5 | **MJ27 to MJ30.** Four decisions for `std/simd` | The candidate's design is open. Mojo shipped an answer to four of its choices, and one of them (`==` returns `bool`) reversed Mojo's first design | with `std/simd`, later |

## 1. Mojo in brief

All **read**.

- **Goal.** "Python syntax and ecosystem with systems programming and
  metaprogramming features", for CPUs and GPUs. The 1.0 notes add two rules Yo
  shares: "Explicit over implicit" and "One name, and one type, per concept".
- **Ownership.** "Every value has only one owner at a time." A variable owns
  its value; a struct owns its fields.
- **Argument conventions.** A keyword before the argument name: the default
  is an immutable reference, `mut` a mutable one, `var` an owned value, `ref`
  a reference of parametric mutability, `out` an uninitialized `self` or named
  result, `deinit` a value that is consumed. The call site marks only a
  transfer: `take(message^)`. `add(a, b)` mutates `a` with no marker.
- **Origins.** "A special value called an origin" tracks "what variable owns
  this value" and "can the value be mutated using this reference". Origins are
  compile-time parameters (`origin: Origin[mut=is_mutable]`), mostly inferred;
  `origin_of(a, b)` is a union; a reference result must spell one
  (`-> ref[self] String`).
- **Destruction.** "Mojo destroys values as soon as they're no longer used. It
  doesn't wait for the end of a code block or even the end of an expression."
  A live reference extends its owner's life.
- **Explicit destruction.** `struct Txn(not Deinitable else "call 'commit()'
  or 'rollback()'")`: a value must be consumed by a method that takes `deinit
  self`.
- **Compile time.** `comptime` values, `comptime if`, `comptime for`, and
  parameters in square brackets (`SIMD[dtype, length]`). The interpreter
  allocates; a heap value crosses to run time through `materialize[v]()`.
  `where n >= 0 else "message"` constrains a parameter.
- **Errors.** `def f() raises ParseError -> Int`: the error is "returned
  through an alternate function result", with no unwinding. A raising call
  needs no marker inside a raising function.
- **Traits.** Nominal, declared in the struct's conformance list; "You can't
  add traits to existing types."

A function with a declared origin and a parametric receiver, from the manual:

```text
def __getitem__(ref self, index: Int) raises -> ref[self.names[0]] String:
    if (index >= 0 and index < len(self.names)):
        return self.names[index]
    else:
        raise Error("index out of bounds")
```

## 2. Where Yo and Mojo already agree

Listed so nobody proposes it again.

| Mojo | Yo today | Where |
| --- | --- | --- |
| One owner per value; move-only types; "All `Copyable` types are also `Movable`" | A type with neither `Copy` nor `Clone` is move-only | `VALUES_AND_OWNERSHIP.2` |
| `ImplicitlyCopyable` refines `Copyable`: "Prefer an explicit `copy()` call" | `Copy` requires `Clone`; an owning value's copy is spelled | `VALUES_AND_OWNERSHIP.16`, `.36` |
| "Argument exclusivity": a `mut` argument may not alias another argument | E0910 | `VALUES_AND_OWNERSHIP.28` |
| Interior origins (v1.0.0, experimental): "code that holds an element reference across a mutation is rejected" | E0911 (**measured**, `i2`) | `VALUES_AND_OWNERSHIP.18`, `.43` |
| Origins are parameters of a signature; a union keeps every member alive; widening is implicit, narrowing never | `generic(p : Origin)`, `&(T, (a, b))`; a write outside the union is accepted (**measured**, `m11`) | `docs/en-US/FUNCTIONS.md:67` |
| "unsafety now marked on the individual operation instead of on the type as a whole" (v1.0.0) | every `extern` call is wrapped in `unsafe(...)` | `docs/en-US/FFI.md:5`; VERDICTS-112 |
| A struct field can no longer hide a wildcard origin (v1.0.0) | a `&` field always binds an origin parameter; the unchecked form is a raw `*T` | `REFERENCES_AND_ORIGINS.md` O2, O4 |
| Errors are ordinary values with "No special error hierarchy" and no unwinding | `Result(T, E)`; a function leaves only through `return` | `ERRORS_AS_VALUES.no-handlers` |
| `__deinit__()` cannot raise; "A named deinitializer can raise" | `Drop.drop` returns `unit`; `close(self, io)` returns a `Result` | `VALUES_AND_OWNERSHIP.45` |
| `comptime` names, `comptime (e)`, `comptime if`, unrolled `comptime for` | `x :: v`, `comptime(e)`, `cond` on a compile-time test (**measured**, `c4`), `while(comptime(c), …)` | `docs/en-US/CTFE.md:35` |
| A parameter computed from others: `SIMD[d, l + r]` | `-> Array(i32, L + R)` (**measured**, `g1`); a user's constructor is N6 | gap audit N6 |
| `comptime assert` with a message | `comptime_assert`, with "in `second` with N = 1, instantiated here" (**measured**, `c2b`) | `docs/en-US/CTFE.md:110` |
| A trait requires a compile-time value (`comptime max_pause_seconds: Float64`) | a trait member `MAX : i32`, read as `T.MAX` in generic code (**measured**, `m15`) | `docs/en-US/TRAITS.md` |
| Conditional conformance and a method gated on the type's parameter | `where(...)` on an `impl` and on one method (**measured**, `m14`) | `docs/en-US/TRAITS.md:67` |
| `not Movable`, `not Deinitable` in the conformance list | `impl(T, !Send())` | `std/prelude.yo:13847` |
| "Conformance is explicit": matching method names do not conform | nominal `impl` | `plans/reference/TRAIT_COHERENCE.md` |
| The async draft's commitments: stackless coroutines, executors in the library, "Async without `malloc`", explicit cancellation | shipped or planned | `plans/ROADMAP.md:35`; `ALLOCATION_FREE_ASYNC.md`; `USER_DEFINED_IO_EXECUTORS.md` |
| The manual's examples are compiled (`Compiler verified: 2026-10-16, Mojo 1.2.0.dev…`) | every complete program in `docs/` runs through `yo check` or `yo test` | `scripts/check-docs.py:8` |
| A compiler fix-it for each breaking change | `yo fix` migrations | `AGENTS.md`, "Project commands" |

## 3. Where Yo deliberately differs

Each row is a recorded decision. "Reopen?" says whether Mojo's experience is a
reason to look again.

| Mojo | Yo | Decision | Reopen? |
| --- | --- | --- | --- |
| The default argument is a borrow, and a `mut` argument has no mark at the call | By value by default; `&` and `&mut` in the type and at the call | `VALUES_AND_OWNERSHIP.30`, `.33`; "rejected for its hidden lowering" (`plans/archive/VALUES_BY_DEFAULT.md:2429`) | No |
| A reference is a convention on a binder; storage uses `Pointer[T, origin]` | `&T` is a type in every position, so `impl(&T, …)` and `Option(&T)` exist | `VALUES_AND_OWNERSHIP.42`, `.43` | No |
| Mutability is a parameter of the origin (`Origin[mut=m]`) | Mutability is in the reference type | `REFERENCES_AND_ORIGINS.md:1084` | No (MJ3) |
| "Exclusivity applies to accesses, not the existence of references" | A live `&mut` excludes every other access to its place | `VALUES_AND_OWNERSHIP.18` | No (MJ5) |
| ASAP destruction; a live reference extends the owner's life | A drop at the end of the scope; `drop(x)` ends a value early; a borrow that outlives its owner is an error | `VALUES_AND_OWNERSHIP.45`; `plans/reference/VALUES_AND_OWNERSHIP.md:69` | No (MJ14) |
| `x^` marks a transfer | A bare name moves | "A marker such as Mojo's `s^` on every by-value pass was rejected" (`plans/archive/VALUES_BY_DEFAULT.md:3673`) | No |
| A reference dereferences itself | `.*` is the only dereference | VERDICTS-73 (E0623) | No |
| A move may run code (`__init__(move=)`); a type may be `not Movable` | A move is a `memcpy`; no `Pin` | `VALUES_AND_OWNERSHIP.40` | No |
| A raising call propagates with no marker | `try(expr)` at each one | `ERRORS_AS_VALUES.try` | No (MJ37) |
| Overloaded functions and initializers; `@implicit` conversions | Neither | `FUNCTION_OVERLOADING_POLICY.no-overloading` | No |
| Integer overflow wraps: "Mojo has no plans on changing this behavior"; division by zero is undefined "as implemented now" | Both trap at every `-O` | `SAFE_MODE.traps` | No, and MJ29 follows from it |
| The compile-time interpreter allocates; `materialize` copies the value out | Compile-time values are plain data; allocation is outside CTFE | `COMPTIME_METAPROGRAMMING_AUDIT.md:291` | No (MJ21) |
| A `where` clause on values is proved symbolically at the definition | Run-time facts go to Z3; compile-time facts to CTFE | `plans/reference/DEPENDENT_TYPES_POSITION.md` | No; MJ20 takes the half that fits |
| Conformance only where the type is defined | An `impl` in the module of the type, the trait or a type argument (E0643, v0.2.97) | `plans/reference/TRAIT_COHERENCE.md` rule 5 | Yes, a wider form of it |

## 4. The ideas, one row each

Columns: what it is; Yo today (checked); fit for agent-written, verified code;
cost and risk; recommendation; slot.

### 4.1 Origins and argument conventions

| Id | What it is | Yo today | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| MJ1 | **Every reference result spells its origin**: "you **must** provide an origin specifier for a `ref` return value" | An elided result origin is "the union of every reference-holding parameter's origin" (`REFERENCES_AND_ORIGINS.md:229`; `docs/en-US/OWNERSHIP_AND_BORROWING.md:611`). Rust's rule for a method is the receiver alone. **Measured** by script: of 128 std signatures with a `&` in the result, 38 spell every origin, 89 elide with at most one reference parameter and 1 elides with two (`std/collections/hash-map.yo:731`); `src/` has 0 of 41 | High: the default is sound, and it is the one place a Rust-trained model's reading of a signature is wrong | S: the return check already knows which parameters the body's result is rooted at. No risk to soundness | **Adopt** as a warning with a `yo fix` that writes the narrowest origin the body satisfies; not an error (§5.1) | 0.3.x |
| MJ2 | **Origin unions**: `-> ref[a, b] String`; `origin_of(a, b)`; "An origin union is mutable if and only if all of its constituent origins are mutable" | `&(T, (a, b))` (**measured**, `m11`). The tree's comparison says Mojo's origin is "a singular provenance token" (`REFERENCES_AND_ORIGINS.md:1084`), which the manual no longer supports | — | Docs only | **Have.** Rider: correct that row when the document is next trued | — |
| MJ3 | **Parametric mutability**: one `__getitem__(ref self, …) -> ref[self] T` serves a shared and a mutable receiver | Twin names. **Measured**: 40 `_mut` definitions in `std/` outside tests | Low: the twins are in the Rust prior | L: a third reference kind in every origin entry; the freeze and the verifier's frame would be decided per instantiation. Mojo's own proposal lists "Treating parametric `ref` as read-only" among the problems its `accesses` clause must fix | **Reject**; H13 (bundles) stays rejected for the same reason | — |
| MJ4 | **The `accesses` clause** (Proposal, 2026-11-15): `def update_x(mut p: Point) accesses(mut p.x)`, with `none`, `imm` and `mut` as upper bounds the body is checked against | **Measured**: a `&mut self` method that writes one field, called while a sibling field is lent, is E0911 (`f1`); the same write spelled at the call is accepted (`f2`). The tree parks it: "the access clause waits for a counted need. Ante's convergence here … is a soft data point" (`REFERENCES_AND_ORIGINS.md:1123`) | Medium for the checker. Higher for the verifier: an access clause is the frame condition a `&mut` call lacks today (`docs/en-US/FORMAL_VERIFICATION.md:59`) | L: field paths in origins come first | **Rider on `REFERENCES_AND_ORIGINS.md` §7**: record Mojo as the second convergence and the verifier as the second consumer; count E0911 on sibling-field method calls before building | 0.4 or later |
| MJ5 | **Exclusivity at accesses**: `ref a = x; ref b = x; a += 1; b += 1` is accepted; only a call that takes both is refused | E0911 at the second `&mut` (**measured**, `i1`); a read of the owner while an element is lent `&mut` is refused too (`i3`), as in Rust | Negative | Mojo's draft of 2026-11-28 finds the hole this opens (§5.2). **Measured**: the port is refused at `h1` (E0908), `h2` (E0910), `h3` (E0911) | **Keep rejected.** Rider, tests only: add the three probes to the origins corpus as a named regression | corpus: now |
| MJ6 | **Borrow by default; `mut` unmarked at the call** | Decisions 30 and 33 | — | — | **Keep rejected** (§3) | — |
| MJ7 | **`x^`**, and a `var` argument that copies when the sigil is absent | A bare name moves; a later use is E0901 | — | — | **Keep rejected** (§3) | — |
| MJ8 | **`owned` merged into `var`** (v0.26.2: "The `owned` keyword has been removed. Use `var` for parameters") | `sink(x) : T` beside the by-value default (`VALUES_AND_OWNERSHIP.30`). **Measured**: 546 lines match `sink(` (115 `std`, 183 `src`, 248 `tests`), 0 in `pack/context.md` | High | H3's | **Rider on H3**: Mojo made the same merge and removed the old word | v0.2.92 to v0.2.93 |
| MJ9 | **`out`**: an uninitialized `self` in an initializer, or a named result. "they're never passed in by the caller" | None | Low | — | **Keep rejected** (H4). Mojo has the convention and still gives a caller no way to pass uninitialized storage | — |
| MJ10 | **`deinit self`**: the one convention under which fields may be moved out and the destructor does not run | Destructuring a `Drop` type is E0901 "moving its fields out would skip its destructor" (**measured**, `d1`); moving one field out of `self` is E0901, "no partial moves" (`d2`) | High inside N3 | — | **Rider on N3** (AU3): no change to AU3's rule. Mojo confirms one detail: a consuming method that fails has still consumed ("the binding is consumed whether the call returns or raises") | with N3 |
| MJ11 | **Untracked and wildcard origins** for memory no value owns; a wildcard "effectively disables Mojo's ASAP destruction for any values in that scope" | Raw `*T` under `unsafe(...)`; no origin that means "anything" | — | — | **Have.** Yo needs no wildcard because nothing is destroyed early | — |
| MJ12 | **Origins on pointers handed to C**: `as_c_string_span()` ties the pointer to its string | `to_cstr()` returns owned bytes and `.ptr().unwrap()` a raw pointer (`std/fs/dir.yo:116`). It is sound while the bytes' binding is in scope, and nothing checks that | Low | S, std | **Reject for now.** The hazard Mojo closes with an origin is the one ASAP destruction opens (MJ14) | — |

### 4.2 Value lifecycle

| Id | What it is | Yo today | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| MJ13 | **A live reference extends its owner's life**, so a local never "does not live long enough" | A borrow that outlives its owner is an error | Low | It needs MJ14 | **Keep rejected** with MJ14 | — |
| MJ14 | **ASAP destruction** | A value is dropped "at the end of its scope" (`plans/reference/VALUES_AND_OWNERSHIP.md:69`); `drop(x)` ends it early (`:78`). Eager drop is rejected (H7) | Negative | Mojo's manual names two cases that "need explicit lifetime extension": "an RAII guard, such as a lock, that would otherwise be released too early, and a pointer whose origin has been erased … Neither produces a compiler error." The repair is `_ = value` on a later line | **Keep rejected.** Rider on H7: these two cases are the recorded reason | — |
| MJ15 | **Explicitly destroyed types**: `not Deinitable else "call 'commit()' or 'rollback()'"`; in generic code a `T: AnyType` cannot be dropped and a `T: Deinitable` can | E0938 for one type (`src/diagnostics.yo:581`); N3 and AU1 to AU6 propose the general form | High | Two details differ from the amended N3 (§5.3) | **Rider on N3**: adopt the message in the opt-out; decide the generic default before the registry exists | amend now; with N3, 0.4 |
| MJ16 | **Init unification** (v0.26.2): `__copyinit__` and `__moveinit__` become `__init__(copy=)` and `__init__(move=)`; a type may define its own move | `Clone` is a trait; a move runs no code | — | — | **Keep rejected** (H10) | — |
| MJ17 | **Register and trivial types** declared by conformance (`RegisterPassable`, `TrivialRegisterPassable`) | A parameter's C representation is readable from its Yo signature (decision 30); `Copy` marks the types copied as bits | — | — | **Have**, by decision 30 | — |
| MJ18 | **`@fieldwise_init`**, initializer lists (`f({3.0, 0.0})`), `@implicit` initializers | A struct is built by naming it: `P(x : 1)`; no conversion is implicit | Negative | — | **Keep rejected** | — |

### 4.3 Compile time and parameters

| Id | What it is | Yo today | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| MJ19 | **A value constraint in the signature**: `def pow2[n: Int]() -> Int where n >= 0 else "n must be nonnegative"` | `where(N > usize(0))` is refused: a `where` takes bounds (**measured**, `c2`). The body form works (`c2b`) and is invisible in the signature | Medium | A second meaning for `where` | **Reject** the spelling: `requires` is the signature's place for a value condition (MJ20) | — |
| MJ20 | **The constraint is checked at the call when the values are known** | **Measured**: `requires(N > usize(1))` over a generic value, called with `N = 1`, passes `yo check` (`c2c`). With a `comptime` parameter the body is evaluated first, so the report is the body's E1102 and not the precondition (`c2d`). A literal that violates a `requires` passes `check` and `compile` and traps at run time (`m2`). Literal arguments of a refined parameter already fold (`docs/en-US/FORMAL_VERIFICATION.md:739`) | High | S to M, evaluator. No surface; it refuses calls that always trap | **Adopt**: a `requires` whose names are all compile-time values at the call is evaluated there (§5.4). **Decided** (VERDICTS-121 Q3, row `MOJO_ADOPTION_CANDIDATES.MJ20`): E1109 at each call | v0.2.92 |
| MJ21 | **Heap values at compile time**, and `materialize[v]()` to bring one to run time | **Measured**: `ArrayList(i32).new()` in a compile-time body is refused (`m1`), and so is a template string (`m1b`). "extern C calls and runtime allocation are correctly outside CTFE" (`COMPTIME_METAPROGRAMMING_AUDIT.md:291`) | Low | Mojo needs an explicit `materialize`, a rule against implicit materialization, and `global_constant` for what `materialize` cannot do | **Keep rejected.** A compile-time value that is plain data has no ownership question | — |
| MJ22 | **`global_constant[numbers]()`**: a compile-time table stored once in static memory | **Measured** (`t1`, `c1b`): a compile-time array read at run time is emitted as a C compound literal at each read, inside the loop. `std/crypto/sha256.yo:31` holds 64 round constants read at `:141` *(verify: the constructor form emits as the literal does)* | Medium: `Optimize.Debug`, `-O0 -g`, is the default (`docs/en-US/BUILD_SYSTEM.md:120`, `:161`) | S, codegen. **Measured** on a 16-entry reduction: at `-O0` clang copies the table with `memcpy` per iteration and gcc writes 16 stores; at `-O2` both read constant data | **Adopt**: one `static const` per compile-time aggregate that run-time code reads | any (CODEGEN_PERFORMANCE) |
| MJ23 | **The compiler will not run a function that can raise** at compile time | A `Result`-returning function runs under CTFE (**measured**, `m10d`). Two defects on the way: `try` in such a body is E1104 at a `:=` the user did not write (`m10e`), and dot-variant arms fail inference (`m10b`) | — | — | **Have**, ahead of Mojo. The defects are F1 and F2 (§8) | fixes: 0.3.x |
| MJ24 | **Reflection in a trait's provided method**: `comptime for idx in range(field_count)` with `reflect[Self].field_ref[idx](self)` derives a method for every conforming struct | `derive` is a builtin over seven traits. A user's derive is RF-2: "Design record, not scheduled" (`RF2_USER_DERIVE.md:3`) | Medium | RF-2's | **Rider on RF-2**: Mojo ships the same shape (a derivation is an ordinary generic body over reflected fields, and no value becomes code). It does not change the reopening trigger | — |
| MJ25 | **Automatic parameterization**: `def f(x: SIMD)` with the type's parameters left unbound is a generic function | `generic(...)` is written | Negative | An implicit generic | **Reject** | — |

### 4.4 SIMD and data parallelism

`LANGUAGE_FEATURE_CANDIDATES.md` §2 (line 70) is the live candidate: "A portable
SIMD layer — `std/simd`", fixed types `f32x4`, lowering to the C vector
extension, with the target matrix and "whether lanes/extract are methods,
operators, or builtins" open. The rows below are riders on it.

| Id | What it is | Yo today | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| MJ26 | **Scalars are vectors**: "`Int` is now an alias for `Scalar[DType.int]`" (v1.0.0) | Scalars are builtin types | Negative | It is why Mojo cannot trap on overflow (MJ29) | **Reject** | — |
| MJ27 | **One type constructor**, `SIMD[dtype, length]`, instead of a name per shape | The sketch names `f32x4` | High: code generic over the width needs it | None: `Simd(T, N)` is an ordinary type constructor; `f32x4` is an alias | **Rider on §2**: `Simd(T, N)` is the type | with `std/simd` |
| MJ28 | **`==` returns `bool`; a lane compare is a named method that returns a mask** (`simd-comparable`, implemented). Mojo's first design returned a mask from `==`, and vectors could not be dictionary keys | — | High: `Eq` and `Hash` keep one meaning | — | **Rider on §2**: `Eq` compares whole vectors; `lane_eq`, `lane_lt` return a mask; no `Ord` | with `std/simd` |
| MJ29 | **Overflow.** Mojo keeps wrapping in part because "Overflow checks or saturation semantics would be impractical to implement for SIMD types and non-CPU targets" | `+` traps (`SAFE_MODE.traps`) | High: it decides §2's open question for integers | A trapping lane-wise `+` costs a compare and a reduction per operation; a wrapping `+` breaks the rule that `+` traps | **Rider on §2**: an integer vector implements no `Add`; `wrapping_add` and `saturating_add` are methods. A float vector implements the operators | with `std/simd` |
| MJ30 | **`vectorize[width](n, closure)`**: a library function. The body is generic over a compile-time width; the main loop calls it at `width`, the remainder at 1 or once with a count of live lanes | **Measured** (`m16`): a `comptime` function parameter that is generic over a compile-time width, instantiated twice by the callee, checks today | Medium | None in the language | **Rider on §2**: `vectorize` is a std function, written with what exists | with `std/simd` |
| MJ31 | **`parallelize`** | `ThreadPool`; scoped threads are approved (P6, `BORROW_CHECKER_COMPLETENESS.md:136`); a parallel map is `LANGUAGE_FEATURE_CANDIDATES.md` §1 | — | Not a shipped Mojo feature today (see the limits) | **Nothing to adopt** | — |

### 4.5 Traits and conformance

| Id | What it is | Yo today | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| MJ32 | **Conformance only at the type's definition.** A draft (`struct-extensions`) would let library B add a method to library A's type | The trait's module and that of a type argument count too (`TRAIT_COHERENCE.impl-module`, 2026-12-28) | High as evidence | — | **Used as evidence**: Mojo chose the strictest rule first and is drafting how to loosen it. A rule can be loosened after packages exist and cannot be tightened | before the registry |
| MJ33 | **A custom message on a constraint**: `where cond else "message"` | E0602 for an unmet method bound points at the bound and prints the trait's members (**measured**, `m14b`) | Low | A message per bound in every signature | **Reject** the clause; fix the diagnostic (F5). The one place a message pays is MJ15 | — |
| MJ34 | **`Some[Trait]`** in an argument position for an anonymous type parameter | `Impl(Trait)` | — | — | **Have** | — |
| MJ35 | **Two provided methods of one name are an error**: "Mojo won't choose between them" | A `where` bound selects; `(T <: T2).m(self)` names one (`docs/en-US/TRAITS.md:206`) | — | — | **Have** | — |

### 4.6 Errors

| Id | What it is | Yo today | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| MJ36 | **Typed `raises`**: any type is an error; the result and the error travel in "separate result locations, with a boolean return value" | `Result(T, E)`, an enum returned by value | — | A second return convention in the emitted C | **Have** the semantics; **reject** the split return: the C signature is read from the Yo one | — |
| MJ37 | **Implicit propagation and implicit conversion**: inside `def outer() raises DestinationError`, a call to `inner()` needs no marker and converts its error | `try(inner())`; the conversion is `From` | Negative | The design document lists "Require explicit error conversion at every call" as an alternative rejected for "unnecessary boilerplate" | **Keep rejected.** An unmarked exit is what E-5 removed | — |
| MJ38 | **`Never` as the error type**: a generic function whose `ErrorType` is inferred as `Never` "becomes non-raising, and no `try` block is needed". It replaces Swift's `rethrows` | `Result(i32, never)` is a type. **Measured**: `match(r, .Ok(x) => x)` on it is E0607 "Missing case: .Err(_)" (`c3`); the arm `.Err(e) => e` satisfies it (`c3b`). Recorded as "one additive post-0.3 change" for coroutines (`COROUTINES.md:648`) | Medium: every closure door that is generic in its error | S to M, in the usefulness check | **Rider on COROUTINES Q13**: a second consumer. A variant whose payload is `never` needs no arm | 0.3.x (accepts more) |
| MJ39 | **`raises` is refused on an `abi(.c)` function**: "Foreign callers have no way to receive a Mojo error, so return failures as values" | Planned: an exported function with a non-C type in its signature "gets a coded diagnostic" (`STABLE_C_ABI.md`, design item 1) | — | — | **Have, planned** | with STABLE_C_ABI |
| MJ40 | **Heterogeneous `except` clauses and union error types** (Draft, 2026-11-14) | One declared enum per layer | — | — | **Nothing to add** to RO9 and RO10 | — |

### 4.7 Interop

| Id | What it is | Yo today | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| MJ41 | **A dynamic bridge to Python**: `PythonObject`, an import hook that compiles a `.mojo` file on `import`, a cache keyed by hash | None | Low for Yo's users | A package over a C ABI that is not yet promised | **Reject** in std; a package after STABLE_C_ABI. The three lessons are MJ42 to MJ44 | later |
| MJ42 | **Who checks a foreign declaration.** "Neither `external_call()` nor `get_function()` checks a declaration against the C function it names" | `c_include` includes the header and "Yo emits no prototype", so a wrong pointer type fails the C compile (`docs/en-US/FFI.md:115`). **Measured**: a wrong arithmetic type compiles and gives a wrong result (`m3`); a wrong arity fails with an error about the generated C file (`m3b`) | High | S, codegen. Risk: `const` pointees and function-like macros | **Adopt**: check the result type and arithmetic parameters of each `c_include` function, and report against the Yo declaration (§5.5). **Decided** (VERDICTS-121 Q4, row `MOJO_ADOPTION_CANDIDATES.MJ42`): a per-declaration checker, value-preserving conversions, E0638; census in v0.2.92 (§5.5), landed in v0.2.94 | v0.2.94 |
| MJ43 | **The ABI is written on the function**: `def add(a: Int32, b: Int32) abi("C") -> Int32`; an `@export` without it is a warning | `export(...)` is both module visibility and the C symbol. STABLE_C_ABI asks "whether to keep `export(...)` for both meanings" (`:74`) | Medium | — | **Rider on STABLE_C_ABI**: Mojo's answer is to split them, with the C ABI on the function and in its type | when scheduled |
| MJ44 | **A host must initialize the runtime**: `initialize_runtime()` (v1.0.0), added because a Mojo shared library called from C "crashed" in runtime-dependent APIs | STABLE_C_ABI lists types, opaque handles and a generated header, and no item for what an exported function may assume was set up *(verify: what a library with no `main` does for `global_allocator` and the event loop)* | Medium | — | **Rider on STABLE_C_ABI and RO3**: add the item | when scheduled |

### 4.8 Process

| Id | What it is | Yo today | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| MJ45 | **Stability is marked per API**: at 1.0 the language is mostly stable and std starts with "a deliberately small set" | The freeze at v0.2.94 is the language surface; AU16 proposes a surface ratchet. **Measured**: no `@since` or `@unstable` tag in `std/` | Medium | Status lines with nobody to read them yet | **Rider on AU16**: the ratchet counts language and std separately; a per-item std status waits for the registry | baseline at v0.2.94 |
| MJ46 | **A deprecated alias with every breaking change** | No aliases, no deprecation windows (`AGENTS.md`, "No backward-compatibility scaffolding") | Negative today | — | **Keep rejected** while there are no outside users | — |
| MJ47 | **Official agent skills** (v0.26.2) | `pack/context.md`, `yo context`, the `yo init` scaffold | — | — | **Have** | — |

## 5. Notes on the candidates

### 5.1 MJ1: the elided result origin

The rule, from Yo's manual (`docs/en-US/OWNERSHIP_AND_BORROWING.md:611`): "When
the result's origin is elided, it is every reference parameter, so the caller
freezes all of them." Rust elides to the receiver. A model that writes
`fn(self : &Self, key : &Q) -> Option(&V)` means "borrows from `self`", and
gets a signature that also borrows from `key`. Nothing is unsound. The cost
lands at a caller, far from the signature. **Measured** (`e1`):

```yo
{ String } :: import("std/string");
{ HashMap } :: import("std/collections/hash-map");
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  mut(m) := HashMap(String, i32).new();
  m.insert(`a`, i32(1));
  mut(k) := `a`;
  r := m.get_key_value(&k);
  k = `b`;
  match(
    r,
    .Some(p) => println(p.1.*),
    .None => {}
  );
});
export(main);
```

```text
error[E0911]: Cannot write `k` here: `r` borrows `k` with `&` and is still live
```

The same program with `m.get(&k)` checks (`e2`), because `get` spells
`Option(&(V, self))` (`std/collections/hash-map.yo:664`) and `get_key_value`
does not (`:731`). That one site is a known workaround: spelling it trips an
open S2 (`issues/2026-12-08-a-tuple-of-references-spelled-with-self-…`). So
std's one elision over two reference parameters is there because of a
compiler bug, not by choice.

The lint: a warning when a result holds a reference, its origin is elided, and
two or more parameters hold references. The text names the parameters and the
narrowest origin the body satisfies; `yo fix` writes it. It is a warning
because the default is sound. `yo doc` printing elided
defaults is already a position of `REFERENCES_AND_ORIGINS.md` §7; this is the
same fact shown to the author instead of the reader.

### 5.2 MJ5: the hole in "exclusivity at accesses"

Mojo's draft, *Exclusivity checking in Mojo*, builds the case in three steps
(condensed here):

```text
trait IndirectAccess:
    def access(self, mut x: Int): ...
    def forward[U: IndirectAccess](self, other: U): ...

struct IntRef[o: MutOrigin](IndirectAccess):
    var ptr: Pointer[Int, Self.o]
    def access(self, mut x: Int):
        swap(self.ptr[], x)
    def forward[U: IndirectAccess](self, other: U):
        other.access(self.ptr[])

def duplicate[T: IndirectAccess](a: T):
    a.forward(a)
```

`duplicate(p)` reaches `swap` with both arguments naming one integer. The
draft's diagnosis: "type abstraction has erased part of the contract between
caller and callee", and "We cannot consider exclusivity checking sound if
ordinary checked code can circumvent it." Its repair is a second proposal of
1,341 lines (`exclusivity-trait-abstraction`) that extends `accesses` to
nested origins and to trait requirements.

Each step needs something Yo refuses (**measured**):

- `access` writes through a mutable pointer reached from a shared `self`.
  In Yo that is E0908 (`h1`): "`self` is a `&T` parameter, a read-only borrow
  of the caller's value, and the callee writes it." A `&` path to a `&mut` is
  read-only.
- With `self : &mut Self`, `duplicate` must lend one holder twice. That is
  E0910 (`h2`), reported in the generic body's instance.
- Two holders of one place cannot exist: the second `&mut x` is E0911 (`h3`).
  A `&mut` is not `Copy`.

The lesson is for the record, not for a change: the two rules that make Yo's
checker stricter than Mojo's in `i1` and `i3` are the rules that let a generic
function be checked without knowing its type arguments. A proposal to relax
either should be answered with this example. The three probes belong in the
origins corpus under one name.

### 5.3 MJ15: N3 after a shipped implementation

Austral's linear types were exercised by ten modules (the Austral study's
first limit). Mojo's are in a standard library whose lifecycle traits are
"stable in their entirety" since v1.0.0. Four observations:

1. **The opt-out carries the message.** `not Deinitable else "call 'commit()'
   or 'rollback()'"`. The compiler cannot know a type's consumers by name; the
   author can. In Yo's spelling the message is an argument of the negative
   impl. **Adopt into N3.**
2. **The generic default was flipped once.** Until v0.26.2 a trait inherited
   `ImplicitlyDestructible` and an `@explicit_destroy` mark opted out. Then:
   "`trait` declarations no longer automatically inherit", because "if many
   ecosystem libraries are written with unnecessary `ImplicitlyDestructible`
   bounds, that would hamper the usability of any individual `struct` type
   that opts-in". Structs kept the default. AU5 chose the other side for Yo:
   every generic may drop a `T`, and a generic opts in with `?Discard`.
   *Judgment*: AU5 is right for 0.4, since Mojo's side means auditing every
   generic body in std. But the choice is cheap only before packages exist.
   **N3's question should say that the polarity is decided before the
   registry (lane F)**, and that Mojo paid for deciding it after.
3. **A generic consumer takes the consumer as an argument**:
   `consuming_function[T: Movable, //, Cleanup: def(var T)](var value: T,
   consume: Cleanup)`. In Yo that is an `Impl(FnOnce(T) -> unit)` parameter.
   No feature is needed, and it is the answer to AU5's "a container of linear
   values has a different API".
4. **Nothing in the manual addresses a linear value across a suspension.**
   Mojo's async is unfinished, so AU4's rule (the abort walk) has no second
   witness.

### 5.4 MJ20: a precondition the compiler can evaluate

**Measured** (`c2c`):

```yo
second :: (fn(generic(N : usize), a : &Array(i32, N), requires(N > usize(1))) -> i32)(a(usize(1)));
main :: (fn() -> unit)({
  a := [i32(7),];
  _ := second(&a);
});
export(main);
```

`yo check` and `yo compile` accept it. `N` is 1 in the only instance, the
clause is the constant `false`, and the program ends with "requires failed: N
> usize(1) (at c2c.yo:2:66)", rc 134. With an explicit
`comptime` parameter (`c2d`) the report is worse than none: `pow2(i32(-1))`
with `requires(n >= i32(0))` fails with E1102 "shift count -1 is out of
range", raised inside the body, and the precondition is never mentioned.

Mojo checks the same clause (`where n >= 0`) at the call, and the note quotes
it: "constraint declared here evaluated to False, expected '(n >= Int(0))'".
What Yo should not take is how Mojo checks it inside a generic body. The
manual: "Mojo doesn't evaluate these propositions literally. Instead, it
analyzes them symbolically", so a caller with `where size >= 2` cannot call a
function with `where size >= 1` ("lacking evidence"), and `needs_even_size[4]()`
fails because "`%` and `//` don't" fold. That is a second, weaker prover.

The rule for Yo:

- When every free name of a `requires` clause is a compile-time value at a
  call (a `generic` value binder, a `comptime` parameter), the clause is
  evaluated by CTFE for that instance, before the body.
- `false` is an error at the call, with the note `comptime_assert` already
  prints ("in `second` with N = 1, instantiated here").
- A clause that mentions a run-time value is unchanged: an assert at entry,
  an obligation under `yo verify`. `m2` (a literal passed to a run-time
  parameter) stays the verifier's.

It adds no spelling and removes none. The 0.3 surface question is whether a
program that always traps at a call may be refused: *Judgment*, yes.

**Decided and landed** (VERDICTS-121 Q3, row `MOJO_ADOPTION_CANDIDATES.MJ20`,
v0.2.92), stated by what the clause names: a clause that names no run-time
parameter of the function (only `generic` binders, value or type, `comptime`
parameters, `::` constants and builtins) is evaluated at each call once the
compile-time arguments are bound (`check_decided_requires_for_call`,
`src/evaluator/calls/helper.yo`, on both call paths). `false` is E1109 at the
call, quoting the clause and the compile-time values it names, with a note at
the clause; `true` leaves no run-time check, because the body's entry guard for
such a clause is the bare predicate the instance folds
(`_build_staged_assert_call`, `src/evaluator/builtins/contracts.yo`). A clause
the instance cannot fold (it reads a run-time global) stays an entry check.
Every parameter of a compile-time function (`-> comptime(T)`) counts as a
compile-time value. Tests:
`tests/cli-cases/check-a-requires-over-compile-time-values-is-decided-at-the-call`
and `tests/comptime.test.yo`.

### 5.5 MJ42: who checks a foreign declaration

**Measured** (`m3`):

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
{ abs : c_abs } :: c_include("<stdlib.h>", abs : (fn(x : f64) -> f64));
main :: (fn() -> unit)({
  r := unsafe(c_abs(f64(-2.5)));
  println(&r);
});
export(main);
```

`yo compile` succeeds and the program prints `2`. clang prints two warnings
(`-Wabsolute-value`, `-Wliteral-conversion`), both of which exist only because
the argument is a literal. With the wrong arity (`m3b`) the build fails with
"too many arguments to function call" at `m3b.bin.c:2443`, a line of generated
C. `FFI.md:115` promises the check for pointers; C's arithmetic conversions
make it silent for numbers, in both directions.

Mojo cannot fix this: it has no header. Yo has the header in the translation
unit. A shape to probe *(verify)*:

- the result: a static assertion that the type of a call expression is the
  declared C type (`__typeof__`, which every supported C compiler has);
- arithmetic parameters: raise `-Wconversion` and `-Wfloat-conversion` to
  errors for the call statement only;
- the report: the assertion's message names the Yo declaration's file and
  line, so the agent is not sent to generated C.

An exact match on the whole function type (`_Generic` over a function pointer)
is too strict: `*char` against `const char *` would fail, and `std/libc`
declares many of those.

**Decided** (VERDICTS-121 Q4, row `MOJO_ADOPTION_CANDIDATES.MJ42`): the C
compiler checks each used `c_include` function, global and adopted struct field
through a per-declaration checker, by the value-preserving criterion.

**Landed in v0.2.94**: codegen always emits the checker of every used
declaration (`emit_ffi_header_checkers`) and the driver reports E0638 at the
declaration (`_ffi_check_failures`, `src/cli.yo`). What the ruling left open:

- *A constant operand* (an intrinsic's immediate) is declared
  `comptime(name) : T`; its checker passes the constant a call passes, since
  clang refuses a parameter there.
- *A function used as a value* is checked as `(f)(…)`, the function the value
  designates, never a macro of the same name.
- *An array field* of an adopted struct is checked by a pointer to its element
  and by its size.
- *`qsort` and `bsearch`* stay refused, as their uses were
  (`issues/2026-12-24-std-libc-qsort-and-bsearch-cannot-be-called.md`).
- *Platform-dependent types in std*: `chmod`, `fchmod` and `creat` take `u16`,
  `__assert_fail`'s line is `u16`, `WINT_MIN`/`WINT_MAX` are `i64`, and
  `MB_CUR_MAX` and `umask`'s result are typed by the platform.

**The v0.2.92 census.** The checker is `emit_ffi_header_checkers`
(`src/codegen/functions/ffi-checkers.yo`):
with no knob it checks the declarations a program calls or reads (the rule),
with `YO_DEBUG_FFI_CHECK=all` every declaration of every module it loads
(`register_all_ffi_decls`). Each checker is one `static inline` line, so a C
diagnostic's excerpt names it. The block raises `-Wconversion`,
`-Wsign-conversion`, `-Wfloat-conversion` and `-Wincompatible-pointer-types` to
errors and ignores pointee qualifiers and, a checker artifact, the
`printf`-family format warnings. Run with `all` over every `std/libc` module a
target includes (Linux: 433 functions and 348 globals; Windows: 370 and 266),
emitted for each `--target` and syntax-checked with the driver's flag set on
ten configurations: clang 21, gcc 14 and `zig cc` 0.16 on x86_64 glibc; `zig
cc` for x86_64 musl, aarch64 glibc, aarch64 and x86_64 macOS (with an empty
`sys/syscall.h`, which zig's macOS headers lack), x86_64 Windows (MinGW
headers) and wasm32-wasi; `emcc` 4.0.12 for wasm32-emscripten. The example
repos: raylib-yo (535 functions, 168 fields of adopted structs) against
nixpkgs raylib 6.2, markdown-it-yo (one function). tetris-yo,
http-server-demo-yo and markdown-yo have no `c_include`. What it flags:

- **Value-changing declarations, true positives, fixed in std**
  (`issues/fixed/2026-12-18-std-libc-declarations-the-header-checker-census-refused.md`):
  `UCHAR_MAX : char` (255 read as -1; every target but arm64), `SCHAR_MIN :
  char` (arm64, where `char` is unsigned), `MB_CUR_MAX : int` (`size_t`),
  `ftell -> int` (`long`).
- **Opaque types without their tag**, fixed in std: `tm`, `timespec`,
  `dirent` declared `Name : Type` lower to the bare name, which C refuses
  (no typedef), so `asctime`, `mktime`, `strftime`, `gmtime`, `localtime`,
  `timespec_get` and `readdir` could not be used at all; now `c_type("struct
  tm")` and the two others.
- **Symbols a platform's header does not declare** (left: a use fails to
  compile anyway, and the rule checks used declarations only): the 16 Annex K
  `_s` functions (Windows only), `gets` (gone from C11 glibc and musl), `CLK_TCK`
  and `gamma*` (not in glibc or musl), about 70 POSIX functions and constants on
  Windows and WASI, `environ`, `mremap` and `MREMAP_MAYMOVE` on macOS. Declared
  for no platform at all: `atomic_load_ptr`, `atomic_store_ptr`,
  `atomic_exchange_ptr`, `atomic_compare_exchange_strong_ptr`,
  `atomic_compare_exchange_weak_ptr` and `_Static_assert_fail` (dead; deletion
  deferred).
- **A value declared as a function**: `SIG_DFL`, `SIG_IGN` and `SIG_ERR` are
  `(fn(signal_num : int) -> unit)` in `std/libc/signal.yo`, but they are macros
  of function-pointer type ("called object type 'int' is not a function" on
  macOS and Windows).
- **A platform-dependent width with a portable spelling**: `chmod`, `creat`
  and `fchmod` take `mode : u32`; macOS's `mode_t` is `u16`, so the checker
  refuses them there (`u16` passes everywhere: it widens on Linux).
- **raylib-yo against raylib 6.2**: 7 functions (`DrawCircleGradient` and
  `ImageDrawRectangleLines` arity, `ImageColorContrast` float into int,
  `UpdateModelAnimation` int into float, `ImageDraw`, `ImageDrawTriangleEx` and
  `GetSplinePointBezierQuad` missing from 6.2) and fields (`FilePathList.capacity`
  gone, `boneCount`'s signedness in two structs). Its 14 array fields of
  adopted structs are refused by the checker's shape, since a C array is
  neither assignable nor an initializer; a plain read of such a field is
  refused by C too, a defect filed as
  `issues/fixed/2026-12-18-an-array-field-of-an-adopted-c-struct-cannot-be-read.md`
  (fixed in v0.2.100).
  markdown-it-yo's `setlocale` passes.

Two classes where the criterion refuses a declaration no Yo spelling can make
correct, for the advisor before v0.2.93 (VERDICTS-121 Q4 asks for exactly
these):

1. **A `const`-qualified pointer inside a function-pointer parameter.**
   `qsort`'s and `bsearch`'s comparator is `int (*)(const void *, const void
   *)`; Yo spells `(fn(a : *void, b : *void) -> int)` and has no `const`, so
   every target refuses it (clang `-Wincompatible-function-pointer-types`, gcc
   `-Wincompatible-pointer-types`, which gcc does not split from data
   pointers). "Pointee qualifiers ignored" covers the argument's own pointee,
   not the parameters of a function it points to. Recommendation: the checker
   passes a function-pointer argument as `(void *)` (its arity and types stay
   the author's, as an `extern`'s do), and the manual says so.
2. **Platforms that disagree on signedness.** `__assert_fail`'s `line` is
   `unsigned int` in glibc and `int` in musl, emscripten and WASI, so `uint`
   is refused on musl and `int` on glibc; `WINT_MAX` is unsigned on emscripten
   and WASI while their `wint_t` is `int`. Recommendation: such a declaration
   takes an opaque `Type` for the platform type, or goes in a per-target block;
   the criterion stays.

The `used` census, the v0.2.93 rule's own scope, over the compiler itself
(`src/main.yo` on x86_64 glibc): 97 checkers (41 functions, 56 globals and
constants, no adopted-struct field), none refused by clang 21 or gcc 14. A
second program with the same scope that calls into `std/env`, `std/sync` and
`std/time/datetime` reaches 54 checkers (10 functions, 44 globals and
constants), also clean: the globals are the errno constants, `SIZE_MAX`,
`stdout`, `errno` and the `memory_order_*` names; the functions are
`atomic_load_explicit`, `atomic_store_explicit`, `snprintf`, `localtime_r`,
`fwrite`, `getcwd`, `memcpy`, `memcmp`, `strlen`, `getenv`. The meaning of a
clean `used` run is that the declarations a real program reaches are
value-preserving against the headers, so the v0.2.93 rule adds no error to it;
the `all` census is the one that finds the unreached refused declarations. A
sample program using `std/collections/hash-map.test.yo` in test mode reaches 4
checkers (`memcpy`, `getenv`, `strlen`, `memcmp`) and `SIZE_MAX`.

## 6. Keep rejected

| Idea | Mojo's form | Why it stays out |
| --- | --- | --- |
| Borrow by default; an unmarked `mut` argument | the default convention; `add(a, b)` | "rejected for its hidden lowering"; decision 33 marks every lend |
| A transfer sigil | `x^` | A bare name is the move; rejected 2026-10-05 |
| Conventions as binder modifiers | `mut x: T`, `ref x: T`, `ref v = list[0]` | Decision 42: one spelling, and a reference is a type |
| Parametric mutability | `ref self` with `-> ref[self] T` | A third reference kind in the checker and the verifier (MJ3) |
| Exclusivity at accesses | two `ref` to one place | Mojo's own soundness draft (§5.2) |
| ASAP destruction and lifetime extension | `_ = value` to keep a guard alive | Two silent failure cases named by Mojo's manual (MJ14) |
| A move that runs code; immovable types | `__init__(move=)`, `not Movable` | Decision 40 |
| Implicit propagation and conversion of errors | `raises` | `try` is the only early exit (E-5) |
| Overloading; implicit conversions; initializer lists | `@implicit`, `f({3.0})` | `FUNCTION_OVERLOADING_POLICY.no-overloading` |
| Wrapping integer arithmetic | "no plans on changing" | `SAFE_MODE.traps` |
| Heap values at compile time | `materialize` | `COMPTIME_METAPROGRAMMING_AUDIT.md:291` |
| A symbolic prover for value constraints | "lacking evidence" | Z3 at the definition, CTFE at the call (§5.4) |
| A `where` clause on values; a message per constraint | `where n > 0 else "…"` | `requires` is the place; one meaning for `where` |
| Implicit generics | `def f(x: SIMD)` | Explicit over implicit |
| Deprecated aliases | v1.0.0's migration | No outside users |

## 7. Ranked top five, and the order

1. **MJ20.** Landed in v0.2.92 (VERDICTS-121 Q3, row
   `MOJO_ADOPTION_CANDIDATES.MJ20`, E1109; §5.4).
2. **MJ42.** First step: a census of `std/libc` declarations by result and
   parameter kind, and the `__typeof__` assertion for results. Parameters
   second.
3. **MJ1.** First step: the warning with no `yo fix`, run over `std/` and
   `src/`, expecting one hit. The fix needs
   `issues/2026-12-08-a-tuple-of-references-spelled-with-self-…` closed first.
4. **MJ15.** A paragraph in N3's question document: the message, and the
   sentence that the generic default is decided before lane F.
5. **MJ27 to MJ30.** Four lines in `LANGUAGE_FEATURE_CANDIDATES.md` §2. They
   cost nothing until `std/simd` is scheduled, and then they save a redesign
   Mojo went through (`==` on vectors).

Cheap and unranked: MJ5's corpus entry (tests only), MJ22 (codegen, Debug
builds), MJ38 (with COROUTINES Q13), MJ2's corrected row.

## 8. Findings to file

Not filed. Severity is a guess; "(→ MJn)" names the candidate that covers it.

| # | Symptom | Probe | Severity |
| --- | --- | --- | --- |
| F1 | `v :: try(parse(n));` in a function that returns a compile-time value is E1104 "`:=` declares a runtime variable", at a `:=` the user did not write; the help says "replace `:=` with `::`" | `m10e`, `m10` | bug, S3 |
| F2 | Dot-variant arms (`.Ok(n)`, `.Err(n)`) in the `cond` body of a function returning `comptime(Result(i32, i32))` fail with "Failed to infer enum variant type" and no E-code; the same body in a run-time function checks | `m10b`, `m10c` | bug, S3 |
| F3 | `mut(t) :: Array(u32, n).fill(u32(0));` in a compile-time body fails with "Expected compile-time value for \"mu\"", a prelude local, and no E-code (the missing code is the Roc study's F2). No other way builds a compile-time array of computed length | `c1`, `c1b` | gap, S3 |
| F4 | A `requires` over compile-time values that the call violates passes `yo check`; with a `comptime` parameter the body's error (E1102) is reported and the precondition is not | `c2c`, `c2d` | decided: E1109 at the call (VERDICTS-121 Q3, `MOJO_ADOPTION_CANDIDATES.MJ20`) |
| F5 | E0602 for an unmet `where` bound on a method points at the bound inside the `impl`, with no note naming the call or the type argument. The member-list text is already filed (`issues/2026-12-04-an-unmet-bound-on-a-constructed-trait-prints-the-trait-s-members.md`) *(verify: the missing note is not part of it)* | `m14b` | bug, S3 |
| F6 | A failed `requires` at run time prints the clause's location ("requires failed: x > i32(0) (at m2.yo:2:33)") and not the call that violated it | `m2` | bug, S3 |
| F7 | A `c_include` function declared with the wrong arithmetic types compiles and returns a wrong value; a wrong arity is reported against the generated C file | `m3`, `m3b` | decided: the C compiler checks the declaration (VERDICTS-121 Q4, `MOJO_ADOPTION_CANDIDATES.MJ42`); defect `issues/fixed/2026-12-17-a-c-include-declaration-with-a-wrong-arithmetic-type-compiles-and-returns-a-wrong-value.md` |
| F8 | A compile-time array read at run time is a C compound literal at each read site; at `-O0` the table is rebuilt per read | `t1`, `c1b`, `ctest/` | performance, S3 (→ MJ22) |
| F9 | `plans/backlog/REFERENCES_AND_ORIGINS.md:1084` describes Mojo's origin as singular; Mojo has unions | — | stale record (→ MJ2) |

Seen and already filed: `HashMap.get_key_value` freezes its key (`e1`), the
visible side of `issues/2026-12-08-a-tuple-of-references-spelled-with-self-…`.

## Sources

Read 2026-12-16 and 2026-12-17 from `github.com/modular/modular`, branch
`main`; copies are in `fable/probes-2026-12-16/fable-mojo/src/`.

- **Manual** (`Mojo/docs/site/manual`). Read in full: `values/ownership`,
  `values/lifetimes`, `lifecycle/death`, `lifecycle/explicit-destroy`,
  `metaprogramming/constraints`, `/comptime-evaluation`, `/materialization`.
  Read in part: `lifecycle/life`, `lifecycle/trivial`, `parameters` (the SIMD
  case study), `traits`, `metaprogramming/reflection`, `errors` (`Never`,
  parametric raises), `interop/safety`, `interop/passing-data-to-c`,
  `python/python-from-mojo`, `python/mojo-from-python`. Headings only:
  `generics`, `interop/data-types`, `interop/interoperability`,
  `python/types`. Fetched and not read: the pointer pages, closures, structs,
  value semantics, context managers.
- **Release notes**: v0.26.2 (2026-03-19), v1.0.0 (2026-08-11), v1.1.0
  (2026-09-17), v1.2.0 (2026-10-22), the unreleased v1.3.0 file and the
  nightly changelog. Read by search, not end to end. The release list and the
  `std.algorithm` page were read at `mojolang.org` through a fetch tool that
  summarizes.
- **Proposals** (`Mojo/proposals`), by header and the sections cited:
  `exclusivity` (Draft, 2026-11-28), `exclusivity-trait-abstraction` (Draft),
  `origin-access-refinement` (Proposal, 2026-11-15), `typed-raises`
  (Implemented), `typed-raises-heterogenous` (Draft), `simd-comparable`
  (Implemented), `async-design` (Draft, 2026-10-01), `c-abi-proposal`
  (Implemented), `deinit-arg-convention`, `remove_move_and_copy_init`,
  `where_clauses`, `edge-case-behaviors` (Draft), `bounds-checking`,
  `struct-extensions` (Draft).
- **Standard library**: `std/algorithm/functional.mojo`,
  `std/algorithm/backend/vectorize.mojo`.

Not read: the compiler's sources, the standard library beyond those two files,
the forum, and the GPU documentation.

## Method

- Yo: `~/Workspace/Yo` at `f61993440`, read only. Decision ids are rows of
  `plans/DECISIONS.tsv`.
- Probes: `yo check` with the seed `yo 0.2.89` and its bundled `std`, one file
  per call. `m2`, `m3`, `m3b` were also compiled and run; `t1` and `c1b` were
  emitted as C. The 16-entry C reduction was compiled with clang 21.1.7 and
  gcc 14.3.0 at `-O0` and `-O2`.
- Counts: `grep` over `*.yo`; the elision census is
  `fable/probes-2026-12-16/fable-mojo/scripts/elided2.py` (signatures written
  `(fn(...) -> R)`; it does not see a signature split in an unusual way).
- Nothing was built, verified with Z3, or filed.

## Maintenance

- A row that lands is cut to one line naming where it landed.
- MJ4, MJ5 and MJ15 rest on Mojo drafts; re-read `exclusivity.md` and
  `origin-access-refinement.md` when Mojo ships either.
- MJ31 is "nothing to adopt" because the feature is not public. Re-check when
  Mojo's async is stable.
