# VERDICTS-136: contracts proved and erased at compile time, in stages

> **Amended 2026-12-25 by the maintainer**: "lets not freeze the language. We should never freeze". Q6 amended a
> feature freeze that no longer exists; the targets of KR and KE stand (`AGENTS.never-freeze`).

**Status: decided by the design adviser, 2026-12-24; the maintainer may overturn any row ("What the maintainer may
overturn" lists them).** The plan is [`PROOF_KERNEL`](../backlog/PROOF_KERNEL.md) §11. This file holds the reasons.

The maintainer asked on 2026-12-24: "I see right now the contracts are checked at runtime. When will we make it
checked and erased at compile-time. Is that already planned on our roadmap? If not then can we plan and implement
that support as soon as possible?"

**M** marks a figure counted for this verdict, **A** a figure reported by a read-only survey of the tree that I did
not re-count, *Judgment* an assessment. Nothing was built and no test was run.

## The answer in short

It was planned, with no release: the roadmap had proofs in the builds "once, at K6" (parity with Z3's record on the
fixtures, "quarters" away by PROOF_KERNEL's own estimate), and erasure after that. This verdict takes parity out of
the way of the first two steps.

1. **A build proves what it can, long before parity.** An unproved check stays in the binary, so a prover that
   proves a tenth of the checks is as sound as one that proves all of them. Parity is a statement about how much is
   proved. Only the two rules that fail a build when something is *not* proved need it (D17's "a clause nothing
   runs must be proved", and proved by default). They stay at K6.
2. **The obligations come from YIR, not from the walk of the tree.** In YIR every run-time check, a contract clause
   or a guard, is one `check` statement. "Prove this check" and "erase this check" are then one statement each.
3. **Four stages.** KR: the builds report what they proved (target v0.2.98). KE: `--proved-checks erase` removes
   the proved checks (target v0.2.99). S6b: erase is the default (not before v0.3.2, on its gates). S7: an unproved
   function is an error (after K6, as before).
4. **A `requires` is kept at the function's entry through KE**, and a check is never removed in a `yo test` build.
5. **A verdict never depends on the clock.** Limits are counts of steps, so two machines print the same C.
6. **Z3 stays in CI until K6.** It is the only thing that can show a wrong obligation of the new generator while
   the search is still weak.

## What was measured

**The shapes of the written clauses (M).** `scripts/contract-shapes.py` reads every
`ensures(...)`, `requires(...)` and `invariant(...)` of the non-test `.yo` files at `864eff5fc5`, splits the clauses
at top-level commas and classes each by what it contains. It is a regular-expression census of clause text: it says
which theory a clause is written in, not how hard its proof is, and clauses inside string templates in `src/` are
counted too.

| Class of clause | `src/` ensures (809) | `std/` ensures (67) | `std/` requires (29) | `tests/spec` ensures (526) |
| --- | --- | --- | --- | --- |
| 1. Comparisons and boolean structure over places, `len`, casts and `old` | 272 (33.6%) | 43 (64.2%) | 22 (75.9%) | 344 (65.4%) |
| 2. Class 1 with a constructor test (`is_ok`, `is_err`, `is_some`, `is_none`) | 77 (9.5%) | 5 (7.5%) | 6 (20.7%) | 0 |
| 3. A `match` on a constructor, class 1 inside | 103 (12.7%) | 0 | 0 | 12 (2.3%) |
| 4. A product, division, remainder or bit operation | 0 | 0 | 0 | 21 (4.0%) |
| 5. Calls another function | 356 (44.0%) | 2 (3.0%) | 1 (3.4%) | 112 (21.3%) |
| 6. A quantifier or `==>` | 0 | 1 (1.5%) | 0 | 17 (3.2%) |
| 7. A raw pointer or `unsafe(...)` expression | 1 | 16 (23.9%) | 0 | 0 |
| Literal `true` | 0 | 0 | 0 | 20 (3.8%) |

In `src/` the most frequent callees of class 5 are observers of the compiler's own data (`term` 64,
`ast_expr_is_atom` 25, `with` 22, `starts_with` 21). `src/` has 35 `requires` clauses (17 in class 1, 18 in class
5) and 10 `invariant` clauses; std has no `invariant`.

**How many clauses there are (M).** std has 61 `ensures(` and 28 `requires(` occurrences in 11 files, `src/` 891
and 106. S6c's branch has the same std count, so "every function has an `ensures`" is not yet true of std. The
sample is `src/` and the fixtures, and std's own shapes are known only for `big-nat`, the collections and the cells.

**What the checks of a lowered body are (M, small sample).** In the 151 dump goldens of the YIR branch
(`origin/v0294/yir-combined`, `tests/yir/dump/`), 63 `check` statements: 33 overflow, 13 ensures, 6 requires, 5
division by zero, 4 bounds, 2 shift. So 44 of 63 are guards. The goldens are written to exercise the lowering, and
the ratio in real code is not known. It agrees in direction with PROOF_KERNEL §6: of 371 real queries, about 63%
were quantifier-free facts about machine integers.

**What YIR has today (A, branch `origin/v0294/yir-combined` at `b1bcd43438`).**

- A running `requires` or `ensures` is lowered to the steps of its predicate and one `Check(Requires|Ensures)`; an
  `ensures` has one per exit. Every guard is explicit: `Len`, a comparison and `Check(Bounds)`; `AddFits`, `SubFits`
  or `MulFits`, `Check(Overflow)` and then a wrapping operator; `Check(DivZero)`; `Check(Shift)`. The operators are
  total.
- The `Check` names its clause by the node id of the clause as written, which is an id of one process. It has no
  function id and no clause index. An `old(e)` snapshot is a named local `__yo_contract_old_N`, marked only by its
  name. The body record does not lead to its function's clauses.
- `invariant`, `decreases`, `ghost`, `logic`, `lemma`, a quantifier and `assumed()` have no statement. A user
  `assert(...)` is an ordinary call. The kinds `Invariant`, `Assert` and `Narrow` exist and nothing builds them.
- A body is lowered per instance. The definition-time trial of a generic body is not kept. A body that suspends is
  not lowered yet.
- The survey of std on 2026-12-24 (`YO_YIR=survey yo check ./std`, 181 s): 5,190 bodies lowered, 431 not, 1
  refused; skipped: 2,130 abstract trials, 7,160 compile-time bodies.

**What the tree already has for erasure (A).** `strip_proved_ensures_asserts` (`builtins/contracts.yo`) removes the
`ensures` asserts of a function whose every exit is proved; it keeps every `requires` on purpose. The tree emitter
asks `guard_site_is_proved` before each index, division, overflow and shift guard, and the table it reads is never
filled. Both are reached by `tests/internal/verifier-strip.test.yo` alone.

**A loop `invariant` does not run today (A).** It is evaluated as specification and emits nothing
(`src/evaluator/exprs/while.yo`, `src/codegen/exprs/generation.yo`), and it is counted `unchecked`. PROOF_KERNEL §7
said "an `invariant` runs on every turn of its loop"; §3 of the same plan had it right. §7 is corrected.

**The record of false proofs (A; components partly inferred from titles and openings).** 35 issue documents, 34
fixed: 19 in the walk (`vc.yo`: a skipped rest of a block, a missed write in an arm, a stale `&mut` argument, an
ignored early return, the frame of a call), 7 in the rules for ghost code, lemmas and `logic`, 3 in what a trusted
contract may license, 6 in the evaluator (a clause dropped, a task not registered). None in the encoder.
"Every false proof on record came from `vc.yo`" (PROOF_KERNEL §7, VERDICTS-128) is closer to "more than half".

**Not measured**, and each is a named first task of a lane: the share of checks the first passes prove on std; the
size of the slice of Lean core and the time to load it; the cost of proving in a cold and in a warm build; the
kernel's time per term.

## Q1. Stages instead of parity

**Decision: yes.** K-D7's "the kernel path enters the three commands once, at K6" is amended (K-D8).

*Why parity was there.* Two reasons, both of 2026-12-21. A command that proves little is misleading (the reason
`yo verify` was deleted). And S6a's rule fails a build on a clause that nothing runs and nothing proves, so a
prover weaker than the one the fixtures were written against would fail builds that passed.

*Why neither needs parity.* The first is answered by exact counts: the summary says how many checks there are and
how many were proved, and a proved check has a term the kernel accepted. The second is a rule about what is *not*
proved, and it stays where it was: until K6 such a clause is counted `unchecked`, as today.

*What a wrong "proved" costs, per stage.* At KR nothing: the check is still in the binary, and it fires. At KE a
missing check, in a build that asked for it. At S6b a missing check in every build. So the nets are built at KR,
where a wrong "proved" is caught by the check it was about, and KE starts only when they have run.

The stages, their gates and the nets are PROOF_KERNEL §11.2 and §11.6.

**Z3.** K-D2 (as amended 2026-12-21) has Z3 leave CI at K4, when the Lean encoder replaces `encode.yo`. Moved
back to K6 (K-D12), for one reason. A new generator is trusted code, and a weak search cannot show that it is
wrong: it fails to prove a false obligation because it is weak. Z3 can, from the generator's first day: no
negative fixture may come out proved when Z3 judges the generator's obligations. The cost the maintainer wanted to
avoid on 2026-12-21 was a walk that had to stay encodable to SMT-LIB while it was reshaped for Lean. It does not
arise: the VC IR (`terms.yo`) is the one interface, the Lean encoder is added beside `encode.yo` and both read it.
That also gives the Lean encoder a differential it would not have had: two translations of one obligation, and a
goal the kernel path proves that Z3 refutes is a fault of the encoder or the kernel.

## Q2. Which walk

**Decision: a new obligation generator over YIR (step KY); `vc.yo`'s walk of bodies takes fixes only from today
and is deleted when KY reproduces its record (K-D9). LOWERED_IR's L9 moves from "after K6" to now.**

| | The walk of the tree (`vc.yo`) | A generator over YIR (KY) |
| --- | --- | --- |
| Reach | Refuses a whole function at the first construct outside its subset: 121 distinct refusals in the code (A), 95.3% of the std functions it enters (VERDICTS-104). Of std's 86 `ok` functions 81 are vacuous | Every complete body: 5,190 in std today (A). An unknown construct costs facts, not the function: the result of a call with no contract is unknown, and the checks after it are still attempted. *How many checks then have enough facts is not measured* |
| Trust | 12,285 lines that read the evaluated tree and redo its lowerings; 19 of the 35 false proofs on record | *Estimate:* 3,000 to 4,500 lines over 11 statements and 10 rvalues, with the validator's rules as given facts. New code, so new faults: Q1's nets are for them |
| One meaning with the emitter | No: it models `+` as wrapping while the binary traps, and reads the body before the contract splice | Yes: it reads the `check` the emitter prints, and a trapping operator is already a `check` and a total operator |
| A first release | It exists. Its obligations could feed KS's pass this week | Needs complete bodies with `check` statements: v0.2.95, and std lowers now, so the lane starts today |
| What is thrown away | Everything spent widening its subset (VERIFIED_FOR_LOOPS, SELF_VERIFICATION's levers), at L9 | The body walk of `vc.yo`, earlier than planned. The translation of a clause that cannot run is kept (§11.3) |
| What it lacks | Guards as obligations on every path (overflow is off by default) | A clause that cannot run, `logic`, `lemma`, `law`, ghost code and a loop's `invariant` have no statement; abstract generic bodies and suspending bodies are not there yet |

The reasons, in order of weight:

1. **Erasure is about checks that run, and YIR is where they are.** A clause that cannot run has no check to
   erase. So for KR and KE the denominator is exactly YIR's `check` statements, and what YIR lacks (the last row)
   is needed only as extra premises, and for the rules that stay at K6.
2. **A "proved" label is worth what its obligation is worth.** The kernel checks the term, not the obligation. A
   report built on the walk would rest on the component with the worst record, for a yield of five functions in std.
3. **The work on the tree walk is throwaway either way.** L9 was already decided; doing K4 and K5 on the tree walk
   first means writing the call rule, the loop rule and the frame twice.
4. **The per-check rule of erasure needs it** (Q3): "a fact is a premise only if something enforces it" is easy to
   state over statements in evaluation order, and was 15 push sites and a ledger in `vc.yo` (SAFE_MODE_5B §5.1).

*Against.* It is a second trusted translator written in a hurry, beside a campaign that is changing YIR. The
answers: it writes no YIR and adds no lowering record; it is gated on the negative fixtures under Z3 before any
build shows its results; and `vc.yo` with its 24 test files stays as the reference until KY matches it.

**What is added to YIR while its lanes are open** is PROOF_KERNEL §11.4 (Y1 to Y6). None is needed for v0.2.95's
cut.

## Q3. What is erased, and what never is

**Decision (K-D10): erasure is per check, and a premise counts only if something enforces it.** The rule and the
table are PROOF_KERNEL §11.5. The reasons for the choices that are not obvious:

- **Per check, not per function.** SAFE_MODE_5B's rule 2 (the function is all or nothing) existed because the walk
  assumed an invariant that nothing had established. KY assumes nothing that is not enforced, so a check that is
  proved from enforced facts may go while its neighbour stays. The argument is an induction on a run: take the
  first erased check that would have failed; every premise of its proof is an earlier event of the same run (a
  branch taken, a check that was kept and passed, an erased check that by induction would have passed, a call that
  returned), so the kernel-checked implication gives a contradiction.
- **A `requires` stays at the entry through KE.** The check at the entry is what makes the function's own
  `requires` an enforced premise for everything in its body, whoever calls it: another package, a function value,
  a `dyn` call, a closure, C. With it kept, erasure inside a body never depends on a caller. The cost is known and
  small in number: 111 `requires` sites against 1,098 `ensures` sites in the compiler's C (PROOF_KERNEL §8 Q7).
- **Then the call site chooses (KE2).** A callee cannot know its callers, and does not need to: a function with a
  running `requires` is printed with two entries, and a direct call whose `requires` are all proved calls the
  unchecked one. Everything else names the checked one. This is where an `unwrap` loses its check, whose
  `requires(self.is_some())` std states today. *Corrected 2026-12-24:* this bullet said the same of an index into an
  `ArrayList`, and that was wrong about the tree: `index` holds an `if` and a panic, not a `requires`. K-D14 (the
  ruling in `issues/fixed/2026-12-24-a-list-index-check-is-a-panic-and-no-step-proves-it.md`) makes it true: `Index`
  and `IndexMut` state `requires(self.has_index(&idx))`. It waits one release behind
  KE because it changes what the emitter prints for a call.
- **Never in a `yo test` build** (VERDICTS-128 Q5's second half, kept). Tests are where a proof and a run can
  disagree, which is the only detector of a wrong obligation.
- **By default? Not yet.** The maintainer's "erased at compile-time" is read as: erasure is wanted. VERDICTS-128 Q5
  ("erase by default is dropped as a goal") is therefore answered no, and S6b stays a step with its gates. It is
  not given to KE's release, because G1b needs inputs nobody chose (v0.3.2's `--props`) run against kept twins.

## Q4. Cost and determinism

**Decision (K-D11): a verdict is a function of the obligation, the compiler's version and the target. No wall
clock decides anything.** The rules are PROOF_KERNEL §11.7.

- Under `erase` a verdict changes the C. A time limit would make two machines print different programs from one
  source. So each pass and the kernel stop at a count of their own steps, the counts are constants of a compiler
  version, and "not proved: limit" is a result like any other.
- The cache is keyed by the content of the obligation and holds the term. A hit is checked again by the kernel,
  so the cache is not trusted. If KD measures that re-check above 5% of a warm `check`, the question returns.
- Compile time is measured and published at KR, cold and warm, and is not a gate (the maintainer's ruling on G3,
  2026-12-16: "I want the feature shipped"). What is a gate is the equality of the proved set across machines.
- `yo test` does not prove (it does not today: its batches compile with `--no-verify`), so the edit-test loop pays
  nothing.

## Q5. The order of the passes

**Decision: the order of PROOF_KERNEL §11.8**, which differs from K5's "arithmetic and congruence, then
bit-vectors, then quantified array facts" in two places: constructor reasoning comes first with the propositional
split, and the SAT pass for bit-vectors comes after callee unfolding.

From the table above: classes 1 to 3 are 56% of `src/`'s ensures and 72% of std's, and all of them are decided by
a case split on booleans and constructors plus linear arithmetic over bounded integers. Class 5 is 44% of
`src/`'s, and it is not a theory: it is the call rule (use the callee's contract, or read a small pure body as a
definition) and then congruence. Class 4 is 4% of the fixtures and absent from `src/` and std. Class 6 is 1.5% of
std's and such a clause has no check to erase. The guards, which are most of the checks by count in the small
sample, are range facts, and in YIR the fact that an earlier operation did not overflow is already a premise
(its `check` came first), so most of them need no reasoning about wrapping at all.

## Q6. Lanes, releases, and the freeze

**Decision: five lanes (PROOF_KERNEL §11.9), KR targeted at v0.2.98 and KE at v0.2.99, and the freeze amended for
exactly these two (K-D13).**

*The freeze.* LOWERED_IR §14.8 says v0.2.95 to v0.2.99 add no feature. KR adds a line of output and a report. KE
adds one flag and one build setting, D14's, whose names were decided on 2026-12-11. Neither changes which programs
are accepted or what one means, and with the default `keep` the C is the same byte for byte. The amendment's
reason is that the erasure pass is a pass over YIR's `check` statements and should soak in the same window as the
emitter that prints them; and that the alternative is a 0.3.0 that says "no command proves". The campaign's order
stands: when lanes or build slots are short, its serial link and the S1s go first, and neither KR nor KE holds a
release. Each rides the release that is cut when its gate holds.

*What the targets rest on.*

| Target | Rests on | What can move it |
| --- | --- | --- |
| KY judged by Z3 on the fixtures: about 2027-01-05 | A lane writes 4,000 to 5,000 lines a week (LOWERED_IR §14.2); K2 was 7,075 lines in four days; std's bodies lower today | The fixtures' bodies that do not lower; Y4 and Y5 arriving late |
| KS's counts: about 2027-01-07 | PROOF_KERNEL's estimate of one to two weeks from K2 | The slice of Lean core; no measurement exists |
| KR in v0.2.98 (v0.2.97 if both land by about 2027-01-10) | The two above, and a driver that is mostly the existing `unchecked` plumbing; v0.2.98 is itself between about 2027-01-15 and 2027-02-03 (LOWERED_IR §14.2's links) | The gate is soundness, not yield: a KR that proves little still ships. A fixture the generator gets wrong holds it |
| KE in v0.2.99, else v0.3.1 | The emitter reads YIR by default from v0.2.98; the pass deletes marked ranges; the oracle's design exists (SAFE_MODE_5B §5.3) | Ten clean develop batteries after KR; Y2 and Y3 |
| S6b not before v0.3.2 | G1b needs `yo test --props` | The maintainer may drop it (Q5) |

*Judgment:* the first KR will prove a modest share of std's checks, mostly guards and the class 1 clauses of
`big-nat` and the collections, and the number that matters at that release is zero wrong ones.

## What the maintainer may overturn

1. **Stages before parity (K-D8).** The alternative is K-D7 as it stood: nothing proves until K6.
2. **Obligations from YIR (K-D9).** The alternative keeps the tree walk through K6 and ships a first report
   about one release earlier, on the walk with the worst record.
3. **Z3 in CI until K6 (K-D12)**, reversing the maintainer's option B of 2026-12-21. Asked on 2026-12-24, not answered yet. The alternative removes the
   only judge of the new generator's obligations at K4.
4. **A `requires` kept at the entry in KE, two entries in KE2 (K-D10).** The alternative is two entries from the
   start, which erases container index checks one release sooner and makes KE depend on the emitter's call path.
5. **Erase stays a request until S6b's gates hold; S6b stays a goal.** The alternatives: erase by default at KE
   (sooner, with fewer nets), or VERDICTS-128 Q5 as the audit recommended (a setting for ever).
6. **No knob for the limits, and no clock (K-D11).** The alternative is a `--prove-budget` in seconds, which is
   faster to tune and makes the C depend on the machine.
7. **The freeze is amended for KR and KE (K-D13).** The alternative puts both in v0.3.1.
8. **The report is on by default from KR** (no `--prove` flag that would ship and be deleted). The alternative is
   a flag for the first release.
9. **The pass order** (§11.8) is a judgment from clause text and is re-ranked by KS's and KY's counts.
