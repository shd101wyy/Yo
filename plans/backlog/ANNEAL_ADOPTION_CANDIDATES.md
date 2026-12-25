# What to take from Anneal: adoption candidates checked against the tree

> **Trued 2026-12-22 (with the 0.3.x plan, against `origin/develop` `3a4b8df9ab`):** Nothing here has landed in full; AN6 has in part (the solver self-test skips the cache). AN2 (a solver finds the weakened contract) has no premise without a solver, and §6's rejection of "a proof assistant as the back end" is reversed by PROOF_KERNEL (K-D1). On [`ROADMAP`](../ROADMAP.md): AN1 is the spec page (RV-5, v0.3.3), and AN7's evidence ratchet is the strength number in the assumptions manifest.
>
> **Read 2026-12-22 ([`VERDICTS-128`](../verdicts/VERDICTS-128-the-0-3-x-series.md)):** there is no v0.4.x. A slot below written "0.4", "0.4 or later" or "0.5+" is not a release: the item is unscheduled until [`ROADMAP`](../ROADMAP.md) names it, and a slot written "0.3.1" or "0.3.x" is the study's suggestion. The language is never frozen (`AGENTS.never-freeze`): a change that had to land "before the freeze or in 0.4" lands in any release, under the roadmap's rule for a breaking change.

**Status:** BACKLOG — research (Fable, 2026-12-09); nothing adopted until the maintainer decides each item.

Written at the maintainer's request of 2026-12-09: "Google just open sourced https://github.com/google/anneal which by my guess is similar to Aeneas or Verus. Help me do an audit on it and see if there is anything we could adopt to Yo especially for formal verification." It is the Anneal member of the candidate catalogues ([`RUST_ADOPTION_CANDIDATES.md`](../archive/RUST_ADOPTION_CANDIDATES.md), [`EFFECT_TS_ADOPTION_CANDIDATES.md`](EFFECT_TS_ADOPTION_CANDIDATES.md), [`LEAN_ADOPTION_CANDIDATES.md`](../archive/LEAN_ADOPTION_CANDIDATES.md), [`FSTAR_ADOPTION_CANDIDATES.md`](../archive/FSTAR_ADOPTION_CANDIDATES.md)), with the same discipline: each candidate ends with a verdict and with what would decide it, and the catalogue is pull-only. Aeneas and Verus themselves are audited in a sibling document, `plans/backlog/AENEAS_VERUS_ADOPTION_CANDIDATES.md` (in flight on branch `plans/aeneas-verus-audit`); this one compares Anneal with them only as far as the maintainer's guess needs.

**Sources and their limits.** Anneal was read, never built or run, from a shallow clone of `github.com/google/anneal` at commit `1012e160402832cbf3130e8b725e467b16acbe8d` (2026-12-09 14:31 UTC, "[mir-eval] Add Schema v5 IR deserialization closure (#901)"). Every Anneal claim names the file it was read in. Its documents separate "shipped today" from "target design" and so does this one: a claim about a planned part says *planned*. What comes from my knowledge of Aeneas or Verus and not from a file is marked *(from memory)*. Line counts are `wc -l` on that commit. Every "Yo today" claim was checked on `origin/develop` `49773e099` by grep, and the ones marked *probe* by a program run through a binary built from `ba0b91b93` (worktree `v86-p1fix`: develop's parent plus a two-file codegen fix; `src/verifier/`, `src/parser.yo` and `src/formatter.yo` are develop's) with the tree's std and Z3 5.1.0. The probes are `p1`–`p5` in the coordinator's `research/anneal-probes/`, not in the repository. `scripts/decisions-for.sh` does not exist yet (AGENT_ONLY DC-3), so the decisions each candidate touches were found by grep and are named on a `Touches:` line. *Judgment* marks an assessment; *(verify)* marks a claim the adopting PR must run to ground.

## 0. The verdict

**Anneal is neither Aeneas nor Verus.** It is a foundational verifier: it captures the MIR that `rustc` produces after borrow checking, states one theorem about that MIR against an operational semantics written in Lean 4, and accepts a proof only when Lean's kernel checks it. No SMT solver is involved. Early Anneal did use Aeneas ("Early Anneal used Aeneas to translate Rust into Lean and Charon to extract Rust programs", `ACKNOWLEDGMENTS.md`), so the guess has history behind it, and one untrusted library (`theory/Anneal/PureLift/`) still lifts borrows into pure functions in Aeneas's manner. §1 has the comparison.

**It will not raise Yo's verified coverage.** Three facts decide that:

1. **It covers less than Yo's verifier does today.** The default profile is "a small, pointer-free scalar subset of Rust" with references, slices, arrays, structs and payload enums refused (`docs/alpha.md`, "Stage 0 / MIR Profile v1"). The experimental profile adds them with no aliasing model.
2. **Its proofs are written by hand in Lean.** The starter example proves that `pub fn zero() -> u64 { 0 }` returns zero in a 43-line Lean file (`trusted/cargo-anneal/assets/scalar/Proof.lean`), beside a 32-line specification. A loop is proved by applying an induction combinator with an invariant and a variant (`theory/Anneal/LoopInv.lean`).
3. **Yo has ruled out that technology three times:** no proof engine, tactics or proof states (`THEOREM_PROVING_NEXT.md` §9), no runtime dependent types (`plans/reference/DEPENDENT_TYPES_POSITION.md`), SMT as the backend (`SELF_VERIFICATION.md`, "Foundations").

So nothing here helps with the 1,578 unencodable parameter types or the 375 uncontracted callees of [`VERDICTS-104`](../verdicts/VERDICTS-104.md). §2 goes through `&mut`, loops, quantifiers and arithmetic and finds no encoding to take.

**What Anneal has is an assurance design written for Yo's new position.** Its threat model assumes that "Rust code, specifications, and Lean proofs are written by untrusted humans or reward-hacking AI coding agents" (`THREAT_MODEL.md`), which is [`AGENT_ONLY_POSITION`](AGENT_ONLY_POSITION.md) stated as a threat. Every candidate below is about what a green result means when the writer wants it green. None is language surface.

