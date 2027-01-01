# Formal Verification — Dafny-style compile-time verification for Yo

> **Trued 2026-12-22 (backlog cleanup, against `origin/develop` `3a4b8df9ab`):** One status in the 2026-11-07 note is wrong today: the vacuity probes are not open, they are largely built (the outcomes `contradictory`, `trivial`, `restated` and `unprobed`; `src/verifier/driver.yo`, `probe_ensures_trivial` in `src/verifier/vc.yo`). Since [`PROOF_KERNEL`](PROOF_KERNEL.md) K0 (v0.2.92) `yo verify`, its flags and the solver are out of the product, `--report` proves with Yo's own kernel, the verifier described here runs in CI's internal tests only until K4, and the text about commands and builds below is history. The last section, "Carried from the archived studies", was added the same day; nothing else in this document was changed.
>
> **Amended 2026-12-19 (maintainer; [`PROOF_KERNEL.md`](PROOF_KERNEL.md)):** D2, "Z3 only", is reversed: proofs will be checked by a kernel for Lean 4's type theory written in Yo, and Z3 leaves the product at K0 with `yo verify`, and stays CI's oracle, as tests only, until K4 (amended 2026-12-21, PROOF_KERNEL K-D2 and K-D7). D6 stands for what a clause means (exact width, wrapping); D7's `rlimit` budgets lapse with the solver. The walk, the clauses and the fixtures described here stay.

> **Amended 2026-12-19 (maintainer; [`VERDICTS-123`](../verdicts/VERDICTS-123-loop-clauses-in-the-head.md)):** a loop's clauses move from the body into the loop's head, `while(c, invariant(…), decreases(…), body)` and `for(src, invariant(…), x => body)`. Where this document says "a leading `invariant(...)`" or "the first statement of the body", read the head form once that change lands (v0.2.91). What is proved about a loop does not change.

> **Trued 2026-11-07 (plans audit after VBD):** LANDED DESIGN + OPEN TAIL (trued 2026-11-07): Phase 0 and V1–V7 have all landed (V7 complete 2026-09-19), and this is the authoritative verifier design (D1–D12). Still open: vacuity probes, `paranoid`, the mutation gate and distrust lane, `--blame`, and open questions 1-3, 6 and 7. Open question 5 is closed by decision 43, and the `inout` spellings below read as `&mut`. Candidate for reference/ once the open tail moves to THEOREM_PROVING_DIRECTION/SELF_VERIFICATION.

