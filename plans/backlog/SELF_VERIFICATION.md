# Yo verifies Yo: the self-verification ladder

**Status: SUSPENDED until [`PROOF_KERNEL`](PROOF_KERNEL.md) K6 (maintainer, 2026-12-21).** Before K6 `--report` proves
single checks, but no command says that a whole function is proved, so no rung can be claimed. Until then a contract in `src/` is a
run-time check: every clause that can run is asserted in every build of the compiler. The ladder resumes when `yo check`
and `yo build` prove on the kernel path. It is the `src/` lane of [`PROVED_BY_DEFAULT`](PROVED_BY_DEFAULT.md):
M3 and M4 are that plan's gate PD3. The campaign as written for Z3 is
[`../archive/SELF_VERIFICATION.md`](../archive/SELF_VERIFICATION.md); the last section says what moved there.

The goal is the maintainer's, of 2026-09-18: the Yo compiler is verified by Yo's own verifier. It is worth
saying only if the claim behind it is true at every stage, so the campaign is a ladder of claims, each checked
in CI the day it is made and each stronger than the last.

## The claim ladder

"Proved" below means: `yo check` reports the function proved on the kernel path, by a term the kernel checked.

| Rung | The sentence Yo may print | What must be true |
| --- | --- | --- |
| M1 | "Every arithmetic and layout decision the compiler makes about your program is proved against the same model it proves your program with." | The compile-time integer operations and casts, struct layout, and the walk's own width tables are proved, with no `assumed()`. Pinned known-answer rows run in CI for each family of clauses. The verdict fixpoint holds (Trust, leg 1) |
| M2 | "The Yo front end (lexer, parser, formatter) is verified free of runtime errors." | Every function of the five front-end modules is proved; each `assumed()` sits on an unsafe function and is listed |
| M3 | "The verifier is verified: the code that states and checks your proofs is itself proved free of runtime errors, and what it states is proved consistent with the evaluator." | `src/verifier/`, `src/kernel/` and `src/types/` are proved. Laws relate each compile-time operation to the proposition the walk states for it |
| M4 | "Every function of `./src` is proved, or is unsafe with its contract asserted at run time: the compiler is free of runtime errors and meets every stated contract, except the N unsafe functions listed here." | PROVED_BY_DEFAULT PD3, held per module by RV-1's count |
| M5 | "These passes are proved correct: …" | Functional contracts on chosen passes (drop balance, side-table re-keying, path canonicalization) |

**What no rung claims: semantic preservation**, that the emitted C means what the Yo source means. That is
[`PROVEN_CORE`](PROVEN_CORE.md)'s goal, reached by a checked core and never by annotating `src/`. On this ladder
"verified" means what it means for a Dafny or SPARK program: no runtime error on any input, and every stated
contract holds. Say exactly that. Also outside the ladder: the emitted C and the runtime C templates, the async
state machines, and functions that take `Io`, which are the effect boundary by design.

The measuring rung, M0 (every function of the compiler measured, and the number cannot fall), landed in 2026-10
as a sweep with `yo verify` and was deleted with that command at PROOF_KERNEL K0. Its successor is RV-1's count
in `yo build`'s summary, from K6.

## The honesty rules

They bind every sentence above, and [`PROVEN_CORE`](PROVEN_CORE.md)'s sentences too.

- **Re-derived, never copied.** A published sentence that cites a count wraps it in a claim marker naming the
  generated artifact and row it comes from. A CI check re-renders every marked number from the current run and
  fails on a difference, and on an unmarked integer inside a marked sentence. The check is built with the first
  published sentence; none is published today.
- **Scope.** The rule covers `README.md` and `docs/`. A plan carries dated measurements, which are history.
- **Scope and date in the sentence.** A claim names what was measured and when, so a number is never read as
  wider than its run.
- **Never a denylist.** The check compares with the generated artifact, never with a list of retired values.
- **Paths too.** A script, baseline or report that a claim cites must exist in the tree; a missing one fails.
- **Phrases are licensed by rungs.** "The compiler is verified" and its kin may be published only when the rung
  that licenses them is green. The check carries the table from phrase to rung.
- **Detector recall before a ratchet.** Before a detector's number (vacuity flags, `assumed()` sites, mutation
  kills) enters a ratchet or a sentence, a hand-audited sample of its hits and of its misses is recorded in the
  PR that lands it. A ratchet protects whatever number it was given, an undercount included.

## The vacuity gate

A contract that proves nothing must not count. The first sweep found 50 of 57 proved functions with no
obligation discharged. Three shapes, each likelier the less a contract is written by hand:

- **No obligation.** A function with nothing to prove is not a proof. It is counted apart and never climbs a rung.
- **Vacuous hypotheses.** A `requires` set that no input satisfies makes every `ensures` provable. Such a function
  is dead by contract, and it fails: it is never intended.
- **Vacuous conclusions.** An `ensures` that holds with the body dropped, or with every premise dropped, bounds
  nothing. It does not count as a specification (DEFAULT_ON_VERIFICATION D11a).

