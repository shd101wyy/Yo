# A proved core for Yo: end-to-end correctness without proving the compiler

> **Amended 2026-12-19 (maintainer; [`PROOF_KERNEL.md`](PROOF_KERNEL.md)):** V4's "`yo verify` with the pinned Z3 stays the only proof path a Yo author uses" is reversed. The path becomes a kernel for Lean 4's theory written in Yo, and "contracts read as Lean propositions over Core" (P3) is that plan's K4. V2 (Lean 4 holds the specification) gains a second use: the kernel checks Lean's own export.

> **Amended 2026-12-21 (maintainer; PROOF_KERNEL K-D2, K-D7):** `yo verify`, the verification pragmas and Z3 in the product are gone at PROOF_KERNEL K0. V4, the premise list of §2, §5.1, §5.4, P3, §7's last row and §9 are rewritten for that: a contract is a run-time check until K6, and then `yo check` and `yo build` prove on the kernel path. The architecture of §4 and the rungs P0 to P4 stand. P3 no longer builds an encoder: PROOF_KERNEL K4 owns it.

> **Amended 2026-12-23 (issue #2681; [`LOWERED_IR.md`](LOWERED_IR.md) L-D2):** Core Yo is not a form of its own.
> It is the fragment of the lowered form YIR that has a Lean specification, and YIR is what the C emitter is to
> print. So P1 builds no printer (§4, P1), P2's checker grows from YIR's validator (P2), P4 has two preconditions
> and says that it is outside 0.3.x (P4), question 2 of §11 is answered by LOWERED_IR's gate, and three references
> are added. The verdicts have registry rows now: `PROVEN_CORE.V1`, `V2` and `V4`. V1 to V4, the claim of §2 and
> the rungs stand.

**Status: DECIDED 2026-11-13 — backlog. Nothing here starts before VALUES_BY_DEFAULT
closes (v0.2.79).** The maintainer set the goal ("Yo should be fully proven: compiler
correctness proved end to end") and accepted the four verdicts in §1. This is a
separate track with no release ([`SERIES_0_3`](SERIES_0_3.md) §5). It does not displace
the kernel track, and it does not replace the verifier.

This document reverses one recorded non-goal: *semantic preservation*. It leaves every
other non-goal of [`FORMAL_VERIFICATION.md`](FORMAL_VERIFICATION.md),
[`SELF_VERIFICATION.md`](SELF_VERIFICATION.md) and
[`THEOREM_PROVING_NEXT.md`](../archive/THEOREM_PROVING_NEXT.md) standing (§9). The amendments it
makes to those documents are listed in §10. Tree citations are to `origin/develop`
`0f82f79ee`; measurements were taken with `yo 0.2.77` on 2026-11-13 (no commit touches
`src/verifier/` or `src/evaluator/builtins/contracts.yo` between that tag and the
cited commit). *Judgment* marks an assessment.

## 1. Verdicts (maintainer, 2026-11-13)

| # | Question | Verdict |
| --- | --- | --- |
| V1 | Is semantic preservation still a non-goal? | **No. It is a goal, reached by a checked core, never by proving `src/`.** The compiler stays untrusted; a small checker, proved sound in a proof assistant, re-validates what the compiler produced (§4) |
| V2 | Which proof assistant holds the specification? | **Lean 4.** K stays declined as a foundation ([`../reference/MATCHING_LOGIC_RESEARCH.md`](../reference/MATCHING_LOGIC_RESEARCH.md) §6); the external-oracle role that document parked is taken by the Lean reference evaluator (P1) |
| V3 | When does it start? | **After VBD.** No rung starts before v0.2.80, and P0 is first |
| V4 | Does the Dafny-style verifier go away? | **The contracts stay; their prover changes (amended 2026-12-21).** A proof about a Yo program is written in Yo, as contracts (PROOF_KERNEL K-D3). Until PROOF_KERNEL K6 a contract is a run-time check and no command proves. From K6 `yo check` and `yo build` prove on the kernel path: the walk states each obligation as a Lean proposition, search passes written in Yo find a term, and a kernel for Lean 4's theory, written in Yo, checks it. Lean is where the language's meaning and the checker's soundness are stated; no user ever needs it installed (§5). *It read: "**No.** `yo verify` with the pinned Z3 stays the only proof path a Yo author uses. Lean is where the language's meaning and the checker's soundness are stated; no user ever needs it (§5)"* |

## 2. The claim, and what it does not claim

The sentence this plan works toward:

> Every program `yo` accepts has a Core form that a checker proved sound in Lean has
> validated: it cannot use freed memory, read through a dead reference or break an
> ownership rule. Its contracts mean Lean propositions about that Core form. The C that
> `yo` emits for it is validated against the Core form. Every step that is not proved is
> a named premise, printed with the result.

What stays a named premise at the end of the ladder in §6:

- **Elaboration.** The meaning of a surface program is *defined* as the meaning of its
  Core form. A compiler bug that elaborates `a + b` into a well-typed `a - b` is not
  caught by any proof here. Tests, the differential in P1 and the readable Core dump are
  the guards. Lean, GHC and Idris define their surface languages the same way.
- **The C compiler, the linker, libc and the runtime C templates** (the async state
  machines' I/O runtimes, the parallelism runtime, the allocators).
- **The proof kernel and the walk** ([`PROOF_KERNEL.md`](PROOF_KERNEL.md)). The kernel written in Yo is validated
  against the Lean Kernel Arena's suite and Mathlib, not proved sound. The walk and the encoder that state each
  obligation are trusted until P3 checks them against Core. The search passes are not a premise: the kernel
  checks every term they return. *It read "Z3, until proof certificates are un-parked": Z3 leaves the product
  at PROOF_KERNEL K0 and the tree at K4.*
- **Every `unsafe(...)` body and every `assumed()` contract**, one premise each (§5.2).

The re-derived-numbers rule and the phrase-to-rung table of
[`SELF_VERIFICATION.md`](SELF_VERIFICATION.md) ("The honesty rules") apply unchanged: a
published sentence cites only numbers a gate re-derives, and "fully proven" may appear
in `README.md` or `docs/` only once P4 is green, with the premise list beside it.

## 3. Why the contract route cannot reach it

- **The verifier is part of the compiler it would vouch for.** Every function of `src/` proved
  ([`SELF_VERIFICATION.md`](SELF_VERIFICATION.md) M4) says the compiler has no runtime errors and meets its
  stated contracts. It cannot say the emitted C means what the source means, because no
  contract states what a Yo program means.
- **Proving `src/` directly is out of reach.** `src/` is 317k lines. The measured cost
  of interactive proof is 7.5–14 proof lines per source line
  ([`THEOREM_PROVING_DIRECTION.md`](../archive/THEOREM_PROVING_DIRECTION.md), "Fact: interactive
  proof is expensive"), which is two to four million lines.
- **`src/` is not in the provable shape.** On `0f82f79ee` it has 150 `unsafe(` sites in
  37 of 274 files, 591 `RefCell` mentions in 71 files and 382 `io.async` sites in 69
  files.
- **The compiler has three independent readers of one annotated tree.** The evaluator
  checks the AST and fills `ExprInfo`; `src/verifier/vc.yo` (8,076 lines) reads AST plus
  `ExprInfo`; 27 codegen files read them again. Nothing forces the three to agree,
  and recorded pitfalls come from exactly that: a parameter bound in three places, a
  rule enforced only in codegen (E0905), every false proof on record originating in
  `vc.yo` (`issues/questions/2026-11-04-should-yo-check-externally-proved-lean-theorems-for-obligations-z3-cannot-close.md`,
  option D).

## 4. The architecture

```text
source.yo
   │  lexer, parser, evaluator (comptime, monomorphization, borrow check)   UNTRUSTED, 317k lines of Yo
   ▼
Core Yo            explicit: monomorphic, every clone/drop/borrow spelled, no comptime left
   │  Core checker   small; its rules are Lean judgments; proved sound in Lean
   ▼
checked Core ──────────────► contracts read as Lean propositions over Core (P3)
   │  codegen
   ▼
C11  ── validated against Core per compilation (P4); a named premise until then
   │  cc, linker, libc, runtime templates                                   NAMED PREMISES
   ▼
binary
```

- **Core Yo** is the one new compiler artifact. It is what is left after comptime
  evaluation, monomorphization and the borrow check: first-order, monomorphic, with
  every clone, drop, move and borrow explicit. VBD makes that form natural (decisions
  17, 42, 43, 48: explicit clones, values, origins, deterministic `Drop`). Yo has no
  such IR today. **It is a fragment of YIR** ([`LOWERED_IR.md`](LOWERED_IR.md), amended
  2026-12-23): YIR is the whole lowered program, which the loan-facts pass reads from
  v0.3.1 and every emitter is to print; Core is the part of it this plan gives a Lean
  specification, first the bodies whose statements are assignments, borrows, aggregates,
  direct calls, drops, storage ends, checks and jumps over integers, structs, enums,
  tuples, arrays, `&`/`&mut` and `Box`. Nothing lowers a body a second time to make Core.
  [`DIRECT_WASM_BACKEND.md`](DIRECT_WASM_BACKEND.md) D3 names the same form.
- **The Core checker** re-validates the evaluator's output. The pattern is Lean's own
  (an untrusted elaborator in front of a small kernel) and GHC's Core Lint. An
  evaluator soundness bug then has two outcomes: Core the checker rejects, or Core that
  is accepted and therefore safe. `TYPE_SYSTEM_SOUNDNESS.md`'s goal ("make `yo check` a
  gate, not a filter") gets a second, independent gate.
- **The Lean specification** holds Core's syntax, its typing and ownership judgments,
  and a fuel-indexed evaluator in which running out of fuel is a different outcome from
  getting stuck. Rules are executable definitions; every rule carries accepted, refused
  and trapping examples decided by running the definitions.
- **Why not write the compiler in Lean.** It would end self-hosting, and it would not
  close the gap it appears to close: a binary compiled from proved Lean definitions is
  still not the proved function. Every verified compiler pays for that step, by trusted
  extraction (CompCert), by bootstrapping inside the logic (CakeML) or by checking each
  compilation's output. The last one is the only route open to a self-hosted compiler,
  and it is this plan.

## 5. Three questions this plan must answer

### 5.1 Are contracts abandoned?

No (V4). The contracts stay and their prover changes. The two layers have different jobs.

| | Contracts (the kernel path of PROOF_KERNEL) | The Lean specification (this plan) |
| --- | --- | --- |
| Who writes for it | every Yo author and agent, in Yo | whoever works on the language's specification |
| What it establishes | until K6: each clause that can run held on every run that reached it. From K6: this function has no runtime error and meets its contract, by a term the kernel checked | the rules of the language are sound; the Core checker enforces them; a contract means what the walk states (P3) |
| Where it runs | `yo check`, `yo compile`, `yo build` | one CI job; optionally a release-grade checker binary |
| Shipped with `yo` | yes: the walk, the search and the kernel are in `yo`, with a checked slice of Lean core's export; no solver and no Lean | no |

*Judgment:* the evidence that put the verifier on the auto-active path still holds
([`THEOREM_PROVING_DIRECTION.md`](../archive/THEOREM_PROVING_DIRECTION.md) §3: the same
specifications close at 82.2% in Dafny and 26.8% in Lean for model authors), and K-D3 keeps
it: an author writes contracts and never Lean. What changes for the verifier is P3: its
meaning gets an independent definition to be checked against, which it has never had.

### 5.2 `unsafe` code and concurrency cannot be translated. How can Yo verify itself?

Two different claims are involved, and neither needs the compiler translated to Lean.

- **"Yo verifies Yo"** is the [`SELF_VERIFICATION.md`](SELF_VERIFICATION.md) ladder: every
  function of `src/` proved by Yo's own prover. It is suspended until PROOF_KERNEL K6 puts
  a prover in the builds. An `unsafe(...)` function is not proved; its contract is asserted
  at run time, and M4's sentence says so: proved "except the N unsafe functions listed
  here". `Io`-taking functions are outside it by design.
- **"The compiler is correct end to end"** is this plan, and here the compiler is
  *untrusted*. Its `unsafe` sites, its `RefCell`s and its thread pool are not proof
  subjects. What is proved is the Core checker and the rules it enforces, and what is
  checked is each compilation's output.

For the programs being compiled (the compiler compiling itself included):

- **An `unsafe(...)` body is an opaque function in the Lean model.** Its `assumed()`
  contract is its specification and a named premise. This is how every functional
  translation treats foreign and unsafe code. The premise list shrinks when a raw-buffer
  model lands ([`THEOREM_PROVING_DIRECTION.md`](../archive/THEOREM_PROVING_DIRECTION.md) R1).
- **Concurrency and async are outside the first Core fragments.** The async and
  parallelism runtimes are C templates emitted by codegen
  (`src/codegen/async/`, `src/codegen/parallelism/`), so they are premises in any case.
  A program that uses them gets the claim for its sequential part and a report naming
  what fell outside the fragment.
- **The honest sentence is "proved or named", never "everything proved".** A fragment
  boundary or a premise that is not printed is the failure this plan exists to prevent.

### 5.3 Does Yo need Lean installed? How large is the Lean evaluator?

No. The Lean evaluator is a reference used by CI. It is not linked into `yo`, not
shipped in a release bundle, and not needed to build, install or use the compiler.

- **Who needs the toolchain:** the specification's CI job and a person editing the
  specification. The pinned Lean toolchain is about 594 MB on Linux
  (`issues/questions/2026-11-04-should-yo-check-externally-proved-lean-theorems-for-obligations-z3-cannot-close.md`,
  option A), which is why it stays out of every user path.
- **Size (estimate, not a measurement):** a fuel-indexed evaluator for the first Core
  fragment (integers, structs, enums, `match`, loops, calls, `&`/`&mut`) is in the
  low thousands of lines of Lean, with its judgments and examples. P1 records the real
  number.
- **The Core checker runs in two places.** The copy inside `yo` is written in Yo, so
  the compiler stays self-hosted and needs nothing extra. The reference copy is the Lean
  definition the proof is about; Lean compiles it to a standalone native executable that
  needs no Lean installation. *Judgment:* if a release-grade mode is ever wanted, that
  executable is fetched on demand, and the rules already
  recorded for certificate checkers apply to it
  ([`THEOREM_PROVING_NEXT.md`](../archive/THEOREM_PROVING_NEXT.md) §8: a separately versioned
  binary, exact-match pinning, fail closed).

### 5.4 What does a Yo user do to verify their own program?

They write contracts and run `yo check` or `yo build`. There is no other command, no
pragma and no flag, and no rung of this plan adds a step, a file or an install.

1. **Write the specification in the source:** `requires(...)` and `ensures(...)` on
   functions, `invariant(...)` in a loop's head, a `lemma` for an inductive fact.
2. **Until PROOF_KERNEL K6, build and run.** Every clause that can run is asserted in the
   program, in every build: a violated one stops it with the clause's place. `yo check`
   counts the clauses nothing checks (a quantifier, a `logic` call, a `lemma`, a `law`) as
   `unchecked`. Nothing is proved in this window, and the manual says so.
3. **From K6, the same two commands prove.** Each function of the package is proved, or
   keeps its run-time check. A failure is a counter-example where a search pass finds one,
   and otherwise the open goal with its facts. Bounds, division and shift obligations need
   no annotation. A caller is proved against its callee's contract, never its body.

What the author meets, and which plan owns it:

| Limit | Owner |
| --- | --- |
| Closures, `RefCell`, `Io` and async are outside what the walk enters | [`SELF_VERIFICATION.md`](SELF_VERIFICATION.md), "The levers, by name"; [`PROVED_BY_DEFAULT.md`](PROVED_BY_DEFAULT.md)'s stages |
| Many std bodies hold `unsafe(...)`, so a proof that calls std rests on their writes staying inside their memory. It does not rest on a belief in their contracts: a clause of std that a proof uses is checked when it runs (PROOF_KERNEL §11.5; *it read "rests on those contracts", which was true of the older prover*) | [`PROVED_BY_DEFAULT.md`](PROVED_BY_DEFAULT.md), the std sweep |
| A goal the search cannot close: nonlinear arithmetic, an inductive fact with no lemma | [`PROOF_KERNEL.md`](PROOF_KERNEL.md) K5; the author splits it with a `lemma` call, `assert_by` or `calc` |

What this plan gives that author is indirect: a proved function then rests on rules proved
sound, and on a definition of "contract" that something other than the walk states (P3).
Lean reaches an author in one place only, and by choice: a Yo `lemma` may cite a theorem
written in Lean, which Yo's kernel checks from Lean's export (PROOF_KERNEL §8, question 3).

The example this section carried (a `Pragma.Verify` module run through `yo verify`,
measured 2026-11-13 with `yo 0.2.77` and Z3) is in this file's history before 2026-12-21.
Verification by default is [`DEFAULT_ON_VERIFICATION.md`](DEFAULT_ON_VERIFICATION.md) and
[`PROVED_BY_DEFAULT.md`](PROVED_BY_DEFAULT.md).

## 6. The ladder

Each rung is useful if the work stops there. Each has a sentence it licenses and an
exit gate. All rungs are after VBD.

| Rung | What is built | Sentence it licenses | Compiler change |
| --- | --- | --- | --- |
| **P0** | The ownership and origin rules as Lean judgments on a small calculus, a reference checker, and a reference evaluator that is stuck on a use of freed or dead memory | "Yo's borrow rules have an executable specification, and the compiler agrees with it on N generated programs." | none |
| **P1** | `--emit-core` for the verifier's subset; the Lean evaluator run against the compiled binary in CI | "For the programs in the Core fragment, the compiled binary and the reference evaluator agree on every observed result." | none of its own: `--emit-core` is YIR's dump (LOWERED_IR L3) restricted to the fragment. *It read "a Core printer beside codegen"* |
| **P2** | The Core checker (in Yo, in the compiler) and the soundness proof of its Lean definition | "Every accepted program in the fragment has a Core form validated by a checker proved memory-safe." | the checker pass |
| **P3** | The Core-level statement of a contract, by a functional export of Core functions to Lean, and PROOF_KERNEL K4's propositions checked against it. K4 owns the encoder; this rung builds none | "The propositions Yo proves are cross-checked against an independent definition of what a contract means." | an exporter |
| **P4** | Validation of the emitted C against Core, per compilation. Outside 0.3.x ([`ROADMAP`](../ROADMAP.md), "Not in 0.3.x"), and only after the C emitter prints YIR (LOWERED_IR L7) | the sentence of §2 | a validator |

One rung is about the other checker, the kernel of Lean's theory that every `proved` rests on (added 2026-12-31, issue #3021):

| Rung | What is built | Sentence it licenses | Compiler change |
| --- | --- | --- | --- |
| **PK** | The rules of `src/kernel/` as a Lean definition, a proof that it accepts nothing that Lean's theory does not derive, and a check that the kernel in Yo agrees with the definition | "The kernel's rules are proved sound for Lean's theory, and the kernel in Yo agrees with them on N judgements." | none |

### P0 — the borrow rules, specified (first rung, v0.2.80 or later)

- **Input:** [`REFERENCES_AND_ORIGINS.md`](REFERENCES_AND_ORIGINS.md),
  [`BORROW_CHECKER_COMPLETENESS.md`](BORROW_CHECKER_COMPLETENESS.md) and the 2026-11-11
  audit. The rules must be frozen first, which is why this rung waits for VBD.
- **Why first.** The checker's soundness claim is asserted by tests today, and the
  oracle is "rustc agrees" (`scripts/origins-diff-rustc.sh`, the `DIVERGENCES.tsv`
  ledger). rustc is a different language's checker: every divergence row needs a human
  to say which side is right. A Yo-native executable specification settles each row by
  running it.
- **The gate.** `scripts/origins-gen.py` already renders enumerated borrow programs.
  Each one gets three verdicts: `yo check`, the Lean reference checker, and (for
  accepted programs) the Lean evaluator, which must never be stuck. A disagreement is
  an `issues/` entry.
- **The proof comes last.** *Judgment:* run the soundness statement as a property test
  over generated programs first; it finds what a proof would find at a fraction of the
  cost. The mechanized proof follows, rule group by rule group.
- **Exit:** the three-way agreement is a CI job, green on its commit; every
  `DIVERGENCES.tsv` row is classified by the specification.

### P1 — Core Yo exists, and it is executable

- **No printer of its own (amended 2026-12-23).** `--emit-core` prints the YIR bodies
  that lie in the fragment, in YIR's dump format, and reports for every other body the
  first statement that falls outside it. The fragment starts at the verifier's subset
  ([`FORMAL_VERIFICATION.md`](FORMAL_VERIFICATION.md) "The verifiable subset"). *It read:
  "A Core printer walks the evaluated tree the way `vc.yo` does … Codegen does not consume
  Core yet."* A printer beside codegen would have been one more reader of the tree that
  nothing forces to agree with the others, which is §3's fault.
- **Until LOWERED_IR L7 the C is not printed from YIR**, so the differential below is
  the only thing that ties Core to the binary, and it is a test of observed results, not
  a proof. P2's sentence has the same limit until then.
- The differential: for each test program in the fragment, the Lean evaluator's result
  against the compiled binary's. Expected results are written independently and are
  never recorded from compiler output.
- *Judgment:* re-basing `vc.yo` and then codegen on Core is the real fix for the
  three-readers problem of §3. It is a large refactor, and this rung measures whether it
  is worth it by counting the disagreements the differential finds. *Since 2026-12-23
  that refactor is [`LOWERED_IR.md`](LOWERED_IR.md)'s stages L4 to L9, and its go or
  no-go is that plan's gate (§8.3), read from the loan-facts pass's nightly data. The
  differential's count is one more input to it when P1 exists. The maintainer then
  decided the go: L1 to L7 are v0.2.95 to v0.2.99 (LOWERED_IR §14).*
- **Exit:** the differential is a CI job; the fragment's coverage of `tests/` is a
  re-derived number.

### P2 — the checker and its proof

- The checker is written in the safe value subset of Yo, so that P3's exporter can
  translate it and the two copies can be compared mechanically. It grows from YIR's
  validator (LOWERED_IR §7: the typing of places and statements, storage, moves, and
  "dropped once") and from the loan-facts solver, restricted to the fragment.
- Soundness: a checked Core program is never stuck under the reference evaluator.
- **Exit:** the proof is checked by the Lean kernel with no `sorry`, no `native_decide`
  and only the three standard axioms; the in-compiler checker and the reference checker
  agree on the corpus and on the generator's output.
- **Checked twice, once by Yo's own kernel.** `spec/` is a Lean project, so its proofs
  have an export like any other Lean code. Once PROOF_KERNEL K2 and K3 hold, the
  specification's CI job also runs `yo kernel check` on that export, with the three axioms
  as its allow-list. The soundness proof of Yo's checker is then checked by Lean's kernel
  and by the kernel written in Yo. It is K-D4's rule applied to Yo's own specification:
  Lean elaborates and is not trusted for it. This adds a consumer for the kernel and no
  premise, and it does not make the statement right: a person still reads what was proved.

### P3 — what a contract means (after PROOF_KERNEL K4)

- **One owner for the encoder: PROOF_KERNEL K4.** The Lean proposition an obligation
  becomes, and the export format it is written in, are K4's. This rung builds no second
  encoder. It owns what K4 leaves trusted: that the proposition is the right one for the
  program ("the walk and K4's encoder stay trusted", PROOF_KERNEL §4).
- A Core function with `requires`/`ensures` is exported as a Lean function over Core's
  semantics, with the theorem statement its contract means there. After VBD the
  translation is direct, because values are the default and references are scoped: only a
  returned `&mut` projection needs the backward-function treatment
  (`THEOREM_PROVING_DIRECTION.md` R3).
- The check, on a sample corpus: a function the kernel path reports proved must have a
  provable Core-level statement, and a refused negative fixture a counter-example the
  reference evaluator replays. A disagreement is a fault in the walk or in K4's encoder.
  Nothing else checks those two once Z3 has left the tree (PROOF_KERNEL §5).
- Citing a Lean theorem from a Yo `lemma` is PROOF_KERNEL §8 question 3. This rung builds
  nothing for it.

### PK — the kernel's own rules (no release)

- **Why.** The kernel is the only trusted prover code (PROOF_KERNEL K-D1), and it is validated and not proved: by the arena's suite, by
  Lean's core, by mutants, and nightly by Lean's kernel on the same theorems. Each of these is a sample.
- **After P2**, because it needs what P2 builds first: a way to state a checker written in Yo as a Lean definition and to compare the two.
- **Where it starts.** `lean4lean` has the theory as Lean definitions (`Lean4Lean.Theory`) and a proof under way that its own checker follows them. Its
  README still lists the uniqueness of typing as a conjecture (read 2026-12-31). So PK is research, and its first step is to read how much of that is
  proved by then.
- **What it does not say.** That the running kernel is the definition: that is a comparison on judgements, like P1's, until the exporter of
  P3 can translate the kernel's code. Nor that Lean's theory is consistent, which no proof inside it can show.
- **Exit:** the proof is checked by Lean with no `sorry` and the three standard axioms, and by Yo's kernel as in P2; the definition and the kernel give one
  verdict on the arena's suite and on the mutants.
- **Trigger:** P2 is done. No release and no step of PROOF_KERNEL waits for it.

### P4 — Core to C

- Research-grade. A Clight semantics in Lean 4 exists but is experimental.
- **Not in 0.3.x.** [`ROADMAP`](../ROADMAP.md) lists "C validated against the source for
  each compilation" under "Not in 0.3.x", and until it lands the run-time assert is the
  only check on the emitted C.
- **Trigger:** P2 is green and the P1 differential has been quiet for two releases.
  Until then the C leg is a named premise, guarded by the differential and the
  sanitizer batteries.
- **Two preconditions (added 2026-12-23, issue #2681).** (1) The C emitter prints YIR
  (LOWERED_IR L7). A validator checks one artefact against another; if the C came from
  one lowering and the Core from a second, it would first have to show that the two
  describe one program, which is a proof about the compiler that V1 rules out. (2) P3's
  check has passed over the whole corpus of the fragment, not a sample: after P4 every
  result rests on the exporter.
- **How the validator's own results are certified is decided at the trigger.** The
  candidate is P2's arrangement (§5.3): a checker written in Yo inside the compiler, and
  a reference copy that is the Lean definition its soundness proof is about. A kernel
  that evaluates a checker definition on every build would put the kernel's evaluation
  speed on the build path (PROOF_KERNEL §8, question 2).

## 7. Where specifications and proofs live

| What | Where | Committed? |
| --- | --- | --- |
| Contracts on a function | in the source, as today | yes |
| Lemma libraries | `std/spec/` | yes |
| The language specification | `spec/` at the repository root: a Lean project importing nothing from the compiler. `spec/YoSpec/Spec/` holds the readable definitions and examples; `spec/YoSpec/Proofs/` holds the proofs, which nobody needs to read to learn a rule | yes |
| Proofs about the compiler | with the specification, and they are about Core and the checker, never about `src/*.yo` | yes |
| Lean generated from Yo (P3) | build output under `yo-out/` | never |
| A Lean theorem that a Yo `lemma` cites (PROOF_KERNEL §8 question 3, after K4) | a Lean file in that package. Its export is checked by Yo's kernel, and the lemma is bound to the theorem by its statement, so a stale one fails closed. *It read "Hand-written Lean proofs about a Yo program, if the hatch ever opens", a hatch for an obligation Z3 could not close* | yes |

- **One repository, one SHA.** The conformance gates compare the compiler with the
  specification, so both must be pinned by one commit.
- **A separate CI job** with a pinned Lean, outside `merge-gate` until one complete run of
  it is green (`AGENTS.no-soak-time`).
- **Specification hygiene**, from the first file: every rule is exercised by an
  example; every stated law has a planted counter-example that must fail; one mutation
  per rule must be caught by some example; the kernel replay runs from a fresh directory.

## 8. Verifier honesty items found on the way (no Lean needed)

These are independent of the ladder. They belong to lane E and are listed here because
the same audit found them. They were written for the Z3 path. After PROOF_KERNEL K0 items 1
to 3 describe gates that no longer run; each applies to the kernel path's gates when they
exist ([`SELF_VERIFICATION.md`](SELF_VERIFICATION.md), "The vacuity gate" and "Trust").

1. **A proved result is capped by what it rests on.** Measured: a caller of a function
   whose `assumed()` contract is contradictory is reported `ok — 1 obligation(s) proved`
   with `vacuous: false`, and in `verify` mode the binary runs with no check. Filed as
   `issues/fixed/2026-11-13-a-contradictory-assumed-contract-makes-every-caller-proved.md`.
   The fix belongs with the vacuity gate of [`SELF_VERIFICATION.md`](SELF_VERIFICATION.md).
2. **Every gate has a registered mutation that makes it fail.** The bugged-twin
   discipline covers fixtures, and the planned mutation gate covers `src/verifier/`.
   Neither covers the gates themselves: the `verify-src` ratchet, the verification
   fixpoint, `--claim-check`. A gate that has never been seen red has not been tested.
   S-sized per gate.
3. **One trusted-base statement.** A generated list of everything a green result rests
   on (the Z3 pin, the encoder hash, the C compiler, the runtime templates, the
   `assumed()` inventory), compared with a committed golden so that a premise can never
   be added silently. Extends LE2 ([`LEAN_ADOPTION_CANDIDATES.md`](../archive/LEAN_ADOPTION_CANDIDATES.md))
   and the trust pins.
4. **A per-site report of implicit checks.** For every bounds, division, shift and
   overflow site: proved absent, guarded at run time, or elided with its evidence; an
   unknown is printed as unknown and never satisfies a policy. `yo effects` reports
   capabilities only. Feeds [`SAFE_MODE.md`](SAFE_MODE.md).

## 9. What stays a non-goal

- A tactic language, proof states or interactive stepping inside Yo.
- Lean as a proof path for Yo authors: a proof about a Yo program is written in Yo
  (PROOF_KERNEL K-D3), and citing a Lean theorem is the one exception (its §8, question 3).
  *It read "and Mathlib": Mathlib is checked from Lean's export, not translated (K-D4).*
- Rewriting the compiler in a proof assistant, and proving `src/*.yo` line by line.
- A second prover for an author to learn (PROOF_KERNEL §9).
- Replaying one obligation in several kernels as evidence that the obligation is right:
  they all check the proposition one generator produced. PROOF_KERNEL K4 does re-check
  exported terms with a second kernel, for a different purpose: to find a hole in Yo's.
- Mandatory termination (D12). *It read "and removing the solver from admission": the
  solver left the product at PROOF_KERNEL K0.*
- A native backend. Core validates against C.

## 10. Amendments made with this document

- [`SELF_VERIFICATION.md`](SELF_VERIFICATION.md): "What no milestone claims", the
  Non-goals list and D5 now point here. Its ladder and sentences are unchanged.
- [`THEOREM_PROVING_NEXT.md`](../archive/THEOREM_PROVING_NEXT.md): the §8 external-oracle row and
  the §9 semantic-preservation bullet.
- [`THEOREM_PROVING_DIRECTION.md`](../archive/THEOREM_PROVING_DIRECTION.md): §5 and the
  "verified-compiler ceiling" row of its do-not-adopt list.
- [`FORMAL_VERIFICATION.md`](FORMAL_VERIFICATION.md): the "No verified compiler"
  non-goal.
- `issues/questions/2026-11-04-should-yo-check-externally-proved-lean-theorems-for-obligations-z3-cannot-close.md`:
  option D is no longer blocked by a non-goal; its recommendation (B) is untouched.
- [`SERIES_0_3.md`](SERIES_0_3.md), [`../ROADMAP.md`](../ROADMAP.md) and
  [`../README.md`](../README.md): the lane entry.

## 11. Open questions

1. **How large is the first Core fragment?** The verifier's subset is the proposal. P1
   measures what share of `tests/` it covers.
2. **Does codegen move onto Core?** *Answered 2026-12-23:* onto YIR, of which Core is a
   fragment, through the gate of [`LOWERED_IR.md`](LOWERED_IR.md) §8.3 (since the second
   decision of that day: scheduled before v0.3.0, through the gates of its §14.5).
   [`DIRECT_WASM_BACKEND.md`](DIRECT_WASM_BACKEND.md) W2 was the other plan that moved it.
   *It read "Decided by P1's disagreement count, not now."*
3. **Effects and async in Core.** A handler that resumes needs a monadic encoding.
   Deferred until a fragment that needs it is proposed.
4. **Who owns P0, and in which release does it start?** It needs the origin rules
   frozen, so not before v0.2.80.

## References

- Aeneas (functional translation of a borrow-checked language):
  <https://github.com/AeneasVerif/aeneas>.
- CompCert and CakeML: the two ways a verified compiler closes the gap between proved
  definitions and the running binary.
- Translation validation: Pnueli, Siegel and Singerman, TACAS 1998.
- Proof-carrying code, the named form of §4's architecture (an untrusted producer, a small
  trusted checker, a proof shipped with the code): Necula and Lee, "Safe Kernel Extensions
  Without Run-Time Checking", OSDI 1996; Necula, "Proof-Carrying Code", POPL 1997. With a
  proof assistant's kernel as the checker: Appel, "Foundational Proof-Carrying Code", LICS
  2001.
- The alternative this plan declines, priced in-tree: verifying the lowered code against a
  restated contract, [`../reference/MATCHING_LOGIC_RESEARCH.md`](../reference/MATCHING_LOGIC_RESEARCH.md) §5.
- A Clight semantics in Lean 4 (experimental): <https://github.com/Certora/clean>.
- In-tree: `scripts/origins-gen.py`, `scripts/origins-diff-rustc.sh`,
  `src/verifier/vc.yo`.