> **Status: ACTIVE PLAN — revised 2026-09-04.**
> This revision replaces the 2026-05 draft's recommendation ("land Phase 0,
> park the verifier"). The decision is now made: **Yo builds a compile-time,
> SMT-backed verifier in the Dafny / SPARK tradition**, because Yo's design
> center is LLM authorship and contracts-with-proofs are the strongest oracle
> an LLM authoring loop can get. It aligns with
> [`ROADMAP.md`](../ROADMAP.md) Phase 1 ("Formal verification — the flagship").
>
> Three decisions shape everything below:
>
> 1. **Compile-time verification, not runtime-only.** `requires(...)` /
>    `ensures(...)` are today lowered to runtime `assert(...)`. The verifier
>    discharges them **statically with Z3** (Dafny model): a violated
>    contract is a *compile error with a concrete counter-example*.
> 2. **Z3 only.** One solver, pinned and versioned. CVC5, CBMC, KLEE and
>    SeaHorn integrations from the old draft are **dropped** (see
>    [Decision log](#decision-log)).
> 3. **No magic `result` keyword.** A post-condition names the return value
>    through Yo's **existing labeled-return syntax**: `-> (result : i32)`.
>    The 2026-05 draft's magic identifier is removed (breaking change, see
>    [Breaking-change ledger](#breaking-change-ledger)).
>
> Phase 0 (the contract *surface*, runtime-checked) is **landed**; the
> verifier phases V1–V7 below are the implementation plan.

---

## Table of contents

1. [Goal & positioning](#goal--positioning)
2. [Non-goals](#non-goals)
3. [Current state — audited 2026-09-04](#current-state--audited-2026-09-04)
4. [The surface](#the-surface)
5. [Named returns in `ensures(...)` — the decision](#named-returns-in-ensures--the-decision)
6. [Verification semantics](#verification-semantics)
7. [Architecture](#architecture)
8. [SMT encoding reference](#smt-encoding-reference)
9. [Solver harness: Z3, pinned, deterministic](#solver-harness-z3-pinned-deterministic)
10. [Diagnostics & counter-examples](#diagnostics--counter-examples)
11. [CLI & pipeline integration](#cli--pipeline-integration)
12. [Implementation plan — phases V1–V7](#implementation-plan--phases-v1v7)
13. [Test strategy](#test-strategy)
14. [Design for LLM authorship](#design-for-llm-authorship)
15. [Trade-offs accepted](#trade-offs-accepted)
16. [Breaking-change ledger](#breaking-change-ledger)
17. [Decision log](#decision-log)
18. [Risks](#risks)
19. [Open questions](#open-questions)
20. [History & audit trail](#history--audit-trail)
21. [References](#references)

---

## Goal & positioning

Make Yo a language where **correctness properties are proved at compile
time**, with a graduated cost model:

- **Free** — properties the compile-time evaluator already discharges
  (literal arithmetic, CTFE-evaluable predicates, comptime contracts).
  No solver involved; these are already compile errors today.
- **Cheap** — properties Z3 discharges in milliseconds on the verifiable
  subset: bounds, non-zero divisors, sign reasoning, linear arithmetic,
  `cond`/`match` path reasoning, modular call-site obligations.
- **Annotated** — loop invariants, `decreases` measures, ghost values:
  properties the user (usually an LLM) must *state* before Z3 can prove
  them.
- **Runtime fallback** — anything the solver cannot discharge within its
  deterministic budget degrades to today's runtime `assert(...)` in
  `VerifyOrAssert` mode. Verification is adoptable file-by-file and
  clause-by-clause; this is the pragmatic wedge Dafny never had, and it
  is why **`VerifyOrAssert` is the flagship mode** (per ROADMAP Phase 1).

Yo's design center is **LLMs as primary code authors**. Contracts are the
artifact that converts silent LLM hallucination into compile errors with
concrete counter-examples: an LLM that writes `requires(...)` /
`ensures(...)` alongside its implementation gets a second oracle (beyond
the typechecker and test runner) saying "wrong, here is the exact input
that breaks it" — closing the iteration loop without the LLM having to
invent inputs that trigger the bug.

The pitch: **"Every function carries an executable specification.
`yo verify` turns it into a proof — or a counter-example — without
leaving the source file."**

This is Dafny's verification semantics and SPARK's gradual-adoption
model, adapted to Yo's syntax, algebraic-effect model, C11 codegen
pipeline, and LLM-author focus.

## Non-goals

- **No full dependent types.** No Π/Σ types, no value-indexed type
  families beyond existing GADTs. Refinements are predicates attached to
  existing types.
- **No interactive theorem proving.** No tactic language, no proof
  states, no stepping through obligations. Either Z3 discharges the VC or
  the author edits the annotations.
- **No second solver.** Z3 only. The solver-facing surface (SMT-LIB 2
  over stdio) is deliberately generic, but nothing else is wired, tested,
  or supported. Multi-solver support is a non-goal until there is a
  demonstrated need.
- **No external bounded model checkers.** The CBMC / KLEE / SeaHorn
  annotation emitters from the old draft are dropped.
- **No capability lattice / taint tracking** in this plan. The old
  draft's Phase 4 (Untrusted/Trusted/Secret ranks, constant-time crypto)
  was new infrastructure orthogonal to VC generation; it moves to
  `plans/backlog/` thinking when the core verifier exists.
- **No type invariants** (`invariant(...)` on struct/object types) in the
  initial phases — loop invariants only. Type invariants interact with
  every constructor and `inout` method; deferred (Open Question 6).
- **No verified compiler.** The Yo→C lowering stays unverified; proofs
  are at the Yo source level. (Amended 2026-11-13: this is a non-goal of
  the verifier and of this plan. Checking the lowering is
  [`PROVEN_CORE.md`](PROVEN_CORE.md)'s P4, a separate plan that starts
  after VBD.)
- **No float reasoning.** `f32`/`f64` are outside the verifiable subset
  (Open Question 4).
- **No mandatory verification.** Code without contract annotations and
  without a verification pragma compiles exactly as today. (Amended
  2026-11-13: this holds until the default flips. The decision to make
  `verify+` the default, and its gates, are
  [`DEFAULT_ON_VERIFICATION.md`](DEFAULT_ON_VERIFICATION.md).)

## Current state — audited 2026-09-04

A full audit of the landed Phase 0 surface, against the actual tree. File
references are current paths (the 2026-05 draft cited the retired
TypeScript compiler — `src/expr.ts`, `src/evaluator/builtins/contracts.ts`,
`src/types/compatibility.ts`, …; all such citations in this revision point
at the live `.yo` sources).

### What works today (Phase 0 — landed)

| Capability | Where | Notes |
| --- | --- | --- |
| Contract builtins registered: `requires`, `ensures`, `invariant`, `ghost`, `ghost_fn`, `old` | `src/expr.yo:60-65` (`BF_REQUIRES` … `BF_OLD`) | Parse as ordinary `FnCallExpr` nodes; no parser changes were needed |
| Signature extraction of `requires(...)` / `ensures(...)` into side tables | `src/evaluator/types/function.yo` (`g_func_requires_exprs` / `g_func_ensures_exprs`, `register_func_*_exprs`, `copy_func_contract_exprs`, `get_func_*_exprs`) | Keyed by fn-type-expr id, re-keyed to the FuncVal id. The `TypeValue.Func` struct cannot carry `AstExpr`s (definitions must not depend on expr), hence the side-table design — the verifier reuses these tables as its contract input |
| Strict clause-zone order `generic(0) → params(1) → where(2) → requires(3) → ensures(4)` | `_clause_zone` / `_zone_label` in `src/evaluator/types/function.yo` | Out-of-order clause is a syntax error with a "Move X before Y" hint |
| Single-call rule + zero-argument rejection | `src/evaluator/builtins/contracts.yo` (`_reject_zero_arg_marker`) | Two `requires(...)` clauses in one signature is a syntax error |
| Runtime lowering: contracts spliced into the body as `assert(P, "requires failed: ...")` / `comptime_assert(...)` | `wrap_function_body_with_contracts` in `src/evaluator/builtins/contracts.yo`; called from `src/evaluator/calls/function_type.yo:888` | Dispatches on `isCompileTimeOnly` of the return. `ensures` wraps the body as `{ snapshots; requires-asserts; <binding> := (<body>); ensures-asserts; <binding> }`; unit returns skip the binding |
| `old(...)` entry-snapshot hoisting | `_hoist_old_in` in `src/evaluator/builtins/contracts.yo` | Each `old(e)` becomes `__yo_contract_old_K := e` at entry, rewritten into the predicate |
| Magic `result` identifier inside `ensures(...)` | `_RESULT_IDENTIFIER` in `src/evaluator/builtins/contracts.yo` | **To be replaced** by named returns (Phase V1) — see below |
| Loop `invariant(...)` must be the first statement of the `while` body | enforced in the `while` evaluation path | Placement anywhere else (including nested branches) is rejected |
| Pragmas `Pragma.Verify`, `Pragma.VerifyOrAssert`, `Pragma.NoContracts` | prelude `Pragma` enum; mapping in `src/evaluator/builtins/pragma.yo` | `Verify`/`VerifyOrAssert` parse and warn "verify mode not implemented". `NoContracts` fully works (erases the splice) |
| `std/spec/` skeletons | `std/spec/refine.yo`, `std/spec/numeric.yo` | `Refine(T)`/`NonZero`/`Bounded`/`NonEmpty`/`Positive`/… are identity type aliases today; the predicate parameter does not exist yet |
| Tests | `tests/spec/`: `contracts_phase0.test.yo` (31 tests), `pragma_no_contracts.test.yo`, `pragma_verify.test.yo`, `refine_types.test.yo` | All green as of this audit (`yo test ./tests/spec/contracts_phase0.test.yo` → 31/31) |

### The labeled-return syntax already exists (and is currently dropped)

Yo already parses **labeled returns**: `-> (name : i32)`, `-> (comptime(name) : i32)`.
The function-type evaluator validates the label
(`src/evaluator/types/function.yo:3810-3945`, `return_label`), then —
today — **drops it**: nothing downstream binds or reads the label.

Measured behavior (this audit, `tmp/fixme.yo`):

```yo ignore
f :: (fn(x : i32, ensures(retval >= i32(0))) -> (retval : i32))( ... );
// → Error: Variable "retval" not found.
```

So the syntax the new design needs is already legal; only the plumbing is
missing. That is Phase V1.

### What is missing (the gap the verifier fills)

1. **No compile-time discharge.** Contracts are runtime asserts. A
   violated `requires` is a panic at run time, discovered only when
   someone runs the code with a triggering input.
2. **No caller-side obligations.** The runtime model checks `requires`
   inside the callee at run time. Dafny-style modular verification needs
   the *caller* to prove each callee's `requires` statically and to
   *assume* the callee's `ensures` afterwards.
3. **No path conditions, no symbolic state.** `EvalValue.UnknownVal`
   means "type known, value unknown" and carries no symbolic
   information. There is no SSA, no constraint accumulation across
   `cond`/`match`, no loop reasoning.
4. **No solver integration at all.** No SMT-LIB emission, no Z3
   acquisition/pinning, no verdict plumbing, no counter-example
   rendering.
5. **`result` is a magic identifier** bound by the wrapper lowering, not
   tied to the signature — the exact design this revision removes.
6. **`Refine(T)` ignores its predicate** — refinement aliases are
   documentation today.

### Stale claims removed from the 2026-05 draft

| Old claim | Reality |
| --- | --- |
| "Recommended near-term commitment is Phase 0 only; Phase 1+ parked" | Superseded — ROADMAP Phase 1 makes verification the flagship; this doc is the implementation plan |
| Phase-1 estimate "13–19 person-months" built on *extending the evaluator* with path-condition tracking (old audit §B1: 4–6 months for that alone) | The architecture changed: a **separate verifier pass** over the evaluated AST (Dafny/Boogie shape), not an evaluator extension. Path conditions live inside the verifier, where they belong. Revised per-phase estimates in [Phases V1–V7](#implementation-plan--phases-v1v7) |
| "VIR (Verification IR)" as a pipeline stage with its own design doc | Replaced by an **in-memory VC term representation** (`src/verifier/terms.yo`) and direct SMT-LIB 2 emission. No persisted IR, no separate VIR document |
| Backend matrix (Z3, CVC5, CBMC, KLEE, SeaHorn) | **Z3 only** |
| `result` magic identifier (old §A4, §D4 debated reserving it as a keyword) | Removed. Named returns instead |
| Capability lattice / taint ranks (old §B5) | Deferred — not in this plan |
| Phase-0 progress cited "26 tests across 3 files" | Now 4 files; `contracts_phase0.test.yo` alone has 31 tests |
| `while(runtime((i < n)), {...})` in examples | Outdated — `while` conditions are runtime by default; write `while(i < n, {...})` |
| TS-era paths (`src/expr.ts:742`, `src/evaluator/types/function.ts`, `src/types/compatibility.ts`, `src/evaluator/memory-safety.ts`, `src/codegen/functions/generation.ts`, `src/version-cache.ts`, …) | All retired with the TypeScript compiler (frozen at `src-attic-final`); current paths used throughout |

## The surface

Six primitives exist today (`requires`, `ensures`, `invariant`, `ghost`,
`ghost_fn`, `old`); the verifier adds three (`decreases`,
`forall`/`exists`, `==>`) and one real type constructor
(`Refine(T, predicate)`), plus the three verification pragmas that already
parse.

### 1. `requires(...)` — pre-condition

Lives in the function-type signature clause-list, after parameters and
`where(...)` (zone order is enforced today):

```yo
divide :: (
  fn(
    x : i32,
    y : i32,
    requires(y != i32(0))
  ) -> i32
)(x / y);
```

One `requires(...)` call takes one or more predicates as arguments; they
are conjoined. Per-argument source spans are preserved so a failure
pinpoints the exact predicate. Zero arguments and multiple `requires(...)`
clauses are syntax errors (enforced today).

**Verification semantics:** at the callee, `requires` is *assumed* (the
callee may use it); at each **call site**, every predicate must be
*proved* under the caller's path condition. In the runtime-only mode
(today's behavior) it is checked by the entry assert.

### 2. `ensures(...)` — post-condition

Same signature clause-list, after `requires(...)`:

```yo
abs :: (
  fn(
    x : i32,
    ensures(
      (result >= i32(0)) && ((result == x) || (result == -x))
    )
  ) -> (result : i32)
)(
  cond((x >= i32(0)) => x, true => -x)
);
```

**Verification semantics:** the callee must prove every predicate on
every normal-exit path, with the return label bound to the returned
value; call sites *assume* the predicates after a proved call.

### Named returns in `ensures(...)` — the decision

**There is no magic `result` keyword.** A post-condition names the return
value with Yo's **existing labeled-return syntax**; the label is an
ordinary binding whose scope is the contract clauses:

```yo ignore
// Any label works — it is the user's name, declared in the signature:
fn(ensures((answer < i32(0)))) -> (answer : i32)

// Same identifier convention users already know from parameters:
fn(inout(n) : i32, ensures((n == (old(n) + i32(1))))) -> unit
```

Why this beats a magic identifier (old draft §A4/§D4, resolved by
decision):

1. **It is the syntax Yo already has.** Parameters are named in the
   signature; the return value is a parameter of the post-condition.
   `-> (result : i32)` is exactly that, parsed since before Phase 0.
2. **No scope magic.** The 2026-05 draft needed a "magic identifier,
   in scope only inside `ensures(...)`" with a keyword-reservation audit.
   A labeled return is a normal binding introduced by a normal syntax
   element — the evaluator binds it exactly where the wrapper already
   binds its internal result value today.
3. **Self-documenting signatures.** `-> (count : usize)` reads as a
   contract-visible name; callers and LLMs see one vocabulary. (Ada and
   SPARK name their out-parameters; Eiffel's `Result` and Dafny's
   `result` are the keyword approach — Yo goes the Ada way because Yo
   already has the surface.)
4. **No collision story.** `std/imm` has local `result` bindings today;
   the Phase-0 workaround ("wrapper-bound local, not a keyword") was
   clever but fragile. With labels, `result` is just a name a user may
   pick — or not.

Rules:

- **Labeled non-unit return:** the label is bound in every `ensures(...)`
  predicate to the function's returned value. The wrapper lowering binds
  `<label> := (<body>)` instead of today's `result := (<body>)`.
- **Unlabeled non-unit return:** the return value is not nameable in
  `ensures(...)`. Predicates may still constrain parameters and
  `old(...)` expressions. If a predicate references an unbound identifier
  and the return is unlabeled, the diagnostic appends a targeted hint:
  *"to name the return value in `ensures(...)`, label the return:
  `-> (<name> : i32)`"*. (The base error is the ordinary
  `Variable "x" not found.` — the hint is additive, not a new error
  class.)
- **Unit return:** no return binding exists. `-> (name : unit)` parses;
  referencing `name` in `ensures(...)` errors ("unit-returning function
  has no return value to name"). The wrapper keeps today's unit special
  case (no `void` binding in emitted C).
- **Tuple/aggregate returns:** the label names the whole value;
  predicates project fields from it (`result.0`, `result.left`, …).
- **`ghost_fn` specifications follow the same rule** — a ghost function's
  `ensures(...)` binds its own labeled return.
- **`old(...)`** refers to a parameter's entry-time value (already
  implemented as entry snapshots; the verifier encodes it as a two-state
  variable — see [Loops & mutation](#loops-mutation-old-and-decreases)).

Migration for code relying on the magic `result`: add the label —
`-> (result : i32)`. The 10 `ensures` sites in `tests/spec/` and the
cheatsheet example are the known in-repo migration set (Phase V1 task).

### 3. `invariant(...)` — loop invariant

Lives as the **first statement of a `while` body** (placement enforced
today). Multiple predicates are conjoined arguments of one call:

```yo
sum_to :: (
  fn(
    n : i32,
    requires(n >= i32(0)),
    ensures(result == ((n * (n + i32(1))) / i32(2)))
  ) -> (result : i32)
)({
  i := i32(0);
  acc := i32(0);
  while(i < n, {
    invariant(i >= i32(0), i <= n, acc == ((i * (i + i32(1))) / i32(2)));
    i = (i + i32(1));
    acc = (acc + i);
  });
  acc
});
```

**Verification semantics:** the invariant must hold on loop entry and be
re-established by every iteration; the exit path assumes
`invariant && !(cond)`. `break`/`continue` interact precisely — see
[Loops & mutation](#loops-mutation-old-and-decreases).

Struct/object **type invariants** are out of scope (non-goal above).

### 4. `ghost(...)` / `ghost_fn(...)` — specification-only code

Two distinct builtins (split resolved old audit §A3):

- `ghost(name := expr)` — a binding visible only to contracts and other
  ghost code; **erased before codegen** (today it evaluates at runtime as
  a transparent marker — V5 makes erasure real; see the
  [breaking-change ledger](#breaking-change-ledger)).
- `ghost_fn(fn_value)` — marks a function as specification-only: callable
  only from contract context, erased at codegen. Ghost spec functions
  return ordinary `bool`.

```yo
permutation :: ghost_fn(
  (
    fn(
      a : Slice(i32),
      b : Slice(i32)
    ) -> bool
  )(
    Multiset.from_slice(a) == Multiset.from_slice(b)
  )
);
```

### 5. `decreases(...)` — termination measure (new builtin, Phase V4)

A signature clause after `ensures(...)` (zone 5) for recursive functions,
and a loop-body statement immediately after `invariant(...)` for loops:

```yo ignore
factorial :: (fn(
  n : u32,
  requires((n <= u32(12))),
  ensures((result == fact_of(n))),
  decreases(n),
) -> (result : u32))( ... );
```

- Without `decreases(...)`, recursive functions and annotated loops get
  **partial correctness only** (D12. *Corrected 2026-12-15:* not "Dafny's
  default" — Dafny proves termination by default and infers the measure;
  [`DAFNY_ADOPTION_CANDIDATES.md`](DAFNY_ADOPTION_CANDIDATES.md) §8): the
  post-condition is proved *assuming* termination; no termination proof is
  attempted.
- With it, the verifier proves the measure is non-negative (well-bounded)
  and strictly decreases at each recursive call / loop back-edge.
  Measures may be integer expressions or lexicographic tuples
  (`decreases((a, b))`).

### 6. Quantifier builtins — `forall`, `exists`, `==>` (new, Phase V5; NAMING, maintainer decisions 2026-09-11: `forall` takes the word RESERVED for it since FORALL_TO_GENERIC (the lex-time hold-back is released — it existed for exactly this), and `exists` is TAKEN AS A KEYWORD: std/fs's path check is defined `_exists` and re-exported under its historical name via `export(exists : _exists)`, while the evaluator's `_evaluate_exists_or_call` dispatches the quantifier in ghost context and the ordinary call path everywhere else — every existing `exists(path, io)` import keeps working)

Well-formed **only inside ghost context** (contract clauses, `ghost(...)`
bindings, `ghost_fn` bodies) — enforced by an `is_ghost_context` flag on
the evaluation context (resolves old audit §A5). Calling them from
ordinary runtime code is a compile error, mirroring how `unwind(...)`
is only well-formed inside `ctl(...) -> R`:

```yo
sorted_quantified :: ghost_fn(
  (fn(s : Slice(i32)) -> bool)(
    forall(
      i : usize,
      j : usize,
      ((i < j) && (j < s.len())) ==> (s(i) <= s(j))
    )
  )
);
```

ASCII spellings on purpose — LLM training data and copy-paste safety
(old draft's "no ∀/∃/⇒" stance, kept).

### 7. `Refine(T, predicate)` — refinement types (real implementation, Phase V6)

`Refine(T, p)` becomes a genuine comptime type constructor: erased to
`T` at codegen (zero runtime cost), distinct at the type level, with
construction sites generating proof obligations:

```yo
NonZero :: (fn(comptime(T) : Type) -> comptime(Type))(
  Refine(T, x => (x != T(0)))
);

safe_div :: (fn(num : i32, denom : NonZero(i32)) -> i32)(num / denom);
```

- `Refine(T, p) <: T` freely (erasure); `T → Refine(T, p)` requires
  proving `p(x)` at the coercion site (a VC).
- Composition normalizes: `Refine(Refine(T, p), q)` ≡
  `Refine(T, (x) => (p(x) && q(x)))`.
- Entry paths: literal construction (CTFE discharges when the value is
  known), `.check(...)` returning `Option(Refine(T, p))`, and
  `.unchecked(...)` under `pragma(Pragma.AllowUnsafe)`.
- Today's one-argument `Refine(T)` aliases in `std/spec/` gain the
  predicate parameter in V6 — breaking change for the skeleton API
  (ledger entry 3).

### Verification modes (pragmas exist today; semantics land in V3)

| Pragma | Mode | Behavior |
| --- | --- | --- |
| (default — no verification pragma) | `runtime` | Contracts lower to runtime `assert(...)` / `comptime_assert(...)` — **today's behavior, unchanged** |
| `pragma(Pragma.Verify);` | `verify` | Contracts and auto-obligations (AoRTE, below) are proof obligations. Refuted ⇒ compile error with counter-example. Unprovable-within-budget ⇒ compile error. Runtime asserts are **not** emitted (the proof replaces them) |
| `pragma(Pragma.VerifyOrAssert);` | `verify+` | Try to prove. Proved ⇒ erased (no runtime cost). Refuted ⇒ compile error (a refutation is a bug, never assert-worthy). Budget-exhausted ⇒ fall back to today's runtime assert. **Flagship mode** |
| `pragma(Pragma.NoContracts);` | `ignore` | Contracts erased entirely (works today) |
| (no pragma; CLI only) | `paranoid` | `verify+` minus the erasure: every obligation is proved (Refuted ⇒ compile error), and every contract assert is emitted as in `runtime`, Proved ones included. The distrust lane's mode (`../backlog/SELF_VERIFICATION.md` "Trust") and the recovery mode if a verifier soundness bug ever ships: a program keeps its proofs AND its tripwires. It also disables CP2g's side table (`../backlog/CODEGEN_PERFORMANCE.md`), which is its exact inverse |

A CLI global override `--verify-mode {runtime,verify,verify+,ignore,paranoid}`
selects per invocation; the pragma is source-of-truth when present, with
one exception: `paranoid` beats a module's `Pragma.Verify`/`VerifyOrAssert`
(today `resolve_verify_mode` lets the pragma win unconditionally — that
one branch is the change), because a lane that distrusts the verifier
must be able to re-arm the asserts the module's author told it to erase.

## Verification semantics

### Modular verification: callee and caller obligations

The Dafny model, exactly:

| Site | `requires(P)` | `ensures(E)` |
| --- | --- | --- |
| **Callee verification** (function's own file, any verify mode) | **Assume** `P` on entry | **Prove** `E` on every normal-exit path, return label bound |
| **Call site** (in any verified function) | **Prove** `P[args/params]` under the caller's path condition | **Assume** `E[args/params]` after the call |

This gives compositional reasoning: a caller never opens the callee's
body; it reads only the signature. It also means contracts are usable
*without* the callee itself being verified — a contract on a function in
a `runtime`-mode file is still assumed at verified call sites (the
callee's file decides whether *its* body must prove anything).

### The verifiable subset

Verification is defined over a **subset of Yo** that grows per phase
(SPARK's approach: a defined verifiable subset, not all-or-nothing). In
`verify`/`verify+` files, a function whose body uses a construct outside
the current subset produces a precise error:
`cannot verify: <construct> is outside the verifiable subset (phase V3)`
— or, in `verify+`, degrades the function to runtime asserts.

| Construct | Status |
| --- | --- |
| Integer/bool arithmetic, comparisons, logical ops, `cond`, `match`, `if` | V3 |
| Let bindings (`:=`, `::`), field access, tuple/struct/enum construction | V3 |
| Calls to contract-carrying or verified pure functions; CTFE-computable calls | V3 |
| `assert(P)` sites (become obligations, then assumptions), `panic` paths (a diverging path owes no `ensures`) | V3 |
| Slices/arrays with `len` (index bounds are auto-obligations) | V3 |
| `while` loops with `invariant(...)`; `break`/`continue` | V4 |
| Recursion (with `decreases(...)` for termination) | V4 |
| `ghost(...)`, `ghost_fn(...)`, quantifiers, `old(...)`/`inout` two-state, `Seq`/`Multiset`/`Set` | V5 |
| Trait-method calls under trait contracts; generic functions; `Refine` | V6 |
| `str`/`String` values: length, byte reads, `==`, `+`, literals (the byte pair of the list model) | SELF_VERIFICATION L1, **landed v0.2.88** |
| `object` types (heap references), string mutation, floats | **out of subset** initially — `object` is planned (V6+); floats open-ended non-goal |
| Effects (`ctl` handlers, `io.await`), `unsafe(...)`, raw pointers, `asm(...)`, FFI `extern`, parallelism | **outside the subset** — a verified function body may not contain them (effects double as the frame rule, below) |

### Purity and the effect frame rule

A verified function must be **checked-pure** at the syntactic level Yo
already exposes: no effect parameters used in the body, no `ctl(...)`
handlers, no `await`, no `unsafe`, no `asm`, no FFI calls, no writes to
module-level globals. This is exactly ROADMAP Phase 1's "leverage the
effect system as the frame rule": the hardest part of verifying
imperative code — framing what a call may modify — falls out of
machinery that already exists. A call in a verified body may only target:

1. **CTFE-computable** callees (arguments all comptime-known) — folded to
   constants, no VC;
2. callees **with contracts** — prove `requires`, assume `ensures`
   (regardless of the callee's own file mode);
3. callees **verified in the same compilation without `ensures`** —
   `requires` still proved; the result is unconstrained beyond its type
   (sound, occasionally useful);
4. a **whitelisted set of pure builtins** with hand-written SMT axioms
   (`min`, `max`, `abs`, … — the whitelist grows per phase);
5. anything else ⇒ subset error (or `verify+` fallback).

### Integer semantics: bitvectors matching the C output

Yo compiles to C11 with `-fwrapv` (signed wrap defined as two's
complement — `src/main.yo:1892`). The verifier models integers as **exact
-width bitvectors**: `i32` → `(_ BitVec 32)`, with
`bvsdiv`/`bvudiv`/`bvurem` for division per signedness, `bvshl`/`bvlshr`
for shifts, sign/zero extension for widening casts `i32(x)`, truncation
for narrowing. The model is *exactly* the emitted C semantics — a proof
is a proof about the program that runs. Widths (including `usize`) come
from the active `CompilationTarget` (`src/target.yo`), so a
`wasm32-wasip1` verification uses 32-bit `usize`.

Overflow is **not an obligation by default** (wrapping is defined
semantics, not a bug). Opt-in overflow checking arrives with
`std/spec/numeric.yo` predicates (`NoOverflow(...)`) in V6 — an ordinary
`ensures` predicate, no special machinery.

### Automatic obligations — absence of runtime errors (SPARK's AoRTE)

In `verify`/`verify+` files, the verifier generates obligations **no
contract asked for**, on every verified function:

- every slice/array index `s(i)`: prove `i < s.len()` (and, for
  mutation, `s` is not borrowed-immutably — refined per phase);
- every `/` and `%`: prove the divisor non-zero;
- every shift: prove the shift amount is within the operand width
  (C-level UB otherwise).

This is the single highest-value feature for LLM authorship: bounds and
divide-by-zero bugs — the classic LLM hallucination class — become
compile errors with concrete counter-example inputs, on *unannotated*
code. `yo verify ./file.yo` with zero contracts written still catches
them.

### Loops, mutation, `old`, and `decreases`

**`while` encoding (V4).** Standard havoc-invariant rule over the loop's
assigned locals (computed by a new assigned-variable scan of the body —
the same walk style as the flowability analysis):

1. Prove `invariant` holds on entry (under the pre-path-condition).
2. Assume `invariant && cond`; havoc assigned vars; execute the body
   symbolically; prove `invariant` re-established.
3. Exit path: `invariant && !(cond)` (plus break-path disjuncts, below).

`break` exits mid-iteration where the invariant is not yet re-established,
so the exit condition is the disjunction
`(invariant && !(cond)) || Φ_break` where `Φ_break` collects each break
site's path condition. `continue` jumps to the head, so the invariant
must hold **at each `continue` site** (an extra obligation at the
statement, not just at the back-edge).

**`inout(name) : T` parameters and `old(...)` (V5).** `inout` params get
a two-state encoding: an entry snapshot variable (exactly today's
`__yo_contract_old_K` binding, but symbolic) and a mutable current
variable. `old(e)` reads the snapshot state. Locals mutate in single
assignment style (SSA renaming); struct fields copy by value (Yo structs
are value types), so no heap model is needed for them. `object` types
stay outside the subset (their reference semantics need a heap model —
deferred with the type-invariant work).

**`decreases(...)` (V4).** Loop variant: the measure must be
non-negative and strictly decrease every iteration. Recursive functions:
each `recur(...)` site proves the measure of the actuals is strictly
smaller than the formals'. Integer measures use `BV` ordering;
lexicographic tuples compare component-wise.

### `comptime` functions need no VCs

The existing rule carries over unchanged: a comptime function's contracts
lower to `comptime_assert(...)` and the CTFE engine fully evaluates them
at specialization time — already a compile error, no solver involved. The
verifier only sees functions with at least one runtime parameter. The
comptime/runtime boundary inside contracts is exactly the boundary that
already separates `comptime_assert` from `assert`.

### Ghost erasure

In verify modes, `ghost(...)` bindings and `ghost_fn(...)` definitions
are consumed by the verifier and **erased before codegen** (V5; see
ledger). In `runtime`-mode files, `ghost`/`ghost_fn` remain accepted
no-op markers (today's behavior) so specification text never breaks
compilation of unverified code. A non-ghost expression referencing a
ghost binding is a compile error ("ghost value escapes specification
context").

## Architecture

```
Yo source
   ↓
Lexer / Parser                        (unchanged — contracts are builtin calls)
   ↓
Evaluator                             (unchanged core: types, CTFE, contracts
   ↓                                   extracted to side tables; mode dispatch
                                       suppresses the assert splice in `verify`)
Function bodies + ExprInfo + contract side tables
   ↓
Verifier pass  (new: src/verifier/)   per function, fresh state
   ├── terms.yo   — in-memory VC term IR (SSA-ish, typed)
   ├── vc.yo      — symbolic execution of the body → obligation set
   ├── encode.yo  — terms → SMT-LIB 2 text
   ├── z3.yo      — solver process harness (spawn, query, verdict)
   ├── builtin_axioms.yo — whitelisted pure builtins as SMT axioms
   ├── report.yo  — verdicts → diagnostics, counter-example rendering
   └── driver.yo  — scheduling, budgets, caching, mode wiring
   ↓
{ Proved | Refuted(counter-example) | Unproven(budget) | SubsetError }
   ↓
Codegen                               (emits runtime asserts only for
   ↓                                   `runtime` mode and `verify+` fallbacks)
C compiler
```

### Why a separate pass, not an evaluator extension

The 2026-05 audit's central cost finding (§B1: "path-condition tracking is
a fundamentally new evaluator capability — 4–6 person-months alone") was
correct *for the architecture it evaluated*: teaching the shared
evaluator to accumulate symbolic constraints while it type-checks. This
plan chooses the Dafny/Boogie shape instead: verification is a **separate
consumer** of the evaluator's *outputs* — the specialized function body
AST, `ExprInfo` (types, per-node annotations), and the contract side
tables. The evaluator stays a concrete interpreter; the verifier is its
own symbolic executor with its own state. Consequences:

- No new evaluator modes, no risk to the self-hosting bootstrap path.
- Path conditions, SSA renaming, and havoc logic live in `src/verifier/vc.yo`
  where they can be unit-tested in isolation (`tests/internal/verifier.test.yo`)
  without compiling a whole module through the evaluator first.
- The verifier's input is *post-specialization* (generics already
  monomorphized where applicable), so it never reimplements trait
  dispatch — except where V6 deliberately verifies generic bodies
  abstractly.
- The evaluator's `clone_expr_fresh_ids` discipline (fresh node ids per
  spliced predicate) already guarantees the side-table predicates can be
  re-walked safely.

The verifier pass runs **after module evaluation and before codegen**,
inside `yo check`, `yo compile`, and `yo test` when any file in the
import closure carries `Pragma.Verify`/`Pragma.VerifyOrAssert` (or the
`--verify-mode` flag says so), and as the whole job of `yo verify`.

### The assert-splice interaction (mode dispatch)

Today `wrap_function_body_with_contracts` splices asserts at
function-definition time. The verifier changes the dispatch:

- `runtime` / `ignore` — unchanged (splice / erase), regardless of solver.
- `verify` — **suppress the `ensures` asserts**; the verifier consumes the
  predicates from the side tables instead. Predicates still get one
  diagnostic evaluation pass (types checked, `old(...)` validated) so
  malformed predicates error cleanly even though no assert is emitted.
  **Amended 2026-09-28:** the `requires` entry asserts are KEPT, as in
  `verify+`. A requires is proved at call sites, and a caller the verifier
  never walks (outside the subset, a library export's foreign caller, an
  indirect call) proves nothing, so suppressing its assert left it unchecked
  (issues/fixed/verify-mode-requires-is-unchecked-when-the-caller-is-outside-the-subset.md).
- `verify+` — splice first (today's lowering), then, after the verifier
  reports, **strip the asserts whose predicates were Proved** (a
  post-evaluation body rewrite keyed by the spliced node ids, before
  codegen). Refuted predicates never survive to codegen (they are compile
  errors); budget-exhausted ones keep their asserts. Net effect: proofs
  cost zero runtime, fallbacks keep today's safety.

The `verify+` strip pass must follow `ExprInfo.lowered_to` for any
spliced predicate inside macro-derived code — the same discipline the
dup/drop optimizer already documents.

## SMT encoding reference

One reference table per concept; the encoder (`src/verifier/encode.yo`)
implements exactly this.

### Sorts

| Yo type | SMT-LIB 2 |
| --- | --- |
| `bool` | `Bool` |
| `i8`/`u8` … `i64`/`u64`, `usize` | `(_ BitVec 8\|16\|32\|64)` (usize width per target) |
| tuples, `struct(...)` | `declare-datatypes` constructor with selectors |
| `enum(...)` | `declare-datatypes` one constructor per variant |
| `Option(T)` / `Result(T, E)` | datatypes (`.Some`/`.None`, `.Ok`/`.Err`) |
| `Slice(T)` / `Array(T, N)` | pair: `(Array (_ BitVec 64) Elem)` + `len : (_ BitVec 64)` |
| `str` / `String` (V5) | `Seq (_ BitVec 8)` (byte sequences; content reasoning V5+) |
| `Refine(T, p)` (V6) | erased — the sort of `T`; `p` becomes an obligation |
| `object(...)` | out of subset |

Logic header: `(set-logic ALL)` (BV + arrays + datatypes + sequences
exceeds any single `QF_*` combination; `ALL` is what Dafny/Boogie-style
tools emit).

### Operators

| Yo | SMT-LIB |
| --- | --- |
| `+ - *` | `bvadd bvsub bvmul` (exact-width) |
| `/` `%` | `bvsdiv`/`bvudiv`, `bvsrem`/`bvurem` **+ non-zero obligation** |
| `<< >>` | `bvshl`/`bvlshr` (logical; arithmetic right-shift `>>` on signed types maps to `bvashr`) **+ width obligation** |
| `~ & \| ^` | `bvnot bvand bvor bvxor` |
| `== != < <= > >=` | `=`, `distinct`, `bvult/bvule/…` per signedness (`bvslt` signed) |
| `&& \|\| !` | `and or not` (short-circuit preserved via path-condition structure) |
| widening cast `i64(x)` | sign/zero extension (`(_ sign_extend 32)` / `(_ zero_extend …)`) |
| narrowing cast `i32(x)` | `(_ extract 31 0)` |
| `forall` / `exists` | quantifiers with auto E-matching triggers (V5) |
| `==>` | `=>` |

### Statements → symbolic execution

- `name := expr` — SSA bind: fresh term variable, path condition
  unchanged.
- `cond(c1 => e1, c2 => e2, …)` / `match(x, .Pat => e, …)` — branch:
  execute each arm under `Φ ∧ ci`, join states. An arm that diverges
  (`panic`) or leaves the loop does not join: after the branch the path
  assumes it was not taken. A fact an arm's walk learned (a callee's
  `ensures`, a proved `assert`) stays on the path as `taken ⇒ fact`.
- `while` — the havoc-invariant rule above.
- `assert(P)` — obligation: prove `Φ ⇒ P`, then assume it (`Φ := Φ ∧ P`):
  a failed assert does not continue, so P holds on the path after it
  (Dafny, SPARK and Why3 do the same). The trade-off: after a refuted
  assert, later counter-examples assume it, so they are no longer
  independent of it (`THEOREM_PROVING_DIRECTION.md` open question 2).
- `panic(...)` — diverging path: nothing after it is walked and it owes no
  `ensures`; in value position the dead arm is left out of the `ite`, so
  the term stays well-sorted. This is the partial-correctness minimum.
  SPARK goes further: a raise point must be proved unreachable (SPARK UG
  §5.2.7). Whether Yo adds that `panic-unreachable` obligation is an open
  question (`ADA_SPARK_LESSONS.md` item 1).
- assignment `x = e` / `inout` writes — SSA rename + two-state `old`
  bookkeeping (V5).
- call — per the purity rules table above (prove requires / assume
  ensures / constant-fold / axiom / subset-error).

### Verdicts

| Verdict | `verify` | `verify+` |
| --- | --- | --- |
| **Proved** (unsat) | nothing (no assert emitted) | erase the assert |
| **Refuted** (sat + model) | **compile error** + counter-example | **compile error** + counter-example |
| **Unproven** (rlimit exhausted / `unknown`) | compile error "could not prove" | keep the runtime assert, emit a warning |
| **SolverError** (crash/missing) | compile error with fix hint | keep the runtime assert, emit a warning |

## Solver harness: Z3, pinned, deterministic

### Acquisition

- **One pinned Z3 version** (started 4.13.3; bumped to Z3 5.1.0 on
  2026-09-08 — the current stable; asset stems glibc-2.39/osx-13.3), recorded in a manifest
  constant in `src/verifier/z3.yo`. Bundled *once* per machine into
  `~/.cache/yo/solvers/z3-<version>-<target-triple>/` following the
  version-cache model (`src/version_cache.yo`, releases fetched from
  GitHub Releases). Target triples reuse `src/target.yo` vocabulary.
- `YO_Z3_PATH` env var overrides discovery (CI, offline, or a locally
  built solver). `yo verify --solver-path <path>` is the CLI form.
- Missing solver: `verify` mode ⇒ hard error with the fetch command;
  `verify+` ⇒ deterministic fallback to runtime asserts + warning (a
  missing solver never fails a `verify+` build).

### Determinism (hard requirement, not nice-to-have)

Same source + same compiler version + same pinned Z3 ⇒ **byte-identical
verdicts**, on every run and every machine:

- **`rlimit` budget, not wall-clock.** Every query runs with
  `(set-option :rlimit N)` (default 5,000,000 ≈ a few seconds of BV
  work). Z3's rlimit is deterministic resource accounting; the same
  query consumes the same budget everywhere. A wall-clock
  `(set-option :timeout …)` exists only as a crash guard and, if it ever
  fires *before* the rlimit, the verdict is `Unproven` with a
  "budget-exhausted" message — never a different logical outcome.
- Fixed `(set-option :random-seed 0)`; no time-derived seeds anywhere.
- **One fresh Z3 process per function.** Incremental `push`/`pop`
  within a function shares assumptions; nothing crosses function
  boundaries, so no solver-state flakiness bleeds between files.
- Solver version bumps are deliberate release-note events (like seed
  releases), never a side effect.
- The verification cache (below) keys on the solver pin, so a bump
  invalidates honestly.

### The query protocol

Each obligation is asserted with a name (`(! term :named vc12)`) with
`:produce-unsat-cores true`:

- `unsat` ⇒ Proved; `(get-unsat-core)` identifies *which clauses*
  participated, powering "smallest violated clause" diagnostics.
- `sat` ⇒ Refuted; `(get-model)` / `(get-value …)` over the query's
  input variables yields the counter-example, mapped back through name
  mangling to source variables.
- `unknown` ⇒ Unproven.

### Name mangling

Source identifiers are encoded as `__yo_v<fn>_<name>` (function-unique
prefix + sanitized source name) so counter-examples render as the user's
own names. Mangled names are stable across runs (deterministic walk
order) — required for the cache and for readable golden tests of emitted
SMT-LIB.

### Caching

`~/.cache/yo/verify-cache/<key>.json`, key = hash of (function source
text, contract predicates, callee contract set, solver pin, mode,
options). Stores the verdict + counter-example. `yo verify` and
`verify+` builds consult it before spawning anything; any input change
invalidates. Cache hits are reported (`cached: proved`) so CI logs stay
honest. No cross-machine sharing, no partial keys.

## Diagnostics & counter-examples

Verifier output is ordinary compiler diagnostics — same format, same
severity channel, same LSP plumbing as typechecker errors. Required
shape, per finding:

```
error: could not prove: requires((i < arr.len()))
  --> src/foo.yo:42:9
   |
42 |     arr(i)
   |        ^
   = path: arr.len() == 0 (from `requires((arr.len() >= usize(1)))` being unprovable)
   = counter-example: i = 0, arr.len() = 0
   = hint: add `requires((arr.len() > usize(0)))` or guard the call with a length check
```

Requirements (carried from the 2026-05 draft's LLM section, now normative):

- **Counter-examples as Yo literals** the author can paste into a test.
- **Per-clause attribution** via unsat cores: the *smallest* violated
  clause, not a conjunction dump (the single-call multi-predicate shape
  preserves per-argument spans for exactly this).
- **Suggested edits where derivable** — the missing-`requires` hint is
  mechanical; the "label your return" hint appears on unbound names in
  `ensures` with unlabeled returns.
- **Structured output**: `--format json` emits verdicts as JSON
  (`{function, clause, verdict, counterexample, hint}`) for agentic
  loops; same content as the text diagnostics.

### Vacuity checking (planned)

A contract that is vacuously true reads like a guarantee and provides
none. The verifier plans deterministic probes that reuse the obligation
machinery and never change a proof verdict:

- **Hypothesis consistency** (one query per verified function, per
  generic instantiation): assert the function's **entry premise set** —
  the `Φ` every obligation of the function carries at entry: `requires`,
  parameter refinements, the callee facts the verifier injects, the
  pre-state frame — and discharge the obligation `false` under it. Unsat
  ⇒ the premises are contradictory; every obligation of the function is
  then vacuously provable, and the function is dead by contract (no
  legal caller exists). Typical cause: a single `requires` stronger than
  any input, or two clauses that contradict. The set is the full one the
  obligations use, not the `requires` list: a refinement on a parameter
  type or an injected fact contradicts a `requires` just as silently.
  Per function, never per path: a contradictory path condition is
  unreachable code, a different diagnostic. A *called* function with
  contradictory `requires` already surfaces as refuted caller
  obligations; the probe catches the uncalled case and explains it at
  the definition.
- **Conclusion probes** (two per `ensures`/`assert` clause): the clause
  with every premise dropped (unsat ⇒ a tautology, bounds nothing), and
  the clause with the body's symbolic state dropped but the entry
  premises kept (unsat ⇒ the clause follows from `requires` alone, so
  the code never mattered: `requires(x >= 0)` … `ensures(r >= 0)` where
  the body never constrains `r`). The second is the model-checking
  analogue and the one an agent loop produces. Screening probes, not
  minimality proofs.

Severity differs. A hypothesis-vacuous function is an **error under
`--strict`**, the fourth failing class beside `assumed` /
`outside-subset` / `unproven`: it is never intentional, every proof in it
is void, and a function dead by contract must not pass a gate whose
sentence is "every stated contract holds". Outside `--strict` it is a
warning. A vacuous conclusion is a **warning** everywhere — the proof is
sound — with a hint that says to delete the clause (an author optimizing
a count has no reason to keep it). Both feed the self-verification
sweep's ratchet ([`../backlog/SELF_VERIFICATION.md`](SELF_VERIFICATION.md),
"The vacuity gate"), where per-module vacuity counts may only fall — the
discipline that keeps "functions verified" an honest number while
contracts are being written by an agent loop. Diagnostics carry a
targeted hint (name the contradictory pair from the unsat core, or "this
clause holds without the body — it documents rather than guarantees").

The JSON report keeps the existing per-function `vacuous : bool` (zero
obligations discharged, which the sweep already reads) and adds
`vacuity : { hypotheses : bool, conclusions : [clause ids] }` beside it;
the summary adds `vacuous_hypotheses` and `vacuous_conclusions` counts.
Lineage: vacuity detection is standard practice in model checking (Beer
et al., FOOLS 2001; Kupferman & Vardi, STTT 2003); here it applies to
contract hypotheses and conclusions instead of temporal formulas.

Cost: one query per verified function plus two per `ensures`/`assert`
clause in `verify`/`verify+`/`paranoid` modes, cacheable like all
verdicts; the probes are quantifier-shaped like their source clauses, so
rlimit behavior matches.

## CLI & pipeline integration

- **`yo verify --blame <prev-report.json>`** (planned; needs the stable
  obligation ids of `K_FRAMEWORK_ENGINEERING_LESSONS.md` L1): for every
  obligation whose verdict is worse than in the previous report, say
  whether its own query changed, else which callee contracts in its cone
  changed, else "solver/rlimit drift — same query, same pin". The M4
  agent loop's first question after a red run is "did I break it or did
  the solver", and the sweep's `outcomes.tsv` cannot answer it.
- **`yo verify [path]`** — new subcommand: evaluate + verify, no
  codegen. Flags: `--verify-mode`, `--solver-path`, `--rlimit`,
  `--format {text,json}`, `--explain <fn>` (show the VC set and each
  verdict for one function), `--no-cache`.
- **`yo check` / `yo compile` / `yo test`** — run the verifier pass when
  any file in the import closure is `verify`/`verify+` (or the flag is
  given). The pass reuses the already-evaluated module state; no double
  evaluation.
- **`build.yo` step option** — `yo build -Dverify=true` flips the
  project's mode for one build (CI matrices).
- **CI** — a dedicated `verify` job: installs the pinned Z3, runs
  `yo verify ./std/spec ./tests/spec/fixtures`, publishes the JSON
  report as an artifact. Required check once V3 lands.

## Implementation plan — phases V1–V7

Phase 0 (the contract surface, runtime-checked) is **landed** and
described in [Current state](#current-state--audited-2026-09-04). Each
phase below is independently shippable, gated on its exit criteria, and
ordered by dependency. Estimates assume one focused contributor.

### Phase V1 — Named-return contract binding (removes magic `result`)

> **Status: LANDED 2026-09-07.** The return label rides the contract
> side-table lifecycle (`g_func_return_label` in
> `src/evaluator/types/function.yo`, re-keyed by
> `copy_func_contract_exprs`); `wrap_function_body_with_contracts` binds the
> label (unlabeled non-unit returns thread `__yo_contract_result`); the
> label-the-return hint fires through the `g_unlabeled_ensures_atom_ids`
> registry in `src/evaluator/context.yo` at the identifier-resolution
> not-found site; `-> (name : unit)` label references in `ensures(...)` are
> rejected at signature evaluation. In-repo migration turned out to be
> 8 files (not just `tests/spec/`): `tests/comptime.test.yo`, two
> `tests/cli-cases/contracts-runtime-*` fixtures (goldens re-recorded —
> the `contracts-runtime-ensures` stdout golden was ALREADY stale on
> develop: the `(at file://…)` panic-location suffix disappeared with the
> 0.2.27 seed + current std), `tests/codegen-bootstrap/
> contracts_no_assert_import.yo` (emitted C byte-identical after the
> migration — golden unchanged), plus the planned tests/spec sites and the
> cheatsheet.

**Scope:** thread the already-parsed `return_label`
(`src/evaluator/types/function.yo:3810-3945`) into the contract surface.

Tasks:

1. Store the return label alongside the contract predicates: extend the
   side-table registration (`register_func_requires_exprs` /
   `register_func_ensures_exprs` and their `copy_*` re-keying) with a
   `g_func_return_label : HashMap(String, String)` — same keys, same
   lifecycle.
2. `wrap_function_body_with_contracts`
   (`src/evaluator/builtins/contracts.yo`): bind **the label** instead
   of `_RESULT_IDENTIFIER`; unlabeled non-unit returns bind the internal
   name `__yo_contract_result`; unit returns keep the no-binding case.
3. The unbound-identifier hint: when an `ensures` predicate fails
   resolution with an unlabeled non-unit return, append the
   "label the return" note to the ordinary not-found error.
4. Reject `-> (name : unit)` label references inside `ensures(...)` with
   the unit-specific message.
5. Migrate in-repo users: the 10 `ensures(result ...)` sites in
   `tests/spec/*.test.yo`, the cheatsheet example
   (`.github/skills/yo-syntax/syntax-cheatsheet.md` "Design-by-contract
   clauses"), and any `src/`/`std/` hits (grep
   `ensures(result` — expected zero outside tests).
6. Tests: extend `tests/spec/contracts_phase0.test.yo` — labeled return
   binding, arbitrary label names, unlabeled + param-only `ensures`,
   unit-return rejection, tuple-return projection through the label.

**Exit criteria:** `ensures(pred)` resolves the return value **only**
through the label; no magic identifier remains anywhere in `src/`;
all `tests/spec/` green; cheatsheet updated.

**Estimate:** ~1 week.

### Phase V2 — Solver harness & verifier skeleton

> **Status: LANDED 2026-09-07.** `src/verifier/{terms,encode,z3,driver}.yo`
> + the `yo verify` subcommand + `tests/internal/verifier.test.yo`
> (17 tests: encode goldens, mangling, sexpr scanning, verdict mapping,
> cache-key stability, and two YO_TEST_Z3=1-gated real-solver tests) + the
> `verify` CI job in test.yml (installs the pinned Z3, Z3-pin consistency
> guard, JSON report artifact; NOT a required check until V3).
> Validated end-to-end locally: `yo verify` proves `1+1==2`, refutes
> `1+1==3` with counter-example `x = #x00000002`, harness OK; cache
> roundtrip verified.
>
> **Deviations from the plan (recorded):**
> 1. The harness is **synchronous** (the `module_manager.yo`
>    comptime-file-IO idiom: libc open/read/fopen + `system(3)` for the
>    solver spawn; script and redirected output travel as FILE paths).
>    The async route hit a cluster of pre-existing capture-mode
>    state-machine bugs — invalid C struct casts, `.io` member-projection
>    loss in cond-branch arms, an ASan-confirmed use-after-free on resume
>    — filed as
>    `issues/fixed/async-closure-value-struct-param-emits-invalid-c-cast.md`.
>    The ONE async path left is the one-time download install
>    (`_install_z3`), in `version_cache.yo`'s proven shape.
> 2. **One z3 process per query** (stronger isolation than push/pop per
>    function) — spawn cost is ms-scale.
> 3. z3's nonzero exit on unavailable post-check-sat evidence
>    (get-value on unsat / get-unsat-core on sat) is tolerated when a
>    verdict was parsed; `system(3)`'s wait status is decoded.
> 4. Surfaced and filed on the way:
>    `issues/fixed/plain-recursive-enum-segfaults-the-evaluator.md` (a plain
>    `enum` recursing into itself SIGSEGVs the size walk instead of
>    erroring — the V2 IR uses `ref(enum)` per the `AstExpr` precedent).
>
> **Merged 2026-09-08** as develop `a4627574f` (PR #484, all 27 checks
> green). The pin was bumped 4.13.3 → **5.1.0** (the current stable;
> asset stems moved to glibc-2.39/osx-13.3) and the harness gained a
> portable `_z3_ensure_dir_sync` (system(3)-based — libc `mkdir` is
> 2-arg POSIX vs 1-arg Windows CRT and broke the Windows cross-emit).

**Scope:** everything needed to talk to Z3, before any real VC.

Tasks:

1. `src/verifier/z3.yo`: pinned-version manifest; discovery
   (`YO_Z3_PATH` → `~/.cache/yo/solvers/…`); download/install into the
   cache following the `src/version_cache.yo` release-fetch pattern;
   `Z3Runner` wrapping `std/process/Command`
   (`std/process/command.yo` — piped stdio already supports this) with
   spawn/query/verdict parsing (`sat` / `unsat` / `unknown`, model and
   unsat-core extraction).
2. Determinism options wired: `rlimit`, `random-seed 0`, timeout
   backstop; one process per function with `push`/`pop` batches.
3. `src/verifier/terms.yo`: the in-memory VC term representation (sorts,
   terms, quantifiers, named assertions) — pure data, no I/O, fully
   unit-testable.
4. `src/verifier/encode.yo`: terms → SMT-LIB 2 text. Golden-string unit
   tests (emitted text is deterministic, so exact-match goldens work).
5. `src/verifier/driver.yo`: per-function scheduling, budget
   application, verdict aggregation, cache read/write.
6. `yo verify` subcommand in `src/main.yo` (dispatch skeleton; verifies
   nothing real yet, runs the harness self-test: encode `1+1==2` →
   unsat, `1+1==3` → sat + model).
7. Tests: `tests/internal/verifier.test.yo` — runner mocked (canned
   sat/unsat) for hermetic unit tests; real-solver tests behind
   `YO_TEST_Z3=1` env guard. CI job installs the pinned Z3.

**Exit criteria:** `yo verify` runs on any project, exercises Z3
end-to-end (self-test obligations), reports harness health, caches
results; no language behavior changed yet.

**Estimate:** ~2–3 weeks.

### Phase V3 — Straight-line verification + auto-obligations (the Dafny core)

> **Status: IN FLIGHT 2026-09-08→09** (branch `feat/fv3-straight-line-vc`;
> core + wiring MERGED as develop `48df44429` (#497) and task 6 MERGED as
> `175a53991` (#512)). LANDED so far — the wiring: mode dispatch in
> `wrap_function_body_with_contracts` (splice suppressed for verify-mode
> TARGET files only — non-targets keep their runtime asserts, so an
> un-verified contract never silently loses its check), the `VerifyTask`
> registry (`evaluator/builtins/contracts.yo`) + registration at the
> function-type def site, `resolve_verify_mode` (pragma source of truth;
> `--verify-mode` override otherwise), the Phase-0 "not implemented"
> pragma warning removed, `verify_registered_functions` in the driver
> (drain → symbolic execution → obligations through the V2 pipeline;
> counter-examples unmangled to source names at report time), the full
> `yo verify` flow (evaluate targets with the override armed, per-function
> text/JSON reports, `--explain`, non-zero exit on any non-ok report;
> the subcommand's default mode is `verify`), the vc.yo fixes (recursion
> gate, callee return-label binding + param save/restore, `=`/`(x : T) =`
> rebinding, precise while/for/match subset errors, `old` as identity —
> sound in V3 because the subset has no mutation, path-condition vars
> declared in every query), and the test set (the straight-line battery
> `tests/spec/verify_straight_line.test.yo`, four negative fixtures under
> `tests/spec/fixtures/negative/`, the in-process harness
> `tests/internal/verifier_negative.test.yo` — subset assertions run
> solver-free, refutations gated YO_TEST_Z3=1 — and the CI verify job
> runs both the harness and the battery end-to-end). Task 6 (`verify+` stripping) LANDED in #512: VerifyTask carries the
> FuncVal; `strip_proved_ensures_asserts` rewrites the wrapped body in
> place (proved `ensures failed` asserts dropped; `requires failed`
> guards stay — their obligations live at call sites); the check/compile
> integration arms entry files and verifies after evaluation
> (REFUTED always fails; unproven fails in `verify`, warns in `verify+`;
> a MISSING solver is a hard failure — verify-mode codegen carries no
> runtime asserts). DEVIATION recorded: the TEST runner's batch compiles
> pass `--no-verify` (CI caught the flaw — a verify-pragma fixture on a
> Z3-less leg became unsound and unrunnable): `yo test` is a runtime
> harness, the static gate lives in check/compile/verify.
> tests/internal/verifier_strip.test.yo covers the mechanism (solver-free)
> and the full verify+ pipeline (YO_TEST_Z3=1). The last V3 row —
> match/datatype encoding — LANDED via #535 (develop af84f69b5,
> 2026-09-10; the PR chain #528→#533→#534 fell to GitHub's Actions
> run-creation stall before it):
> value enums as SMT datatypes (mangled ctor/accessor spellings,
> declare-datatypes rendered per SMT-LIB 2.6), match lowered to nested
> ite over is-testers with accessor projections, constructions as Ctor
> terms; locally proven end-to-end against z3 5.1.0 (the fixture's
> obligation is unsat). Surfaced AND fixed along the way: the
> match-binding shadowing codegen UB (#527, develop 1d4023b0d — a
> `.Arm(x)` binding named like the scrutinee emitted a self-referential
> C initializer per C11 6.2.1p4). With #533, V3 is COMPLETE.

**Scope:** the flagship loop closes. Pure, loop-free functions verify;
callers discharge callee `requires`; AoRTE obligations fire on
unannotated code.

Tasks:

1. Mode dispatch in `wrap_function_body_with_contracts` (suppress splice
   in `verify`; V3 initially keeps the splice in `verify+` and does not
   yet strip proved asserts — stripping lands with task 6 below).
2. `src/verifier/vc.yo`: symbolic execution over the specialized body —
   bindings, arithmetic, `cond`/`match` path conditions, field access,
   enum construction/projection; callee-side (assume requires → prove
   ensures) and caller-side (prove requires → assume ensures)
   obligations; `assert` sites; diverging `panic` paths; recursion ⇒
   explicit "requires decreases(...) — Phase V4" subset error.
3. Encoding per the [SMT reference](#smt-encoding-reference): bitvectors
   (widths from `CompilationTarget`), datatypes, slice/array as
   array+len pairs; casts; the pure-builtin axiom whitelist (`min`,
   `max`, `abs`).
4. AoRTE obligations: index bounds, div/mod non-zero, shift width —
   always on in `verify`/`verify+`.
5. Diagnostics: counter-example rendering through name mangling;
   unsat-core clause attribution; the JSON format.
6. `verify+` stripping pass: remove asserts for Proved predicates
   (body rewrite keyed by spliced node ids; follows
   `ExprInfo.lowered_to`).
7. Purity/substrate gating: the subset table's V3 row enforced with
   precise "outside the verifiable subset" errors.
8. Tests: `tests/spec/verify_straight_line.test.yo` (positive proofs),
   `tests/spec/fixtures/negative/*.yo` + `tests/internal/verifier_negative.test.yo`
   (expected-failure harness invoking `yo check` as a subprocess and
   asserting the diagnostic text, mirroring the cli-diff scoring shape).
   Every negative fixture pairs with a deliberately-bugged twin that
   must Refute with the right counter-example.

**Exit criteria:** with Z3 installed, `yo verify` on a `verify`-mode file
proves `abs`/`min`/`max`/`clamp`-style functions' `ensures`, rejects a
deliberately wrong post-condition at **compile time** with a concrete
counter-example, and proves bounds/div-by-zero on an unannotated
function. `verify+` erases proved asserts (verified by inspecting
`--emit-c` output in a test).

**Estimate:** ~5–7 weeks.

### Phase V4 — Loops, invariants, termination

> **Status: LANDED via #538 (develop d0c5fe165, 2026-09-11 — branch
> `feat/fv4-loops`, all 26 checks green; the branch also carried the
> develop merge through the v0.2.30 release and #535's V3 landing).**
> **CORE (2026-09-10):** the havoc-invariant
> rule (task 1's assigned-variable scan with the macro_expansion
> discipline; task 2's entry/iterate/exit obligations) and `decreases`
> BOTH forms (task 3: zone-5 signature clause with registration +
> arity checks, and the loop statement position). Locally proven on
> four fixtures: sum_to 7/7 unsat, count_down (loop measure) 5/5,
> sum_down (recursion measure) 8/8, and the wrong-invariant twin
> REFUTES at iterate. Surfaced and fixed along the way: cond arms
> walked without their path guards (obligations inside arms were
> reachable unconditionally); a naive pop-count unwind ate callee
> ensures-assumptions pushed during the arm walk (selective
> `_unwind_path_guards`); a callee ensures outside the subset
> silently dropped its assumption (now a loud subset error).
> V4.1 (2026-09-10): the cond-arm phi-merge (each
> arm walks from the SAME pre-cond state; every assigned name's
> post-cond binding is the ite-fold over the arm guards — the
> binary-search index skeleton `bsearch_step` proves 7/7 obligations
> through it), `continue` as the loop body's final statement (it jumps
> to the head, where the invariant is assumed — the iterate obligation
> discharges it; the parser's trailing `()` appendix is tolerated), and
> the non-decreasing-measure negative twin (REFUTES at
> loop-variant-decreases). **V4.2 (2026-09-10):**
> `break` as the exit-path disjunction (each break site snapshots its
> full path condition + bindings; the exit state is that snapshot
> disjoined with a FRESH-havoc cond-exit generation — fresh bools
> select per assigned name — so the exit is never pinned to the body's
> output), `continue` at ANY statement (the invariant and measure step
> are proven at the site; dead arms are excluded from the phi-fold with
> their guards negated on the fall-through path), `runtime(e)` as the
> identity marker (`while(runtime(true), ...)` + break is the
> "loop until done" idiom; `break_sum` proves 8/8, `skip_then` proves,
> the zero-iteration pin twin `pin_exit` REFUTES). RECLASSIFIED: `for`
> stays outside the subset — its expansion drives an uncontracted
> iterator trait call over collection state, which needs the V6
> collection/iterator model; the precise subset error and the
> while+runtime(true) workaround are documented. SURFACED AND FIXED:
> the V4 exit kept POST-BODY bindings, pinning zero-iteration exits to
> the body's output — a false PROOF (`ensures(result == 5)` after
> `while(y < 0, { invariant(y >= 0); y = 5; })` "proved" though x = 100
> never enters the loop) —
> issues/fixed/verifier-loop-exit-pins-post-body-bindings.md; the exit now
> re-havocs under a second generation and assumes Inv ∧ ¬Cond over the
> fresh constants (all V4/V4.1 fixtures still prove).

**Scope:** `while` verification, `decreases(...)`, recursion, `break`/
`continue` semantics.

Tasks:

1. Assigned-variable scan for loop havoc (body walk; document the
   `macro_expansion` discipline).
2. The havoc-invariant rule; entry/iterate/exit obligations; break-path
   disjunction; `continue`-site obligations.
3. `decreases(...)` builtin: signature clause (zone 5) + loop statement
   position (immediately after `invariant(...)`); zone-order enforcement
   extended; arity/type checks (integer or tuple of integers).
4. Recursion: `recur` sites get contract assume/prove + measure
   decrease obligations; unannotated recursion stays partial-correctness.
5. Tests: verified `sum_to` (the doc example above), in-place
   `binary_search` (loop invariant), `factorial` (decreases), negative
   twins (wrong invariant ⇒ Refuted with iteration counter-example;
   non-decreasing measure ⇒ Refuted).

**Exit criteria:** a loop-based in-place insertion sort's *loop*
obligations (bounds only; the permutation property needs V5) verify;
a broken invariant is a compile error naming the failing iteration.

**Estimate:** ~4–6 weeks.

### Phase V5 — Ghost code, quantifiers, two-state reasoning

> **Status: FIRST ROW LANDED via #557 (develop c801e54ec, 2026-09-11,
> task 4's `old` half + the honest-diagnostics ground):** `old(e)` now walks e
> against the FUNCTION-ENTRY snapshot (task 4) — the V3 identity was a
> false PROOF once V4 legalized `=` on locals (`y := x; y = (y + 1);
> assert(y == old(y))` "proved"; confirmed end-to-end against z3), and
> `old(name)` of a body-local is a loud subset gate (no entry value —
> the Dafny rule). Along the way the "untyped expression @ begin(...)"
> hollow-body report was root-caused (issues/fixed/
> verifier-param-reassignment-untyped-walk.md, rewritten): a
> verify-target body whose def-time trial throws (E0902 param
> reassignment — illegal Yo; E0401 unimported `assert`) reaches the
> verifier hollow — the pipeline now records and reports the swallowed
> CAUSE. SECOND ROW LANDED via #564 (develop 43d95eefa, 2026-09-12 —
> all 26 checks green, after three develop merges rode along; tasks
> 1 + 4's inout half): the quantifier builtins `forall` /
> `exists` / `==>` (§6) are real (`forall` is the PLAIN word the
> lexer reserved for it since FORALL_TO_GENERIC — the hold-back is
> released; `exists` is a KEYWORD per the second maintainer decision:
> std/fs defines `_exists` + `export(exists : _exists)`, and the
> evaluator delegates bare `exists(...)` calls to the ordinary path
> OUTSIDE ghost context, so every fs importer keeps working) — `==>` is a new THREE-CHAR
> operator (the only one; `_is_three_char_operator` ahead of the greedy
> two-char split; reserved-list + GRAMMAR en+zh updated) and the word
> builtins dispatch through new BF constants; all three are gated by
> the `is_ghost_context` EvalContext flag (set at the contract-marker
> bracket, `ghost_fn` bodies, and `evaluated_for_verify` — a compile
> error anywhere else, and the ghost-gate error reaches the report
> through the #557 def-eval chain). The walk lowers them to
> `VcTerm.Quant` (annotated binders, shadowing saved/restored; the
> collect/rename walkers are binder-aware so bound names stay
> raw-spelled) and `ImpOp`; instantiation relies on z3 MBQI — explicit
> `:pattern` triggers DEFERRED until a benchmark needs them (recorded
> here as the honest scope cut). The INOUT half of task 4 needed NO new
> machinery: `param_types` records the declared T, `=` rebinds the
> current, and #557's entry snapshot already backs `old(v)` — pinned by
> the inout_bump proves / inout_nochange REFUTES twins. SLICE 2 LANDED
> via #613 (develop 80ae3dbd2, 2026-09-12 — all 28 checks green after a
> windows-ARM timing flake reran clean): ghost_fn calls INLINE in the VC walk
> (a spec function's meaning IS its body — params bound to the walked
> actuals, recursion-guarded by an inlining stack;
> `requires(within(x, 0))` now ASSUMES the inlined predicate, pinned by
> the bounded proves / strictly_bounded REFUTES-at-x=0 twins — the refute
> is what proves the inlining is real); `ghost(name := e)` binds a
> spec-only name in EVERY mode (the walk REBINDS it so assert predicates
> read it — in verify targets the assert's predicate evaluates under
> ghost context; ordinary reads get the "ghost value escapes
> specification context" error, which also closes a PRE-EXISTING hole: a
> runtime-mode assert reading a ghost binding used to emit an UNDECLARED
> C identifier — the evaluator resolved the name while codegen erased
> the binding); the binding never reaches codegen. TASK 5 LANDED via
> #636 (develop e54e137d7, 2026-09-13 — all checks green after two
> develop merges rode along: #637/#643 were develop-side breakage, and
> #646's workspace_members field broke manifest.test.yo's fallback
> construction, fixed in the same PR): the ghost collections are REAL
> end to end — Seq(T) over z3's built-in (Seq S) sort (seq_unit/
> seq_append/seq_len/seq_nth; seq.len's Int result converts via
> ((_ int2bv 64)), indices via bv2nat), Multiset(T) as elem→count
> (Array T (_ BitVec 64)) with ((as const ...)) empties (the plain
> (const S v) form is NOT SMT-LIB — z3 rejects it), ms_single/ms_add/
> ms_count, Set(T) as membership (Array T Bool), and str content as
> Seq(u8) (str_bytes folds seq.unit over the literal's CONTENT —
> StrLit.raw carries the surrounding quotes). All are ghost-only
> builtins (same gate as forall/exists) that chain inside ONE predicate
> expression; the evaluator only type-checks them (per-head result
> types: counts i64, contains bool, nth u8, carriers take arg1's type).
> Pinned by prove/refute twins: seq/multiset/set prove,
> spec_multiset_false REFUTES at count 2≠3, str_bytes proves
> length+element. LESSONS: the __dk_len dispatch prefilter gates on the
> CALLEE NAME LENGTH — seq_append is 10 and set_contains 12 (two arms
> were silently DEAD and the callees fell to name resolution); VcSort is
> now a REF enum (SeqS/FunS carry Self payloads — plain enums cannot
> self-reference). **TASK 6 LANDED via #674 (develop d5143f99e,
> 2026-09-14 — all 28 checks green) — the V5 exit criterion
> is MET**: fixed-length `Array(T, N)` in the VC walk (`a(i)` reads as
> `select` with a zero-extended BV64 index, index writes `a(i) = v` as
> SSA `store`-rebinds, `index-in-bounds` AoRTE from the compile-time N —
> suppressed inside quantifier bodies, where the spec's own guards carry
> the bounds); `ms_of(a)` as an UNINTERPRETED function applied through a
> Ctor term, with per-array definition axioms (`count(x) = Σ_k
> ite(a(k)==x, 1, 0)`, deduped by the encoded array term, `:pattern`
> riding the quantifier BODY — z3 5.1.0 rejects pattern-on-`!`); the
> loop COND walked UNDER the invariant at iterate and exit (its own
> index reads used to see an unconstrained havoced index); `&&`/`||`
> short-circuit guards bracketing RHS-walked obligations; a
> deterministic budget ESCALATION in the runner (Unproven at 5M rlimit
> retries once at 20× rlimit / 4× backstop — cheap queries stay cheap;
> the sort's outer iterate needs ~10⁸ rlimit); and the fixture: an
> in-place insertion sort over `Array(i64, 8)` proving `sorted(s)` AND
> `permutation(s, old(s))` through the ghost Multiset (its inner
> shift-loop invariant pins frame [0, j+1] / shifted [j+2, i] / scan /
> outside-window — the multiset is over ALL N positions, so the
> outside-window clause is load-bearing), with a ground wrong-count
> twin refuting instantly. LESSONS: the INLINE store-fold ms_of drowned
> both MBQI and E-matching (100 KB+ chains per obligation; the ms-free
> sort proved all obligations in milliseconds — the axiom/function split
> is what makes the full spec provable); VcOp must not carry String
> payloads (the plain enum's derive(Eq) synthesizes a HOLLOW equals —
> issues/fixed/derived-eq-ref-enum-self-payload-hollow-at-runtime.md; latent
> since task 5's ref-enum VcSort, first runtime caller here);
> `_sorted_strings` unwrapped `ptr()` on empty lists (reached by a
> literal-only ensures); a body-level bug twin was measured and DROPPED
> (its quantified sat-search never terminates at any budget — wrong
> twins over this encoding must be ground). V5 is COMPLETE.

**Scope:** specification-only computation — the vocabulary real
functional correctness specs need.

Tasks:

1. `is_ghost_context` evaluation flag; ghost-context gating for
   `forall`/`exists`/`==>` (new builtins in `src/expr.yo`,
   handlers in `src/evaluator/builtins/contracts.yo`).
2. Quantifier encoding with auto E-matching triggers; trigger-stability
   guidance in diagnostics ("quantifier-heavy predicate could not be
   discharged within budget — try instantiating at a concrete element").
3. `ghost(...)` codegen erasure + ghost-escape errors; `ghost_fn(...)`
   full semantics (callable only from ghost context; erased).
4. Two-state `inout`/`old(...)` symbolic encoding (entry snapshots as
   symbolic pre-state).
5. `std/spec/` collections: `Seq(T)` → SMT `Seq`; `Set(T)` → Array-sort
   membership; `Multiset(T)` → elem→count array; `from_slice`, equality,
   size operations. String content reasoning (`str` → `Seq (_ BitVec 8)`)
   for `NonEmpty`/length predicates.
6. Tests: insertion sort now verifies `sorted(s)` **and**
   `permutation(s, old(s))` via ghost `Multiset`; `ghost` bindings absent
   from `--emit-c` output; quantifier misuse outside ghost context
   rejected.

**Exit criteria:** the Phase-V4 insertion sort gains the full
functional spec (sorted + permutation) and proves it. `std/spec/`
ghost collections are usable in `requires`/`ensures`.

**Estimate:** ~5–6 weeks.

### Phase V6 — Traits, generics, refinements, std/spec maturation

**Scope:** contracts across abstraction boundaries; refinement types
become real; the stdlib starts carrying executable specifications.

> **Status: TASK 1 MERGED via #685 (develop 451b75a7fb9e43e7dad02ea714f0d09d12d67144, 2026-09-14 — all 28 checks green).** The durable
> trait-method contract tables live in
> `src/evaluator/values/type_trait_methods.yo`
> (`register_trait_method_contracts`, keyed `${trait_id}::${label}`,
> written from `_evaluate_trait_field` phase 4 — key on `TraitT`'s SIXTH
> field `id`); the func-contract side tables are reached through
> function-pointer hooks installed by `types/function.yo`'s
> `_func_contract_hooks_init` binding. Two registration paths at
> `_c3_eval_colon_pair` (impl.yo): VARIANCE
> (`register_impl_variance_task`, contracts.yo) — a synthetic
> `impl-variance@module:row:label` verify task whose body is one
> `assert((Rt && …) ==> Ri)` / `assert((Ei && …) ==> Et)` per
> obligation, the trait's requires assumed, the return label as ONE
> EXTRA SYNTHETIC PARAM; and INHERITANCE
> (`register_impl_inheritance_task`) — a clause-less impl method gets the
> trait's clauses planted under its FuncVal id (write-only — the
> evaluator never re-reads that id; dispatch call sites
> `_callee_call_term` do) PLUS a synthetic `impl-inherits@…` task
> proving its BODY against them (the runner binds the return label to
> the walked body value, so the label is NOT a param there). Variance
> skips an inherited pair by AST node-id identity (`_same_expr_ids` —
> both implications would be reflexive). Fixtures:
> `tests/spec/fixtures/valid/trait_variance.yo` (weakened requires +
> strengthened ensures proves), `negative/trait_variance_false.yo`
> (strengthened requires REFUTES at i = 0), `valid/trait_inherit.yo`
> (the proof NEEDS the inherited requires); tests:
> `tests/internal/verifier_trait_variance.test.yo` (3/3, real z3).
>
> Lessons that cost a driver build each (2026-09-14): (1) a BARE
> module-level call statement is evaluator-only — codegen collects only
> `:=` / `(x : T) =` / `x =` inits as module-level initializers, so a
> hook installed by a bare call works under `yo check` and is silently
> DROPPED from compiled binaries; the `_name := (fn() -> bool)({...})();`
> runtime-binding shape survives both (`_trait_checking_init`
> precedent). (2) A synthetic body's trailing unit must be the parser's
> zero-arg `tuple()` call and its asserts need a BOUND `assert` — the
> diagnostic predicate evaluation would die on `Variable "()" not found`
> / `Variable "assert" not found`; bind `import("std/assert").assert`'s
> FuncVal under the bare name in the pred env (the splice's
> `_build_assert_callee` idiom). (3) Planting inherited clauses under the
> impl's fn-TYPE EXPRESSION id re-triggers
> `issues/fixed/trait-impl-method-contract-clauses-corrupt-operator-dispatch.md`
> (the fn-type evaluation and the splice re-read those tables by that
> id) — plant under the FuncVal id instead, which nothing re-reads. The
> fixtures use the two-step spelling (named fn + reference from the impl
> entry); the inline clause-carrying spelling stayed blocked by that
> issue until 2026-09-17, when the ROOT CAUSE was found and FIXED: the
> trait entry's expected fn type leaked into the def-time body trial, and
> the spliced contract guard's operator call unified its `bool` return
> against it at try_to_call's Step 10 — the fix (helper.yo) skips the
> return-vs-expected synth when the expected is a fn type the call does
> not itself return. The issue moved to `issues/fixed/`; the INLINE
> spelling now loads AND its variance task proves (regression test in
> `verifier_trait_variance.test.yo` + fixture
> `valid/trait_impl_clauses.yo`).
>
> **Status: TASK 3 COMPLETE — literal-construction CTFE folding (2026-09-18).**
> The last task-3 item landed: `_emit` constant-folds every obligation
> term bottom-up (`_fold_term` + the `_fold_*` helpers, vc.yo) — a
> predicate over literal arguments (`use_nz(i32(5))`'s `refine#1` =
> `5 != 0`) folds to a BoolLit and the verdict is recorded WITHOUT an
> SMT call (`VcObligation.pre`, honored by the driver). Folding is
> conservative: division/remainder (a zero divisor is the AoRTE
> obligation itself) and shifts >= width stay symbolic; signed
> comparisons use the sign-bit rule (no i64 casts — a 64-bit INT_MIN
> pattern has no i64 absolute form); subtraction/negation are written
> `a + (~b + 1)` because a literal u64 underflow trips the compile-time
> arithmetic folder's E1102 EVEN in runtime code (a surfaced language
> quirk: `u64(0) - u64(1)` hard-errors wherever it appears). Observably
> solver-free: `refine_literal.yo` proves `5 != 0` and refutes `0 != 0`
> with a BOGUS solver path (the no-solver test in
> `verifier_refine.test.yo`). With this fold, **V6 IS COMPLETE — all six
> tasks landed**: task 1 trait variance (#685), task 2 contracted generic
> callees + abstract-body support (#687, #745), task 3 refinements
> (#705, #727, #753, this fold), task 4 mutual-recursion cliques (#691),
> task 5 `assumed()` + the std/collections annotations (#713), task 6
> the refined-index worked example (#726). What remains of this plan is
> the V7 productization phase.
>
> **Status: TASK 2 SLICE 1 — contracted generic callees at monomorphized
> call sites (2026-09-14).** Two fixes, both probe-driven: (1) the
> SPECIALIZATION mint (`helper.yo`, `specialized_func_id = func_id +
> "_" + sig`) never re-keyed the contract tables — the caller's callee
> atom carries the SPECIALIZED FuncVal, so every monomorphized call site
> saw "callee without contracts"; fixed with
> `copy_func_contract_exprs(func_id, specialized_func_id)` at the
> specialized FuncVal mint. (2) A generic signature's predicates are
> UNTYPED (operators over the type variable have no comptime impl; the
> failure is swallowed at the def-time trial), and the walk's
> `_expr_term` requires ExprInfo for EVERY node — so the raw predicate
> ASTs are unusable. The fix is a per-call-site stash
> (`CallsiteContracts`, contracts.yo): after the def-time trial stamps
> the call-site ExprInfo (argument types, the specialized callee
> FuncVal), `prepare_callsite_contracts` walks the task body and
> evaluates fresh-id clones of each contracted callee's predicates with
> the callee's params bound to unknowns of the CONCRETE arg types;
> `_callee_call_term` prefers the stash. TIMING lesson: the stash hook
> first sat at task registration — BEFORE the trial — and read nothing
> (the stamps did not exist yet); it must run after
> `_trial_eval_fn_body`. The generic body itself remains unwalked (the
> "verified abstractly" half of task 2 — uninterpreted sorts +
> trait-constraint axioms — is still open), as are tasks 3, 5, 6.
>
> **Status: TASK 4 MERGED via #691 (develop `3177afa4a19d97037b5d61e61800aac3d7adfbeb`, 2026-09-15 — all 28 checks green).** The
> driver prepass (`register_recursion_cliques`, vc.yo) scans every
> task's body for call edges (callee FuncVal from the func-slot atom's
> ExprInfo, normalized through the specialization base map
> `register_specialized_base` written at helper.yo's mint — the walk
> sees SPECIALIZED callee ids, the cliques are spelled in BASE task
> fids), derives mutual-reachability classes, and stores cliques larger
> than one. The walk's recursion gate extends to clique edges: the
> obligation is the CALLEE's own `decreases(Mc)` evaluated at the
> rebound actuals, strictly `<` the caller's current measure — sound
> with one measure per member and no lexicographic tuples (an infinite
> call sequence would give an infinite strictly descending chain in a
> well-founded order). A clique edge whose callee lacks `decreases`
> fails the subset loudly. One measure per function, strictly
> decreasing at every edge, IS the termination argument. Fixture quirk
> FIXED after landing: `decreases-nonneg`/`decreases-step` compared
> SIGNED for all sorts (unsigned measures refuted at n = 2^63) — fixed
> by deriving the comparison signedness from the measure's own type
> (`_measure_is_signed`, vc.yo); the fixtures are u64 now
> (`issues/fixed/verifier-decreases-nonneg-is-signed-for-unsigned-measures.md`).
> Fixtures:
> `mutual_recursion.yo` (even/odd proves) +
> `mutual_recursion_false.yo` (the n-unchanged edge refutes);
> `tests/internal/verifier_mutual.test.yo` 2/2. Tasks 3, 5, 6 remain.
>
> **Status: TASK 5 SLICE 1 — the `assumed()` marker + specified-only
> registration (2026-09-15).** The open design decision (the 2026-09-15
> handover §4.3: assumed-contracts vs a ptr-arithmetic heap model) is
> resolved as **(a) assumed contracts** — the heap model stays parked
> out of the subset, per the plan. Two mechanisms landed:
>
> 1. **`assumed()` — a zero-argument signature clause** (zone 6, after
>    `decreases`; `BF_ASSUMED`): a CONTRACTED fn whose body is outside
>    the verifiable subset (raw pointers, allocator calls) declares it;
>    the verifier reports outcome `assumed` without walking the body,
>    while its contracts still gate callers (the call-site machinery
>    reads the FuncVal-id side tables, not the task — assumed tasks
>    carry the RAW predicate exprs, and the diagnostic evaluation pass
>    is skipped: it exists to feed the body walk, which assumed tasks
>    never run, and generic signature predicates do not evaluate at def
>    time anyway). Assumed tasks also register for DEFERRED (generic)
>    bodies — nothing is walked, so the `should_defer_ft` gate does not
>    apply. Validation: `assumed()` takes no arguments and REQUIRES at
>    least one real contract clause (a naked marker is a signature
>    error). Probe-validated on the ArrayList shape: a clause-carrying
>    method on a GENERIC INHERENT impl evaluates cleanly and registers —
>    the env-sharing corruption behind
>    `issues/fixed/trait-impl-method-contract-clauses-corrupt-operator-dispatch.md`
>    is trait-entry-specific, as its variant table measured.
> 2. **The contract-less subset degrade**: uncontracted fns KEEP
>    registering — the AoRTE flagship (div-by-zero refutations on code
>    nobody annotated, `bugged_div.yo`) survives intact — but a walk
>    that fails the SUBSET on a contract-less fn (no
>    requires/ensures/decreases, not `assumed()`) now degrades to the
>    PASSING `outside-subset` outcome (with the construct as its note)
>    instead of a subset ERROR: nothing was promised, the body is
>    infrastructure (the dogfood's 121 raw-pointer methods). CONTRACTED
>    fns keep failing loudly (a spec that cannot be honored must be
>    heard — use `assumed()` for a subset-external body), and
>    REFUTATIONS stay refutations whatever the contracts. Both exit
>    policies (`yo verify` + the check/compile drain) treat `assumed`
>    and `outside-subset` as passing. Fixture consequence:
>    `subset_while.yo`'s `sum_to` gained `decreases(n)` so its subset
>    error stays LOUD (an honest measure — it terminates — and it
>    splices no runtime assert).
>
> **The generation split (measured, blocking the std annotations):** a
> seed that predates the clause HARD-ERRORS on it — seed 0.2.33 rejects
> `assumed()` as "parameter appears after requires(...)" in the zone
> check, and every battery job evaluates `std/` with the SEED. So the
> `std/collections` annotations + the `yo verify ./std/collections` CI
> step CANNOT land in the mechanism's PR; they wait for a release whose
> seed carries the clause (the `build.manifest` generation-A/B pattern,
> `plans/backlog/SEED_VERSION_AUTOMATION.md`). Checklist for slice 2:
> `pragma(Pragma.Verify)` at the top of `array_list.yo`/`hash_map.yo`,
> bounds/len contracts + `assumed()` on the core ops (get/set/push/
> insert/remove), the CI step, and an `issues/fixed/` write-up per real
> bug the verifier surfaces at call sites.
>
> Tests: `tests/internal/verifier_assumed.test.yo` (5: assumed outcome +
> caller proves through assumed contracts; assumed-callee requires still
> refutes a violating caller with x = 0; the two signature errors; the
> contract-less outside-subset degrade), fixtures `valid/assumed_body.yo`,
> `valid/uncontracted_outside_subset.yo`,
> `negative/assumed_caller_violates.yo`, `negative/assumed_with_arg.yo`,
> `negative/assumed_naked.yo`; wired into the CI verify job. Exit
> policies treat `assumed` and `outside-subset` as passing in both
> `yo verify` and the check/compile integration. Tasks 3, 6, and task 5
> slice 2 (the std annotations) remain.
>
> **Status: TASK 3 SLICE 3 — the std/spec REWORK + composition (2026-09-17).**
> The remaining task-3 surface landed: (1) **alias-body predicates** — the
> std/spec families (`NonZero`, `Bounded`, `Positive`, `Even`, …) attach
> real predicates by spelling the ghost INSIDE the alias body, with the
> alias's comptime parameters in scope at ghost creation (each
> `NonZero(i32)` evaluation creates a fully concrete predicate — no
> generic predicates exist; `T(0)`-style conversions through a comptime
> binding work); `Bounded`'s predicate CAPTURES its comptime `lo`/`hi`;
> (2) **composition** — `refine(refine(T, p), q)` acts as the conjunction:
> `evaluate_refine` records the inner chain keyed by the outer predicate's
> func_id (`g_refine_pred_chains`, contracts.yo) and the verifier's
> assume/prove walks inline every chain leg (`_refine_pred_chain_term`,
> vc.yo) — the use_dbl fixture proves `100/v` ONLY through the inner
> nonzero leg, and its even-only single-refutation twin guards against a
> false chain assumption; (3) **entry paths** — `check_*` runtime gates
> return `Option(Refined)` (E4's ordinary-runtime-gate) and
> `unchecked(p, x)` / `unchecked_*` are trusted casts; the generic
> `check(p, x)` is NOT expressible (computing `Option(Refine(T, p))`
> needs comptime `p`, the gate needs to call `p` at runtime — a comptime
> param has no runtime value), so family gates spell predicates inline;
> `runtime(ghost_call)` is REJECTED in ordinary code by the V5 ghost gate,
> closing off the single-source spelling. TWO REAL DEFECTS found and
> fixed en route: a wrapper whose predicate param wasn't `comptime(p)`
> hard-errors ("Expected all parameters to be compile time only…"), and
> **`get_type_string` had no `.RefineT` arm** — refined-parameter
> signatures emitted `// Unknown type:` INSIDE prototypes (malformed C;
> `issues/fixed/refined-param-signatures-emit-malformed-c.md`) — invisible to
> the in-process harness (mm_load evaluates, never emits C) until the
> seed-path batch compile. SEED GATES: the rework evaluates under seeds
> ≥ v0.2.36 (which carries #705/#727/#710); the CODEGEN fix rides the
> NEXT release — `tests/spec/refine_types.test.yo` (rewritten for the new
> surface) is red on seed-based CI legs until then and green on the
> self-hosted legs. Tests: `tests/internal/verifier_spec_refine.test.yo`
> (valid 11 reports = 10 ok + 1 outside-subset degrade; negative twins
> refute 2/2; runtime smoke 0 tasks) + fixtures
> `spec_alias_generic/spec_alias_negative/spec_alias_runtime`.
>
> **Status: TASK 3 SLICE 1 — `refine(T, p)` annotations with modular VCs
> (2026-09-15).** The refinement MECHANISM lands without a new
> `TypeValue` variant: a first implementation WITH `RefineT(inner, p)`
> was built and REVERTED the same day — the variant breaks 213
> exhaustive `match`es across the tree (every one needs a semantics
> decision per site), which is the real cost the plan's "touches all
> exhaustive matches — there are many" line was pointing at. The landed
> shape is the campaign's own side-table pattern (the same one
> requires/ensures use):
>
> 1. **Erasure by identity**: `refine(T, p)` (a builtin, BF_REFINE,
>    dispatched in _expr.yo, evaluated in contracts.yo) evaluates to
>    plain `T` — bindings, dispatch, codegen and sizes see the type with
>    zero runtime cost, and NOTHING else in the compiler changes. The
>    predicate `p` must be a ONE-parameter ghost_fn VALUE (the plan's
>    predicate-as-value; a plain fn is rejected — a type-level predicate
>    must not carry runtime semantics). `refine(T)` is the bare alias.
> 2. **The annotation registry**: evaluate_refine records the predicate's
>    func_id keyed by the ANNOTATION NODE's id
>    (`g_refine_annotation_preds`, types/function.yo, written through a
>    type_trait_methods hook because contracts.yo cannot import that
>    module); fn-type registration reads each parameter's declared
>    TYPE-EXPR node id there and carries the per-position predicate ids
>    onto the fn's FuncVal id (`g_func_refined_params`, re-keyed via
>    copy_func_contract_exprs — specialization-copies included).
>    CONSEQUENCE: the refinement attaches to the INLINE-spelled
>    annotation (`denom : refine(i32, non_zero)`) only — a NAMED alias
>    (`NonZeroI32 :: refine(...)`) binds a plain `T` and loses the
>    refinement, because the alias atom is a different node. Named
>    aliases need the type-level wrapper — they land with the std/spec
>    rework slice (breaking change, ledger entry 3), which also waits
>    for the seed to carry `refine` (a v0.2.33-seed evaluating a
>    refine-spelled std/spec hard-errors E0401 — the generation split
>    again).
> 3. **The ghost-fn DEF registry** (contracts.yo): evaluate_ghost_fn now
>    also records `func_id → (params, body)` — type-level refinements
>    have no call AST node, so the walk inlines predicates from THIS
>    registry (`_refine_pred_term`, vc.yo) instead of the ExprInfo-based
>    call-path inliner.
> 4. **Modular discharge**: the callee ASSUMES `p(param)` at entry (the
>    predicate inlined over the parameter's term, pushed on the path) —
>    `safe_div :: (fn(num : i32, denom : refine(i32, non_zero)) -> (r :
>    i32))(num / denom)` verifies with NO manual `requires` (the plan's
>    own example; the divisor-nonzero AoRTE obligation discharges from
>    the assumption); every call site PROVES `refine#N` for each refined
>    argument; and the V3 contracted-callee gate now accepts
>    refinements-only callees (their refinements ARE the spec). Runtime
>    mode is untouched (a fixture without the pragma loads, computes and
>    registers zero tasks).
>
> Tests: `tests/internal/verifier_refine.test.yo` (3: runtime-mode
> erasure smoke, no solver; the flagship proves + a discharging caller;
> a violating caller refutes at refine#1 with `d = 0` while the callee
> stays ok), fixtures `valid/refine_nonzero.yo`,
> `valid/refine_nonzero_runtime.yo`, `negative/refine_nonzero_false.yo`.
> Docs en/zh + cheatsheet (goldens re-recorded). Remaining for task 3:
> the type-level variant (distinct-at-type-level + the 213-match audit),
> named aliases + std/spec rework (.check/.unchecked/composition
> normalization — generation-split), literal-construction CTFE folding.
> Tasks 5 slice 2, task 2 abstract, task 6 remain.

Tasks:

1. Trait-level contract semantics: an impl declaring contracts must
   prove `trait.requires ⇒ impl.requires` (contravariant) and
   `impl.ensures ⇒ trait.ensures` (covariant, same return label);
   impls without contracts inherit the trait's (assumed at dispatch).
   Signature extraction already parses trait-field contracts (Phase 0);
   this adds the proof obligations at impl registration
   (`src/evaluator/values/impl.yo` integration point).
2. Generic functions verified **abstractly**: type variables become
   uninterpreted sorts; trait constraints (`where(T <: Ord)`) contribute
   their method contracts as axioms; monomorphized call sites discharge
   through the generic's own contracts.
3. `Refine(T, predicate)`: real type constructor — distinct at the type
   level, erased at codegen, construction-site VCs, `Refine(T,p) <: T`
   erasure rule, composition normalization. Rework `std/spec/refine.yo`
   + `numeric.yo` aliases to real predicates (breaking change — ledger
   entry 3). `.check(...)` / `.unchecked(...)` entry paths.
4. `decreases` for mutually recursive functions (lexicographic across
   the clique) if cheap; else documented non-goal.
5. Dogfood: annotate `std/collections/array_list.yo`
   (`get`/`set`/`add` bounds + len post-conditions) and
   `std/collections/hash_map.yo` core ops; run `yo verify` over those
   modules in CI; fix what the verifier finds (expected: real bugs —
   each becomes an `issues/fixed/` entry with a reproducer, per repo
   convention).
6. Tests: trait-contract variance (valid impl passes; strengthened
   requires rejected with the proof failure), generic `head` on
   `NonEmpty(Slice(T))` (the doc's worked example, now verifying),
   refinement construction-site rejection with counter-example.
   **LANDED 2026-09-16 (task 3 slice 1's PR):** the construction-site
   rejection test (counter-example at the call site) and the worked
   example, RE-BASED off the deleted builtin `Slice(T)` onto
   `Array(T, N)` — a refinement-typed INDEX
   (`i : refine(i32, in_bounds8)`) makes `s(i)` provably in bounds
   with no manual `requires` (the entry-assumed refinement discharges
   the AoRTE bound; a caller under-constraining the index refutes at
   `refine#N`). Fixtures `valid/worked_example_array_index.yo` +
   `negative/worked_example_array_index_false.yo`,
   `tests/internal/verifier_refine.test.yo`.

**Exit criteria:** `std/collections/array_list.yo` carries verified
bounds contracts; the worked example below verifies end-to-end;
`yo verify ./std/collections` is green in CI.

**Estimate:** ~6–8 weeks.

### Phase V7 — Productization

> **Status: V7 COMPLETE (2026-09-19), landing as four stacked slices.**
> Slice 1 (verify surface): folded obligations count as `folded`, never
> as solver `queries` (a fold-heavy run must not read as solver load);
> the summary line gains the cache hit rate; `--explain` shows the VC
> set of a VERIFIED function too (the detail loop was reachable only
> from non-ok outcomes) with every obligation's goal rendered as
> SMT-LIB; the JSON obligations carry `folded` + `goal`. Slice 2 (LSP
> hover, task 1): a function-valued hover appends its contracts —
> requires/ensures, the return label, a `ghost_fn` marker, the file's
> verification mode — read from the FRESH sources (the fn-type side
> tables + `resolve_verify_mode`); the verify-task registry is
> first-wins and would serve stale entries in the LSP's long-lived
> process. Surfaced and fixed en route: the per-file pragma registry
> compared module paths raw, so the LSP's `file://`-keyed registration
> never matched a plain-path reader
> (`issues/fixed/pragma-registry-lookups-are-module-path-spelling-sensitive.md`).
> The "counter-example inline lens" is deliberately NOT shipped: lenses
> would need per-keystroke solver latency or stale decoration —
> counter-examples already surface as ordinary diagnostics. Slice 3
> (tasks 3+4): the en+zh docs completed (CTFE folding, editor
> integration, the shipped summary-line + JSON schema, `--explain`'s
> goal display) and the agentic verification-loop recipe added to the
> yo-project-workflow skill (cheatsheet goldens re-recorded). Slice 4
> (task 6): `yo verify`/`check`/`test` as VS Code workspace tasks with
> the `yo` problem matcher. Task 5 (`--stats`) is satisfied by the
> ALWAYS-ON summary B0 shipped plus slice 1's honesty — a redundant
> `--stats` flag would add nothing and is not built. Task 6's
> "solver pin management" documentation lives in the docs' "The
> solver" section (pin, `YO_Z3_PATH`, auto-download, verdict cache).

**Scope:** make verification a first-class product surface.

Tasks:

1. LSP (`src/lsp/`): hover on a contract-bearing function shows its
   contracts and verification status; verifier diagnostics already flow
   through the standard channel; a "counter-example" inline lens.
2. `yo verify --explain <fn>`: the VC set, per-obligation verdicts, and
   solver stats for one function.
3. `--format json` stabilized and documented; agentic-loop recipe added
   to the skills files.
4. Docs: `docs/en-US/FORMAL_VERIFICATION.md` +
   `docs/zh-CN/FORMAL_VERIFICATION.md` (user-facing tutorial); update
   `.github/skills/yo-syntax/syntax-cheatsheet.md`,
   `.github/skills/yo-core-patterns/core-patterns-cheatsheet.md`, and
   `.github/instructions/yo-design.instructions.md` with the final
   surface.
5. Cache telemetry: `yo verify --stats` reports hit rates and time
   saved.
6. Release notes: solver pin management documented; `yo verify` in the
   VS Code extension's task list.

**Exit criteria:** a user (human or LLM) can go from zero to a verified
module using only shipped docs; CI runs verification on std fixtures as
a required check.

**Estimate:** ~2–3 weeks.

### Total

**~25–34 focused weeks (~6–8 months)** for V1–V7, with the flagship
loop (compile-time proofs with counter-examples on the verifiable
subset) landing at **V3, ~8–11 weeks in**. The 2026-05 estimate of
13–19 person-months applied to a different architecture (evaluator
extension + persisted VIR); the separate-pass design and the
subset-scoping are what bring it down. V1–V3 is the recommended first
commitment; V4+ re-plan gate: after V3 ships, re-evaluate against real
usage before continuing.

## Test strategy

| Layer | Where | What |
| --- | --- | --- |
| Term/encode unit tests (hermetic, no solver) | `tests/internal/verifier.test.yo` | VC construction, SMT-LIB golden strings, mangling, verdict parsing (mocked runner) |
| Real-solver unit tests | same file, `YO_TEST_Z3=1`-gated | `1+1==2` unsat; `1+1==3` sat+model; rlimit budget behavior |
| Positive verification | `tests/spec/verify_*.test.yo` | Programs that must *prove* in `verify` mode (and still run green in `runtime` mode) |
| Negative verification | `tests/spec/fixtures/negative/*.yo` driven by `tests/internal/verifier_negative.test.yo` | Each fixture must fail `yo check` with the expected diagnostic (subprocess harness asserting error text; the same scoring shape as `scripts/cli-diff-test.sh`) |
| Bugged twins | alongside each positive test | Every positive fixture has a deliberately-broken twin whose Refute message and counter-example are asserted — guards against a verifier that "proves" by encoding wrongly |
| Vacuity fixtures | `tests/spec/fixtures/` read back through `--format json` (a warning does not fail `yo check`, so the negative harness cannot see it); the hypothesis case also as a negative fixture under `--strict` | A contradictory-`requires` function reports `vacuity.hypotheses` while its `ensures` still reports Proved (and fails `--strict`); a clause that follows from `requires` alone reports in `vacuity.conclusions`; twins assert the probes never flip a verdict |
| Mutation gate (planned) | in-process: `tests/internal/verifier_*.test.yo` (they import the tree's `src/verifier`); end-to-end: the tree-built binary over `tests/spec` | Each mutant of a PR-touched `src/verifier` function must redden the corpus; survivors are triaged — weak twin, equivalent mutant (annotated), or coverage gap |
| Distrust lane (planned) | a CI job: `tests/spec` + the contracted std compiled with `--verify-mode paranoid`, then run | An assert that fires at a site the same run recorded as Proved is a verifier soundness bug by construction; the obligation id in the assert message is the join |
| Adversarial naming fixtures | `tests/internal/verifier.test.yo` | The bugged twins cover wrong encodings, not hostile inputs: mangling collisions (`a_b`/`a` + `b_…`), a user binding named like a mangled prefix, the two module-path spellings (`../AGENTS.md` Common Pitfalls), a `result` label shadowing a local — each must either verify correctly or fail loudly, never prove the wrong obligation |
| Runtime parity | existing `tests/spec/*` | Phase-0 behavior must not regress: `runtime` mode still lowers to asserts |
| CI | new `verify` workflow job | Installs pinned Z3; `yo verify ./std/spec ./tests/spec`; uploads JSON report |

Every bug the verifier finds in `std/` during dogfooding gets an
`issues/` entry + reproducer per repo convention, and its regression
test joins `tests/spec/`.

### Mutation testing the verifier (planned)

The bugged-twin discipline checks that *specific* encodings can fail; it
is manual and per-fixture. Its systematic version is a **mutation
gate**: deliberately break the verifier's soundness core — flip an
operator in `encode.yo` (`bvult`↔`bvule`), swap a verdict mapping in the
runner, perturb name mangling — rebuild, and require the test corpus to
go RED. A surviving mutant is a test gap: a weak twin to strengthen, an
equivalent mutant to annotate in a committed survivors list with a
one-line rationale, or a coverage gap. Scope it to the **PR diff** (only
the functions a PR touching `src/verifier/` changes): a full sweep pays
a compiler rebuild per mutant, which is the same cost class as the
`tests/internal` suite; a nightly measure-all sweep over the soundness
core can follow once the diff lane exists. Two oracle rules: the mutant
must be exercised through the **tree-built** binary or an in-process
run — a subprocess suite that drives the installed seed cannot kill
mutants — and a mutant that pushes a query past its rlimit flips `Proved`
to `Unproven` without changing the class of the failure, so a survivor
is re-run before it is believed. The committed score is a regenerated,
diffable artifact (per-module counts + survivors), never hand-edited,
under the same re-derived-numbers rule as every other published count
([`../backlog/SELF_VERIFICATION.md`](SELF_VERIFICATION.md)).

Rules the diff lane follows from day one:

- **Undecided outranks survived.** A run that left a mutant undecided
  (budget, crash, a test that could not run under the mutant) has not
  measured the diff: its exit code ranks above "a mutant survived", and
  the lane fails on it rather than reporting a score.
- **A timeout is never a kill.** A mutant whose only effect is pushing a
  query past its rlimit is re-run once; if it still times out it is
  recorded `undecided`, never `caught`. Counting timeouts as kills
  inflates the score with exactly the mutants that say the least.
- **"Changed function" is the fn-literal diff** the `--watch` checker
  already computes against the merge base, not a line range.
- **A clean object cache per mutant.** `--emit-chunks` keeps `.o` files
  keyed by unit; a mutant built over a warm cache can run the previous
  build's code. The lane builds with a fresh cache directory.
- **Oracle exclusions are printed.** A test the lane drops because it
  cannot pass with no mutant active is listed in the run's output,
  never only in a config file.
- **Not required until green for a week**, the rule `verify-src`
  followed; the committed score moves only through `--record` with the
  diff in the PR.

## Design for LLM authorship

Yo's audience is LLMs writing code. This inverts several conventional
verifier design choices (kept from the 2026-05 draft, now normative):

### Determinism is mandatory

- Pinned solver; rlimit budgets (deterministic), never wall-clock
  semantics; fixed seeds; fresh process per function; cache keyed on the
  solver pin. Same input ⇒ same output, always. An LLM cannot form a
  stable model of "what works" around a flaky verifier.
- LLM-facing guidance must be *reproducible*: a counter-example that
  differs run-to-run is noise; ours are functions of the input alone.

### Errors must be locally actionable

- Counter-examples as paste-able Yo literals; smallest violated clause
  via unsat cores; mechanical hints (missing `requires`, label-the-return,
  instantiate-the-quantifier). The diagnostic format section above is a
  hard spec, not aspiration.

### Specs are ordinary Yo

- No second dialect: contracts are builtin calls, predicates are
  ordinary `bool` expressions, quantifiers are calls, ghost values are
  bindings. The new vocabulary (`decreases`, `forall`, `exists`,
  `==>`) is tiny and gated to ghost context so it adds no ambient noise.
- Named returns strengthen this: the post-condition's variable is
  declared in the signature by normal syntax, not keyword magic an LLM
  must remember is context-sensitive.

### Token efficiency

- Single-call conjoined clauses; reusable `Refine` aliases (`NonZero(i32)`
  is one token where `requires((x != i32(0)))` is many); **AoRTE means
  the highest-frequency LLM bug class (bounds/div-zero) needs no
  annotations at all**; partial correctness by default (no mandatory
  `decreases`).
- Contracts cost 1.5–3× source lines on annotated functions. The
  mitigation is that the *counter-example* replaces test-case invention —
  the LLM spends tokens on the fix, not the reproduction.

### The verifier is the inner loop

- Verification runs from `yo check`/`yo compile`/`yo test` when pragmas
  say so — "fails to verify" is just another compile error, not a
  separate tool to remember. `yo verify` is the CI/batch form.
- Structured JSON output for agentic loops; LSP surfaces the same
  verdicts.

### What this rules out (unchanged)

- Tactic languages (Coq/Lean) — global proof-state reasoning is exactly
  what LLMs are bad at.
- Interactive proof stepping — discharges or edit the annotations.
- Pretty-printed math notation — ASCII keywords match training data.
- Out-of-band annotations (`.spec` files, IDE-only metadata) — one
  artifact, the `.yo` source.

## Trade-offs accepted

- **Compile time.** Verified files pay 10–100× on the verifier pass.
  Opt-in per file/pragma; `yo verify` separates the slow job for CI;
  the cache absorbs repeat runs. `runtime` mode never pays.
- **Annotation burden.** Real functional correctness (V5-level specs)
  needs invariants and ghost code — the expensive annotations exist
  because the properties are real. AoRTE + automatic requires-checking
  at call sites deliver value before any of that.
- **Subset enforcement.** `verify` mode rejects constructs outside the
  subset. This is a feature (SPARK's discipline) but it means verified
  code is a dialect of Yo that lags the full language; the subset table
  is the contract and grows per phase.
- **Solver dependence.** Z3 is a large external dependency — mitigated
  by pinning, caching, the `YO_Z3_PATH` escape hatch, and `verify+`'s
  never-blocked-by-solver fallback.
- **Verifier bugs are trusted by default.** A proved contract strips its
  assert, so if the verifier is ever wrong the shipped program is wrong
  with no tripwire. Two answers: `--verify-mode paranoid` ("Verification
  modes" above) keeps every contract assert behind its proof — the
  recovery mode if a soundness bug is ever found in the wild — and the
  distrust lane runs the corpus that way on every merge so the bug is
  found here first.
- **Quantifier flakiness.** E-matching instantiation can exhaust budgets
  unpredictably. Mitigations: deterministic budgets make failures
  *stable*, guidance-level diagnostics suggest instantiation, and V3–V4
  (the flagship surface) are quantifier-free.
- **No proofs for the whole program.** Local, per-function,
  property-by-property proof; composing into end-to-end guarantees is
  the spec author's job (as in Dafny).

## Breaking-change ledger

| # | Change | Phase | Migration |
| --- | --- | --- | --- |
| 1 | Magic `result` identifier removed; `ensures` binds the labeled return | V1 | Add the label: `-> i32` becomes `-> (result : i32)`. In-repo: 10 `tests/spec` sites + cheatsheet example |
| 2 | `ghost(...)` / `ghost_fn(...)` erased from codegen (today: transparent runtime evaluation) | V5 | Ghost bindings were spec-only by contract; grep for `ghost(` uses in runtime expressions — expected zero |
| 3 | `Refine(T)` gains the predicate parameter (`Refine(T, p)`); std/spec aliases attach real predicates | V6 | Most call sites use the named aliases (`NonZero(i32)`), which keep their signatures; direct `Refine(T)` uses add a predicate |
| 4 | `verify`/`verify+` files gain strict obligations (compile errors) | V3 | Opt-in by pragma — `runtime` default is untouched; adopting a pragma is the migration |

## Decision log

| # | Decision | Rationale | Supersedes |
| --- | --- | --- | --- |
| D1 | Build the compile-time SMT verifier (this plan) | ROADMAP Phase 1 flagship; LLM-authorship oracle | 2026-05 "Phase 0 only, park Phase 1+" |
| D2 | **Z3 only** | One solver, pinned, tested; multi-solver is support surface without users (user decision, 2026-09-04). **Amended 2026-11-04:** cvc5 may run as a CI-only consensus oracle over `tests/spec`; Z3 stays the one user-facing solver ([`BEND_LAWS_AND_AGENT_LOOP_LESSONS.md`](../archive/BEND_LAWS_AND_AGENT_LOOP_LESSONS.md) addendum, Z3) | Old backend matrix (CVC5/CBMC/KLEE/SeaHorn) — dropped, not deferred |
| D3 | **Named returns, no magic `result`** | Uses existing labeled-return syntax; no keyword magic, no scope rules, self-documenting (user decision, 2026-09-04) | Old §A4/§D4 keyword debate; Phase-0 `_RESULT_IDENTIFIER` |
| D4 | Separate verifier pass, not evaluator extension | Dafny/Boogie shape; isolates symbolic state; avoids destabilizing the self-hosting evaluator; re-scopes old §B1's cost | Old "extend the evaluator with path conditions" |
| D5 | In-memory VC terms + direct SMT-LIB 2; no persisted VIR | The IR existed to keep "the SMT backend stupid"; an in-memory term type does that without a pipeline stage | Old §B2 (separate `FORMAL_VERIFICATION_VIR.md`) |
| D6 | Bitvector integer semantics | Matches emitted C (`-fwrapv`) exactly — proofs are about the program that runs; overflow opt-in later | (implicit in old draft's theories; now pinned) |
| D7 | rlimit-based deterministic budgets | Reproducibility is a hard requirement for LLM authors; wall-clock is a crash guard only | Old "per-function timeout (default 10s)" |
| D8 | AoRTE obligations always-on in verify modes | Highest LLM value per token: bounds/div-zero on unannotated code | — |
| D9 | `VerifyOrAssert` (`verify+`) is the flagship mode | Gradual adoption; proofs cost zero runtime; solver can never block a build | ROADMAP alignment |
| D10 | Capability lattice / taint tracking deferred | Orthogonal infrastructure (old §B5); not needed for the core Dafny surface | Old Phase 4 |
| D11 | Type invariants deferred | Interacts with every constructor/`inout` method; loop invariants first | Old §"invariant on struct/object types" |
| D12 | `decreases` partial-correctness default | Termination proofs opt-in. (*Corrected 2026-12-15:* this was given as "Dafny's stance"; Dafny proves termination by default — [`DAFNY_ADOPTION_CANDIDATES.md`](DAFNY_ADOPTION_CANDIDATES.md) §8) | Old Open Question 3 (resolved: adopt partial correctness, then taken for Dafny's default) |

## Risks

| Risk | Likelihood | Mitigation |
| --- | --- | --- |
| Encoding/semantics mismatch (SMT model ≠ emitted C) | Medium — the subtle bugs live here | Bitvector widths from `CompilationTarget`; bugged-twin test discipline; dogfooding on `std/` where runtime behavior is heavily tested |
| Quantifier blowup (V5) | High for ambitious specs | Quantifier-free flagship surface (V3–V4); deterministic budgets make failure stable; guidance diagnostics |
| Solver regressions on version bumps | Medium | Pin + cache keying; bumps are deliberate release events with a re-verification CI run |
| Verification too slow on real modules | Medium | Per-function budgets, cache, `yo verify` as a separate CI job, subset errors fail fast |
| Side-table keying breaks under specialization | Low — `copy_func_contract_exprs` already handles re-keying | V1 extends the same lifecycle; unit tests cover specialization paths |
| `verify+` strip pass corrupts bodies | Medium — body rewriting is delicate | Strip keyed by spliced node ids (fresh per splice); `macro_expansion` discipline documented; `--emit-c` diff tests |
| Scope creep toward a theorem prover | High (history says so) | Non-goals section is binding; tactic/interactive/second-solver requests close as "non-goal" |

## Open questions

1. **`object` heap model.** When `object` types enter the subset (V6+),
   flat per-class heaps (Burstall-Bornat) vs. full separation logic.
   (The narrower question, proving std's `assumed()` `ArrayList` bodies
   with a raw-buffer model, was decided "not now" on 2026-10-02:
   `issues/fixed/verified-unsafe-std-needs-a-raw-buffer-model.md`.)
   Recommendation: flat heaps keyed by abstract reference, forbid
   cycles in verified code initially — decide when V6 shapes it.
   Design input for this decision:
   [`reference/MATCHING_LOGIC_RESEARCH.md`](../reference/MATCHING_LOGIC_RESEARCH.md) §7
   (matching logic's definable separation-logic capture is the
   theoretical ceiling; flat heaps + Z3 axioms remain the recommended
   floor).
2. **Trait contracts with generic quantification** (old §B3): contracts
   on `map`-style methods quantify over the function parameter. V6
   designs this against the abstract-generic encoding; the trait
   variance rule (V6 task 1) is the fallback if quantified trait
   contracts prove too expensive.
3. **String content reasoning depth.** `Seq (BV8)` gives length and
   byte-level predicates cheaply; UTF-8 structural properties
   (`Utf8Valid`) may need axiomatized predicates rather than direct
   encoding. Decide in V5.
4. **Floats.** Still a non-goal (QF_FP is slow and rarely what LLM
   systems code wants). Revisit only with a concrete user.
5. **`inout` aliasing.** Two `inout` params aliasing the same value is
   possible at call sites; the two-state encoding assumes distinct
   snapshots. Options: forbid aliased `inout` in verified calls (check
   at call-site obligation time) or merge states. Decide in V5.
6. **Type invariants.** If adopted later: obligation at every
   constructor + `inout` method exit; interacts with V6 trait
   contracts. A separate addendum when prioritized.
7. **Async verification.** Per-state verification over the generated
   state machine (old draft's idea) is plausible but unscoped; await
   points as yield boundaries. Parked until the core is done.

## History & audit trail

- **2026-09-04 (this revision).** Full audit against the live tree;
   decisions D1–D12; phases V1–V7 replace the old Phase 1–6; old audit
   findings re-dispositioned: §A1 (clause order — resolved & landed),
   §A2 (invariant placement — resolved & landed), §A3 (ghost split —
   resolved & landed), §A4 (result scope — **superseded** by D3 named
   returns), §A5 (ghost-context flag — V5 spec), §B1 (evaluator
   extension cost — **superseded** by D4 architecture),
   §B2 (VIR underspecified — **superseded** by D5), §B3 (trait
   contracts — V6 scope), §B4 (Refine complexity — V6 scope),
   §B5 (capability lattice — D10 deferred), §B6 (CBMC/KLEE mapping —
   **dropped** with D2), §C1 (13–19 p-mo estimate — re-based on D4/D5),
   §C2 (60% framing — corrected framing kept), §D1–D5 (implementation
   notes — folded into V1–V3 with current paths), §E1 (unit-return
   contracts — resolved: no return binding, param-only predicates),
   §E2–E3 (forall/comptime params — comptime params are CTFE-evaluable
   in contracts; no special case needed), §E4 (`.check` cost — V6:
   `.check` is an ordinary runtime `Option` gate, cost is the
   predicate's), §E5 (specialization — side tables re-key via
   `copy_func_contract_exprs`; verifier input is post-specialization),
   §F1/F2 (stale claims — removed).
- **2026-05-26.** First audit added to the draft; "Phase 0 only"
   recommendation; 13–19 p-mo estimate for the evaluator-extension
   architecture.
- **Phase 0 (landed before this revision).** Contract surface + runtime
   lowering + pragmas + std/spec skeletons + tests; see
   [Current state](#current-state--audited-2026-09-04) for the audited
   inventory.

## Worked example: verified `NonEmpty(Slice(T)).head()`

> **RE-BASED 2026-09-16 (task 6):** builtin `Slice(T)` is DELETED
> (`plans/reference/` history; `Array(T, N)` is the value type,
> `ArrayList(T)` the growable one), so the `Slice`-based sketch below is
> historical. The LANDED spelling exercises the same refinement story
> over a fixed array with a REFINED INDEX — `s(i)`'s AoRTE bound
> discharges from the assumed refinement, and an under-constrained
> caller refutes at `refine#N` (`valid/worked_example_array_index.yo`,
> task 3 slice 1's PR). The `NonEmpty(Slice(T))`/`.check(...)` API
> below remains the target for the std/spec rework slice (it needs the
> type-level refinement wrapper — see the task 3 banner).

Target state after V6 (updated from the old draft to named returns):

```yo
pragma(Pragma.VerifyOrAssert);

{ Refine } :: import("std/spec/refine");

NonEmpty :: (fn(comptime(T) : Type) -> comptime(Type))(
  Refine(Slice(T), s => (s.len() > usize(0)))
);

head :: (
  fn(
    forall(T : Type),
    s : NonEmpty(Slice(T)),
    // requires((s.len() > usize(0))) — implied by the refinement on `s`
    ensures(result == s(usize(0)))
  ) -> (result : T)
)(s(usize(0)));

main :: (fn() -> i32)({
  arr := Array(i32, usize(3))(i32(1), i32(2), i32(3));
  slice := arr.as_slice();

  // Construction site: the refinement's VC (`slice.len() > 0`) discharges
  // by CTFE (the array literal's length is a compile-time 3) — no SMT call.
  ne := NonEmpty(Slice(i32))(slice);
  first := head(forall(i32), ne);
  assert(first == i32(1), "first should be 1");

  // From dynamic data — the runtime gate:
  match(
    NonEmpty(Slice(i32)).check(some_runtime_slice()),
    .Some(ne2) => {
      println(head(forall(i32), ne2));
    },
    .None => println(`empty`)
  );
  i32(0)
});
export(main);
```

What the verifier does:

- `NonEmpty(Slice(i32))(slice)` — construction VC `slice.len() > 0`,
  discharged by CTFE from the literal length (no solver round-trip).
- `head(ne)` — no caller obligation beyond the refinement (carried by
  the type); after the call, `ensures` gives `first == ne(0)`.
- Inside `head`, `s(usize(0))` — the AoRTE bounds obligation discharges
  from the refinement's predicate on `s`.
- Zero runtime cost vs. the unannotated version; every caller was forced
  to prove non-emptiness or check at runtime.

## References

- [`ROADMAP.md`](../ROADMAP.md) — Phase 1 (this plan) is the flagship.
- [`MEMORY_SAFETY.md`](../reference/MEMORY_SAFETY.md) — the unsafe
  boundary the verifier refuses to cross.
- [`.github/instructions/yo-design.instructions.md`](../../.github/instructions/yo-design.instructions.md) —
  breaking-change policy this plan operates under.
- [`tests/spec/`](../../tests/spec/) — the Phase-0 test set the verifier
  phases extend.
- External: Dafny (Microsoft Research — verification semantics,
  counter-example reporting; *not* partial correctness, which is not its
  default, see [`DAFNY_ADOPTION_CANDIDATES.md`](DAFNY_ADOPTION_CANDIDATES.md)
  §8), SPARK/Ada (verifiable
  subset, AoRTE obligations, gradual adoption), Boogie (separate-pass
  VC architecture), Why3 (SMT-LIB over stdio, solver budgets), Z3
  (`rlimit` deterministic budgets, unsat cores, `get-model`); vacuity
  detection in model checking (Beer et al., FOOLS 2001; Kupferman &
  Vardi, STTT 2003) — the lineage of the planned vacuity probes.
- [`../backlog/SELF_VERIFICATION.md`](SELF_VERIFICATION.md) — the campaign
  that dogfoods the verifier on the compiler itself; its vacuity gate,
  pinned known-answer rows and re-derived-claims rule consume this
  plan's probes and reports.
- [`reference/MATCHING_LOGIC_RESEARCH.md`](../reference/MATCHING_LOGIC_RESEARCH.md) —
  the assessed-and-declined alternative foundation (2026-09-09): why Yo
  does not build on Matching Logic / K, and the specific borrowings
  (heap-model design input for Open Question 1, the "pattern" naming
  pitfall for V5, solver-pinning validation).

## Carried from the archived studies (2026-12-22)

Five verification studies were archived on 2026-12-22, each with a banner that says what landed and what lost its premise when the solver left the product ([`PROOF_KERNEL`](PROOF_KERNEL.md)): [`ADA_SPARK_LESSONS`](../archive/ADA_SPARK_LESSONS.md), [`FSTAR_ADOPTION_CANDIDATES`](../archive/FSTAR_ADOPTION_CANDIDATES.md), [`LEAN_ADOPTION_CANDIDATES`](../archive/LEAN_ADOPTION_CANDIDATES.md), [`K_FRAMEWORK_ENGINEERING_LESSONS`](../archive/K_FRAMEWORK_ENGINEERING_LESSONS.md) and [`LOGIC_PROGRAMMING_ADOPTION_CANDIDATES`](../archive/LOGIC_PROGRAMMING_ADOPTION_CANDIDATES.md). Each row below is a candidate of theirs that is still open and does not need a solver, with its state on `origin/develop` `3a4b8df9ab`. The archived file keeps the argument. Nothing here is adopted, and nothing here has a release; [`ROADMAP`](../ROADMAP.md) names the ones it places. "Walk" means the verifier's walk over a body (`src/verifier/vc.yo`), which the kernel path keeps.

| Id | Candidate | State today | Rides on, or owner |
| --- | --- | --- | --- |
| Ada §3.1 | An unreachable `panic` as an obligation | The dead-path fix landed (#1764); the obligation is not built and its question was never filed | trap-freedom at K6: [`the overflow question`](../../issues/questions/2026-10-14-overflow-trap-freedom-as-a-default-obligation.md) |
| Ada §3.3 | Loop frame facts for writes that only touch an index | Not built (walk) | none |
| Ada §3.4 | `contract_cases(...)` | Not built | none |
| Ada §3.5 | A ghost mathematical integer and its lemmas | Not built; now a question of the kernel's `Nat` and `Int` | PROOF_KERNEL §9; RATTLE RA17 |
| Ada §3.8 | A mandatory reason on `ghost(assume(...))` | Not built | F\* F15 |
| Ada §4.1 | Executable refinements | Not built; its question was never filed | WHILEY_WHY3 WH1 |
| Ada §4.2 | `x.narrow(T)`, `x.truncate(T)` | Not built (integer `TryFrom`/`TryInto` landed, #2541) | LANGUAGE_FEATURE_CANDIDATES N9 |
| Ada §4.3 | `type_invariant` at the `_` boundary | Not built | AENEAS_VERUS AV10; RATTLE RA9; WHILEY_WHY3 WY7 |
| Ada §4.5 | A static check for a blocking call inside `io.async` | Not built | KOTLIN K6; SILK SK1 |
| Ada §5.1 | A restriction set over a package's whole import closure | Not built | none |
| Ada §5.2 | One catalogue of residual assumptions | Not built | the assumptions manifest (ROADMAP, v0.3.1) |
| Ada §5.3 | A corpus of verified algorithms, `by_example` | Not built | none |
| Ada §5.5 | Branch coverage at `cond` and `match` | Not built | none |
| F\* F1 | Refinements flow into binders, results and fields | Not built: only a refined parameter is checked, at the call | WHILEY_WHY3 WH2, WH3 |
| F\* F2 | Ghost struct fields and ghost parameters | Not built (only ghost locals) | none |
| F\* F6 | `opaque` and `reveal` on a transparent function | Not built | none |
| F\* F7 (i) | A recursive `logic` function unfolds a bounded number of times | Not built; a question for K5's search | DAFNY DA2 |
| F\* F8 | An inferred default `decreases` | Not built | none |
| F\* F9 | A clause that is a `&&` is split into `ensures#N.k` | Not built | none |
| F\* F12 | An arithmetic canonicalization pass | Not built; a K5 pass | PROOF_KERNEL K5 |
| F\* F15 | `ghost(assume(P))` while a proof is being developed | Not built | Ada §3.8 |
| Lean LE1 | Lemma search on an unproven goal, `--suggest` | Not built; meaningful from K5 | PROOF_KERNEL K5 |
| Lean LE6 | A lint over the lemma library's index | Not built (`std/spec` has two files) | PROOF_KERNEL §9, T1 |
| Lean LE7 | "Try this": a suggested proof step the author can paste | Not built | PROOF_KERNEL §9, T2-lite |
| Lean LE8 | Count the obligations closed by evaluation alone | In part: a `folded` counter exists in the driver | PROOF_KERNEL K2's `decide` |
| K L1 | Obligation ids that stay the same across edits | Not built (the re-query half lapsed) | none |
| K L3 | A conformance corpus for std's trusted contracts | Not built | generated inputs (ROADMAP, v0.3.2) run every std contract |
| LP3 | `owed()`: an unwritten body is a stated state, not a `panic` stub | Not built; question open: [`a contract whose body is a panic stub`](../../issues/questions/2026-11-21-a-contract-whose-body-is-a-panic-stub-passes-yo-verify-strict.md) | none |
| LP4 | One goal table for trait obligations | Not built; parked by the study with a trigger | none |
| LP5a | A manual section on the compile-time search pattern | Not written; the bug that gated it is fixed: [`a comptime assert over a promoted call`](../../issues/fixed/2026-11-22-a-comptime-assert-over-a-promoted-call-in-a-function-body-accepts-a-false-condition.md) | none |

## What threads share (2026-12-31, issue #3021; no release)

No clause speaks of what a thread sees of another's work. Safe code has no data race, by `Send` and `Sync`, and a proof is about one call in one
thread: it takes nothing for granted about a place that another thread may write (`tests/prove-yir/shared.yo`). Two rows of
[`VERIFICATION_COVERAGE`](../reference/VERIFICATION_COVERAGE.md) are what is missing: THR-1, what is known of a value that `join` returns, and
THR-2, what holds of the data that a lock guards.

- **THR-1 is the small one, and the first fixture.** The closure that a thread runs has a body, so an `ensures` of the function it calls could be a
  fact about what `join` gives. It needs no new logic, only a contract on a closure (FUN-3).
- **THR-2 needs a clause and a logic.** The usual form is an invariant of the lock: whoever takes the lock may assume it, and whoever releases it has
  proved it. RustBelt and Iris are the work to start from, and Rattle's rule in the same line: "under threads memory changes hands only through a
  release and an acquire" ([`RATTLE_ADOPTION_CANDIDATES`](RATTLE_ADOPTION_CANDIDATES.md) §3). Atomics come after locks.
- **Trigger:** S7 is done, or a program of ours has a bug between threads that such a clause would have caught. Until then a check inside `with_lock` is the
  way to state it: it runs while nobody else writes.
