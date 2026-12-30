# May a small pilot measure whether a model can write what the prover accepts?

**Kind:** design question — the maintainer's, because it spends money.

**Status:** ANSWERED 2026-12-31. The maintainer approved it on 2026-12-30 with a limit of 50 USD and cheap models; it ran the next night, for 2.32 USD at list price. The results are
[`PROVED_ARM_PILOT`](../../plans/archive/PROVED_ARM_PILOT.md). **In short:** on 18 small tasks whose obligations the prover can reach, two cheap models wrote code with every
check proved in 180 of 180 samples (170 at the first answer), as often as code that only has to work (180, 176 at the first answer). So what a model can write is not the limit for
code of this kind, and the reach of the prover is: the passes keep the order that the ceiling measurement gives. Nothing here asks for `assert_by` or `calc` before v0.3.3. What the
pilot did not measure is in the results.

Touches: DEFAULT_ON_VERIFICATION.D15, SERIES_0_3.k6-s6d-s7

## The question

From K6 (v0.3.4) a clause that cannot run must be proved, and from S7 (v0.3.8) every function must be. PROVED_BY_DEFAULT's gate PD6 asks
whether a model can meet that: within 5 points of the lenient default after three repairs. It has never been run, and in the plan it
comes last, after four releases of work on the prover. If the answer is no, that work was sized wrongly.

Raised by the audit of the plan (issue #2910, finding 6).

## What the pilot would be

- Twelve tasks whose obligations are of a kind the prover reaches today: linear arithmetic, bounds of an index, an `Option` or a
  `Result`, a loop with an `invariant`. The harness is `scripts/eval/surface`.
- Two arms, five samples each, up to three repairs: *lenient* (the program compiles and passes its hidden tests) and *proved* (the
  same, and `yo check --report` says `proved` for each check). One model.
- What it gives: the pass rate of both arms; for each task that fails in the second, whether the prover was too weak, the clause
  was wrong, or the model gave up; and how often it wrote an explicit `if` and `panic` instead.
- What it decides: which pass comes first, together with the ceiling measurement of PROOF_KERNEL §11.8, and whether `assert_by` and
  `calc` are wanted sooner than v0.3.3.

**Cost.** 120 sessions. The surface audit of 2026-12-10 cost 15.71 USD for 101 sessions (AGENT_ONLY_A1_RESULTS). *Estimate:* 20 to 40 USD,
because a repair round reads the prover's report. It is separate from the eval of S6d (about 100 USD, Q8 of VERDICTS-128).

## Recommendation

**Yes, with a limit of 50 USD, in v0.3.1**, once the report is cheap enough to be in the loop. Its tasks and its grading are written before,
which needs no money. Without a yes nothing in the series waits for it: the passes are ordered by the ceiling measurement alone, and PD6 stays
where it is, a gate of S7.
