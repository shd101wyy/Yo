# Should a loop's `invariant(...)` be asserted at run time?

**Kind:** design question — an open decision, not a defect.

**Status:** OPEN — found 2026-12-21 by the PROOF_KERNEL K0 lane (`v0292/k0`).

## What the plan says and what the tree does

`plans/backlog/PROOF_KERNEL.md` K-D2 says that every clause that can run is asserted at run time in every build,
and its §7 ("The asserts cost run time") says "An `invariant` runs on every turn of its loop".

The tree emits nothing for an invariant. Code generation returns an empty string for the clause
(`src/codegen/exprs/generation.yo`, the `BF_INVARIANT` arm: `return(String.from(""))`), and no
`invariant failed` message exists in `src/`. Until K0 the clause was checked only by the solver, at
`check`, `compile` and `build` when one was installed, and by `yo verify`.

The manual and the pack make no run-time claim for it: `docs/en-US/FORMAL_VERIFICATION.md` ("Loop
invariants") describes how the verifier proves it on entry and after one turn, and `pack/context.md` names
the head form only. So no reader is told the clause is checked when it runs, and this is not filed as a bug.

After K0 no build calls a solver, so an invariant is checked nowhere in a build. K0 counts each one
`unchecked` (`unchecked_clause_ids`, `src/verifier/driver.yo`): the run's one
`contracts: N clause(s) unchecked …` line includes it.

## Options

1. **Assert it at run time**, as the plan says: in the head form VERDICTS-123 landed
   (`while(cond, [step,] invariant(...), [decreases(M),] body)`, the `for` head likewise), check the
   clause on entry to the loop and after every turn, with a message `invariant failed: <clause>`, and
   only when the clause can run (the same rule as `ensures`: no quantifier, no `==>`, no ghost
   collection, no `logic` call). An invariant that cannot run stays `unchecked`.
2. **Keep it proof-only**, and correct the plan's §7 sentence: the invariant is a proof aid, checked
   only by the kernel path once K4 exists.

## Recommendation

Option 1, as its own lane after K0: it is what K-D2 and K-D6 ("a clause means what it does when it
runs") say, it turns most loop invariants of `tests/spec/fixtures/valid` (30 files use one) from
`unchecked` into checked clauses with no solver, and a wrong invariant then fails a test instead of
nothing. The cost (one evaluation per turn) belongs to the measurement PROOF_KERNEL §8 question 7
defers. K0 does not build it; the count moves when the assert lands.