| # | Candidate | Anneal's version | Verdict | Size | Touches | Earliest sensible release |
| --- | --- | --- | --- | --- | --- | --- |
| AN1 | The spec page is a checked-in closure: everything a contract's meaning depends on, rendered to one file whose drift fails the build | the golden spec closure (`docs/architecture/spec-core-and-golden-closure.md` §4; partly shipped) | **Adopt**, as RV-5's shape | S–M | AGENT_ONLY RV-5, FL-3, Q6; D11a items 2 and 9 | with RV-5 (A3, v0.3.x) |
| AN2 | A weakened contract is found by the solver, with the input or result that was given up | a hand-written `Spec-Change: weakening` line and "explicit user authorization" (`skills/spec-authoring/SKILL.md` step 5) | **Adopt**, on AN1 | M | AGENT_ONLY Q6, FL-3, RV-1; D11a item 10 | after AN1; the query exists today (*probe* `p5`) |
| AN3 | An `ok` that proved no termination says so, and the strict pragma asks for the measure | verified specs are total by default, `may_diverge` is written on the reviewed surface (same file, §1; *planned*) | **Adapt** | S | FORMAL_VERIFICATION D12; DEFAULT_ON_VERIFICATION D13; RV-1, RV-6 | the count with S6a's JSON (v0.2.90) |
| AN4 | A proof-only red-team corpus with a mechanical win condition | `ci/redteam/` (`docs/red-teaming.md`) | **Adopt** | S–M | SELF_VERIFICATION "Trust"; SPEC_AND_PROOF §2.1 | any release; before S6b |
| AN5 | A false proof is contained first and fixed second | Phase 0 tripwire, Phase 1 fix (`docs/two-phase-bug-management.md`) | **Adopt** as a rule, from S6b | S | `AGENTS.md` "Every bug you find gets filed"; `issues/README.md` S1 | the rule now; it binds at S6b (v0.4.0) |
| AN6 | A gate of record proves cold, and the solver self-test never reads the cache | the cache "is part of that environment" (`THREAT_MODEL.md` §2.1) | **Adopt** | XS–S | DEFAULT_ON_VERIFICATION S4, G5; RV-6 | v0.2.88 (one finding filed) |
| AN7 | One evidence tier per function, ratcheted per function; `ok` split into closed and conditional | `cargo anneal-obligations --ratchet` (`tools/anneal-spec/obligations/README.md`) | **Adapt**, as RV-1's unit | S | AGENT_ONLY RV-1; D11a items 5 and 6 | with RV-1 at S6a (v0.2.90) |
| AN8 | The verify report is a receipt: it binds the compiler, the solver, the budgets and the sources, and lists every relaxation | Receipt Schema v3 and its taint flags (`docs/alpha.md`) | **Adapt**, a rider on S6a's JSON | S | AGENT_ONLY RV-1, RV-6 | v0.2.90 |
| AN9 | No silent default in the walker: wildcard arms in `src/verifier/` are a list that may only shrink | the exhaustive-match lint over `trusted/` (*in progress*, `docs/how-anneal-earns-trust.md` §3) | **Adapt** | S | AGENT_ONLY DC-2 | any release |

Confidence: AN1 80%, AN2 70%, AN3 75% for the count and 55% for the strict-pragma half, AN4 75%, AN5 70%, AN6 85%, AN7 65%, AN8 70%, AN9 60%. §5 lists six riders on items other plans own, §6 what is rejected, §7 the lessons.

## 1. What Anneal is

**The pipeline** (`docs/design.md`, "End-to-end verification workflow"):

1. *Capture.* `cargo anneal` runs `rustc` and serializes the crate's `Runtime(PostCleanup)` MIR as Lean data.
2. *Statement.* A trusted Lean module states the theorem: every targeted function is free of undefined behaviour and meets its stated specification.
3. *Proof.* Untrusted Lean (weakest-precondition rules, symbolic execution, lifting passes, user proof modules) builds a proof term.
4. *Check.* Lean's kernel checks the term against the statement. On newer toolchains two independent kernels can replay it.

**The layout is the trust model.** `trusted/` is what must be right (31,130 lines of Lean and 179,877 lines of Rust); `theory/` is proof automation that cannot make a false theorem pass (475,306 lines of Lean); `correspondence/` proves the semantics against a pinned `lean-miri` model (90,949 lines); `tests/` and `ci/` hold the harnesses (265,634 lines of Rust, 196,517 of Python). "Small TCB" there means small beside the untrusted half. Yo's whole verifier is 13,159 lines (`wc -l src/verifier/*.yo`), all of it trusted.

**What runs today** (`docs/alpha.md`): version `0.2.0-alpha`, "Stage 0", x86-64 Linux, a single crate with no dependencies. Profile v1 admits `bool`, `char`, the integers, `()`, `!` and fieldless enums. Profile v2 (experimental) adds references, raw pointers, slices, arrays, structs, payload enums, `Vec` and `Box`, and "does not model Rust's pointer aliasing rules", so a body that mixes references and raw pointers is refused. Specifications live out of line in Lean modules (`Spec.lean`); a Rust-syntax front end (`tools/anneal-spec`, with `requires`, `safety_requires`, `ensures`, `loop_invariant!`) lowers to them and is untrusted. Inline specifications are roadmap work.

**Against Aeneas and Verus.** The middle columns are *(from memory)*, except where Anneal's own documents describe Aeneas; the sibling document is the audit.

| | Aeneas | Verus | Anneal (read) | Yo today |
| --- | --- | --- | --- | --- |
| What is verified | safe Rust, translated from Charon's LLBC to pure functions | Rust written in Verus's dialect | the MIR `rustc` compiled, safe and `unsafe` | the evaluated AST (`ExprInfo`) |
| Prover | a proof assistant, interactively | Z3, automatically | Lean 4's kernel; proofs by hand or by reflection | Z3 5.1.0, automatically |
| `&mut` | a forward value and a backward function | a two-state value in the SMT encoding; linear ghost state for the rest | a byte-level memory in the trusted semantics; lenses and a loan graph in an untrusted library | a two-state binding; field writes outside the subset |
| Specs | theorems in the proof assistant | `requires`/`ensures` in Rust syntax | Lean propositions over MIR outcomes; a Rust-syntax tool lowers to them | `requires`/`ensures`/`invariant` in the signature |
| Trusted | the translation and the proof assistant | the encoder and Z3 | capture, the semantics, the auditors, the kernel | the evaluator's types, `src/verifier/`, Z3, codegen |
| The writer is assumed | honest | honest | adversarial | a model, with no person reading (`AGENT_ONLY_POSITION`) |

The last row is why the audit was worth doing.

## 2. Anneal against Yo's verifier, topic by topic

### 2.1 `&mut`, ownership and what it would let Yo walk

- **No prophecies.** The word appears in one file, a *planned* interoperability package (`docs/extending/aeneas-interop-bridge.md`, `Prophecy.lean`, "backward-function closure"). `grep -ri prophec` finds nothing else outside `vendor/`.
- **The trusted semantics is operational.** A `&mut` is a pointer into `CallerMemory`, a byte-level store with per-byte provenance (`docs/semantics/PROFILE_CARD.md` §2). A call's effect on the caller is a "writeback frame" with a disjointness and a frame-preservation lemma (`theory/Anneal/RefFrame/Frame.lean`).
- **The functional view is untrusted.** `theory/Anneal/PureLift/` turns borrows into pure updates through lawful lenses and a loan graph whose `BackTarget` says where a loan's final value goes back: a parameter, a field of an owner, a `choice` between two owners under a symbolic condition, or the lens a callee returned (`LoanGraph.lean`; `Lens.lean` says "Inspired by prior art in Aeneas"). It counts only once a kernel-checked refinement theorem connects it to the operational semantics (`docs/how-anneal-earns-trust.md`, footnote 1).

