# `yo verify` exits 0 when it proved nothing, and `--strict` accepts a run whose every `ok` is vacuous

**Severity:** S2 — a green `yo verify` (and a green `yo verify --strict`) says nothing about how many functions it covered; a run over code with no verified function, or with only vacuous ones, passes

**Found:** 2026-12-09, the RV-6 audit of `plans/backlog/AGENT_ONLY_POSITION.md` (stage A1), probed on a develop-built binary (the `yo 0.2.85`-labelled stage 1 built from develop at `c0f1d5d87`, `v86-p1p4-final`).

The existing guards are the model: `--strict` denies `assumed`, `outside-subset`, `unproven` and `infeasible`, and `verify_report_is_vacuous` labels a function that discharged nothing. Neither sets a floor on the run. `issues/fixed/verify-ok-with-zero-obligations-is-indistinguishable-from-a-proof.md` decided that a vacuous function is a pass and `--strict` keeps it so; that is about one function. The paths below are about the run.

## Reproducer

```yo
// tmp/rv6/vf/nofn.yo
x :: 1;
```

```yo
// tmp/rv6/vf/allvac.yo
pragma(Pragma.Verify);
f :: (fn(n : i32) -> i32)(n);
export(f);
```

```yo
// tmp/rv6/vf/oos.yo
pragma(Pragma.Verify);
{ println } :: import("std/fmt");
greet :: (fn(n : i32) -> unit)({
  println(`n=${n}`);
});
export(greet);
```

| Command | Output (verbatim, solver lines dropped) | rc |
| --- | --- | --- |
| `yo verify vf/nofn.yo` | `verify: no functions to verify (no verify/verify+ functions in the target set)` and `verify: 0 ok, 0 assumed, ... (0 of the ok vacuous)` and `verify: harness OK` | 0 |
| `yo verify vf/nofn.yo --strict` | the same, plus `verify: strict — assumed, outside-subset, unproven and infeasible count as failures` | 0 |
| `yo verify vdir --strict` (a directory of two files, neither with a verify pragma) | `verify: target: vdir (2 .yo file(s), mode verify)`, `verify: no functions to verify ...` | 0 |
| `yo verify vf/allvac.yo --strict` | `ok fn@vf/allvac.yo:1 [verify] — no obligations`, `verify: 1 ok, ... (1 of the ok vacuous)` | 0 |
| `yo verify vf/oos.yo` (every function outside the subset) | `n/a fn@vf/oos.yo:2 [verify] — no contracts; body outside the verifiable subset: call to a callee without contracts ...`, `verify: 0 ok, 0 assumed, 1 outside-subset ...` | 0 (1 with `--strict`) |
| `yo verify <a pragma'd file> --verify-mode runtime` | only `verify: target: ... (mode runtime)` | 0 |
| `yo check vf/triv.yo` with no Z3 (`YO_Z3_PATH=/nonexistent/z3`) | `verify: solver path '/nonexistent/z3' does not exist — this file's verify-mode ensures clauses need proofs (their runtime asserts are suppressed). ...` | 0 (1 with `--require-solver`) |

Rows 1 to 4 are the hollow greens. Row 5 is the documented default (`AGENTS.md`: "`assumed()` and `outside-subset` pass `yo verify` by design"), and `--strict` already answers it; it is listed because the same run, with every function outside the subset, prints `0 ok` and exits 0. Row 7 is the same shape: the proofs a file needs did not run, and the exit code is 0 unless the caller knows to pass `--require-solver`.

## Root cause

`yo verify`'s exit code is a function of the outcome counts (`refuted`, `unproven`, ..., and with `--strict` the denied ones). A run with a zero count in every failing column passes, whatever the `ok` column holds. `ok` counts vacuous functions, and "no functions to verify" is a notice, not an error.

## Fix sketch (not done in the audit lane)

1. A run with `total == 0` exits 1 (`verify: no function in the target set carries a verify pragma`), and `--allow-empty` is the opt-out for a script that sweeps a tree.
2. With `--strict`, a run with `ok - vacuous == 0` exits 1 (`verify: strict — nothing was proved`). The vacuous function itself stays a pass.
3. The summary line prints the floor as `N of M functions covered`, with `covered` = `ok` and not vacuous, so a reader sees the denominator.
4. `yo check` prints the skipped-proof notice on stderr as an error-level line when a solver is required by a pragma and absent, as it does under `--require-solver`; whether that should become the default is a design question for `plans/backlog/DEFAULT_ON_VERIFICATION.md`.

**The tests the fix adds:** `tests/internal/verifier.test.yo` pins the three exit-code rules on `VerifySummary`; `tests/cli-cases/verify-no-function-to-verify`, `verify-strict-all-vacuous` and `verify-runtime-mode-covers-nothing` pin rc and text.

## Fixed

v0.2.87, lane rv6. `verify_coverage_gap` (src/verifier/driver.yo) names the two gaps and `run_verify_cmd` fails on them after the report is printed: a run with no function (including `--verify-mode runtime` over a file with no pragma) exits 1, and under `--strict` a run whose every `ok` is vacuous exits 1. The summary line and JSON carry `covered` (`N of M functions covered`). Item 4 (`yo check` without Z3 under a pragma) is a design question for `plans/backlog/DEFAULT_ON_VERIFICATION.md` and is left there. No `--allow-empty` flag; test.yml's `std/spec` harness step, the one caller that covers no function by design, reads the exit code explicitly. Tests: `tests/internal/verifier.test.yo` (the three rules on `VerifySummary`), cases `verify-no-function-to-verify`, `verify-strict-all-vacuous`, `verify-runtime-mode-covers-nothing` (`network=1`: they fetch Z3).
