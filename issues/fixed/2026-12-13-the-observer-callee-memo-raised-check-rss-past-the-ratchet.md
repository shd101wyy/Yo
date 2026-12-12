# The observer-callee memo raised `check src/main.yo`'s RSS past the ratchet

**Severity:** S3: no wrong result. The evaluator memory ratchet (`scripts/bootstrap/memory_ratchet.sh`) failed on develop, and the v0.2.88 cut waits for a green battery.

Found by develop's "Evaluator memory ratchet (rss)" job on `913dfa6b2` (test.yml run 48997670963): stage-2 `check src/main.yo` reached a max RSS of 2,733,328 kB. The limit is 2,692,109 kB (the baseline 2,447,372 kB + 10%). The job measured 2,664,272 kB on `5fa8c8fd3` (GCM-4), the commit before LH-2 part B (#2456).

## Reproducer

```sh
# CI's bootstrap-stage2 binary of each run, mimalloc-linked; a worktree at each commit
/usr/bin/time -v <stage-2> check src/main.yo --std-path ./std
```

Measured on the 64 GB Linux box, one heavy slot:

| Commit | Max RSS | Wall |
| --- | --- | --- |
| `5fa8c8fd3` (GCM-4) | 2,755,232 kB | 18:07 |
| `913dfa6b2` (#2456 LH-2 part B, #2457) | 2,844,440 kB | 17:38 |

## Root cause

LH-2 part B (VERDICTS-114 F2) added `note_observer_function_verdict` to `summarize_function_bodies` (`src/evaluator/effects/mutation-summary.yo`). It judges every function a module offers to the summaries, so that `check` can read a callee of another module after that module's ExprInfo table is gone. The memo kept the whole reason for each function as one string: "calls 'a', which calls 'b', which calls 'c', which holds 'while(...)'". The walk also visited a body's callees in order, before it reached the body's own loop or assignment. So nearly every function in `src/` ended its walk deep in some callee and stored a long chain. Those strings stayed for the whole run.

## Fix

- The memo (`_ObsVerdict` in `src/evaluator/builtins/contracts.yo`) holds one step per function: whether the body is allowed, its own reason, and the function id of the callee that continues it. `_observer_why_text` rebuilds the full reason from the memo only when E0637 is reported.
- A function's verdict checks the body's form first (`_first_call_named` over the forbidden heads and `unsafe`). Most bodies hold a loop or an assignment, so the walk ends before any callee.
- The forbidden list is built once per walk, and a callee's text is computed only for a violation.

E0637's messages are unchanged.

## Tests

- The memory ratchet: stage-2 `check src/main.yo` (numbers in the PR).
- `tests/cli-cases/an-observer-calling-an-impure-function-is-e0637` and `observers-form-and-run-time` keep their goldens, so the rebuilt reasons read as before.
- `tests/internal/verifier-trait-variance.test.yo`'s E0637 tests.
