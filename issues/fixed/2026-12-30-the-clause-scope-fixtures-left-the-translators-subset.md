# The clause-scope fixtures left the SMT translator's subset, and only the job with Z3 saw it

**Severity:** S3
**Found:** 2026-12-30, by CI on `develop` (581152e130), job "Formal verification (pinned Z3, rest 4/7)".
**Fixed:** 2026-12-30, with the tests named below.

`tests/internal/verifier-generics.test.yo`: "a clause proves with the constants of the module that declares it"
counted seven proved tasks and not eleven, and its negative twin six refuted ones and not eight.

```
fn@tests/spec/fixtures/valid/clause-scope/use.yo:18=runtime-checked [parameter outside the integer/bool/array subset]
```

## Cause

E0643 (#2934) refuses `impl(i32, Q(...))` in a module that declares neither `Q` nor `i32`. The two fixtures got
receivers of their own instead, `Whole :: newtype(n : i32)` and `Natural :: newtype(n : u32)`. The SMT translator
has no parameter of such a type, so the tasks about `q` left its subset. No compiler code was at fault: Yo's own
prover reads the newtypes, and `yo check --report` was the same before and after.

The two `untyped expression` lines in the same output belong there. `yo check` does not evaluate the body of an
imported function without a contract, and the tests ask for exactly those two.

## Fix

`Q` takes a type parameter, and each fixture implements `Q(Here)` for `i32` and `u32` with a `Here` of its own,
which E0643 allows. Two new tests in the same file count the tasks outside the subset. They need no solver, so every
run of `tests/internal` has them.