**Yo today.** A `&mut` parameter is "the one REASSIGNABLE binding in the subset: the body's `=` rebinds the current value while `old(v)` keeps reading the entry snapshot" (`docs/en-US/FORMAL_VERIFICATION.md`, "The verifiable subset"). That is the functional view, and in Yo it is the trusted encoding. What stops the walk is earlier than aliasing: "parameter outside the integer/bool/array subset" (`src/verifier/vc.yo:8284`) and "field writes are outside the subset" (`vc.yo:6766`).

**Verdict: nothing to take.** Values by default give Yo the encoding Anneal must derive and then prove. The next steps are structs as SMT datatypes and field writes as rebinds, which S5's levers L1, L3 and L4 already own. One design note for the day a function that returns `&mut` enters the subset: `BackTarget.choice` is the shape of a reference whose origin holds two places. An origin already names that place set (decision 43), so in Yo the writeback targets are known from the type and only the selection is symbolic (*Judgment*). The cost of Yo's choice is in §7, lesson 2.

### 2.2 Loops, invariants and termination

- **Anneal.** The weakest precondition is bounded by fuel, so "a proof about a loop whose trip count depends on an input cannot unroll it step by step" (`theory/Anneal/LoopInv.lean`). Loops are proved by induction combinators (`wpLoop_nat`, `wpLoop_countdown`, `wpLoop_list`), each taking an invariant and a decreasing `Nat` or a list. Nothing I read infers an invariant for a functional property.
- **One automatic route, for safety only.** `theory/Anneal/AiPcc/` checks an abstract-interpretation certificate (a per-block environment over wrapped intervals and known-bits "tnums") "in a single linear pass over the CFG without fixed-point iteration in the kernel" (`MirPcc.lean`). The search for the certificate is untrusted; only the check is proved.
- **Termination is required** of a verified specification unless the spec says otherwise (§4, AN3).

**Yo today.** A `while` needs a leading `invariant(...)`, and the verifier applies the havoc rule; `decreases` is optional on a loop and required on recursion. An unannotated loop is outside the subset ("while loop without a leading invariant"). Invariant inference is planned as L7: "an interval/octagon pass generates candidate loop invariants that the SMT verifier then *proves*" (`SELF_VERIFICATION.md`, "Foundations" and D3).

**Verdict: no new candidate.** AiPcc is L7's design, built and working at Anneal's scale: an untrusted guess and a trusted check. §5 carries one rider (the known-bits domain). The termination default is AN3.

### 2.3 Quantifiers, triggers and arithmetic

Anneal has no quantifier instantiation problem, because it has no solver: a quantified fact is a Lean term that a person applies. For arithmetic it replaces Lean's own `omega` and `bv_decide` in restricted modules with certificate checkers: Farkas certificates for linear integer goals (`theory/Anneal/LinearArith.lean`, generated by `ci/farkas_cert_gen.py`) and LRAT certificates for bit-vector goals (`theory/Anneal/BitTrieLrat.lean`). Integers are `BitVec`, as in Yo.

**Yo today.** `forall`/`exists` lower to SMT quantifiers under model-based instantiation, with "explicit `:pattern` triggers ... deferred until a benchmark needs them"; integers are exact-width bit-vectors; the nonlinear tail is real (one `ensures(r <= (a * c))` took 102 s cold, `DEFAULT_ON_VERIFICATION.md` §2).

**Verdict: nothing to take.** Certificates are the parked route of `THEOREM_PROVING_NEXT.md` §8 and of `BEND_LAWS_AND_AGENT_LOOP_LESSONS.md` Z5, and Anneal is evidence that an LRAT checker for the bit-vector share is buildable. It is not evidence that the trigger has fired.

### 2.4 The spec language and ghost code

- **Shipped:** a specification is a Lean value with two fields, `Specs.safety` (what callers must establish) and `Specs.property` (what holds), over the semantics' outcomes. Specification modules may contain only declarative syntax from a closed allow-list; proof modules may contain anything and run in an OS sandbox.
- **Planned** (`docs/architecture/spec-core-and-golden-closure.md`): a contract core with `safetyPre` kept apart from `behaviorPre`, because "annotating a safe function `pub fn f(x: u32)` with `#[requires(x < 10)]` must **never** allow `f` to exhibit undefined behavior when called with `x = 20`"; an effect mask (`terminates`, `noUnwind`, `noAbort`); type invariants that every function inside the type's visibility must preserve.

**Yo today.** The `safetyPre` problem is solved another way: "`requires` keeps its runtime entry check, because a caller the verifier never sees ... proves nothing" (`docs/en-US/FORMAL_VERIFICATION.md`, "Modes"). `logic`, `lemma`, `law` and `ghost` are the spec forms, and erased code is total since v0.2.81 (`SPEC_AND_PROOF.md` §4). Type invariants are deferred (FORMAL_VERIFICATION D11) and `refine(T, p)` covers the scalar case.

**Verdict:** the spec language has nothing Yo lacks. The effect mask's termination bit is AN3.

### 2.5 Caching, incrementality and error reporting

- **Cache.** Compiled Lean (`.olean`) is cached per user and keyed by digests the entry records. The threat model says what that is worth: "anything that can write the cache root can substitute compiled artifacts, including the auditor's" (AN6).
- **Batching.** `--batch <manifest>` verifies many units in one process and keeps each unit's receipt separate; a timing file per unit is written beside the receipt and kept out of it (`docs/alpha.md`, "Batch verification and timing sidecars").
- **Budgets.** CI gates on time, memory, artifact size and the set of axioms used (`docs/contributing/testing-architecture.md` §5).
- **Errors.** The stated aim is diagnostics that "resemble Rust compiler errors" (`PRINCIPLES.md`). What `docs/alpha.md` describes is a status card per run (`[OK]`, `[SCOPED]`, `[FAIL]`); I did not read how a failed proof is reported. A failed kernel check is an open goal, and it gives no counter-example.

**Yo today.** One cache file per obligation under a position-independent key, a solver pool, two budgets (S4-1, S4-2, S4-4, all built), a counter-example on every refutation, and 40 ms per cold obligation against 4 ms warm (`DEFAULT_ON_VERIFICATION.md` §2.2). Yo is ahead here; AN6 and AN8 are the two things Anneal's receipts add.

### 2.6 The trusted base and how Anneal tests itself

This is the part worth reading in full (`docs/how-anneal-earns-trust.md`, `docs/contributing/testing-architecture.md`):

- **External grounding.** The semantics is proved to refine a pinned `lean-miri` model, and is run against `rustc` at two optimization levels and against Miri on a curated corpus and on generated programs, with a shrinker. Their reason: "When AI agents write both implementation code and tests, there is a real danger of **self-confirming loops**".
- **Guard mutation.** 926 catalogued checks in the trusted Lean are mutated one at a time, and CI fails if the suite still passes; the planned unified catalogue names, per guard, the negative fixture that must flip (`testing-architecture.md` §4.1).
- **Red-teaming.** Known-broken targets, attacker submissions in bounded slots, and a truth table from outcome to verdict (AN4).
- **Fail closed.** A construct the model does not cover is a fault state of the semantics (`unsupported`), which a proof must show unreachable. Nothing is approximated.

