# A fixture that `yo check` refuses passes every gate of the battery

**Severity:** S2 (a gate that does not run what it says). Lean's kernel judged no proof on two nights.

**Found:** 2026-12-29. The workflow `proved-checks.yml` ("Proved checks, a second kernel") failed in both of its runs, on
7d962a162f and on d51c6650f5.

## Reproducer

```text
yo check tests/spec/fixtures/valid tests/prove-yir --std-path ./std --report --proofs-to /tmp/fixtures.ndjson
```

on develop 62a402d374:

```text
error[E0634]: no bound of `T` provides `==` (`T` declares no bound)
error[E0634]: `T(...)` constructs a value of the type variable `T`, and no trait provides a constructor
yo: error: check: 4 file(s) failed evaluator coverage
```

The four are `abstract-identity`, `generic-body-abstract`, `generic-requires-ok` and `spec-alias-generic`, all in `valid/`. The
command exits with 1, so the step that hands the proofs to Lean's kernel never ran, for std's proofs either.

## Root cause

Two gates read these files, and neither could see it.

- **The sweeps run without the check.** `set_generic_bounds_check(true)` is called in `src/cli.yo` alone. A test that loads a
  fixture in its own process (`tests/internal/verifier-fixtures.test.yo`) evaluates it without E0634. It does fail for a
  fixture that does not load; this one loaded.
- **`scripts/report-fixtures.sh` left the four out.** It runs the real `yo check` in every battery, and its header said why they
  were excluded: they do not check on their own. The workflow was written later without the exclusion.

## Fix

- The type variables have their bounds: `where(T <: Eq(T))` where a clause compares two values of `T`, `duck(T)` where an alias
  writes `T(0)`. The false twins of three of them (`generic-body-abstract-false`, `generic-requires-false`,
  `spec-alias-negative`) had the same error and have the same bounds, so what refuses them is what they test.
- The sweep of `valid/` turns the check on.
- `scripts/report-fixtures.sh` leaves nothing out, so a fixture that `yo check` refuses fails the battery.

`tests/internal/prove-yir-fixtures.test.yo` still loads its files without the check. It takes a false fixture that does not load
for refused, so with the check on a missing bound there would pass unseen.
