# A function that does not return owes a written spec

**Severity:** S3 — the written-spec rule asks for an `ensures` that could never be asserted, so the only way to pass is a baseline line

**Status:** fixed in v0.2.94 (DEFAULT_ON_VERIFICATION S6c, `_uncontracted_gap` in `src/verifier/driver.yo`).

## Reproducer

In a package whose `spec-baseline.tsv` does not name it:

```yo
give_up :: (fn() -> never)(__yo_panic("no"));
export(give_up);
```

The classifier called `give_up` `unspecified`: `plans/backlog/DEFAULT_ON_VERIFICATION.md` §2.4 item 3 exempts a function whose
result holds no value to state (`unit`, `Result(unit, E)`), and the code tested for those types only. An `ensures` of a function
whose result is `never` is asserted on no path, so no clause could satisfy the rule.

## Root cause

`_result_has_no_value` (`src/verifier/driver.yo`) does not know `never`, and the classifier had no other test for it.

## Fix

The solver-free checker treats a `never` result as owing nothing. Test:
`tests/cli-cases/written-specs-are-checked-without-a-solver` (`give_up`).
