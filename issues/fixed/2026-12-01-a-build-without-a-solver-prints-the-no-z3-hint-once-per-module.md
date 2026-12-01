# A build with no solver prints the `no Z3 solver found` hint once per verified module, not once

**Severity:** S3 — noise only: nothing fails, but gate G6 of `plans/backlog/DEFAULT_ON_VERIFICATION.md` says a build with no solver passes "with exactly one line", and a project with two verified modules prints two.

## Reproducer

A `yo init` project whose `src/main.yo` and `src/lib.yo` both start with `pragma(Pragma.VerifyOrAssert);`, with an empty solver cache and `YO_Z3_PATH` unset (`YO_CACHE_DIR=<empty dir>`):

```bash
yo init demo && cd demo
# add the pragma as the first statement of src/main.yo and src/lib.yo
yo check ./src
yo build
```

## Observed

`yo check ./src` (two files) and `yo build` (the library and the executable are two compiles) each print the line twice:

```text
verify: no Z3 solver found — verify+ contracts keep their runtime asserts, so nothing is proved. Run 'yo verify <file>' once to auto-install the pinned Z3, or point YO_Z3_PATH at one.
```

Every build and test still passes (measured with the v0.2.81 tree build on 2026-12-01).

## Root cause

`_run_contract_verification` (`src/main.yo`) resolves the solver and prints the hint on each call, and `check` and `compile` call it once per file or per compile unit. Nothing remembers that the build already said it.

## Fix direction

Step SD of the plan (D9, G6): probe the solver once per build and report it in one line. The test belongs with that fix: a cli-case with two verified modules and no solver whose golden holds one hint line.

## Fix

Step SD (branch `v0283/sd`). `probe_solver` (`src/verifier/z3.yo`) probes the solver once per process, and a missing solver, a `YO_Z3_PATH` that names no file and a solver that cannot run are one case (`SolverProbe`). `report_solver_unavailable` prints its line once per process, so `yo check ./src` over two files prints one. `yo build` passes each compile `--solver-notice <output>.solver-notice`; the compile writes its line there instead of to stderr, and the build prints the first one it collects (`_collect_solver_notice` in `src/build-runner.yo`), so two artifacts print one line.

Tests: `tests/cli-cases/build-without-a-solver-prints-one-line` (two `verify+` executables, `yo build --offline`: one solver line) and `tests/cli-cases/check-without-a-solver-prints-one-line` (two files, one line).