A function counts toward a rung when it discharged at least one obligation and has no vacuous hypothesis. Behind
every `assumed()`: an inventory generated from the prover's report and never from a text search of the source;
a written reason per site; and, per published sentence, the list of `assumed()` clauses its proofs rest on,
which may not grow unseen. On the kernel path that list is read from the proof terms, which name every lemma
and axiom they use. How each shape is detected there is decided with PROOF_KERNEL K5; the intent above does not
depend on the prover.

## Trust: who verifies the verifier

The prover is part of the compiler, so "the compiler verifies itself" is a binary vouching for its own source.
Five legs, none of which is the prover's own word:

1. **The verdict fixpoint.** The seed-built `yo` and the tree-built `yo` prove the tree, and their reports and
   exported terms are identical after path normalization. It stands beside the emission fixpoint. The kernel
   path has step limits and no solver, so a difference is a compiler difference. It does not see a fault the
   seed and the tree share.
2. **Bugged twins.** Every valid fixture has a deliberately broken sibling that must be refused, and a tempting
   property that turned out false stays in the corpus as a negative fixture.
3. **The mutation gate** (planned, not built). Flip a rule of the walk in `src/verifier/`, rebuild, and some test
   must fail: an oracle test while Z3 is in CI (until PROOF_KERNEL K4), a fixture on the kernel path after. The
   same gate over `src/kernel/` when it exists: a mutant kernel must accept an invalid proof of the arena's
   suite or refuse a valid one. It runs on the functions a PR changes, and a surviving mutant is a hole in the
   corpus.
4. **The distrust lane.** No check is erased before S6b, so every function the kernel path calls proved still
   carries its asserts. An assert that fires in such a function is a soundness bug of the walk, the encoder or
   the kernel, by construction (issue #2597, finding 2(c); PROOF_KERNEL K5's gate). It needs no mode and no
   solver, and S6b's gates G1a and G1b are the same lane on generated inputs.
5. **A second checker.** From PROOF_KERNEL K4 the terms are written in Lean's export format and checked again by
   another kernel. That finds a hole in Yo's kernel. It says nothing about whether the proposition is the right
   obligation: PROVEN_CORE P3 is what would.

## The levers, by name

Other plans cite these. Each is work on the walk, whatever proves its obligations. Their SMT encodings are in
the archive and are re-decided on the kernel path with PROOF_KERNEL K4's sort table.

| Lever | What it brings into the subset | State |
| --- | --- | --- |
| L1 | `str` and `String` | landed, v0.2.88 |
| L2 | exceptions as exit paths | withdrawn (errors are values) |
| L3 | the `Rc` trees (AST, types, evaluated values) as datatypes | not built |
| L4 | collections through their std contracts | not built |
| L5 | `mut` globals as implicit state | not built |
| L6 | the mutable-place model for `EvalContext` and `Environment` | not built |
| L7 | invariant inference | not built |
| L8 | proving only the functions an edit changed | built when PROVED_BY_DEFAULT's PD4a fails |
| L9 | laws and lemmas | landed (`law`, `lemma`) |

## What the first census found (pre-VBD, in the archive)

Measured on 2026-09-18 with the Z3 path, on the tree before VALUES_BY_DEFAULT re-spelled it. None is a current
number, and each is re-taken when the ladder resumes.

- 4,049 functions; 57 proved, 2 of them with an obligation; none refuted.
- Proving the whole tree in one run peaked at 9.33 GB, which a hosted CI runner cannot hold. A chunk pays for
  its import closure, so only the front end was cheap (1.88 GB).
- Of 3,799 signatures: 43.5% take a string, 43.8% an `Rc` tree, 20.1% a collection, 14.0% the evaluator's
  context; 3,382 `while` loops, 285 module-level registries, 108 `unsafe(...)` sites.
- One finding outlived the measurement: the AST, the type values and the evaluated values are built and then
  read. After VBD that is the type system's guarantee (an `Rc` payload is read-only), which is L3's basis.

## What moved to the archive, and why

- **M0's machinery**: the sweep, its ratchet, its census script and the `verify-src` CI job. They ran
  `yo verify`, which is deleted.
- **Every mechanism of the Z3 path**: the strict pragma and `--strict`, `--verify-mode paranoid`, `rlimit`
  budgets, unsat-core trust pins, `yo verify --blame`, and the SMT encodings in the levers' text.
- **The milestones' task lists and estimates** (M1 at 4 to 6 weeks through M4 at two to four quarters). They
  predate every lever and the kernel; other plans that quote them quote the archive.
- **Decisions D1 to D5.** D1 is replaced by RV-1's count. D2 (singletons before flat heaps) and D3 (zones and
  intervals) are inputs to L6 and L7 when they are built. D4 described the compile-time integer core of 2026-09
  and is re-read at M1. D5, no external oracle, is overtaken: PROOF_KERNEL K4's second checker and PROVEN_CORE
  are that oracle.
- **The foundations table and the precedents** (Dafny, SPARK, CompCert, CakeML, Rattle): research records.
