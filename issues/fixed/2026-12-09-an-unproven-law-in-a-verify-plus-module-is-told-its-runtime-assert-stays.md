# An unproven law in a `verify+` module is told its runtime assert stays

**Severity:** S3 — a misleading diagnostic. In a `pragma(Pragma.VerifyOrAssert);` module, a `law` the solver gives up on is reported with `(verify+ fallback: the runtime assert stays)`. A law has no body and no assert, so nothing checks the claim, and the note says something does.

Found 2026-12-09 while ruling on DEFAULT_ON_VERIFICATION D13 (`plans/verdicts/VERDICTS-105.md`). `yo 0.2.85` built from `origin/develop` `e76065f5b`, Z3 5.1.0.

## Reproducer

`tmp/fixme.yo`:

```yo
pragma(Pragma.VerifyOrAssert);

cube :: (fn(x : i64, requires((x > i64(0)) && (x < i64(1000))), ensures(r == (x * x * x))) -> (r : i64))(
  x * x * x
);

// A law the solver gives up on (nonlinear bit-vector arithmetic).
hard_law :: law(
  fn(
    a : i64,
    b : i64,
    c : i64,
    requires((a > i64(0)) && (a < i64(1000)), (b > i64(0)) && (b < i64(1000)), (c > i64(0)) && (c < i64(1000))),
    ensures((cube(a) + cube(b)) != cube(c))
  ) -> unit
);
```

```text
$ yo check tmp/fixme.yo                      # 84 s cold: the budget is escalated before the solver gives up
           (verify+ fallback: the runtime assert stays)
check: tmp/fixme.yo — evaluator OK
  ok       fn@tmp/fixme.yo:2 [verify+] — 1 obligation(s) proved
  unproven  law@tmp/fixme.yo:7:12 [verify+]
    law@tmp/fixme.yo:7:12/ensures#0: UNPROVEN  unknown: rlimit exhausted (100000078 of 100000000)
$ echo $?
0
$ yo verify tmp/fixme.yo --rlimit 300000     # 10 s
  unproven  law@tmp/fixme.yo:7:12 [verify+]
    law@tmp/fixme.yo:7:12/ensures#0: UNPROVEN  unknown: rlimit exhausted (6000078 of 6000000)
verify: 1 ok, 0 assumed, 0 outside-subset, 1 unproven, 0 infeasible, 0 contradictory, 0 refuted, 0 solver-error, 0 subset-error (0 of the ok vacuous) — …
verify: harness OK
$ echo $?
0
```

`yo compile tmp/fixme.yo --emit-c --skip-c-compiler` also exits 0, and the C it writes holds no assert for the law.

## What is the defect, and what is today's design

- **The exit code 0 is today's design.** `.github/instructions/yo-design.instructions.md` says "`unproven` has no assert fallback for a law (so `--strict` decides)". `yo verify --strict` on the file exits 1.
- **The note is the defect.** It tells the reader that a runtime assert covers the claim. None exists.

## Root cause

Read in `src/main.yo` (`_run_contract_verification`, near line 947). The caller prints `(verify+ fallback: the runtime assert stays)` for every degraded report except a lemma's (`is_lemma_fn`), which gets its own sentence. A law is not a lemma, so it gets the assert note.

## Fix

VERDICTS-105's ruling, recorded as DEFAULT_ON_VERIFICATION D13: `--strict` is deleted, so it can no longer decide, and an unproved `law` fails in every proving mode. A law whose outcome is not `ok` fails `check`, `compile`, `build` and `verify` under `Pragma.VerifyOrAssert` as it does under `Pragma.Verify`. The note then has no law to be printed for. It is scheduled with step SF (v0.2.88).

The fixing PR adds the test: the reproducer above must fail under `Pragma.VerifyOrAssert` with the law reported `unproven`, and its output must not contain `the runtime assert stays`.

## Fixed

v0.2.88, DEFAULT_ON_VERIFICATION step SF (lane `sf`, branch `v0288/sf`). A law's verify task and report carry their kind (`VerifyTask.is_law`, `VerifyFnReport.is_law`, set by `evaluate_law`), and `verify_report_is_failure` (`src/verifier/driver.yo`) fails a law that is not `ok` in every mode, `verify+` included. A failing report is never degraded, so `_run_contract_verification` prints no fallback note for a law. Test: `tests/internal/verifier-law.test.yo`, "law: an unproven law in a verify+ module fails, with no runtime-assert fallback", over `tests/spec/fixtures/negative/law-unproven-verify-plus.yo` (the reproducer above at a small solver budget): the law is `unproven`, its report fails and is not degraded.