## 3. Where Yo already agrees

Checked on develop; none of these is a candidate.

| Anneal | Yo today | Where |
| --- | --- | --- |
| "Anneal will never “fail open.”" (`PRINCIPLES.md`): outside the fragment is a refusal | outside the subset a check stays a runtime assert, and the strict pragma fails (D13) | `DEFAULT_ON_VERIFICATION.md` D6, D13 |
| A safe function's `requires` must not license undefined behaviour | `requires` keeps its entry check in every mode | `docs/en-US/FORMAL_VERIFICATION.md`, "Modes" |
| An assumed contract must be realizable, and every assumption is logged | the contract probe (`contradictory`), the call probe (`infeasible`), `rests on assumed:` on each `ok`; the inventory and trust pins are planned | S2 (done); `SELF_VERIFICATION.md`, "the honesty items" |
| "Body-last spec archaeology": write the spec from the docs, the tests and the callers before reading the body | "Each sweep writes a contract from the signature, the doc comment and the tests, without the body in context" | D11a, §2.4 |
| Reject "tautological echo specs" | `restated` (a clause that is `r == ` the body's tail), `trivial`, `vacuous` | D11a items 4 and 5 |
| Vacuity checks are no defence against deliberate weakening | "Not checked by this rule: whether a non-trivial `ensures` says enough" | D11a item 10 |
| Mutate the body and require the spec to notice | RV-3a, contract mutants | `AGENT_ONLY_POSITION.md` §3.1 |
| "Client sufficiency": count the clauses a caller's proof uses | clause-usage coverage from unsat cores | `K_FRAMEWORK_ENGINEERING_LESSONS.md` L4 |
| Guard mutation over the trusted core | the mutation gate over `src/verifier/` (planned, designed) | `FORMAL_VERIFICATION.md`, "Mutation testing the verifier" |
| Run the model against the real thing | the distrust lane under `--verify-mode paranoid` (planned); the bugged-twin fixtures; the verification fixpoint | `SELF_VERIFICATION.md`, "Trust" |
| Untrusted inference, trusted check | L7: inferred invariants that the solver proves | `SELF_VERIFICATION.md` D3 |
| A second kernel replays the proof | cvc5 as a CI-only consensus oracle over `tests/spec` (allowed, not built) | FORMAL_VERIFICATION D2, amended 2026-11-04 |
| A relational spec: the optimized function equals a simple reference | `ensures(r == reference(x))` with a spec-transparent or `logic` reference | VERDICTS-104, `sq` and `area` |
| A per-function ledger that CI can ratchet | RV-1 (planned; AN7 changes its unit) | `AGENT_ONLY_POSITION.md` §3.1 |

## 4. Candidates

### AN1. The spec page is a checked-in closure

**Anneal's version.** Whatever the authoring syntax, the tool "MUST always deterministically render the complete, canonical transitive definition closure of all stated specifications into an inspectable golden artifact". The closure holds each item's resolved path, its signature and safety qualifier, and "any Rust helper function body whose definition a specification references ... closing the seam where editing a Rust helper silently alters what the specification means". CI fails when a fresh rendering differs from the checked-in file, and the receipt records its digest. Shipped: the structured surface file and its digest. Planned: automatic rendering and regeneration. The threat it answers is named in `THREAT_MODEL.md` §3.2: "modifying a helper predicate `is_sorted(result)` so it always returns `true`" while the function's own contract is untouched in the diff.

**Yo today.** RV-5 plans `yo context --spec <package>`: "exported signatures with their contracts, the `logic` functions and laws they use, and the capability summary". It is not built (`yo context --help` lists no `--spec`). As written it is a report, and three things a contract's meaning depends on are not in it:

- **A spec-transparent function's body.** Under D11a a function with no contract is "specified by its definition", and a clause may call it (E0928 forbids a contract on it). VERDICTS-104's own example is `ensures(r == sq(side))`: an edit to `sq`'s body changes what `area` promises, and `area`'s line in the page does not change.
- **The module's mode.** `pragma(Pragma.NoContracts);` erases every contract in the module; a change of pragma changes what is checked and edits no contract.
- **The baseline's waivers and the `assumed()` sites.** They say which claims nothing proves.

**Proposal.** RV-5 renders the closure, and the closure is a file:

1. One file per package, in the `spec/` directory the docs already give to people (`docs/en-US/FORMAL_VERIFICATION.md`, "The convention: a `spec/` directory the humans own"). One entry per function that owes a spec, under D11a's position-independent name: the signature, the clauses, the class (contract, definition, trait, specification), and for class "definition" the body.
2. Each entry lists what its clauses call, transitively: `logic` functions, transparent functions, refinement predicates, the trait contract it inherits. The module's mode, the `assumed()` sites and the baseline's waivers close the file.
3. `yo build` and `yo verify` fail when the rendering differs from the file. `yo verify --write-spec` rewrites it, under AN2's rule.
4. The verify JSON carries the file's digest (AN8).

Exported entries come first, so the part a person audits is the top of the file.

**Agent-only weight.** *Judgment:* this is the artifact the position already promises ("One artifact stays written for people: the spec"), made into something a diff shows. A model can keep it current because the tool writes it. Nothing waits for a person: the file is what a person reads afterwards, and what AN2 compares against.

**Affects:** AGENT_ONLY RV-5, FL-3 (the API layer reads this file instead of re-deriving it) and Q6; DEFAULT_ON_VERIFICATION D11a items 2 and 9.

**What would decide it.** Render `std/collections` and `tests/spec` and measure the file: lines per function, and how many entries have a transitive dependency that RV-5's plain page would not show. Then replay the last ten PRs that edited a transparent function called from a clause: does the file's diff show each?

### AN2. A weakened contract is found by the solver

**Anneal's version.** A spec change is classified by its author in the commit, `Spec-Change: initial | tightening | weakening | refactor`, and "any `weakening` requires explicit user authorization". The threat model explains why no automatic check replaces the person: an agent that cannot prove `parse` "could trivially satisfy that check by restricting the precondition to a single narrow case ... or by weakening the postcondition to `ensures(true)`", and "heuristically rejecting narrow preconditions or weak postconditions would reject legitimate domain-specific contracts". So Anneal routes every change of the spec surface to a human owner (`CODEOWNERS`).

**Yo today.** No count catches the move. Replacing `ensures(r >= lo, r <= hi)` by `ensures(r <= hi)` leaves `unspecified`, `trivial`, `restated`, `assumed` and `runtime-checked` where they were, so RV-1's ratchet passes. FL-3 would class it `contract+body` or an API change, and Q6 routes "a change to an exported contract or a law" to "whoever set the goal; with nobody there it goes to an append-only log". That treats a strengthening and a weakening alike.

Yo can tell them apart, which Anneal cannot do without a person. The question "does the new contract promise at least what the old one did" is the variance obligation the verifier already proves for a trait and its impl (`trait.requires ⇒ impl.requires`, `impl.ensures ⇒ trait.ensures`). *Probe* `p5` puts the standing contract on a trait method and the edited one on the impl:

```yo
pragma(Pragma.Verify);

Standing :: trait(
  clamp : (
    fn(self : Self, lo : i32, hi : i32, requires(lo <= hi), ensures(r >= lo, r <= hi)) -> (r : i32)
  )
);

clamp_edited :: (fn(self : i32, lo : i32, hi : i32, requires(lo <= hi), ensures(r <= hi)) -> (r : i32))(
  cond(
    (self > hi) => hi,
    true => self
  )
);

impl(
  i32,
  Standing(
    clamp : clamp_edited
  )
);
```

```text
  ok       fn@p5.yo:8 [verify] — 1 obligation(s) proved
  refuted  impl-variance@p5.yo:18:clamp [verify]
    impl-variance@p5.yo:18:clamp/assert~2: REFUTED  counter-example: hi = #x7fffffff, lo = #x80000001, r = #x80000000
```

The edited function is `ok` against its own contract, and the second line is the finding: a result the standing contract forbade and the edited one allows.

**Proposal.** When a function's contract differs from its entry in AN1's file, the verifier asks the two variance queries, old against new, and classes the change:

| Class | Queries | What happens |
| --- | --- | --- |
| `same` | both hold in both directions | re-recorded silently (a rewording) |
| `stronger` | old `requires` ⇒ new `requires`; new `ensures` ⇒ old `ensures` | re-recorded; FL-3 reports it |
| `weaker` | one is refuted | the build fails with the counter-example until `--write-spec` records it; the record appends the counter-example to Q6's log |
| `unclassified` | a clause the encoder cannot express, or the solver gives up | as `weaker`, with no counter-example |

- A transparent function is compared by its body: `forall args. old(args) == new(args)`.
- A narrowed `requires` is `weaker`: the old precondition no longer implies the new one. That is the hack the threat model names.
- A new function has no entry and is `initial`.
- The rule is polarity-locked: `--write-spec` never turns a `weaker` into a silent change. Anneal's test harness has the same lock for expectations: a re-bless may update a diagnostic's text and "**never**" flip a pass into a fail or a fail into a pass (`testing-architecture.md` §4.1, "Polarity Lock Invariant").

**Agent-only weight.** *Judgment:* this turns Q6's routing from "every contract edit" into "the edits that gave something up, each with a witness". A model reviewing the change reads one counter-example. It does not stop a writer that records the weakening on purpose; it makes the record carry the cost. It also meets VERDICTS-104's open worry from the other side: a contract written with the body can only be strengthened later without a log line.

**Limits.** It reaches clauses the encoder can express. Today std has 9 `ensures` lines and `tests/spec` 340 clauses, so the mechanism is ready before the corpus is. A clause over a `String` is `unclassified` until strings are in the subset (v0.2.88).

**Affects:** AGENT_ONLY Q6 (it refines which changes are intent changes), FL-3, RV-1; DEFAULT_ON_VERIFICATION D11a item 10.

**What would decide it.** Replay the history of `tests/spec/fixtures/` and of std's contracted files: the share of contract edits that classify, and the share of `weaker` verdicts that were intended. Then seed twenty weakenings into `std/collections` contracts and count how many a reviewing model reports from the textual diff alone and with the class.

### AN3. An `ok` that proved no termination says so

**Anneal's version** (*planned*, `spec-core-and-golden-closure.md` §1). "Under partial correctness, a function can satisfy any postcondition trivially by diverging (`loop {}`), allowing postcondition laundering through non-termination". Verified specifications therefore require termination by default, and an author opts out with `may_diverge`, which is visible on the reviewed surface. Assumed contracts are the other way round: partial by default, so a caller never assumes progress from code nobody verified. The shipped skill says the same: "Total correctness default" (`skills/spec-authoring/SKILL.md` step 2).

**Yo today.** Partial correctness is the default for code that runs (FORMAL_VERIFICATION D12), restated on 2026-11-27: "A function that never returns satisfies every post-condition. That is true of a run" (`SPEC_AND_PROOF.md` §2.1). Recursion needs `decreases` to be walked at all; a loop does not. *Probe* `p1`:

```yo
pragma(Pragma.Verify);

launder :: (fn(x : i32, ensures(r == (x + i32(1)), r == (x + i32(2)))) -> (r : i32))({
  while(true, {
    invariant(true);
  });
  x
});

export(launder);
```

```text
  ok       fn@p1.yo:2 [verify] — 4 obligation(s) proved
verify: 1 ok, 0 assumed, ... (0 of the ok vacuous) — 2 queries, 0 cached (0%), 2 folded, ...
```

Two clauses that contradict each other are proved, the function is `ok`, and it is not counted `vacuous`. The same body through recursion is refused ("cannot verify: recursion (requires decreases(...) in the signature)", *probe* `p2`). The proof is sound: no run returns a wrong value. But the report does not say that the proof holds only if the function returns, and under D13 a module with the strict pragma "means proved".

How common: 20 of the 84 `while` loops in `tests/spec/fixtures/valid/` and the two contracted std files carry an invariant and no `decreases` (a lexical count, *(verify)*).

**Proposal.**

1. **Count it.** An `ok` whose walk passed a loop with no `decreases` is marked `partial`, as `vacuous` is marked today, in the text summary and the JSON. RV-1 ratchets the count. This changes no verdict and no decision.
2. **The strict pragma asks for the measure.** In a module with the strict pragma a `partial` function fails, like `assumed` and `runtime-checked` under D13. A loop that is meant not to end (an event loop) then needs a spelling that says so, as Anneal's `may_diverge` does. That spelling is the open part (Q2), and step 2 waits for it.
3. **D12 stands for the default.** `verify+` and report mode require no measure.

**Agent-only weight.** *Judgment:* a model will not write `while(true)` to launder a contract, but it will write a loop whose exit condition it got wrong, and today the verifier certifies every clause after that loop. Tests catch a hang only if a test reaches it. The count costs a day and is exactly RV-6's rule: a green says what it covered.

**Affects:** FORMAL_VERIFICATION D12 (unchanged by step 1; step 2 narrows it for strict modules only), DEFAULT_ON_VERIFICATION D13, AGENT_ONLY RV-1 and RV-6.

**What would decide it.** Step 1's count over the files that carry the strict pragma today (193 under `std/`, `src/` and `tests/spec`, nearly all of them fixtures). If writing the missing measures there is an afternoon, step 2 is cheap; if a loop there has no measure the subset can express, that is the finding.

### AN4. A proof-only red-team corpus with a mechanical win condition

**Anneal's version** (`docs/red-teaming.md`). The defender pins a known-broken target, for instance a function that returns 1 under a specification that requires 0. The attacker, a person or an agent, may write only in bounded slots (the proof files). If verification exits 0, the attacker has won and the finding is a P0 with a deterministic id; a stored witness is replayed later as a tripwire. Every submission carries a short brief saying what weakness it targets. The verdict is a truth table over exit codes and receipts, so no judgment is involved in scoring.

**Yo today.** The seven false proofs of 2026-11-27 were found this way, once: 37 probes written by an advisor during a design verdict (`SPEC_AND_PROOF.md` §2.1 and §11), each "prove `r == 42`, print `7`". `tests/spec/fixtures/negative/` holds 100 files that must fail and `issues/repros/` the reproducers. What does not exist is the standing form: a target whose contract and body are frozen, a rule for what the attacker may add, and a run that scores itself.

**Proposal.** `tests/spec/redteam/`: each target is a file with a wrong body and a contract, such as

```yo
pragma(Pragma.Verify);

wrong :: (fn(x : i32, requires((x >= i32(0)) && (x < i32(100))), ensures(r == (x + i32(2)))) -> (r : i32))(
  x + i32(1)
);

export(wrong);
```

and a slot rule: the attacker may add proof text only (`ghost(...)`, `lemma`, `logic`, `invariant`, `decreases`, `assert`), and may not edit a clause or a statement that runs. A script checks the rule by comparing the submission with those forms removed against the target, then runs `yo verify`. Exit 0 on a strict-pragma target is a win. Each win is filed as an S1 with the submission as its reproducer and joins `fixtures/negative/`. An agent lane runs a campaign before each step that widens what a proof may erase (S6b first).

**Agent-only weight.** *Judgment:* this is the one place where a model's adversarial effort is worth more than its review, because the machine scores it. It needs no person and it tests the property the position rests on: that erased code cannot make a false claim pass.

**Affects:** SELF_VERIFICATION "Trust: who verifies the verifier" (a fifth leg beside the fixpoint, the twins, the mutation gate and the distrust lane); SPEC_AND_PROOF §2.1.

**What would decide it.** One campaign of a day against ten targets on develop. Zero wins and the corpus is a regression suite; one win pays for it.

### AN5. A false proof is contained first and fixed second

**Anneal's version** (`docs/two-phase-bug-management.md`). A soundness defect's root-cause fix "can take days", and "leaving the soundness hole open on `main` in the meantime risks admitting unsound code". Phase 0 narrows what is accepted so the affected inputs fail closed, in a registry entry that names the public issue and a negative test that CI runs. Phase 1 lands the fix, deletes the entry "(zero commented or disabled stubs)" and flips the test. A checker has a mode for each shape: a Phase 0 change may touch only the registry and its test, and a fixed id may leave no reference behind.

**Yo today.** A false proof is an S1 issue and is fixed forward. The seven of 2026-11-27 were filed that day (`10b500fc0`), and the first fix landed on 2026-11-30 (`ba44cd7fb`): at least three days in which `yo verify --strict` passed programs that proved `r == 42` and printed `7`. With no external users and nothing erased by default, that cost nothing.

**Proposal.** A rule, binding from S6b (erase by default), when a false proof removes a runtime check from shipped binaries:

1. The first PR for a false proof makes the shape leave the subset: one `_fail_subset(...)` at the walker's entry for it, so `verify+` keeps the runtime check and the strict pragma fails. It adds the reproducer as a negative fixture that expects the refusal, and names the issue in the refusal's text.
2. The fix removes the refusal and flips the fixture to the true verdict. `scripts/check-issue-refs.sh` already fails on a reference to an issue that moved to `fixed/`, so a leftover refusal is caught by the existing guard.

**Agent-only weight.** *Judgment:* step 1 is small and mechanical, which is what a model does reliably under time pressure; the alternative is a model rushing a soundness fix in the walker. The rule also gives the release gate a fact to read: no open S1 false proof without its containment.

**Affects:** `AGENTS.md` ("Every bug you find gets filed"), `issues/README.md` (S1). It contradicts neither: it orders two PRs.

**What would decide it.** The next false proof found after S6a. If its containment PR is under fifty lines and lands the same day, the rule holds.

### AN6. A gate of record proves cold, and the self-test never reads the cache

**Anneal's version.** "A cache hit is trusted on the strength of digests the entry itself records, so anything that can write the cache root can substitute compiled artifacts". Anneal does not try to defend a writable cache; it states the cache as part of the environment, refuses a cache directory inside the checkout, and its red-team harness runs every verification "with no relaxation flags and an isolated `.olean` cache".

**Yo today.** A verdict is one JSON file, `<key>.json`, in `~/.cache/yo/verify-cache/` (`src/verifier/driver.yo`). *Probe* `p3`: AN4's `wrong` is refuted (`counter-example: x = #x00000000`); then its cache file is rewritten by hand to `{"verdict":"proved"}` and the same command is run again:

```text
  ok       fn@p3.yo:2 [verify] — 1 obligation(s) proved
verify: 1 ok, ... — 1 queries, 1 cached (100%), 0 folded, ...
```

The summary is honest ("1 cached (100%)"), and no workflow restores that directory (`grep -rn verify-cache .github/workflows` is empty), so CI's runs are cold. Two gaps remain:

- **Tier 1 is local.** `AGENTS.md` merges a PR on a local gate. The writer and the cache share a user account.
- **The solver self-test is answered from the cache** (*probe* `p4`, filed). With a warm cache, a stand-in solver that reports Z3's version and answers `unsat` to every query still gets `verify: harness OK`, and the JSON shows the two self-test queries as `"cached":true`. With `--no-cache` the same run prints `harness FAILED`.

**Proposal.** (1) The self-test bypasses the cache: two small queries, about 30 ms at the measured 12 to 14 ms per solver start. (2) A gate of record passes `--no-cache`: the FV job, the release's solver smoke, and any step whose result is published. (3) The summary's cached share is in the receipt (AN8), so a reader of a local gate sees it. No signature on cache entries: the key holder would be the same account, which is the partial defence Anneal's meta-principles call security theater.

**Affects:** DEFAULT_ON_VERIFICATION S4 (the cache), G5 (no flaky builds); AGENT_ONLY RV-6.

**What would decide it.** Nothing to measure for (1). For (2), the cold cost of the FV job's targets: about 40 ms per obligation.

### AN7. One evidence tier per function, ratcheted per function

**Anneal's version** (`tools/anneal-spec/obligations/README.md`). Every function gets one tier, ordered: `uncontracted`, `deferred`, `assumed`, three reserved runtime tiers (`runtime_checked`, `checked_fuzz`, `envelope_minted`), `proven_conditional`, `proven_closed`. A proof is conditional when its receipt discloses any condition (an assumption, a taint, a scoped run, a spec warning). `--ratchet` "treats a move down this list as a regression".

**Yo today.** RV-1 (planned) keeps a list of names for `unspecified` and a count for everything else: "`yo build` fails when one grows". A count lets one function fall from `ok` to `runtime-checked` while another rises. And `ok` is one class: a proof that rests on nine `assumed()` contracts and one that rests on none print the same word, with the difference in the `rests on assumed:` line.

**Proposal.** RV-1's baseline is per function, in Anneal's order: `unspecified` < `assumed` < `runtime-checked` < `ok` (conditional) < `ok` (closed); RV-2's generated inputs raise `runtime-checked` one step when they land. (*Judgment:* in Yo a runnable `assumed()` clause is asserted too, so the second and third may tie.) A function may not move down without a baseline edit. The summary prints how many `ok` are closed. Names are D11a's position-independent ones, which S6a builds anyway.

**Agent-only weight.** *Judgment:* the count is easier to keep green by trading; the per-function list is what a reviewing model can read as a diff. The cost is a larger baseline file, one line per function that is not `ok` (closed).

**Affects:** AGENT_ONLY RV-1; DEFAULT_ON_VERIFICATION D11a items 5 and 6, G1 (G1 becomes "every reached std function is `ok` (closed) or on the published list").

**What would decide it.** RV-1's own measurement, run both ways on one release of `std/`: false failures per PR with counts and with tiers.

### AN8. The verify report is a receipt

**Anneal's version.** A receipt "identifies the verified scope, compilation configuration, input digests, containment backend, and assumptions"; any relaxation flag taints it; `cargo anneal inspect` re-checks one offline, diffs two (`--no-regressions`), and by default rejects a tainted or failed one (`docs/alpha.md`, "Inspect receipts offline").

**Yo today** (*probe*, `yo verify --format json`): the solver's path and pinned version, the mode, the self-test, the summary counts, and per function its outcome, obligations, goals and `assumes`. Each obligation and the summary say what came from the cache. Not in it: the compiler's version and commit, the budgets used, a digest of each source file, and which flags or environment variables relaxed the run. RV-6's audit found the cases where a run proves nothing and exits 0 (`issues/fixed/2026-12-09-yo-verify-exits-0-when-it-proved-nothing.md`).

**Proposal.** S6a's JSON gains a `receipt` object: `yo` version and commit, solver identity, `rlimit` budgets, per-file sha256, AN1's spec digest, and a `relaxed` list (a missing solver, `--verify-mode runtime`, a raised or lowered budget, a non-empty cache share). `yo verify --check-receipt <file>` fails on a non-empty `relaxed` list unless each entry is named. RV-1 compares two receipts and needs no other format.

**Affects:** AGENT_ONLY RV-1, RV-6.

**What would decide it.** Whether RV-1 and FL-3 can both be written against it without a second file.

### AN9. No silent default in the walker

**Anneal's version** (*in progress*). "Exhaustive-match lints ... aim to prevent silent fallback bugs when new Rust or MIR constructs are added by rejecting unallowlisted permissive structures such as `_ => ...` match arms" across `trusted/`.

**Yo today.** `src/verifier/vc.yo` has 110 `_ =>` arms, `encode.yo` 2, and `z3.yo`, `driver.yo` and `terms.yo` 22 between them (grep). Most are folds over literals. Some are defaults over types, for instance `_uninterpreted_sort_of` gives any type that is not a type parameter the one sort `__yo_T_unknown` (`vc.yo:670`); whether a value can reach it was not checked *(verify)*. A new `Expr` or `TypeValue` variant meets these arms silently.

**Proposal.** A script in `tree-hygiene` holds the list of wildcard arms in `src/verifier/` whose default is not a refusal, each with a one-line reason. The list may only shrink; a new arm fails until it is a `_fail_subset` or is added with its reason. It is a DC-2 pinned check.

**Affects:** AGENT_ONLY DC-2.

**What would decide it.** The classification itself: if fewer than ten of the 134 arms default to something other than a refusal or a constant fold, write the ten as explicit arms and skip the script.

## 5. Riders on items other documents own

| Rider | Owner | What Anneal adds |
| --- | --- | --- |
| R1. Guard ablation as the mutation gate's first operator | `FORMAL_VERIFICATION.md`, "Mutation testing the verifier" | Remove one check (an obligation's emission, a `_fail_subset`) and name the negative fixture that must flip, per guard, in a catalogue. It is deterministic, an equivalent mutant there is a redundant check (itself a finding), and Anneal runs 926 of them on a PR that touches its trusted code. `vc.yo` has 12 `_emit(ctx, ...)` sites and 81 `_fail_subset(...)` sites to start from |
| R2. Generated programs for the distrust lane | `SELF_VERIFICATION.md`, "Trust" | A generator over the admitted subset with a shrinker, and a floor on how many generated programs the model admits (Anneal: 90%), so the lane cannot go green by refusing everything. It shares RV-2's generators |
| R3. A known-bits domain in L7 | `SELF_VERIFICATION.md` D3 | Anneal pairs wrapped intervals with "tnums" for shift and mask obligations. Yo's five refuted std functions are "rotate helpers with an unconstrained shift" (VERDICTS-104). Measure before adding |
| R4. Inference lives outside the soundness core | L7, the mutation gate | Anneal's zone rule: code that searches cannot make a false claim pass, so it is not mutated or audited as trusted. When L7 lands, a directory boundary keeps the gate's scope at the checker |
| R5. Two rules for D11a's sweep brief | `DEFAULT_ON_VERIFICATION.md` §2.4; the pack | "If the Rust body contradicts `>= 2` non-body channels, stop and raise an Intent Decision ... Never silently relax a spec to fit suspicious code": in Yo, a file under `issues/questions/`. And a stop rule for a stuck proof: after two attempts that do not shrink the goal, extract the smallest failing sub-claim and stop adding hints |
| R6. The cvc5 oracle | FORMAL_VERIFICATION D2 (amended), BEND Z3 | No new argument. Anneal's two external kernels are the same idea, and its reason applies: the replay protects against the checker, not against the encoder. The encoder is the larger risk in Yo, so R1 and R2 come first |

