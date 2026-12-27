# Should a written `invariant` in a loop the verifier does not walk be reported? (OPEN-DESIGN)

**Kind:** design question: an open decision, not a defect. Filed 2026-12-16 from [`VERDICTS-120`](../../plans/verdicts/VERDICTS-120-keep-for.md) ("Two edges for S6a").

## What happens today

*Amended 2026-12-25 (`PROOF_KERNEL.invariant-runs`):* an invariant that can run is checked at run time in every loop,
walked or not. What is left of this question is the invariant that cannot run; each is counted `unchecked` in the
run's report. The text below is as filed.

`invariant(...)` emits no code in any loop (`src/codegen/exprs/generation.yo:973`). It is a claim for the verifier, so a loop's written invariant is checked only if the verifier walks the loop. In a function the walk cannot enter (outside the subset, `runtime-checked` under D11a item 6) the invariant is checked by nothing: not proved, not asserted at run time, and not reported. This holds for a `while` and for a `for` alike. DEFAULT_ON_VERIFICATION D17's list of obligations that nothing checks does not name it.

## Options

1. Do nothing: a `runtime-checked` function is documented as one whose invariants are not checked.
2. Report them: D17's census in v0.2.91 counts these loops, and S6a's report names them per `runtime-checked` function. Not a build failure.
3. Fail the build in 0.3, the way D17 fails a `requires` that cannot run.

## The census (v0.2.91, stage 1 of `011ba0ca2`, Z3 5.1.0)

Written `invariant(...)` sites (not comments), and those in a loop of a function whose report says the walk did not
enter it (`subset-error`, `outside-subset`, `assumed`):

| Tree | Written invariants | In a loop nothing walks |
| --- | --- | --- |
| `std/` | 0 | 0 |
| `src/` | 0 | 0 |
| `tests/spec/` | 105 | 4 building (and 4 more in fixtures the evaluator rejects) |

The four are all negative fixtures under the strict pragma, where `subset-error` fails the build, so none is silent
today: `lemma-body-loops.yo:12` (a lemma, which also fails by D14 item 2a), `list-distinct-false.yo:38`,
`yields-hand-written-consumer.yo:37` and `yields-mut-param-generator.yo:22`. Once S6a deletes the strict pragma, the
last three would pass silently in the default mode.

## Recommendation

Option 2, the design advisor's ruling in VERDICTS-120: count the loops in D17's census in v0.2.91 and name them per `runtime-checked` function in S6a's report; it is not a failure in 0.3. As [`VERIFIED_FOR_LOOPS`](../../plans/backlog/VERIFIED_FOR_LOOPS.md) grows the walk (ranges in VF-1, then `&mut` walks, any `Iterator`, maps and sets), fewer loops are in this state.

The census lane (`v91-d14w`) adds: count and report; no failure in 0.3. S6a's report names, per runtime-checked function, the written invariants of the
loops the walk did not enter, and RV-1's counts carry the number, so it can only shrink. Making it a failure now would
force a rewrite of every such loop (a range `for` to a `while`) before VF-1 widens the subset, for a claim the author
already wrote down; the cost falls on exactly the loops the verifier cannot read yet. Revisit after VF-1 (range
`for`): if the count is still not zero, decide then whether an unwalked invariant joins D17's list.
