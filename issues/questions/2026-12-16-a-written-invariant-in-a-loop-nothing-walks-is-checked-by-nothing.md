# Should a written `invariant` in a loop the verifier does not walk be reported? (OPEN-DESIGN)

**Kind:** design question: an open decision, not a defect. Filed 2026-12-16 from [`VERDICTS-120`](../../plans/verdicts/VERDICTS-120-keep-for.md) ("Two edges for S6a").

## What happens today

`invariant(...)` emits no code in any loop (`src/codegen/exprs/generation.yo:973`). It is a claim for the verifier, so a loop's written invariant is checked only if the verifier walks the loop. In a function the walk cannot enter (outside the subset, `runtime-checked` under D11a item 6) the invariant is checked by nothing: not proved, not asserted at run time, and not reported. This holds for a `while` and for a `for` alike. DEFAULT_ON_VERIFICATION D17's list of obligations that nothing checks does not name it.

## Options

1. Do nothing: a `runtime-checked` function is documented as one whose invariants are not checked.
2. Report them: D17's census in v0.2.91 counts these loops, and S6a's report names them per `runtime-checked` function. Not a build failure.
3. Fail the build in 0.3, the way D17 fails a `requires` that cannot run.

## Recommendation

Option 2, the design advisor's ruling in VERDICTS-120: count the loops in D17's census in v0.2.91 and name them per `runtime-checked` function in S6a's report; it is not a failure in 0.3. As [`VERIFIED_FOR_LOOPS`](../../plans/backlog/VERIFIED_FOR_LOOPS.md) grows the walk (ranges in VF-1, then `&mut` walks, any `Iterator`, maps and sets), fewer loops are in this state.