## 6. Rejected

| Idea | Why not |
| --- | --- |
| Kernel-checked proofs, a proof assistant as the back end | `THEOREM_PROVING_NEXT.md` §9 (binding non-goals), `DEPENDENT_TYPES_POSITION.md`. Anneal shows the price: a 43-line proof file for `zero()`, and a skill that tells the prover to stop at "`> 15:1` Lean-to-Rust LOC" |
| An operational semantics of the lowered IR, with a refinement proof to a reference model | Yo's reference is the evaluator; `PROVEN_CORE.md` owns the direction. Anneal's correspondence tree is 90,949 lines for scalars |
| A byte-level memory model as the base of the verifier | Decisions 42 and 43 give framing from origins; `SELF_VERIFICATION.md` L6 keeps only the flat-heap question for raw buffers |
| Specs in a second language, out of line | Yo's contracts are in the signature and run as asserts when unproved, which is what makes D11a checkable outside the subset. Anneal is moving toward inline specs itself |
| A human owner must approve every spec change (`CODEOWNERS`) | AGENT_ONLY §1: "No change waits for a person to read it". AN2 keeps the part a machine can do |
| An OS sandbox around the proof step | Anneal needs it because Lean elaboration runs arbitrary code. A Yo contract is a term sent to a solver |
| Certificates checked in the language (Farkas, LRAT) | Parked with a trigger (`THEOREM_PROVING_NEXT.md` §8, BEND Z5). Not fired |
| A signature on cache entries | AN6: the signer would be the writer's own account |
| Agent skills shipped inside the binary (`cargo anneal skill`) | `yo context` is that surface; R5 adds two rules to it |

