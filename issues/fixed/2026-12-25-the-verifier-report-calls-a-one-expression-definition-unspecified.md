# The verifier's report calls a one-expression definition `unspecified` when the walk cannot enter it

**Severity:** S3 — CI's Z3 job fails on twelve correct functions of `std/spec`. No command reads this report, so no program is judged wrongly.

**Status:** FIXED 2026-12-25.
**Found:** 2026-12-25, develop's battery at `6a1502a126` (run 51622623821, job "Formal verification (pinned Z3, std)"), the first with #2733.

## Error

`tests/internal/verifier-std.test.yo`, "std/spec loads as a verification target and no function of it fails":

```text
std/spec: fn@std/spec/numeric.yo:54 is outside-subset; … :66, :78, :90, :102, :114; std/spec/refine.yo:100, :109, :122, :134, :154
```

`tests/spec/fixtures/valid/definition-the-walk-cannot-enter.yo` holds the two shapes, a generic one and a concrete one:

```yo ignore
calls_counted :: (fn(x : i32) -> i32)(counted(x));

same :: (fn(generic(T : Type), x : T) -> T)(x);
```

## Cause

Two rules said what "specified by its definition" means. E0953 (#2733) reads the form of the body, so these functions owe nothing, and `std/spec-baseline.tsv` was written again without their lines. The report's class (`_classify_specs`, `src/verifier/driver.yo`) still asked the walk: `transparent` needed the outcome `ok` and `probe_spec_transparent`, and an uncontracted generic function was never `transparent`. So the class was `unspecified` with no line in the file, which `verify_report_is_failure` fails.

The job ran with `--bail`, so the three tests after this one did not run.

## Fix

The class of a function with no `ensures` comes from `_uncontracted_gap`, the judgement E0953 makes (`_uncontracted_class`). `probe_spec_transparent` had no other caller and is deleted. The CI step runs without `--bail`.

## Test

`tests/internal/verifier-assumed.test.yo`, "a one-expression function outside the subset is its own definition, and a loop is not (no solver needed)", and `tests/internal/verifier-std.test.yo` under Z3.
