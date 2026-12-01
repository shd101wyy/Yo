# A `verify+` file makes `yo check` and `yo build` print a line for every function that has no contract

**Severity:** S3 — noise only: with the solver present, a module under `pragma(Pragma.VerifyOrAssert);` prints `n/a …` or `ok … — no obligations` for each uncontracted function, so a project that carries the pragma never builds silently, and under the default mode DEFAULT_ON_VERIFICATION's S6a will make that every project.

**Status:** FIXED 2026-12-01 (v0.2.83, `dovs1`).

## Reproducer

`tmp/fixme.yo`:

```yo
pragma(Pragma.VerifyOrAssert);

{ println } :: import("std/fmt");

add :: (fn(a : i32, b : i32) -> i32)(a + b);

main :: (fn() -> unit)({
  println("Hello, world!");
});

export(main);
```

`yo check tmp/fixme.yo` with a solver present (`YO_Z3_PATH` set; a stub is enough, no query is sent) prints, besides the `check:` lines:

```text
  ok       fn@tmp/fixme.yo:5 [verify+] — no obligations
  n/a      fn@tmp/fixme.yo:7 [verify+] — no contracts; body outside the verifiable subset: call to a callee without contracts (not spec-transparent: …)
```

`yo build` prints the `n/a` line on every build of a `yo init` project whose `src/main.yo` carries the pragma.

## Root cause

`_run_contract_verification` (`src/main.yo`), the one place `check` and `compile` print the verifier's per-function reports, calls `_print_verify_fn_report` for every report. Outcome `outside-subset` means "no contracts" by definition, and an `ok` with no obligation is `verify_report_is_vacuous`: in both, the function has nothing the author wrote or the verifier checked, so the line says nothing. Under the default pragma that is nearly every function.

## Fix

`_verify_report_is_quiet` (`src/main.yo`): `check` and `compile` print nothing for an `outside-subset` report and for an `ok` with no obligation at all. An `ok` whose only obligations are elision-only guards it could not prove is not quiet (D6: a kept runtime guard is reported). `yo verify` and `yo verify --format json` still list every function; `check` and `compile` have no JSON or verbose flag.

## Test

`tests/cli-cases/check-verify-plus-is-silent-for-a-function-without-contracts` (stubbed solver; before the fix its golden would hold the two lines above, after it holds only the `check: 1/1 file(s) passed` line).