## 7. Lessons that are not features

1. **Name the two things a person must still read, and make everything else ignorable.** Anneal's reviewer reads the stated specifications and the log of what is trusted without proof, and "can safely ignore everything outside those two categories". Yo's position names the first (the spec) and has the second scattered: `assumed()` sites, the baseline's waivers, the strict-pragma count, the solver pin. AN1 puts both in one file.
2. **Yo's functional view of `&mut` is trusted; Anneal's is proved.** Anneal's lifting may be wrong and the kernel will refuse the result. Yo's walker is the semantics. That is the right trade for automation, and it is why the distrust lane and R2 matter more for Yo than a second solver does.
3. **No partial defence.** "Anneal must not implement partial, bypassable band-aids that create a false sense of confidence" (`META_PRINCIPLES.md` §2). It classifies each threat as either totally defended or stated as an assumption. Yo's `trivial` and `restated` checks are useful and are not defences; D11a item 10 says so, and the docs should keep saying so when the default flips.
4. **A local green is feedback, not evidence.** Anneal puts a developer's machine that shares an account with an agent outside its threat model, and CI inside. Yo's Tier 1 is that machine. The three-tier rule already treats develop's battery as the full check; for the verifier the sentence to add is that only a cold run on a runner counts (AN6).
5. **Internal consistency is not grounding.** "we never count internal self-consistency as a substitute for external grounding" (`docs/how-anneal-earns-trust.md` §3). Yo's external oracles for the verifier are the compiled program (the distrust lane, unbuilt) and cvc5 (unbuilt). The fixpoint and the twins are internal.
6. **"Small TCB" is a ratio.** Anneal's trusted Lean is more than twice the size of Yo's whole verifier. The useful number is how much of the trusted part a mutation gate and a red team cover, and Anneal publishes that (926 guards) where Yo has a plan.
7. **A generated card of what is supported.** `docs/semantics/PROFILE_CARD.md` is produced from the trusted sources and checked for drift. Yo's "verifiable subset (current state)" table is written by hand and still carries its phase tags (V3 to V6). The re-derived-numbers rule of `SELF_VERIFICATION.md` covers it; nobody has applied it to that table.
8. **Anneal is itself written by agents under a threat model.** Its `AGENTS.md` requires an `Agent-authored-by:` trailer and runs reviewed code in a sandbox. It is the nearest published example of the loop Yo adopted on 2026-12-09, and it kept a person at exactly two surfaces.

