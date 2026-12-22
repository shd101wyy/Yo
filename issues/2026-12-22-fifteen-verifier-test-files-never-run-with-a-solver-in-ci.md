# Fifteen verifier test files never run with a solver in CI

**Severity:** S2 (a test that checks nothing is reported as passed: a regression in what the verifier proves can merge
under a green battery)

## What happens

A verifier test that needs Z3 starts with

```yo ignore
if(!_have_z3(), {
  return(());
});
```

and `_have_z3` reads `YO_TEST_Z3`. In `.github/workflows/test.yml` only the job "Formal verification (pinned Z3, …)" sets
it, and that job runs five files: `verifier`, `verifier-negative`, `verifier-assumed`, `verifier-refine` and
`verifier-list-len`.

The other fifteen files run only in the `tests/internal` shards, without the variable. 86 of their 135 tests return at once
and count as passed:

| file (`tests/internal/verifier-….test.yo`) | tests | need the solver |
| ------------------------------------------ | ----- | --------------- |
| `contract-splice`                          | 2     | 1               |
| `generics`                                 | 13    | 12              |
| `ghost`                                    | 31    | 11              |
| `insertion-sort`                           | 2     | 2               |
| `law`                                      | 22    | 15              |
| `loops`                                    | 14    | 12              |
| `match`                                    | 3     | 1               |
| `mutual`                                   | 4     | 4               |
| `quantifiers`                              | 6     | 4               |
| `spec-collections`                         | 5     | 5               |
| `spec-refine`                              | 3     | 2               |
| `strip`                                    | 9     | 4               |
| `task2-abstract`                           | 1     | 1               |
| `trait-variance`                           | 15    | 11              |
| `twostate`                                 | 5     | 1               |

The log of a shard shows it (run 51057058311, shard 7, `verifier-refine`): six solver tests pass 9 ms apart, and the one
test that needs no solver takes 39 s.

It has hidden a failure: two tests of `verifier-generics` were pushed with wrong expected counts on 2026-12-22, and only a
local run with `YO_TEST_Z3=1` failed.

## Fix

- Run the fifteen files with the solver, as further parts of the formal-verification job. It already has Z3 and the stage-1
  compiler.
- Make a skip visible: a solver test without a solver should say so in the runner's output and not count as passed, so that
  a green line means the test ran.

`yo verify` leaves the product at PROOF_KERNEL K0 and Z3 stays in CI until K4
(`plans/backlog/PROOF_KERNEL.md`), so these tests matter for that whole time.