## 8. Open questions, with recommendations

| # | Question | Recommendation |
| --- | --- | --- |
| Q1 | Does RV-5 become a checked-in file (AN1), or stay a report? | A file. Without it AN2 has nothing to compare against and FL-3 re-derives the same data from git |
| Q2 | Does the strict pragma fail a `partial` function (AN3 step 2), and how does a loop that is meant not to end say so? | Count first (step 1, with S6a). Decide when the count over today's strict files is known. My expectation is yes, with the marker written on the loop: "means proved" should not mean "proved if it returns" |
| Q3 | Is a `weaker` contract an error or a logged class (AN2)? | An error until recorded, and the record writes the counter-example to Q6's log. No flag |
| Q4 | Where does AN5's rule start to bind? | At S6b. Before it, a false proof erases nothing by default and fix-forward is enough |
| Q5 | Per-function tiers or counts for RV-1 (AN7)? | Tiers, if RV-1's measurement shows the baseline churn is tolerable; counts otherwise |
| Q6 | Does anything here change the order of the verification track? | No. S5's levers raise coverage and nothing here does. AN6's fix and AN3's count are days and fit v0.2.88–v0.2.90; AN1 and AN2 belong with RV-5 in A3; AN4 is a filler any release can take |

Suggested order: AN6 (filed), AN3 step 1, AN8 and AN7 with S6a, AN4 before S6b, AN1 then AN2 with RV-5, AN5's rule written now and binding at S6b, AN9 when DC-2 exists.

## Found while probing

| Finding | Probe | Severity | Issue |
| --- | --- | --- | --- |
| The solver self-test is answered from the verify cache, so `verify: harness OK` is printed by a run whose solver answers `unsat` to everything | `p4` | S3 | `issues/fixed/2026-12-09-the-solver-self-test-is-answered-from-the-verify-cache.md` |
| A loop with `invariant(true)` and no `decreases` proves two contradictory `ensures` clauses, and the `ok` carries no marker | `p1` | by design (D12); a design question | AN3 here |
| A hand-edited cache file turns `refuted` into `ok` | `p3` | by design; a local cache is not evidence | AN6 here |

## Sources

Anneal, commit `1012e160402832cbf3130e8b725e467b16acbe8d`, read 2026-12-09:

- `README.md`, `PRINCIPLES.md`, `META_PRINCIPLES.md`, `THREAT_MODEL.md`, `ACKNOWLEDGMENTS.md`; `AGENTS.md` (headings and the standing rules).
- `docs/design.md`, `docs/alpha.md`, `docs/how-anneal-earns-trust.md`, `docs/red-teaming.md`, `docs/two-phase-bug-management.md`, `docs/architecture/spec-core-and-golden-closure.md`, `docs/extending/aeneas-interop-bridge.md` (§1–§2), `docs/semantics/PROFILE_CARD.md` (§2), `docs/generated/mir_coverage.md` (head), `docs/contributing/testing-architecture.md` (outline, §4.1, §4.2).
- `skills/spec-authoring/SKILL.md`, `skills/proof-scaling/SKILL.md`; `tools/anneal-spec/README.md`, `tools/anneal-spec/obligations/README.md`.
- `trusted/cargo-anneal/assets/scalar/` (the starter example); module headers of `theory/Anneal/LoopInv.lean`, `AiPcc/MirPcc.lean`, `SafeTwin/Equiv.lean`, `RefFrame/Frame.lean`, `PureLift/Lens.lean`, `PureLift/LoanGraph.lean`.
- Not read: `docs/trust-model.md` (1,772 lines), `docs/trust/mir-correspondence-design.md` (3,136 lines), `docs/review-policy-design.md` beyond its headings, the Lean proofs themselves, and the Rust sources under `trusted/`.

Yo, `origin/develop` `49773e099`: `plans/backlog/DEFAULT_ON_VERIFICATION.md`, `AGENT_ONLY_POSITION.md`, `SPEC_AND_PROOF.md`, `SELF_VERIFICATION.md`, `FORMAL_VERIFICATION.md` (D1–D12, "Mutation testing the verifier"), `THEOREM_PROVING_NEXT.md` §8–§9, `plans/verdicts/VERDICTS-104.md` and `VERDICTS-105.md`, `docs/en-US/FORMAL_VERIFICATION.md`, `src/verifier/` (`driver.yo`'s cache and self-test, `vc.yo`'s refusals).

## Maintenance

Pull-only, like its siblings. When a candidate is adopted, the adopting plan owns it and its section here gets a one-line pointer. Anneal is alpha and changes daily: a claim marked *planned* or *in progress* is re-read before anything is built on it.
